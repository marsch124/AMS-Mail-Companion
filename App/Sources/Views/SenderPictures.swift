import AppKit
import CryptoKit
import UniformTypeIdentifiers
import MailCompanionCore

/// 0.14/0.15: a picture the user chose for one sender; it beats the automatic one (Contacts photo or coloured letters).
/// Kept small (96 px JPEG) in this Mac's app folder, one file per address, and — since 0.15 — also in iCloud's small
/// key-value store ("pic.<id>", about 4 KB each, at most 150 senders) so it reaches the user's other devices.
@MainActor @Observable
final class SenderPictures {
    static let shared = SenderPictures()
    private(set) var stamp = 0                       // changes when a picture is set or removed, so the screen redraws
    @ObservationIgnored private var cache: [String: NSImage] = [:]
    @ObservationIgnored private var none: Set<String> = []              // addresses known to have no picture (no disk read at every redraw)
    @ObservationIgnored private let cloud = NSUbiquitousKeyValueStore.default
    @ObservationIgnored private var known: Set<String> = []                // keys seen in the cloud at the last look
    static let prefix = "pic."
    static let cloudLimit = 150

    init() {
        NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: cloud, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.pullFromCloud() }
        }
        cloud.synchronize()
        pullFromCloud()
    }

    private var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("AMS Mail Companion/Sender Pictures", isDirectory: true)
    }
    private func id(_ address: String) -> String {
        SHA256.hash(data: Data(address.lowercased().utf8)).prefix(10).map { String(format: "%02x", $0) }.joined()
    }
    private func file(_ address: String, ext: String = "jpg") -> URL { folder.appendingPathComponent(id(address) + "." + ext) }

    /// What other devices sent: write new pictures down, drop removed ones.
    private func pullFromCloud() {
        let all = cloud.dictionaryRepresentation
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var changed = false
        var inCloud: Set<String> = []
        for (k, v) in all where k.hasPrefix(Self.prefix) {
            let ident = String(k.dropFirst(Self.prefix.count)); inCloud.insert(ident)
            guard let data = v as? Data, NSImage(data: data) != nil else { continue }
            let url = folder.appendingPathComponent(ident + ".jpg")
            if (try? Data(contentsOf: url)) != data { try? data.write(to: url); changed = true }
        }
        // A picture another device removed: its file is still here but its key is gone. Files this Mac wrote have a key too
        // (or hit the 150 limit), so only files whose key was seen before and vanished are dropped.
        let gone = inCloud.isEmpty ? [] : known.subtracting(inCloud)   // an empty cloud (account change / reset) removes nothing
        for ident in gone { try? FileManager.default.removeItem(at: folder.appendingPathComponent(ident + ".jpg")); changed = true }
        if !inCloud.isEmpty { known = inCloud }
        if changed { cache = [:]; none = []; stamp += 1 }
    }

    func image(for address: String) -> NSImage? {
        _ = stamp
        let a = address.lowercased()
        if let i = cache[a] { return i }
        if none.contains(a) { return nil }
        guard let i = NSImage(contentsOf: file(a)) ?? NSImage(contentsOf: file(a, ext: "png")) else { none.insert(a); return nil }
        cache[a] = i; return i
    }
    func has(_ address: String) -> Bool { image(for: address) != nil }

    /// Asks for a picture file and keeps a small copy for this sender.
    func choose(for person: Person) {
        let panel = NSOpenPanel()
        panel.message = "Choose a picture for \(person.display)"
        panel.allowedContentTypes = [.image]; panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url, let src = NSImage(contentsOf: url) else { return }
        set(src, for: person.address)
    }
    /// A picture file dropped on the round picture.
    func drop(_ urls: [URL], for person: Person) -> Bool {
        // Only a real picture file on this Mac — never a web link (that would fetch from the internet and freeze the window).
        guard let url = urls.first(where: { u in
            u.isFileURL && ((try? u.resourceValues(forKeys: [.contentTypeKey]).contentType)?.conforms(to: .image) ?? false)
        }), let src = NSImage(contentsOf: url) else { return false }
        set(src, for: person.address); return true
    }
    func set(_ src: NSImage, for address: String) {
        let side: CGFloat = 96, w = src.size.width, h = src.size.height
        guard w > 0, h > 0 else { return }
        let crop = min(w, h)                          // the middle square
        let from = NSRect(x: (w - crop) / 2, y: (h - crop) / 2, width: crop, height: crop)
        let out = NSImage(size: NSSize(width: side, height: side))
        out.lockFocus(); src.draw(in: NSRect(x: 0, y: 0, width: side, height: side), from: from, operation: .copy, fraction: 1); out.unlockFocus()
        guard let tiff = out.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
              let jpg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.7]) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard (try? jpg.write(to: file(address))) != nil else { return }
        try? FileManager.default.removeItem(at: file(address, ext: "png"))
        let key = Self.prefix + id(address)
        let count = cloud.dictionaryRepresentation.keys.filter { $0.hasPrefix(Self.prefix) }.count
        if cloud.object(forKey: key) != nil || count < Self.cloudLimit { cloud.set(jpg, forKey: key); cloud.synchronize() }
        none.remove(address.lowercased()); cache[address.lowercased()] = out; stamp += 1
    }
    func remove(_ address: String) {
        try? FileManager.default.removeItem(at: file(address))
        try? FileManager.default.removeItem(at: file(address, ext: "png"))
        cloud.removeObject(forKey: Self.prefix + id(address)); cloud.synchronize()
        cache[address.lowercased()] = nil; none.insert(address.lowercased()); stamp += 1
    }
}
