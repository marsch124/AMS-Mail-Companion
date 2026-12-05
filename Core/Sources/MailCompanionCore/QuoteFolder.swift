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
    public static func splitHTML(_ html: String) -> (fresh: String, quoted: String?) {
        let cuts = [
            #"<blockquote\b"#, #"<div[^>]*class=["'][^"']*gmail_quote"#, #"<div[^>]*id=["'](?:divRplyFwdMsg|appendonsend)["']"#,
            #"<hr\b[^>]*>(?:\s|<[^>]*>)*(?:from|från|von|de)\s*:"#,
            #"<(?:b|strong)>\s*(?:from|från|von|de)\s*:"#
        ]
        var first: String.Index?
        for c in cuts {
            guard let r = try? NSRegularExpression(pattern: c, options: .caseInsensitive),
                  let m = r.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
                  let rg = Range(m.range, in: html) else { continue }
            if first == nil || rg.lowerBound < first! { first = rg.lowerBound }
        }
        guard let at = first else { return (html, nil) }
        let fresh = String(html[..<at])
        let visible = fresh.replacingOccurrences(of: "<style[\\s\\S]*?</style>", with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if visible.isEmpty { return (html, nil) }
        return (fresh, String(html[at...]))
    }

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
            if matches(marker, l) {
                if l.allSatisfy({ $0 == "_" || $0 == "-" }) {          // a bare rule only counts before an Outlook block
                    if let n = lines[(i + 1)...].first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }),
                       matches(headerFrom, n.trimmingCharacters(in: .whitespaces)) { return i }
                    continue
                }
                return i
            }
            if matches(attribution, l) { return i }
            if matches(attributionStart, l), !l.hasSuffix(":"), i + 1 < lines.count,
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
        if matches(attribution, l) { return j }
        if j >= 1, matches(attributionEnd, l) {
            let p = lines[j - 1].trimmingCharacters(in: .whitespaces)
            if matches(attributionStart, p), matches(attribution, p + " " + l) { return j - 1 }
        }
        return i
    }
}
