import SwiftUI
import MailCompanionCore

struct LookPane: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        Form {
            Picker("Lines of preview in the list", selection: $model.settings.previewLines) {
                ForEach([0, 1, 2], id: \.self) { Text($0 == 0 ? "None" : "\($0)").tag($0) }
            }
            .pickerStyle(.segmented).accessibilityIdentifier("look-preview-lines")
            Toggle("Hide the folder column", isOn: $model.settings.foldersHidden).accessibilityIdentifier("look-hide-folders")
            Picker("Seconds to undo", selection: $model.settings.undoSeconds) {
                ForEach([5, 10, 20, 30], id: \.self) { Text("\($0)").tag($0) }
            }
            .pickerStyle(.segmented).accessibilityIdentifier("look-undo-seconds")
            Text("Undo is offered after a move, and while a mail waits to be sent. Changes here apply at once.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
        .accessibilityElement(children: .contain).accessibilityIdentifier("settings-look")
    }
}
