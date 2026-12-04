import Foundation

/// 0.17: dates and amounts in a mail's text become small tappable marks — a date opens "Add to calendar",
/// an amount is copied. Only what is clearly a date (with a number in it) or an amount (a number with a currency).
public enum DetailRules {
    public enum Kind: Equatable, Sendable { case date(Date), amount(String) }
    public struct Hit: Equatable, Sendable { public var range: Range<String.Index>; public var kind: Kind }

    static let currency = "(?:SEK|EUR|USD|GBP|NOK|DKK|CHF|kr|Kr|KR|€|\\$|£)"
    static let number = "\\d{1,3}(?:[  .,]\\d{3})*(?:[.,]\\d{1,2})?|\\d+(?:[.,]\\d{1,2})?"
    static let amountPattern = "(?<![\\w.,])(?:\(currency)\\s?(?:\(number))|(?:\(number))\\s?(?:\(currency)|:-))(?![\\w])"

    public static func hits(in text: String) -> [Hit] {
        var out: [Hit] = []
        let ns = text as NSString; let full = NSRange(location: 0, length: ns.length)
        if let d = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) {
            for m in d.matches(in: text, range: full) {
                guard let date = m.date, let r = Range(m.range, in: text) else { continue }
                let s = String(text[r])
                guard s.contains(where: \.isNumber), s.count >= 4 else { continue }        // "May" or "Monday" alone is not a mark
                out.append(Hit(range: r, kind: .date(date)))
            }
        }
        if let re = try? NSRegularExpression(pattern: amountPattern) {
            for m in re.matches(in: text, range: full) {
                guard let r = Range(m.range, in: text), !out.contains(where: { $0.range.overlaps(r) }) else { continue }
                out.append(Hit(range: r, kind: .amount(String(text[r]).trimmingCharacters(in: .whitespaces))))
            }
        }
        return out.sorted { $0.range.lowerBound < $1.range.lowerBound }
    }

    /// The link a mark carries inside the text: ams-detail://date?t=<seconds> or ams-detail://amount?v=<text>.
    public static func url(for kind: Kind) -> URL? {
        var c = URLComponents(); c.scheme = "ams-detail"
        switch kind {
        case .date(let d): c.host = "date"; c.queryItems = [URLQueryItem(name: "t", value: String(Int(d.timeIntervalSince1970)))]
        case .amount(let s): c.host = "amount"; c.queryItems = [URLQueryItem(name: "v", value: s)]
        }
        return c.url
    }
    public static func kind(of url: URL) -> Kind? {
        guard url.scheme == "ams-detail", let c = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let v = c.queryItems?.first?.value
        if c.host == "date", let v, let t = TimeInterval(v) { return .date(Date(timeIntervalSince1970: t)) }
        if c.host == "amount", let v { return .amount(v) }
        return nil
    }
}
