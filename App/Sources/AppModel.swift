import SwiftUI
import MailCompanionCore

/// The one place where things happen. Screens show what is here and call `perform`; they keep no mail of their own.
/// Lanes add behaviour in their OWN files with `extension AppModel`; new stored values are added here, on main only.
@MainActor @Observable
final class AppModel {
    enum Sheet: Identifiable, Hashable {
        case move, goToFolder, commandBox, keys, statistics
        case addToCalendar     // the "Add to calendar" page (0.7)
        case snooze, remind, waiting, files   // 0.17
        case fileAlways        // the Move box asking "where should this sender's mail always go?" (filing lane)
        var id: Self { self }
    }

    // What the user tailored (settings lane: SettingsStore loads and saves it).
    var settings = AppSettings() { didSet { if settings != oldValue { settingsChanged?(settings) } } }
    var settingsChanged: ((AppSettings) -> Void)?

    // Where the mail comes from.
    var store: MailStoring
    var isDemo: Bool
    /// The engine lane replaces this with one that makes an IMAPTransport.
    var makeTransport: (MailAccount, MailStoring) -> MailTransport = { DemoTransport(store: $1, account: $0) }
    private var transports: [String: MailTransport] = [:]

    // What is on screen.
    var accounts: [MailAccount] = []
    var folders: [MailFolder] = []
    var selectedFolderID: String?
    var conversations: [Conversation] = []            // of the selected folder (or the search), newest first
    var selectedConversationID: String?
    /// Message id → text, filled as conversations open. Not watched by the screens (a text fetched ahead must not redraw
    /// the conversation on screen): `bodyStamp` changes when a text of the OPEN conversation arrives.
    @ObservationIgnored var bodies: [String: MailBody] = [:]
    var bodyStamp = 0
    var sheet: Sheet?
    var drafts: [OutgoingMail] = []                   // open Write windows (compose lane)
    var searchText = "" { didSet { if searchText != oldValue { stopServerSearch(forget: true); reload() } } }
    var searchFilters = SearchQuery() { didSet { if searchFilters != oldValue { stopServerSearch(forget: true); reload() } } }
    var serverHits: [MailMessage] = []                // 0.16 "Search the server too": what the server found for this search
    var serverSearchLine: String?                     // "Searching the server… 12 of 165 folders · 7 found" while it runs; the ending words after
    var serverSearchBusy = false
    var serverSearchTask: Task<Void, Never>?                 // from / date / attachment / folder buttons
    var searchFocused = false
    var personFilter: Person?                         // "Everything with this person"
    var undoStep: UndoableStep?
    var darkMail: Set<String> = []                    // 0.18.2: conversation ids whose designed mail is shown dark (the default is a light page)
    var picturesAllowed: Set<String> = []             // conversation ids whose remote pictures may load
    var calendarStartHint: Date?                      // 0.17: a tapped date in a mail: "Add to calendar" starts there
    var status = ""                                   // "Up to date · checked 14:02", or what went wrong, in plain words
    var isSyncing = false
    var checkFinished: Date?                          // when the last check for mail ended (the button shows "Checked")
    var waitingCounts: [String: Int] = [:]            // Inbox folder id → mails not read yet
    @ObservationIgnored var pendingSync: (ids: Set<String>?, list: Bool)?   // asked for while a check ran: runs right after
    var wantsSettings = false
    var goingThrough = false                          // "Go through": one conversation at a time (go-through lane)
    var blockUndo: (step: UUID, entry: String)?       // Undo of "Block sender" also takes the block away
    var readTask: Task<Void, Never>?
    var goThroughDone = 0                             // how many were handled in this round
    var pendingSends: [OutgoingMail] = []             // waiting out the Undo-send seconds (compose lane)
    // New in 0.3
    /// After a move out of an Inbox: the Undo bar offers "Always file <sender> here" (filing lane sets and clears it).
    struct RuleOffer: Hashable { var step: UUID; var sender: String; var senderName: String; var folderID: String }
    var ruleOffer: RuleOffer?
    var sentenceTyped: String?                        // the sentence as typed, while its filters are in use (sentence lane)
    var sentenceLine: String?                         // "Understood: from Harbour office · March to May 2026 · words: invoice"
    var sentenceBusy = false                          // the Mac is reading the sentence
    var lastFolderCheck: [String: Date] = [:]         // account id → when its folder list was last read from the server
    var firstLoadRetry: Task<Void, Never>?
    var settingsTab = "accounts"                     // the Settings tab on show; set before opening Settings to land on a page
    var firstLoadTries = 0                            // how often a first load was tried again by itself
    // New in 0.6: the menu bar (what AMS Mail Menu did)
    var menuMail: [MailMessage] = []                  // the newest Inbox mails of every account, for the menu bar list
    var syncProblem: String?                          // what went wrong in the last check, in plain words; nil = all well
    @ObservationIgnored var openMainWindowAction: (() -> Void)?   // set by the main window: opens a new one when none is left
    // New in 0.8
    /// Conversations chosen together (⌘-click, ⇧-click, ⌘A). Empty or one = the usual single open mail.
    var chosenIDs: Set<String> = []
    /// The other moves of one Archive of several chosen mails (one per account and folder): Undo takes them back too.
    var undoAlso: [UndoableStep] = []
    // New in 0.10
    var trashAsk: Conversation?                       // a long swipe to the left asks before the Trash
    var wantsAddAccount = false                       // 0.21: the iPhone/iPad "Add account" sheet is asked for

