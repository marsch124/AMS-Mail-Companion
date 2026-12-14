import SwiftUI
import AppKit
import MailCompanionCore

/// 0.17 on the Mac: the lock around the window, and the question before a link that may fool.

/// Shows the lock screen instead of the window while the app is locked.
struct LockGate<Content: View>: View {
    @Environment(AppModel.self) private var model
    @State private var lock = AppLock.shared
    @ViewBuilder var content: () -> Content
    var body: some View {
        let covered = lock.locked || (!lock.started && model.settings.appLock)
        Group {
            if covered { LockScreen() } else { content() }
        }
        .onAppear { lock.appStarted(enabled: model.settings.appLock) }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in lock.left() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            lock.returned(enabled: model.settings.appLock, after: 60)
        }
    }
}

@MainActor enum LinkGuard {
    /// true = the user chose "Open anyway".
    static func confirm(_ w: LinkCheckRules.Warning, url: URL) -> Bool {
        let a = NSAlert()
        a.alertStyle = .warning
        a.messageText = "Check this link before you open it"
        a.informativeText = w.reason + "\n\nThis link goes to:\n" + url.absoluteString
        a.addButton(withTitle: "Don't open")
        a.addButton(withTitle: "Open anyway")
        return a.runModal() == .alertSecondButtonReturn
    }
    /// For links in a mail's plain text: asks only when something looks wrong; otherwise the system opens it as before.
    static func action(for url: URL) -> OpenURLAction.Result {
        // 0.21: a mail link opens with the address (and subject) only — never extra copies, a ready text or a file.
        if url.scheme?.lowercased() == "mailto" { NSWorkspace.shared.open(LinkRules.safeToOpen(url)); return .handled }
        guard let w = LinkCheckRules.warning(text: nil, url: url) else { return .systemAction }
        DispatchQueue.main.async { if confirm(w, url: url) { NSWorkspace.shared.open(url) } }
        return .handled
    }
}
