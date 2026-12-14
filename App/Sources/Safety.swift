import SwiftUI
import LocalAuthentication
import UniformTypeIdentifiers
import MailCompanionCore

/// 0.17 safety, shared by the Mac and the iPhone: the app lock, the backup file, signing out, protection of the mail copy.

// MARK: App lock

/// The lock. Mac: locks at start, after the app was away for more than a minute, and at once when the screen sleeps or
/// locks, the Mac sleeps or another user takes over (0.21). iPhone: at start and whenever it was left.
/// 0.21: fails closed — "Turn the lock off" is offered only when the device truly has no passcode; any other trouble says
/// "Try again" and stays locked.
@MainActor @Observable final class AppLock {
    static let shared = AppLock()
    private(set) var locked = false
    private(set) var started = false                 // false until the first look at the setting at launch
    private(set) var unavailable = false             // this device has no passcode / Face ID / Touch ID set up at all
    private(set) var problem: String?                // asking failed for another reason: try again
    private(set) var trying = false
    @ObservationIgnored private var leftAt: Date?
    @ObservationIgnored private var askWhenBack = false   // locked by the screen or sleep: ask once when the app is used again

    /// True while the mail must be hidden (also in the moment before the setting was first looked at).
    func covers(enabled: Bool) -> Bool { locked || (!started && enabled) }

    func appStarted(enabled: Bool) {
        guard !started else { return }
        started = true
        if enabled { lock() }
    }
    func left() { if leftAt == nil { leftAt = Date() } }
    func returned(enabled: Bool, after seconds: TimeInterval) {
        defer { leftAt = nil }
        if LockRules.shouldLock(enabled: enabled, leftAt: leftAt, now: Date(), after: seconds) { lock() }
        else if askWhenBack && locked { askWhenBack = false; Task { await unlock() } }   // once only: a cancelled question never loops
    }
    /// 0.21 review: a look from outside (the menu bar list) locks when the time is up but keeps the "left at" time —
    /// only a real return to the app starts the minute again.
    func lookedIn(enabled: Bool, after seconds: TimeInterval) {
        if LockRules.shouldLock(enabled: enabled, leftAt: leftAt, now: Date(), after: seconds) { lock() }
    }
    /// The screen slept or locked, the Mac slept, another user took over: lock now, ask when the app is used again.
    func lockNow(enabled: Bool) {
        guard enabled, started else { return }
        leftAt = nil
        if !locked { locked = true; askWhenBack = true }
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
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else {
            if Self.noPasscode(err) { unavailable = true; problem = nil }
            else { unavailable = false; problem = "Could not ask for your password just now. Try again." }
            return
        }
        unavailable = false; problem = nil; trying = true
        let ok = (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock AMS Mail Companion")) ?? false
        trying = false
        if ok { locked = false }
    }
    /// Only when the device has no passcode at all (checked again at the press): lets the user out of a lock that could never open.
    @discardableResult func giveUp() -> Bool {
        var err: NSError?
        guard !LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &err), Self.noPasscode(err) else {
            unavailable = false; Task { await unlock() }; return false
        }
        locked = false; unavailable = false
        return true
    }
    private static func noPasscode(_ err: NSError?) -> Bool {
        guard let err, err.domain == LAError.errorDomain else { return false }
        return err.code == LAError.Code.passcodeNotSet.rawValue
    }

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
                Button { if lock.giveUp() { model.settings.appLock = false } } label: { Label("Turn the lock off", systemImage: "lock.open") }
                    .buttonStyle(FilledButtonStyle(color: Theme.conversation)).accessibilityIdentifier("lock-turn-off")
            } else {
                if let p = lock.problem {
                    Text(p).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 320)
                        .accessibilityIdentifier("lock-problem")
                }
                Button { Task { await lock.unlock() } } label: { Label(lock.problem == nil ? "Unlock" : "Try again", systemImage: "lock.open.fill") }
                    .buttonStyle(FilledButtonStyle(color: Theme.conversation)).controlSize(.large)
                    .keyboardShortcut(.defaultAction).accessibilityIdentifier("lock-unlock")
            }
        }
        .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.primary.opacity(0.0001)).background(.background)
        .accessibilityElement(children: .contain).accessibilityIdentifier("lock-screen")
    }
}