    init(demo: Bool) {
        isDemo = demo
        store = demo ? Demo.store() : MemoryStore()
        if demo { accounts = [Demo.icloud, Demo.gmail] }
        reloadFolders()
        selectedFolderID = folders.first { $0.role == .inbox }?.id
        reload()
    }

    // MARK: Reading

    var selectedFolder: MailFolder? { folders.first { $0.id == selectedFolderID } }
    var showsAllInboxes: Bool { selectedFolderID == ListRules.allInboxesID }
    /// The folders whose mails are on show: the one folder, or every Inbox for "All Inboxes".
    var shownFolderIDs: Set<String> { showsAllInboxes ? Set(inboxFolderIDs) : Set([selectedFolderID].compactMap { $0 }) }
    var inboxFolderIDs: [String] { accounts.compactMap { folder(.inbox, account: $0.id)?.id } }
    /// The conversations chosen together, in list order (only when two or more).
    var chosenConversations: [Conversation] { chosenIDs.count > 1 ? conversations.filter { chosenIDs.contains($0.id) } : [] }
    var choosingSeveral: Bool { chosenIDs.count > 1 }
    /// The name for "Search in: This folder" and the search field's grey words.
    var shownFolderName: String? { showsAllInboxes ? "All Inboxes" : selectedFolder.map { $0.role == .inbox ? (account($0.accountID)?.name ?? "Inbox") + " Inbox" : $0.name } }
    /// 0.14 "Unread only" (Mac): the list as shown — mail already read is left out, except the open and the chosen ones.
    /// Walking with the arrow keys, "next" after Archive and Go through use this list too.
    var shownConversations: [Conversation] {
        guard settings.unreadOnly else { return conversations }
        return conversations.filter { $0.hasUnread || $0.id == selectedConversationID || chosenIDs.contains($0.id) }
    }
    var selectedConversation: Conversation? { conversations.first { $0.id == selectedConversationID } }
    func account(_ id: String) -> MailAccount? { accounts.first { $0.id == id } }
    func folder(_ role: FolderRole, account: String) -> MailFolder? { folders.first { $0.accountID == account && $0.role == role } }
    func transport(for accountID: String) -> MailTransport? {
        if let t = transports[accountID] { return t }
        guard let a = account(accountID) else { return nil }
        let t = makeTransport(a, store); transports[accountID] = t; return t
    }
    var isSearching: Bool { !searchText.trimmingCharacters(in: .whitespaces).isEmpty || !searchFilters.isEmpty || personFilter != nil }

    /// Only replaced when it really changed: every screen that shows folders redraws on a change (1,089 folders on his Mac).
    func reloadFolders() { let f = (try? store.folders()) ?? []; if f != folders { folders = f } }

