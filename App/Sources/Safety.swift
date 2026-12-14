import SwiftUI
import LocalAuthentication
import UniformTypeIdentifiers
import MailCompanionCore

/// 0.17 safety, shared by the Mac and the iPhone: the app lock, the backup file, signing out, protection of the mail copy.

// MARK: App lock

/// The lock. Mac: locks at start and after the app was away for more than a minute. iPhone: at start and whenever it was left.
@MainActor @Observable final class AppLock {
    static let shared = AppLock()
    private(set) var locked = false
    private(set) var started = false                 // false until the first look at the setting at launch
    private(set) var unavailable = false             // this device has no passcode / Face ID / Touch ID to ask
    private(set) var trying = false
    @ObservationIgnored private var leftAt: Date?

    func appStarted(enabled: Bool) {
        guard !started else { return }
        started = true
        if enabled { lock() }
    }
    func left() { if leftAt == nil { leftAt = Date() } }
    func returned(enabled: Bool, after seconds: TimeInterval) {
        defer { leftAt = nil }
        if LockRules.shouldLock(enabled: enabled, leftAt: leftAt, now: Date(), after: seconds) { lock() }
    }
    private func lock() {
        guard !locked else { return }
        locked = true
        Task { await unlock() }
    }
    func unlock() async {
        guard locked, !trying else { return }
        let context = LAContext()
        var err: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else { unavailable = true; return }
        unavailable = false; trying = true
        let ok = (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock AMS Mail Companion")) ?? false
        trying = false
        if ok { locked = false }
    }
    /// Only when the device cannot ask for a passcode at all: lets the user out of a lock that could never open.
    func giveUp() { locked = false; unavailable = false }

    /// For the Security page: can this device check the user at all?
    static var canAsk: Bool { LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) }
}

/// The words and button of the lock screen, the same on Mac and iPhone.
struct LockScreen: View {
    @Environment(AppModel.self) private var model
    var lock = AppLock.shared
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.fill").font(.largeTitle).foregroundStyle(Theme.conversation)
            Text("AMS Mail Companion is locked").font(.title2.bold()).accessibilityIdentifier("lock-title")
            if lock.unavailable {
                Text("This device has no passcode or Face ID / Touch ID to ask, so the lock cannot open. Turn the lock off, or set up a passcode first.")
                    .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 320)
                    .accessibilityIdentifier("lock-unavailable")
                Button { model.settings.appLock = false; lock.giveUp() } label: { Label("Turn the lock off", systemImage: "lock.open") }
                    .buttonStyle(.borderedProminent).tint(Theme.conversation).accessibilityIdentifier("lock-turn-off")
            } else {
                Button { Task { await lock.unlock() } } label: { Label("Unlock", systemImage: "lock.open.fill") }
                    .buttonStyle(.borderedProminent).tint(Theme.conversation).controlSize(.large)
                    .keyboardShortcut(.defaultAction).accessibilityIdentifier("lock-unlock")
            }
        }
        .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.primary.opacity(0.0001)).background(.background)
        .accessibilityElement(children: .contain).accessibilityIdentifier("lock-screen")
    }
}

// MARK: Marks shown with mail

/// Red banner at the top of a conversation: the sender looks fake.
struct FakeSenderBanner: View {
    let text: String
    var body: some View {
        Label { Text(text).font(.callout) } icon: { Image(systemName: "exclamationmark.triangle.fill") }
            .foregroundStyle(Theme.danger).padding(8).frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.danger.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            .accessibilityElement(children: .combine).accessibilityIdentifier("fake-sender-banner")
    }
}

/// The line under a risky file: red for programs, orange for zips and macros.
struct FileRiskLine: View {
    let finding: RiskyFileRules.Finding
    var body: some View {
        if finding.risk != .normal {
            Label { Text(finding.words).font(.caption) } icon: { Image(systemName: finding.risk == .danger ? "exclamationmark.octagon.fill" : "exclamationmark.triangle.fill") }
                .foregroundStyle(finding.risk == .danger ? Theme.danger : Theme.warning)
                .accessibilityElement(children: .combine).accessibilityIdentifier("file-risk")
        }
    }
}

extension AppModel {
    /// The banners for a conversation: one for each other person in it who looks like a fake.
    func fakeSenderBanners(_ c: Conversation) -> [String] {
        var seen = Set<String>(), out: [String] = []
        for m in c.messages {
            let a = m.from.address.lowercased()
            guard !accounts.contains(where: { $0.address.lowercased() == a }), seen.insert(a).inserted else { continue }
            if let v = LookalikeRules.check(m.from) { out.append(v.banner) }
        }
        return out
    }

    // MARK: Sign out, backup

    /// Removes every account's saved password from this device and from iCloud Keychain. Settings stay.
    func signOutEverywhere() {
        for a in settings.accounts { Keychain.deleteEverywhere(accountID: a.id) }
        tell("Signed out everywhere: the saved passwords are removed. Sign in again to read mail.", .warning, action: .signIn)
    }
    func backupData() -> Data? { try? SettingsBackup(from: settings).encoded() }
    /// False when the file is not a rules and answers file.
    @discardableResult func restoreBackup(_ data: Data) -> Bool {
        guard let b = SettingsBackup.decode(data) else { tell("That file is not a rules and answers file. Nothing was changed.", .warning); return false }
        var s = settings; b.apply(to: &s); settings = s
        tell("Your rules and answers were read back from the file.", .success)
        return true
    }
}

/// The file the backup buttons write on the iPhone (fileExporter).
struct BackupFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
    static let name = "AMS Mail Companion rules and answers"
}

// MARK: Protecting the mail copy

enum MailCopyProtection {
    /// iPhone: the mail copy is locked while the phone is locked (but stays usable while the app has it open), and is left out of
    /// backups (it can always be fetched again from the server). Mac: nothing to do here; FileVault does it.
    @MainActor static func apply() {
        #if os(iOS)
        let fm = FileManager.default
        var dir = SettingsStore.localFolder
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let attrs: [FileAttributeKey: Any] = [.protectionKey: FileProtectionType.completeUnlessOpen]
        try? fm.setAttributes(attrs, ofItemAtPath: dir.path)
        for name in ((try? fm.contentsOfDirectory(atPath: dir.path)) ?? []) where name.hasPrefix("mail.sqlite") {
            try? fm.setAttributes(attrs, ofItemAtPath: dir.appendingPathComponent(name).path)
        }
        var v = URLResourceValues(); v.isExcludedFromBackup = true
        try? dir.setResourceValues(v)
        #endif
    }

    /// Mac: is the disk encrypted? nil = cannot be found out (never guessed).
    static func fileVault() -> Bool? {
        #if os(macOS)
        let home = FileManager.default.homeDirectoryForCurrentUser
        return (try? home.resourceValues(forKeys: [.volumeIsEncryptedKey]))?.volumeIsEncrypted
        #else
        return nil
        #endif
    }
}
