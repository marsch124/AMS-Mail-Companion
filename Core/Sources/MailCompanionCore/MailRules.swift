import Foundation

public enum SenderSuggestions {
    /// The folders where mails from this sender were filed most often (never Inbox, Sent, Drafts, Trash, Junk).
    public static func folderIDs(for sender: Person, in store: MailStoring, limit: Int = 3) -> [String] {
        guard limit > 0, let mails = try? store.messages(fromAddress: sender.address) else { return [] }
        let roles = Dictionary(((try? store.folders()) ?? []).map { ($0.id, $0.role) }, uniquingKeysWith: { a, _ in a })
        let skip: Set<FolderRole> = [.inbox, .sent, .drafts, .trash, .junk]
        var count: [String: Int] = [:], newest: [String: Date] = [:]
        for m in mails where m.from.address.caseInsensitiveCompare(sender.address) == .orderedSame {
            let id = m.folderID
            if let role = roles[id], skip.contains(role) { continue }
            if roles[id] == nil, m.folderPath.uppercased() == "INBOX" { continue }
            count[id, default: 0] += 1
            newest[id] = max(newest[id] ?? .distantPast, m.date)
        }
        return count.keys.sorted {
            count[$0]! != count[$1]! ? count[$0]! > count[$1]! : (newest[$0]! != newest[$1]! ? newest[$0]! > newest[$1]! : $0 < $1)
        }.prefix(limit).map { $0 }
    }
}

public enum KeyMap {
    /// Keys that two or more actions use, after the user's changes.
    public static func clashes(in settings: AppSettings) -> [KeyStroke: [MailAction]] {
        var by: [KeyStroke: [MailAction]] = [:]
        for a in MailAction.allCases { if let k = settings.key(for: a) { by[k, default: []].append(a) } }
        return by.filter { $0.value.count > 1 }
    }
    /// The action a key press means (the first one in the list if two share the key).
    public static func action(for stroke: KeyStroke, in settings: AppSettings) -> MailAction? {
        MailAction.allCases.first { settings.key(for: $0) == stroke }
    }
}
