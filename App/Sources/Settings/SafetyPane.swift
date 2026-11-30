import SwiftUI
import MailCompanionCore

/// Safety: works on a draft; nothing changes until Save.
struct SafetyPane: View {
    @Environment(AppModel.self) private var model
    @State private var draft: Bool?

    var body: some View {
        let safe = Binding<Bool>(get: { draft ?? model.settings.safeMode }, set: { draft = $0 })
        VStack(spacing: 0) {
            Form {
                Section {
                    Toggle("Safe mode", isOn: safe).tint(Theme.conversation).accessibilityIdentifier("safety-safe-mode")
                    Text("Read only: nothing is moved, sent or changed while this is on.").font(.callout).foregroundStyle(.secondary)
                }
                Section("Always true") {
                    fact("Nothing is ever deleted for real — Trash only")
                    fact("Pictures in mails stay blocked until you allow them")
                    fact("Passwords stay in the Keychain")
                }
            }
            .formStyle(.grouped)
            Divider()
            DraftBar(changed: safe.wrappedValue != model.settings.safeMode, idPrefix: "safety", cancel: { draft = nil }, save: {
                model.settings.safeMode = safe.wrappedValue; draft = nil
            })
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("settings-safety")
    }
    /// A lock, not a tick: the tick with a ring is the "chosen" mark of the look tiles.
    private func fact(_ text: String) -> some View {
        Label { Text(text) } icon: { Image(systemName: "lock.shield.fill").foregroundStyle(Theme.keys) }
    }
}
