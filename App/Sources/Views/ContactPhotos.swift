import AppKit
import Contacts
import MailCompanionCore

/// 0.14: the sender's photo from the Contacts app, when there is one. Asks for permission once. Photos stay on this Mac.
@MainActor @Observable
final class ContactPhotos {
    static let shared = ContactPhotos()
    private var cache: [String: NSImage] = [:]                       // watched: a photo that arrives redraws the row
    @ObservationIgnored private var asked: Set<String> = []        // addresses already looked up (with or without a photo)

    func photo(for address: String) -> NSImage? {
        let a = address.lowercased()
        if let img = cache[a] { return img }
        let status = CNContactStore.authorizationStatus(for: .contacts)
        guard !a.isEmpty, status == .notDetermined || status == .authorized, !asked.contains(a) else { return nil }   // denied: ask nothing; granting later in System Settings works at once
        asked.insert(a)
        Task { await load(a) }
        return nil
    }

    private func load(_ address: String) async {
        let store = CNContactStore()
        switch CNContactStore.authorizationStatus(for: .contacts) {
        case .notDetermined:
            let ok = (try? await store.requestAccess(for: .contacts)) ?? false
            if !ok { return }
        case .authorized: break
        default: return
        }
        let keys = [CNContactThumbnailImageDataKey, CNContactImageDataAvailableKey] as [CNKeyDescriptor]
        let predicate = CNContact.predicateForContacts(matchingEmailAddress: address)
        let data: Data? = await Task.detached {
            (try? store.unifiedContacts(matching: predicate, keysToFetch: keys))?.first(where: { $0.imageDataAvailable })?.thumbnailImageData
        }.value
        if let data, let img = NSImage(data: data) { cache[address] = img }
    }
}
