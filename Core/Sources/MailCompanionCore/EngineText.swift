import Foundation

/// Pure helpers of the engine lane: they need no network, so they are tested with `swift test`.
public enum EngineText {

    // MARK: HTML → plain text

    /// 0.21: the most of a mail's HTML that becomes its plain text; a longer mail ends with a short note.
    public static let htmlLimit = 1_000_000
    public static let cutNote = "(This mail is very long: the rest is left out here. Show original shows all of it.)"

    /// Plain text from HTML: scripts, styles and tags go, entities are decoded, line breaks stay.
    /// 0.21: one pass over the text (crafted mail with thousands of unclosed "<style" froze the mail fetch before).
    public static func plainText(fromHTML html: String) -> String {
        let all = html.utf8
        let cut = all.count > htmlLimit
        let b = cut ? Array(all.prefix(htmlLimit)) : Array(all)
        let n = b.count
        var out: [UInt8] = []; out.reserveCapacity(n / 2)
        var noCloser = Set<String>()
        let newLineAfter: Set<String> = ["/p", "/div", "/tr", "/h1", "/h2", "/h3", "/h4", "/h5", "/h6", "/ul", "/ol", "/table", "/blockquote",
                                         "/section", "/article", "/header", "/footer"]
        var i = 0
        while i < n {
            let c = b[i]
            guard c == UInt8(ascii: "<") else { out.append(c); i += 1; continue }
            if HTMLScan.starts(b, at: i, with: "<!--") {                           // a comment (an unclosed one hides the rest, as in a browser)
                i = HTMLScan.find(b, "-->", from: i + 4).map { $0 + 3 } ?? n
                continue
            }
            guard let e = HTMLScan.tagEnd(b, from: i) else { out.append(contentsOf: b[i...]); break }
            let name = HTMLScan.name(b, at: i)
            switch name {
            case "script", "style", "head", "title":
                if !noCloser.contains(name), let close = HTMLScan.closing(name, in: b, from: e + 1) { i = close; continue }
                noCloser.insert(name)                                            // never closed: only the tag itself goes
            case "br", "hr": out.append(UInt8(ascii: "\n"))
            case "li": out.append(contentsOf: Array("\n- ".utf8))
            case "/td", "/th": out.append(UInt8(ascii: " "))
            default: if newLineAfter.contains(name) { out.append(UInt8(ascii: "\n")) }
            }
            i = e + 1
        }
        var s = String(decoding: out, as: UTF8.self)
        s = decodeEntities(s)
        s = s.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        var lines = s.components(separatedBy: "\n").map { line -> String in
            let collapsed = replace(#"[ \t\u{00A0}]+"#, in: line, with: " ")
            return collapsed.trimmingCharacters(in: .whitespaces)
        }
        // At most one empty line in a row; none at the start or the end.
        var kept: [String] = []
        for l in lines { if l.isEmpty, kept.last?.isEmpty ?? true { continue }; kept.append(l) }
        lines = kept
        while lines.last?.isEmpty == true { lines.removeLast() }
        if cut { lines += ["", cutNote] }
        return lines.joined(separator: "\n")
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

/// 0.21: small one-pass readers of HTML, on its bytes. None of them goes back over text it has read, so a crafted mail
/// (thousands of unclosed tags) costs as much as reading it once.
public enum HTMLScan {
    /// The index of the ">" that ends the tag starting at `i`; nil when there is none (then no later tag has one either).
    public static func tagEnd(_ b: [UInt8], from i: Int) -> Int? {
        var j = i + 1
        while j < b.count { if b[j] == UInt8(ascii: ">") { return j }; j += 1 }
        return nil
    }
    /// "div", "/div", "a" — the tag's name in lower case; "" for "<!DOCTYPE", "< b" and the like.
    public static func name(_ b: [UInt8], at i: Int) -> String {
        var j = i + 1, out = ""
        if j < b.count, b[j] == UInt8(ascii: "/") { out = "/"; j += 1 }
        let start = out.count
        while j < b.count, j - i < 40, isAlnum(b[j]) { out.append(Character(Unicode.Scalar(lower(b[j])))); j += 1 }
        return out.count == start ? "" : out
    }
    /// The value of one attribute inside the tag from `i` to `end` (the ">"); nil when the tag has none.
    public static func attribute(_ wanted: String, in b: [UInt8], from i: Int, to end: Int) -> String? {
        var j = i + 1
        while j < end, b[j] != UInt8(ascii: " ") && b[j] != UInt8(ascii: "\t") && b[j] != UInt8(ascii: "\n") && b[j] != UInt8(ascii: "\r") && b[j] != UInt8(ascii: "/") { j += 1 }
        while j < end {
            while j < end, isSpace(b[j]) || b[j] == UInt8(ascii: "/") { j += 1 }
            let nameStart = j
            while j < end, !isSpace(b[j]), b[j] != UInt8(ascii: "="), b[j] != UInt8(ascii: "/") { j += 1 }
            let name = String(decoding: b[nameStart..<j], as: UTF8.self).lowercased()
            while j < end, isSpace(b[j]) { j += 1 }
            var value: String?
            if j < end, b[j] == UInt8(ascii: "=") {
                j += 1
                while j < end, isSpace(b[j]) { j += 1 }
                if j < end, b[j] == UInt8(ascii: "\"") || b[j] == UInt8(ascii: "'") {
                    let q = b[j]; let vs = j + 1; j = vs
                    while j < end, b[j] != q { j += 1 }
                    value = String(decoding: b[vs..<j], as: UTF8.self); j += 1
                } else {
                    let vs = j
                    while j < end, !isSpace(b[j]) { j += 1 }
                    value = String(decoding: b[vs..<j], as: UTF8.self)
                }
            }
            if name == wanted { return value ?? "" }
            if j == nameStart { j += 1 }
        }
        return nil
    }
    /// The index just after "</name …>" from `from` on; nil when the tag is never closed.
    public static func closing(_ name: String, in b: [UInt8], from: Int) -> Int? {
        let needle = Array(("</" + name).utf8)
        var j = from
        while let at = findCaseless(b, needle, from: j) {
            let k = at + needle.count
            if k >= b.count { return nil }
            if b[k] == UInt8(ascii: ">") || isSpace(b[k]) || b[k] == UInt8(ascii: "/") { return (tagEnd(b, from: at) ?? b.count - 1) + 1 }
            j = k
        }
        return nil
    }
    public static func starts(_ b: [UInt8], at i: Int, with s: String) -> Bool {
        let p = Array(s.utf8)
        guard i + p.count <= b.count else { return false }
        for k in 0..<p.count where lower(b[i + k]) != lower(p[k]) { return false }
        return true
    }
    public static func find(_ b: [UInt8], _ s: String, from: Int) -> Int? { findCaseless(b, Array(s.utf8), from: from) }
    static func findCaseless(_ b: [UInt8], _ p: [UInt8], from: Int) -> Int? {
        guard !p.isEmpty, from >= 0, b.count >= p.count else { return nil }
        let first = lower(p[0])
        var i = from
        while i <= b.count - p.count {
            if lower(b[i]) == first {
                var k = 1
                while k < p.count, lower(b[i + k]) == lower(p[k]) { k += 1 }
                if k == p.count { return i }
            }
            i += 1
        }
        return nil
    }
    /// The text with every "<…>" taken out ("<" with no ">" after it stays).
    public static func withoutTags(_ s: String) -> String {
        guard s.contains("<") else { return s }
        let b = Array(s.utf8)
        var out: [UInt8] = []; out.reserveCapacity(b.count)
        var i = 0
        while i < b.count {
            if b[i] == UInt8(ascii: "<"), let e = tagEnd(b, from: i) { i = e + 1; continue }
            if b[i] == UInt8(ascii: "<") { out.append(contentsOf: b[i...]); break }
            out.append(b[i]); i += 1
        }
        return String(decoding: out, as: UTF8.self)
    }
    static func lower(_ c: UInt8) -> UInt8 { c >= 65 && c <= 90 ? c + 32 : c }
    static func isAlnum(_ c: UInt8) -> Bool { (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122) }
    static func isSpace(_ c: UInt8) -> Bool { c == 32 || c == 9 || c == 10 || c == 13 || c == 12 }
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

    /// 0.21: the Authentication-Results lines worth believing, joined by line breaks (at most 4,000 letters); nil when none.
    /// `fields` are in the mail's own order, top first. The user's own server (iCloud, Gmail) writes its lines at the top; a
    /// sender can add false ones further down, so only the FIRST line of each checker is kept, and when no known checker
    /// wrote one, only the topmost line.
    /// 0.21 review (L4): only the checker of the account's OWN provider counts (google.com for Gmail, Apple's for iCloud), and
    /// only in the run of lines at the very top — a sender who adds "mx.google.com; dkim=pass" to a mail for iCloud is ignored.
    public static func authResults(from fields: [(name: String, value: String)], kind: AccountKind? = nil) -> String? {
        let lines = fields.filter { $0.name.lowercased() == "authentication-results" }.map { unfold($0.value) }.filter { !$0.isEmpty }
        guard !lines.isEmpty else { return nil }
        let apple = ["icloud.com", "me.com", "apple.com", "mac.com"]
        let trusted: [String]
        switch kind {
        case .gmail?: trusted = ["google.com"]
        case .icloud?: trusted = apple
        default: trusted = ["google.com"] + apple
        }
        var seen = Set<String>(), kept: [String] = []
        for l in lines {
            let id = (l.split(separator: ";", maxSplits: 1).first.map(String.init) ?? "").split(separator: " ").first.map { $0.lowercased() } ?? ""
            guard trusted.contains(where: { id == $0 || id.hasSuffix("." + $0) }) else { break }   // the top run ends here
            if seen.insert(id).inserted { kept.append(l) }
        }
        if kept.isEmpty { kept = [lines[0]] }
        return String(kept.joined(separator: "\n").prefix(4000))
    }

    /// 0.21: one Message-ID as it may go into a header line: no line breaks, control letters or spaces, at most 250 letters.
    public static func messageIDToken(_ s: String) -> String? {
        let t = String(String.UnicodeScalarView(s.unicodeScalars.filter {
            !CharacterSet.controlCharacters.contains($0) && !CharacterSet.whitespacesAndNewlines.contains($0) && $0.isASCII
        }).prefix(250))
        return t.isEmpty ? nil : t
    }

    /// 0.21: In-Reply-To and References for an answer, cleaned (they come from the received mail, so a crafted value must
    /// never add a header line of its own). References keeps the first and the newest ids within about 1,900 letters.
    public static func threadingHeaders(inReplyTo: String?, references: [String]) -> [String: String] {
        var headers: [String: String] = [:]
        let reply = inReplyTo.flatMap(messageIDToken)
        if let r = reply { headers["In-Reply-To"] = r }
        var refs = references.compactMap(messageIDToken)
        if let r = reply, !refs.contains(r) { refs.append(r) }
        while refs.count > 1, refs.joined(separator: " ").count > 1900 { refs.remove(at: refs.count > 2 ? 1 : 0) }
        if !refs.isEmpty { headers["References"] = refs.joined(separator: " ") }
        return headers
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
