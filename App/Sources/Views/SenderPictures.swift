import AppKit
import CryptoKit
import MailCompanionCore

/// 0.14: a picture the user chose for one sender; it beats the automatic one (Contacts photo or coloured letters).
/// Kept small (160 px) in this Mac's own app folder, one file per address.
@MainActor @Observable
final class SenderPictures {
    static let shared = SenderPictures()
    private(set) var stamp = 0                       // changes when a picture is set or removed, so the screen redraws
    @ObservationIgnored private var cache: [String: NSImage] = [:]
    @ObservationIgnored private var none: Set<String> = []              // addresses known to have no picture (no disk read at every redraw)

    private var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("AMS Mail Companion/Sender Pictures", isDirectory: true)
    }
    private func file(_ address: String) -> URL {
        let h = SHA256.hash(data: Data(address.lowercased().utf8)).prefix(10).map { String(format: "%02x", $0) }.joined()
        return folder.appendingPathComponent(h + ".png")
    }

    func image(for address: String) -> NSImage? {
        _ = stamp
        let a = address.lowercased()
        if let i = cache[a] { return i }
        if none.contains(a) { return nil }
        guard let i = NSImage(contentsOf: file(a)) else { none.insert(a); return nil }
        cache[a] = i; return i
    }
    func has(_ address: String) -> Bool { image(for: address) != nil }

    /// Asks for a picture file and keeps a 160 px round-ready copy for this sender.
    func choose(for person: Person) {
        let panel = NSOpenPanel()
        panel.message = "Choose a picture for \(person.display)"
        panel.allowedContentTypes = [.image]; panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url, let src = NSImage(contentsOf: url) else { return }
        set(src, for: person.address)
    }
    func set(_ src: NSImage, for address: String) {
        let side: CGFloat = 160, w = src.size.width, h = src.size.height
        guard w > 0, h > 0 else { return }
        let crop = min(w, h)                          // the middle square
        let from = NSRect(x: (w - crop) / 2, y: (h - crop) / 2, width: crop, height: crop)
        let out = NSImage(size: NSSize(width: side, height: side))
        out.lockFocus(); src.draw(in: NSRect(x: 0, y: 0, width: side, height: side), from: from, operation: .copy, fraction: 1); out.unlockFocus()
        guard let tiff = out.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard (try? png.write(to: file(address))) != nil else { return }
        none.remove(address.lowercased()); cache[address.lowercased()] = out; stamp += 1
    }
    func remove(_ address: String) {
        try? FileManager.default.removeItem(at: file(address))
        cache[address.lowercased()] = nil; none.insert(address.lowercased()); stamp += 1
    }
}
