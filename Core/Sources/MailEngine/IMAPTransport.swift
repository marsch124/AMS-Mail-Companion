import Foundation
import MailCompanionCore
import SwiftMail

/// Talks to one mail account over IMAP (reading, moving, flags) and SMTP (sending).
/// Connects when first needed, with TLS; logs in with the user name and the app password; reconnects once when the line dropped;
/// runs one command at a time. The password is asked for at each connect and never kept in a log or in an error.
/// (SwiftMail itself keeps it in memory while connected, to sign in again; it never writes it anywhere.)
public final class IMAPTransport: MailTransport, MailUIDListing, MailFlagListing, MailServerSearching, @unchecked Sendable {

    /// Ways to deviate from the real servers — for tests against a local throwaway server only.
    public struct Options: Sendable {
        public var imapSecurity: MailTransportSecurity?
        public var smtpSecurity: MailTransportSecurity?
        public var trustAnyCertificate = false
        /// The name shown in "From" (the account itself only has an address).
        public var senderName: String?
        public init(imapSecurity: MailTransportSecurity? = nil, smtpSecurity: MailTransportSecurity? = nil,
                    trustAnyCertificate: Bool = false, senderName: String? = nil) {
            self.imapSecurity = imapSecurity; self.smtpSecurity = smtpSecurity
            self.trustAnyCertificate = trustAnyCertificate; self.senderName = senderName
        }
    }

    let account: MailAccount
    let password: @Sendable () -> String?
    let options: Options
    let session: IMAPSession
    /// A second connection only for reading mail texts and files (new in 0.4): a check for mail on the first
    /// connection never makes the mail on screen wait, and reading never holds up a check.
    let reader: IMAPSession
    /// Which mailbox is open on which connection, so reading several mails of one folder opens it only once.
    private let open = OpenMailbox()
    private let readerOpen = OpenMailbox()

    public init(account: MailAccount, password: @escaping @Sendable () -> String?, options: Options = Options()) {
        self.account = account; self.password = password; self.options = options
        self.session = IMAPSession(account: account, password: password, options: options)
        self.reader = IMAPSession(account: account, password: password, options: options)
    }

    private var service: String { account.name }
    private func run<T: Sendable>(idempotent: Bool = true, _ work: @escaping @Sendable (IMAPServer) async throws -> T) async throws -> T {
        do { return try await session.perform(idempotent: idempotent, work) }
        catch { open.clear(); throw MailProblem.from(error, service: service) }
    }

    /// Runs on the reading connection (mail texts, files).
    private func read<T: Sendable>(_ work: @escaping @Sendable (IMAPServer) async throws -> T) async throws -> T {
        do { return try await reader.perform(idempotent: true, work) }
        catch { readerOpen.clear(); throw MailProblem.from(error, service: service) }
    }
    private func useForReading(_ path: String, on server: IMAPServer) async throws {
        if readerOpen.isOpen(path, on: server) { return }
        readerOpen.clear()
        _ = try await server.selectMailbox(path)
        readerOpen.set(path, on: server)
    }

    /// Opens the mailbox and says what is in it. Asked again within 3 seconds for the mailbox that is still open (one check asks
    /// three times: validity, mails, uids), the answer just given is used — one SELECT instead of three.
    private func select(_ path: String, on server: IMAPServer) async throws -> Mailbox.Selection {
        if let s = open.recent(path, on: server, within: 3) { return s }
        open.clear()
        let s = try await server.selectMailbox(path)
        open.set(path, on: server, selection: s)
        return s
    }

    /// Opens the mailbox unless this connection already has it open (a fresh connection always opens it).
    private func use(_ path: String, on server: IMAPServer) async throws {
        if open.isOpen(path, on: server) { return }
        open.clear()
        _ = try await server.selectMailbox(path)
        open.set(path, on: server)
    }

    // MARK: Folders

    public func folders() async throws -> [MailFolder] {
        let accountID = account.id
        return try await run { server in try await EngineMapping.folders(on: server, accountID: accountID) }
    }

    // MARK: Reading