    /// Rebuilds the list from the device copy: the folder's conversations, or the search's.
    func reload() {
        let messages: [MailMessage]
        if let p = personFilter { messages = (try? store.messages(fromAddress: p.address)) ?? [] }
        else if isSearching {
            var q = SearchQuery.parse(searchText)
            q.from = q.from ?? searchFilters.from; q.after = q.after ?? searchFilters.after; q.before = q.before ?? searchFilters.before
            q.hasAttachment = q.hasAttachment || searchFilters.hasAttachment; q.folderID = q.folderID ?? searchFilters.folderID
            q.accountID = q.accountID ?? searchFilters.accountID
            q.field = settings.searchField
            var found = (try? store.search(q, limit: settings.searchPlace == .thisFolder && q.folderID == nil ? 2000 : 500)) ?? []
            // "Search in: This folder" (0.8): the folder on show, or both inboxes for All Inboxes.
            if settings.searchPlace == .thisFolder && q.folderID == nil { let here = shownFolderIDs; found = Array(found.filter { here.contains($0.folderID) }.prefix(500)) }
            let have = Set(found.map(\.id))
            messages = (found + serverHits.filter { !have.contains($0.id) && (!q.hasAttachment || $0.hasAttachment) && (q.folderID == nil || $0.folderID == q.folderID) }).sorted { $0.date == $1.date ? $0.id < $1.id : $0.date > $1.date }
        } else if showsAllInboxes {
            messages = ListRules.merged(inboxFolderIDs.map { (try? store.messages(inFolder: $0)) ?? [] })
        } else { messages = selectedFolderID.flatMap { try? store.messages(inFolder: $0) } ?? [] }
        var seen = Set<String>(); var list: [Conversation] = []
        for m in messages where seen.insert(m.threadID).inserted {
            // In a folder the row counts the whole conversation, wherever its mails are filed.
            list.append((try? store.conversation(threadID: m.threadID)) ?? Conversation(id: m.threadID, messages: [m]))
        }
        list = ListRules.sorted(list, by: settings.listSort)
        if !isSearching { list = SnoozeRules.hiding(list, snoozed: settings.snoozed, now: Date()) }   // 0.17: asleep until their time
        if list != conversations { conversations = list }
        let stillThere = chosenIDs.filter { id in list.contains { $0.id == id } }
        if stillThere != chosenIDs { chosenIDs = stillThere.count > 1 ? stillThere : [] }
        var waiting: [String: Int] = waitingCounts
        if !isSearching || waitingCounts.isEmpty { waiting = [:]; for f in folders where f.role == .inbox { waiting[f.id] = ((try? store.messages(inFolder: f.id)) ?? []).filter { !$0.isRead }.count } }
        if waiting != waitingCounts { waitingCounts = waiting }
        var inboxMail: [MailMessage] = []
        for f in folders where f.role == .inbox { inboxMail += (try? store.messages(inFolder: f.id)) ?? [] }
        let menu = MenuBarRules.newest(inboxMail, limit: settings.menuListSize)
        if menu != menuMail { menuMail = menu }
        if selectedConversationID == nil || !list.contains(where: { $0.id == selectedConversationID }) { selectedConversationID = list.first?.id }
        loadBodies()
        // The top of the list is fetched ahead, quietly.
        if !isDemo { BodyLoader.shared.want(list.prefix(15).flatMap(\.messages), first: false, model: self) }
    }

