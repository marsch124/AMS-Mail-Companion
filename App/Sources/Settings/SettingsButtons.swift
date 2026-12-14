import SwiftUI

/// The buttons at the bottom right of a Settings page (new in 0.4, his note "Cancel feels off — it could be named Done").
/// Nothing changed: one full-colour "Done" that closes Settings. Something changed: "Cancel" (puts it back) and "Save".
/// Escape = Cancel while something changed, else it closes Settings like Done.
struct SettingsButtons: View {
    let changed: Bool
    var tint: Color = Theme.list
    let cancel: () -> Void
    let save: () -> Void
    var idPrefix = "settings"
    var body: some View {
        HStack(spacing: 8) {
            Spacer()
            if changed {
                Button("Cancel", action: cancel).keyboardShortcut(.cancelAction).accessibilityIdentifier("\(idPrefix)-cancel")
                Button("Save", action: save).buttonStyle(FilledButtonStyle(color: tint)).keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("\(idPrefix)-save")
            } else {
                Button("Done") { SettingsButtons.closeSettings() }.buttonStyle(FilledButtonStyle(color: tint))
                    .keyboardShortcut(.defaultAction).accessibilityIdentifier("\(idPrefix)-done")
                Button("") { SettingsButtons.closeSettings() }.keyboardShortcut(.cancelAction).frame(width: 0, height: 0).opacity(0)
                    .accessibilityHidden(true)
            }
        }
    }

    /// Closes the Settings window (the window that holds this page).
    @MainActor static func closeSettings() {
        let w = NSApp.keyWindow
        if w?.identifier?.rawValue.contains("Settings") == true || w?.title.contains("Settings") == true || w?.title.contains("General") == true { w?.performClose(nil) }
        else { NSApp.windows.first { $0.identifier?.rawValue == "com_apple_SwiftUI_Settings_window" }?.performClose(nil) ?? w?.performClose(nil) }
    }
}
