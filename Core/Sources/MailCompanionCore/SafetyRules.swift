import Foundation

/// 0.17 safety: three small rules that warn about files, senders and links. They only warn; nothing is blocked for good.

// MARK: Domains (shared)

public enum DomainRules {
    /// "mail.example.co.uk" → "example.co.uk"; "www.example.com" → "example.com".
    public static func registrable(_ host: String) -> String {
        let bits = host.lowercased().split(separator: ".").map(String.init)
        guard bits.count > 2 else { return bits.joined(separator: ".") }
        let keep = (bits.last!.count == 2 && ["co", "com", "org", "net", "ac", "gov", "edu"].contains(bits[bits.count - 2])) ? 3 : 2
        return bits.suffix(keep).joined(separator: ".")
    }
    /// The word before the ending: "example.co.uk" → "example".
    public static func label(_ host: String) -> String {
        let r = registrable(host), bits = r.split(separator: ".")
        guard bits.count >= 2 else { return r }
        return String(bits[bits.count >= 3 ? bits.count - 3 : 0])
    }
    public static func isIPAddress(_ host: String) -> Bool {
        let h = host.trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        if h.contains(":") { return h.allSatisfy { $0.isHexDigit || $0 == ":" || $0 == "." } }
        let parts = h.split(separator: ".", omittingEmptySubsequences: false)
        return parts.count == 4 && parts.allSatisfy { Int($0) != nil && $0.count <= 3 }
    }
    public static func isPunycode(_ host: String) -> Bool { host.lowercased().split(separator: ".").contains { $0.hasPrefix("xn--") } }
    public static func host(ofAddress a: String) -> String { a.split(separator: "@").last.map { String($0).lowercased() } ?? "" }
}

// MARK: Files

public enum FileRisk: Equatable, Sendable { case danger, caution, normal }

/// How risky a file is by its name alone. "invoice.pdf.exe" counts as a program.
public enum RiskyFileRules {
    public struct Finding: Equatable, Sendable {
        public var risk: FileRisk
        public var words: String      // "" when normal
    }
    static let program: Set<String> = ["exe", "app", "pkg", "dmg", "command", "sh", "bat", "cmd", "com", "scr", "js", "jse", "jar", "scpt", "scptd",
        "msi", "vbs", "vbe", "wsf", "ps1", "iso", "pif", "lnk", "apk", "workflow", "action", "tool", "dll", "reg", "hta", "cpl", "deb", "rpm", "terminal"]
    static let archive: Set<String> = ["zip", "rar", "7z", "gz", "tgz", "tar", "bz2", "xz"]
    static let macro: Set<String> = ["docm", "xlsm", "pptm", "dotm", "xlam", "xlsb"]
    static let web: Set<String> = ["html", "htm", "xhtml", "shtml", "chm"]
    static let documentLike: Set<String> = ["pdf", "doc", "docx", "xls", "xlsx", "txt", "jpg", "jpeg", "png", "ppt", "pptx", "rtf", "csv"]

    public static func check(_ filename: String) -> Finding {
        let name = filename.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let parts = name.split(separator: ".", omittingEmptySubsequences: true).map(String.init)
        let ext = parts.count > 1 ? parts.last! : ""
        let hidesInside = name.unicodeScalars.contains { $0.value == 0x202E }   // right-to-left trick: "gpj.exe" shown as "exe.jpg"
        if program.contains(ext) || hidesInside {
            if parts.count > 2, documentLike.contains(parts[parts.count - 2]) {
                return Finding(risk: .danger, words: "Program file dressed up as a document — do not open it unless you expected it")
            }
            return Finding(risk: .danger, words: "Program file — do not open unless you expected it")
        }
        if macro.contains(ext) { return Finding(risk: .caution, words: "Office file with macros — open it only if you expected it") }
        if archive.contains(ext) { return Finding(risk: .caution, words: "Zipped files can hide programs — open only if you expected it") }
        if web.contains(ext) { return Finding(risk: .caution, words: "Web page file — it can show a fake sign-in page. Be careful") }
        return Finding(risk: .normal, words: "")
    }
}

