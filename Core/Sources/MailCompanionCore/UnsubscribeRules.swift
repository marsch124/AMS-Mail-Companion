import Foundation

/// Ways to ask a sender to stop, read from the mail's own List-Unsubscribe header.
public enum UnsubscribeRules {
    public enum Way: Hashable, Sendable {
        case oneClick(URL)                              // https + the sender allows one click (RFC 8058)
        case mail(to: String, subject: String, body: String)
        case web(URL)                                   // a page to finish on in the browser
    }

    /// All usable ways in the header, best first: one click, then mail, then web. Anything but http(s)/mailto is ignored.
    public static func ways(header: String?, oneClick: Bool?) -> [Way] {
        guard let header else { return [] }
        var click: [Way] = [], mail: [Way] = [], web: [Way] = []
        for raw in entries(of: header) {
            guard let comps = URLComponents(string: raw), let scheme = comps.scheme?.lowercased() else { continue }
            switch scheme {
            case "mailto":
                let to = comps.path.removingPercentEncoding ?? comps.path
                // Exactly ONE plain address: nothing that could add more people or a header line.
                guard to.contains("@"), to.count <= 254, to.components(separatedBy: "@").count == 2,
                      !to.unicodeScalars.contains(where: { CharacterSet.whitespacesAndNewlines.contains($0) || CharacterSet.controlCharacters.contains($0) || ",;<>\"()[]\\:".unicodeScalars.contains($0) }) else { continue }
                let q = comps.queryItems ?? []
                func clean(_ s: String, _ limit: Int) -> String {
                    String(String.UnicodeScalarView(s.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) || $0 == "\n" }).prefix(limit))
                }
                let subject = clean(q.first { $0.name.lowercased() == "subject" }?.value ?? "unsubscribe", 200).replacingOccurrences(of: "\n", with: " ")
                mail.append(.mail(to: to, subject: subject.isEmpty ? "unsubscribe" : subject,
                                  body: clean(q.first { $0.name.lowercased() == "body" }?.value ?? "", 2000)))
            case "https":
                guard let url = comps.url, isPublicHost(url) else { continue }
                if oneClick == true { click.append(.oneClick(url)) } else { web.append(.web(url)) }
            case "http":
                guard let url = comps.url, isPublicHost(url) else { continue }
                web.append(.web(url))     // one click only ever goes over https
            default: continue
            }
        }
        return click + mail + web
    }

    public static func best(header: String?, oneClick: Bool?) -> Way? { ways(header: header, oneClick: oneClick).first }

    /// 0.21: a mail may only send the app to a public site with a name: never a number (192.168.1.1, 2130706433), this
    /// computer (localhost) or a name that works only at home or inside a company.
    public static func isPublicHost(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased(), !host.isEmpty, url.user == nil, url.password == nil else { return false }
        return !DomainRules.isIPAddress(host) && !DomainRules.isPrivateOrLocal(host)
    }

    /// The site a way contacts ("list.example.com"), or the address it writes to; shown in the question before it happens.
    public static func destination(of way: Way) -> String {
        switch way {
        case .oneClick(let u), .web(let u): return u.host?.lowercased() ?? u.absoluteString
        case .mail(let to, _, _): return to
        }
    }

    /// 0.21: a plain line for the question when the unsubscribe site is not the sender's own site ("" when it is).
    /// Mailing services often do this for a sender, so it is a note, not a refusal.
    public static func otherSiteNote(site: String, senderAddress: String) -> String {
        guard let at = senderAddress.lastIndex(of: "@") else { return "" }
        let senderSite = DomainRules.registrable(String(senderAddress[senderAddress.index(after: at)...]))
        let target = DomainRules.registrable(site)
        guard !senderSite.isEmpty, !target.isEmpty, !target.contains("@"), target != senderSite else { return "" }
        return " Note: \(site) is not \(senderSite), the sender's own site. A mailing service often does this for them — go on only if you know the sender."
    }

    /// A redirect is followed only to the same site (0.21: a one-click address could hand the request on to anywhere).
    public static func mayFollowRedirect(from original: URL, to next: URL) -> Bool {
        guard next.scheme?.lowercased() == "https", isPublicHost(next) else { return false }
        return next.host?.lowercased() == original.host?.lowercased()
    }

    /// The best way over several mails (newest first): the first mail that has one.
    public static func best(in messages: [MailMessage]) -> Way? {
        for m in messages { if let w = best(header: m.unsubscribe, oneClick: m.unsubscribeOneClick) { return w } }
        return nil
    }

    /// The parts between < and >; a bare entry without brackets counts too.
    static func entries(of header: String) -> [String] {
        var out: [String] = []; var rest = Substring(header)
        while let l = rest.firstIndex(of: "<") {
            guard let g = rest[l...].firstIndex(of: ">") else { break }
            out.append(String(rest[rest.index(after: l)..<g]).trimmingCharacters(in: .whitespaces)); rest = rest[rest.index(after: g)...]
        }
        if out.isEmpty { out = header.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
        return out
    }
}
