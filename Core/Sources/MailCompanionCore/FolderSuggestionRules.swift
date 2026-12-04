import Foundation

/// 0.17: "Where this sender's mail went before" — the folders where mail from a sender already sits.
public enum FolderSuggestionRules {
    private static let skip: Set<FolderRole> = [.inbox, .sent, .drafts, .trash, .junk]

    /// At most 3 of `folders` (the caller passes the folders of the one account that may be chosen), the one with most mail from
    /// this sender first. Mail counts when it is from the same address; only when there is none, mail from the same domain counts —
    /// unless the domain is a big provider (gmail.com, icloud.com …). Never Inbox, Sent, Drafts, Trash or Junk.
    public static func suggest(for sender: Person, in messages: [MailMessage], folders: [MailFolder]) -> [MailFolder] {
        let usable = Dictionary(folders.filter { !skip.contains($0.role) }.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let address = sender.address.trimmingCharacters(in: .whitespaces).lowercased()
        guard !address.isEmpty, !usable.isEmpty else { return [] }
        func pick(_ match: (String) -> Bool) -> [MailFolder] {
            var count: [String: Int] = [:], newest: [String: Date] = [:]
            for m in messages where match(m.from.address.trimmingCharacters(in: .whitespaces).lowercased()) && usable[m.folderID] != nil {
                count[m.folderID, default: 0] += 1
                newest[m.folderID] = max(newest[m.folderID] ?? .distantPast, m.date)
            }
            return count.keys.sorted {
                count[$0]! != count[$1]! ? count[$0]! > count[$1]! : (newest[$0]! != newest[$1]! ? newest[$0]! > newest[$1]! : $0 < $1)
            }.prefix(3).compactMap { usable[$0] }
        }
        let same = pick { $0 == address }
        if !same.isEmpty { return same }
        guard let at = address.lastIndex(of: "@") else { return [] }
        let domain = String(address[address.index(after: at)...])
        guard !domain.isEmpty, !BlockRules.sharedProviders.contains(domain) else { return [] }
        return pick { $0.hasSuffix("@" + domain) }
    }
}