// MARK: Senders

/// Does the name of a sender pretend to be a well-known company, or does the address look made up to fool?
public enum LookalikeRules {
    struct Brand { let name: String; let domains: [String]; let labels: [String]; let needsServiceWord: Bool }
    static let brands: [Brand] = [
        Brand(name: "Apple", domains: ["apple.com", "icloud.com", "me.com", "mac.com", "itunes.com"], labels: ["apple"], needsServiceWord: false),
        Brand(name: "iCloud", domains: ["icloud.com", "apple.com", "me.com"], labels: ["icloud"], needsServiceWord: false),
        Brand(name: "Google", domains: ["google.com", "gmail.com", "googlemail.com", "youtube.com", "google.se", "google.de", "google.co.uk", "google.fr", "google.es", "google.it", "google.nl", "google.no", "google.dk", "google.fi"], labels: ["google", "gmail"], needsServiceWord: false),
        Brand(name: "Microsoft", domains: ["microsoft.com", "outlook.com", "live.com", "office.com", "office365.com", "hotmail.com", "microsoftonline.com", "msn.com", "microsoft.se", "microsoft.de", "microsoft.co.uk", "microsoft.fr"], labels: ["microsoft", "outlook"], needsServiceWord: false),
        Brand(name: "PayPal", domains: ["paypal.com", "paypal.se", "paypal.de", "paypal.co.uk", "paypal.fr", "paypal.es", "paypal.it"], labels: ["paypal"], needsServiceWord: false),
        Brand(name: "Amazon", domains: ["amazon.com", "amazon.se", "amazon.de", "amazon.co.uk", "amazon.fr", "amazon.es", "amazon.it", "amazon.nl", "amazon.ca", "amazon.com.au", "amazon.co.jp", "amazon.in", "amazon.pl", "amazon.com.br", "amazonaws.com"], labels: ["amazon"], needsServiceWord: false),
        Brand(name: "DHL", domains: ["dhl.com", "dhl.se", "dhl.de", "dhl.co.uk"], labels: [], needsServiceWord: false),
        Brand(name: "PostNord", domains: ["postnord.se", "postnord.com", "postnord.no", "postnord.dk", "postnord.fi"], labels: ["postnord"], needsServiceWord: false),
        Brand(name: "Swish", domains: ["swish.nu", "getswish.se", "getswish.net"], labels: ["swish", "getswish"], needsServiceWord: false),
        Brand(name: "BankID", domains: ["bankid.com", "bankid.se", "finansid.se"], labels: ["bankid"], needsServiceWord: false),
        Brand(name: "Nordea", domains: ["nordea.com", "nordea.se", "nordea.dk", "nordea.fi", "nordea.no"], labels: ["nordea"], needsServiceWord: false),
        Brand(name: "Swedbank", domains: ["swedbank.se", "swedbank.com"], labels: ["swedbank"], needsServiceWord: false),
        Brand(name: "SEB", domains: ["seb.se", "sebgroup.com", "seb.com"], labels: [], needsServiceWord: true),   // "Seb" is also a first name
        Brand(name: "Handelsbanken", domains: ["handelsbanken.se", "handelsbanken.com", "handelsbanken.no", "handelsbanken.dk"], labels: ["handelsbanken"], needsServiceWord: false),
        Brand(name: "Klarna", domains: ["klarna.com", "klarna.se", "klarna.de", "klarna.co.uk"], labels: ["klarna"], needsServiceWord: false),
        Brand(name: "Spotify", domains: ["spotify.com", "spotifymail.com"], labels: ["spotify"], needsServiceWord: false),
        Brand(name: "Netflix", domains: ["netflix.com"], labels: ["netflix"], needsServiceWord: false),
    ]
    static let serviceWords: Set<String> = ["bank", "support", "security", "team", "service", "online", "kundservice", "login", "alert"]

