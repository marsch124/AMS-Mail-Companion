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
            .foregroundStyle(.red).padding(8).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            .accessibilityElement(children: .combine).accessibilityIdentifier("fake-sender-banner")
    }
}

/// The line under a risky file: red for programs, orange for zips and macros.
struct FileRiskLine: View {
    let finding: RiskyFileRules.Finding
    var body: some View {
        if finding.risk != .normal {
            Label { Text(finding.words).font(.caption) } icon: { Image(systemName: finding.risk == .danger ? "exclamationmark.octagon.fill" : "exclamationmark.triangle.fill") }
                .foregroundStyle(finding.risk == .danger ? Color.red : Color.orange)
                .accessibilityElement(children: .combine).accessibilityIdentifier("file-risk")
        }
    }
}

/// 0.21: an orange line under the banners: the mail asks that answers go to an address of another place than the sender's.
struct ReplyToLine: View {
    let text: String
    var body: some View {
        Label { Text(text).font(.caption) } icon: { Image(systemName: "arrowshape.turn.up.left.fill") }
            .foregroundStyle(.orange).frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine).accessibilityIdentifier("reply-to-line")
    }
}

/// 0.21: every warning about who a conversation is really from, the same on Mac and iPhone: red banners (fake-looking sender,
/// a known name on an unknown address, a sender the mail server could not prove), then orange "answers go to" lines.
struct SenderBanners: View {
    @Environment(AppModel.self) private var model
    let conversation: Conversation
    var inset = false
    var body: some View {
        let notes = model.senderNotes(conversation)
        if !notes.banners.isEmpty || !notes.replyTo.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(notes.banners, id: \.self) { FakeSenderBanner(text: $0) }
                ForEach(notes.replyTo, id: \.self) { ReplyToLine(text: $0) }
            }
            .padding(.horizontal, inset ? 8 : 0).padding(.top, inset ? 8 : 0)
        }
    }
}

/// The sender notes of the conversations already looked at (the name look-up reads the mail copy; the view asks often).
@MainActor private enum SenderNoteMemory { static var notes: [String: (banners: [String], replyTo: [String])] = [:] }

extension AppModel {
    /// The banners for a conversation: one for each other person in it who looks like a fake.
    func fakeSenderBanners(_ c: Conversation) -> [String] { senderNotes(c).banners }

    /// 0.21: red banners and orange Reply-To lines for a conversation, worked out once per state of the conversation.
    func senderNotes(_ c: Conversation) -> (banners: [String], replyTo: [String]) {
        let key = c.id + "|" + c.messages.map { $0.id + ($0.authResults == nil ? "" : "a") + ($0.replyTo ?? "") }.joined(separator: ",")
        if let known = SenderNoteMemory.notes[key] { return known }
        let own = Set(accounts.map { $0.address.lowercased() })
        var seen = Set<String>(), banners: [String] = [], replies: [String] = [], proofChecked = Set<String>()
        for m in c.messages {
            let a = m.from.address.lowercased()
            guard !own.contains(a) else { continue }
            if seen.insert(a).inserted {
                if let v = LookalikeRules.check(m.from) { banners.append(v.banner) }
                else if NameSpoofRules.isPersonName(m.from.name),
                        let h = try? store.senderHistory(name: m.from.name, address: a),
                        let v = NameSpoofRules.check(name: m.from.name, address: m.from.address, known: h.otherAddresses, wroteToThisAddress: h.wroteToThisAddress) {
                    banners.append(v.banner)
                }
            }
            if SenderProofRules.failed(m.authResults) == true, proofChecked.insert(a).inserted {
                banners.append(SenderProofRules.banner(address: m.from.address))
            }
            if let r = m.replyTo?.lowercased(), !own.contains(r), r != a,
               DomainRules.registrable(DomainRules.host(ofAddress: r)) != DomainRules.registrable(DomainRules.host(ofAddress: a)) {
                let line = "\(m.from.display) asks that answers go to \(r), not to \(m.from.address). Reply in this app still writes to \(m.from.address)."
                if !replies.contains(line) { replies.append(line) }
            }
        }
        if SenderNoteMemory.notes.count > 400 { SenderNoteMemory.notes.removeAll() }
        SenderNoteMemory.notes[key] = (banners, replies)
        return (banners, replies)
    }

    // MARK: Sign out, backup

    /// Removes every account's saved password from this device and from iCloud Keychain. Settings stay.
    func signOutEverywhere() {
        for a in settings.accounts { Keychain.deleteEverywhere(accountID: a.id) }
        status = "Signed out everywhere: the saved passwords are removed. Sign in again to read mail."
    }
    func backupData() -> Data? { try? SettingsBackup(from: settings).encoded() }
    /// False when the file is not a rules and answers file.
    @discardableResult func restoreBackup(_ data: Data) -> Bool {
        guard let b = SettingsBackup.decode(data) else { status = "That file is not a rules and answers file. Nothing was changed."; return false }
        var s = settings; b.apply(to: &s); settings = s
        status = "Your rules and answers were read back from the file."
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
