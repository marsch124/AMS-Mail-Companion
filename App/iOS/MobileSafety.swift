import SwiftUI
import UniformTypeIdentifiers
import MailCompanionCore

/// 0.17 on the iPhone and iPad: the lock, the plain cover for the app switcher, and the Security page.

/// While locked the lock screen shows instead of the mail. Whenever the app is not in front (the app switcher takes its picture then)
/// a plain cover hides the mail. The cover is always on.
struct MobileGate<Content: View>: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var phase
    @State private var lock = AppLock.shared
    @ViewBuilder var content: () -> Content
    var body: some View {
        let covered = lock.covers(enabled: model.settings.appLock)
        ZStack {
            if covered { LockScreen() } else { content().modifier(CloudQuestionAlert()) }
            if phase != .active && !covered { PrivacyCover() }
        }
        .onAppear { lock.appStarted(enabled: model.settings.appLock); MailCopyProtection.apply() }
        .onChange(of: phase) { _, now in
            // Locks right away when the app was left (a Quick Look or share sheet inside the app does not leave it).
            if now == .background { lock.left(); MailCopyProtection.removeFileCache() }   // 0.21: fetched files go when the app is left
            if now == .active { lock.returned(enabled: model.settings.appLock, after: 0) }
        }
    }
}

struct PrivacyCover: View {
    var body: some View {
        ZStack {
            Theme.conversation.ignoresSafeArea()
            Image(systemName: "lock.fill").font(.largeTitle).imageScale(.large).foregroundStyle(.white)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("AMS Mail Companion, hidden").accessibilityIdentifier("privacy-cover")
    }
}

/// Settings > Security on the iPhone and iPad. A switch here takes effect at once, like the rest of the iPhone settings.
struct MobileSecurity: View {
    @Environment(AppModel.self) private var model
    @State private var askSignOut = false
    @State private var removeCopy = true
    @State private var here = Keychain.deviceOnly
    @State private var askHere = false
    @State private var importing = false
    @State private var pendingRestore: Data?
    @State private var askProtect = false
    @State private var lockedFile: Data?
    @State private var opened: Data?

