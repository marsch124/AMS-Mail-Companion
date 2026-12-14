import Foundation

// The shared words of the app. Every lane builds on these types — change them only on main.

public enum AccountKind: String, Codable, Sendable, CaseIterable { case icloud, gmail, other }

/// One mail account. The password is NOT here: it lives in the Keychain under `id`.
public struct MailAccount: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String            // "iCloud", "Gmail"
    public var address: String         // invented in tests: "martin@example.com"
    public var kind: AccountKind
    public var colourHex: String       // each account has its own colour
    public var imapHost: String, imapPort: Int
    public var smtpHost: String, smtpPort: Int
    public var username: String
    /// The name mails go out under ("Anna Berg"). Optional so an older settings file still loads.
    public var personName: String?
    public init(id: String = UUID().uuidString, name: String, address: String, kind: AccountKind, colourHex: String,
                imapHost: String, imapPort: Int = 993, smtpHost: String, smtpPort: Int = 587, username: String? = nil) {
        self.id = id; self.name = name; self.address = address; self.kind = kind; self.colourHex = colourHex
        self.imapHost = imapHost; self.imapPort = imapPort; self.smtpHost = smtpHost; self.smtpPort = smtpPort
        self.username = username ?? address
    }
    public static func icloud(address: String) -> MailAccount {
        .init(name: "iCloud", address: address, kind: .icloud, colourHex: "#2F6FDE", imapHost: "imap.mail.me.com", smtpHost: "smtp.mail.me.com")
    }
    public static func gmail(address: String) -> MailAccount {
        .init(name: "Gmail", address: address, kind: .gmail, colourHex: "#D9542B", imapHost: "imap.gmail.com", smtpHost: "smtp.gmail.com")
    }
}

public enum FolderRole: String, Codable, Sendable { case inbox, sent, drafts, trash, archive, junk, other }

public struct MailFolder: Codable, Hashable, Sendable, Identifiable {
    public var accountID: String
    public var path: String            // the server's full path, e.g. "Leisure/Travel 2027"
    public var role: FolderRole
    public var delimiter: String
    public var id: String { accountID + "|" + path }
    /// The name as people read it: the server writes letters outside plain English in its own code ("&A6k- Legacy" = "Ω Legacy").
    public var name: String { MailboxNames.readable(path.components(separatedBy: delimiter).last ?? path) }
    /// The folders above this one, e.g. ["Leisure"], readable.
    public var parents: [String] { path.components(separatedBy: delimiter).dropLast().map(MailboxNames.readable) }
    public init(accountID: String, path: String, role: FolderRole = .other, delimiter: String = "/") {
        self.accountID = accountID; self.path = path; self.role = role; self.delimiter = delimiter
    }
}

public struct Person: Codable, Hashable, Sendable {
    public var name: String
    public var address: String
    public init(name: String = "", address: String) { self.name = name; self.address = address }
    /// What the screen shows: the name, or the part before @.
    public var display: String { name.isEmpty ? (address.components(separatedBy: "@").first ?? address) : name }
}

