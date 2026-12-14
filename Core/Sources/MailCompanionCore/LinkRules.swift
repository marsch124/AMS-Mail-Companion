import Foundation

/// 0.8.1: long web addresses in a mail's text become short readable links ("circle.so ↗"), and leave the preview line.
/// His words: "Can we make it readable to a human?" (a notification mail that was mostly one long address three times).
public enum LinkRules {
    public enum Part: Equatable, Sendable {
        case text(String)
        case link(label: String, url: URL)
    }

    /// The text cut into plain words and links. "( https://… )" and "<https://…>" lose their brackets.
    public static func parts(_ text: String) -> [Part] {
        let found = links(in: text)
        guard !found.isEmpty else { return text.isEmpty ? [] : [.text(text)] }
        var parts: [Part] = []
        var cursor = text.startIndex
        for (range, url) in found {
            var lo = range.lowerBound, hi = range.upperBound
            var url = url
            // Brackets around the address go with it: "( url )", "(url)", "<url>". An address the sender's mail program
            // broke over several lines inside the brackets is put back together.
            if let open = bracketBefore(text, lo) {
                if let close = bracketAfter(text, hi), pair(text[open], text[text.index(before: close)]) { lo = open; hi = close }
                else if let (close, rest) = brokenTail(text, hi, closing: text[open] == "(" ? ")" : ">"),
                        let joined = URL(string: url.absoluteString + rest) { lo = open; hi = close; url = joined }
            }
            if lo < cursor { continue }
            var before = String(text[cursor..<lo])
            // "View comment ( url )" → "View comment circle.so ↗": one space, never a space before a line break.
            while before.hasSuffix(" ") || before.hasSuffix("\t") { before.removeLast() }
            if !before.isEmpty {
                parts.append(.text(before.hasSuffix("\n") ? before : before + " "))
            }
            parts.append(.link(label: label(for: url), url: url))
            cursor = hi
        }
        if cursor < text.endIndex { parts.append(.text(String(text[cursor...]))) }
        return parts
    }

    /// The text with every address taken out (for the grey preview line in the list).
    public static func withoutLinks(_ text: String) -> String {
        parts(text).map { if case let .text(t) = $0 { t } else { "" } }.joined()
    }

    /// "https://email.notification.circle.so/c/…" → "circle.so ↗"; "https://www.bbc.co.uk/news" → "bbc.co.uk ↗";
    /// a mail address → the address itself.
    public static func label(for url: URL) -> String {
        if url.scheme?.lowercased() == "mailto" { return url.absoluteString.dropFirst("mailto:".count).description }
        guard let host = url.host?.lowercased(), !host.isEmpty else { return "link ↗" }
        var bits = host.split(separator: ".").map(String.init)
        if bits.first == "www" { bits.removeFirst() }
        let keep: Int
        if bits.count >= 3, bits.last!.count == 2, ["co", "com", "org", "net", "ac", "gov", "edu"].contains(bits[bits.count - 2]) { keep = 3 }
        else { keep = 2 }
        return bits.suffix(keep).joined(separator: ".") + " ↗"
    }

    // MARK: The question before a link opens

    /// 0.17.3: what the "Open …?" question says. Mail senders wrap every link in a click counter
    /// ("c.vialoops.com/CL0/https:%2F%2Fdrime.cloud%2F…/4inqm…"); the rest is kept short.
    /// 0.21: the title ALWAYS names the site the browser really contacts. The address inside a click counter shows as a
    /// "Goes on to …" line only when the first site is a known click counter (or the same site); an unknown site that carries
    /// another address inside it is a warning, with both named ("evil.example/https://paypal.com" once read "Open paypal.com?").
    public struct Question: Equatable, Sendable {
        public var title: String      // "Open vialoops.com?"
        public var detail: String     // "Goes on to drime.cloud/docs/1/010001a2…"
        public var careful = false    // true: an unknown site carries another address inside the link
    }

    public static func question(for url: URL) -> Question {
        if url.scheme?.lowercased() == "mailto" { return mailQuestion(url) }
        guard let host = url.host?.lowercased(), !host.isEmpty else {
            return Question(title: "Open this link?", detail: shorten(url.absoluteString, 70))
        }
        let site = DomainRules.isIPAddress(host) ? host : DomainRules.registrable(host)
        var detail: String, careful = false
        let target = destination(of: url)
        if target != url, let on = target.host?.lowercased(), on != host {
            if isClickCounter(host) || DomainRules.registrable(on) == DomainRules.registrable(host) {
                detail = "Goes on to " + shorten(noWWW(on) + (target.path == "/" ? "" : target.path), 70)
                if target.query != nil { detail += "\n(with extra details after the “?”, left out here)" }
                detail += "\n\nThe link first goes through \(host), which usually counts who clicks."
            } else {
                careful = true
                detail = "Careful: this link goes to \(host). It also carries another address (\(noWWW(on))) inside it, but \(host) decides where you end up. Real companies link straight to their own site."
            }
        } else {
            detail = shorten(noWWW(host) + (url.path == "/" ? "" : url.path), 70)
            if url.query != nil { detail += "\n(with extra details after the “?”, left out here)" }
        }
        if url.scheme?.lowercased() == "http" {
            detail += "\n\nNot a protected link (http, not https): others on the network could see or change the page."
        }
        return Question(title: "Open \(shorten(site, 40))?", detail: detail, careful: careful)
    }