    public struct Verdict: Equatable, Sendable {
        public var banner: String
    }

    public static func check(name: String, address: String) -> Verdict? {
        let host = DomainRules.host(ofAddress: address)
        guard !host.isEmpty else { return nil }
        let prefix = "Looks like a fake sender: "

        // 1. The name itself shows an address from somewhere else.
        if let shown = addressInside(name), DomainRules.registrable(DomainRules.host(ofAddress: shown)) != DomainRules.registrable(host) {
            return Verdict(banner: prefix + "the name shows \(shown), but the mail came from \(address)")
        }
        // 2. Disguised letters.
        if DomainRules.isPunycode(host) {
            return Verdict(banner: prefix + "the address \(address) uses disguised letters")
        }
        // 3. A domain made to look like a big name.
        if let b = brands.first(where: { lookalikeDomain(host, of: $0) }) {
            return Verdict(banner: prefix + "\(DomainRules.registrable(host)) is made to look like \(b.name)")
        }
        // 4. The name says a big name, the address is not theirs.
        let tokens = words(name)
        guard !tokens.contains("via") else { return nil }       // "Anna via Google Drive" is how Google itself writes
        for b in brands {
            let t = b.name.lowercased()
            guard tokens.contains(t), !ofBrand(host, b) else { continue }
            if b.needsServiceWord && !(tokens.count == 1 || tokens.contains { serviceWords.contains($0) }) { continue }
            return Verdict(banner: prefix + "the name says \(b.name), the address is \(address)")
        }
        return nil
    }
    public static func check(_ p: Person) -> Verdict? { check(name: p.name, address: p.address) }

    // MARK: Helpers

    static func ofBrand(_ host: String, _ b: Brand) -> Bool { b.domains.contains { host == $0 || host.hasSuffix("." + $0) } }

