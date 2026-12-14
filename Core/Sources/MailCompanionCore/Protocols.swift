import Foundation

/// Talks to ONE account's mail server. `DemoTransport` (invented mail) and `IMAPTransport` (MailEngine) both fit.
public protocol MailTransport: Sendable {
    func folders() async throws -> [MailFolder]
    /// Mails of a folder with a uid above `afterUID` (nil = the newest `limit`). No text yet.
    func summaries(in folder: MailFolder, afterUID: UInt32?, limit: Int) async throws -> [MailMessage]
    func body(of message: MailMessage) async throws -> MailBody
    /// Moves on the server. Returns nothing: the caller syncs both folders afterwards.
    func move(_ messages: [MailMessage], to folder: MailFolder) async throws
    func setRead(_ read: Bool, _ messages: [MailMessage]) async throws
    func setStarred(_ starred: Bool, _ messages: [MailMessage]) async throws
    /// Sends, and puts a copy into the Sent folder.
    func send(_ mail: OutgoingMail, from account: MailAccount) async throws
    func saveDraft(_ mail: OutgoingMail, from account: MailAccount) async throws
    func attachmentData(_ attachment: MailAttachment, of message: MailMessage) async throws -> Data
    /// The server's UIDVALIDITY of a folder (nil = this transport cannot say). When it changes, the uids remembered mean nothing.
    func uidValidity(of folder: MailFolder) async throws -> UInt32?
}

/// 0.21: a transport that says whether the copy in Sent was made (`IMAPTransport` fits). The mail is sent either way;
/// false = sent, but no copy is in the Sent folder. The app asks `transport as? MailSendingWithCopy`.
public protocol MailSendingWithCopy: MailTransport {
    func sendKeepingCopy(_ mail: OutgoingMail, from account: MailAccount) async throws -> Bool
}

public extension MailTransport {
    func uidValidity(of folder: MailFolder) async throws -> UInt32? { nil }
}

/// The copy of the mail on this device, and the search over it. `MemoryStore` and `SQLiteStore` both fit.
public protocol MailStoring: AnyObject, Sendable {
    func save(folders: [MailFolder], account: String) throws      // replaces that account's folder list
    func folders() throws -> [MailFolder]
    func save(messages: [MailMessage]) throws                     // insert or update by id
    func remove(messageIDs: [String]) throws
    func messages(inFolder folderID: String) throws -> [MailMessage]   // newest first
    func conversation(threadID: String) throws -> Conversation?  // over ALL folders, each Message-ID once
    func messages(fromAddress address: String) throws -> [MailMessage] // "everything with this person"
    func highestUID(inFolder folderID: String) throws -> UInt32?
    func save(body: MailBody, for messageID: String) throws
    func body(for messageID: String) throws -> MailBody?
    func search(_ query: SearchQuery, limit: Int) throws -> [MailMessage] // newest first, never ranked
    /// The date of the oldest mail on this device — "searched back to March 2019".
    func oldestDate() throws -> Date?
    /// The UIDVALIDITY remembered for a folder (nil = none yet).
    func uidValidity(forFolder folderID: String) throws -> UInt32?
    func setUIDValidity(_ value: UInt32, forFolder folderID: String) throws
    /// 0.21: what the copy knows about a sender's name (see SenderHistory).
    func senderHistory(name: String, address: String) throws -> SenderHistory
}

/// 0.21: what the mail copy knows about a sender's name, for the "known name, unknown address" warning.
public struct SenderHistory: Equatable, Sendable {
    public var otherAddresses: [String]      // other addresses that wrote with this same name and that the user has had mail with
    public var wroteToThisAddress: Bool      // the user ever wrote to this address
    public init(otherAddresses: [String], wroteToThisAddress: Bool) { self.otherAddresses = otherAddresses; self.wroteToThisAddress = wroteToThisAddress }
}

public extension MailStoring {
    /// 0.21: nothing known by default (the device copy answers it).
    func senderHistory(name: String, address: String) throws -> SenderHistory { SenderHistory(otherAddresses: [], wroteToThisAddress: true) }
    func uidValidity(forFolder folderID: String) throws -> UInt32? { nil }
    func setUIDValidity(_ value: UInt32, forFolder folderID: String) throws {}
}
