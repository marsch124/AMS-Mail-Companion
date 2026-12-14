import SwiftUI
import AppKit
import MailCompanionCore

/// What the menu bar list does (0.6, the job AMS Mail Menu did before).
extension AppModel {
    var menuGroups: [MenuBarRules.SenderGroup] { MenuBarRules.groups(menuMail) }
    /// Mails not read in all Inboxes (not only the ones the list shows).
    var menuUnread: Int { waitingCounts.values.reduce(0, +) }
    var menuNewestUnread: Date? { menuMail.filter { !$0.isRead }.map(\.date).max() }

    /// Marks mails as read here at once, then on the server.
    func menuMarkRead(_ messages: [MailMessage]) {
        guard !settings.safeMode else { tell("Safe mode is on — nothing is changed or sent.", .warning, action: .turnOffSafeMode); return }
        let unread = messages.filter { !$0.isRead }
        guard !unread.isEmpty else { return }
        try? store.save(messages: unread.map { var x = $0; x.isRead = true; return x }); reload()
        guard !isDemo else { return }
        changeOnServer(.read, true, unread)       // 0.21: checked, kept and tried again when the server does not take it
    }

    /// Archive from the menu bar: the mails of this conversation that sit in that Inbox, like A in the window.
    /// The window's open mail stays where it is.
    func menuPutAway(_ m: MailMessage) {
        guard !settings.safeMode else { tell("Safe mode is on — nothing is changed or sent.", .warning, action: .turnOffSafeMode); return }
        guard let target = folder(.archive, account: m.accountID) else {
            tell("\(account(m.accountID)?.name ?? "This account") has no Archive folder yet — press \(settings.key(for: .checkNow)?.label ?? "C") to check for mail.", .warning, action: .checkAgain); return }
        let here = ((try? store.messages(inFolder: m.folderID)) ?? []).filter { $0.threadID == m.threadID }
        move(here.isEmpty ? [m] : here, to: target, words: "Archived", keepSelection: true)
    }

    /// Opens the window at this mail.
    func show(message m: MailMessage) {
        if goingThrough { goingThrough = false }
        personFilter = nil; searchFilters = SearchQuery(); sentenceTyped = nil; sentenceLine = nil; searchText = ""
        selectedFolderID = m.folderID; reload()
        select(conversationID: m.threadID)
        showMainWindow()
    }

    /// Go through the Inbox with the most mail waiting, in the window.
    func goThroughFromMenu() {
        if AppLock.shared.covers(enabled: settings.appLock) { showMainWindow(); return }   // 0.21 review: locked → only the lock screen
        let inbox = folders.filter { $0.role == .inbox }.max { (waitingCounts[$0.id] ?? 0) < (waitingCounts[$1.id] ?? 0) }
        if let inbox, selectedFolderID != inbox.id { select(folderID: inbox.id) }
        if !goingThrough && canPerform(.goThrough) { perform(.goThrough) }
        showMainWindow()
    }

    /// Brings the main window to the front, or opens a new one when it was closed.
    func showMainWindow() {
        NSApp.activate()
        if let w = NSApp.windows.first(where: { $0.identifier?.rawValue.hasPrefix("main") == true && ($0.isVisible || $0.isMiniaturized) }) {
            if w.isMiniaturized { w.deminiaturize(nil) }
            w.makeKeyAndOrderFront(nil)
        } else if let open = openMainWindowAction { open() }
        else if let url = URL(string: "amsmailcompanion://open") { NSWorkspace.shared.open(url) }
    }

    func showSettingsWindow() {
        NSApp.activate()
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
    }
}