    public func summaries(in folder: MailFolder, afterUID: UInt32?, limit: Int) async throws -> [MailMessage] {
        let accountID = account.id, kind = account.kind
        return try await run { server in
            let selection = try await self.select(folder.path, on: server)
            let infos: [MessageInfo]
            if let after = afterUID {
                guard selection.messageCount > 0, after < selection.uidNext.value - 1 else { return [] }
                // One UID FETCH n:* (the stream version would try to cut an open range into chunks).
                infos = try await server.fetchMessageInfos(uidRange: UID(after + 1)..., options: EngineMapping.listOptions, headerFields: EngineMapping.listHeaderFields)
            } else {
                guard selection.messageCount > 0, let set = selection.latest(max(limit, 1)) else { return [] }
                infos = try await Self.collect(server.fetchMessageInfos(using: set, options: EngineMapping.listOptions,
                                                                         headerFields: EngineMapping.listHeaderFields, chunkSize: 50))
            }
            return infos.compactMap { EngineMapping.message(from: $0, accountID: accountID, folderPath: folder.path, kind: kind) }
                .filter { afterUID == nil || $0.uid > afterUID! }
                .sorted { $0.uid < $1.uid }
        }
    }

    public func uidValidity(of folder: MailFolder) async throws -> UInt32? {
        try await run { server in
            let v = try await self.select(folder.path, on: server).uidValidity.value
            return v > 0 ? v : nil
        }
    }

    public func uids(in folder: MailFolder) async throws -> [UInt32] {
        try await run { server in
            let selection = try await self.select(folder.path, on: server)
            guard selection.messageCount > 0 else { return [] }
            let found: UIDSet = try await server.search(criteria: [.all])
            self.open.forgetAnswer()          // the next check asks the server afresh
            return found.toArray().map(\.value).sorted()
        }
    }

    /// 0.16: the server's own SEARCH in one folder — the words must all be there (header or text), newest hits first, headers only.
    public func searchServer(_ query: SearchQuery, in folder: MailFolder, limit: Int) async throws -> [MailMessage] {
        var criteria: [SearchCriteria] = SearchQuery.serverTerms(query.words).map { word in
            switch query.field {
            case .all: .text(word)
            case .subject: .subject(word)
            case .from: .from(word)
            case .to: .or(.to(word), .cc(word))
            }
        }
        if let f = query.from, !f.isEmpty { criteria.append(.from(f)) }
        if let d = query.after { criteria.append(.since(d)) }
        if let d = query.before { criteria.append(.before(d)) }
        guard !criteria.isEmpty else { return [] }
        let accountID = account.id, kind = account.kind
        let found = criteria
        return try await run { server in
            let selection = try await self.select(folder.path, on: server)
            guard selection.messageCount > 0 else { return [] }
            let hits: UIDSet = try await server.search(criteria: found)
            self.open.forgetAnswer()
            let newest = hits.toArray().sorted { $0.value > $1.value }.prefix(max(limit, 1))
            guard !newest.isEmpty else { return [] }
            let infos = try await server.fetchMessageInfosBulk(using: UIDSet(Array(newest)), options: EngineMapping.listOptions, headerFields: EngineMapping.listHeaderFields)
            return infos.compactMap { EngineMapping.message(from: $0, accountID: accountID, folderPath: folder.path, kind: kind) }.sorted { $0.uid > $1.uid }
        }
    }

    /// Only the flags (read, starred, answered) of the newest mails — a few bytes each, instead of their whole details.
    public func flags(in folder: MailFolder, newest: Int) async throws -> [UInt32: MailFlags] {
        try await run { server in
            let selection = try await self.select(folder.path, on: server)
            guard selection.messageCount > 0, let set = selection.latest(max(newest, 1)) else { return [:] }
            let infos = try await server.fetchMessageInfosBulk(using: set, options: [.flags, .size])
            var out: [UInt32: MailFlags] = [:]
            for i in infos { if let uid = i.uid?.value { out[uid] = MailFlags(isRead: i.flags.contains(.seen), isStarred: i.flags.contains(.flagged), isAnswered: i.flags.contains(.answered), size: i.size) } }
            return out
        }
    }

