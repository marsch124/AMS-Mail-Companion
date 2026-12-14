import Foundation

/// Everything the user tailors. One small JSON file that syncs through iCloud (no mail, no passwords).
/// Tolerant decoding: an older or newer file never fails to load.
public struct AppSettings: Codable, Hashable, Sendable {
    public var accounts: [MailAccount] = []
    public var favouriteFolderIDs: [String] = []
    public var recentFolderIDs: [String] = []          // newest first, at most 12
    public var keys: [String: KeyStroke] = [:]         // only the keys the user changed (MailAction.rawValue → key)
    public var foldersHidden = false
    public var undoSeconds = 10
    public var safeMode = false                        // read-only: nothing is moved, sent or changed
    public var previewLines = 1
    // New in 0.2
    public var blockedSenders: [String] = []          // lower case: "news@example.com", or "@example.com" for everyone there
    public var standardAnswers: [StandardAnswer] = []
    public var look: AppLook = .classic
    public var folderColumnWidth: Double = 210         // the user drags the dividers; remembered
    public var listColumnWidth: Double = 340
    // New in 0.3
    public var filingRules: [FilingRule] = []          // the first rule that fits a mail wins
    // New in 0.5
    public var lookPerAccount = false                  // on: the window takes each account's own look
    public var accountLooks: [String: AppLook] = [:]   // account id → its look (unset: iCloud → iCloud look, Gmail → Gmail look)
    // New in 0.6: the menu bar (what AMS Mail Menu did, now inside this app)
    public var menuBarOn = true                        // the envelope in the menu bar
    public var menuBarMark: MenuBarMark = .number      // what the envelope shows when mail waits
    public var menuListSize = 20                       // how many of the newest Inbox mails the menu bar list shows (5–100)
    // New in 0.8
    public var listSort: ListSort = .newest            // "Sort by" above the mail list
    public var searchField: SearchField = .all         // "Search in": Everything / Subject / From / To
    public var searchPlace: SearchPlace = .allFolders  // "Search in": All folders / This folder
    // New in 0.13
    public var designedMail = true                     // the reading pane shows the mail as its sender designed it
    // New in 0.14
    public var unreadOnly = false                      // the list shows only mail not read yet
    public var contactPhotos = true                    // round sender pictures use the Contacts photo when there is one
    // New in 0.17
    public var appLock = false                         // Face ID / Touch ID / password when the app opens
    public var readingView = false                     // wide letters, one calm column
    public var snoozed: [SnoozeEntry] = []            // conversations hidden until a time
    public var reminders: [ReplyReminder] = []        // "remind me if no reply"
    // New in 0.19
    public var trashWithoutAsking = false              // on: a long swipe to the left moves the mail to the Trash with no question
    // New in 0.22: the safety check and the weekly backup reminder (travel through iCloud: a backup on any device counts)
    public var lastBackupAt: Date?                     // when the rules and answers file was last saved
    public var lastBackupLocked = false                // that file was locked with a password
    public var backupReminder = true                   // a notice once a week while the backup is a week old or older
    public var backupRemindedAt: Date?                 // when that notice was last shown (closing it = asked again a week later)
    public init() {}
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        accounts = (try? c.decode([MailAccount].self, forKey: .accounts)) ?? []
        favouriteFolderIDs = (try? c.decode([String].self, forKey: .favouriteFolderIDs)) ?? []
        recentFolderIDs = (try? c.decode([String].self, forKey: .recentFolderIDs)) ?? []
        keys = (try? c.decode([String: KeyStroke].self, forKey: .keys)) ?? [:]
        foldersHidden = (try? c.decode(Bool.self, forKey: .foldersHidden)) ?? false
        undoSeconds = (try? c.decode(Int.self, forKey: .undoSeconds)) ?? 10
        safeMode = (try? c.decode(Bool.self, forKey: .safeMode)) ?? false
        previewLines = (try? c.decode(Int.self, forKey: .previewLines)) ?? 1
        blockedSenders = (try? c.decode([String].self, forKey: .blockedSenders)) ?? []
        standardAnswers = (try? c.decode([StandardAnswer].self, forKey: .standardAnswers)) ?? []
        look = (try? c.decode(AppLook.self, forKey: .look)) ?? .classic
        folderColumnWidth = (try? c.decode(Double.self, forKey: .folderColumnWidth)) ?? 210
        listColumnWidth = (try? c.decode(Double.self, forKey: .listColumnWidth)) ?? 340
        filingRules = (try? c.decode([FilingRule].self, forKey: .filingRules)) ?? []
        lookPerAccount = (try? c.decode(Bool.self, forKey: .lookPerAccount)) ?? false
        // A look name this version does not know (written by a newer one) drops only that one entry, never all of them.
        accountLooks = ((try? c.decode([String: String].self, forKey: .accountLooks)) ?? [:]).compactMapValues { AppLook(rawValue: $0) }
        menuBarOn = (try? c.decode(Bool.self, forKey: .menuBarOn)) ?? true
        menuBarMark = (try? c.decode(MenuBarMark.self, forKey: .menuBarMark)) ?? .number
        menuListSize = min(max((try? c.decode(Int.self, forKey: .menuListSize)) ?? 20, 5), 100)
        listSort = (try? c.decode(ListSort.self, forKey: .listSort)) ?? .newest
        searchField = (try? c.decode(SearchField.self, forKey: .searchField)) ?? .all
        searchPlace = (try? c.decode(SearchPlace.self, forKey: .searchPlace)) ?? .allFolders
        designedMail = (try? c.decode(Bool.self, forKey: .designedMail)) ?? true
        unreadOnly = (try? c.decode(Bool.self, forKey: .unreadOnly)) ?? false
        contactPhotos = (try? c.decode(Bool.self, forKey: .contactPhotos)) ?? true
        appLock = (try? c.decode(Bool.self, forKey: .appLock)) ?? false
        readingView = (try? c.decode(Bool.self, forKey: .readingView)) ?? false
        snoozed = (try? c.decode([SnoozeEntry].self, forKey: .snoozed)) ?? []
        reminders = (try? c.decode([ReplyReminder].self, forKey: .reminders)) ?? []
        trashWithoutAsking = (try? c.decode(Bool.self, forKey: .trashWithoutAsking)) ?? false
        lastBackupAt = try? c.decode(Date.self, forKey: .lastBackupAt)
        lastBackupLocked = (try? c.decode(Bool.self, forKey: .lastBackupLocked)) ?? false
        backupReminder = (try? c.decode(Bool.self, forKey: .backupReminder)) ?? true
        backupRemindedAt = try? c.decode(Date.self, forKey: .backupRemindedAt)
    }
    public func key(for action: MailAction) -> KeyStroke? { keys[action.rawValue] ?? MailAction.defaultKeys[action] }
    public mutating func noteUse(of folderID: String) {
        recentFolderIDs.removeAll { $0 == folderID }; recentFolderIDs.insert(folderID, at: 0)
        recentFolderIDs = Array(recentFolderIDs.prefix(12))
    }
}