/// One mail as the list and the conversation need it. The text itself is a `MailBody`, fetched when opened.
public struct MailMessage: Codable, Hashable, Sendable, Identifiable {
    public var accountID: String
    public var folderPath: String
    public var uid: UInt32
    public var messageID: String       // the Message-ID header; the same mail keeps it when it moves
    public var inReplyTo: String?
    public var references: [String]
    public var threadID: String        // filled by `Threading`; mails of one conversation share it
    public var subject: String
    public var from: Person
    public var to: [Person]
    public var cc: [Person]
    public var date: Date
    public var isRead: Bool
    public var isStarred: Bool
    public var isAnswered: Bool
    public var hasAttachment: Bool
    public var preview: String         // the first new words, quotes cut away
    /// The mail's own List-Unsubscribe header, as sent ("<mailto:…>, <https://…>"); nil when it has none.
    public var unsubscribe: String?
    /// True when the sender allows the one-click way (List-Unsubscribe-Post).
    public var unsubscribeOneClick: Bool?
    /// The mail's size in bytes (RFC822.SIZE); nil until the server has told us.
    public var size: Int?
    /// 0.21: the Reply-To address when it is not the From address; nil otherwise.
    public var replyTo: String?
    /// 0.21: what the user's own mail server found when it checked the sender (its Authentication-Results lines).
    public var authResults: String?
    public var id: String { "\(accountID)|\(folderPath)|\(uid)" }
    public var folderID: String { accountID + "|" + folderPath }
    public init(accountID: String, folderPath: String, uid: UInt32, messageID: String, inReplyTo: String? = nil,
                references: [String] = [], threadID: String = "", subject: String, from: Person, to: [Person] = [],
                cc: [Person] = [], date: Date, isRead: Bool = false, isStarred: Bool = false, isAnswered: Bool = false,
                hasAttachment: Bool = false, preview: String = "", unsubscribe: String? = nil, unsubscribeOneClick: Bool? = nil, size: Int? = nil,
                replyTo: String? = nil, authResults: String? = nil) {
        self.accountID = accountID; self.folderPath = folderPath; self.uid = uid; self.messageID = messageID
        self.inReplyTo = inReplyTo; self.references = references; self.threadID = threadID; self.subject = subject
        self.from = from; self.to = to; self.cc = cc; self.date = date; self.isRead = isRead; self.isStarred = isStarred
        self.isAnswered = isAnswered; self.hasAttachment = hasAttachment; self.preview = preview; self.size = size
        self.unsubscribe = unsubscribe; self.unsubscribeOneClick = unsubscribeOneClick
        self.replyTo = replyTo; self.authResults = authResults
    }
}

public struct MailAttachment: Codable, Hashable, Sendable, Identifiable {
    public var id: String              // the part number on the server
    public var filename: String
    public var mimeType: String
    public var size: Int
    public init(id: String, filename: String, mimeType: String, size: Int) {
        self.id = id; self.filename = filename; self.mimeType = mimeType; self.size = size
    }
}

public struct MailBody: Codable, Hashable, Sendable {
    public var text: String            // plain text (made from the HTML when the mail has none)
    public var html: String?
    public var attachments: [MailAttachment]
    public init(text: String, html: String? = nil, attachments: [MailAttachment] = []) {
        self.text = text; self.html = html; self.attachments = attachments
    }
}

/// A conversation: the mails that belong together, oldest first, each mail once.
public struct Conversation: Hashable, Sendable, Identifiable {
    public var id: String              // the threadID
    public var messages: [MailMessage] // oldest first
    public init(id: String, messages: [MailMessage]) { self.id = id; self.messages = messages.sorted { $0.date < $1.date } }
    public var subject: String { messages.first?.subject ?? "" }
    public var newest: MailMessage? { messages.last }
    public var people: [Person] { var seen = Set<String>(); return messages.map(\.from).filter { seen.insert($0.address.lowercased()).inserted } }
    public var hasUnread: Bool { messages.contains { !$0.isRead } }
    /// "6 messages, 3 people" — the header in words.
    public var summary: String {
        let m = messages.count, p = people.count
        return "\(m) message\(m == 1 ? "" : "s"), \(p) \(p == 1 ? "person" : "people")"
    }
}

/// A mail on its way out.
public struct OutgoingMail: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var accountID: String
    public var to: [Person], cc: [Person], bcc: [Person]
    public var subject: String
    public var text: String
    public var inReplyTo: String?
    public var references: [String]
    public var attachmentPaths: [String]
    public init(id: String = UUID().uuidString, accountID: String, to: [Person] = [], cc: [Person] = [], bcc: [Person] = [],
                subject: String = "", text: String = "", inReplyTo: String? = nil, references: [String] = [], attachmentPaths: [String] = []) {
        self.id = id; self.accountID = accountID; self.to = to; self.cc = cc; self.bcc = bcc; self.subject = subject
        self.text = text; self.inReplyTo = inReplyTo; self.references = references; self.attachmentPaths = attachmentPaths
    }
}

