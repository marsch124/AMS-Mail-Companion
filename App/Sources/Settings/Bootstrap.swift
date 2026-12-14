import SwiftUI
import MailCompanionCore

/// The start-up, and the switch between invented mail and the user's own.
extension AppModel {
    /// Holds the 5-minute repeat so it runs once.
    @MainActor private enum Loop { static var task: Task<Void, Never>?; static var cloud: SettingsCloud? }

    /// True for pictures and tests (`--demo`): nothing travels to or from iCloud.
    var isDemoOnly: Bool { CommandLine.arguments.contains("--demo") }

    /// 0.10: settings that came from another device through iCloud. Accounts that arrive here leave the invented mail.
    /// 0.21: an account the other device removed (asked first, see `SettingsCloud`) takes its mail copy on this device along.
    func takeSettingsFromCloud(_ s: AppSettings) {
        let wasDemo = isDemo && !isDemoOnly
        let gone = settings.accounts.map(\.id).filter { id in !s.accounts.contains { $0.id == id } }
        settings = s
        if !isDemo, !gone.isEmpty { for id in gone { removeLocalCopy(of: id) }; clearFreeSpaceSoon() }
        if wasDemo, !s.accounts.isEmpty { becomeReal() }
        else if !isDemo { accounts = s.accounts }
        status = "Settings came over from your other device"
    }

    /// Used at launch. `--demo` or no account → invented mail, nothing leaves the Mac. `--demo` also keeps to a scratch
    /// settings file, so pictures never show (or change) the user's real settings.
    static func start() -> AppModel {
        let demoFlag = CommandLine.arguments.contains("--demo")
        let store = SettingsStore(folder: demoFlag ? FileManager.default.temporaryDirectory.appendingPathComponent("AMS Mail Companion demo", isDirectory: true)
                                                   : SettingsStore.localFolder)
        SettingsStore.shared = store
        var pending: [String] = []
        store.onStatus = { pending.append($0) }
        let loaded = store.loadInitial()
        let demo = demoFlag || loaded.accounts.isEmpty
        let model = AppModel(demo: demo)
        model.settings = loaded
        Theme.look = LookRules.look(account: loaded.accounts.first, settings: loaded)
        if !demo {
            model.accounts = loaded.accounts
            model.store = AppModel.openMailStore(model)
            model.reloadFolders(); model.selectedFolderID = model.folders.first { $0.role == .inbox }?.id; model.reload()
            model.useRealMailIfAvailable()
        }
        model.hookSettings(store)
        if !demoFlag { Loop.cloud = SettingsCloud(model: model) }
        if let first = pending.last { model.status = first }
        pending = []
        if !demo { model.startRepeatingSync(firstNow: true) }
        return model
    }

    /// Settings → file (debounced). Other devices' settings come through `SettingsCloud`.
    func hookSettings(_ store: SettingsStore) {
        store.onStatus = { [weak self] in self?.status = $0 }
        settingsChanged = { [weak self] s in
            Theme.look = self?.effectiveLook ?? s.look
            store.settingsDidChange(s)
            Loop.cloud?.localChange(s)
            if let self, !self.isDemo, self.accounts != s.accounts { self.accounts = s.accounts }
        }
    }

    /// The engine lane's hook: it makes the model talk to the real servers.
    func useRealMailIfAvailable() {
        useRealMail()
    }

