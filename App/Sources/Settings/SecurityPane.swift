#if os(macOS)
import SwiftUI
import AppKit
import UniformTypeIdentifiers
import MailCompanionCore

/// Security (0.17): what the app can reach, where passwords live, the lock, FileVault, signing out, and the rules backup.
struct SecurityPane: View {
    @Environment(AppModel.self) private var model
    @State private var draft: Bool?
    @State private var askSignOut = false
    @State private var pendingRestore: Data?

    var body: some View {
        let lock = Binding<Bool>(get: { draft ?? model.settings.appLock }, set: { draft = $0 })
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
                    Text("Passwords live in the Keychain, never in a file.").font(.callout).foregroundStyle(.secondary)
                }
                Section("Lock") {
                    Toggle("Ask for Touch ID or your Mac password", isOn: lock).tint(Theme.list).accessibilityIdentifier("security-lock")
                    Text("When on, AMS Mail Companion is covered when it opens and after it has been away for more than a minute.")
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
                Section("Sign out") {
                    Button(role: .destructive) { askSignOut = true } label: { Label("Sign out everywhere", systemImage: "rectangle.portrait.and.arrow.right") }
                        .buttonStyle(FilledButtonStyle(color: Theme.danger)).accessibilityIdentifier("security-sign-out")
                }
                Section("Backup of rules and answers") {
                    Text("Filing rules, blocked senders, answers, keys and favourite folders. Never passwords, accounts or mail.")
                        .font(.callout).foregroundStyle(.secondary)
                    EqualWidthRow {
                        Button { save() } label: { Label("Save my rules and answers to a file…", systemImage: "square.and.arrow.down").fillsSlot() }
                            .accessibilityIdentifier("security-backup-save")
                        Button { read() } label: { Label("Read them back from a file…", systemImage: "square.and.arrow.up").fillsSlot() }
                            .accessibilityIdentifier("security-backup-read")
                    }.buttonStyle(.bordered).tint(Theme.keys).fixedSize()
                }
            }
            .formStyle(.grouped)
            Divider()
            DraftBar(changed: lock.wrappedValue != model.settings.appLock, idPrefix: "security", cancel: { draft = nil }, save: {
                model.settings.appLock = lock.wrappedValue; draft = nil
            })
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("settings-security")
        .confirmationDialog("Sign out everywhere?", isPresented: $askSignOut, titleVisibility: .visible) {
            Button("Sign out everywhere", role: .destructive) { model.signOutEverywhere() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the saved passwords of every account from this Mac and from iCloud Keychain. Your settings stay. You sign in again with each app password.")
        }
        .confirmationDialog("Replace your current rules and answers?", isPresented: Binding(get: { pendingRestore != nil }, set: { if !$0 { pendingRestore = nil } }), titleVisibility: .visible) {
            Button("Replace", role: .destructive) { if let d = pendingRestore { model.restoreBackup(d) }; pendingRestore = nil }
            Button("Cancel", role: .cancel) { pendingRestore = nil }
        } message: { Text(pendingRestore.flatMap { SettingsBackup.decode($0) }.map { $0.question(now: model.settings) } ?? "") }
    }

    private func save() {
        guard let data = model.backupData() else { model.tell("Could not put your rules and answers in a file. Nothing was saved.", .problem); return }
        let panel = NSSavePanel(); panel.nameFieldStringValue = BackupFile.name + ".json"; panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try data.write(to: url, options: .atomic); model.tell("Your rules and answers are saved in the file.", .success) }
        catch { model.tellProblem("Could not save the file.", error) }
    }
    private func read() {
        let panel = NSOpenPanel(); panel.allowedContentTypes = [.json]; panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let data: Data
        do { data = try Data(contentsOf: url) } catch { model.tellProblem("Could not read the file.", error); return }
        if SettingsBackup.decode(data) == nil { model.tell("That file is not a rules and answers file. Nothing was changed.", .warning); return }
        pendingRestore = data
    }
}
#endif