    static func lookalikeDomain(_ host: String, of b: Brand) -> Bool {
        guard !ofBrand(host, b) else { return false }
        let label = DomainRules.label(host)
        for real in b.labels where label != real {
            if normalised(label) == real { return true }                                          // paypa1, amaz0n, arnazon
            if real.count >= 6, distance(label, real) == 1 { return true }                         // one letter off
            if real.count >= 4, label.split(separator: "-").map(String.init).contains(real) { return true }   // paypal-secure
        }
        return false
    }
    static func normalised(_ s: String) -> String {
        s.replacingOccurrences(of: "rn", with: "m").replacingOccurrences(of: "vv", with: "w")
            .map { c -> String in switch c { case "0": "o"; case "1": "l"; case "5": "s"; default: String(c) } }.joined()
    }
    static func distance(_ a: String, _ b: String) -> Int {
        let x = Array(a), y = Array(b)
        if x.isEmpty || y.isEmpty { return max(x.count, y.count) }
        var prev = Array(0...y.count)
        for i in 1...x.count {
            var cur = [i] + Array(repeating: 0, count: y.count)
            for j in 1...y.count { cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1)) }
            prev = cur
        }
        return prev[y.count]
    }
    static func words(_ s: String) -> [String] {
        let folded = s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
        return folded.split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
    static func addressInside(_ s: String) -> String? {
        guard s.contains("@"), let r = s.range(of: #"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}"#, options: .regularExpression) else { return nil }
        return String(s[r]).lowercased()
    }
}

// MARK: Links

/// Does a link go where it says? Asked before the link opens.
public enum LinkCheckRules {
    public struct Warning: Equatable, Sendable { public var reason: String }
    static let shorteners: Set<String> = ["bit.ly", "t.co", "tinyurl.com", "goo.gl", "ow.ly", "is.gd", "buff.ly", "cutt.ly", "rebrand.ly",
        "shorturl.at", "t.ly", "lnkd.in", "rb.gy", "tiny.cc", "s.id", "v.gd", "bl.ink"]
    static let fileEndings: Set<String> = ["pdf", "doc", "docx", "xls", "xlsx", "png", "jpg", "jpeg", "gif", "txt", "zip", "html", "htm", "csv", "ppt", "pptx"]

    /// `text` is what the link shows (nil when unknown); `url` is where it really goes.
    public static func warning(text: String?, url: URL) -> Warning? {
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https", let host = url.host?.lowercased(), !host.isEmpty else { return nil }
        if DomainRules.isIPAddress(host) { return Warning(reason: "This address is a number, not a name. Real companies almost never send you to one.") }
        if DomainRules.isPunycode(host) { return Warning(reason: "This address uses disguised letters and can look like a well-known name.") }
        if shorteners.contains(DomainRules.registrable(host)) { return Warning(reason: "A short link hides where it really goes.") }
        if let shown = shownHost(text), DomainRules.registrable(shown) != DomainRules.registrable(host) {
            return Warning(reason: "The link shows “\(shown)” but goes to another site (\(host)).")
        }
        return nil
    }

    /// "www.Bank.example/login ↗" → "bank.example"; nil when the text does not look like a web address.
    static func shownHost(_ text: String?) -> String? {
        guard var t = text?.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "↗›»>"))).lowercased(), !t.isEmpty else { return nil }
        for p in ["https://", "http://"] where t.hasPrefix(p) { t.removeFirst(p.count) }
        if t.hasPrefix("www.") { t.removeFirst(4) }
        guard !t.contains(" "), let r = t.range(of: #"^[a-z0-9][a-z0-9.\-]*\.[a-z]{2,}(:\d+)?([/?#].*)?$"#, options: .regularExpression), r.lowerBound == t.startIndex else { return nil }
        let host = String(t.prefix { $0 != "/" && $0 != "?" && $0 != "#" && $0 != ":" })
        if let end = host.split(separator: ".").last, fileEndings.contains(String(end)) { return nil }
        return host
    }

    /// The links of a mail's HTML: where each goes and the words it shows.
    public static func anchors(inHTML html: String) -> [(href: String, text: String)] {
        guard let re = try? NSRegularExpression(pattern: #"<a\s[^>]*?href\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))[^>]*>(.*?)</a>"#, options: [.caseInsensitive, .dotMatchesLineSeparators]) else { return [] }
        let ns = html as NSString
        return re.matches(in: html, range: NSRange(location: 0, length: ns.length)).compactMap { m in
            let hrefRange = [1, 2, 3].map { m.range(at: $0) }.first { $0.location != NSNotFound }
            guard let hr = hrefRange else { return nil }
            return (decode(ns.substring(with: hr)), decode(strip(ns.substring(with: m.range(at: 4)))))
        }
    }

    /// The warning for a link clicked in a mail's HTML: looks at the words of every link that goes to this address.
    public static func warning(clicked url: URL, html: String) -> Warning? {
        let want = canonical(url.absoluteString)
        let same = anchors(inHTML: html).filter { canonical($0.href) == want }
        for a in same { if let w = warning(text: a.text, url: url) { return w } }
        return warning(text: nil, url: url)
    }

    /// WebKit hands back a link in its own spelling (host in lower case, "/" added): compare links after the same tidying.
    static func canonical(_ s: String) -> String {
        guard var c = URLComponents(string: decode(s).trimmingCharacters(in: .whitespacesAndNewlines)) else { return s }
        c.scheme = c.scheme?.lowercased(); c.host = c.host?.lowercased(); c.fragment = nil
        if c.path.isEmpty { c.path = "/" }
        return c.string ?? s
    }

    static func strip(_ s: String) -> String { s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression) }
    static func decode(_ s: String) -> String {
        s.replacingOccurrences(of: "&nbsp;", with: " ").replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"").replacingOccurrences(of: "&#39;", with: "'").replacingOccurrences(of: "&amp;", with: "&")
    }
}
