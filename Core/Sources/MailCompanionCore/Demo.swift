import Foundation

/// Invented mail for pictures, tests and the first look. 🚨 Never real people or real mail in this repository.
public enum Demo {
    public static let icloud = MailAccount(id: "demo-icloud", name: "iCloud", address: "me@example.com", kind: .icloud, colourHex: "#2F6FDE", imapHost: "demo", smtpHost: "demo")
    public static let gmail = MailAccount(id: "demo-gmail", name: "Gmail", address: "me@example.org", kind: .gmail, colourHex: "#D9542B", imapHost: "demo", smtpHost: "demo")
    public static let me = Person(name: "Me", address: "me@example.com")
    public static let anna = Person(name: "Anna Berg", address: "anna@example.com")
    public static let jonas = Person(name: "Jonas Lind", address: "jonas@example.com")

    public static let harbourNews = Person(name: "Harbour Weekly", address: "harbour-news@example.com")
    static let newsletterHeader = "<mailto:leave@example.com?subject=unsubscribe>, <https://example.com/unsubscribe/abc123>"

    public static func folders(_ account: MailAccount) -> [MailFolder] {
        let paths: [(String, FolderRole)] = account.kind == .icloud
            ? [("INBOX", .inbox), ("Sent Messages", .sent), ("Drafts", .drafts), ("Deleted Messages", .trash), ("Junk", .junk), ("Archive", .archive),
               ("House", .other), ("Leisure/Travel 2027", .other), ("Leisure/Book club", .other), ("Sport/Training plans", .other), ("Receipts", .other)]
            : [("INBOX", .inbox), ("[Gmail]/Sent Mail", .sent), ("[Gmail]/Drafts", .drafts), ("[Gmail]/Trash", .trash), ("[Gmail]/Spam", .junk), ("[Gmail]/All Mail", .archive),
               ("House/Contracts", .other), ("Money/Tax transcripts", .other), ("Garden", .other)]
        return paths.map { MailFolder(accountID: account.id, path: $0.0, role: $0.1) }
    }

    public static func messages(now: Date = Date()) -> [(MailMessage, MailBody)] {
        func m(_ acc: MailAccount, _ uid: UInt32, _ id: String, _ subject: String, _ from: Person, _ hoursAgo: Double, _ text: String,
               reply: String? = nil, read: Bool = true, file: String? = nil, unsub: String? = nil) -> (MailMessage, MailBody) {
            (MailMessage(accountID: acc.id, folderPath: "INBOX", uid: uid, messageID: id, inReplyTo: reply, references: reply.map { [$0] } ?? [],
                         subject: subject, from: from, to: [me], date: now.addingTimeInterval(-hoursAgo * 3600), isRead: read,
                         hasAttachment: file != nil, preview: QuoteFolder.split(text).fresh.replacingOccurrences(of: "\n", with: " "),
                         unsubscribe: unsub, unsubscribeOneClick: unsub == nil ? nil : true),
             MailBody(text: text, attachments: file.map { [MailAttachment(id: "2", filename: $0, mimeType: "application/pdf", size: $0.hasPrefix("Ticket") ? 182_000 : 48_000)] } ?? []))
        }
        let list = [
            m(icloud, 1, "<b1@example.com>", "Boat trip in June", anna, 30, "Hi both,\nshall we take the ferry at 9?\nAnna"),
            m(icloud, 2, "<b2@example.com>", "Re: Boat trip in June", jonas, 28, "9 works, I bring lunch.\n\n> Hi both,\n> shall we take the ferry at 9?\n> Anna", reply: "<b1@example.com>"),
            m(icloud, 3, "<b3@example.com>", "Re: Boat trip in June", me, 27, "Good. I book the tickets.\n\n> 9 works, I bring lunch.", reply: "<b2@example.com>"),
            m(icloud, 4, "<b4@example.com>", "Re: Boat trip in June", anna, 3, "Lovely. Can you also book the return at 17?\n\n> Good. I book the tickets.", reply: "<b3@example.com>", read: false),
            m(gmail, 1, "<r1@example.org>", "Your ticket", Person(name: "Nordic Rail", address: "tickets@nordicrail.example"), 5, "Thank you for travelling with us. Your ticket is attached.", read: false, file: "Ticket Oslo–Bergen.pdf"),
            m(icloud, 5, "<h1@example.com>", "Invoice 114", Person(name: "Harbour office", address: "office@harbour.example"), 20, "Please find the invoice for the berth attached.", file: "Invoice 114.pdf"),
            m(icloud, 10, "<p1@example.com>", "Pottery class starts at 1pm ET", Person(name: "Clay studio", address: "hello@claystudio.example"), 2,
              "Hi! Our online class is today at 1pm ET.\nJoin on Zoom: https://zoom.us/j/1234567890\nBring clay and a towel.", read: false),
            m(icloud, 6, "<c1@example.com>", "Next meeting", Person(name: "Book club", address: "club@books.example"), 44, "We meet on the 14th at Anna's. Bring the book."),
            m(gmail, 2, "<g1@example.org>", "Order sent", Person(name: "Garden shop", address: "shop@garden.example"), 50, "Your seeds are on the way."),
            m(icloud, 7, "<n1@example.com>", "Harbour Weekly", harbourNews, 24 * 17, "News from the harbour: the new pontoon opens in May.", unsub: newsletterHeader),
            m(icloud, 8, "<n2@example.com>", "Harbour Weekly", harbourNews, 24 * 10, "News from the harbour: summer ferry times are out.", unsub: newsletterHeader),
            m(icloud, 9, "<n3@example.com>", "Harbour Weekly", harbourNews, 24 * 3, "News from the harbour: the boat show is on Saturday.", read: false, unsub: newsletterHeader),
        ]
        let threaded = Threading.assign(list.map(\.0))
        // One designed mail (long, with a picture from the internet) so pictures, the pictures icon and scrolling can be seen.
        let longHTML = "<div style=\"background:#1f3a8a;color:white;padding:24px;font-size:20px\">Clay studio</div><img src=\"https://example.com/class.png\" width=\"300\" height=\"120\" alt=\"class\">"
            + (1...30).map { "<p>Class note \($0): bring clay, a towel and an apron. We start at 1pm ET and finish at 3pm.</p>" }.joined()
        return list.map { pair in
            var body = pair.1
            if pair.0.messageID == "<p1@example.com>" { body.html = longHTML }
            return (threaded.first { $0.id == pair.0.id }!, body)
        }
    }

