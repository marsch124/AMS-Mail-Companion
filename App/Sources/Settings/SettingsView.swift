import SwiftUI
import MailCompanionCore

/// The Mac Settings window: a symbol AND a word on every tab; the version at the bottom of each.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        TabView {
            page(AccountsPane()).tabItem { Label("Accounts", systemImage: "person.crop.circle") }
            page(KeysPane()).tabItem { Label("Keys", systemImage: "keyboard") }
            page(LookPane()).tabItem { Label("Look", systemImage: "paintpalette") }
            page(SafetyPane()).tabItem { Label("Safety", systemImage: "lock.shield") }
            page(FilingPane()).tabItem { Label("Filing", systemImage: "folder.badge.plus") }
            page(BlockedPane()).tabItem { Label("Blocked", systemImage: "hand.raised") }
            page(AnswersPane()).tabItem { Label("Answers", systemImage: "text.bubble") }
            page(GuideView()).tabItem { Label("How it works", systemImage: "questionmark.circle") }
            page(WhatsNewView()).tabItem { Label("What's new", systemImage: "sparkles") }
        }
        .id(model.settings.look)   // a new look redraws Settings too
        .frame(width: 680, height: 560)
    }

    private func page<C: View>(_ content: C) -> some View {
        VStack(spacing: 0) {
            content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Divider()
            Text(AppVersion.line).font(.caption).foregroundStyle(.secondary)
                .padding(.vertical, 4).accessibilityIdentifier("settings-version")
        }
    }
}

enum AppVersion {
    /// "AMS Mail Companion 0.1 (1)", read from the bundle.
    static var line: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "0.1", b = info?["CFBundleVersion"] as? String ?? "1"
        return "AMS Mail Companion \(v) (\(b))"
    }
}

/// The Keys tab: the key editor of the keys lane.
struct KeysPane: View {
    var body: some View { KeyEditorView().accessibilityIdentifier("settings-keys") }
}