/// "Your other device wants to …" with Allow / Not now (0.21). Attached once: the main window (Mac) or the app (iPhone).
struct CloudQuestionAlert: ViewModifier {
    @State private var question = CloudQuestion.shared
    func body(content: Content) -> some View {
        content.alert(question.title + "?", isPresented: Binding(get: { !question.lines.isEmpty }, set: { if !$0 && !question.lines.isEmpty { question.notNow() } })) {
            Button("Not now", role: .cancel) { question.notNow() }.accessibilityIdentifier("cloud-question-not-now")
            Button("Allow") { question.allow() }.accessibilityIdentifier("cloud-question-allow")
        } message: {
            Text("This came with your settings through iCloud. Allow only if you did it yourself on your other device.")
        }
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

/// 0.21 review (L5): what the mail copy knows about a sender's name is read off the main thread (it scans the copy);
/// the banner shows a moment later, when the answer is in. Watched, so the view draws again then.
@MainActor @Observable final class SenderHistoryCache {
    static let shared = SenderHistoryCache()
    private(set) var results: [String: SenderHistory] = [:]
    @ObservationIgnored private var asked = Set<String>()
    /// The answer when known; otherwise nil, and it is fetched in the background.
    func history(name: String, address: String, store: MailStoring) -> SenderHistory? {
        let key = name.lowercased() + "|" + address
        if let r = results[key] { return r }
        guard asked.insert(key).inserted else { return nil }
        Task.detached(priority: .userInitiated) {
            let h = (try? store.senderHistory(name: name, address: address)) ?? SenderHistory(otherAddresses: [], wroteToThisAddress: true)
            await MainActor.run {
                let c = SenderHistoryCache.shared
                if c.results.count > 2000 { c.results.removeAll(); c.asked.removeAll() }
                c.results[key] = h
            }
        }
        return nil
    }
}

extension AppModel {
    /// The banners for a conversation: one for each other person in it who looks like a fake.
    func fakeSenderBanners(_ c: Conversation) -> [String] { senderNotes(c).banners }

    /// 0.21: red banners and orange Reply-To lines for a conversation, worked out once per state of the conversation.
    func senderNotes(_ c: Conversation) -> (banners: [String], replyTo: [String]) {
        let key = c.id + "|" + c.messages.map { $0.id + ($0.authResults == nil ? "" : "a") + ($0.replyTo ?? "") }.joined(separator: ",")
        if let known = SenderNoteMemory.notes[key] { return known }
        let own = Set(accounts.map { $0.address.lowercased() })
        var seen = Set<String>(), banners: [String] = [], replies: [String] = [], proofChecked = Set<String>(), waiting = false
        for m in c.messages {
            let a = m.from.address.lowercased()
            guard !own.contains(a) else { continue }
            if seen.insert(a).inserted {
                if let v = LookalikeRules.check(m.from) { banners.append(v.banner) }
                else if NameSpoofRules.isPersonName(m.from.name) {
                    if let h = SenderHistoryCache.shared.history(name: m.from.name, address: a, store: store) {
                        if let v = NameSpoofRules.check(name: m.from.name, address: m.from.address, known: h.otherAddresses, wroteToThisAddress: h.wroteToThisAddress) {
                            banners.append(v.banner)
                        }
                    } else { waiting = true }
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
        if !waiting { SenderNoteMemory.notes[key] = (banners, replies) }   // asked again when the name look-up is in
        return (banners, replies)
    }

    // MARK: Sign out, backup

    /// Removes every account's saved password from this device and from iCloud Keychain (so from the iPhone and iPad too).
    /// Accounts and settings stay. 0.21: `removeCopy` also takes the mail copy on this device away (the mail stays on the servers).
    func signOutEverywhere(removeCopy: Bool) {
        for a in settings.accounts { Keychain.deleteEverywhere(accountID: a.id) }
        if removeCopy && !isDemo { removeAllLocalCopies() }
        tell(removeCopy
             ? "Signed out everywhere: the saved passwords and the mail copy on this device are removed. Your mail stays on the servers."
             : "Signed out everywhere: the saved passwords are removed. Sign in again to read mail.", .warning, action: .signIn(nil))
    }
    /// 0.21: with a password the file is locked (the password itself is never kept).
    func backupData(password: String? = nil) -> Data? {
        let b = SettingsBackup(from: settings)
        if let p = password { return try? b.protected(password: p) }
        return try? b.encoded()
    }
    /// 0.22: a saved backup counts for the safety check and the weekly reminder (on every device, through iCloud).
    func noteBackupSaved(locked: Bool) {
        var s = settings; s.lastBackupAt = Date(); s.lastBackupLocked = locked; settings = s
        if notice?.action == .saveBackup { dismissNotice() }
    }
    /// 0.22: once a week while the backup is a week old or older. Closing the notice = asked again a week later.
    /// Never over a problem or warning already on screen, never with invented mail or while pictures are taken.
    func remindAboutBackupIfDue(now: Date = Date()) {
        // 0.22 review: not in the first 2 minutes, so iCloud can bring a backup made on another device first.
        guard now.timeIntervalSince(BackupCare.appStarted) > 120,
              !CommandLine.arguments.contains(where: { $0.hasPrefix("--picture") }), !isDemo, !settings.accounts.isEmpty, notice?.stays != true,
              BackupCare.isDue(settings, now: now) else { return }
        // Counted as asked when it is closed or used (dismissNotice); covered by another notice, it comes back a minute later.
        tell(BackupCare.reminder(settings, now: now), .warning, action: .saveBackup)
    }
    /// 0.22: how many accounts can read mail right now (password there and not refused at the last check).
    var accountsSignedIn: Int {
        settings.accounts.filter { Keychain.password(accountID: $0.id) != nil && !signInRefused.contains($0.id) }.count
    }
    /// False when the file is not a rules and answers file.
    @discardableResult func restoreBackup(_ data: Data) -> Bool {
        guard let b = SettingsBackup.decode(data) else { tell("That file is not a rules and answers file. Nothing was changed.", .warning); return false }
        var s = settings; b.apply(to: &s); settings = s
        tell("Your rules and answers were read back from the file.", .success)
        return true
    }

    /// 0.21: an amsmailcompanion:// link (from a PARAGON task) is not followed while the app is locked.
    func openLink(_ url: URL) {
        guard !AppLock.shared.covers(enabled: settings.appLock) else {
            tell("The app is locked. Unlock it, then open the link again.", .info); return
        }
        open(url: url)
    }
}

/// The file the backup buttons write on the iPhone (fileExporter).
struct BackupFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
    /// 0.21: the name says it is private (it holds sender addresses and your own answers, in plain text).
    static let name = "AMS Mail Companion rules and answers (private)"
    static let warning = "Without a password the file holds your filing rules, blocked senders and answers in plain text. Keep it somewhere private."
    /// 0.21: the words in the save window, after the choice.
    static func saveMessage(locked: Bool) -> String {
        locked ? "This file is locked with your password. Without the password it cannot be read back."
               : "This file is not locked: it holds your filing rules, blocked senders and answers in plain text. Keep it somewhere private."
    }
}

// MARK: Protecting the mail copy

/// 0.21 review (L6), iPhone: the small files (settings, drafts, changes not yet on the server) are locked until the phone is
/// first unlocked after a restart — so a write in the seconds after the phone locks still works. The mail copy keeps
/// "locked unless open". Mac: FileVault; the options change nothing there.
enum SmallFileProtection {
    static let names: Set<String> = ["settings.json", "drafts.json", "scheduled.json", "pending-changes.json"]
    static var writeOptions: Data.WritingOptions {
        #if os(iOS)
        [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        #else
        .atomic
        #endif
    }
}

enum MailCopyProtection {
    /// iPhone: the mail copy is locked while the phone is locked (but stays usable while the app has it open), and is left out of
    /// backups (it can always be fetched again from the server). 0.21: every file in the app's folder gets the protection
    /// (also the journal files, drafts, settings and sender pictures), and fetched files older than a day are removed.
    /// Mac: nothing to do here; FileVault does it.
    @MainActor static func apply() {
        #if os(iOS)
        let fm = FileManager.default
        var dir = SettingsStore.localFolder
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let attrs: [FileAttributeKey: Any] = [.protectionKey: FileProtectionType.completeUnlessOpen]
        try? fm.setAttributes(attrs, ofItemAtPath: dir.path)
        if let all = fm.enumerator(atPath: dir.path) {
            for case let name as String in all {
                let small = SmallFileProtection.names.contains((name as NSString).lastPathComponent)
                try? fm.setAttributes(small ? [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication] : attrs,
                                      ofItemAtPath: dir.appendingPathComponent(name).path)
            }
        }
        var v = URLResourceValues(); v.isExcludedFromBackup = true
        try? dir.setResourceValues(v)
        removeFileCache(olderThan: 86400)
        #endif
    }

    /// iPhone: files fetched to show them (Caches/Files). All of them, or only those older than `olderThan` seconds.
    static func removeFileCache(olderThan: TimeInterval? = nil) {
        #if os(iOS)
        let fm = FileManager.default
        let root = fm.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("Files", isDirectory: true)
        guard let olderThan else { try? fm.removeItem(at: root); return }
        let limit = Date().addingTimeInterval(-olderThan)
        for dir in (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] {
            let made = (try? dir.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
            if made < limit { try? fm.removeItem(at: dir) }
        }
        #endif
    }

    /// The sender pictures kept on this device (they come back from iCloud or Contacts when needed).
    @MainActor static func removePictures() {
        try? FileManager.default.removeItem(at: SettingsStore.localFolder.appendingPathComponent(LocalCopyRules.pictureFolder, isDirectory: true))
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
