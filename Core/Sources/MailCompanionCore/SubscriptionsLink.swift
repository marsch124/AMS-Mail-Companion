import Foundation

/// 0.24 Send to Subscriptions: the link that hands a mail to AMS Subscriptions' "Not checked yet" list.
/// amssubscriptions://addcheck?link=<mail link>&from=<sender>&subject=<subject>, each value percent-encoded with a strict set
/// (only letters, digits and - . _ ~ stay), so a "+", "&", "=" or "#" in a subject can never end or split a value.
public enum SubscriptionsLink {
    public static let scheme = "amssubscriptions"
    public static let maxLength = 300

    /// Everything but letters, digits and - . _ ~ is written as %XX.
    static let allowed: CharacterSet = {
        var s = CharacterSet(); s.insert(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"); return s
    }()
    public static func encode(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: allowed) ?? "" }

    /// Plain one-line text, cut to 300 letters.
    static func short(_ s: String) -> String {
        let one = s.split(whereSeparator: { $0.isNewline || $0 == "\t" }).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        return String(one.prefix(maxLength))
    }

    /// Nil when the mail has no Message-ID (no mail link to send).
    public static func addCheckURL(for message: MailMessage) -> URL? {
        guard let link = ParagonLink.copyText(for: message) else { return nil }
        let from = message.from.name.isEmpty ? message.from.address : "\(message.from.name) <\(message.from.address)>"
        let text = "\(scheme)://addcheck?link=\(encode(link))&from=\(encode(short(from)))&subject=\(encode(short(message.subject)))"
        return URL(string: text)
    }
}
