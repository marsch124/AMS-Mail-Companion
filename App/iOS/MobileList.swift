import SwiftUI
import MailCompanionCore

/// The folders: All Inboxes, each Inbox, Favourites, Recently used — and any folder by typing letters of its name.
struct MobileFolders: View {
    @Environment(AppModel.self) private var model
    @Binding var showSettings: Bool
    @State private var typed = ""

    private var selection: Binding<String?> {
        Binding(get: { model.selectedFolderID }, set: { if let id = $0, id != model.selectedFolderID { model.select(folderID: id) } })
    }
    private func folders(_ ids: [String]) -> [MailFolder] { ids.compactMap { id in model.folders.first { $0.id == id } } }

    var body: some View {
        List(selection: selection) {
            if typed.trimmingCharacters(in: .whitespaces).isEmpty {
                Section {
                    if model.accounts.count > 1 {
                        Label("All Inboxes", systemImage: "tray.2").tag(ListRules.allInboxesID).badge(notRead(model.waitingCounts.values.reduce(0, +)))
                            .accessibilityIdentifier("folder-all-inboxes")
                    }
                    ForEach(model.inboxFolderIDs, id: \.self) { id in
                        Label(model.account(String(id.split(separator: "|").first ?? ""))?.name ?? "Inbox", systemImage: "tray")
                            .tag(id).badge(notRead(model.waitingCounts[id] ?? 0))
                    }
                }
                let favs = folders(model.settings.favouriteFolderIDs)
                if !favs.isEmpty { Section("Favourites") { ForEach(favs) { row($0) } } }
                let recent = folders(Array(model.settings.recentFolderIDs.prefix(6))).filter { f in !favs.contains(f) }
                if !recent.isEmpty { Section("Recently used") { ForEach(recent) { row($0) } } }
            } else {
                Section("Folders") {
                    ForEach(FolderMatcher.hits(for: typed, in: model.folders, recent: model.settings.recentFolderIDs).prefix(30)) { h in row(h.folder) }
                }
            }
        }
        .searchable(text: $typed, placement: .sidebar, prompt: "Find a folder")
        .refreshable { await model.sync(listFolders: false) }
        .overlay(alignment: .top) { MobileStatusBar() }
        .navigationTitle("Folders")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showSettings = true } label: { Label("Settings", systemImage: "gearshape") }.accessibilityIdentifier("settings")
            }
        }
    }

    private func row(_ f: MailFolder) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "folder").foregroundStyle(Theme.folders)
            Text(f.name)
            if model.accounts.count > 1, let a = model.account(f.accountID) { AccountTag(account: a) }
        }.tag(f.id)
    }
    /// 0.21: a figure next to its name — "2 not read", never a bare number.
    private func notRead(_ n: Int) -> Text? { n > 0 ? Text("\(n) not read") : nil }
}

/// The mail list: newest first, plain search above, the four swipes, pull down to check for mail.
struct MobileList: View {
    @Environment(AppModel.self) private var model
    @Binding var openID: String?
    /// 0.21: the four swipes are explained once, on this device only; "Got it" hides the line for good.
    @AppStorage("swipeHintSeen") private var swipeHintSeen = false

    var body: some View {
        @Bindable var m = model
        let _ = model.bodyStamp
        List(selection: Binding(get: { openID }, set: { id in openID = id; if let id { model.select(conversationID: id) } })) {
            ForEach(model.conversations) { c in
                MobileRow(c: c).tag(c.id).mailSwipes(c)
            }
        }
        .listStyle(.plain)
        .accessibilityIdentifier("conversation-list")
        // 0.21: the prompt says where search looks (the setting comes over from the Mac).
        .searchable(text: $m.searchText, prompt: ListRules.placeholder(field: model.settings.searchField, folderName: model.settings.searchPlace == .thisFolder ? model.shownFolderName : nil))
        .refreshable { await model.sync(listFolders: false) }
        .overlay(alignment: .top) { MobileStatusBar() }
        .safeAreaInset(edge: .top, spacing: 0) { MobileTopStrips() }   // 0.21: invented mail, Safe mode, what happened
        .navigationTitle(model.isSearching ? "Search" : (model.shownFolderName ?? "Mail"))
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { model.perform(.goThrough) } label: { HStack(spacing: 4) { Image(systemName: "play.circle"); Text("Go through") } }
                    .disabled(model.conversations.isEmpty).accessibilityIdentifier("go-through")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { model.perform(.newMail) } label: { HStack(spacing: 4) { Image(systemName: "square.and.pencil"); Text("Write") } }
                    .disabled(!model.canPerform(.newMail)).accessibilityIdentifier("write")
            }
        }
        .safeAreaInset(edge: .top) {
            if !swipeHintSeen, !model.conversations.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "hand.draw").foregroundStyle(Theme.list)
                    Text("Swipe a mail right: Move, or all the way to Archive. Left: Mark read or not read, or all the way to Trash.")
                        .font(.footnote).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Button("Got it") { swipeHintSeen = true }.font(.footnote.weight(.semibold)).accessibilityIdentifier("swipe-hint-done")
                }
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(.regularMaterial)
                .accessibilityElement(children: .contain).accessibilityIdentifier("swipe-hint")
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 2) {
                MobileUndoBar()
                if model.isSearching { ServerSearchRow().padding(.horizontal, 12).padding(.vertical, 2) }
            }
        }
        .overlay {
            if model.conversations.isEmpty, let line = model.emptyListLine {
                ContentUnavailableView(line, systemImage: model.isSearching ? "magnifyingglass" : (line == "Loading…" ? "arrow.triangle.2.circlepath" : "tray"))
            }
        }
    }
}

