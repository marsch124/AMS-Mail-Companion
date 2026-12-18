import Foundation

/// A ready-made set of keys the user can switch to.
public enum KeyPreset: String, CaseIterable, Identifiable, Sendable {
    case companion, gmail, appleMail
    public var id: String { rawValue }
    public var title: String { switch self { case .companion: "Companion"; case .gmail: "Gmail"; case .appleMail: "Apple Mail" } }

    /// The full wish of the set (action → key). Actions not named keep the Companion default.
    var wanted: [MailAction: KeyStroke] {
        switch self {
        case .companion: return [:]
        case .gmail:
            return [.newMail: .init("c"), .reply: .init("r"), .replyAll: .init("a"), .forward: .init("f"), .putAway: .init("e"),
                    .move: .init("v"), .trash: .init("#"), .star: .init("s"), .search: .init("f", command: true),
                    .nextConversation: .init("j"), .previousConversation: .init("k"), .goToFolder: .init("g"),
                    .showKeys: .init("?", shift: true, command: true)]
        case .appleMail:
            // Only the ones Apple Mail really has: New Message, Reply, Reply All, Forward, Archive, Move to Trash,
            // Mark as Unread, Get New Mail, Search mailbox, Hide Sidebar, Flag.
            return [.newMail: .init("n", command: true), .reply: .init("r", command: true),
                    .replyAll: .init("r", shift: true, command: true), .forward: .init("f", shift: true, command: true),
                    .putAway: .init("a", command: true, control: true), .trash: .init("delete", command: true),
                    .markUnread: .init("u", shift: true, command: true), .checkNow: .init("n", shift: true, command: true),
                    .search: .init("f", command: true, option: true), .toggleFolders: .init("s", command: true, control: true),
                    .star: .init("l", shift: true, command: true)]
        }
    }
}

/// The rules for keys: turning a key press into a stroke, finding the action, clashes, what may be used, and storing.
/// A key stored as `KeyStroke("")` means "no key" (the action was given up for another).
public enum KeyRules {
    // MARK: Press → stroke

    public static func stroke(key: String, shift: Bool = false, command: Bool = false, option: Bool = false, control: Bool = false) -> KeyStroke {
        let named: [String: String] = [
            "return": "return", "enter": "return", "\r": "return", "\n": "return", "\u{3}": "return",
            "escape": "escape", "esc": "escape", "\u{1b}": "escape",
            "delete": "delete", "backspace": "delete", "\u{7f}": "delete", "\u{8}": "delete", "\u{F728}": "delete",
            "space": "space", " ": "space", "tab": "tab", "\t": "tab",
            "up": "up", "\u{F700}": "up", "down": "down", "\u{F701}": "down",
            "left": "left", "\u{F702}": "left", "right": "right", "\u{F703}": "right",
        ]
        let lower = key.lowercased()
        if let n = named[key] ?? named[lower] { return KeyStroke(n, shift: shift, command: command, option: option, control: control) }
        // 0.15.3: with Shift and Command held the Mac reports the key as "/", so ⇧⌘? arrives as ⇧⌘/.
        if lower == "/", shift, command { return KeyStroke("?", shift: true, command: true, option: option, control: control) }
        if lower == "?" { return KeyStroke("?", shift: true, command: command, option: option, control: control) }
        let isLetter = lower.count == 1 && lower.first!.isLetter
        // Symbols and digits: the character already says whether Shift was needed, so Shift is ignored.
        return KeyStroke(lower, shift: isLetter ? shift : false, command: command, option: option, control: control)
    }

    // MARK: Which key does an action have

    /// The key the action has now; nil when it has none.
    public static func key(for action: MailAction, in settings: AppSettings) -> KeyStroke? {
        guard let k = settings.key(for: action), !k.key.isEmpty else { return nil }
        return k
    }

    /// The action a stroke triggers. If two actions share it, the one the user changed wins, then list order.
    public static func action(for stroke: KeyStroke, in settings: AppSettings) -> MailAction? {
        let hits = MailAction.allCases.filter { key(for: $0, in: settings) == stroke }
        return hits.first { settings.keys[$0.rawValue] != nil } ?? hits.first
    }

    /// Strokes that more than one action uses.
    public static func clashes(in settings: AppSettings) -> [KeyStroke: [MailAction]] {
        var all: [KeyStroke: [MailAction]] = [:]
        for a in MailAction.allCases { if let k = key(for: a, in: settings) { all[k, default: []].append(a) } }
        return all.filter { $0.value.count > 1 }
    }

    // MARK: What may be used

    public static func isAllowed(_ stroke: KeyStroke, for action: MailAction? = nil) -> Bool {
        if stroke.key.isEmpty { return false }
        if stroke.key == "tab" && !stroke.command && !stroke.option && !stroke.control { return false }
        if stroke.command {
            let plain = !stroke.shift && !stroke.option && !stroke.control
            if plain, ["q", "w", "h", "m", "c", "v", "x", "a", "z"].contains(stroke.key) { return false }
            if plain, stroke.key == ",", action != .settings { return false }
            // 0.21: keys the Mac gives to every app (New, Find, Print, Save) — only Write may take ⌘N, only Search ⌘F.
            if plain, stroke.key == "n", action != .newMail { return false }
            if plain, stroke.key == "f", action != .search { return false }
            if plain, ["p", "s", "o"].contains(stroke.key) { return false }
            if stroke.key == "tab" || stroke.key == "space" { return false }
        }
        return true
    }

