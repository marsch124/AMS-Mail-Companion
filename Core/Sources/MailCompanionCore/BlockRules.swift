import Foundation

/// Blocked senders: an address ("news@example.com") or everyone at a domain ("@example.com"). Always lower case.
public enum BlockRules {
    /// "  News@Example.com " → "news@example.com"; "@Example.com" or "example.com" → "@example.com"; "Name <a@b.example>" → "a@b.example". Nil when it is not an address or domain.
    public static func normalise(_ text: String) -> String? {
        var t = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let l = t.lastIndex(of: "<"), let g = t.lastIndex(of: ">"), l < g { t = String(t[t.index(after: l)..<g]).trimmingCharacters(in: .whitespaces) }
        guard !t.isEmpty, !t.contains(where: { $0.isWhitespace || $0 == "<" || $0 == ">" || $0 == "," }) else { return nil }
        func domainOK(_ d: String) -> Bool { d.contains(".") && !d.hasPrefix(".") && !d.hasSuffix(".") && !d.contains("@") }
        if t.hasPrefix("@") { let d = String(t.dropFirst()); return domainOK(d) ? t : nil }
        if !t.contains("@") { return domainOK(t) ? "@" + t : nil }
        let parts = t.components(separatedBy: "@")
        guard parts.count == 2, !parts[0].isEmpty, domainOK(parts[1]) else { return nil }
        return t
    }

    public static func isBlocked(_ address: String, by list: [String]) -> Bool {
        let a = address.trimmingCharacters(in: .whitespaces).lowercased()
        guard let at = a.lastIndex(of: "@") else { return false }
        let domain = String(a[at...])
        return list.contains { $0 == a || $0 == domain }
    }

    /// The list with the entry added (normalised); unchanged when it is invalid or already there.
    public static func adding(_ text: String, to list: [String]) -> [String] {
        guard let e = normalise(text), !list.contains(e) else { return list }
        return list + [e]
    }

    public static func removing(_ entry: String, from list: [String]) -> [String] { list.filter { $0 != entry } }

    /// What the list shows for an entry: the address, or "Everyone at example.com".
    public static func title(of entry: String) -> String { entry.hasPrefix("@") ? "Everyone at " + entry.dropFirst() : entry }

    /// The mails whose sender is blocked (the caller passes the mails of the Inboxes).
    public static func blockedMails(in messages: [MailMessage], by list: [String]) -> [MailMessage] {
        list.isEmpty ? [] : messages.filter { isBlocked($0.from.address, by: list) }
    }
}
