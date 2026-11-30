import Foundation

public enum ParagonLink {
    public static let scheme = "amsmailcompanion"
    /// The link that opens one mail in this app: amsmailcompanion://m?id=<Message-ID, encoded>
    public static func mailLink(messageID: String) -> URL {
        var c = URLComponents(); c.scheme = scheme; c.host = "m"
        c.queryItems = [URLQueryItem(name: "id", value: messageID)]
        return c.url ?? URL(string: scheme + "://m")!
    }
    public static func messageID(from url: URL) -> String? {
        guard url.scheme?.lowercased() == scheme, url.host == "m" else { return nil }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "id" }?.value
    }
    /// The PARAGON capture link: a task in PARAGON's Inbox whose words end with a link back to the mail.
    /// PARAGON takes `amspara://capture?text=…` and opens `[words](other-app:address)` links in a note.
    public static func captureLink(for message: MailMessage) -> URL {
        let safeSubject = message.subject.replacingOccurrences(of: "[", with: "(").replacingOccurrences(of: "]", with: ")")
        let back = mailLink(messageID: message.messageID).absoluteString
            .replacingOccurrences(of: "(", with: "%28").replacingOccurrences(of: ")", with: "%29")
        var c = URLComponents(); c.scheme = "amspara"; c.host = "capture"
        c.queryItems = [URLQueryItem(name: "text", value: "\(message.subject) [Mail from \(message.from.display): \(safeSubject)](\(back))"),
                        URLQueryItem(name: "target", value: "inbox")]
        return c.url!
    }
}

