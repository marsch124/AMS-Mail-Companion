import SwiftUI
import MailCompanionCore

struct SafetyPane: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                Toggle("Safe mode", isOn: $model.settings.safeMode).tint(Theme.conversation).accessibilityIdentifier("safety-safe-mode")
                Text("Read only: nothing is moved, sent or changed while this is on.").font(.callout).foregroundStyle(.secondary)
            }
            Section("Always true") {
                fact("Nothing is ever deleted for real — Trash only")
                fact("Pictures in mails stay blocked until you allow them")
                fact("Passwords stay in the Keychain")
            }
        }
        .formStyle(.grouped)
        .accessibilityElement(children: .contain).accessibilityIdentifier("settings-safety")
    }
    private func fact(_ text: String) -> some View {
        Label { Text(text) } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.keys) }
    }
}