/// What the menu bar envelope shows while mail waits in an Inbox (0.6).
public enum MenuBarMark: String, Codable, Sendable, CaseIterable, Identifiable {
    case number, dot, plain
    public var id: String { rawValue }
    public var title: String {
        switch self { case .number: "Filled envelope with the number"; case .dot: "Filled envelope only"; case .plain: "Nothing — the envelope stays plain" }
    }
}

/// A conversation hidden until `until` (0.17). It comes back at the top as waiting.
public struct SnoozeEntry: Codable, Hashable, Sendable, Identifiable {
    public var id: String { threadKey }
    public var threadKey: String            // Conversation.id
    public var until: Date
    /// 0.21: when it was snoozed (nil in files of 0.20 and older). A reply from someone else after this wakes it early.
    public var setAt: Date?
    /// 0.21 review (L3): short marks of the mails the conversation had when it was snoozed (`StableHash` of each Message-ID).
    /// Only a mail not among them wakes it — never a sender's clock that runs fast. nil in older files: the time rule then.
    public var seen: [String]?
    public init(threadKey: String, until: Date, setAt: Date? = nil, seen: [String]? = nil) {
        self.threadKey = threadKey; self.until = until; self.setAt = setAt; self.seen = seen
    }
}

/// "Remind me if nobody answers" (0.17): at `due` the conversation returns as waiting when no newer mail from someone else came.
public struct ReplyReminder: Codable, Hashable, Sendable, Identifiable {
    public var id: String { threadKey }
    public var threadKey: String
    public var due: Date
    public var sentDate: Date               // the date of my mail; anything newer from another person counts as an answer
    public var subject: String
    public var fired = false                // the "no reply yet" moment has passed and the conversation came back once
    public init(threadKey: String, due: Date, sentDate: Date, subject: String) {
        self.threadKey = threadKey; self.due = due; self.sentDate = sentDate; self.subject = subject
    }
}
