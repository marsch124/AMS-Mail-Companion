import Foundation

public enum Threading {
    /// The subject without "Re:", "Fwd:", "Sv:", "Vs:", "Aw:", "Wg:", "Re[2]:" … in lower case, spaces tidied.
    public static func rootSubject(_ subject: String) -> String {
        var s = subject.trimmingCharacters(in: .whitespacesAndNewlines)
        let r = prefixRegex
        while let m = r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), m.range.length > 0,
              let range = Range(m.range, in: s) {
            s = String(s[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return s.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ").lowercased()
    }
    private static let prefixRegex = try! NSRegularExpression(pattern: #"^(re|fwd|fw|sv|vs|aw|wg)\s*(\[\d+\]|\(\d+\))?\s*:\s*"#, options: .caseInsensitive)

    /// Gives every mail its threadID. `known` maps a Message-ID to the threadID it already has.
    /// Links by In-Reply-To / References (any id of the chain; order of arrival does not matter; thread ids that turn out
    /// to be one conversation are merged). A mail without links joins a conversation with the same root subject when it
    /// shares a person with it (a sender, or someone in "Also send to") and is within 30 days.
    public static func assign(_ messages: [MailMessage], known: [String: String] = [:]) -> [MailMessage] {
        var uf = UnionFind()
        func key(_ m: MailMessage, _ i: Int) -> String { m.messageID.isEmpty ? "#\(i)" : m.messageID }
        for (i, m) in messages.enumerated() {
            let me = key(m, i)
            uf.add(me)
            for other in ([m.inReplyTo].compactMap { $0 } + m.references) where !other.isEmpty { uf.union(me, other) }
        }
        for (id, thread) in known where uf.contains(id) { uf.union(id, "\u{1}thread:" + thread) }
        // Fallback for mails without links.
        let bySubject = Dictionary(grouping: messages.indices) { rootSubject(messages[$0].subject) }
        for (subject, idx) in bySubject where !subject.isEmpty && idx.count > 1 {
            for a in idx { for b in idx where a < b {
                let ma = messages[a], mb = messages[b]
                guard isLinkFree(ma) || isLinkFree(mb), uf.find(key(ma, a)) != uf.find(key(mb, b)),
                      abs(ma.date.timeIntervalSince(mb.date)) <= 30 * 86400, sharePerson(ma, mb) else { continue }
                uf.union(key(ma, a), key(mb, b))
            } }
        }
        // One thread id per group: a known one (the smallest, so it is stable), else the oldest mail's id.
        var groupThread: [String: String] = [:]
        for g in uf.groups() {
            let knownIDs = g.filter { $0.hasPrefix("\u{1}thread:") }.map { String($0.dropFirst(8)) }.sorted()
            if let t = knownIDs.first { groupThread[uf.find(g[0])] = t }
        }
        let oldestFirst = messages.indices.sorted { messages[$0].date < messages[$1].date }
        var out = messages
        for i in oldestFirst {
            let root = uf.find(key(messages[i], i))
            if groupThread[root] == nil { groupThread[root] = "t:" + key(messages[i], i) }
            out[i].threadID = groupThread[root]!
        }
        return oldestFirst.map { out[$0] }
    }

    private static func isLinkFree(_ m: MailMessage) -> Bool { (m.inReplyTo ?? "").isEmpty && m.references.isEmpty }
    private static func sharePerson(_ a: MailMessage, _ b: MailMessage) -> Bool {
        let pa = Set(([a.from] + a.to + a.cc).map { $0.address.lowercased() })
        let pb = Set(([b.from] + b.to + b.cc).map { $0.address.lowercased() })
        let fa = a.from.address.lowercased(), fb = b.from.address.lowercased()
        if pb.contains(fa) || pa.contains(fb) { return true }          // a sender took part in the other mail
        let ccA = Set(a.cc.map { $0.address.lowercased() }), ccB = Set(b.cc.map { $0.address.lowercased() })
        return !ccA.isDisjoint(with: ccB)                              // the same people in "Also send to"
    }

    struct UnionFind {
        private var parent: [String: String] = [:]
        mutating func add(_ x: String) { if parent[x] == nil { parent[x] = x } }
        func contains(_ x: String) -> Bool { parent[x] != nil }
        mutating func find(_ x: String) -> String {
            add(x)
            var r = x
            while parent[r]! != r { r = parent[r]! }
            var c = x
            while parent[c]! != r { let n = parent[c]!; parent[c] = r; c = n }
            return r
        }
        mutating func union(_ a: String, _ b: String) {
            let ra = find(a), rb = find(b)
            if ra != rb { parent[max(ra, rb)] = min(ra, rb) }
        }
        mutating func groups() -> [[String]] {
            var g: [String: [String]] = [:]
            for k in Array(parent.keys) { g[find(k), default: []].append(k) }
            return Array(g.values)
        }
    }
}
