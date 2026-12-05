import Foundation

/// Pure helpers of the engine lane: they need no network, so they are tested with `swift test`.
public enum EngineText {

    // MARK: HTML → plain text

    /// Plain text from HTML: scripts, styles and tags go, entities are decoded, line breaks stay.
    public static func plainText(fromHTML html: String) -> String {
        var s = html
        s = replace(#"<!--.*?-->"#, in: s, with: "")
        for tag in ["script", "style", "head", "title"] {
            s = replace("<\(tag)\\b[^>]*>.*?</\(tag)\\s*>", in: s, with: "")
        }
        s = replace(#"<br\s*/?>"#, in: s, with: "\n")
        s = replace(#"<hr\b[^>]*>"#, in: s, with: "\n")
        s = replace(#"</(p|div|tr|h[1-6]|ul|ol|table|blockquote|section|article|header|footer)\s*>"#, in: s, with: "\n")
        s = replace(#"<li\b[^>]*>"#, in: s, with: "\n- ")
        s = replace(#"</t[dh]\s*>"#, in: s, with: " ")
        s = replace(#"<[^>]*>"#, in: s, with: "")
        s = decodeEntities(s)
        s = s.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        var lines = s.components(separatedBy: "\n").map { line -> String in
            let collapsed = replace(#"[ \t\u{00A0}]+"#, in: line, with: " ")
            return collapsed.trimmingCharacters(in: .whitespaces)
        }
        // At most one empty line in a row; none at the start or the end.
        var out: [String] = []
        for l in lines { if l.isEmpty, out.last?.isEmpty ?? true { continue }; out.append(l) }
        lines = out
        while lines.last?.isEmpty == true { lines.removeLast() }
        return lines.joined(separator: "\n")
    }

    /// True when a "plain text" part is really HTML source (some senders put the whole page in the text part).
    /// Strict on purpose: a document start, or a head/body pair, so mail that merely mentions a tag stays as written.
    public static func looksLikeHTMLSource(_ text: String) -> Bool {
        let head = text.prefix(2000).lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if head.hasPrefix("<!doctype html") || head.hasPrefix("<html") { return true }
        let t = text.lowercased()
        return t.contains("<head>") && t.contains("<body")
    }

    /// The text to show: HTML source in a text part becomes readable text, anything else stays as it is.
    public static func readableText(_ text: String) -> String {
        looksLikeHTMLSource(text) ? plainText(fromHTML: text) : text
    }

    private static func replace(_ pattern: String, in s: String, with template: String) -> String {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else { return s }
        return re.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: NSRegularExpression.escapedTemplate(for: template))
    }

    private static let named: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ", "copy": "©", "reg": "®", "euro": "€",
        "hellip": "…", "ndash": "–", "mdash": "—", "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”", "bull": "•",
        "middot": "·", "trade": "™", "laquo": "«", "raquo": "»", "pound": "£", "yen": "¥", "cent": "¢", "deg": "°",
        "auml": "ä", "ouml": "ö", "uuml": "ü", "Auml": "Ä", "Ouml": "Ö", "Uuml": "Ü", "szlig": "ß", "aring": "å", "Aring": "Å",
        "eacute": "é", "egrave": "è", "ecirc": "ê", "aacute": "á", "agrave": "à", "iacute": "í", "oacute": "ó", "uacute": "ú",
        "ntilde": "ñ", "ccedil": "ç", "oslash": "ø", "Oslash": "Ø", "aelig": "æ", "AElig": "Æ", "Eacute": "É",
    ]

    /// `&amp;` `&nbsp;` `&#228;` `&#xE4;` → the characters.
    public static func decodeEntities(_ s: String) -> String {
        guard s.contains("&"), let re = try? NSRegularExpression(pattern: #"&(#[xX][0-9a-fA-F]+|#[0-9]+|[A-Za-z][A-Za-z0-9]*);"#) else { return s }
        var result = ""; var last = s.startIndex
        for m in re.matches(in: s, range: NSRange(s.startIndex..., in: s)) {
            guard let whole = Range(m.range, in: s), let inner = Range(m.range(at: 1), in: s) else { continue }
            result += s[last..<whole.lowerBound]
            let name = String(s[inner]); var replacement: String?
            if name.hasPrefix("#") {
                let digits = name.dropFirst()
                let code = digits.first == "x" || digits.first == "X" ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
                replacement = code.flatMap { Unicode.Scalar($0) }.map { String(Character($0)) }
            } else { replacement = named[name] }
            result += replacement ?? String(s[whole])
            last = whole.upperBound
        }
        result += s[last...]
        return result
    }

    // MARK: Preview

    /// The first new words of a text, quotes cut away, on one line.
    public static func preview(fromText text: String, maxLength: Int = 140) -> String {
        let fresh = QuoteFolder.split(text).fresh
        let oneLine = fresh.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
        return oneLine.count <= maxLength ? oneLine : String(oneLine.prefix(maxLength)) + "…"
    }

    // MARK: Attachments

    /// Whether a MIME part is an attachment the user sees in the list (not the text, not an inline picture of the HTML).
    public static func isAttachment(contentType: String, disposition: String?, filename: String?, contentID: String?) -> Bool {
        let type = contentType.lowercased().components(separatedBy: ";").first?.trimmingCharacters(in: .whitespaces) ?? ""
        if type.hasPrefix("multipart/") { return false }
        let disp = disposition?.lowercased().trimmingCharacters(in: .whitespaces) ?? ""
        if disp.hasPrefix("attachment") { return true }
        let hasName = !(filename ?? "").isEmpty
        if disp.hasPrefix("inline") { return hasName && contentID == nil && !type.hasPrefix("text/plain") && !type.hasPrefix("text/html") }
        if type == "text/plain" || type == "text/html" { return hasName }
        if type == "message/rfc822" { return true }
        return hasName || !type.hasPrefix("text/")
    }
}

/// Which role a server folder has — from its special-use marks first, then from its usual names.
public enum EngineFolders {
    /// `special` holds the server's marks without the backslash, lower case: "sent", "drafts", "trash", "junk", "archive", "all", "inbox".
    public static func role(path: String, delimiter: String, special: Set<String>) -> FolderRole {
        if path.caseInsensitiveCompare("INBOX") == .orderedSame || special.contains("inbox") { return .inbox }
        if special.contains("sent") { return .sent }
        if special.contains("drafts") { return .drafts }
        if special.contains("trash") { return .trash }
        if special.contains("junk") { return .junk }
        if special.contains("archive") || special.contains("all") { return .archive }
        return roleByName(path: path, delimiter: delimiter) ?? .other
    }

    /// iCloud: "Sent Messages", "Deleted Messages" … Gmail: "[Gmail]/Sent Mail", "[Gmail]/All Mail" …
    public static func roleByName(path: String, delimiter: String) -> FolderRole? {
        let parts = path.components(separatedBy: delimiter.isEmpty ? "/" : delimiter)
        guard let last = parts.last?.lowercased() else { return nil }
        let parents = parts.dropLast().map { $0.lowercased() }
        guard parents.isEmpty || parents == ["[gmail]"] || parents == ["[google mail]"] else { return nil }
        switch last {
        case "sent", "sent messages", "sent items", "sent mail": return .sent
        case "drafts", "draft": return .drafts
        case "trash", "deleted messages", "deleted items", "bin": return .trash
        case "junk", "junk email", "junk mail", "spam": return .junk
        case "archive", "archives", "all mail": return .archive
        default: return nil
        }
    }

    /// True when the list names a Sent and a Trash folder — then no second question to the server is needed.
    public static func hasUsualRoles(_ folders: [MailFolder]) -> Bool {
        let roles = Set(folders.map(\.role))
        return roles.contains(.sent) && roles.contains(.trash)
    }

    /// Roles for a whole list: each role goes to ONE folder (the first listed), so "Put away" and "Trash" are never ambiguous.
    public static func folders(accountID: String, entries: [(path: String, delimiter: String, special: Set<String>)]) -> [MailFolder] {
        var taken = Set<FolderRole>()
        // Marks from the server win over guessed names.
        var roles = entries.map { role(path: $0.path, delimiter: $0.delimiter, special: $0.special) }
        for pass in 0..<2 {
            for i in entries.indices where roles[i] != .other {
                let fromServer = !entries[i].special.isDisjoint(with: ["inbox", "sent", "drafts", "trash", "junk", "archive", "all"]) || roles[i] == .inbox
                if (pass == 0) == fromServer {
                    if taken.contains(roles[i]) { roles[i] = .other } else { taken.insert(roles[i]) }
                }
            }
        }
        return entries.indices.map { MailFolder(accountID: accountID, path: entries[$0].path, role: roles[$0], delimiter: entries[$0].delimiter) }
    }
}

/// Pure helpers for the headers a mail carries and the line it goes out with.
public enum EngineHeaders {
    /// A header value as one line: folded lines (CRLF/LF + spaces or tabs) joined by a single space, ends trimmed.
    public static func unfold(_ value: String) -> String {
        value.replacingOccurrences(of: #"\r?\n[ \t]+"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The List-Unsubscribe value (raw, unfolded; nil when absent or empty) and whether List-Unsubscribe-Post asks for one-click
    /// (true only with "List-Unsubscribe=One-Click"; nil otherwise). `headers` may use any capitalisation of the names.
    public static func unsubscribe(from headers: [String: String]) -> (value: String?, oneClick: Bool?) {
        var lower: [String: String] = [:]
        for (k, v) in headers { lower[k.lowercased()] = v }
        let value = lower["list-unsubscribe"].map(unfold).flatMap { $0.isEmpty ? nil : $0 }
        let post = lower["list-unsubscribe-post"].map(unfold)?.lowercased() ?? ""
        let oneClick: Bool? = post.contains("list-unsubscribe=one-click") ? true : nil
        return (value, oneClick)
    }

    /// The display name for the From line: the person's name, trimmed and on one line; nil when empty.
    public static func senderName(personName: String?) -> String? {
        guard let p = personName else { return nil }
        let one = p.replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return one.isEmpty ? nil : one
    }

    /// The From line as it goes out: `Anna Berg <anna@example.com>`, or the bare address when there is no name.
    /// A name with special characters is quoted.
    public static func fromLine(personName: String?, address: String) -> String {
        guard let name = senderName(personName: personName) else { return address }
        let special = CharacterSet(charactersIn: "()<>[]:;@\\,.\"")
        if name.rangeOfCharacter(from: special) != nil {
            let escaped = name.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            return "\"\(escaped)\" <\(address)>"
        }
        return "\(name) <\(address)>"
    }
}

/// How a connection must be secured — decided from the port, never from what the server offers.
public enum ConnectionSecurity: Equatable, Sendable {
    /// TLS from the first byte.
    case tlsFromStart
    /// Plain greeting, then STARTTLS; if the server cannot upgrade, the connection is dropped BEFORE any password is sent.
    case upgradeRequired
    /// No encryption: only for a throwaway test server on this Mac.
    case plainLocalTestOnly

    /// IMAP: port 993 = TLS from the start; every other port must upgrade. SMTP: 465 = TLS from the start; every other (587) must upgrade.
    public static func forPort(_ port: Int, implicitTLSPort: Int) -> ConnectionSecurity {
        port == implicitTLSPort ? .tlsFromStart : .upgradeRequired
    }

    /// An override for tests is honoured for "no encryption" only on this Mac (localhost, 127.0.0.1, ::1); a real host is never sent a password in plain.
    public static func isLoopback(host: String) -> Bool {
        ["localhost", "127.0.0.1", "::1", "[::1]"].contains(host.lowercased())
    }
}
