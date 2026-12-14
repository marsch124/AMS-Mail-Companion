import SwiftUI
import MailCompanionCore

/// Mails the quiet blocking already tried to move this session, so a server that refuses never makes a loop.
@MainActor private enum BlockMemory { static var tried = Set<String>() }

extension AppModel {
    // MARK: Block a sender

    var canBlockSender: Bool {
        guard let s = selectedConversation?.newest?.from.address.lowercased(), !s.isEmpty else { return false }
        if accounts.contains(where: { $0.address.lowercased() == s }) { return false }
        return !BlockRules.isBlocked(s, by: settings.blockedSenders)
    }

    func blockSender() {
        guard !settings.safeMode, canBlockSender, let address = selectedConversation?.newest?.from.address.lowercased() else { return }
        guard confirm(title: "Block \(address)?",
                      text: "From now on their mail goes to Junk each time this app checks for mail. You can remove the block in Settings › Blocked.",
                      ok: "Block") else { return }
        settings.blockedSenders = BlockRules.adding(address, to: settings.blockedSenders)
        let mine = blockedInboxMail(matching: [address])
        guard !mine.isEmpty else { tell("Blocked \(address).", .success); return }
        var usedTrash = false, moved = 0
        var steps: [UndoableStep] = []
        for group in groupedByAccount(mine) {
            guard let (target, isTrash) = junkTarget(account: group[0].accountID) else { continue }
            usedTrash = usedTrash || isTrash; moved += group.count
            let before = undoStep?.id
            move(group, to: target)
            if let s = undoStep, s.id != before { steps.append(s) }
        }
        guard moved > 0 else { tell("Blocked \(address).", .success); return }
        // 0.21 (L17): Undo brings back the mails of EVERY group, not only the first.
        if steps.count > 1 { undoAlso = steps.dropLast().map { $0 } }
        let place = usedTrash ? "Trash (no Junk folder)" : "Junk"
        let line = "Blocked \(address) · \(moved) moved to \(place) · Undo unblocks and moves them back"
        if var step = undoStep { step.words = line; undoStep = step; blockUndo = (step.id, address) }
        if usedTrash { tell("Blocked \(address). This account has no Junk folder, so its mail goes to Trash.", .warning) }
    }

    /// After a sync (and after Save in Settings › Blocked): mail of blocked senders in an Inbox goes to Junk, quietly, no Undo bar.
    func applyBlocks() async {
        guard !settings.safeMode, !settings.blockedSenders.isEmpty else { return }
        let mails = blockedInboxMail(matching: nil).filter { !BlockMemory.tried.contains($0.id) }
        guard !mails.isEmpty else { return }
        for group in groupedByAccount(mails) {
            guard let (target, isTrash) = junkTarget(account: group[0].accountID), !isTrash else { continue }   // quietly: Junk only
            group.forEach { BlockMemory.tried.insert($0.id) }
            move(group, to: target, quiet: true)
        }
    }

    // MARK: Unsubscribe

    var canUnsubscribe: Bool { unsubscribeWay() != nil }

