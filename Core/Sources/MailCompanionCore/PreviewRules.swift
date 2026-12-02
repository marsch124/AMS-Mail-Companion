import Foundation

/// 0.6.1: the grey preview line in the mail list, made from a mail's own text when the server gave none.
public enum PreviewRules {
    /// Line breaks, tabs and runs of spaces become one space; at most `limit` characters.
    public static func line(_ text: String, limit: Int = 240) -> String {
        // 0.8.1: web addresses leave the preview line (they filled it with letters nobody can read).
        let flat = LinkRules.withoutLinks(text).split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return flat.count > limit ? String(flat.prefix(limit)) : flat
    }
}
