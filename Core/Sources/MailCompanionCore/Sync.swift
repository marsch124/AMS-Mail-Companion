import Foundation

/// Brings the device copy up to date with one account's server. First simple form; the engine lane owns this file.
public enum Syncer {
    /// Folder list, then the new mails of the given folders (nil = Inbox only).
    public static func sync(account: MailAccount, transport: MailTransport, store: MailStoring, folderIDs: [String]? = nil, firstLoad: Int = 200) async throws {
        let folders = try await transport.folders()
        if !folders.isEmpty { try store.save(folders: folders, account: account.id) }
        let wanted = folders.filter { f in folderIDs.map { $0.contains(f.id) } ?? (f.role == .inbox) }
        for folder in wanted {
            let top = try store.highestUID(inFolder: folder.id)
            let fresh = try await transport.summaries(in: folder, afterUID: top, limit: firstLoad)
            guard !fresh.isEmpty else { continue }
            var known: [String: String] = [:]
            for f in try store.folders() { for m in try store.messages(inFolder: f.id) { known[m.messageID] = m.threadID } }
            try store.save(messages: Threading.assign(fresh, known: known))
        }
    }
}
