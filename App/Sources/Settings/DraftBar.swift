import SwiftUI

/// Cancel and Save at the bottom right of a settings page that works on a draft.
/// Save is the full-colour main button, off until something changed. Escape = Cancel; Return or Command-S = Save.
struct DraftBar: View {
    let changed: Bool
    let idPrefix: String            // "look" or "safety"
    let cancel: () -> Void
    let save: () -> Void
    var body: some View {
        HStack(spacing: 8) {
            Spacer()
            Button("Cancel", action: cancel)
                .keyboardShortcut(.cancelAction).accessibilityIdentifier("\(idPrefix)-cancel")
            Button("Save", action: save)
                .buttonStyle(.borderedProminent).tint(Theme.list)
                .keyboardShortcut(.defaultAction).disabled(!changed).accessibilityIdentifier("\(idPrefix)-save")
                .background(Button("", action: save).keyboardShortcut("s", modifiers: .command).opacity(0).frame(width: 0, height: 0).disabled(!changed))
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
    }
}
