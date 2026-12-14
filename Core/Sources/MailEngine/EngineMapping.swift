import Foundation
import MailCompanionCore
import SwiftMail

/// SwiftMail's types ⇄ the app's types.
enum EngineMapping {
    /// What the mail list needs: envelope, flags, structure (for the paper-clip) — no full headers (References come separately).
    static let listOptions: FetchMessageInfoOptions = [.envelope, .internalDate, .flags, .size, .bodyStructure]

    /// The extra header fields asked for with each summary: References for threading, the two unsubscribe headers,
    /// 0.21: Reply-To and the server's own check of the sender (Authentication-Results).
    static let listHeaderFields = ["References", "List-Unsubscribe", "List-Unsubscribe-Post", "Reply-To", "Authentication-Results"]

    static func baseType(_ contentType: String) -> String {
        contentType.lowercased().components(separatedBy: ";").first?.trimmingCharacters(in: .whitespaces) ?? ""
    }

    static func person(_ a: EmailAddress) -> Person { Person(name: a.name ?? "", address: a.address) }

    static func message(from info: MessageInfo, accountID: String, folderPath: String, kind: AccountKind? = nil) -> MailMessage? {
        guard let uid = info.uid?.value else { return nil }
        let from = info.fromAddresses.mailboxes.first.map(person) ?? Person(address: "unknown@invalid")
        let id = info.messageId?.description
            ?? MissingMessageID.standIn(from: from.address, date: info.date ?? info.internalDate, subject: info.subject ?? "", size: info.size, accountID: accountID)
        // SwiftMail hands over the extra header fields it was asked for (lower-case names).
        let unsub = EngineHeaders.unsubscribe(from: info.additionalFields ?? [:])
        // 0.21: every Authentication-Results line in the mail's order (top first): the first of each checker counts.
        let auth = EngineHeaders.authResults(from: (info.additionalHeaderFields ?? []).map { (name: $0.name, value: $0.value) }, kind: kind)
        let replyTo = info.replyToAddresses.mailboxes.first.map(\.address)
            .flatMap { $0.lowercased() == from.address.lowercased() ? nil : String($0.prefix(254)) }
        let attachment = info.parts.contains { EngineText.isAttachment(contentType: $0.contentType, disposition: $0.disposition, filename: $0.filename, contentID: $0.contentId) }
        return MailMessage(accountID: accountID, folderPath: folderPath, uid: uid, messageID: id,
                           inReplyTo: info.inReplyTo?.description, references: (info.references ?? []).map(\.description),
                           subject: info.subject ?? "", from: from,
                           to: info.toAddresses.mailboxes.map(person), cc: info.ccAddresses.mailboxes.map(person),
                           date: info.date ?? info.internalDate ?? Date(),
                           isRead: info.flags.contains(.seen), isStarred: info.flags.contains(.flagged), isAnswered: info.flags.contains(.answered),
                           hasAttachment: attachment, preview: "",
                           unsubscribe: unsub.value, unsubscribeOneClick: unsub.oneClick, size: info.size,
                           replyTo: replyTo, authResults: auth)
    }

    static func folders(on server: IMAPServer, accountID: String) async throws -> [MailFolder] {
        // ONE listing. Its marks and the well-known names (iCloud, Gmail) nearly always say which folder is Sent, Trash … already.
        let all = try await server.listMailboxes()
        func build(_ extra: [Mailbox.Info]) -> [MailFolder] {
            var marks: [String: Set<String>] = [:]
            for m in all + extra { marks[m.name, default: []].formUnion(markNames(m.attributes)) }
            let entries = all.filter { $0.isSelectable }.map { (path: $0.name, delimiter: $0.hierarchyDelimiter ?? "/", special: marks[$0.name] ?? []) }
            return EngineFolders.folders(accountID: accountID, entries: entries)
        }
        let first = build([])
        if EngineFolders.hasUsualRoles(first) { return first }
        // A server with unusual names: ask for its special-use marks. That lists every folder twice more (slow with
        // hundreds of folders), so it happens only when the first listing did not name Sent and Trash.
        let special = (try? await server.listSpecialUseMailboxes()) ?? []
        return build(special)
    }

    static func markNames(_ a: Mailbox.Info.Attributes) -> Set<String> {
        var s = Set<String>()
        if a.contains(.inbox) { s.insert("inbox") }
        if a.contains(.sent) { s.insert("sent") }
        if a.contains(.drafts) { s.insert("drafts") }
        if a.contains(.trash) { s.insert("trash") }
        if a.contains(.junk) { s.insert("junk") }
        if a.contains(.archive) { s.insert("archive") }
        if a.contains(.all) { s.insert("all") }
        return s
    }

    static func senderDomain(_ address: String) -> String { address.components(separatedBy: "@").last.flatMap { $0.isEmpty ? nil : $0 } ?? "localhost" }

    static func email(from mail: OutgoingMail, account: MailAccount, senderName: String?) throws -> Email {
        func addr(_ p: Person) -> EmailAddress { EmailAddress(name: p.name, address: p.address) }
        let attachments = try mail.attachmentPaths.map { try Attachment(fileURL: URL(fileURLWithPath: $0)) }
        var email = Email(sender: EmailAddress(name: EngineHeaders.senderName(personName: account.personName) ?? senderName, address: account.address),
                          recipients: mail.to.map(addr), ccRecipients: mail.cc.map(addr), bccRecipients: mail.bcc.map(addr),
                          subject: mail.subject, textBody: mail.text, attachments: attachments.isEmpty ? nil : attachments)
        // One Message-ID for the SMTP send AND the Sent copy, so the two are the same mail.
        email.messageID = MessageID(localPart: UUID().uuidString.lowercased(), domain: senderDomain(account.address))
        // 0.21: the values come from the received mail: cleaned of line breaks and control letters, and kept short.
        let headers = EngineHeaders.threadingHeaders(inReplyTo: mail.inReplyTo, references: mail.references)
        email.additionalHeaders = headers.isEmpty ? nil : headers
        return email
    }
}
