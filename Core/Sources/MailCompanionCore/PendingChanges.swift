import Foundation

/// 0.21: a read / star change the server has not confirmed yet. Kept (in memory and on disk) until the server takes it,
/// tried again at each check, and laid over what a check brings so the user's change is never flipped back meanwhile.
public struct PendingFlagChange: Codable, Hashable, Sendable, Identifiable {
    public enum Flag: String, Codable, Sendable { case read, starred }
    /// 0.21 review: only what the server needs to find a mail — never its subject, people or text (the file sits beside the drafts).
    public struct Target: Codable, Hashable, Sendable {
        public var accountID: String
        public var folderPath: String
        public var uid: UInt32
        public var messageID: String
        public var folderID: String { accountID + "|" + folderPath }
        /// A stand-in number (given right after a move, before the next check): the server does not know it.
        public var isStandIn: Bool { uid >= Syncer.standInBase }
        public init(accountID: String, folderPath: String, uid: UInt32, messageID: String) {
            self.accountID = accountID; self.folderPath = folderPath; self.uid = uid; self.messageID = messageID
        }
        public init(_ m: MailMessage) { self.init(accountID: m.accountID, folderPath: m.folderPath, uid: m.uid, messageID: m.messageID) }
        /// The bare mail a transport needs (folder + number); nothing else is filled in.
        public var bareMessage: MailMessage {
            MailMessage(accountID: accountID, folderPath: folderPath, uid: uid, messageID: messageID, subject: "", from: Person(address: ""), date: .distantPast)
        }
    }
    public var id = UUID()
    public var accountID: String
    public var targets: [Target]              // folder + number = how the server finds them; Message-ID = how a moved mail is found again
    public var flag: Flag
    public var value: Bool
    public var told = false                   // the user was told once that it did not reach the server
    public init(accountID: String, messages: [MailMessage], flag: Flag, value: Bool) {
        self.accountID = accountID; self.targets = messages.map(Target.init); self.flag = flag; self.value = value
    }
    private enum CodingKeys: String, CodingKey { case id, accountID, targets, messages, flag, value, told }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        accountID = try c.decode(String.self, forKey: .accountID)
        // A file of 0.21 before the review kept whole mails under "messages": only the four needed fields are read from it.
        targets = try c.decodeIfPresent([Target].self, forKey: .targets) ?? c.decodeIfPresent([Target].self, forKey: .messages) ?? []
        flag = try c.decode(Flag.self, forKey: .flag)
        value = try c.decode(Bool.self, forKey: .value)
        told = try c.decodeIfPresent(Bool.self, forKey: .told) ?? false
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id); try c.encode(accountID, forKey: .accountID); try c.encode(targets, forKey: .targets)
        try c.encode(flag, forKey: .flag); try c.encode(value, forKey: .value); try c.encode(told, forKey: .told)
    }
}

public enum PendingFlagRules {
    /// A newer wish for the same mail and flag replaces the older one (read, then not read = only "not read" is left).
    public static func adding(_ change: PendingFlagChange, to list: [PendingFlagChange]) -> [PendingFlagChange] {
        let ids = Set(change.targets.map(\.messageID))
        var out: [PendingFlagChange] = []
        for var p in list {
            if p.flag == change.flag && p.accountID == change.accountID { p.targets.removeAll { ids.contains($0.messageID) } }
            if !p.targets.isEmpty { out.append(p) }
        }
        return out + [change]
    }

    /// 0.21 review: a wish for a mail that still carries a stand-in number (moved, or put back by Undo, before the next
    /// check) is never sent under that number — the server would answer "done" and do nothing. After a check it is matched
    /// by Message-ID to the copies in that folder with the server's own numbers (every copy). A stand-in with no copy at all
    /// in the folder any more is dropped (the mail went elsewhere); one that is still only a stand-in keeps waiting.
    /// `folders`: the mails of the stand-ins' folders as this device knows them now.
    public static func resolved(_ change: PendingFlagChange, in folders: [MailMessage]) -> PendingFlagChange {
        var c = change
        var out: [PendingFlagChange.Target] = []
        for t in change.targets {
            guard t.isStandIn else { out.append(t); continue }
            let same = folders.filter { $0.folderID == t.folderID && $0.messageID == t.messageID }
            let real = same.filter { $0.uid < Syncer.standInBase }
            if !real.isEmpty { out += real.map(PendingFlagChange.Target.init) }
            else if !same.isEmpty { out.append(t) }
        }
        var seen = Set<String>()
        c.targets = out.filter { seen.insert($0.folderID + "|\($0.uid)").inserted }
        return c
    }

    /// The mails of `messages` whose flag differs from a pending wish, with the wish applied (to save after a check).
    /// Matched by Message-ID, so a mail that got its real number after a move is still found.
    public static func overlay(_ list: [PendingFlagChange], on messages: [MailMessage]) -> [MailMessage] {
        var want: [String: (read: Bool?, star: Bool?)] = [:]
        for p in list { for m in p.targets {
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
    /// that carry a real server number — as many per Message-ID as were moved (0.21 review: a list copy and a direct copy
    /// of one mail both come back), newest numbers first; and the Message-IDs not (all) found that way, once per copy missing.
    public static func serverCopies(of wanted: [MailMessage], in inFolder: [MailMessage]) -> (found: [MailMessage], missing: [String]) {
        var need: [String: Int] = [:]
        for m in wanted { need[m.messageID, default: 0] += 1 }
        var have: [String: [MailMessage]] = [:]
        var seen = Set<UInt32>()
        for m in inFolder where need[m.messageID] != nil && m.uid < Syncer.standInBase && seen.insert(m.uid).inserted {
            have[m.messageID, default: []].append(m)
        }
        var found: [MailMessage] = [], missing: [String] = []
        for (id, n) in need {
            let copies = (have[id] ?? []).sorted { $0.uid > $1.uid }.prefix(n)
            found += copies
            missing += Array(repeating: id, count: n - copies.count)
        }
        return (found.sorted { $0.uid < $1.uid }, missing.sorted())
    }
}

/// 0.21 review (M7): the stand-in Message-ID of a mail that has none. Built only from what stays the same when the mail
/// moves (sender, date, subject, size) with a fixed hash — before, it held the folder, the number and Swift's `hashValue`
/// (different at every launch), so such a mail could never be found again after a move and Undo always said it failed.
public enum MissingMessageID {
    public static func standIn(from: String, date: Date?, subject: String, size: Int?, accountID: String) -> String {
        let text = [from.lowercased(), date.map { String(Int64($0.timeIntervalSince1970)) } ?? "", subject, size.map(String.init) ?? ""].joined(separator: "\u{1F}")
        return "<no-id-\(StableHash.hex(text))@\(accountID.prefix(8)).invalid>"
    }
}

/// A short hash that is the same on every device and at every launch (FNV-1a, 64 bit) — never Swift's `hashValue`.
public enum StableHash {
    public static func hex(_ text: String) -> String {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for b in text.utf8 { h ^= UInt64(b); h = h &* 0x0000_0100_0000_01B3 }
        return String(h, radix: 16)
    }
}
