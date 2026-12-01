import SwiftUI

/// The bottom of a settings page that works on a draft (since 0.4 the shared `SettingsButtons`): "Done" while nothing
/// changed; "Cancel" and "Save" once something changed. Escape = Cancel; Return or Command-S = Save.
struct DraftBar: View {
    let changed: Bool
    let idPrefix: String            // "look" or "safety"
    let cancel: () -> Void
    let save: () -> Void
    var body: some View {
        SettingsButtons(changed: changed, cancel: cancel, save: save, idPrefix: idPrefix)
            .background(Button("", action: save).keyboardShortcut("s", modifiers: .command).opacity(0).frame(width: 0, height: 0).disabled(!changed))
            .padding(.horizontal, 12).padding(.vertical, 6)
    }
}
