import Foundation
import GRDB

/// A clear, kind error when the mail file cannot be used. The file itself is never touched or deleted.
public enum SQLiteStoreError: Error, LocalizedError, Sendable {
    case cannotOpen(path: String, reason: String)
    public var errorDescription: String? {
        switch self {
        case let .cannotOpen(path, reason):
            return "Could not open the mail copy on this Mac (\(path)). The file was left untouched. \(reason)"
        }
    }
}

/// The real device copy: one SQLite file (or memory, for tests) with a fast search over all mail.
/// Callable from any thread. Tables can grow later through new migrations without losing mail.
public final class SQLiteStore: MailStoring, @unchecked Sendable {
    private let db: any DatabaseWriter

    public init(path: String) throws {
        do {
            let dir = (path as NSString).deletingLastPathComponent
            if !dir.isEmpty { try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true) }
            let pool = try DatabasePool(path: path)
            try Self.migrator.migrate(pool)
            db = pool
        } catch {
            throw SQLiteStoreError.cannotOpen(path: path, reason: "\(error.localizedDescription)")
        }
    }

    private init(queue: DatabaseQueue) throws {
        try Self.migrator.migrate(queue)
        db = queue
    }

    public static func inMemory() throws -> SQLiteStore { try SQLiteStore(queue: DatabaseQueue()) }

    // MARK: Tables

    private static var migrator: DatabaseMigrator {
        var m = DatabaseMigrator()
        m.registerMigration("v1-folders-messages-bodies-search") { db in
            try db.execute(sql: """
                CREATE TABLE folders (
                    seq INTEGER PRIMARY KEY AUTOINCREMENT,
                    id TEXT NOT NULL UNIQUE, accountID TEXT NOT NULL, path TEXT NOT NULL,
                    role TEXT NOT NULL, delimiter TEXT NOT NULL);
                CREATE INDEX folders_account ON folders(accountID);
                CREATE TABLE messages (
                    seq INTEGER PRIMARY KEY AUTOINCREMENT,
                    id TEXT NOT NULL UNIQUE,
                    accountID TEXT NOT NULL, folderPath TEXT NOT NULL, folderID TEXT NOT NULL, uid INTEGER NOT NULL,
                    messageID TEXT NOT NULL, inReplyTo TEXT, referencesJSON TEXT NOT NULL, threadID TEXT NOT NULL,
                    subject TEXT NOT NULL,
                    fromName TEXT NOT NULL, fromAddress TEXT NOT NULL, fromNameLower TEXT NOT NULL, fromAddressLower TEXT NOT NULL,
                    toJSON TEXT NOT NULL, ccJSON TEXT NOT NULL,
                    recipientsText TEXT NOT NULL, recipientsLower TEXT NOT NULL,
                    date REAL NOT NULL,
                    isRead INTEGER NOT NULL, isStarred INTEGER NOT NULL, isAnswered INTEGER NOT NULL, hasAttachment INTEGER NOT NULL,
                    preview TEXT NOT NULL);
                CREATE INDEX messages_folder_date ON messages(folderID, date);
                CREATE INDEX messages_thread ON messages(threadID);
                CREATE INDEX messages_messageid ON messages(messageID);
                CREATE INDEX messages_from ON messages(fromAddressLower);
                CREATE INDEX messages_date ON messages(date);
                CREATE TABLE bodies (
                    messageID TEXT PRIMARY KEY NOT NULL, text TEXT NOT NULL, html TEXT, attachmentsJSON TEXT NOT NULL);
                """)
            try db.create(virtualTable: "mail_fts", using: FTS5()) { t in
                t.tokenizer = .unicode61(diacritics: .remove)
                t.prefixes = [2, 3]
                for c in ["subject", "fromName", "fromAddress", "recipients", "preview", "body"] { t.column(c) }
            }
        }
        // 0.2: List-Unsubscribe of each mail, and the UIDVALIDITY remembered per folder. ALTERs the table a 0.1 file already has.
        m.registerMigration("v2-unsubscribe-uidvalidity") { db in
            try db.execute(sql: """
                ALTER TABLE messages ADD COLUMN unsubscribe TEXT;
                ALTER TABLE messages ADD COLUMN unsubscribeOneClick INTEGER;
                CREATE TABLE folder_state (folderID TEXT PRIMARY KEY NOT NULL, uidValidity INTEGER NOT NULL);
                """)
        }
        m.registerMigration("v3-size") { db in
            try db.execute(sql: "ALTER TABLE messages ADD COLUMN size INTEGER;")
        }
        // 0.21: Reply-To and the server's sender check of each mail; a fast way to find a sender's name. Old mails keep NULL.
        m.registerMigration("v4-replyto-authresults") { db in
            try db.execute(sql: """
                ALTER TABLE messages ADD COLUMN replyTo TEXT;
                ALTER TABLE messages ADD COLUMN authResults TEXT;
                CREATE INDEX messages_fromname ON messages(fromNameLower);
                """)
        }
        return m
    }

    // MARK: Helpers

    private static let columns = """
        m.accountID, m.folderPath, m.uid, m.messageID, m.inReplyTo, m.referencesJSON, m.threadID, m.subject, m.fromName, m.fromAddress,
        m.toJSON, m.ccJSON, m.date, m.isRead, m.isStarred, m.isAnswered, m.hasAttachment, m.preview, m.unsubscribe, m.unsubscribeOneClick, m.size,
        m.replyTo, m.authResults
        """

    private static func json<T: Encodable>(_ v: T) -> String {
        (try? JSONEncoder().encode(v)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
    }
    private static func unjson<T: Decodable>(_ s: String, _ type: T.Type) -> T? { s.data(using: .utf8).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }

    private static func message(_ r: Row) -> MailMessage {
        MailMessage(accountID: r["accountID"], folderPath: r["folderPath"], uid: UInt32(truncatingIfNeeded: r["uid"] as Int64),
                    messageID: r["messageID"], inReplyTo: r["inReplyTo"],
                    references: unjson(r["referencesJSON"], [String].self) ?? [], threadID: r["threadID"], subject: r["subject"],
                    from: Person(name: r["fromName"], address: r["fromAddress"]),
                    to: unjson(r["toJSON"], [Person].self) ?? [], cc: unjson(r["ccJSON"], [Person].self) ?? [],
                    date: Date(timeIntervalSince1970: r["date"]), isRead: r["isRead"], isStarred: r["isStarred"],
                    isAnswered: r["isAnswered"], hasAttachment: r["hasAttachment"], preview: r["preview"],
                    unsubscribe: r["unsubscribe"], unsubscribeOneClick: r["unsubscribeOneClick"], size: r["size"],
                    replyTo: r["replyTo"], authResults: r["authResults"])
    }

    /// Puts the search row of one mail in step with its mail and its body (insert, update, late body).
    private static func reindex(_ db: Database, id: String) throws {
        try db.cachedStatement(sql: "DELETE FROM mail_fts WHERE rowid = (SELECT seq FROM messages WHERE id = ?)").execute(arguments: [id])
        try db.cachedStatement(sql: """
            INSERT INTO mail_fts(rowid, subject, fromName, fromAddress, recipients, preview, body)
            SELECT m.seq, m.subject, m.fromName, m.fromAddress, m.recipientsText, m.preview, COALESCE(b.text, '')
            FROM messages m LEFT JOIN bodies b ON b.messageID = m.id WHERE m.id = ?
            """).execute(arguments: [id])
    }

    /// Typed words → a safe FTS5 expression. Each word is quoted (so : * - ( ) never act as syntax) and matches as a prefix;
    /// a "quoted phrase" matches as a phrase. Returns nil when nothing searchable was typed.
    static func matchExpression(_ typed: String) -> String? {
        var parts: [String] = []
        var current = "", inPhrase = false
        func flush(phrase: Bool) {
            let token = current.replacingOccurrences(of: "\"", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            current = ""
            guard token.unicodeScalars.contains(where: { CharacterSet.alphanumerics.contains($0) }) else { return }
            parts.append("\"\(token)\"" + (phrase ? "" : "*"))
        }
        for ch in typed {
            if ch == "\"" || ch == "\u{201C}" || ch == "\u{201D}" { flush(phrase: inPhrase); inPhrase.toggle() }
            else if ch.isWhitespace && !inPhrase { flush(phrase: false) }
            else { current.append(ch) }
        }
        flush(phrase: inPhrase)
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    // MARK: MailStoring

    public func save(folders: [MailFolder], account: String) throws {
        try db.write { db in
            try db.execute(sql: "DELETE FROM folders WHERE accountID = ?", arguments: [account])
            let st = try db.cachedStatement(sql: "INSERT OR REPLACE INTO folders(id, accountID, path, role, delimiter) VALUES (?,?,?,?,?)")
            for f in folders { try st.execute(arguments: [f.id, f.accountID, f.path, f.role.rawValue, f.delimiter]) }
        }
    }

    public func folders() throws -> [MailFolder] {
        try db.read { db in
            try Row.fetchAll(db, sql: "SELECT accountID, path, role, delimiter FROM folders ORDER BY seq").map {
                MailFolder(accountID: $0["accountID"], path: $0["path"], role: FolderRole(rawValue: $0["role"]) ?? .other, delimiter: $0["delimiter"])
            }
        }
    }

    public func save(messages: [MailMessage]) throws {
        if messages.isEmpty { return }
        try db.write { db in
            let st = try db.cachedStatement(sql: """
                INSERT INTO messages(id, accountID, folderPath, folderID, uid, messageID, inReplyTo, referencesJSON, threadID, subject,
                    fromName, fromAddress, fromNameLower, fromAddressLower, toJSON, ccJSON, recipientsText, recipientsLower, date,
                    isRead, isStarred, isAnswered, hasAttachment, preview, unsubscribe, unsubscribeOneClick, size, replyTo, authResults)
                VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
                ON CONFLICT(id) DO UPDATE SET
                    accountID=excluded.accountID, folderPath=excluded.folderPath, folderID=excluded.folderID, uid=excluded.uid,
                    messageID=excluded.messageID, inReplyTo=excluded.inReplyTo, referencesJSON=excluded.referencesJSON,
                    threadID=excluded.threadID, subject=excluded.subject, fromName=excluded.fromName, fromAddress=excluded.fromAddress,
                    fromNameLower=excluded.fromNameLower, fromAddressLower=excluded.fromAddressLower, toJSON=excluded.toJSON,
                    ccJSON=excluded.ccJSON, recipientsText=excluded.recipientsText, recipientsLower=excluded.recipientsLower,
                    date=excluded.date, isRead=excluded.isRead, isStarred=excluded.isStarred, isAnswered=excluded.isAnswered,
                    hasAttachment=excluded.hasAttachment, preview=excluded.preview,
                    unsubscribe=excluded.unsubscribe, unsubscribeOneClick=excluded.unsubscribeOneClick,
                    size=COALESCE(excluded.size, messages.size),
                    replyTo=COALESCE(excluded.replyTo, messages.replyTo), authResults=COALESCE(excluded.authResults, messages.authResults)
                """)
            for m in messages {
                let recipients = (m.to + m.cc)
                let text = recipients.map { $0.name + " " + $0.address }.joined(separator: " ")
                // To-addresses only (lower case, one per line) for "everything with this person".
                let lower = "\n" + m.to.map { $0.address.lowercased() }.joined(separator: "\n") + "\n"
                try st.execute(arguments: [m.id, m.accountID, m.folderPath, m.folderID, Int64(m.uid), m.messageID, m.inReplyTo,
                                           Self.json(m.references), m.threadID, m.subject, m.from.name, m.from.address,
                                           m.from.name.lowercased(), m.from.address.lowercased(), Self.json(m.to), Self.json(m.cc),
                                           text, lower, m.date.timeIntervalSince1970, m.isRead, m.isStarred, m.isAnswered,
                                           m.hasAttachment, m.preview, m.unsubscribe, m.unsubscribeOneClick, m.size,
                                           m.replyTo, m.authResults])
                try Self.reindex(db, id: m.id)
            }
        }
    }

    public func remove(messageIDs: [String]) throws {
        try db.write { db in
            for id in messageIDs {
                try db.cachedStatement(sql: "DELETE FROM mail_fts WHERE rowid = (SELECT seq FROM messages WHERE id = ?)").execute(arguments: [id])
                try db.cachedStatement(sql: "DELETE FROM bodies WHERE messageID = ?").execute(arguments: [id])
                try db.cachedStatement(sql: "DELETE FROM messages WHERE id = ?").execute(arguments: [id])
            }
        }
    }

    public func messages(inFolder folderID: String) throws -> [MailMessage] {
        try db.read { db in
            try Row.fetchAll(db, sql: "SELECT \(Self.columns) FROM messages m WHERE m.folderID = ? ORDER BY m.date DESC, m.id", arguments: [folderID]).map(Self.message)
        }
    }

    public func conversation(threadID: String) throws -> Conversation? {
        let all = try db.read { db in
            try Row.fetchAll(db, sql: "SELECT \(Self.columns) FROM messages m WHERE m.threadID = ? ORDER BY m.date, m.id", arguments: [threadID]).map(Self.message)
        }
        var seen = Set<String>()
        let ms = all.filter { seen.insert($0.messageID).inserted }
        return ms.isEmpty ? nil : Conversation(id: threadID, messages: ms)
    }

    public func messages(fromAddress address: String) throws -> [MailMessage] {
        let a = address.lowercased()
        return try db.read { db in
            try Row.fetchAll(db, sql: """
                SELECT \(Self.columns) FROM messages m
                WHERE m.fromAddressLower = ?1 OR instr(m.recipientsLower, char(10) || ?1 || char(10)) > 0
                ORDER BY m.date DESC, m.id
                """, arguments: [a]).map(Self.message)
        }
    }

    /// 0.21: other addresses that wrote with this exact name and that the user has had mail with (written to); and whether
    /// the user ever wrote to this address. Uses the name index; the address look-ups run only when the name is known.
    public func senderHistory(name: String, address: String) throws -> SenderHistory {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), a = address.lowercased()
        guard !n.isEmpty else { return SenderHistory(otherAddresses: [], wroteToThisAddress: true) }
        return try db.read { db in
            let candidates = try String.fetchAll(db, sql: """
                SELECT DISTINCT fromAddressLower FROM messages WHERE fromNameLower = ? AND fromAddressLower != ? LIMIT 5
                """, arguments: [n, a])
            guard !candidates.isEmpty else { return SenderHistory(otherAddresses: [], wroteToThisAddress: true) }
            func wroteTo(_ x: String) throws -> Bool {
                try Bool.fetchOne(db, sql: "SELECT EXISTS(SELECT 1 FROM messages WHERE instr(recipientsLower, char(10) || ? || char(10)) > 0)", arguments: [x]) ?? false
            }
            let known = try candidates.filter { try wroteTo($0) }
            guard !known.isEmpty else { return SenderHistory(otherAddresses: [], wroteToThisAddress: true) }
            return SenderHistory(otherAddresses: known, wroteToThisAddress: try wroteTo(a))
        }
    }

    public func highestUID(inFolder folderID: String) throws -> UInt32? {
        try db.read { db in
            try Int64.fetchOne(db, sql: "SELECT MAX(uid) FROM messages WHERE folderID = ? AND uid < ?", arguments: [folderID, Int64(Syncer.standInBase)]).map { UInt32(truncatingIfNeeded: $0) }
        }
    }

    public func save(body: MailBody, for messageID: String) throws {
        try db.write { db in
            try db.cachedStatement(sql: """
                INSERT INTO bodies(messageID, text, html, attachmentsJSON) VALUES (?,?,?,?)
                ON CONFLICT(messageID) DO UPDATE SET text=excluded.text, html=excluded.html, attachmentsJSON=excluded.attachmentsJSON
                """).execute(arguments: [messageID, body.text, body.html, Self.json(body.attachments)])
            try Self.reindex(db, id: messageID)   // does nothing when the mail itself is not here (yet)
        }
    }

    public func body(for messageID: String) throws -> MailBody? {
        try db.read { db in
            try Row.fetchOne(db, sql: "SELECT text, html, attachmentsJSON FROM bodies WHERE messageID = ?", arguments: [messageID]).map {
                MailBody(text: $0["text"], html: $0["html"], attachments: Self.unjson($0["attachmentsJSON"], [MailAttachment].self) ?? [])
            }
        }
    }

    public func search(_ query: SearchQuery, limit: Int) throws -> [MailMessage] {
        guard limit > 0 else { return [] }
        var sql = "SELECT \(Self.columns) FROM messages m"
        var args: [any DatabaseValueConvertible] = []
        var conditions: [String] = []
        if let match = Self.matchExpression(query.words) {
            sql += " JOIN mail_fts ON mail_fts.rowid = m.seq"
            conditions.append("mail_fts MATCH ?"); args.append(ListRules.columnFilter(query.field) + match + (query.field == .all ? "" : ")"))
        }
        if let f = query.from?.lowercased(), !f.isEmpty {
            conditions.append("(instr(m.fromAddressLower, ?) > 0 OR instr(m.fromNameLower, ?) > 0)"); args += [f, f]
        }
        if let d = query.after { conditions.append("m.date >= ?"); args.append(d.timeIntervalSince1970) }
        if let d = query.before { conditions.append("m.date < ?"); args.append(d.timeIntervalSince1970) }
        if query.hasAttachment { conditions.append("m.hasAttachment = 1") }
        if let f = query.folderID { conditions.append("m.folderID = ?"); args.append(f) }
        if let a = query.accountID { conditions.append("m.accountID = ?"); args.append(a) }
        if !conditions.isEmpty { sql += " WHERE " + conditions.joined(separator: " AND ") }
        sql += " ORDER BY m.date DESC, m.id LIMIT ?"; args.append(limit)
        let finalSQL = sql, finalArgs = args
        return try db.read { db in
            try Row.fetchAll(db, sql: finalSQL, arguments: StatementArguments(finalArgs)).map(Self.message)
        }
    }

    public func uidValidity(forFolder folderID: String) throws -> UInt32? {
        try db.read { db in try Int64.fetchOne(db, sql: "SELECT uidValidity FROM folder_state WHERE folderID = ?", arguments: [folderID]).map { UInt32(truncatingIfNeeded: $0) } }
    }

    public func setUIDValidity(_ value: UInt32, forFolder folderID: String) throws {
        try db.write { db in
            try db.execute(sql: "INSERT INTO folder_state(folderID, uidValidity) VALUES (?,?) ON CONFLICT(folderID) DO UPDATE SET uidValidity=excluded.uidValidity",
                           arguments: [folderID, Int64(value)])
        }
    }

    public func oldestDate() throws -> Date? {
        try db.read { db in try Double.fetchOne(db, sql: "SELECT MIN(date) FROM messages").map { Date(timeIntervalSince1970: $0) } }
    }

    /// How many mails and how many texts this device copy holds.
    public func stats() throws -> (messages: Int, bodies: Int) {
        try db.read { db in
            (try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM messages") ?? 0, try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM bodies") ?? 0)
        }
    }
}

// 0.21 (lane guard): after mail is taken away, its old text must not linger in the file's free pages or its journal.
extension SQLiteStore {
    public func clearFreeSpace() {
        try? db.vacuum()
        try? db.writeWithoutTransaction { try $0.checkpoint(.truncate) }
    }
}
