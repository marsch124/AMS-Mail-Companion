import Foundation

/// A transport that can also say which uids are on the server in a folder — cheap (one SEARCH, no mail text).
/// `IMAPTransport` fits. The Protocols.swift file is not changed; the Syncer asks `transport as? MailUIDListing`.
public protocol MailUIDListing: MailTransport {
    func uids(in folder: MailFolder) async throws -> [UInt32]
}

/// 0.16 "Search the server too": the server's own SEARCH in one folder (headers only, newest hits first, at most `limit`).
/// `IMAPTransport` fits; the screen asks `transport as? MailServerSearching`.
public protocol MailServerSearching: MailTransport {
    func searchServer(_ query: SearchQuery, in folder: MailFolder, limit: Int) async throws -> [MailMessage]
}

/// Read, starred, answered — what can change on a mail that is already on this Mac.
public struct MailFlags: Hashable, Sendable {
    public var isRead, isStarred, isAnswered: Bool
    public var size: Int?          // 0.15: RFC822.SIZE, so mail kept by an older version gets its size too
    public init(isRead: Bool, isStarred: Bool, isAnswered: Bool, size: Int? = nil) { self.isRead = isRead; self.isStarred = isStarred; self.isAnswered = isAnswered; self.size = size }
}

/// A transport that can hand over only the flags of the newest mails of a folder (new in 0.4). `IMAPTransport` fits.
public protocol MailFlagListing: MailTransport {
    func flags(in folder: MailFolder, newest: Int) async throws -> [UInt32: MailFlags]
}

/// Brings the device copy up to date with one account's server.
public enum Syncer {
    /// How many of the newest mails get their flags (read, starred) looked at again on every sync.
    public static let recentWindow = 200
    /// Numbers from here up are stand-ins on this Mac for mails just moved (the server's own come with the next check).
    public static let standInBase: UInt32 = 0xFF00_0000

