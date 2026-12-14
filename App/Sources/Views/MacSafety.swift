import SwiftUI
import AppKit
import MailCompanionCore

/// 0.17 on the Mac: the lock around the window, and the question before a link that may fool.

/// Shows the lock screen instead of the window while the app is locked. Wraps the main window, every Write window and
/// Settings (and so every sheet inside them: a sheet goes away with the content it belongs to). The menu bar list asks
/// `AppLock` itself. `asksCloud`: the one window that shows "Your other device wants to …" (the main window).
struct LockGate<Content: View>: View {
    @Environment(AppModel.self) private var model
    @State private var lock = AppLock.shared
    var asksCloud = false
    @ViewBuilder var content: () -> Content
    var body: some View {
        Group {
            if lock.covers(enabled: model.settings.appLock) { LockScreen() }
            else if asksCloud { content().modifier(CloudQuestionAlert()) }
            else { content() }
        }
        .onAppear { lock.appStarted(enabled: model.settings.appLock); MacLockWatch.start(model) }
    }
}

/// 0.21: one watcher for the whole app (not one per window). Away from the app for more than a minute → locked when it
/// comes back; the screen sleeps or locks, the Mac sleeps or wakes, another user takes over → locked at once.
@MainActor enum MacLockWatch {
    private static var started = false
    static func start(_ model: AppModel) {
        guard !started else { return }
        started = true
        let enabled = { [weak model] in model?.settings.appLock ?? false }
        let now: (Notification) -> Void = { _ in MainActor.assumeIsolated { AppLock.shared.lockNow(enabled: enabled()) } }
        let ws = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification,
                     NSWorkspace.sessionDidResignActiveNotification] {
            ws.addObserver(forName: name, object: nil, queue: .main, using: now)
        }
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main, using: now)
        NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { AppLock.shared.left() }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { AppLock.shared.returned(enabled: enabled(), after: 60) }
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