    public func body(of message: MailMessage) async throws -> MailBody {
        try await read { server in
            try await self.useForReading(message.folderPath, on: server)
            let uid = UID(message.uid)
            let parts = try await server.fetchStructure(uid)
            var text: String?; var html: String?; var attachments: [MailAttachment] = []
            var plainPart: MessagePart?, htmlPart: MessagePart?
            for part in parts {
                if EngineText.isAttachment(contentType: part.contentType, disposition: part.disposition, filename: part.filename, contentID: part.contentId) {
                    attachments.append(MailAttachment(id: part.section.description, filename: part.suggestedFilename,
                                                      mimeType: EngineMapping.baseType(part.contentType), size: part.size ?? 0))
                    continue
                }
                let type = EngineMapping.baseType(part.contentType)
                if type == "text/plain", plainPart == nil { plainPart = part }
                if type == "text/html", htmlPart == nil { htmlPart = part }
            }
            let wanted = [plainPart, htmlPart].compactMap { $0 }
            // Both text parts in ONE go (new in 0.4: one wait for the server instead of two); one by one if that fails.
            var data: [String: Data] = [:]
            if wanted.count > 1, let got = try? await server.fetchPartsPipelined(parts: wanted.map { (uid: uid, section: $0.section) }) {
                for (section, d) in got[uid] ?? [] { data[section.description] = d }
            }
            for part in wanted where data[part.section.description] == nil {
                data[part.section.description] = try await server.fetchPart(section: part.section, of: uid)
            }
            func content(_ part: MessagePart?) -> String? {
                guard var full = part, let d = data[full.section.description] else { return nil }
                full.data = d; return full.textContent
            }
            text = content(plainPart); html = content(htmlPart)
            let plain = text ?? html.map { EngineText.plainText(fromHTML: $0) } ?? ""
            return MailBody(text: plain, html: html, attachments: attachments)
        }
    }

    public func attachmentData(_ attachment: MailAttachment, of message: MailMessage) async throws -> Data {
        try await read { server in
            try await self.useForReading(message.folderPath, on: server)
            let uid = UID(message.uid)
            let parts = try await server.fetchStructure(uid)
            guard var part = parts.first(where: { $0.section.description == attachment.id }) else { throw MailProblem.noFolder("attachment") }
            let raw = try await server.fetchPart(section: part.section, of: uid)
            part.data = raw
            return part.decodedData() ?? raw
        }
    }

    // MARK: Changing

    public func move(_ messages: [MailMessage], to folder: MailFolder) async throws {
        let service = self.service
        for (path, group) in Dictionary(grouping: messages, by: \.folderPath) where path != folder.path {
            let uids = UIDSet(group.map { UID($0.uid) })
            try await run(idempotent: false) { server in
                try await self.use(path, on: server)
                if await server.supportsMove {
                    try await server.move(messages: uids, to: folder.path, fallback: .disabled)
                } else if await server.supportsUIDPlus {
                    // COPY, mark \Deleted, then UID EXPUNGE of exactly these uids — never a plain EXPUNGE that would take other deleted mail.
                    try await server.copy(messages: uids, to: folder.path)
                    try await server.store(flags: [.deleted], on: uids, operation: .add)
                    try await server.expunge(messages: uids)
                } else {
                    throw MailProblem.cannotMoveSafely(service: service)
                }
                self.open.forgetAnswer()          // the folder now holds fewer mails than the remembered answer says
            }
        }
    }

    public func setRead(_ read: Bool, _ messages: [MailMessage]) async throws { try await setFlag(.seen, on: read, messages) }
    public func setStarred(_ starred: Bool, _ messages: [MailMessage]) async throws { try await setFlag(.flagged, on: starred, messages) }

    private func setFlag(_ flag: Flag, on: Bool, _ messages: [MailMessage]) async throws {
        for (path, group) in Dictionary(grouping: messages, by: \.folderPath) {
            let uids = UIDSet(group.map { UID($0.uid) })
            try await run { server in
                try await self.use(path, on: server)
                try await server.store(flags: [flag], on: uids, operation: on ? .add : .remove)
            }
        }
    }

    // MARK: Writing

    public func send(_ mail: OutgoingMail, from account: MailAccount) async throws { _ = try await sendKeepingCopy(mail, from: account) }

