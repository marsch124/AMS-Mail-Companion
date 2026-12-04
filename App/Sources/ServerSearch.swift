import SwiftUI
import MailCompanionCore

/// 0.16 "Search the server too": the device copy only holds the Inbox and the folders opened, so older mail was never found.
/// This asks the mail server itself, folder by folder, and brings the hits into the list (and keeps them on this Mac).
extension AppModel {
    /// Whether any signed-in account's server can be searched (the invented demo mail cannot).
    var canSearchServer: Bool { !isDemo && accounts.contains { transport(for: $0.id) is MailServerSearching } }

    func stopServerSearch(forget: Bool = false) {
        if serverSearchBusy, !forget { serverSearchLine = "Stopped · \(serverHits.count) found so far" }
        serverSearchTask?.cancel(); serverSearchTask = nil; serverSearchBusy = false
        if forget { serverHits = []; serverSearchLine = nil }
    }

    func searchServer() {
        guard !serverSearchBusy, isSearching else { return }
        var q = SearchQuery.parse(searchText)
        q.from = q.from ?? searchFilters.from; q.after = q.after ?? searchFilters.after; q.before = q.before ?? searchFilters.before
        q.accountID = q.accountID ?? searchFilters.accountID
        q.field = settings.searchField
        var only: Set<String>?
        if let f = q.folderID ?? searchFilters.folderID { only = [f] }
        else if settings.searchPlace == .thisFolder { only = shownFolderIDs }
        let targets = SearchQuery.serverFolders(all: folders, only: only).filter { q.accountID == nil || $0.accountID == q.accountID }
        guard !targets.isEmpty else { serverSearchLine = "No folder to ask the server in"; return }
        serverHits = []; serverSearchBusy = true; serverSearchLine = "Asking the server…"
        let typed = searchText
        serverSearchTask = Task { [weak self] in
            var done = 0, problems = 0
            var context = ServerSearchContext()
            for folder in targets {
                guard let self, !Task.isCancelled, self.searchText == typed else { return }
                if let t = self.transport(for: folder.accountID) as? MailServerSearching {
                    do {
                        let hits = try await t.searchServer(q, in: folder, limit: 40)
                        guard !Task.isCancelled, self.searchText == typed else { return }
                        await self.take(hits, from: folder, context: &context)
                    } catch { problems += 1 }
                }
                done += 1
                self.serverSearchLine = "Searching the server… \(done) of \(targets.count) folders · \(self.serverHits.count) found"
                if self.serverHits.count >= 300 { break }
            }
            guard let self, !Task.isCancelled else { return }
            self.serverSearchBusy = false
            let n = self.serverHits.count
            self.serverSearchLine = "Server searched (\(targets.count) folders) · \(n) found" + (problems > 0 ? " · \(problems) folder\(problems == 1 ? "" : "s") could not be asked" : "")
        }
    }

    /// Hits join the list and are kept on this Mac so they can be opened and answered. A hit newer than the newest mail the
    /// checks know in a folder is first brought in by a check of that folder (else the checks would skip the mail in between).
    private func take(_ hits: [MailMessage], from folder: MailFolder, context: inout ServerSearchContext) async {
        guard !hits.isEmpty else { return }
        let known = ((try? store.uidValidity(forFolder: folder.id)) ?? nil) != nil
        let top = (try? store.highestUID(inFolder: folder.id)) ?? nil
        if known, let top, hits.contains(where: { $0.uid > top }) {
            await sync(folderIDs: [folder.id])
            context.reset(folder.accountID)
        }
        let top2 = (try? store.highestUID(inFolder: folder.id)) ?? nil
        let stored = context.stored(folder.accountID, store: store, folders: folders)
        var fresh: [MailMessage] = []
        var shown: [MailMessage] = []
        for h in hits where !serverHits.contains(where: { $0.id == h.id }) {
            if let have = stored.byID[h.id] { shown.append(have) }                       // already here: the device copy (its thread, its flags)
            else if SearchQuery.keepsHit(uid: h.uid, folderTop: top2, folderKnown: known) { fresh.append(h) }
        }
        let threaded = Threading.assign(fresh, known: stored.threads)
        if !threaded.isEmpty { try? store.save(messages: threaded); context.add(folder.accountID, threaded) }
        serverHits += shown + threaded
        reload()
    }

}


/// 0.16: under the results line — asks the mail server itself, for mail older than what this Mac keeps.
struct ServerSearchRow: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        if model.canSearchServer {
            HStack(spacing: 6) {
                if model.serverSearchBusy {
                    ProgressView().controlSize(.small)
                    Text(model.serverSearchLine ?? "Asking the server…").font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("server-search-line")
                    Spacer(minLength: 0)
                    Button("Stop") { model.stopServerSearch() }.controlSize(.small).accessibilityIdentifier("server-search-stop")
                } else {
                    Button { model.searchServer() } label: { Label("Search the server too", systemImage: "icloud.and.arrow.down") }
                        .controlSize(.small).tint(Theme.search).help("Asks the mail server, folder by folder, for older mail this Mac does not keep")
                        .accessibilityIdentifier("server-search-button")
                    if let line = model.serverSearchLine { Text(line).font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("server-search-line") }
                    Spacer(minLength: 0)
                }
            }
        }
    }
}


/// What the device holds per account, read once per search (not for every folder with hits).
struct ServerSearchContext {
    struct Held { var byID: [String: MailMessage]; var threads: [String: String] }
    private var held: [String: Held] = [:]
    mutating func reset(_ account: String) { held[account] = nil }
    mutating func stored(_ account: String, store: MailStoring, folders: [MailFolder]) -> Held {
        if let h = held[account] { return h }
        var h = Held(byID: [:], threads: [:])
        for f in folders where f.accountID == account { for m in (try? store.messages(inFolder: f.id)) ?? [] { h.byID[m.id] = m; h.threads[m.messageID] = m.threadID } }
        held[account] = h; return h
    }
    mutating func add(_ account: String, _ ms: [MailMessage]) {
        guard var h = held[account] else { return }
        for m in ms { h.byID[m.id] = m; h.threads[m.messageID] = m.threadID }
        held[account] = h
    }
}
