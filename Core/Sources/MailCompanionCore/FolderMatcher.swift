import Foundation

public enum FolderMatcher {
    public struct Hit: Hashable, Sendable, Identifiable {
        public var folder: MailFolder
        public var matched: [Range<String.Index>]   // the letters to highlight in folder.name
        public var isSuggested: Bool                // "Suggested" (recent or this sender's usual folder)
        public var id: String { folder.id }
    }

    private static let opts: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    /// Folders for the typed letters. Every typed word must match the start of a word of the folder's name or of its
    /// parents' names (inside-a-word matches count too, but rank later).
    /// Order: suggested, recently used, word-start before inside-word, then by name.
    public static func hits(for typed: String, in folders: [MailFolder], recent: [String] = [], suggested: [String] = []) -> [Hit] {
        let words = typed.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        var scored: [(Hit, Int)] = []
        for f in folders {
            var ranges: [Range<String.Index>] = []
            var worst = 0
            var ok = true
            for w in words {
                guard let m = match(w, in: f) else { ok = false; break }
                worst = max(worst, m.rank)
                if let r = m.range { ranges.append(r) }
            }
            guard ok else { continue }
            let merged = ranges.sorted { $0.lowerBound < $1.lowerBound }
            scored.append((Hit(folder: f, matched: merged, isSuggested: suggested.contains(f.id)), worst))
        }
        func ri(_ h: Hit) -> Int { recent.firstIndex(of: h.folder.id) ?? Int.max }
        func si(_ h: Hit) -> Int { suggested.firstIndex(of: h.folder.id) ?? Int.max }
        return scored.sorted { a, b in
            if a.0.isSuggested != b.0.isSuggested { return a.0.isSuggested }
            if a.0.isSuggested, si(a.0) != si(b.0) { return si(a.0) < si(b.0) }
            if ri(a.0) != ri(b.0) { return ri(a.0) < ri(b.0) }
            if a.1 != b.1 { return a.1 < b.1 }
            return a.0.folder.name.localizedCaseInsensitiveCompare(b.0.folder.name) == .orderedAscending
        }.map(\.0)
    }

    /// "iCloud · Leisure": the account, then the folders above.
    public static func pathLabel(_ folder: MailFolder, accountName: String) -> String {
        ([accountName] + folder.parents).joined(separator: " · ")
    }

    /// "iCloud · 03 Home · 02 IT · SW": the account, the folders above, and the folder itself.
    public static func fullPathLabel(_ folder: MailFolder, accountName: String) -> String {
        ([accountName] + folder.parents + [folder.name]).filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// rank 0 = word start in the name, 1 = word start in a parent, 2 = inside a word of the name, 3 = inside a parent word.
    private static func match(_ typed: String, in f: MailFolder) -> (rank: Int, range: Range<String.Index>?)? {
        let name = f.name
        let nameWords = wordRanges(name)
        for r in nameWords {
            if let hit = name.range(of: typed, options: opts.union(.anchored), range: r.lowerBound..<r.upperBound) { return (0, hit) }
        }
        for p in f.parents { for r in wordRanges(p) where p.range(of: typed, options: opts.union(.anchored), range: r) != nil { return (1, nil) } }
        for r in nameWords {
            if let hit = name.range(of: typed, options: opts, range: r.lowerBound..<r.upperBound) { return (2, hit) }
        }
        for p in f.parents { for r in wordRanges(p) where p.range(of: typed, options: opts, range: r) != nil { return (3, nil) } }
        return nil
    }

    private static func wordRanges(_ s: String) -> [Range<String.Index>] {
        var out: [Range<String.Index>] = []
        var start: String.Index?
        var i = s.startIndex
        while i < s.endIndex {
            let c = s[i]
            if c.isLetter || c.isNumber { if start == nil { start = i } }
            else if let st = start { out.append(st..<i); start = nil }
            i = s.index(after: i)
        }
        if let st = start { out.append(st..<s.endIndex) }
        return out
    }
}