    /// 0.21: true = the copy is in Sent (or Gmail files it itself); false = sent, but the copy could not be put in Sent.
    public func sendKeepingCopy(_ mail: OutgoingMail, from account: MailAccount) async throws -> Bool {
        let email = try EngineMapping.email(from: mail, account: account, senderName: options.senderName)
        let service = account.name
        do {
            let smtp = SMTPServer(host: account.smtpHost, port: account.smtpPort,
                                  transportSecurity: Self.security(options.smtpSecurity, port: account.smtpPort, implicitTLSPort: 465, host: account.smtpHost),
                                  certificateVerificationPolicy: options.trustAnyCertificate ? .noVerification : .fullVerification)
            try await smtp.connect()
            do {
                guard let pw = password(), !pw.isEmpty else { throw MailProblem.wrongPassword(service: service) }
                try await smtp.login(username: account.username, password: pw)
                try await smtp.sendEmail(email)
            } catch { try? await smtp.disconnect(); throw error }
            try? await smtp.disconnect()
        } catch { throw MailProblem.from(error, service: service) }
        // Gmail files the sent copy itself; the others get one here. The mail is gone already, so a failure here is not a failed send.
        guard account.kind != .gmail else { return true }
        let copied = try? await run(idempotent: false) { server -> Bool in
            let all = try await EngineMapping.folders(on: server, accountID: account.id)
            guard let sent = all.first(where: { $0.role == .sent }) else { return false }
            try await server.append(email: email, to: sent.path, flags: [.seen])
            return true
        }
        return copied ?? false
    }

    public func saveDraft(_ mail: OutgoingMail, from account: MailAccount) async throws {
        let email = try EngineMapping.email(from: mail, account: account, senderName: options.senderName)
        try await run(idempotent: false) { server in
            let all = try await EngineMapping.folders(on: server, accountID: account.id)
            guard let drafts = all.first(where: { $0.role == .drafts }) else { throw MailProblem.noFolder("Drafts") }
            try await server.append(email: email, to: drafts.path, flags: [.draft, .seen])
        }
    }

    /// 465/993 = TLS from the first byte; every other port = STARTTLS REQUIRED (SwiftMail then closes the line before LOGIN when the
    /// server cannot upgrade). "plainText" is honoured only for a server on this Mac; for any real host it becomes STARTTLS required.
    static func security(_ override: MailTransportSecurity?, port: Int, implicitTLSPort: Int, host: String) -> MailTransportSecurity {
        if let o = override {
            if o == .plainText && !ConnectionSecurity.isLoopback(host: host) { return .startTLS }
            if o == .automatic { return ConnectionSecurity.forPort(port, implicitTLSPort: implicitTLSPort) == .tlsFromStart ? .implicitTLS : .startTLS }
            return o
        }
        return ConnectionSecurity.forPort(port, implicitTLSPort: implicitTLSPort) == .tlsFromStart ? .implicitTLS : .startTLS
    }

    private static func collect(_ stream: AsyncThrowingStream<MessageInfo, Error>) async throws -> [MessageInfo] {
        var out: [MessageInfo] = []
        for try await i in stream { out.append(i) }
        return out
    }
}

/// Remembers the open mailbox of one connection (thread-safe; a new connection is a new object, so it starts closed).
final class OpenMailbox: @unchecked Sendable {
    private let lock = NSLock()
    private var path: String?
    private var connection: IMAPServer?          // held, so a new connection can never be taken for the old one
    private var selection: Mailbox.Selection?
    private var selectedAt = Date.distantPast
    func isOpen(_ p: String, on server: IMAPServer) -> Bool { lock.withLock { path == p && connection === server } }
    func set(_ p: String, on server: IMAPServer, selection s: Mailbox.Selection? = nil) {
        lock.withLock { path = p; connection = server; selection = s; selectedAt = s == nil ? .distantPast : Date() }
    }
    /// What the server said when this mailbox was opened, when that was at most `seconds` ago and it is still the open one.
    func recent(_ p: String, on server: IMAPServer, within seconds: TimeInterval) -> Mailbox.Selection? {
        lock.withLock { path == p && connection === server && Date().timeIntervalSince(selectedAt) <= seconds ? selection : nil }
    }
    /// The mailbox stays open, but what the server said about it is no longer trusted.
    func forgetAnswer() { lock.withLock { selection = nil; selectedAt = .distantPast } }
    func clear() { lock.withLock { path = nil; connection = nil; selection = nil; selectedAt = .distantPast } }
}

/// 0.21: says whether the copy in Sent was made.
extension IMAPTransport: MailSendingWithCopy {}
