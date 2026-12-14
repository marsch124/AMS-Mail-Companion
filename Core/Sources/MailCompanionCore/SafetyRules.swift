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
    /// 0.21: a number instead of a name, in every spelling a browser accepts: "192.168.0.1", "2130706433", "0x7f.1",
    /// "0177.0.0.1" (the inet_aton rules), and IPv6 ("::1", "[fe80::1]").
    public static func isIPAddress(_ host: String) -> Bool { isIPv6(host) || ipv4Value(host) != nil }
    static func isIPv6(_ host: String) -> Bool {
        let h = host.trimmingCharacters(in: CharacterSet(charactersIn: "[]")).split(separator: "%").first.map(String.init) ?? ""
        return h.contains(":") && h.allSatisfy { $0.isHexDigit || $0 == ":" || $0 == "." }
    }
    /// The IPv4 number a browser would contact, or nil when the host is a name. 1 to 4 parts, each decimal, octal (leading 0)
    /// or hex (0x); the last part fills the bytes that are left.
    public static func ipv4Value(_ host: String) -> UInt32? {
        var h = host.lowercased()
        if h.hasSuffix(".") { h.removeLast() }
        let parts = h.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...4).contains(parts.count) else { return nil }
        var values: [UInt64] = []
        for p in parts {
            let v: UInt64?
            if p.hasPrefix("0x") { v = p.count > 2 ? UInt64(p.dropFirst(2), radix: 16) : 0 }
            else if p.count > 1, p.hasPrefix("0") { v = UInt64(p.dropFirst(), radix: 8) }
            else { v = p.allSatisfy(\.isASCII) ? UInt64(p) : nil }
            guard let v, p.count <= 12 else { return nil }
            values.append(v)
        }
        var out: UInt64 = 0
        for (i, v) in values.enumerated() {
            if i < values.count - 1 { guard v <= 255 else { return nil }; out |= v << (8 * UInt64(3 - i)) }
            else {
                let room = UInt64(8 * (4 - i))
                guard v < (UInt64(1) << room) else { return nil }
                out |= v
            }
        }
        return UInt32(out)
    }
    /// 0.21: this computer, the home network or a name that only works inside one: never contacted on a mail's word.
    public static func isPrivateOrLocal(_ host: String) -> Bool {
        var h = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        if h.hasSuffix(".") { h.removeLast() }
        if h.isEmpty || !h.contains(".") && !h.contains(":") { return true }                  // "localhost", "router"
        if ["localhost", ".localhost", ".local", ".internal", ".lan", ".home.arpa", ".intranet", ".corp", ".home"].contains(where: { h == $0 || h.hasSuffix($0) && $0.hasPrefix(".") }) { return true }
        if isIPv6(h) { return true }                                                          // no mail sends you to a bare IPv6 number
        guard let v = ipv4Value(h) else { return false }
        let a = v >> 24, b = (v >> 16) & 0xff
        return a == 0 || a == 10 || a == 127 || (a == 169 && b == 254) || (a == 172 && (16...31).contains(b))
            || (a == 192 && b == 168) || (a == 100 && (64...127).contains(b)) || a >= 224
    }
    public static func isPunycode(_ host: String) -> Bool { host.lowercased().split(separator: ".").contains { $0.hasPrefix("xn--") } }
    /// 0.21: punycode ("xn--…") or letters outside plain a–z (a Cyrillic "а" in "pаypal"): both can copy a known name.
    public static func hasDisguisedLetters(_ host: String) -> Bool { isPunycode(host) || host.unicodeScalars.contains { !$0.isASCII } }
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
    static let program: Set<String> = ["exe", "app", "pkg", "mpkg", "dmg", "command", "sh", "bat", "cmd", "com", "scr", "js", "jse", "jar", "scpt", "scptd",
        "msi", "msp", "mst", "vbs", "vbe", "vb", "wsf", "wsh", "ws", "wsc", "ps1", "ps2", "psc1", "iso", "img", "vhd", "vhdx", "pif", "lnk", "apk",
        "workflow", "action", "tool", "dll", "dylib", "reg", "hta", "cpl", "deb", "rpm", "terminal", "prefpane", "saver", "plugin", "service",
        "appex", "osax", "applescript", "jnlp", "msc", "scf", "gadget", "ade", "adp", "mda", "mdb", "mde", "hlp", "inf", "ins", "isp", "lib",
        "ops", "pl", "py", "rb", "xll", "wll"]
    /// 0.21: the old Office kinds can carry macros too (they do not say so in their ending).
    static let oldOffice: Set<String> = ["doc", "dot", "xls", "xlt", "ppt", "pot", "pps"]
    static let archive: Set<String> = ["zip", "rar", "7z", "gz", "tgz", "tar", "bz2", "xz"]
    static let macro: Set<String> = ["docm", "xlsm", "pptm", "dotm", "xlam", "xlsb", "ppsm", "sldm", "potm", "xltm", "one"]
    static let web: Set<String> = ["html", "htm", "xhtml", "shtml", "chm", "svg"]
    static let linkFile: Set<String> = ["url", "webloc", "inetloc", "fileloc"]
    static let documentLike: Set<String> = ["pdf", "doc", "docx", "xls", "xlsx", "txt", "jpg", "jpeg", "png", "ppt", "pptx", "rtf", "csv"]
    /// Letters that turn the writing direction round or hide it: "photo\u{202E}gpj.exe" shows as "photoexe.jpg".
    static func hasDirectionTrick(_ s: String) -> Bool {
        s.unicodeScalars.contains { (0x202A...0x202E).contains($0.value) || (0x2066...0x2069).contains($0.value) || [0x200E, 0x200F, 0x061C].contains($0.value) }
    }

    public static func check(_ filename: String) -> Finding {
        let name = filename.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "."))).lowercased()
        let parts = name.split(separator: ".", omittingEmptySubsequences: true).map { $0.trimmingCharacters(in: .whitespaces) }
        let ext = parts.count > 1 ? parts.last! : ""
        let hidesInside = hasDirectionTrick(name)
        if program.contains(ext) || hidesInside {
            if parts.count > 2, documentLike.contains(parts[parts.count - 2]) {
                return Finding(risk: .danger, words: "Program file dressed up as a document — do not open it unless you expected it")
            }
            return Finding(risk: .danger, words: "Program file — do not open unless you expected it")
        }
        if macro.contains(ext) { return Finding(risk: .caution, words: "Office file with macros — open it only if you expected it") }
        if oldOffice.contains(ext) { return Finding(risk: .caution, words: "Older Office file — it can carry macros. Open it only if you expected it") }
        if archive.contains(ext) { return Finding(risk: .caution, words: "Zipped files can hide programs — open only if you expected it") }
        if linkFile.contains(ext) { return Finding(risk: .caution, words: "Link file — it opens a web page or another file. Open only if you expected it") }
        if ext == "svg" { return Finding(risk: .caution, words: "Picture file that can hold a web page — it can show a fake sign-in page. Be careful") }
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
        // 2. Disguised letters (punycode, or letters from another alphabet when the address arrives written out).
        if DomainRules.hasDisguisedLetters(host) {
            return Verdict(banner: prefix + "the address \(address) uses disguised letters")
        }
        // 3. A domain made to look like a big name: in any part of it (0.21: "paypal.evil.example" too).
        if let b = brandLookalike(host, anyLabel: true) {
            return Verdict(banner: prefix + "\(host) is made to look like \(b.name)")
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

    /// 0.21: the big name a host is made to look like, nil when none. Looks at the word before the ending ("paypa1.com") and
    /// at every other part ("login.amazon.com.evil.example", and with `anyLabel` also "paypal.evil.example").
    static func brandLookalike(_ host: String, anyLabel: Bool) -> Brand? {
        let h = host.lowercased()
        let main = DomainRules.label(h)
        let regBits = DomainRules.registrable(h).split(separator: ".").count
        let subs = h.split(separator: ".").map(String.init).dropLast(regBits)
        for b in brands where !ofBrand(h, b) {
            if lookalikeLabel(main, of: b) { return b }
            for l in subs {
                if lookalikeLabel(l, of: b) { return b }
                if anyLabel, b.labels.contains(l) { return b }
            }
            // A real brand domain written inside a foreign one: "paypal.com.evil.example".
            if b.domains.contains(where: { h.hasPrefix($0 + ".") || h.contains("." + $0 + ".") }) { return b }
        }
        return nil
    }
    static func lookalikeDomain(_ host: String, of b: Brand) -> Bool {
        guard !ofBrand(host, b) else { return false }
        return lookalikeLabel(DomainRules.label(host), of: b)
    }
    static func lookalikeLabel(_ label: String, of b: Brand) -> Bool {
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

/// 0.21: a known person's name on an address they never used — the "it's me, I lost my phone" fraud.
public enum NameSpoofRules {
    /// `known`: other addresses this same name wrote from, that the user has had mail with. `wroteToThisAddress`: the user
    /// ever wrote to the address this mail came from.
    public static func check(name: String, address: String, known: [String], wroteToThisAddress: Bool) -> LookalikeRules.Verdict? {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isPersonName(n), !wroteToThisAddress else { return nil }
        let a = address.lowercased(), mine = DomainRules.registrable(DomainRules.host(ofAddress: a))
        let others = known.map { $0.lowercased() }.filter { $0 != a }
        // The same person at another address of the same place (work.example and mail.work.example) is no fake.
        guard let first = others.first, !others.contains(where: { DomainRules.registrable(DomainRules.host(ofAddress: $0)) == mine }) else { return nil }
        return LookalikeRules.Verdict(banner: "Looks like a fake sender: you know \(n) as \(first), but this mail came from \(address)")
    }
    /// Two words or more, letters only, no address: "Anna Berg", not "Anna", not "news@example.com".
    public static func isPersonName(_ n: String) -> Bool {
        guard !n.contains("@") else { return false }
        return LookalikeRules.words(n).filter { $0.count >= 2 && $0.allSatisfy(\.isLetter) }.count >= 2
    }
}

/// 0.21: what the user's own mail server found when it checked the sender (the Authentication-Results line it adds).
public enum SenderProofRules {
    /// True when the server's own checks say the sender could not be proven: the domain's own rule failed, or nothing passed
    /// and something failed. nil when the server wrote nothing about it.
    public static func failed(_ authResults: String?) -> Bool? {
        guard let r = authResults?.lowercased(), !r.isEmpty else { return nil }
        func results(_ method: String) -> [String] {
            var out: [String] = [], rest = Substring(r)
            while let range = rest.range(of: method + "=") {
                let before = rest[..<range.lowerBound].last
                rest = rest[range.upperBound...]
                guard before == nil || !(before!.isLetter || before!.isNumber || before! == "-" || before! == ".") else { continue }
                out.append(String(rest.prefix { $0.isLetter }))
            }
            return out
        }
        let dmarc = results("dmarc"), dkim = results("dkim"), spf = results("spf")
        guard !(dmarc + dkim + spf).isEmpty else { return nil }
        if dmarc.contains("fail") { return true }
        let passed = (dmarc + dkim + spf).contains("pass")
        let anyFail = dkim.contains("fail") || spf.contains("fail") || spf.contains("softfail")
        return !passed && anyFail
    }
    public static func banner(address: String) -> String {
        "This mail could not be proven to come from \(address). It may be fake: be careful with its links, files and any request for money or passwords."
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
        let plain = scheme == "http" ? "\n\nIt is also not a protected link (it starts with http, not https)." : ""
        if DomainRules.isIPAddress(host) { return Warning(reason: "This address is a number, not a name. Real companies almost never send you to one." + plain) }
        if DomainRules.hasDisguisedLetters(host) { return Warning(reason: "This address uses disguised letters and can look like a well-known name." + plain) }
        if shorteners.contains(DomainRules.registrable(host)) { return Warning(reason: "A short link hides where it really goes." + plain) }
        if let b = LookalikeRules.brandLookalike(host, anyLabel: false) {
            return Warning(reason: "This address (\(host)) is made to look like \(b.name), but it belongs to someone else." + plain)
        }
        if let inner = LinkRules.hiddenAddress(in: url) {
            return Warning(reason: "This link goes to \(host) and carries another address (\(inner)) inside it. \(host) decides where you end up. Real companies link straight to their own site." + plain)
        }
        if let shown = shownHost(text), DomainRules.registrable(shown) != DomainRules.registrable(host) {
            return Warning(reason: "The link shows “\(shown)” but goes to another site (\(host))." + plain)
        }
        if scheme == "http" {
            return Warning(reason: "This link is not protected: it starts with http, not https, so others on the network could see or change the page.")
        }
        return nil
    }

    /// "www.Bank.example/login ↗" → "bank.example"; nil when the text does not look like a web address.
    static func shownHost(_ text: String?) -> String? {
        guard var t = text?.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "↗›»>"))).lowercased(), !t.isEmpty, t.count < 300 else { return nil }
        for p in ["https://", "http://"] where t.hasPrefix(p) { t.removeFirst(p.count) }
        if t.hasPrefix("www.") { t.removeFirst(4) }
        guard !t.contains(" "), let r = t.range(of: #"^[a-z0-9][a-z0-9.\-]*\.[a-z]{2,}(:\d+)?([/?#].*)?$"#, options: .regularExpression), r.lowerBound == t.startIndex else { return nil }
        let host = String(t.prefix { $0 != "/" && $0 != "?" && $0 != "#" && $0 != ":" })
        if let end = host.split(separator: ".").last, fileEndings.contains(String(end)) { return nil }
        return host
    }

    /// 0.21: the most of a mail's HTML the link check reads (a longer mail is read up to here).
    public static let htmlLimit = 300_000

    /// The links of a mail's HTML: where each goes and the words it shows. 0.21: one pass over the text, never a pattern that
    /// starts again at every "<a" (a crafted mail with thousands of unclosed links froze the window).
    public static func anchors(inHTML html: String) -> [(href: String, text: String)] {
        let b = Array(html.utf8.prefix(htmlLimit))
        var out: [(href: String, text: String)] = []
        var i = 0
        var open: (href: String, textStart: Int)?
        while i < b.count {
            guard b[i] == UInt8(ascii: "<") else { i += 1; continue }
            guard let end = HTMLScan.tagEnd(b, from: i) else { break }
            let name = HTMLScan.name(b, at: i)
            if name == "a", let href = HTMLScan.attribute("href", in: b, from: i, to: end) {
                open = (href, end + 1)
            } else if name == "/a", let o = open {
                let words = String(decoding: b[o.textStart..<i], as: UTF8.self)
                out.append((decode(o.href), decode(strip(words))))
                open = nil
            }
            i = end + 1
        }
        return out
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

    static func strip(_ s: String) -> String { HTMLScan.withoutTags(s) }
    static func decode(_ s: String) -> String {
        s.replacingOccurrences(of: "&nbsp;", with: " ").replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"").replacingOccurrences(of: "&#39;", with: "'").replacingOccurrences(of: "&amp;", with: "&")
    }
}