    var body: some View {
        @Bindable var m = model
        List {
            Section("What this app can reach") {
                Text("Internet to your mail servers, Contacts photos, Calendar — nothing else").accessibilityIdentifier("security-reach")
            }
            Section {
                if model.settings.accounts.isEmpty { Text("No account yet").foregroundStyle(.secondary) }
                ForEach(model.settings.accounts) { a in
                    Label { Text("\(a.name) · \(a.address)") } icon: { Image(systemName: "person.crop.circle").foregroundStyle(Theme.list) }
                }
                Toggle("Keep passwords on this device only", isOn: $here).tint(Theme.conversation).accessibilityIdentifier("security-passwords-here")
                    .onChange(of: here) { _, on in if on != Keychain.deviceOnly { askHere = true } }
            } header: { Text("Accounts signed in") } footer: {
                Text(here ? "Passwords live in this device's Keychain only, never in a file. Your Mac and other devices ask for the app password themselves."
                     : "Passwords live in your iCloud Keychain, encrypted so only your devices can read it, never in a file.")
            }
            Section {
                Toggle("Ask for Face ID or your passcode", isOn: $m.settings.appLock).tint(Theme.list).accessibilityIdentifier("security-lock")
                if !AppLock.canAsk {
                    Label("This device has no passcode, so the lock cannot work.", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Theme.warning).font(.callout).accessibilityIdentifier("security-lock-unavailable")
                }
            } header: { Text("Lock") } footer: { Text("When on, the app is covered when it opens and every time you come back to it.") }
            Section {
                Text("Travels: your settings, filing rules, blocked senders, answers, keys, which conversations are snoozed or wait for a reply (not their subjects), and sender pictures you chose.")
                    .accessibilityIdentifier("security-travels")
                Text("Never travels: your mail, the copy of it on this device, drafts. Passwords only through iCloud Keychain, unless you keep them on this device.")
                    .foregroundStyle(.secondary)
                if let p = CloudNotice.shared.problem {
                    Label(p, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange).accessibilityIdentifier("security-cloud-problem")
                }
            } header: { Text("What travels through iCloud") }
            Section("On this device") {
                Label { Text("The app switcher shows a plain cover instead of your mail. This is always on.") } icon: {
                    Image(systemName: "lock.shield.fill").foregroundStyle(Theme.keys)
                }.accessibilityIdentifier("security-cover")
                Label { Text("The copy of your mail on this device is locked while the phone is locked, and is left out of backups. Opened files are removed when you leave the app.") } icon: {
                    Image(systemName: "lock.shield.fill").foregroundStyle(Theme.keys)
                }.accessibilityIdentifier("security-protection")
            }
            Section {
                Toggle("Also remove the mail copy on this device", isOn: $removeCopy).tint(.red).accessibilityIdentifier("security-sign-out-copy")
                Button(role: .destructive) { askSignOut = true } label: { Label("Sign out everywhere", systemImage: "rectangle.portrait.and.arrow.right") }
                    .buttonStyle(.borderedProminent).tint(Theme.danger).accessibilityIdentifier("security-sign-out")
            }
            Section {
                Button { askProtect = true } label: { Label("Save my rules and answers to a file…", systemImage: "square.and.arrow.down") }
                    .accessibilityIdentifier("security-backup-save")
                Button { importing = true } label: { Label("Read them back from a file…", systemImage: "square.and.arrow.up") }
                    .accessibilityIdentifier("security-backup-read")
            } header: { Text("Backup of rules and answers") } footer: { Text("Filing rules, blocked senders, answers, keys and favourite folders. Never passwords, accounts or mail. You can lock the file with a password when you save it. " + BackupFile.warning) }
        }
        .navigationTitle("Security")
        .confirmationDialog("Sign out everywhere?", isPresented: $askSignOut, titleVisibility: .visible) {
            Button("Sign out everywhere", role: .destructive) { model.signOutEverywhere(removeCopy: removeCopy) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the saved passwords of every account from this device and from iCloud Keychain, so your other devices are signed out too. "
                 + (removeCopy ? "The copy of your mail on this device, the drafts and opened files are removed as well. " : "The copy of your mail on this device stays. ")
                 + "Your mail stays on the servers and your settings stay. You sign in again with each app password.")
        }
        .confirmationDialog(here ? "Keep passwords on this device only?" : "Keep passwords in iCloud Keychain?", isPresented: $askHere, titleVisibility: .visible) {
            Button(here ? "Keep on this device only" : "Keep in iCloud Keychain") { moveHere(here) }
            Button("Cancel", role: .cancel) { here = Keychain.deviceOnly }
        } message: {
            Text(here ? "The passwords leave iCloud Keychain. Your Mac and your other devices then ask for each app password once."
                 : "The passwords go back into iCloud Keychain, so your other devices can use them too.")
        }
        .modifier(MobileBackupSaver(start: $askProtect))
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            guard case let .success(url) = result else { return }
            let ok = url.startAccessingSecurityScopedResource(); defer { if ok { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else { model.tell("Could not read the file.", .problem); return }
            if SettingsBackup.isProtected(data) { lockedFile = data; return }
            check(data)
        }
        .sheet(isPresented: Binding(get: { lockedFile != nil }, set: { if !$0 { lockedFile = nil } }),
               onDismiss: { if let d = opened { opened = nil; check(d) } }) {
            BackupOpenSheet(open: { password in
                guard let f = lockedFile, let plain = SettingsBackup.open(f, password: password) else { return false }
                opened = plain; lockedFile = nil; return true
            }, cancel: { lockedFile = nil })
            .presentationDetents([.medium])
        }
        .confirmationDialog("Replace your current rules and answers?", isPresented: Binding(get: { pendingRestore != nil }, set: { if !$0 { pendingRestore = nil } }), titleVisibility: .visible) {
            Button("Replace", role: .destructive) { if let d = pendingRestore { model.restoreBackup(d) }; pendingRestore = nil }
            Button("Cancel", role: .cancel) { pendingRestore = nil }
        } message: { Text(pendingRestore.flatMap { SettingsBackup.decode($0) }.map { $0.question(now: model.settings) } ?? "") }
    }
}

extension MobileSecurity {
    fileprivate func check(_ data: Data) {
        if SettingsBackup.decode(data) == nil { model.tell("That file is not a rules and answers file. Nothing was changed.", .warning); return }
        pendingRestore = data
    }
    fileprivate func moveHere(_ on: Bool) {
        let r = Keychain.setDeviceOnly(on, accountIDs: model.settings.accounts.map(\.id))
        let name = { (id: String) in model.settings.accounts.first { $0.id == id }?.name ?? id }
        if !r.failed.isEmpty {   // 0.21 review (L7): names the accounts, and says the truth about the ones already moved
            here = Keychain.deviceOnly
            model.tell(SecurityWords.passwordsMoved(toThisDevice: on, failed: r.failed.map(name), notPutBack: r.notPutBack.map(name), device: "this device"), .problem)
        }
    }
}

/// 0.22: "Save my rules and answers": the password question, then where to put the file. Used by Security, the safety
/// check and the weekly reminder. Only the finished (locked or plain) file is kept here, never the password.
struct MobileBackupSaver: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var start: Bool
    @State private var exporting = false
    @State private var file = BackupFile(data: Data())
    @State private var savedLocked = false
    @State private var readyToSave = false

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $start, onDismiss: { if readyToSave { readyToSave = false; exporting = true } }) {
                BackupPasswordSheet(choose: { password in
                    guard let data = model.backupData(password: password) else {
                        start = false
                        model.tell("Could not put your rules and answers in a file. Nothing was saved.", .problem); return
                    }
                    file = BackupFile(data: data); savedLocked = password != nil; readyToSave = true; start = false
                }, cancel: { start = false; file = BackupFile(data: Data()) })
                .presentationDetents([.medium, .large])
            }
            .fileExporter(isPresented: $exporting, document: file, contentType: .json, defaultFilename: BackupFile.name) { result in
                if case .success = result {
                    model.noteBackupSaved(locked: savedLocked)
                    model.tell(savedLocked ? "Your rules and answers are saved in the file, locked with your password." : "Your rules and answers are saved in the file.", .success)
                }
                if case .failure(let error) = result { model.tellProblem("Could not save the file.", error) }
                file = BackupFile(data: Data())   // 0.22 review: the rules and answers do not stay in memory after saving
            }
    }
}