    /// A first check now, then one every 5 minutes while the app runs.
    func startRepeatingSync(firstNow: Bool) {
        Loop.task?.cancel()
        Loop.task = Task { [weak self] in
            if firstNow { await self?.firstSync() }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(300))
                guard !Task.isCancelled else { return }
                await self?.sync()
            }
        }
    }

    private func firstSync() async {
        await sync()
        if selectedFolderID == nil { selectedFolderID = folders.first { $0.role == .inbox }?.id; reload() }
    }

    /// Leaves invented mail: the accounts of the settings, an empty device copy, a first check.
    /// Needs on main: `makeTransport` must be the engine's, or the sign-in test cannot reach a server.
    func becomeReal() {
        accounts = settings.accounts
        guard isDemo else { Task { await sync() }; return }
        isDemo = false
        store = AppModel.openMailStore(self)
        folders = []; conversations = []; selectedFolderID = nil; selectedConversationID = nil; bodies = [:]; undoStep = nil
        searchText = ""; searchFilters = SearchQuery(); personFilter = nil
        useRealMailIfAvailable()
        startRepeatingSync(firstNow: true)
    }

    /// Back to invented mail (the last account was taken away).
    func becomeDemo() {
        Loop.task?.cancel()
        isDemo = true
        store = Demo.store(); accounts = [Demo.icloud, Demo.gmail]
        conversations = []; selectedConversationID = nil; bodies = [:]; undoStep = nil
        reloadFolders(); selectedFolderID = folders.first { $0.role == .inbox }?.id; reload()
    }

    /// A signed-in account joins the settings (or replaces its earlier self), then mail is fetched.
    func addAccount(_ account: MailAccount) {
        if let i = settings.accounts.firstIndex(where: { $0.id == account.id }) { settings.accounts[i] = account } else { settings.accounts.append(account) }
        if isDemo { becomeReal() } else { accounts = settings.accounts; Task { await sync() } }
    }

    /// Only "Your name" changed: saved without a sign-in and without a new check for mail.
    func saveName(of account: MailAccount) {
        guard let i = settings.accounts.firstIndex(where: { $0.id == account.id }) else { return }
        settings.accounts[i].personName = account.personName
        if !isDemo { accounts = settings.accounts }
    }

    /// Takes an account away (0.21 words): its password from this device and from iCloud Keychain (so the iPhone and iPad
    /// lose it too), the account from the settings (which travel, so it leaves the other devices too), and its mail copy here.
    /// The mail stays on the server.
    func removeAccount(_ id: String) {
        Keychain.deleteEverywhere(accountID: id)
        removeLocalCopy(of: id); clearFreeSpaceSoon()
        settings.accounts.removeAll { $0.id == id }
        if settings.accounts.isEmpty { becomeDemo() }
        else {
            accounts = settings.accounts; reloadFolders()
            if selectedFolder == nil { selectedFolderID = folders.first { $0.role == .inbox }?.id }
            reload()
        }
    }

    /// One account's mail copy on this device: its mails, bodies and folders, its drafts, the fetched files (iPhone), and —
    /// unless `keepSettings` — its snoozes, reminders, favourite and recent folders.
    func removeLocalCopy(of id: String, keepSettings: Bool = false) {
        let own = ((try? store.folders()) ?? []).filter { $0.accountID == id } + folders.filter { $0.accountID == id }
        var threads = Set<String>()
        for f in Set(own.map(\.id)) {
            let list = (try? store.messages(inFolder: f)) ?? []
            threads.formUnion(list.map(\.threadID))
            try? store.remove(messageIDs: list.map(\.id))
        }
        try? store.save(folders: [], account: id)
        if !keepSettings {
            // 0.21 review: a snoozed or reminded conversation that still has mail of another account keeps its snooze / reminder.
            let marked = threads.intersection(settings.snoozed.map(\.threadKey) + settings.reminders.map(\.threadKey))
            let stillUsed = Set(marked.filter { ((try? store.conversation(threadID: $0)) ?? nil) != nil })
            settings = LocalCopyRules.settings(settings, without: id, threadKeys: threads, stillUsed: stillUsed)
        }
        dropPendingFlags(account: id)   // 0.21 review: its read / star changes not yet on the server go too
        if drafts.contains(where: { $0.accountID == id }) { drafts.removeAll { $0.accountID == id }; writeDraftsNow() }
        MailCopyProtection.removeFileCache()
    }

    /// "Sign out everywhere" with "Also remove the mail copy on this device": every account's copy, the drafts, the
    /// fetched files and the sender pictures on this device. Accounts and settings stay; the mail stays on the servers.
    func removeAllLocalCopies() {
        for a in settings.accounts { removeLocalCopy(of: a.id, keepSettings: true) }
        clearFreeSpaceSoon()
        drafts = []; writeDraftsNow()
        dropPendingFlags(account: nil)
        let dir = SettingsStore.localFolder
        for name in LocalCopyRules.mailFiles(in: (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []) {
            try? FileManager.default.removeItem(at: dir.appendingPathComponent(name))
        }
        MailCopyProtection.removeFileCache()
        MailCopyProtection.removePictures()
        conversations = []; bodies = [:]; selectedConversationID = nil
        reloadFolders(); reload()
    }

    /// The removed mail's old text is cleared from the file's free space and journal, off the main thread.
    func clearFreeSpaceSoon() {
        guard let st = store as? SQLiteStore else { return }
        Task.detached(priority: .utility) { st.clearFreeSpace() }
    }
}

extension AppModel {
    /// The copy of the mail on this Mac: Application Support/AMS Mail Companion/mail.sqlite.
    /// If the file cannot be opened it is left untouched; the app then keeps the mail in memory for this run and says so.
    static func openMailStore(_ model: AppModel) -> MailStoring {
        let path = SettingsStore.localFolder.appendingPathComponent("mail.sqlite").path
        do { return try SQLiteStore(path: path) }
        catch { model.tell("Could not open the mail copy on this Mac — it is left untouched. Mail is loaded fresh for now.", .problem); return MemoryStore() }
    }
}