    /// A small one-page PDF with invented words, so a demo file really opens (0.11).
    public static func pdf(title: String) -> Data {
        let words = title.hasPrefix("Ticket")
            ? ["Nordic Rail", "Ticket Oslo - Bergen", "Seat 42 A, coach 3", "Invented ticket for pictures"]
            : ["Harbour office", "Invoice 114", "Berth, summer season: 120.00", "Invented invoice for pictures"]
        var text = "BT /F1 22 Tf 60 760 Td (\(words[0])) Tj ET\n"
        for (i, w) in words.dropFirst().enumerated() { text += "BT /F1 14 Tf 60 \(720 - i * 26) Td (\(w)) Tj ET\n" }
        let objects = [
            "<< /Type /Catalog /Pages 2 0 R >>",
            "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
            "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>",
            "<< /Length \(text.utf8.count) >>\nstream\n\(text)endstream",
            "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
        ]
        var out = "%PDF-1.4\n"; var offsets: [Int] = []
        for (i, o) in objects.enumerated() { offsets.append(out.utf8.count); out += "\(i + 1) 0 obj\n\(o)\nendobj\n" }
        let xref = out.utf8.count
        out += "xref\n0 \(objects.count + 1)\n0000000000 65535 f \n"
        for o in offsets { out += String(format: "%010d 00000 n \n", o) }
        out += "trailer\n<< /Size \(objects.count + 1) /Root 1 0 R >>\nstartxref\n\(xref)\n%%EOF\n"
        return Data(out.utf8)
    }

    /// A store filled with the invented mail.
    public static func store(now: Date = Date()) -> MemoryStore {
        let s = MemoryStore()
        try? s.save(folders: folders(icloud), account: icloud.id); try? s.save(folders: folders(gmail), account: gmail.id)
        for (m, b) in messages(now: now) { try? s.save(messages: [m]); try? s.save(body: b, for: m.id) }
        return s
    }
}

/// A transport that works on a store only — moves and flags happen at once, nothing leaves the device.
public final class DemoTransport: MailTransport, @unchecked Sendable {
    let store: MailStoring; let account: MailAccount
    public init(store: MailStoring, account: MailAccount) { self.store = store; self.account = account }
    public func folders() async throws -> [MailFolder] { try store.folders().filter { $0.accountID == account.id } }
    public func summaries(in folder: MailFolder, afterUID: UInt32?, limit: Int) async throws -> [MailMessage] { [] }
    public func body(of message: MailMessage) async throws -> MailBody { try store.body(for: message.id) ?? MailBody(text: "") }
    public func move(_ messages: [MailMessage], to folder: MailFolder) async throws {
        // A moved mail gets a stand-in number from a range the servers never reach, so it can never take the place of a real
        // new mail's number; the next check swaps it for the server's own (0.4 — before, it was "highest + 1").
        let base = Syncer.standInBase
        let top = (try store.messages(inFolder: folder.id)).map(\.uid).filter { $0 >= base }.max() ?? base
        for (i, m) in messages.enumerated() {
            var moved = m; moved.folderPath = folder.path; moved.uid = top + UInt32(i) + 1
            let body = try store.body(for: m.id)
            try store.remove(messageIDs: [m.id]); try store.save(messages: [moved])
            if let body { try store.save(body: body, for: moved.id) }
        }
    }
    public func setRead(_ read: Bool, _ messages: [MailMessage]) async throws { try store.save(messages: messages.map { var m = $0; m.isRead = read; return m }) }
    public func setStarred(_ starred: Bool, _ messages: [MailMessage]) async throws { try store.save(messages: messages.map { var m = $0; m.isStarred = starred; return m }) }
    public func send(_ mail: OutgoingMail, from account: MailAccount) async throws {}
    public func saveDraft(_ mail: OutgoingMail, from account: MailAccount) async throws {}
    public func attachmentData(_ attachment: MailAttachment, of message: MailMessage) async throws -> Data { Demo.pdf(title: attachment.filename) }
}