    /// 0.21: the host of an address hidden inside a link on a site that is NOT a known click counter (and not the same site);
    /// nil when there is none. Such a link is a warning case.
    public static func hiddenAddress(in url: URL) -> String? {
        guard let host = url.host?.lowercased(), !isClickCounter(host) else { return nil }
        let target = destination(of: url)
        guard target != url, let on = target.host?.lowercased(), on != host,
              DomainRules.registrable(on) != DomainRules.registrable(host) else { return nil }
        return noWWW(on)
    }

    /// Click counters and link wrappers of the big mail-sending services: they count the click, then send you on.
    static let clickCounters: [String] = [
        "vialoops.com", "list-manage.com", "mailchimp.com", "mailchi.mp", "mcsv.net", "sendgrid.net", "mandrillapp.com", "mailgun.org",
        "mailgun.net", "sparkpostmail.com", "hubspotlinks.com", "hubspotemail.net", "hs-sites.com", "exacttarget.com", "rs6.net",
        "safelinks.protection.outlook.com", "urldefense.com", "urldefense.proofpoint.com", "awstrack.me", "mjt.lu", "klclick.com",
        "klclick1.com", "klclick2.com", "klclick3.com", "createsend.com", "cmail19.com", "cmail20.com", "mlsend.com", "sendibt2.com",
        "sendibt3.com", "sendibm1.com", "sendinblue.com", "brevo.com", "convertkit-mail.com", "convertkit-mail2.com", "ck.page",
        "beehiiv.com", "substack.com", "customeriomail.com", "pstmrk.it", "emltrk.com", "linksynergy.com", "google.com", "l.facebook.com",
        "lm.facebook.com", "lnkd.in", "linkedin.com", "click.pstmrk.it", "ct.sendgrid.net", "email.mg.substack.com", "intercom-mail.com",
        "mailerlite.com", "getresponse.com", "constantcontact.com", "activehosted.com", "acems1.com", "acemlna.com", "elink.io",
    ]
    public static func isClickCounter(_ host: String) -> Bool {
        let h = host.lowercased()
        return clickCounters.contains { h == $0 || h.hasSuffix("." + $0) }
    }

    // MARK: Mail links (0.21)

    /// "Write to anna@example.com?" — and what else the link would add (copies, hidden copies, a ready text, a file): those
    /// are left out, only the address and the subject go to the mail program.
    static func mailQuestion(_ url: URL) -> Question {
        let m = mailParts(url)
        var extras: [String] = []
        if !m.cc.isEmpty { extras.append("a copy to \(m.cc.joined(separator: ", "))") }
        if !m.bcc.isEmpty { extras.append("a hidden copy to \(m.bcc.joined(separator: ", "))") }
        if m.body { extras.append("a ready-made text") }
        if m.file { extras.append("a file from this device") }
        if m.other { extras.append("other details") }
        let detail = extras.isEmpty ? "" :
            "The link also asks to add \(extras.joined(separator: ", ")). That is left out: only the address\(m.subject == nil ? "" : " and the subject") go to your mail program."
        return Question(title: "Write to \(shorten(m.address, 40))?", detail: detail)
    }

    struct MailParts { var address = ""; var subject: String?; var cc: [String] = []; var bcc: [String] = []; var body = false; var file = false; var other = false }

