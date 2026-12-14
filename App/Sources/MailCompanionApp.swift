import SwiftUI
import MailCompanionCore

@main
struct MailCompanionApp: App {
    /// `--demo` (and an app with no account yet) shows invented mail; nothing leaves the Mac.
    @State private var model: AppModel

    init() {
        let m = AppModel.start()
        _model = State(initialValue: m)
        // Picture mode: draws every screen into a folder without needing the display, then quits.
        if let dir = PictureMode.folder { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { Task { @MainActor in await PictureMode.run(into: dir) } } }
        // The menu bar envelope (0.6, what AMS Mail Menu did). Closing the window keeps the app and the envelope running.
        else { DispatchQueue.main.async { MenuBarController.shared.attach(m) } }
    }

    /// First start only: macOS remembers the size the user drags to afterwards.
    private var startSize: CGSize {
        let v = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame.size ?? CGSize(width: 1312, height: 820)
        let s = WindowRules.startSize(visibleWidth: v.width, visibleHeight: v.height)
        return CGSize(width: s.width, height: s.height)
    }

    var body: some Scene {
        WindowGroup("AMS Mail Companion", id: "main") {
            RootView()
                .environment(model)
                .frame(minWidth: 900, minHeight: 520)
                .onOpenURL { model.openLink($0) }                         // 0.21: not while locked
                .handlesExternalEvents(preferring: ["*"], allowing: ["*"])   // 0.21: a link uses the open window, never a new one
        }
        .handlesExternalEvents(matching: ["*"])
        .defaultSize(startSize)
        .commands { MailCommands(model: model) }
        WindowGroup("Write", id: "compose", for: String.self) { $id in
            if let id { LockGate { ComposeView(draftID: id) }.environment(model).id(model.effectiveLook).fontDesign(Theme.fontDesign) }
        }
        .handlesExternalEvents(matching: [])
        Settings { LockGate { SettingsView() }.environment(model) }
    }
}
