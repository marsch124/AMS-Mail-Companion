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
    /// ("c.vialoops.com/CL0/https:%2F%2Fdrime.cloud%2F…/4inqm…"); the question names the real site and keeps the rest short.
    public struct Question: Equatable, Sendable {
        public var title: String      // "Open drime.cloud?"
        public var detail: String     // "drime.cloud/docs/1/010001a2…"
    }

    public static func question(for url: URL) -> Question {
        if url.scheme?.lowercased() == "mailto" {
            let a = url.absoluteString.dropFirst("mailto:".count).prefix { $0 != "?" }
            return Question(title: "Write to \(shorten(String(a), 40))?", detail: "")
        }
        let target = destination(of: url)
        let host = (target.host ?? url.host ?? url.absoluteString).lowercased()
        let shownHost = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        var detail = shorten(shownHost + (target.path == "/" ? "" : target.path), 70)
        if target.query != nil { detail += "\n(with extra details after the “?”, left out here)" }
        if let via = (target == url ? nil : url.host?.lowercased()), via != host {
            detail += "\n\nThe link first goes through \(via), which usually counts who clicks."
        }
        return Question(title: "Open \(shorten(shownHost, 40))?", detail: detail)
    }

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