/// 0.22: takes "Save now" from the weekly reminder (`wantsBackup`) into its own state, then opens the backup saver.
struct MobileBackupWish: ViewModifier {
    @Environment(AppModel.self) private var model
    let enabled: Bool
    @State private var saving = false
    func body(content: Content) -> some View {
        content
            .modifier(MobileBackupSaver(start: $saving))
            .onAppear { take() }
            .onChange(of: model.wantsBackup) { _, _ in take() }
            .onChange(of: enabled) { _, _ in take() }
    }
    private func take() { if enabled, model.wantsBackup { model.wantsBackup = false; saving = true } }
}

/// 0.22: Settings › Safety check on the iPhone and iPad. A switch here works at once, like the rest of the iPhone settings.
struct MobileSafetyCheck: View {
    @Environment(AppModel.self) private var model
    @State private var saving = false
    private var device: String { UIDevice.current.userInterfaceIdiom == .pad ? "this iPad" : "this iPhone" }
    var body: some View {
        @Bindable var m = model
        List {
            Section { SafetyCheckRows(device: device, saveBackup: { saving = true }) }
            Section {
                Toggle("Remind me every week to save the backup", isOn: $m.settings.backupReminder).tint(Theme.keys)
                    .accessibilityIdentifier("safety-backup-reminder")
            } footer: { Text("While the last backup is a week old or older, a notice asks once a week. Closing it asks again a week later.") }
        }
        .safeAreaInset(edge: .top, spacing: 0) { NoticeBanner() }
        .navigationTitle("Safety check")
        .modifier(MobileBackupSaver(start: $saving))
        .accessibilityIdentifier("settings-safety-check")
    }
}

/// A link in a mail's text that goes somewhere odd (a number, disguised letters, a short link): asked first, with the real address.
struct RiskyLink: Identifiable { let id = UUID(); let url: URL; let reason: String }
