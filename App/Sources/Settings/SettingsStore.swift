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
                do { try data.write(to: u, options: SmallFileProtection.writeOptions) } catch { writeError = error }
            }
            if let e = coordError ?? writeError { throw e }
        } else { try data.write(to: url, options: SmallFileProtection.writeOptions) }   // .atomic = a temp file, then replaced in one step
    }

    static func stamp() -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH.mm.ss.SSS"
        return f.string(from: Date())
    }

    /// Older versions in "Safety copies" beside the file. 0.21: at most one per hour (a click on a folder no longer burns
    /// them all within minutes); the 6 newest stay and the newest of each of the last 7 days (`SafetyCopyRules`).
    static func keepSafetyCopy(_ data: Data, besides url: URL) {
        let fm = FileManager.default
        let dir = url.deletingLastPathComponent().appendingPathComponent(SettingsStore.safetyFolderName)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        func dated() -> [(URL, Date)] {
            ((try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []).filter { $0.lastPathComponent.hasPrefix("settings ") }
                .map { ($0, date(of: $0.lastPathComponent) ?? modified($0)) }
        }
        let now = Date()
        guard SafetyCopyRules.shouldWrite(newest: dated().map(\.1).max(), now: now) else { return }
        try? data.write(to: dir.appendingPathComponent("settings \(stamp()).json"), options: .atomic)
        let all = dated(), keep = SafetyCopyRules.keep(all.map(\.1), now: now)
        for (file, d) in all where !keep.contains(d) { try? fm.removeItem(at: file) }
    }

    /// "settings 2026-12-14 10.20.33.123.json" → its date.
    static func date(of name: String) -> Date? {
        guard name.hasPrefix("settings "), name.hasSuffix(".json") else { return nil }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH.mm.ss.SSS"
        return f.date(from: String(name.dropFirst(9).dropLast(5)))
    }

    static func modified(_ url: URL) -> Date { ((try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate) ?? .distantPast }
}

/// Loads and saves `AppSettings` as ONE file, "settings.json", in Application Support. Never writes over a file it has not read first.
/// 0.21: the iCloud Drive copy of this file is gone — it could never run (the app has no iCloud Drive right); settings travel
/// through iCloud's key-value store instead (`SettingsCloud`).
@MainActor
final class SettingsStore {
    nonisolated static let fileName = "settings.json"
    nonisolated static let safetyFolderName = "Safety copies"

    static var localFolder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("AMS Mail Companion", isDirectory: true)
    }
    /// Set once at launch by `AppModel.start()`.
    static var shared = SettingsStore(folder: SettingsStore.localFolder)

    private(set) var folder: URL
    private let inICloud = false                // kept for the file reads below (never true since 0.21)
    private var hasRead = false              // true once the file was read, or confirmed not to exist
    private var lastSeen: AppSettings?       // what is on disk as far as we know
    private var lastData: Data?
    private var latest: AppSettings?
    private var dirty = false                // a change of this device that is not on disk yet
    private var saveTask: Task<Void, Never>?
    private var retryTask: Task<Void, Never>?

    var onStatus: ((String) -> Void)?

    var fileURL: URL { folder.appendingPathComponent(Self.fileName) }

    init(folder: URL) { self.folder = folder }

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
}