    /// Why a stroke is refused, in plain words (nil when allowed).
    public static func refusal(_ stroke: KeyStroke, for action: MailAction? = nil) -> String? {
        if isAllowed(stroke, for: action) { return nil }
        if stroke.key == "tab" { return "Tab is needed to move around the window. Please press another key." }
        if stroke.command, !stroke.shift, !stroke.option, !stroke.control, stroke.key == "n" { return "⌘N can only be Write. Please press another key." }
        if stroke.command, !stroke.shift, !stroke.option, !stroke.control, stroke.key == "f" { return "⌘F can only be Search. Please press another key." }
        return "\(stroke.label) is used by the Mac itself. Please press another key."
    }

    // MARK: Storing

    /// Gives the action this key. Equal to the standard key = nothing is stored. nil = back to the standard key.
    public static func setKey(_ stroke: KeyStroke?, for action: MailAction, in settings: inout AppSettings) {
        if let stroke, stroke != MailAction.defaultKeys[action] { settings.keys[action.rawValue] = stroke }
        else { settings.keys[action.rawValue] = nil }
    }

    /// The action keeps no key at all.
    public static func unbind(_ action: MailAction, in settings: inout AppSettings) { settings.keys[action.rawValue] = KeyStroke("") }

    public static func reset(_ action: MailAction, in settings: inout AppSettings) { settings.keys[action.rawValue] = nil }

    public static func reset(in settings: inout AppSettings) { settings.keys = [:] }

    public static func isChanged(_ action: MailAction, in settings: AppSettings) -> Bool { settings.keys[action.rawValue] != nil }

    // MARK: Ready sets

    /// Replaces the user's keys with a set. Actions the set does not name keep their standard key, unless the set
    /// uses that key itself: then they go without a key, so nothing clashes.
    public static func apply(_ preset: KeyPreset, in settings: inout AppSettings) {
        let wanted = preset.wanted
        var keys: [String: KeyStroke] = [:]
        for (a, k) in wanted where k != MailAction.defaultKeys[a] { keys[a.rawValue] = k }
        let used = Set(wanted.values)
        for a in MailAction.allCases where wanted[a] == nil {
            if let d = MailAction.defaultKeys[a], used.contains(d) { keys[a.rawValue] = KeyStroke("") }
        }
        settings.keys = keys
    }

    /// The set the keys equal right now, if any.
    public static func currentPreset(in settings: AppSettings) -> KeyPreset? {
        KeyPreset.allCases.first { p in var s = AppSettings(); apply(p, in: &s); return s.keys == settings.keys }
    }

    // MARK: Menus, sheets, the box

    /// The actions grouped as the menus are.
    public static let groups: [(title: String, actions: [MailAction])] = [
        ("Mail", [.newMail, .reply, .replyAll, .forward, .move, .fileSenderAlways, .putAway, .trash, .paragonTask, .addToCalendar, .copyLink, .sendToSubscriptions, .star, .markUnread, .snooze, .remindIfNoReply, .undo, .blockSender, .unsubscribe]),
        ("Go", [.search, .goToFolder, .goThrough, .nextConversation, .previousConversation, .openConversation, .back, .everythingWithPerson, .switchAccount, .firstInbox, .secondInbox, .checkNow, .statistics, .waitingList, .filesList]),
        ("View", [.toggleFolders, .loadPictures, .readingView]),
        ("Help", [.commandBox, .showKeys, .settings]),
    ]

    /// The "All keys" window: small topic cards, each action in exactly one (tested).
    public static let cardGroups: [(title: String, actions: [MailAction])] = [
        ("Write & reply", [.newMail, .reply, .replyAll, .forward]),
        ("File & sort", [.move, .fileSenderAlways, .putAway, .trash]),
        ("Mark & undo", [.star, .markUnread, .snooze, .remindIfNoReply, .undo]),
        ("Tasks & blocking", [.paragonTask, .addToCalendar, .copyLink, .sendToSubscriptions, .blockSender, .unsubscribe]),
        ("Go & find", [.search, .goToFolder, .goThrough, .everythingWithPerson, .statistics, .waitingList, .filesList]),
        ("Move around", [.nextConversation, .previousConversation, .openConversation, .back]),
        ("Accounts & mail", [.switchAccount, .firstInbox, .secondInbox, .checkNow]),
        ("View & help", [.toggleFolders, .loadPictures, .readingView, .commandBox, .showKeys, .settings]),
    ]

    /// The Command-K box: every typed word must start a word of the title; then words found inside a word.
    public static func filter(_ query: String) -> [MailAction] {
        let words = query.lowercased().split(whereSeparator: { $0 == " " }).map(String.init)
        if words.isEmpty { return MailAction.allCases }
        func titleWords(_ a: MailAction) -> [String] { a.title.lowercased().split(separator: " ").map(String.init) }
        let first = MailAction.allCases.filter { a in let t = titleWords(a); return words.allSatisfy { w in t.contains { $0.hasPrefix(w) } } }
        let second = MailAction.allCases.filter { a in
            !first.contains(a) && words.allSatisfy { a.title.lowercased().contains($0) }
        }
        return first + second
    }
}

public extension KeyRules {
    /// A plain up or down arrow walks the mail list: previous / next conversation. Nil for anything else.
    static func arrowAction(for stroke: KeyStroke) -> MailAction? {
        guard !stroke.shift, !stroke.command, !stroke.option, !stroke.control else { return nil }
        switch stroke.key { case "down": return .nextConversation; case "up": return .previousConversation; default: return nil }
    }
}
