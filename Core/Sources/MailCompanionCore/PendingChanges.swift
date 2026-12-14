import Foundation

/// 0.21: a read / star change the server has not confirmed yet. Kept (in memory and on disk) until the server takes it,
/// tried again at each check, and laid over what a check brings so the user's change is never flipped back meanwhile.
public struct PendingFlagChange: Codable, Hashable, Sendable, Identifiable {
    public enum Flag: String, Codable, Sendable { case read, starred }
    public var id = UUID()
    public var accountID: String
    public var messages: [MailMessage]        // as they were when changed (folder + number = how the server finds them)
    public var flag: Flag
    public var value: Bool
    public var told = false                   // the user was told once that it did not reach the server
    public init(accountID: String, messages: [MailMessage], flag: Flag, value: Bool) {
        self.accountID = accountID; self.messages = messages; self.flag = flag; self.value = value
    }
}

public enum PendingFlagRules {
    /// A newer wish for the same mail and flag replaces the older one (read, then not read = only "not read" is left).
    public static func adding(_ change: PendingFlagChange, to list: [PendingFlagChange]) -> [PendingFlagChange] {
        let ids = Set(change.messages.map(\.messageID))
        var out: [PendingFlagChange] = []
        for var p in list {
            if p.flag == change.flag && p.accountID == change.accountID { p.messages.removeAll { ids.contains($0.messageID) } }
            if !p.messages.isEmpty { out.append(p) }
        }
        return out + [change]
    }

    /// The mails of `messages` whose flag differs from a pending wish, with the wish applied (to save after a check).
    /// Matched by Message-ID, so a mail that got its real number after a move is still found.
    public static func overlay(_ list: [PendingFlagChange], on messages: [MailMessage]) -> [MailMessage] {
        var want: [String: (read: Bool?, star: Bool?)] = [:]
        for p in list { for m in p.messages {
            var w = want[m.accountID + "|" + m.messageID] ?? (nil, nil)
            if p.flag == .read { w.read = p.value } else { w.star = p.value }
            want[m.accountID + "|" + m.messageID] = w
        } }
        guard !want.isEmpty else { return [] }
        return messages.compactMap { m in
            guard let w = want[m.accountID + "|" + m.messageID] else { return nil }
            var x = m
            if let r = w.read { x.isRead = r }
            if let s = w.star { x.isStarred = s }
            return x == m ? nil : x
        }
    }
}

/// 0.21 Undo after a move: the mails must be moved back under the SERVER's numbers, never under the stand-in numbers
/// this device gives a mail right after a move.
public enum UndoRules {
    /// Of `inFolder` (the target folder's mails as this device knows them after a check), the copies of `wanted`
    /// that carry a real server number, one per Message-ID; and the Message-IDs not found that way.
    public static func serverCopies(of wanted: [MailMessage], in inFolder: [MailMessage]) -> (found: [MailMessage], missing: [String]) {
        let ids = Set(wanted.map(\.messageID))
        var best: [String: MailMessage] = [:]
        for m in inFolder where ids.contains(m.messageID) && m.uid < Syncer.standInBase {
            if let b = best[m.messageID], b.uid >= m.uid { continue }
            best[m.messageID] = m
        }
        let missing = wanted.map(\.messageID).filter { best[$0] == nil }
        return (best.values.sorted { $0.uid < $1.uid }, Array(Set(missing)).sorted())
    }
}