/// What a search asks for. `SearchQuery.parse` (logic lane) makes one from typed words.
public struct SearchQuery: Hashable, Sendable {
    public var words: String = ""
    public var from: String?
    public var after: Date?
    public var before: Date?
    public var hasAttachment: Bool = false
    public var folderID: String?
    public var accountID: String?
    /// 0.8: which part of a mail the words are looked for in (Everything, Subject, From, To). Alone it is no search.
    public var field: SearchField = .all
    public init(words: String = "") { self.words = words }
    public var isEmpty: Bool { words.trimmingCharacters(in: .whitespaces).isEmpty && from == nil && after == nil && before == nil && !hasAttachment && folderID == nil && accountID == nil }
}

/// 0.8 "Search in": the part of a mail the typed words are looked for in.
public enum SearchField: String, Codable, Sendable, CaseIterable, Identifiable {
    case all, subject, from, to
    public var id: String { rawValue }
    public var title: String { switch self { case .all: "Everything"; case .subject: "Subject"; case .from: "From"; case .to: "To" } }
}

/// 0.8 "Search in": all folders, or only the folder on show.
public enum SearchPlace: String, Codable, Sendable, CaseIterable, Identifiable {
    case allFolders, thisFolder
    public var id: String { rawValue }
    public var title: String { switch self { case .allFolders: "All folders"; case .thisFolder: "This folder" } }
}

/// 0.8 "Sort by": the order of the mail list.
public enum ListSort: String, Codable, Sendable, CaseIterable, Identifiable {
    case newest, oldest, sender, subject, unreadFirst
    public var id: String { rawValue }
    public var title: String {
        switch self { case .newest: "Newest first"; case .oldest: "Oldest first"; case .sender: "Sender A–Z"; case .subject: "Subject A–Z"; case .unreadFirst: "Not read first" }
    }
}

/// A saved reply text ("standard answer"): a short name and the words.
public struct StandardAnswer: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var text: String
    public init(id: String = UUID().uuidString, title: String, text: String) { self.id = id; self.title = title; self.text = text }
}

/// A filing rule (new in 0.3): mail from one sender goes to one folder by itself, each time the app checks for mail.
/// 0.9: a rule can have several lines (From, To or Cc, Subject, Body) and must fit all of them or any one of them.
/// A rule made by ⇧M or the Undo-bar offer still uses `sender` + `subjectContains`; `lines` gives both kinds the same way.
public struct FilingRule: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var sender: String              // lower case: "news@example.com", "@example.com" for everyone there, or "" = anyone (0.4: then subjectContains is required)
    public var subjectContains: String?    // optional: only mails whose subject has these words
    public var folderID: String            // where the mail goes (MailFolder.id — the account is part of it)
    public var match: RuleMatch = .all     // 0.9: all lines must fit, or any one is enough
    public var conditions: [RuleCondition] = []   // 0.9: when not empty, these lines count and `sender`/`subjectContains` are empty
    public var fromFolderID: String? = nil         // 0.17: the folder the rule looks in; nil = the Inbox (every older rule)
    public init(id: String = UUID().uuidString, sender: String, subjectContains: String? = nil, folderID: String) {
        self.id = id; self.sender = sender; self.subjectContains = subjectContains; self.folderID = folderID
    }
    public init(id: String = UUID().uuidString, match: RuleMatch, conditions: [RuleCondition], folderID: String, fromFolderID: String? = nil) {
        self.id = id; self.sender = ""; self.subjectContains = nil; self.folderID = folderID; self.match = match; self.conditions = conditions
        self.fromFolderID = fromFolderID
    }
    enum CodingKeys: String, CodingKey { case id, sender, subjectContains, folderID, match, conditions, fromFolderID }
    public init(from decoder: Decoder) throws {          // rules saved before 0.9 have no match or lines
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); sender = try c.decode(String.self, forKey: .sender)
        subjectContains = try c.decodeIfPresent(String.self, forKey: .subjectContains); folderID = try c.decode(String.self, forKey: .folderID)
        match = (try? c.decodeIfPresent(RuleMatch.self, forKey: .match)) ?? .all
        conditions = (try? c.decodeIfPresent([RuleCondition].self, forKey: .conditions)) ?? []
        fromFolderID = (try? c.decodeIfPresent(String.self, forKey: .fromFolderID)) ?? nil
    }
    /// The rule's lines, for both kinds: a ⇧M rule becomes "From is …" (+ "Subject has …").
    public var lines: [RuleCondition] {
        if !conditions.isEmpty { return conditions }
        var out: [RuleCondition] = []
        if !sender.isEmpty { out.append(RuleCondition(field: .from, words: sender)) }
        let s = (subjectContains ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !s.isEmpty { out.append(RuleCondition(field: .subject, words: s)) }
        return out
    }
    /// The way the lines combine (a ⇧M rule is always "all").
    public var effectiveMatch: RuleMatch { conditions.isEmpty ? .all : match }
}

