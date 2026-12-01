import Foundation

/// IMAP folder names travel in "modified UTF-7" (RFC 3501 §5.1.3): plain letters as they are, everything else as
/// "&<base64 of UTF-16, with , instead of />-", and "&-" for "&" itself. The server path stays as it is; only what people read is decoded.
public enum MailboxNames {
    public static func readable(_ raw: String) -> String {
        guard raw.contains("&") else { return raw }
        var out = "", i = raw.startIndex
        while i < raw.endIndex {
            let c = raw[i]
            guard c == "&", let end = raw[raw.index(after: i)...].firstIndex(of: "-") else { out.append(c); i = raw.index(after: i); continue }
            let inner = raw[raw.index(after: i)..<end]
            if inner.isEmpty { out.append("&") }
            else if let text = decode(String(inner)) { out += text }
            else { out += raw[i...end] }                 // not valid: shown as it is, never lost
            i = raw.index(after: end)
        }
        return out
    }

    private static func decode(_ b: String) -> String? {
        var s = b.replacingOccurrences(of: ",", with: "/")
        while s.count % 4 != 0 { s += "=" }
        guard let data = Data(base64Encoded: s), data.count >= 2 else { return nil }
        let units = stride(from: 0, to: data.count - data.count % 2, by: 2).map { UInt16(data[$0]) << 8 | UInt16(data[$0 + 1]) }
        return String(decoding: units, as: UTF16.self)
    }
}