    func select(folderID: String) {
        personFilter = nil; searchFilters = SearchQuery(); sentenceTyped = nil; sentenceLine = nil; sentenceBusy = false; searchText = ""; chosenIDs = []
        selectedFolderID = folderID
        if folderID == ListRules.allInboxesID { reload(); let ids = inboxFolderIDs; Task { await sync(folderIDs: ids) }; return }
        settings.noteUse(of: folderID); reload(); Task { await sync(folderIDs: [folderID]) }
    }
    func select(conversationID: String) {
        chosenIDs = []
        selectedConversationID = conversationID; loadBodies()
        // Marked as read once it has been on screen for a moment — walking past with the arrows leaves a mail waiting.
        readTask?.cancel()
        readTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(900))
            guard !Task.isCancelled, let self, self.selectedConversationID == conversationID else { return }
            self.markSelectedRead()
        }
    }

    func loadBodies() {
        guard let c = selectedConversation else { return }
        // The open conversation first; then the next few in the list, so the down arrow finds them ready.
        BodyLoader.shared.want(c.messages, first: true, model: self)
        let list = shownConversations
        if let i = list.firstIndex(where: { $0.id == c.id }) {
            let near = list[(i + 1)..<min(i + 4, list.count)] + list[max(i - 1, 0)..<i]
            BodyLoader.shared.want(near.flatMap(\.messages), first: false, model: self)
        }
    }

    /// The mails of the open conversation that sit in the folder being looked at (those are what Move and Archive act on).
    var actionMessages: [MailMessage] {
        if choosingSeveral { return chosenConversations.flatMap(messagesHere) }
        guard let c = selectedConversation else { return [] }
        return messagesHere(c)
    }
    func messagesHere(_ c: Conversation) -> [MailMessage] {
        let shown = shownFolderIDs
        let here = c.messages.filter { shown.contains($0.folderID) }
        return here.isEmpty ? Array(c.messages.suffix(1)) : here
    }

    // MARK: Doing

    func perform(_ action: MailAction) {
        switch action {
        case .move:
            if Set(actionMessages.map(\.accountID)).count > 1 { status = "Move works on one account at a time — Archive works on both"; return }
            if !actionMessages.isEmpty { sheet = .move }
        case .goToFolder: sheet = .goToFolder
        case .commandBox: sheet = .commandBox
        case .showKeys: sheet = .keys
        case .putAway: fileAway(to: .archive, words: "Archived")
        case .trash: fileAway(to: .trash, words: "Moved to Trash")
        case .paragonTask: if let m = selectedConversation?.newest { openURL(ParagonLink.captureLink(for: m)); status = "Task sent to PARAGON's Inbox" }
        case .star: setStar()
        case .markUnread: setRead(false)
        case .search: searchFocused = true
        case .nextConversation: step(1)
        case .previousConversation: step(-1)
        case .openConversation: if let id = selectedConversationID { select(conversationID: id) }
        case .back: if sheet != nil { sheet = nil } else if goingThrough { toggleGoThrough() } else if isSearching { searchText = ""; searchFilters = SearchQuery(); personFilter = nil; reload() }
        case .undo: undo()
        case .toggleFolders: settings.foldersHidden.toggle()
        case .checkNow: firstLoadTries = 0; Task { await sync(listFolders: true) }   // a check already running: this one follows it
        case .loadPictures: if let id = selectedConversationID { picturesAllowed.insert(id) }
        case .everythingWithPerson: if let p = selectedConversation?.newest?.from { personFilter = p; reload() }
        case .settings: wantsSettings = true
        case .reply, .replyAll, .forward, .newMail: startWriting(action)
        case .goThrough: toggleGoThrough()
        case .blockSender: blockSender()
        case .unsubscribe: unsubscribe()
        case .statistics: sheet = .statistics
        case .fileSenderAlways: startFilingRule()
        case .switchAccount: if canPerform(.switchAccount) { switchAccount() }
        case .firstInbox: if canPerform(.firstInbox) { showInbox(number: 1) }
        case .secondInbox: if canPerform(.secondInbox) { showInbox(number: 2) }
        case .addToCalendar: if selectedConversation != nil { sheet = .addToCalendar }
        case .readingView: settings.readingView.toggle()
        case .snooze: if canPerform(.snooze) { sheet = .snooze }
        case .remindIfNoReply: if canPerform(.remindIfNoReply) { sheet = .remind }
        case .waitingList: sheet = .waiting
        case .filesList: sheet = .files
        }
    }

    /// True when the action makes sense right now — buttons and the Command-K box grey out the rest.
    func canPerform(_ action: MailAction) -> Bool {
        switch action {
        case .move, .putAway, .trash, .paragonTask, .addToCalendar, .star, .markUnread, .reply, .replyAll, .forward, .loadPictures, .everythingWithPerson:
            // Several chosen (0.8): only what makes sense for all of them at once.
            if choosingSeveral, ![.move, .putAway, .trash, .star, .markUnread].contains(action) { return false }
            if settings.safeMode, [.move, .putAway, .trash, .star, .markUnread, .reply, .replyAll, .forward].contains(action) { return false }
            return selectedConversation != nil
        case .newMail: return !settings.safeMode && !accounts.isEmpty
        case .snooze: return !choosingSeveral && selectedConversation != nil && !isSearching
        case .remindIfNoReply: return !choosingSeveral && !settings.safeMode && selectedConversation != nil && iWroteLast
        case .undo: return undoStep != nil
        case .blockSender: return !choosingSeveral && !settings.safeMode && selectedConversation != nil && canBlockSender
        case .unsubscribe: return !choosingSeveral && !settings.safeMode && canUnsubscribe
        // Not under an open box (Move, Do anything …) and not during Go through: the list must not change underneath.
        case .switchAccount: return sheet == nil && !goingThrough && inboxFolders.count >= 2
        case .firstInbox: return sheet == nil && !goingThrough && inboxFolders.count >= 1
        case .secondInbox: return sheet == nil && !goingThrough && inboxFolders.count >= 2
        case .goThrough: return goingThrough || !conversations.isEmpty
        case .fileSenderAlways: return !choosingSeveral && !settings.safeMode && selectedConversation != nil && canFileSenderAlways
        default: return true
        }
    }

    /// A swipe or right-click on one row (0.8): that conversation, not the open one, without marking it read.
    func act(_ action: MailAction, on c: Conversation) {
        chosenIDs = []; readTask?.cancel()
        selectedConversationID = c.id
        perform(action)
    }

    #if os(macOS)
    var openURL: (URL) -> Void = { NSWorkspace.shared.open($0) }
    #else
    var openURL: (URL) -> Void = { UIApplication.shared.open($0) }
    #endif

    private func step(_ by: Int) {
        let list = shownConversations
        guard let i = list.firstIndex(where: { $0.id == selectedConversationID }) else { selectedConversationID = list.first?.id; return }
        let j = min(max(i + by, 0), list.count - 1)
        select(conversationID: list[j].id)
    }

    private func fileAway(to role: FolderRole, words: String) {
        // Several chosen may sit in both accounts: one move per account and folder, one Undo for all of them.
        let groups = ListRules.moveGroups(actionMessages)
        var steps: [UndoableStep] = []
        for g in groups {
            guard let first = g.first, let target = folder(role, account: first.accountID) else { continue }
            move(g, to: target, words: words)
            if let s = undoStep { steps.append(s) }
        }
        if steps.count > 1, var last = undoStep {
            let n = chosenIDs.count > 1 ? chosenIDs.count : steps.flatMap(\.messages).count
            last.words = "\(words) \(n) mail\(n == 1 ? "" : "s")"; undoStep = last
            undoAlso = steps.dropLast().map { $0 }
        }
        chosenIDs = []
    }

    /// Moves mails (Move box, drag and drop, Archive, Trash). Nothing is ever deleted for real. Undo for some seconds.
    /// `quiet` = a move the app makes by itself (blocking, filing): no Undo bar, no offer, the open mail stays the open mail.
    func move(_ messages: [MailMessage], to target: MailFolder, words: String? = nil, quiet: Bool = false, keepSelection: Bool = false) {
        guard !settings.safeMode, let first = messages.first, first.accountID == target.accountID, first.folderID != target.id,
              let from = folders.first(where: { $0.id == first.folderID }), let t = transport(for: first.accountID) else { return }
        let shownNow = shownConversations
        let next = shownNow.firstIndex(where: { $0.id == selectedConversationID }).flatMap { i in shownNow.indices.contains(i + 1) ? shownNow[i + 1].id : (i > 0 ? shownNow[i - 1].id : nil) }
        if !quiet {
            undoAlso = []
            settings.noteUse(of: target.id)
            undoStep = UndoableStep(kind: .moved(from: from, to: target), messages: messages, words: words ?? "Moved to \(target.name)",
                                    until: Date().addingTimeInterval(TimeInterval(settings.undoSeconds)))
            noteMoveForRuleOffer(messages, from: from, to: target)
        }
        // The device copy changes at once, so the list never waits for the server.
        let known = messages
        let topBefore = (try? store.highestUID(inFolder: target.id)) ?? 0
        Task { [weak self] in
            guard let self else { return }
            do {
                try await DemoTransport(store: self.store, account: self.account(first.accountID)!).move(known, to: target)
                if !quiet && !keepSelection { self.selectedConversationID = next }
                self.reload()
                if !self.isDemo { try await t.move(known, to: target); await self.sync(folderIDs: [from.id, target.id]) }
            } catch {
                // The server said no: the copy on this Mac goes back to exactly how it was (the same mails under their own
                // numbers), so a mail that is still in its folder on the server never disappears from the list here.
                let ids = Set(known.map(\.messageID))
                let strays = ((try? self.store.messages(inFolder: target.id)) ?? []).filter { ids.contains($0.messageID) && $0.uid > topBefore }
                try? self.store.remove(messageIDs: strays.map(\.id)); try? self.store.save(messages: known)
                if !quiet { self.undoStep = nil; self.ruleOffer = nil }
                self.reload()
                self.status = "Could not move the mail: \(error.localizedDescription)"; await self.sync(folderIDs: [from.id, target.id])
            }
        }
    }

    func undo() {
        guard let step = undoStep else { return }
        if undoHandlesSend() { return }
        undoStep = nil
        let alsoSteps = undoAlso; undoAlso = []
        for s in alsoSteps { undoMove(s) }
        if let b = blockUndo, b.step == step.id { settings.blockedSenders = BlockRules.removing(b.entry, from: settings.blockedSenders); blockUndo = nil }
        filingUndone(step: step.id)
        undoMove(step)
    }

    private func undoMove(_ step: UndoableStep) {
        if case let .moved(from, to) = step.kind {
            let moved = ((try? store.messages(inFolder: to.id)) ?? []).filter { m in step.messages.contains { $0.messageID == m.messageID } }
            guard let first = moved.first, let t = transport(for: first.accountID) else { return }
            Task { [weak self] in
                guard let self else { return }
                try? await DemoTransport(store: self.store, account: self.account(first.accountID)!).move(moved, to: from)
                self.reload()
                if !self.isDemo { try? await t.move(moved, to: from); await self.sync(folderIDs: [from.id, to.id]) }
            }
        }
    }

    private func setStar() {
        guard !settings.safeMode else { return }
        let newest = (choosingSeveral ? chosenConversations : [selectedConversation].compactMap { $0 }).compactMap(\.newest)
        guard let firstMail = newest.first else { return }
        let on = !firstMail.isStarred
        try? store.save(messages: newest.map { var x = $0; x.isStarred = on; return x }); reload()
        for (account, ms) in Dictionary(grouping: newest, by: \.accountID) {
            guard let t = transport(for: account) else { continue }
            Task { try? await t.setStarred(on, ms) }
        }
    }
    private func setRead(_ read: Bool) {
        guard !settings.safeMode else { return }
        setRead(read, conversations: choosingSeveral ? chosenConversations : [selectedConversation].compactMap { $0 })
    }
    /// Read / not read for these conversations (one, the chosen ones, or a swiped row).
    func setRead(_ read: Bool, conversations cs: [Conversation]) {
        guard !settings.safeMode else { return }
        let ms = cs.flatMap { c in read ? c.messages.filter { !$0.isRead } : Array(c.messages.suffix(1)) }
        guard !ms.isEmpty else { return }
        try? store.save(messages: ms.map { var x = $0; x.isRead = read; return x }); reload()
        for (account, group) in Dictionary(grouping: ms, by: \.accountID) {
            guard let t = transport(for: account) else { continue }
            Task { try? await t.setRead(read, group) }
        }
    }
    func markSelectedRead() { if selectedConversation?.hasUnread == true { setRead(true) } }

    /// The compose lane replaces this body (reply text, quoting, the right From account).
    func startWriting(_ action: MailAction) {
        beginWriting(action)
    }

    // MARK: Sync

    /// `listFolders: true` ("Check for mail now") reads the folder list from the server even when it was read a moment ago.
    func sync(folderIDs: [String]? = nil, listFolders force: Bool = false) async {
        if isDemo {   // invented mail: pretend a check takes a moment, so the check note can be seen in pictures
            guard !isSyncing else { return }
            isSyncing = true; try? await Task.sleep(for: .seconds(1.5))
            status = "Up to date · checked " + Date().formatted(date: .omitted, time: .shortened); isSyncing = false
            return
        }
        if isSyncing {
            // Before 0.4 a check asked for while another ran was dropped (pressing C then did nothing). Now it follows.
            let ids = folderIDs.map(Set.init)
            let before = pendingSync
            pendingSync = (ids: before == nil ? ids : (before!.ids == nil || ids == nil ? nil : before!.ids!.union(ids!)), list: force || (before?.list ?? false))
            return
        }
        isSyncing = true
        defer {
            isSyncing = false
            if let next = pendingSync { pendingSync = nil; Task { await self.sync(folderIDs: next.ids.map(Array.init), listFolders: next.list) } }
        }
        var problems: [String] = [], stillLoading: [String] = []
        for a in accounts {
            guard let t = transport(for: a.id) else { continue }
            // Only the accounts the asked-for folders belong to (a click on a Gmail folder never checks iCloud).
            let mine = folderIDs.map { ids in ids.filter { $0.hasPrefix(a.id + "|") } }
            if let mine, mine.isEmpty { continue }
            let first = !folders.contains { $0.accountID == a.id }
            // The folder list is read at most every 10 minutes: with hundreds of folders it is the slow part of a check.
            let list = first || force || (folderIDs == nil && Date().timeIntervalSince(lastFolderCheck[a.id] ?? .distantPast) > 600)
            if first { status = "Loading \(a.name) for the first time…" }
            let wanted = mine ?? [folder(.inbox, account: a.id)?.id, selectedFolderID].compactMap { $0 }.filter { $0.hasPrefix(a.id + "|") }
            do {
                let listed = try await Syncer.sync(account: a, transport: t, store: store, folderIDs: wanted.isEmpty ? nil : wanted, listFolders: list)
                if listed { lastFolderCheck[a.id] = Date() }
                if first { reloadFolders(); reload() }
            } catch {
                // A first load that did not finish is not an error to show: it is tried again by itself.
                if first && !AppModel.isPasswordProblem(error) { stillLoading.append(a.name) }
                else { problems.append("\(a.name): \(error.localizedDescription)") }
            }
        }
        await applyBlocks()
        let filed = await applyFiling()
        reloadFolders(); reload()
        let line = SyncWords.status(problems: problems, stillLoading: stillLoading, tries: firstLoadTries + 1, filed: filed,
                                    time: Date().formatted(date: .omitted, time: .shortened), checkKey: settings.key(for: .checkNow)?.label)
        status = line
        if !problems.isEmpty || !stillLoading.isEmpty { syncProblem = (problems + stillLoading.map { "\($0) is still loading" }).joined(separator: "\n") }
        else if folderIDs == nil { syncProblem = nil }
        if problems.isEmpty && stillLoading.isEmpty && folderIDs == nil { checkFinished = Date() }   // only a whole check that went well
        firstLoadRetry?.cancel(); firstLoadRetry = nil
        if stillLoading.isEmpty { firstLoadTries = 0 }
        else if firstLoadTries < SyncWords.firstLoadTries - 1 {
            firstLoadTries += 1
            firstLoadRetry = Task { [weak self] in
                try? await Task.sleep(for: .seconds(60))
                guard !Task.isCancelled else { return }
                await self?.sync()
            }
        }
    }

    /// A link from a PARAGON task: show that mail.
    func open(url: URL) {
        guard let id = ParagonLink.messageID(from: url) else { return }
        for f in folders { if let m = (try? store.messages(inFolder: f.id))?.first(where: { $0.messageID == id }) {
            personFilter = nil; searchText = ""; selectedFolderID = f.id; reload(); selectedConversationID = m.threadID; loadBodies(); return } }
        status = "That mail is not on this Mac yet — try Search"
    }
}