    func unsubscribe() {
        guard !settings.safeMode, let (mail, way) = unsubscribeWay() else { return }
        // 0.21: the name in a mail is the sender's own choice, so the question also shows the address and the site it contacts.
        let who = mail.from.display
        let from = mail.from.name.isEmpty ? mail.from.address : "\(mail.from.name) (\(mail.from.address))"
        let site = UnsubscribeRules.destination(of: way)
        let note = UnsubscribeRules.otherSiteNote(site: site, senderAddress: mail.from.address)
        switch way {
        case .oneClick(let url):
            guard confirm(title: "Unsubscribe from \(who)?",
                          text: "This mail is from \(from). The app tells \(site) to stop sending. Nothing else is opened.\(note)", ok: "Unsubscribe") else { return }
            if isDemo { tell("Invented mail: this would ask \(who) to stop sending."); return }
            Task { [weak self] in
                var request = URLRequest(url: url, timeoutInterval: 20)
                request.httpMethod = "POST"
                request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
                request.httpBody = Data("List-Unsubscribe=One-Click".utf8)
                let guardian = SameSiteRedirects(original: url)
                let session = URLSession(configuration: .ephemeral, delegate: guardian, delegateQueue: nil)
                defer { session.finishTasksAndInvalidate() }
                do {
                    let (_, response) = try await session.data(for: request)
                    let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                    if let other = guardian.refused {
                        self?.tell("Stopped: \(site) tried to send the request on to another site (\(other)). Nothing was sent there.", .warning)
                    } else if (200..<300).contains(code) { self?.tell("Asked \(who) to stop sending.", .success) }
                    else { self?.tell("Could not unsubscribe. " + PlainErrors.webAnswer(code, who: who), .problem) }
                } catch { self?.tellProblem("Could not unsubscribe.", error, service: who) }
            }
        case .mail(let to, let subject, let body):
            guard let account = account(mail.accountID) else { return }
            guard confirm(title: "Unsubscribe from \(who)?", text: "This mail is from \(from). This sends a short mail from \(account.address) to \(to) asking to stop.", ok: "Unsubscribe") else { return }
            if isDemo { tell("Invented mail: this would ask \(who) to stop sending."); return }
            let out = OutgoingMail(accountID: account.id, to: [Person(address: to)], subject: subject, text: body.isEmpty ? "unsubscribe" : body)
            Task { [weak self] in
                guard let self, let t = self.transport(for: account.id) else { return }
                do { try await t.send(out, from: account); self.tell("Asked \(who) to stop sending.", .success) }
                catch { self.tellProblem("Could not unsubscribe.", error, service: account.name) }
            }
        case .web(let url):
            guard confirm(title: "Unsubscribe from \(who)?", text: "This mail is from \(from). This opens \(site) in your browser to finish there.\(note)", ok: "Open page") else { return }
            if isDemo { tell("Invented mail: this would open the page of \(who)."); return }
            openChecked(url) { [weak self] ok in
                self?.tell(ok ? "Opened \(site) in your browser." : "\(site) could not be opened.", ok ? .success : .problem)
            }
        }
    }

    // MARK: Helpers

    /// The newest mail of the open conversation that has a usable way, with that way.
    private func unsubscribeWay() -> (MailMessage, UnsubscribeRules.Way)? {
        guard let c = selectedConversation else { return nil }
        for m in c.messages.reversed() { if let w = UnsubscribeRules.best(header: m.unsubscribe, oneClick: m.unsubscribeOneClick) { return (m, w) } }
        return nil
    }

    /// Mails in any Inbox whose sender is blocked (all blocked senders, or just the given entries).
    private func blockedInboxMail(matching only: [String]?) -> [MailMessage] {
        let own = accounts.flatMap { [$0.address, $0.username] }
        let list = BlockRules.usable(only ?? settings.blockedSenders, own: own)
        return folders.filter { $0.role == .inbox }.flatMap { f in
            BlockRules.blockedMails(in: (try? store.messages(inFolder: f.id)) ?? [], by: list)
        }
    }

    private func groupedByAccount(_ mails: [MailMessage]) -> [[MailMessage]] {
        var out: [[MailMessage]] = []
        for key in Dictionary(grouping: mails, by: \.folderID).keys.sorted() { out.append(mails.filter { $0.folderID == key }) }
        return out
    }

    /// The account's Junk folder; Trash when it has none.
    private func junkTarget(account id: String) -> (MailFolder, Bool)? {
        if let j = folder(.junk, account: id) { return (j, false) }
        if let t = folder(.trash, account: id) { return (t, true) }
        return nil
    }

    private func confirm(title: String, text: String, ok: String) -> Bool {
        #if os(macOS)
        let alert = NSAlert()
        alert.messageText = title; alert.informativeText = text
        alert.addButton(withTitle: ok); alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
        #else
        return false          // blocking and unsubscribing are on the Mac only (not in the iPhone version)
        #endif
    }
}

/// 0.21: the one-click request follows a redirect only to the same site; anything else is stopped and named.
private final class SameSiteRedirects: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    let original: URL
    private let lock = NSLock()
    private var refusedHost: String?
    var refused: String? { lock.lock(); defer { lock.unlock() }; return refusedHost }
    init(original: URL) { self.original = original }
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        if let next = request.url, UnsubscribeRules.mayFollowRedirect(from: original, to: next) { completionHandler(request); return }
        lock.lock(); refusedHost = request.url?.host ?? "an unknown site"; lock.unlock()
        completionHandler(nil)
    }
}