/// 0.9: must a mail fit all lines of a rule, or is one line enough?
public enum RuleMatch: String, Codable, Sendable, CaseIterable, Identifiable {
    case all, any
    public var id: String { rawValue }
    public var title: String { self == .all ? "all" : "any" }
}

/// 0.9: where a rule line looks.
public enum RuleField: String, Codable, Sendable, CaseIterable, Identifiable {
    case from, to, subject, body
    public var id: String { rawValue }
    public var title: String {
        switch self { case .from: "From"; case .to: "To or Cc"; case .subject: "Subject"; case .body: "Mail text" }
    }
}

/// 0.9: one line of a rule. `words` may hold several choices separated by commas — any one of them is enough.
public struct RuleCondition: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var field: RuleField
    public var words: String
    /// 0.17: true = "does not have" — the line fits when the words are NOT there.
    public var negate: Bool = false
    public init(id: String = UUID().uuidString, field: RuleField, words: String, negate: Bool = false) {
        self.id = id; self.field = field; self.words = words; self.negate = negate
    }
    enum CodingKeys: String, CodingKey { case id, field, words, negate }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); field = try c.decode(RuleField.self, forKey: .field)
        words = try c.decode(String.self, forKey: .words)
        negate = (try? c.decodeIfPresent(Bool.self, forKey: .negate)) ?? false
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id); try c.encode(field, forKey: .field); try c.encode(words, forKey: .words)
        if negate { try c.encode(true, forKey: .negate) }
    }
    /// The choices of this line: "anna@example.com, @shop.example" → two; empty pieces dropped.
    public var choices: [String] {
        words.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }
}

/// The looks to choose from in Settings. `classic` is the look of 0.1.
public enum AppLook: String, Codable, Sendable, CaseIterable, Identifiable {
    case classic, calm, playful
    case candy, bleached, sunny, sleepy      // new in 0.4 (his words: candy, bleached-out happy, sunny, sweet sleepy)
    case icloud, gmail                       // new in 0.5: Apple's system colours (iCloud) and Google's colours (shown as "Google")
    case appleMail, gmailWeb                 // new in 0.5.1: very much like Apple Mail and like Gmail on the web
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .classic: "Classic"; case .calm: "Calm"; case .playful: "Playful"
        case .candy: "Candy"; case .bleached: "Bleached"; case .sunny: "Sunny"; case .sleepy: "Sleepy"
        case .icloud: "iCloud"; case .gmail: "Google"
        case .appleMail: "Apple Mail"; case .gmailWeb: "Gmail"
        }
    }
}
