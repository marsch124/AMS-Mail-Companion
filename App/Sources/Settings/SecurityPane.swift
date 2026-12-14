#if os(macOS)
import SwiftUI
import AppKit
import UniformTypeIdentifiers
import MailCompanionCore

/// Security (0.17): what the app can reach, where passwords live, the lock, FileVault, signing out, and the rules backup.
struct SecurityPane: View {
    @Environment(AppModel.self) private var model
    @State private var draft: Bool?
    @State private var draftHere: Bool?
    @State private var removeCopy = true
    @State private var askSignOut = false
    @State private var pendingRestore: Data?
    // 0.21: optional password. Only the finished (locked or plain) file is kept here, never the password.
    @State private var askProtect = false
    @State private var lockedFile: Data?
    @State private var opened: Data?

    var body: some View {
        let lock = Binding<Bool>(get: { draft ?? model.settings.appLock }, set: { draft = $0 })
        let here = Binding<Bool>(get: { draftHere ?? Keychain.deviceOnly }, set: { draftHere = $0 })
        let vault = MailCopyProtection.fileVault()
        VStack(spacing: 0) {
            NoticeBanner()      // 0.21: saving or reading the backup says how it went, here where it was asked
            Form {
                Section("What this app can reach") {
                    Text("Internet to your mail servers, Contacts photos, Calendar — nothing else").accessibilityIdentifier("security-reach")
                }
                Section("Accounts signed in") {
                    if model.settings.accounts.isEmpty { Text("No account yet").foregroundStyle(.secondary) }
                    ForEach(model.settings.accounts) { a in
                        Label { Text("\(a.name) · \(a.address)") } icon: { Image(systemName: "person.crop.circle").foregroundStyle(Theme.list) }
                    }
                    Text(Keychain.deviceOnly ? "Passwords live in this Mac's Keychain only, never in a file."
                         : "Passwords live in your iCloud Keychain, encrypted so only your devices can read it. Never in a file.")
                        .font(.callout).foregroundStyle(.secondary)
                    Toggle("Keep passwords on this Mac only", isOn: here).tint(Theme.conversation).accessibilityIdentifier("security-passwords-here")
                    Text("On: the passwords leave iCloud Keychain (Save moves them), and your iPhone and iPad then ask for each app password once.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Section("Lock") {
                    Toggle("Ask for Touch ID or your Mac password", isOn: lock).tint(Theme.list).accessibilityIdentifier("security-lock")
                    Text("When on, AMS Mail Companion is covered when it opens, after it has been away for more than a minute, and at once when the screen locks or the Mac sleeps. The menu bar list then shows only \"Locked\".")
                        .font(.callout).foregroundStyle(.secondary)
                    if !AppLock.canAsk {
                        Label("This Mac has no password to ask for, so the lock cannot work.", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(Theme.warning).font(.callout).accessibilityIdentifier("security-lock-unavailable")
                    }
                }
                Section("This Mac") {
                    Label { Text(SecurityWords.fileVault(vault)) } icon: {
                        Image(systemName: vault == true ? "checkmark.seal.fill" : vault == false ? "exclamationmark.triangle.fill" : "questionmark.circle")
                            .foregroundStyle(vault == true ? Theme.success : vault == false ? Theme.warning : .secondary)
                    }.accessibilityIdentifier("security-filevault")
                    Label { Text("On the iPhone the app switcher shows a plain cover instead of your mail. This is always on.") } icon: {
                        Image(systemName: "iphone").foregroundStyle(Theme.list)
                    }.font(.callout).accessibilityIdentifier("security-iphone-cover")
                }
                Section("What travels through iCloud") {
                    Text("Travels: your settings, filing rules, blocked senders, answers, keys, which conversations are snoozed or wait for a reply (not their subjects), and sender pictures you chose.")
                        .font(.callout).accessibilityIdentifier("security-travels")
                    Text("Never travels: your mail, the copy of it on this Mac, drafts. Passwords only through iCloud Keychain, unless you keep them on this Mac.")
                        .font(.callout).foregroundStyle(.secondary)
                    if let p = CloudNotice.shared.problem {
                        Label(p, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange).font(.callout)
                            .accessibilityIdentifier("security-cloud-problem")
                    }
                }
                Section("Sign out") {
                    Toggle("Also remove the mail copy on this Mac", isOn: $removeCopy).tint(.red).accessibilityIdentifier("security-sign-out-copy")
                    Button(role: .destructive) { askSignOut = true } label: { Label("Sign out everywhere", systemImage: "rectangle.portrait.and.arrow.right") }
                        .buttonStyle(FilledButtonStyle(color: Theme.danger)).accessibilityIdentifier("security-sign-out")
                }
                Section("Backup of rules and answers") {
                    Text("Filing rules, blocked senders, answers, keys and favourite folders. Never passwords, accounts or mail. You can lock the file with a password when you save it.")
                        .font(.callout).foregroundStyle(.secondary)
                    EqualWidthRow {
                        Button { askProtect = true } label: { Label("Save my rules and answers to a file…", systemImage: "square.and.arrow.down").fillsSlot() }
                            .accessibilityIdentifier("security-backup-save")
                        Button { read() } label: { Label("Read them back from a file…", systemImage: "square.and.arrow.up").fillsSlot() }
                            .accessibilityIdentifier("security-backup-read")
                    }.buttonStyle(.bordered).tint(Theme.keys).fixedSize()
                }
            }
            .formStyle(.grouped)
            Divider()
            DraftBar(changed: lock.wrappedValue != model.settings.appLock || here.wrappedValue != Keychain.deviceOnly, idPrefix: "security",
                     cancel: { draft = nil; draftHere = nil }, save: {
                model.settings.appLock = lock.wrappedValue; draft = nil
                if here.wrappedValue != Keychain.deviceOnly {
                    // 0.21 review (L7): a failed move is a problem notice (the grey line is not on this window), naming the accounts.
                    let r = Keychain.setDeviceOnly(here.wrappedValue, accountIDs: model.settings.accounts.map(\.id))
                    let name = { (id: String) in model.settings.accounts.first { $0.id == id }?.name ?? id }
                    let words = SecurityWords.passwordsMoved(toThisDevice: here.wrappedValue, failed: r.failed.map(name), notPutBack: r.notPutBack.map(name), device: "this Mac")
                    model.tell(words, r.failed.isEmpty ? .success : .problem)
                }
                draftHere = nil
            })
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("settings-security")
        .confirmationDialog("Sign out everywhere?", isPresented: $askSignOut, titleVisibility: .visible) {
            Button("Sign out everywhere", role: .destructive) { model.signOutEverywhere(removeCopy: removeCopy) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the saved passwords of every account from this Mac and from iCloud Keychain, so your iPhone and iPad are signed out too. "
                 + (removeCopy ? "The copy of your mail on this Mac, the drafts and the sender pictures are removed as well. " : "The copy of your mail on this Mac stays. ")
                 + "Your mail stays on the servers and your settings stay. You sign in again with each app password.")
        }
        .modifier(MacBackupSaver(start: $askProtect))
        .sheet(isPresented: Binding(get: { lockedFile != nil }, set: { if !$0 { lockedFile = nil } }),
               onDismiss: { if let d = opened { opened = nil; check(d) } }) {
            BackupOpenSheet(open: { password in
                guard let file = lockedFile, let plain = SettingsBackup.open(file, password: password) else { return false }
                opened = plain; lockedFile = nil; return true
            }, cancel: { lockedFile = nil })
        }
        .confirmationDialog("Replace your current rules and answers?", isPresented: Binding(get: { pendingRestore != nil }, set: { if !$0 { pendingRestore = nil } }), titleVisibility: .visible) {
            Button("Replace", role: .destructive) { if let d = pendingRestore { model.restoreBackup(d) }; pendingRestore = nil }
            Button("Cancel", role: .cancel) { pendingRestore = nil }
        } message: { Text(pendingRestore.flatMap { SettingsBackup.decode($0) }.map { $0.question(now: model.settings) } ?? "") }
    }

    private func read() {
        let panel = NSOpenPanel(); panel.allowedContentTypes = [.json]; panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let data: Data
        do { data = try Data(contentsOf: url) } catch { model.tellProblem("Could not read the file.", error); return }
        if SettingsBackup.isProtected(data) { lockedFile = data; return }
        check(data)
    }
    private func check(_ data: Data) {
        if SettingsBackup.decode(data) == nil { model.tell("That file is not a rules and answers file. Nothing was changed.", .warning); return }
        pendingRestore = data
    }
}
/// 0.22: "Save my rules and answers": the password question, then where to put the file. Used by Security, the safety
/// check and the weekly reminder. A saved file is noted, so the safety check and the reminder know its age.
struct MacBackupSaver: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var start: Bool
    @State private var readyToSave: (data: Data, locked: Bool)?

    func body(content: Content) -> some View {
        content.sheet(isPresented: $start, onDismiss: { if let r = readyToSave { readyToSave = nil; save(r.data, locked: r.locked) } }) {
            BackupPasswordSheet(choose: { password in
                guard let data = model.backupData(password: password) else {
                    start = false
                    model.tell("Could not put your rules and answers in a file. Nothing was saved.", .problem); return
                }
                readyToSave = (data, password != nil); start = false
            }, cancel: { start = false })
        }
    }

    private func save(_ data: Data, locked: Bool) {
        let panel = NSSavePanel(); panel.nameFieldStringValue = BackupFile.name + ".json"; panel.allowedContentTypes = [.json]
        panel.message = BackupFile.saveMessage(locked: locked)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try data.write(to: url, options: .atomic)
            model.noteBackupSaved(locked: locked)
            model.tell(locked ? "Your rules and answers are saved in the file, locked with your password." : "Your rules and answers are saved in the file.", .success)
        }
        catch { model.tellProblem("Could not save the file.", error) }
    }
}
#endif
