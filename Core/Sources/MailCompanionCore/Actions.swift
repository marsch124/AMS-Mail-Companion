import Foundation

/// Everything the user can do. Buttons, menu lines, the Command-K box and the keys all go through this list,
/// so a key and its button can never disagree. A new action = a new case here + a title + a default key.
public enum MailAction: String, Codable, CaseIterable, Sendable, Identifiable {
    case reply, replyAll, forward, newMail
    case move, putAway, trash, paragonTask
    case star, markUnread
    case search, goToFolder, commandBox, showKeys
    case nextConversation, previousConversation, openConversation, back
    case undo, toggleFolders, checkNow, loadPictures, everythingWithPerson, settings
    case goThrough, blockSender, unsubscribe, statistics      // new in 0.2
    case fileSenderAlways                                     // new in 0.3
    case switchAccount, firstInbox, secondInbox               // new in 0.5
    case addToCalendar                                        // new in 0.7
    case snooze, remindIfNoReply, readingView, filesList, waitingList   // new in 0.17
    case copyLink                                             // new in 0.23
    case sendToSubscriptions                                  // new in 0.24
    public var id: String { rawValue }

    /// The word on the button — plain words, no mail jargon.
    public var title: String {
        switch self {
        case .reply: "Reply"; case .replyAll: "Reply to all"; case .forward: "Forward"; case .newMail: "Write"
        case .move: "Move"; case .putAway: "Archive"; case .trash: "Trash"; case .paragonTask: "PARAGON task"
        case .star: "Star"; case .markUnread: "Mark not read"
        case .search: "Search"; case .goToFolder: "Go to folder"; case .commandBox: "Do anything"; case .showKeys: "Show all keys"
        case .nextConversation: "Next"; case .previousConversation: "Previous"; case .openConversation: "Open"; case .back: "Back"
        case .undo: "Undo"; case .toggleFolders: "Hide or show folders"; case .checkNow: "Check for mail now"
        case .loadPictures: "Load pictures"; case .everythingWithPerson: "Everything with this person"; case .settings: "Settings"
        case .goThrough: "Go through"; case .blockSender: "Block sender"; case .unsubscribe: "Unsubscribe"; case .statistics: "Statistics"
        case .fileSenderAlways: "Always file this sender"
        case .switchAccount: "Switch account"; case .firstInbox: "First account's Inbox"; case .secondInbox: "Second account's Inbox"
        case .addToCalendar: "Add to calendar"
        case .snooze: "Snooze"; case .remindIfNoReply: "Remind me if no reply"; case .readingView: "Reading view"
        case .filesList: "All files"; case .waitingList: "Waiting for a reply"
        case .copyLink: "Copy link"
        case .sendToSubscriptions: "Send to Subscriptions"
        }
    }

    /// The SF Symbol beside the word.
    public var symbol: String {
        switch self {
        case .reply: "arrowshape.turn.up.left"; case .replyAll: "arrowshape.turn.up.left.2"; case .forward: "arrowshape.turn.up.right"
        case .newMail: "square.and.pencil"; case .move: "folder"; case .putAway: "archivebox"; case .trash: "trash"
        case .paragonTask: "checkmark.square"; case .star: "star"; case .markUnread: "envelope.badge"   // 0.21: one sign everywhere
        case .search: "magnifyingglass"; case .goToFolder: "folder.badge.gearshape"; case .commandBox: "command"; case .showKeys: "keyboard"
        case .nextConversation: "chevron.down"; case .previousConversation: "chevron.up"; case .openConversation: "return"; case .back: "chevron.left"
        case .undo: "arrow.uturn.backward"; case .toggleFolders: "sidebar.left"; case .checkNow: "arrow.clockwise"
        case .loadPictures: "photo"; case .everythingWithPerson: "person.crop.rectangle.stack"; case .settings: "gearshape"
        case .goThrough: "rectangle.stack"; case .blockSender: "hand.raised"; case .unsubscribe: "envelope.badge.shield.half.filled"; case .statistics: "chart.bar"
        case .fileSenderAlways: "folder.badge.plus"
        case .switchAccount: "arrow.left.arrow.right"; case .firstInbox: "1.circle"; case .secondInbox: "2.circle"
        case .addToCalendar: "calendar.badge.plus"
        case .snooze: "moon.zzz"; case .remindIfNoReply: "bell.badge"; case .readingView: "text.justify.leading"
        case .filesList: "paperclip"; case .waitingList: "hourglass"
        case .copyLink: "doc.on.doc"   // two sheets = copy; the chain link already means the "Careful:" link question
        case .sendToSubscriptions: "arrow.up.forward.app"   // "open in another app"; paperplane already means the Sent folder
        }
    }
}

/// One key press: a key plus held keys. "r", "shift+r", "cmd+k", "/", "return", "escape", "delete".
public struct KeyStroke: Codable, Hashable, Sendable {
    public var key: String             // lower case: "r", "/", "?", "return", "escape", "delete", "down", "up"
    public var shift = false, command = false, option = false, control = false
    public init(_ key: String, shift: Bool = false, command: Bool = false, option: Bool = false, control: Bool = false) {
        self.key = key.lowercased(); self.shift = shift; self.command = command; self.option = option; self.control = control
    }
    /// What is printed beside a button: "R", "⇧R", "⌘K".
    public var label: String {
        let names = ["return": "↩", "escape": "esc", "delete": "⌫", "down": "↓", "up": "↑", "space": "space"]
        return (control ? "⌃" : "") + (option ? "⌥" : "") + (shift ? "⇧" : "") + (command ? "⌘" : "") + (names[key] ?? key.uppercased())
    }
}

public extension MailAction {
    /// The starting keys: the first letter of the word; Shift = "the bigger version".
    /// 0.21: Search is ⌘F — "/" needs Shift on a Swedish keyboard.
    static let defaultKeys: [MailAction: KeyStroke] = [
        .reply: .init("r"), .replyAll: .init("r", shift: true), .forward: .init("f"), .newMail: .init("n"),
        .move: .init("m"), .putAway: .init("a"), .trash: .init("delete"), .paragonTask: .init("t"),
        .star: .init("s"), .markUnread: .init("u"),
        .search: .init("f", command: true), .goToFolder: .init("g"), .commandBox: .init("k", command: true), .showKeys: .init("?", shift: true, command: true),
        .nextConversation: .init("j"), .previousConversation: .init("k"), .openConversation: .init("return"), .back: .init("escape"),
        .undo: .init("z"), .toggleFolders: .init("h"), .checkNow: .init("c"), .loadPictures: .init("p"),
        .everythingWithPerson: .init("e"), .settings: .init(",", command: true),
        .goThrough: .init("g", shift: true), .blockSender: .init("b"), .unsubscribe: .init("u", shift: true), .statistics: .init("s", shift: true),
        .fileSenderAlways: .init("m", shift: true),
        .switchAccount: .init("i"), .firstInbox: .init("1", command: true), .secondInbox: .init("2", command: true),
        .addToCalendar: .init("c", shift: true),
        .snooze: .init("z", shift: true), .remindIfNoReply: .init("w"), .readingView: .init("v"),
        .filesList: .init("f", shift: true), .waitingList: .init("w", shift: true),
        .copyLink: .init("l"),                                    // 0.23: L for Link (free in all three key sets)
        .sendToSubscriptions: .init("l", shift: true),            // 0.24: ⇧S is Statistics, so ⇧L (Link, the bigger version); free in all three key sets
    ]
}
