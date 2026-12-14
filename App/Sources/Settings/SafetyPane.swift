import SwiftUI
import MailCompanionCore

/// Safety: works on a draft; nothing changes until Save.
struct SafetyPane: View {
    @Environment(AppModel.self) private var model
    @State private var draft: Bool?
    @State private var draftNoAsk: Bool?

    var body: some View {
        let safe = Binding<Bool>(get: { draft ?? model.settings.safeMode }, set: { draft = $0 })
        let noAsk = Binding<Bool>(get: { draftNoAsk ?? model.settings.trashWithoutAsking }, set: { draftNoAsk = $0 })
        VStack(spacing: 0) {
            Form {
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
            DraftBar(changed: safe.wrappedValue != model.settings.safeMode || noAsk.wrappedValue != model.settings.trashWithoutAsking,
                     idPrefix: "safety", cancel: { draft = nil; draftNoAsk = nil }, save: {
                var s = model.settings; s.safeMode = safe.wrappedValue; s.trashWithoutAsking = noAsk.wrappedValue
                model.settings = s; draft = nil; draftNoAsk = nil
            })
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("settings-safety")
    }
    /// A lock, not a tick: the tick with a ring is the "chosen" mark of the look tiles.
    private func fact(_ text: String) -> some View {
        Label { Text(text) } icon: { Image(systemName: "lock.shield.fill").foregroundStyle(Theme.keys) }
    }
}
