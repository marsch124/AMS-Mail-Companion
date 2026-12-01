import Foundation

/// The device copy kept in memory: for tests, pictures and the demo. `SQLiteStore` is the real one.
public final class MemoryStore: MailStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var allFolders: [MailFolder] = []
    private var all: [String: MailMessage] = [:]
    private var bodies: [String: MailBody] = [:]
    private var validity: [String: UInt32] = [:]
    public init() {}
    private func locked<T>(_ work: () -> T) -> T { lock.lock(); defer { lock.unlock() }; return work() }

    public func save(folders: [MailFolder], account: String) throws { locked { allFolders.removeAll { $0.accountID == account }; allFolders += folders } }
    public func folders() throws -> [MailFolder] { locked { allFolders } }
    public func save(messages: [MailMessage]) throws { locked { for m in messages { all[m.id] = m } } }
    public func remove(messageIDs: [String]) throws { locked { for id in messageIDs { all[id] = nil; bodies[id] = nil } } }
    public func messages(inFolder folderID: String) throws -> [MailMessage] { locked { all.values.filter { $0.folderID == folderID }.sorted { $0.date > $1.date } } }
    public func conversation(threadID: String) throws -> Conversation? {
        locked {
            var seen = Set<String>()
            let ms = all.values.filter { $0.threadID == threadID }.sorted { $0.date < $1.date }.filter { seen.insert($0.messageID).inserted }
            return ms.isEmpty ? nil : Conversation(id: threadID, messages: ms)
        }
    }
    public func messages(fromAddress address: String) throws -> [MailMessage] {
        locked { all.values.filter { $0.from.address.caseInsensitiveCompare(address) == .orderedSame || $0.to.contains { $0.address.caseInsensitiveCompare(address) == .orderedSame } }.sorted { $0.date > $1.date } }
    }
    public func highestUID(inFolder folderID: String) throws -> UInt32? { locked { all.values.filter { $0.folderID == folderID && $0.uid < Syncer.standInBase }.map(\.uid).max() } }
    public func save(body: MailBody, for messageID: String) throws { locked { bodies[messageID] = body } }
    public func body(for messageID: String) throws -> MailBody? { locked { bodies[messageID] } }
    public func search(_ query: SearchQuery, limit: Int) throws -> [MailMessage] {
        locked {
            var words: [String] = []; var inQuote = false; var current = ""
            for ch in query.words.lowercased() {
                if ch == "\"" { inQuote.toggle(); if !inQuote, !current.isEmpty { words.append(current); current = "" } }
                else if ch == " " && !inQuote { if !current.isEmpty { words.append(current); current = "" } }
                else { current.append(ch) }
            }
            if !current.isEmpty { words.append(current) }
            return Array(all.values.filter { m in
                let hay = (m.subject + " " + m.from.name + " " + m.from.address + " " + m.preview + " " + (bodies[m.id]?.text ?? "")).lowercased()
                return words.allSatisfy { hay.contains($0) }
                    && (query.from.map { m.from.address.lowercased().contains($0.lowercased()) || m.from.name.lowercased().contains($0.lowercased()) } ?? true)
                    && (query.after.map { m.date >= $0 } ?? true) && (query.before.map { m.date < $0 } ?? true)
                    && (!query.hasAttachment || m.hasAttachment)
                    && (query.folderID.map { m.folderID == $0 } ?? true) && (query.accountID.map { m.accountID == $0 } ?? true)
            }.sorted { $0.date > $1.date }.prefix(limit))
        }
    }
    public func uidValidity(forFolder folderID: String) throws -> UInt32? { locked { validity[folderID] } }
    public func setUIDValidity(_ value: UInt32, forFolder folderID: String) throws { locked { validity[folderID] = value } }
    public func oldestDate() throws -> Date? { locked { all.values.map(\.date).min() } }
}