/// The check line at the TOP of the folders and the mail list: a spinner while it checks, then a green tick that
/// bounces and "Up to date · checked 14:02" (orange "!" when something went wrong).
struct MobileStatusBar: View {
    @Environment(AppModel.self) private var model
    @State private var bounce = 0
    @State private var fresh = false      // the line stays only 3 seconds after a check, then it is gone
    private var problem: Bool { model.syncProblem != nil }
    var body: some View {
        let text = model.isSyncing ? "Checking for mail…" : model.status
        Group {
            if !text.isEmpty && (model.isSyncing || fresh || problem) {
                HStack(spacing: 4) {
                    if model.isSyncing { ProgressView().controlSize(.mini) }
                    else {
                        Image(systemName: problem ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                            .foregroundStyle(problem ? Theme.warning : Theme.success)
                            .symbolEffect(.bounce, value: bounce)
                    }
                    Text(text).lineLimit(1)
                }
                .font(.caption2).foregroundStyle(.secondary)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.top, 4)
                .transition(.opacity.combined(with: .move(edge: .top)))
                .accessibilityIdentifier("status")
            }
        }
        .animation(.easeInOut(duration: 0.3), value: model.isSyncing)
        .animation(.easeInOut(duration: 0.3), value: fresh)
        .allowsHitTesting(false)
        .onChange(of: model.isSyncing) { _, now in
            guard !now else { return }
            bounce += 1; fresh = true
            Task { try? await Task.sleep(for: .seconds(3)); fresh = false }
        }
    }
}

/// One row: sender and time, subject, the first words; a blue dot while not read (0.21: the same sign as on the Mac,
/// no bold); a star when starred; the account's name in All Inboxes and search.
struct MobileRow: View {
    @Environment(AppModel.self) private var model
    let c: Conversation
    var body: some View {
        let newest = c.newest
        let account = newest.flatMap { model.account($0.accountID) }
        let showAccount = model.accounts.count > 1 && (model.showsAllInboxes || model.isSearching)
        HStack(alignment: .top, spacing: 6) {
            Group { if c.hasUnread { UnreadDot(size: 9) } else { Color.clear.frame(width: 9, height: 9) } }.padding(.top, 6)
            VStack(alignment: .leading, spacing: 1) {
                HStack {
                    Text(newest?.from.display ?? "").font(.body).lineLimit(1)
                    if c.messages.count > 1 { Text("\(c.messages.count)").font(.caption).foregroundStyle(.secondary).accessibilityLabel("\(c.messages.count) mails") }
                    Spacer()
                    if showAccount, let account { AccountTag(account: account) }
                    if c.messages.contains(where: \.isStarred) { Image(systemName: "star.fill").font(.caption).foregroundStyle(Theme.star).accessibilityLabel("Starred") }
                    Text(newest.map { MobileRow.when($0.date) } ?? "").font(.caption).foregroundStyle(.secondary)
                }
                Text(newest?.subject ?? "").font(.subheadline).lineLimit(1)
                Text(preview).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
        }
        .padding(.vertical, 2)
        .accessibilityIdentifier("row-\(c.id)")
    }
    private var preview: String {
        guard let m = c.newest else { return "" }
        if !m.preview.isEmpty { return PreviewRules.line(m.preview) }
        if let b = model.bodies[m.id] { return PreviewRules.line(b.text) }
        return ""
    }
    static func when(_ d: Date) -> String {
        Calendar.current.isDateInToday(d) ? d.formatted(date: .omitted, time: .shortened) : d.formatted(.dateTime.day().month(.abbreviated))
    }
}
