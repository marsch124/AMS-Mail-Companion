import Foundation

/// 0.11: how a mail's file shows on the iPhone and iPad, and where it is kept once fetched.
public enum AttachmentRules {
    /// The SF Symbol for a file, by its type (or its name's ending when the type says little).
    public static func symbol(for a: MailAttachment) -> String {
        let type = a.mimeType.lowercased()
        let ext = (a.filename as NSString).pathExtension.lowercased()
        if type == "application/pdf" || ext == "pdf" { return "doc.richtext" }
        if type.hasPrefix("image/") || ["jpg", "jpeg", "png", "heic", "gif", "tiff"].contains(ext) { return "photo" }
        if type.hasPrefix("video/") || ["mov", "mp4", "m4v"].contains(ext) { return "film" }
        if type.hasPrefix("audio/") || ["mp3", "m4a", "wav", "aac"].contains(ext) { return "waveform" }
        if type == "text/calendar" || ext == "ics" { return "calendar" }
        if type.contains("spreadsheet") || type.contains("excel") || type == "text/csv" || ["xls", "xlsx", "csv", "numbers"].contains(ext) { return "tablecells" }
        if type.contains("zip") || type.contains("compressed") || ["zip", "gz", "7z", "rar"].contains(ext) { return "doc.zipper" }
        if type.hasPrefix("text/") || type.contains("word") || type.contains("rtf") || ["doc", "docx", "pages", "rtf", "txt"].contains(ext) { return "doc.text" }
        return "doc"
    }

    /// "48 KB" — the size in the words Files uses.
    public static func sizeWords(_ bytes: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(max(0, bytes)), countStyle: .file)
    }

    /// Where a fetched file lives inside the caches folder: Files/<mail>/<part>/<name>.
    /// Each file in its own folder, so two files with the same name never write over each other.
    public static func cachePath(messageID: String, attachment a: MailAttachment) -> String {
        "Files/\(safe(messageID))/\(safe(a.id))/\(safe(a.filename.isEmpty ? "file" : a.filename))"
    }

    /// A name with no slashes, colons or leading dots, never empty.
    /// 0.21: the ONE cleaner for every file name the app writes (Mac Save…, files of a forwarded mail, iPhone files): no
    /// control letters or letters that turn the writing round, at most 120 letters — the ending ("pdf") is always kept.
    public static func safe(_ s: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:?%*|\"<>").union(.controlCharacters).union(.newlines)
        var out = s.trimmingCharacters(in: .whitespacesAndNewlines).unicodeScalars.compactMap { c -> String? in
            if (0x202A...0x202E).contains(c.value) || (0x2066...0x2069).contains(c.value) || [0x200E, 0x200F, 0x061C, 0xFEFF].contains(c.value) { return nil }
            return bad.contains(c) ? "_" : String(c)
        }.joined()
        while out.hasPrefix(".") { out.removeFirst() }
        out = out.trimmingCharacters(in: .whitespaces)
        while out.hasSuffix(".") || out.hasSuffix(" ") { out.removeLast() }
        guard !out.isEmpty else { return "file" }
        guard out.count > 120 else { return out }
        let ext = (out as NSString).pathExtension
        guard !ext.isEmpty, ext.count <= 16 else { return String(out.prefix(120)) }
        let base = String((out as NSString).deletingPathExtension.prefix(120 - ext.count - 1)).trimmingCharacters(in: .whitespaces)
        return base + "." + ext
    }
}
