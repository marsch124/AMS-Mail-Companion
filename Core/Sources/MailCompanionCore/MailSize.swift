import Foundation

/// 0.14: the size beside the time in the list ("86 KB"). Nothing under 1 KB (a plain note) and nothing when the server did not say.
public enum MailSize {
    public static func words(_ bytes: Int?) -> String? {
        guard let b = bytes, b >= 1000 else { return nil }
        if b < 1_000_000 { return "\(Int((Double(b) / 1000).rounded())) KB" }
        let mb = Double(b) / 1_000_000
        return mb < 10 ? String(format: "%.1f MB", mb) : "\(Int(mb.rounded())) MB"
    }
}
