import SwiftUI
import MailCompanionCore

/// Filing memory: mails the quiet filing already tried this session (a refusing server never makes a loop),
/// and the rule that the current Undo step made. (An extension cannot hold stored values.)
@MainActor private enum FilingMemory {
    static var tried = Set<String>()
    static var undo: (step: UUID, ruleID: String)?
}

extension AppModel {
    private var ownAddresses: [String] { accounts.flatMap { [$0.address, $0.username] } }

    /// The newest mail of the open conversation that is not from the user: its sender is who a rule is made for.
    var filingSource: MailMessage? {
        guard let c = selectedConversation else { return nil }
        let own = ownAddresses.map { $0.lowercased() }
        return c.messages.last { !own.contains($0.from.address.lowercased()) }
    }

    /// True when the open mail's sender can get a filing rule (not yourself, no rule for them yet).
    var canFileSenderAlways: Bool {
        guard let m = filingSource else { return false }
        let a = m.from.address.lowercased()
        guard !a.isEmpty, FilingRules.refusal(of: a, own: ownAddresses) == nil else { return false }
        return !FilingRules.hasRule(for: a, in: settings.filingRules)
    }

    /// The key "Always file this sender": opens the box that asks for the folder.
    func startFilingRule() {
        guard !settings.safeMode, canFileSenderAlways else { return }
        sheet = .fileAlways
    }

    /// Makes the rule and files that sender's mail that is in an Inbox right now.
    func makeFilingRule(for mail: MailMessage, in folder: MailFolder, wholeDomain: Bool) {
        let address = mail.from.address.lowercased()
        let sender = wholeDomain ? "@" + (address.split(separator: "@").last.map(String.init) ?? "") : address
        let label = wholeDomain ? "everyone at " + sender.dropFirst() : mail.from.display
        makeRule(sender: sender, label: label, folder: folder)
    }

    /// ⇧M, "Subject has the words": mail from anyone whose subject has these words goes to the folder.
    func makeSubjectRule(words: String, in folder: MailFolder) {
        let w = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard FilingRules.subjectRefusal(w) == nil else { return }
        makeRule(sender: "", subject: w, label: "", folder: folder)
    }

    /// The button "Always file <sender> here" on the Undo bar.
    func acceptRuleOffer() {
        guard let o = ruleOffer, !settings.safeMode, let f = folders.first(where: { $0.id == o.folderID }) else { ruleOffer = nil; return }
        ruleOffer = nil
        makeRule(sender: o.sender, label: o.senderName, folder: f, keepStep: true)
    }

    /// `keepStep` (the offer on the Undo bar): the user's own move stays the thing Undo takes back — together with the rule.
    private func makeRule(sender: String, subject: String? = nil, label: String, folder: MailFolder, keepStep: Bool = false) {
        guard !settings.safeMode, FilingRules.refusal(of: sender, own: ownAddresses) == nil, FilingRules.isFilable(folder) else { return }
        if sender.isEmpty, FilingRules.subjectRefusal(subject ?? "") != nil { return }
        let rule = FilingRule(sender: sender, subjectContains: subject, folderID: folder.id)
        settings.filingRules = FilingRules.adding(rule, to: settings.filingRules)
        let line = sender.isEmpty ? "Rule made: mail with “\(subject ?? "")” in the subject goes to \(folder.name)"
                                  : "Rule made: mail from \(label) goes to \(folder.name)"
        let plan = FilingRules.plan(inbox: inboxMail(), rules: [rule], folders: folders, blocked: settings.blockedSenders, own: ownAddresses)
        var filed = 0
        let before = undoStep
        let keptAlso = undoAlso
        var steps: [UndoableStep] = []
        for entry in plan {
            for group in Dictionary(grouping: entry.mails, by: \.folderID).values.sorted(by: { $0[0].folderID < $1[0].folderID }) {
                let was = undoStep?.id
                move(group, to: entry.folder, quiet: keepStep)
                if let s = undoStep, s.id != was { steps.append(s) }
                filed += group.count
            }
        }
        // 0.21: Undo brings back the mails of every group, not only the first.
        if !keepStep, steps.count > 1 { undoAlso = steps.dropLast().map { $0 } }
        if keepStep { undoAlso = keptAlso }
        if filed > 0, var step = undoStep, step.id != before?.id {
            step.words = line + " · \(filed) filed · Undo removes the rule and moves them back"
            undoStep = step; FilingMemory.undo = (step.id, rule.id)
        }
        if keepStep, var step = undoStep, step.id == before?.id {
            step.words = line + " · Undo moves your mail back and removes the rule"
            undoStep = step; FilingMemory.undo = (step.id, rule.id)
        }
        tell(filed > 0 && keepStep ? line + " · \(filed) more filed" : line, .success)
    }

