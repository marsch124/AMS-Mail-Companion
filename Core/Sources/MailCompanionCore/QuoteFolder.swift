import Foundation

public enum QuoteFolder {
    public struct Parts: Hashable, Sendable { public var fresh: String; public var quoted: String? }

    /// Splits a mail's text into its new words and the repeated earlier text.
    /// If nothing new is left, `fresh` is the whole text and `quoted` is nil.
    public static func split(_ text: String) -> Parts {
        let whole = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        guard let start = quoteStart(lines) else { return Parts(fresh: whole, quoted: nil) }
        let fresh = lines[..<start].joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        if fresh.isEmpty { return Parts(fresh: whole, quoted: nil) }
        let quoted = lines[start...].joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return Parts(fresh: fresh, quoted: quoted.isEmpty ? nil : quoted)
    }

    /// 0.18: the same split for designed (HTML) mail. Cuts where the repeated earlier conversation starts
    /// (quote block, Gmail quote, Outlook reply header, a rule followed by From:/Från:). Nothing new left before the cut = no fold.
    /// 0.21: one pass over the first `htmlLimit` bytes (a cut further down is not looked for), no patterns that start again at
    /// every tag: a crafted mail with thousands of unclosed tags froze the window.
    public static let htmlLimit = 300_000

    public static func splitHTML(_ html: String) -> (fresh: String, quoted: String?) {
        let b = Array(html.utf8.prefix(htmlLimit))
        var cutAt: Int?
        var i = 0
        scan: while i < b.count {
            guard b[i] == UInt8(ascii: "<") else { i += 1; continue }
            guard let e = HTMLScan.tagEnd(b, from: i) else { break }
            switch HTMLScan.name(b, at: i) {
            case "blockquote": cutAt = i; break scan
            case "div":
                let cls = HTMLScan.attribute("class", in: b, from: i, to: e)?.lowercased() ?? ""
                let id = HTMLScan.attribute("id", in: b, from: i, to: e)?.lowercased() ?? ""
                if cls.contains("gmail_quote") || id == "divrplyfwdmsg" || id == "appendonsend" { cutAt = i; break scan }
            case "hr": if fromFollows(b, after: e, skippingTags: true) { cutAt = i; break scan }
            case "b", "strong": if fromFollows(b, after: e, skippingTags: false) { cutAt = i; break scan }
            default: break
            }
            i = e + 1
        }
        guard let cut = cutAt else { return (html, nil) }
        let at = html.utf8.index(html.utf8.startIndex, offsetBy: cut)       // at a "<": always the start of a character
        let fresh = String(html[..<at])
        if EngineText.plainText(fromHTML: fresh).isEmpty { return (html, nil) }
        return (fresh, String(html[at...]))
    }

    /// "From:", "Från:", "Von:", "De:" right after a tag (after more tags and spaces too, for a rule). Looks a short way only.
    static func fromFollows(_ b: [UInt8], after e: Int, skippingTags: Bool) -> Bool {
        var j = e + 1, tags = 0
        while j < b.count, j - e < 2000 {
            if HTMLScan.isSpace(b[j]) { j += 1; continue }
            if skippingTags, b[j] == UInt8(ascii: "<"), tags < 20, let t = HTMLScan.tagEnd(b, from: j), t - j < 500 { j = t + 1; tags += 1; continue }
            break
        }
        guard j < b.count else { return false }
        let head = String(decoding: b[j..<min(b.count, j + 24)], as: UTF8.self).lowercased()
        for w in ["from", "från", "von", "de"] where head.hasPrefix(w) {
            let rest = head.dropFirst(w.count).drop { $0 == " " || $0 == "\t" || $0 == "\u{00A0}" }
            if rest.hasPrefix(":") { return true }
        }
        return false
    }

