import SwiftUI
import MailCompanionCore

@main
struct MailCompanionApp: App {
    /// `--demo` (and an app with no account yet) shows invented mail; nothing leaves the Mac.
    @State private var model = AppModel(demo: true)

    var body: some Scene {
        WindowGroup("AMS Mail Companion", id: "main") {
            RootView()
                .environment(model)
                .frame(minWidth: 900, minHeight: 520)
                .onOpenURL { model.open(url: $0) }
        }
        .commands { MailCommands(model: model) }
        WindowGroup("Write", id: "compose", for: String.self) { $id in
            if let id { ComposeView(draftID: id).environment(model) }
        }
        Settings { SettingsView().environment(model) }
    }
}