    /// After every check for mail, right after blocking: mail that fits a rule leaves the Inbox for its folder, quietly.
    /// Returns the quiet line for the status ("3 filed to Receipts"), or nil when nothing was filed.
    func applyFiling() async -> String? {
        guard !settings.safeMode, !settings.filingRules.isEmpty else { return nil }
        let inbox = inboxMail()
        let others = otherSourceMail()
        func args(_ texts: [String: String]) -> [(folder: MailFolder, mails: [MailMessage])] {
            FilingRules.plan(inbox: inbox, rules: settings.filingRules, folders: folders, blocked: settings.blockedSenders,
                             own: ownAddresses, skip: FilingMemory.tried, texts: texts, others: others)
        }
        // 0.9: "Mail text" lines need the mail's text — known ones from the device, then at most 40 fetched per check, newest first.
        var texts: [String: String] = [:]
        var want = FilingRules.wantText(inbox: inbox, rules: settings.filingRules, folders: folders, blocked: settings.blockedSenders,
                                        own: ownAddresses, skip: FilingMemory.tried, others: others)
        if !want.isEmpty {
            for m in want { if let b = bodies[m.id] ?? (try? store.body(for: m.id)) { texts[m.id] = b.text } }
            want = want.filter { texts[$0.id] == nil }.sorted { $0.date > $1.date }
            for m in want.prefix(40) {
                guard let t = transport(for: m.accountID), let b = try? await t.body(of: m) else { continue }
                try? store.save(body: b, for: m.id); texts[m.id] = b.text
            }
        }
        let plan = args(texts)
        guard !plan.isEmpty else { return nil }
        for entry in plan {
            entry.mails.forEach { FilingMemory.tried.insert($0.id) }
            for group in Dictionary(grouping: entry.mails, by: \.folderID).values {
                move(group, to: entry.folder, quiet: true)
            }
        }
        return FilingRules.line(for: plan)
    }

    /// 0.9: a rule made or changed in the rule editor; mail in the Inboxes that fits is filed on the next check (run right away).
    func saveFilingRules(_ rules: [FilingRule]) {
        settings.filingRules = rules
        Task { if let l = await applyFiling() { tell(l, .success) } }
    }

    /// Called by `undo()` for the step being undone: when that step made a filing rule, the rule goes away too.
    func filingUndone(step: UUID) {
        if let u = FilingMemory.undo, u.step == step {
            settings.filingRules.removeAll { $0.id == u.ruleID }
            FilingMemory.undo = nil
            tell("Rule removed.")
        }
        if ruleOffer?.step == step { ruleOffer = nil }
    }

    /// Called by `move` each time mails are moved: decides whether the Undo bar offers "Always file <sender> here".
    func noteMoveForRuleOffer(_ messages: [MailMessage], from: MailFolder, to: MailFolder) {
        ruleOffer = nil
        guard let step = undoStep, from.role == .inbox, to.role == .other,
              let first = messages.first, !settings.safeMode else { return }
        let sender = first.from.address.lowercased()
        guard !sender.isEmpty, messages.allSatisfy({ $0.from.address.lowercased() == sender }),
              FilingRules.refusal(of: sender, own: ownAddresses) == nil,
              !FilingRules.hasRule(for: sender, in: settings.filingRules) else { return }
        ruleOffer = RuleOffer(step: step.id, sender: sender, senderName: first.from.display, folderID: to.id)
    }

    /// 0.17: the newest mails (at most 200 per folder) of the folders that rules look in instead of the Inbox.
    private func otherSourceMail() -> [MailMessage] {
        let ids = Set(settings.filingRules.compactMap(\.fromFolderID))
        return folders.filter { ids.contains($0.id) && FilingRules.isFilable($0) }
            .flatMap { Array(((try? store.messages(inFolder: $0.id)) ?? []).prefix(FilingRules.perFolderLimit)) }
    }

    /// 0.17 rule preview: the mails a rule would look at — the Inbox of the account of its folder, or the newest of its "Look in" folder.
    func previewSourceMail(accountID: String, lookIn: MailFolder?) -> [MailMessage] {
        if let f = lookIn { return Array(((try? store.messages(inFolder: f.id)) ?? []).prefix(FilingRules.perFolderLimit)) }
        return folders.filter { $0.role == .inbox && $0.accountID == accountID }
            .flatMap { Array(((try? store.messages(inFolder: $0.id)) ?? []).prefix(3000)) }
    }

    /// 0.17 "Where this sender's mail went before": up to 3 folder ids among `candidates`, from the mail the app already holds.
    func foldersWhereSenderWent(_ sender: Person, among candidates: [MailFolder]) -> [String] {
        var mails = (try? store.messages(fromAddress: sender.address)) ?? []
        if let at = sender.address.lastIndex(of: "@") {
            let d = sender.address[sender.address.index(after: at)...].lowercased()
            if !BlockRules.sharedProviders.contains(String(d)) {
                mails += (try? store.search({ var q = SearchQuery(); q.from = "@" + d; return q }(), limit: 500)) ?? []
            }
        }
        return FolderSuggestionRules.suggest(for: sender, in: mails, folders: candidates).map(\.id)
    }

    private func inboxMail() -> [MailMessage] {
        folders.filter { $0.role == .inbox }.flatMap { (try? store.messages(inFolder: $0.id)) ?? [] }
    }
}