    /// The same split, remembered per mail: the conversation asks for it at every redraw.
    public static func splitHTML(_ html: String, key: String) -> (fresh: String, quoted: String?) {
        let k = key + "|" + String(html.utf8.count) + "|" + String(html.hashValue)
        cacheLock.lock(); let hit = cache[k]; cacheLock.unlock()
        if let hit { return (hit.fresh, hit.quoted) }
        let r = splitHTML(html)
        cacheLock.lock()
        if cache.count > 300 { cache.removeAll() }
        cache[k] = Parts(fresh: r.fresh, quoted: r.quoted)
        cacheLock.unlock()
        return r
    }
    nonisolated(unsafe) private static var cache: [String: Parts] = [:]
    private static let cacheLock = NSLock()

    /// The new words on one line, cut to `max` characters with "…".
    public static func preview(_ text: String, max: Int = 140) -> String {
        let one = split(text).fresh.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        guard one.count > max, max > 1 else { return one }
        return String(one.prefix(max - 1)).trimmingCharacters(in: .whitespaces) + "…"
    }

    private static func re(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: .caseInsensitive) }
    private static let attribution = re(#"^(on|den|am)\s.+\b(wrote|skrev|schrieb)\b.*:\s*$"#)
    private static let attributionStart = re(#"^(on|den|am)\s"#)
    private static let attributionEnd = re(#"\b(wrote|skrev|schrieb)\b.*:\s*$"#)
    private static let marker = re(#"^[-_\s]*(original message|ursprüngliche nachricht|ursprungligt meddelande|ursprungsmeddelande|forwarded message)[-_\s]*:?\s*$|^begin forwarded message:?\s*$|^[-_]{5,}$"#)
    private static let headerFrom = re(#"^(from|från|von|de)\s*:\s*\S"#)
    private static let headerSent = re(#"^(sent|skickat|gesendet|date|datum)\s*:"#)

    private static func matches(_ r: NSRegularExpression, _ s: String) -> Bool { r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil }

    private static func quoteStart(_ lines: [String]) -> Int? {
        for (i, raw) in lines.enumerated() {
            let l = raw.trimmingCharacters(in: .whitespaces)
            if l.hasPrefix(">") { return attributionAbove(lines, i) }
            guard l.utf16.count <= 600 else { continue }          // 0.21: a quote header is one short line; long ones are never one
            if matches(marker, l) {
                if l.allSatisfy({ $0 == "_" || $0 == "-" }) {          // a bare rule only counts before an Outlook block
                    if let n = lines[(i + 1)...].first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }),
                       matches(headerFrom, n.trimmingCharacters(in: .whitespaces)) { return i }
                    continue
                }
                return i
            }
            if matches(attribution, l) { return i }
            if matches(attributionStart, l), !l.hasSuffix(":"), i + 1 < lines.count, lines[i + 1].utf16.count <= 600,
               matches(attribution, l + " " + lines[i + 1].trimmingCharacters(in: .whitespaces)) { return i }
            if matches(headerFrom, l) {
                let next = lines[(i + 1)...].prefix(5).map { $0.trimmingCharacters(in: .whitespaces) }
                if next.contains(where: { matches(headerSent, $0) }) { return i }
            }
        }
        return nil
    }

    /// A `>` block usually has its "On … wrote:" line above it: take that line (or the two lines) into the quote.
    private static func attributionAbove(_ lines: [String], _ i: Int) -> Int {
        var j = i - 1
        while j >= 0, lines[j].trimmingCharacters(in: .whitespaces).isEmpty { j -= 1 }
        guard j >= 0 else { return i }
        let l = lines[j].trimmingCharacters(in: .whitespaces)
        guard l.utf16.count <= 600 else { return i }
        if matches(attribution, l) { return j }
        if j >= 1, matches(attributionEnd, l) {
            let p = lines[j - 1].trimmingCharacters(in: .whitespaces)
            if p.utf16.count <= 600, matches(attributionStart, p), matches(attribution, p + " " + l) { return j - 1 }
        }
        return i
    }
}