    /// Folder list; then for each wanted folder (nil = Inbox only): what is new above the highest known uid, the flags of the
    /// newest `recentWindow` mails, and — when the transport can list uids — mails that left the folder on the server.
    /// `listFolders: false` = use the folder list remembered from last time (reading it from the server is the slow part of a
    /// check when an account has hundreds of folders). With no remembered list the server is always asked.
    /// Returns true when the folder list was read from the server in this run.
    @discardableResult
    public static func sync(account: MailAccount, transport: MailTransport, store: MailStoring, folderIDs: [String]? = nil, firstLoad: Int = 200,
                            listFolders: Bool = true) async throws -> Bool {
        let known = try store.folders().filter { $0.accountID == account.id }
        var folders = known
        var didList = false
        if listFolders || known.isEmpty {
            do {
                let listed = try await transport.folders()
                if !listed.isEmpty { try store.save(folders: listed, account: account.id); folders = listed }
                didList = true
            } catch {
                // The folder list could not be read this time (a slow server): carry on with the folders known from last time.
                if known.isEmpty { throw error }
            }
        }
        let wanted = folders.filter { f in folderIDs.map { $0.contains(f.id) } ?? (f.role == .inbox) }
        // Message-ID → threadID of this account. Built once, only when something new arrives.
        // (The store lane's SQLite could answer "which threadID has this Message-ID" with one indexed query instead.)
        var stored: [MailMessage]?
        func storedMessages() throws -> [MailMessage] {
            if let s = stored { return s }
            var all: [MailMessage] = []
            for f in try store.folders() where f.accountID == account.id { all += try store.messages(inFolder: f.id) }
            stored = all; return all
        }
        for folder in wanted {
            // UIDVALIDITY changed on the server: the uids we remember mean nothing. Drop this folder's mails from the device copy
            // (the server is never touched) and load the folder afresh. First time we see a value, we only remember it.
            var firstVisit = false
            if let now = try await transport.uidValidity(of: folder) {
                firstVisit = try store.uidValidity(forFolder: folder.id) == nil
                if let before = try store.uidValidity(forFolder: folder.id), before != now {
                    try store.remove(messageIDs: try store.messages(inFolder: folder.id).map(\.id))
                    stored = nil
                }
                try store.setUIDValidity(now, forFolder: folder.id)
            }
            // A folder never read by a check but holding mail kept from a server search (0.16): load its newest window as for a new folder.
            let top = firstVisit ? nil : try store.highestUID(inFolder: folder.id)
            var incoming: [MailMessage]
            var flagsOnly: [UInt32: MailFlags] = [:]
            if let top, let lister = transport as? MailFlagListing {
                // Known folder (new in 0.4): the whole details only of mail that is new, and just the flags of the newest —
                // before, every check fetched the whole details of the newest 200 mails again.
                incoming = try await transport.summaries(in: folder, afterUID: top, limit: firstLoad).filter { $0.uid > top }
                flagsOnly = try await lister.flags(in: folder, newest: recentWindow)
            } else {
                // The newest window: it carries the new mails (when fewer than a window are new) and the current flags.
                let recent = try await transport.summaries(in: folder, afterUID: nil, limit: max(firstLoad, recentWindow))
                incoming = recent
                if let top, let lowest = recent.map(\.uid).min(), lowest > top + 1, recent.count >= max(firstLoad, recentWindow) {
                    // More than a window of new mails since last time: fetch the whole gap as well.
                    incoming += try await transport.summaries(in: folder, afterUID: top, limit: firstLoad).filter { $0.uid > top }
                }
            }
            var byUID: [UInt32: MailMessage] = [:]
            for m in incoming { byUID[m.uid] = m }
            let stored = Dictionary(try store.messages(inFolder: folder.id).map { ($0.uid, $0) }, uniquingKeysWith: { a, _ in a })
            let fresh = byUID.values.filter { stored[$0.uid] == nil && (top == nil || $0.uid > top!) }
            var toSave: [MailMessage] = []
            if !fresh.isEmpty {
                var known: [String: String] = [:]
                for m in try storedMessages() { known[m.messageID] = m.threadID }
                let assigned = Threading.assign(Array(fresh), known: known)
                toSave += assigned
                toSave += try joinOlderConversations(assigned, stored: try storedMessages())
            }
            for m in byUID.values {
                // Also fills in the unsubscribe headers of mails kept by 0.1 (it did not read them).
                guard let old = stored[m.uid], old.isRead != m.isRead || old.isStarred != m.isStarred || old.isAnswered != m.isAnswered
                        || (old.unsubscribe == nil && m.unsubscribe != nil)
                        || (old.authResults == nil && m.authResults != nil) || (old.replyTo == nil && m.replyTo != nil) else { continue }
                var u = old; u.isRead = m.isRead; u.isStarred = m.isStarred; u.isAnswered = m.isAnswered
                if old.unsubscribe == nil { u.unsubscribe = m.unsubscribe; u.unsubscribeOneClick = m.unsubscribeOneClick }
                if old.authResults == nil { u.authResults = m.authResults }      // 0.21: mails kept before 0.21 get them too
                if old.replyTo == nil { u.replyTo = m.replyTo }
                toSave.append(u)
            }
            for (uid, f) in flagsOnly {
                guard let old = stored[uid], byUID[uid] == nil, old.isRead != f.isRead || old.isStarred != f.isStarred || old.isAnswered != f.isAnswered
                        || (old.size == nil && f.size != nil) else { continue }
                var u = old; u.isRead = f.isRead; u.isStarred = f.isStarred; u.isAnswered = f.isAnswered
                if old.size == nil { u.size = f.size }
                toSave.append(u)
            }
            if !toSave.isEmpty { try store.save(messages: toSave) }
            // Asked AFTER the summaries, so a mail that arrives in between is never taken for a removed one.
            if let lister = transport as? MailUIDListing { try reconcile(folder: folder, serverUIDs: try await lister.uids(in: folder), store: store) }
        }
        return didList
    }

    /// A mail that arrives LATE can be the parent of mails already on the device (the reply was synced first): those
    /// conversations take the parent's threadID, so the whole conversation reads as one.
    static func joinOlderConversations(_ arrived: [MailMessage], stored: [MailMessage]) -> [MailMessage] {
        let thread = Dictionary(arrived.map { ($0.messageID, $0.threadID) }, uniquingKeysWith: { a, _ in a })
        var rename: [String: String] = [:]   // old threadID → new threadID
        for s in stored {
            for ref in ([s.inReplyTo].compactMap { $0 } + s.references) {
                if let t = thread[ref], t != s.threadID, rename[s.threadID] == nil, !arrived.contains(where: { $0.threadID == s.threadID }) { rename[s.threadID] = t }
            }
        }
        guard !rename.isEmpty else { return [] }
        return stored.compactMap { s in rename[s.threadID].map { var m = s; m.threadID = $0; return m } }
    }

    /// Takes away from the device copy the mails of `folder` whose uid is no longer on the server (moved or deleted elsewhere).
    /// Returns the ids removed.
    @discardableResult
    public static func reconcile(folder: MailFolder, serverUIDs: [UInt32], store: MailStoring) throws -> [String] {
        let onServer = Set(serverUIDs)
        let gone = try store.messages(inFolder: folder.id).filter { !onServer.contains($0.uid) }.map(\.id)
        if !gone.isEmpty { try store.remove(messageIDs: gone) }
        return gone
    }
}
