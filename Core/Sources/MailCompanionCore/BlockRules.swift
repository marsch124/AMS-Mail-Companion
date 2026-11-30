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

    /// Mail providers whose whole domain may never be blocked (it would sweep away friends and family).
    public static let sharedProviders: Set<String> = ["gmail.com", "googlemail.com", "icloud.com", "me.com", "mac.com", "outlook.com",
                                                      "hotmail.com", "live.com", "yahoo.com", "proton.me", "protonmail.com", "gmx.com", "gmx.de", "telia.com"]

    /// Why an entry must not be blocked, in plain words; nil when it is fine. `own` = the user's own addresses.
    public static func refusal(of entry: String, own: [String]) -> String? {
        let mine = own.map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        if mine.contains(entry) { return "That is your own address." }
        guard entry.hasPrefix("@") else { return nil }
        let d = String(entry.dropFirst())
        if mine.contains(where: { $0.hasSuffix("@" + d) }) { return "That is your own mail provider — block single addresses there instead." }
        if sharedProviders.contains(d) { return "Too many people use \(d) — block single addresses there instead." }
        return nil
    }

    /// The entries that may really be used: a refused entry in an old or hand-made list is simply ignored.
    public static func usable(_ list: [String], own: [String]) -> [String] { list.filter { refusal(of: $0, own: own) == nil } }

    public static func removing(_ entry: String, from list: [String]) -> [String] { list.filter { $0 != entry } }

    /// What the list shows for an entry: the address, or "Everyone at example.com".
    public static func title(of entry: String) -> String { entry.hasPrefix("@") ? "Everyone at " + entry.dropFirst() : entry }

    /// The mails whose sender is blocked (the caller passes the mails of the Inboxes).
    public static func blockedMails(in messages: [MailMessage], by list: [String]) -> [MailMessage] {
        list.isEmpty ? [] : messages.filter { isBlocked($0.from.address, by: list) }
    }
}
