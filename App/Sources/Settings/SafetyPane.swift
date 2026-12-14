import SwiftUI
import MailCompanionCore

/// Safety: works on a draft; nothing changes until Save.
struct SafetyPane: View {
    @Environment(AppModel.self) private var model
    @State private var draft: Bool?
    @State private var draftNoAsk: Bool?
    @State private var draftRemind: Bool?
    @State private var saving = false

    var body: some View {
        let safe = Binding<Bool>(get: { draft ?? model.settings.safeMode }, set: { draft = $0 })
        let noAsk = Binding<Bool>(get: { draftNoAsk ?? model.settings.trashWithoutAsking }, set: { draftNoAsk = $0 })
        let remind = Binding<Bool>(get: { draftRemind ?? model.settings.backupReminder }, set: { draftRemind = $0 })
        VStack(spacing: 0) {
            NoticeBanner()      // 0.22: what "Save now" and "Turn on" did, here where it was asked
            Form {
                Section("Safety check") {
                    SafetyCheckRows(device: "this Mac", saveBackup: { saving = true })
                    Toggle("Remind me every week to save the backup", isOn: remind).tint(Theme.keys).accessibilityIdentifier("safety-backup-reminder")
                    Text("While the last backup is a week old or older, a notice asks once a week. Closing it asks again a week later.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Section {
                    Toggle("Safe mode", isOn: safe).tint(Theme.list).accessibilityIdentifier("safety-safe-mode")
                    Text("Read only: nothing is moved, sent or changed while this is on.").font(.callout).foregroundStyle(.secondary)
                }
                Section("Swipes") {
                    Toggle("Long swipe moves to Trash without asking", isOn: noAsk).tint(Theme.list).accessibilityIdentifier("safety-trash-no-ask")
                    Text("Off: a long swipe from right to left asks before the mail goes to the Trash. On: it goes at once. Undo brings it back.").font(.callout).foregroundStyle(.secondary)
                }
                Section("Always true") {
                    fact("Nothing is ever deleted for real — Trash only")
                    fact("Pictures in mails stay blocked until you allow them")
                    fact("Passwords are kept in iCloud Keychain, encrypted — or on this Mac only, if you choose")
                }
            }
            .formStyle(.grouped)
            Divider()
            DraftBar(changed: safe.wrappedValue != model.settings.safeMode || noAsk.wrappedValue != model.settings.trashWithoutAsking
                     || remind.wrappedValue != model.settings.backupReminder,
                     idPrefix: "safety", cancel: { draft = nil; draftNoAsk = nil; draftRemind = nil }, save: {
                var s = model.settings; s.safeMode = safe.wrappedValue; s.trashWithoutAsking = noAsk.wrappedValue; s.backupReminder = remind.wrappedValue
                model.settings = s; draft = nil; draftNoAsk = nil; draftRemind = nil
            })
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("settings-safety")
        .modifier(MacBackupSaver(start: $saving))
        // 0.22: "Save now" on the weekly reminder lands here and opens the backup question.
        .onAppear { takeBackupWish() }
        .onChange(of: model.wantsBackup) { _, _ in takeBackupWish() }
    }
    private func takeBackupWish() { if model.wantsBackup { model.wantsBackup = false; saving = true } }
    /// A lock, not a tick: the tick with a ring is the "chosen" mark of the look tiles.
    private func fact(_ text: String) -> some View {
        Label { Text(text) } icon: { Image(systemName: "lock.shield.fill").foregroundStyle(Theme.keys) }
    }
}
