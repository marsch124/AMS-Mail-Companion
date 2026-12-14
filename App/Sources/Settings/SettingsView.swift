import SwiftUI
import MailCompanionCore

/// The Mac Settings window: a symbol AND a word on every tab; the version at the bottom of each.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.settingsTab) {
            page(AccountsPane()).tabItem { Label("Accounts", systemImage: "person.crop.circle") }.tag("accounts")
            page(KeysPane()).tabItem { Label("Keys", systemImage: "keyboard") }.tag("keys")
            page(LookPane()).tabItem { Label("Look", systemImage: "paintpalette") }.tag("look")
            page(MenuBarPane()).tabItem { Label("Menu bar", systemImage: "menubar.rectangle") }.tag("menubar")
            page(SafetyPane()).tabItem { Label("Safety", systemImage: "shield.lefthalf.filled") }.tag("safety")
            page(SecurityPane()).tabItem { Label("Security", systemImage: "lock.fill") }.tag("security")
            page(FilingPane()).tabItem { Label("Filing", systemImage: "folder.badge.plus") }.tag("filing")
            page(BlockedPane()).tabItem { Label("Blocked", systemImage: "hand.raised") }.tag("blocked")
            page(AnswersPane()).tabItem { Label("Answers", systemImage: "text.bubble") }.tag("answers")
            page(GuideView()).tabItem { Label("How it works", systemImage: "questionmark.circle") }.tag("guide")
            page(WhatsNewView()).tabItem { Label("What's new", systemImage: "sparkles") }.tag("whatsnew")
        }
        .id(model.effectiveLook)   // a new look redraws Settings too
        .frame(width: 760, height: 560)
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