    static func mailParts(_ url: URL) -> MailParts {
        var p = MailParts()
        let raw = url.absoluteString.dropFirst("mailto:".count)
        let addressPart = raw.prefix { $0 != "?" }
        p.address = (String(addressPart).removingPercentEncoding ?? String(addressPart))
            .unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) && !CharacterSet.whitespacesAndNewlines.contains($0) }
            .map(String.init).joined()
        let items = URLComponents(string: "x:?" + raw.drop { $0 != "?" }.dropFirst())?.queryItems ?? []
        for q in items {
            let v = (q.value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            switch q.name.lowercased() {
            case "subject": p.subject = String(v.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }.map(String.init).joined().prefix(200))
            case "cc": if !v.isEmpty { p.cc.append(shorten(v, 60)) }
            case "bcc": if !v.isEmpty { p.bcc.append(shorten(v, 60)) }
            case "body": if !v.isEmpty { p.body = true }
            case "attach", "attachment": p.file = true
            case "to": if !v.isEmpty { p.cc.append(shorten(v, 60)) }       // more people, like a copy
            default: p.other = true
            }
        }
        return p
    }

    /// What is really opened for a mail link: only the address (and the subject). Web links stay as they are.
    public static func safeToOpen(_ url: URL) -> URL {
        guard url.scheme?.lowercased() == "mailto" else { return url }
        let m = mailParts(url)
        var c = URLComponents(); c.scheme = "mailto"; c.path = m.address
        if let s = m.subject, !s.isEmpty { c.queryItems = [URLQueryItem(name: "subject", value: s)] }
        return c.url ?? URL(string: "mailto:")!
    }

    private static func noWWW(_ h: String) -> String { h.hasPrefix("www.") ? String(h.dropFirst(4)) : h }

    /// The real address inside a click-counter link; the link itself when there is none.
    public static func destination(of url: URL) -> URL {
        let s = url.absoluteString
        guard let first = s.range(of: "://") else { return url }
        let rest = s[first.upperBound...]
        for marker in ["https://", "http://", "https:%2F%2F", "http:%2F%2F", "https%3A%2F%2F", "http%3A%2F%2F", "https:/", "http:/"] {
            guard let r = rest.range(of: marker, options: .caseInsensitive) else { continue }
            var inner = String(rest[r.lowerBound...])
            // An address written with %2F ends where the sender's own plain "/" starts again.
            if inner.lowercased().contains("%2f"), let cut = inner.firstIndex(of: "/"), !inner.hasPrefix("https:/"), !inner.hasPrefix("http:/") {
                inner = String(inner[..<cut])
            }
            inner = inner.removingPercentEncoding ?? inner
            if inner.hasPrefix("https:/") && !inner.hasPrefix("https://") { inner = "https://" + inner.dropFirst("https:/".count) }
            if inner.hasPrefix("http:/") && !inner.hasPrefix("http://") { inner = "http://" + inner.dropFirst("http:/".count) }
            if let u = URL(string: inner), u.host?.contains(".") == true { return u }
        }
        return url
    }

    private static func shorten(_ s: String, _ n: Int) -> String { s.count > n ? String(s.prefix(n)) + "…" : s }

    // MARK: Helpers

    private static func links(in text: String) -> [(Range<String.Index>, URL)] {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return [] }
        let ns = text as NSString
        return detector.matches(in: text, range: NSRange(location: 0, length: ns.length)).compactMap { m in
            guard let url = m.url, let r = Range(m.range, in: text) else { return nil }
            let scheme = url.scheme?.lowercased() ?? ""
            // Only real web addresses and mail addresses typed out in full; "example.com" in a sentence stays words.
            let typed = text[r].lowercased()
            guard ["http", "https"].contains(scheme) && (typed.hasPrefix("http") || typed.hasPrefix("www.")) || scheme == "mailto" && typed.hasPrefix("mailto:") else { return nil }
            return (r, url)
        }
    }

    /// The index of "(" or "<" just before the address (spaces between allowed).
    private static func bracketBefore(_ text: String, _ i: String.Index) -> String.Index? {
        var j = i
        while j > text.startIndex {
            let k = text.index(before: j)
            if text[k] == " " { j = k; continue }
            return text[k] == "(" || text[k] == "<" ? k : nil
        }
        return nil
    }

    /// The index just after ")" or ">" following the address (spaces between allowed).
    private static func bracketAfter(_ text: String, _ i: String.Index) -> String.Index? {
        var j = i
        while j < text.endIndex {
            if text[j] == " " { j = text.index(after: j); continue }
            return text[j] == ")" || text[j] == ">" ? text.index(after: j) : nil
        }
        return nil
    }

    /// After an address cut off by a line break: the lines up to the closing bracket, when they hold no spaces
    /// (so they are the rest of the address). Returns the index after the bracket and the rest joined.
    private static func brokenTail(_ text: String, _ i: String.Index, closing: Character) -> (String.Index, String)? {
        guard i < text.endIndex, text[i] == "\n" || text[i] == "\r" else { return nil }
        var j = i, rest = ""
        while j < text.endIndex, text.distance(from: i, to: j) < 4000 {
            let ch = text[j]
            if ch == closing { return rest.isEmpty ? nil : (text.index(after: j), rest) }
            if ch == "\n" || ch == "\r" { j = text.index(after: j); continue }
            if ch == " " {
                // Only spaces right before the closing bracket.
                var k = j; while k < text.endIndex, text[k] == " " { k = text.index(after: k) }
                if k < text.endIndex, text[k] == closing { j = k; continue }
                return nil
            }
            rest.append(ch); j = text.index(after: j)
        }
        return nil
    }

    private static func pair(_ open: Character, _ close: Character) -> Bool { (open == "(" && close == ")") || (open == "<" && close == ">") }
}
