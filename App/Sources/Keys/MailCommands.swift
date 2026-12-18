import SwiftUI
import MailCompanionCore

/// The words of a menu line whose key is not a real menu shortcut: "Reply  (R)" — 0.21: in brackets, so the lines do not look ragged.
enum MenuWords {
    static func line(_ a: MailAction, _ settings: AppSettings) -> String {
        guard let k = KeyRules.key(for: a, in: settings) else { return a.title }
        return "\(a.title)  (\(k.label))"
    }
}

/// A real menu line for one action. Keys with ⌘ are real shortcuts; a single letter would steal typing,
/// so it is shown as text after the words: "Reply  (R)".
private struct ActionMenuItem: View {
    let model: AppModel
    let action: MailAction
    var body: some View {
        let key = KeyRules.key(for: action, in: model.settings)
        let line = Button { model.perform(action) } label: {
            Text(key.map { $0.command && action != .showKeys ? action.title : MenuWords.line(action, model.settings) } ?? action.title)
        }
        .disabled(!model.canPerform(action) || AppLock.shared.covers(enabled: model.settings.appLock))   // 0.21 review: nothing while locked
        // 0.15.3: ⇧⌘? is the Mac's own key for its Help menu, so it is caught by the key monitor, not by a menu shortcut.
        if let key, key.command, action != .showKeys, let equivalent = Self.equivalent(for: key) {
            line.keyboardShortcut(equivalent.0, modifiers: equivalent.1)
        } else { line }
    }

    static func equivalent(for k: KeyStroke) -> (KeyEquivalent, EventModifiers)? {
        let names: [String: KeyEquivalent] = ["return": .return, "escape": .escape, "delete": .delete, "up": .upArrow, "down": .downArrow,
                                              "left": .leftArrow, "right": .rightArrow, "space": .space, "tab": .tab]
        let key: KeyEquivalent
        if let n = names[k.key] { key = n } else if let c = k.key.first, k.key.count == 1 { key = KeyEquivalent(c) } else { return nil }
        var m: EventModifiers = []
        if k.command { m.insert(.command) }; if k.shift { m.insert(.shift) }; if k.option { m.insert(.option) }; if k.control { m.insert(.control) }
        return (key, m)
    }
}

struct MailCommands: Commands {
    let model: AppModel
    private func item(_ a: MailAction) -> some View { ActionMenuItem(model: model, action: a) }

    var body: some Commands {
        CommandMenu("Mail") {
            item(.newMail); item(.reply); item(.replyAll); item(.forward)
            Divider()
            item(.move); item(.putAway); item(.trash); item(.paragonTask); item(.addToCalendar); item(.copyLink); item(.sendToSubscriptions)
            Divider()
            item(.star); item(.markUnread); item(.snooze); item(.remindIfNoReply)
            Divider()
            item(.fileSenderAlways); item(.blockSender); item(.unsubscribe)
            Divider()
            item(.undo)
        }
        CommandMenu("Go") {
            item(.search); item(.goToFolder); item(.nextConversation); item(.previousConversation)
            item(.everythingWithPerson); item(.goThrough); item(.statistics); item(.waitingList); item(.filesList)
            Divider()
            item(.switchAccount); item(.firstInbox); item(.secondInbox)
            Divider()
            item(.checkNow)
        }
        CommandGroup(after: .toolbar) {
            Divider()
            item(.toggleFolders); item(.loadPictures); item(.readingView)
        }
        // 0.21: no "New Window" on ⌘N (two menu lines on one key); ⌘N belongs to Write when a key set gives it.
        CommandGroup(replacing: .newItem) { }
        CommandGroup(replacing: .help) {
            item(.showKeys); item(.commandBox)
        }
    }
}
