import Foundation
import MailCompanionCore

/// The plain file work, off the main thread. Never throws away anything: a file that cannot be read is reported, not replaced.
enum SettingsFileIO {
    enum ReadResult { case missing, notDownloaded, unreadable, data(Data) }

    static func read(_ url: URL, coordinated: Bool) -> ReadResult {
        let fm = FileManager.default
        let placeholder = url.deletingLastPathComponent().appendingPathComponent("." + url.lastPathComponent + ".icloud")
        if !fm.fileExists(atPath: url.path) {
            if fm.fileExists(atPath: placeholder.path) { try? fm.startDownloadingUbiquitousItem(at: url); return .notDownloaded }
            return .missing
        }
        if coordinated, let status = (try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]))?.ubiquitousItemDownloadingStatus,
           status != .current {
            try? fm.startDownloadingUbiquitousItem(at: url); return .notDownloaded
        }
        var result: ReadResult = .unreadable
        if coordinated {
            var error: NSError?
            NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [], error: &error) { u in
                if let d = try? Data(contentsOf: u) { result = .data(d) }
            }
        } else if let d = try? Data(contentsOf: url) { result = .data(d) }
        return result
    }

    /// Keeps the file being replaced as a safety copy (only when its content differs), then replaces it in one step.
    static func write(_ data: Data, to url: URL, replacing old: Data?, coordinated: Bool) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let old, old != data { keepSafetyCopy(old, besides: url) }
        if coordinated {
            var coordError: NSError?, writeError: Error?
            NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: url, options: .forReplacing, error: &coordError) { u in
                do { try data.write(to: u, options: .atomic) } catch { writeError = error }
            }
            if let e = coordError ?? writeError { throw e }
        } else { try data.write(to: url, options: .atomic) }   // .atomic = a temp file, then replaced in one step
    }

    static func stamp() -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH.mm.ss.SSS"
        return f.string(from: Date())
    }

    /// The last 7 older versions, in "Safety copies" beside the file.
    static func keepSafetyCopy(_ data: Data, besides url: URL, keep: Int = SettingsStore.keepCopies) {
        let fm = FileManager.default
        let dir = url.deletingLastPathComponent().appendingPathComponent(SettingsStore.safetyFolderName)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        try? data.write(to: dir.appendingPathComponent("settings \(stamp()).json"), options: .atomic)
        let files = ((try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []).filter { $0.lastPathComponent.hasPrefix("settings ") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        for old in files.dropLast(keep) { try? fm.removeItem(at: old) }
    }

    static func modified(_ url: URL) -> Date { ((try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate) ?? .distantPast }
}

/// Loads and saves `AppSettings` as ONE file, "settings.json": in the app's iCloud Drive folder when there is one,
/// else in Application Support. Never writes over a file it has not read first.
@MainActor
final class SettingsStore {
    nonisolated static let fileName = "settings.json"
    nonisolated static let beforeMergeName = "settings (before merge).json"
    nonisolated static let safetyFolderName = "Safety copies"
    nonisolated static let keepCopies = 7

    static var localFolder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("AMS Mail Companion", isDirectory: true)
    }
    /// Set once at launch by `AppModel.start()`.
    static var shared = SettingsStore(folder: SettingsStore.localFolder)

    private(set) var folder: URL
    private(set) var inICloud = false
    private let iCloudAllowed: Bool
    private var hasRead = false              // true once the file was read, or confirmed not to exist
    private var lastSeen: AppSettings?       // what is on disk as far as we know
    private var lastData: Data?
    private var latest: AppSettings?
    private var dirty = false                // a change of this device that is not on disk yet
    private var saveTask: Task<Void, Never>?
    private var retryTask: Task<Void, Never>?
    private var query: NSMetadataQuery?
    private var observers: [NSObjectProtocol] = []

    var onExternalChange: ((AppSettings) -> Void)?
    var onStatus: ((String) -> Void)?

    var fileURL: URL { folder.appendingPathComponent(Self.fileName) }

    init(folder: URL, iCloudAllowed: Bool = true) { self.folder = folder; self.iCloudAllowed = iCloudAllowed }

    static func encode(_ s: AppSettings) -> Data {
        let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? e.encode(s)) ?? Data()
    }

    // MARK: Loading

    /// The first read at launch (this folder, at once). A file that cannot be read is left alone.
    func loadInitial() -> AppSettings {
        switch SettingsFileIO.read(fileURL, coordinated: inICloud) {
        case .missing: hasRead = true; return AppSettings()
        case .data(let d):
            if let s = try? JSONDecoder().decode(AppSettings.self, from: d) { hasRead = true; lastData = d; lastSeen = s; return s }
            onStatus?("The settings file could not be read, so it was left as it is. Changes are not saved until it can be.")
        case .notDownloaded: onStatus?("Your settings are still coming from iCloud. Changes are saved once they have arrived.")
        case .unreadable: onStatus?("The settings file could not be read, so it was left as it is. Changes are not saved until it can be.")
        }
        return AppSettings()
    }

    // MARK: Saving

    /// Called on every change of the settings: waits a moment, then saves once.
    func settingsDidChange(_ s: AppSettings) {
        latest = s
        if s == lastSeen { return }
        dirty = true
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(800))
            guard !Task.isCancelled else { return }
            await self?.flush()
        }
    }

    func flush() async {
        guard dirty, let s = latest else { return }
        let url = fileURL, coordinated = inICloud
        if !hasRead {
            let r = await Task.detached { SettingsFileIO.read(url, coordinated: coordinated) }.value
            switch r {
            case .missing: hasRead = true
            case .data(let d):
                if let on = try? JSONDecoder().decode(AppSettings.self, from: d) {
                    hasRead = true; lastData = d; lastSeen = on
                    if !dirty { return }
                }
            default: break
            }
            if !hasRead { onStatus?("Your settings could not be read just now, so nothing was saved. Trying again soon."); scheduleRetry(); return }
        }
        let data = Self.encode(s), old = lastData
        if data == old { dirty = false; lastSeen = s; return }
        do {
            try await Task.detached { try SettingsFileIO.write(data, to: url, replacing: old, coordinated: coordinated) }.value
            lastData = data; lastSeen = s
            if latest == s { dirty = false }
        } catch {
            onStatus?("Your settings could not be saved just now. Trying again soon.")
            scheduleRetry()
        }
    }

    private func scheduleRetry() {
        retryTask?.cancel()
        retryTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(30))
            guard !Task.isCancelled else { return }
            await self?.flush()
        }
    }

    // MARK: iCloud

    /// Looks for the app's iCloud Drive folder (off the main thread). Without one nothing changes; ask again later.
    func resolveICloud() async {
        guard iCloudAllowed, !inICloud else { return }
        let base = await Task.detached { FileManager.default.url(forUbiquityContainerIdentifier: nil) }.value
        guard let base else { return }
        let target = base.appendingPathComponent("Documents", isDirectory: true)
        try? FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        let local = fileURL.standardizedFileURL, remote = target.appendingPathComponent(Self.fileName)
        if local == remote.standardizedFileURL { return }
        let remoteRead = await Task.detached { SettingsFileIO.read(remote, coordinated: true) }.value
        let localRead = await Task.detached { SettingsFileIO.read(local, coordinated: false) }.value
        let localDate = SettingsFileIO.modified(local), remoteDate = SettingsFileIO.modified(remote)
        var adopt: AppSettings?

        switch (localRead, remoteRead) {
        case (_, .notDownloaded), (_, .unreadable):
            onStatus?("Your settings in iCloud are not ready yet. They stay where they are for now."); return
        case (.unreadable, _), (.notDownloaded, _):
            return
        case (.missing, .missing):
            break
        case (.data(let d), .missing):
            // iCloud has no file yet: copy the local one up, once.
            do { try await Task.detached { try SettingsFileIO.write(d, to: remote, replacing: nil, coordinated: true) }.value } catch { return }
            lastData = d
        case (.missing, .data(let d)):
            guard let s = try? JSONDecoder().decode(AppSettings.self, from: d) else { onStatus?("The settings in iCloud could not be read, so they were left as they are."); return }
            lastData = d; lastSeen = s; adopt = s
        case (.data(let l), .data(let r)):
            if l == r { lastData = r; lastSeen = try? JSONDecoder().decode(AppSettings.self, from: r); break }
            guard let rs = try? JSONDecoder().decode(AppSettings.self, from: r), let ls = try? JSONDecoder().decode(AppSettings.self, from: l) else {
                onStatus?("The settings in iCloud could not be read, so they were left as they are."); return }
            let localNewer = localDate > remoteDate
            let loser = localNewer ? r : l
            let before = target.appendingPathComponent(Self.beforeMergeName)
            if let earlier = try? Data(contentsOf: before) { SettingsFileIO.keepSafetyCopy(earlier, besides: remote) }   // never drop an older "before merge"
            try? loser.write(to: before, options: .atomic)
            if localNewer {
                do { try await Task.detached { try SettingsFileIO.write(l, to: remote, replacing: r, coordinated: true) }.value } catch { return }
                lastData = l; lastSeen = ls
            } else { lastData = r; lastSeen = rs; adopt = rs }
            onStatus?("Settings from this Mac and from iCloud were joined. The newer ones are used; the other file is kept as \"settings (before merge).json\".")
        }
        folder = target; inICloud = true; hasRead = true
        if let adopt, !dirty { onExternalChange?(adopt) }
        startWatching()
        if dirty { await flush() }
    }

    // MARK: Changes from another device

    private func startWatching() {
        guard query == nil else { return }
        let q = NSMetadataQuery()
        q.searchScopes = [NSMetadataQueryUbiquitousDocumentsScope]
        q.predicate = NSPredicate(format: "%K == %@", NSMetadataItemFSNameKey, Self.fileName)
        for name in [NSNotification.Name.NSMetadataQueryDidFinishGathering, .NSMetadataQueryDidUpdate] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: q, queue: .main) { [weak self] _ in
                Task { @MainActor in await self?.reloadFromDisk() }
            })
        }
        q.start(); query = q
    }

    /// Takes the other device's settings, but keeps this Mac's own unsaved change (it is newer).
    func reloadFromDisk() async {
        let url = fileURL
        let r = await Task.detached { SettingsFileIO.read(url, coordinated: true) }.value
        guard case .data(let d) = r, d != lastData else { return }
        guard let s = try? JSONDecoder().decode(AppSettings.self, from: d) else {
            onStatus?("The settings from iCloud could not be read, so this Mac kept its own."); return }
        hasRead = true
        if dirty { lastData = d; lastSeen = s; await flush(); return }   // this Mac's change is newer: keep it, save over (a safety copy is kept)
        lastData = d; lastSeen = s
        onExternalChange?(s)
    }
}
