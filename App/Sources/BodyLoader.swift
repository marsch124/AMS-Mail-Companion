import Foundation
import MailCompanionCore

/// Fetches the texts of mails, one at a time per account, the mail on screen always first.
/// Before 0.2.4 every arrow press started its own fetch for every mail of the conversation, again and again, and they all
/// waited in one line behind each other — so the mail on screen came last.
@MainActor final class BodyLoader {
    static let shared = BodyLoader()
    private var first: [MailMessage] = []        // wanted now; the newest ask is at the END
    private var later: [MailMessage] = []        // fetched ahead; next in line at the START
    private var busy = Set<String>()             // message ids being fetched
    private var workers = Set<String>()          // account ids with a running worker
    private var failed: [String: Date] = [:]     // not asked again for half a minute

    func want(_ messages: [MailMessage], first isFirst: Bool, model: AppModel) {
        let need = messages.filter { model.bodies[$0.id] == nil && !busy.contains($0.id) }
        guard !need.isEmpty else { return }
        let ids = Set(need.map(\.id))
        if isFirst {
            first.removeAll { ids.contains($0.id) }; later.removeAll { ids.contains($0.id) }
            first.append(contentsOf: need)                       // taken from the end: the newest mail of the conversation first
            if first.count > 40 { later.insert(contentsOf: first.prefix(first.count - 40), at: 0); first.removeFirst(first.count - 40) }
        } else {
            let known = Set(first.map(\.id)).union(later.map(\.id))
            later.insert(contentsOf: need.filter { !known.contains($0.id) }, at: 0)
            if later.count > 120 { later.removeLast(later.count - 120) }
        }
        for account in Set(need.map(\.accountID)) where !workers.contains(account) {
            workers.insert(account)
            Task { await self.work(account: account, model: model) }
        }
    }

    private func next(for account: String) -> MailMessage? {
        if let i = first.lastIndex(where: { $0.accountID == account }) { return first.remove(at: i) }
        if let i = later.firstIndex(where: { $0.accountID == account }) { return later.remove(at: i) }
        return nil
    }

    private func work(account: String, model: AppModel) async {
        defer { workers.remove(account) }
        while let m = next(for: account) {
            if model.bodies[m.id] != nil { continue }
            if let b = try? model.store.body(for: m.id) { model.bodies[m.id] = b; stamp(m, model); continue }
            if let when = failed[m.id], Date().timeIntervalSince(when) < 30 { continue }
            guard let t = model.transport(for: m.accountID) else { continue }
            busy.insert(m.id)
            do {
                let b = try await t.body(of: m)
                try? model.store.save(body: b, for: m.id); model.bodies[m.id] = b; failed[m.id] = nil; stamp(m, model)
            } catch {
                failed[m.id] = Date()
                if model.selectedConversation?.messages.contains(where: { $0.id == m.id }) == true {
                    model.status = "Could not load this mail: \((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)"
                }
            }
            busy.remove(m.id)
        }
    }

    /// Only a text of the conversation on screen redraws it.
    private func stamp(_ m: MailMessage, _ model: AppModel) {
        if model.selectedConversation?.messages.contains(where: { $0.id == m.id }) == true { model.bodyStamp &+= 1 }
    }
}
