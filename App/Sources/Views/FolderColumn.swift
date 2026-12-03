import SwiftUI
import UniformTypeIdentifiers
import MailCompanionCore

/// Mails being dragged from the list: their ids; the drop looks them up.
struct MailDrag: Codable, Transferable {
    var ids: [String]
    static var transferRepresentation: some TransferRepresentation { CodableRepresentation(contentType: .json) }
}

/// The folder column (violet): inboxes, favourites, recently used, Go to folder; sync status at the bottom.
struct FolderColumn: View {
    @Environment(AppModel.self) private var model

    private var inboxes: [(MailAccount, MailFolder)] { model.accounts.compactMap { a in model.folder(.inbox, account: a.id).map { (a, $0) } } }
    private var favourites: [MailFolder] { model.settings.favouriteFolderIDs.compactMap { id in model.folders.first { $0.id == id } } }
    private var recent: [MailFolder] {
        let skip = Set(inboxes.map { $0.1.id } + model.settings.favouriteFolderIDs)
        return Array(model.settings.recentFolderIDs.filter { !skip.contains($0) }.compactMap { id in model.folders.first { $0.id == id } }.prefix(6))
    }
    private var moreCount: Int { max(0, model.folders.count - inboxes.count - favourites.count - recent.count) }

    var body: some View {
        VStack(spacing: 0) {
            List {
                Section {
                    if inboxes.count >= 2 { AllInboxesRow(waiting: inboxes.reduce(0) { $0 + waiting($1.1) }) }
                    ForEach(inboxes, id: \.1.id) { a, f in
                        FolderRow(folder: f, title: a.name, dot: Color(hex: a.colourHex), waiting: waiting(f), inboxAction: inboxAction(f))
                    }
                    if inboxes.count >= 2 {
                        HStack(spacing: 4) {
                            Text("Switch account:"); KeyHint(action: .switchAccount)
                        }.font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("switch-account-caption")
                    }
                } header: { head("Inboxes") }
                if !favourites.isEmpty {
                    Section {
                        ForEach(favourites) { f in FolderRow(folder: f, title: f.name, dot: dot(f), waiting: 0) }
                            .onMove { model.settings.favouriteFolderIDs.move(fromOffsets: $0, toOffset: $1) }
                    } header: { head("Favourites") }
                }
                if !recent.isEmpty {
                    Section {
                        ForEach(recent) { f in FolderRow(folder: f, title: f.name, dot: dot(f), waiting: 0) }
                    } header: { head("Recently used") }
                }
                ForEach(model.accounts) { a in
                    Section {
                        FolderTree(index: FolderIndex(model.folders, account: a.id), parentPath: "", depth: 0)
                    } header: { head(a.name) }
                }
                Section {
                    Button { model.perform(.goToFolder) } label: {
                        HStack(spacing: 4) {
                            Image(systemName: MailAction.goToFolder.symbol).foregroundStyle(Theme.folders)
                            Text("Go to folder"); KeyHint(action: .goToFolder)
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier("go-to-folder")
                }
            }
            .listStyle(.sidebar)
            .accessibilityIdentifier("folder-list")
            Divider()
            VStack(alignment: .leading, spacing: 4) {
                if !model.status.isEmpty {
                    Text(model.status).font(.caption).foregroundStyle(.secondary).lineLimit(3).accessibilityIdentifier("sync-status")
                }
                CheckNowButton().controlSize(.small)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(8)
        }
    }

    private func inboxAction(_ f: MailFolder) -> MailAction? {
        switch inboxes.firstIndex(where: { $0.1.id == f.id }) { case 0: .firstInbox; case 1: .secondInbox; default: nil }
    }
    private func head(_ s: String) -> some View { Text(s).font(.caption.bold()).foregroundStyle(Theme.folders) }
    private func dot(_ f: MailFolder) -> Color { model.account(f.accountID).map { Color(hex: $0.colourHex) } ?? .secondary }
    private func waiting(_ f: MailFolder) -> Int { model.waitingCounts[f.id] ?? 0 }
}

private struct FolderRow: View {
    @Environment(AppModel.self) private var model
    let folder: MailFolder
    let title: String
    let dot: Color
    let waiting: Int
    var inboxAction: MailAction? = nil
    @State private var targeted = false

    var body: some View {
        let selected = model.selectedFolderID == folder.id
        let isFav = model.settings.favouriteFolderIDs.contains(folder.id)
        Button { model.select(folderID: folder.id) } label: {
            HStack(spacing: 6) {
                Circle().fill(dot).frame(width: 8, height: 8)
                Text(title).fontWeight(selected ? .semibold : .regular).lineLimit(1)
                Spacer(minLength: 2)
                if waiting > 0 { Text("\(waiting) waiting").font(.caption).foregroundStyle(.secondary) }
                if let inboxAction { KeyHint(action: inboxAction) }
            }
            .padding(.vertical, 1).padding(.horizontal, 4)
            .background(RoundedRectangle(cornerRadius: Theme.folderSelection?.corner ?? 5).fill(targeted ? Theme.folders.opacity(0.35) : selected ? (Theme.folderSelection?.fill ?? Theme.folders.opacity(0.18)) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("folder-row-\(title)")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .contextMenu {
            if isFav { Button("Remove from Favourites") { model.settings.favouriteFolderIDs.removeAll { $0 == folder.id } } }
            else { Button("Add to Favourites") { model.settings.favouriteFolderIDs.append(folder.id) } }
        }
        .dropDestination(for: MailDrag.self) { items, _ in drop(items) } isTargeted: { targeted = $0 }
    }

    private func drop(_ items: [MailDrag]) -> Bool {
        let ids = Set(items.flatMap(\.ids))
        let all = model.conversations.flatMap(\.messages).filter { ids.contains($0.id) }
        guard let first = all.first else { return false }
        if first.accountID != folder.accountID { model.status = "A mail cannot move to another account's folder"; return false }
        model.move(all, to: folder)
        return true
    }
}

/// "Check for mail now" that shows what it does (his note: "no indication in the button itself"): a turning wheel and
/// "Checking…" while it runs, a tick and "Checked" for a moment when it is done.
struct CheckNowButton: View {
    @Environment(AppModel.self) private var model
    @State private var justDone = false
    var body: some View {
        Button { model.perform(.checkNow) } label: {
            HStack(spacing: 4) {
                if model.isSyncing { ProgressView().controlSize(.mini); Text("Checking…") }
                else if justDone { Image(systemName: MailAction.checkNow.symbol); Text("Checked just now") }
                else { Image(systemName: MailAction.checkNow.symbol); Text(MailAction.checkNow.title) }
                KeyHint(action: .checkNow)
            }
        }
        .buttonStyle(.bordered).tint(Theme.folders)
        .accessibilityIdentifier("action-checkNow")
        .onChange(of: model.checkFinished) { _, new in
            guard new != nil else { return }
            justDone = true
            Task { try? await Task.sleep(for: .seconds(2.5)); justDone = false }
        }
    }
}


/// 0.8 "All Inboxes": iCloud and Gmail in one list. Not a real folder, so nothing can be dropped on it.
private struct AllInboxesRow: View {
    @Environment(AppModel.self) private var model
    let waiting: Int
    var body: some View {
        let selected = model.showsAllInboxes
        Button { model.select(folderID: ListRules.allInboxesID) } label: {
            HStack(spacing: 6) {
                Image(systemName: "tray.2").foregroundStyle(Theme.folders).frame(width: 8)
                Text("All Inboxes").fontWeight(selected ? .semibold : .regular).lineLimit(1)
                Spacer(minLength: 2)
                if waiting > 0 { Text("\(waiting) waiting").font(.caption).foregroundStyle(.secondary) }
            }
            .padding(.vertical, 1).padding(.horizontal, 4)
            .background(RoundedRectangle(cornerRadius: Theme.folderSelection?.corner ?? 5).fill(selected ? (Theme.folderSelection?.fill ?? Theme.folders.opacity(0.18)) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).help("iCloud and Gmail in one list — each row's dot shows its account")
        .accessibilityIdentifier("folder-row-All Inboxes").accessibilityAddTraits(selected ? .isSelected : [])
    }
}


/// 0.13: one account's folders arranged by parent. A folder sits under its nearest parent that is in the list; when the
/// server hides the parent (Gmail's "[Gmail]" cannot be opened) it sits one level higher instead of vanishing.
struct FolderIndex {
    private(set) var children: [String: [MailFolder]] = [:]    // parent path ("" = top) → folders
    init(_ all: [MailFolder], account: String) {
        let mine = all.filter { $0.accountID == account }
        let paths = Set(mine.map(\.path))
        for f in mine {
            var parent = ""
            if !f.delimiter.isEmpty {
                var parts = f.path.components(separatedBy: f.delimiter); parts.removeLast()
                while !parts.isEmpty {
                    let candidate = parts.joined(separator: f.delimiter)
                    if paths.contains(candidate) { parent = candidate; break }
                    parts.removeLast()
                }
            }
            children[parent, default: []].append(f)
        }
        for k in children.keys {
            children[k]?.sort { a, b in
                if (a.role == .inbox) != (b.role == .inbox) { return a.role == .inbox }
                return a.name.localizedStandardCompare(b.name) == .orderedAscending
            }
        }
    }
}

/// 0.13: an account's folders as a tree with small arrows, like Apple Mail. A folder's children are built only when it is open,
/// so a thousand Gmail labels cost nothing until opened. The count beside a folder is only the waiting mail we already know.
private struct FolderTree: View {
    @Environment(AppModel.self) private var model
    let index: FolderIndex
    let parentPath: String
    let depth: Int
    @State private var open: Set<String> = []

    private func symbol(_ f: MailFolder) -> String {
        switch f.role { case .inbox: "tray"; case .sent: "paperplane"; case .drafts: "doc"; case .trash: "trash"; case .archive: "archivebox"; case .junk: "xmark.bin"; case .other: "folder" }
    }

    var body: some View {
        ForEach(index.children[parentPath] ?? []) { f in
            let selected = model.selectedFolderID == f.id
            let kids = !(index.children[f.path] ?? []).isEmpty, isOpen = open.contains(f.id)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 2) {
                    Button { if isOpen { open.remove(f.id) } else { open.insert(f.id) } } label: {
                        Image(systemName: "chevron.right").font(.caption2.bold()).foregroundStyle(.secondary)
                            .rotationEffect(.degrees(isOpen ? 90 : 0)).frame(width: 14, height: 16)
                    }.buttonStyle(.plain).opacity(kids ? 1 : 0).disabled(!kids)
                        .accessibilityLabel(isOpen ? "Close \(f.name)" : "Open \(f.name)")
                    Button { model.select(folderID: f.id) } label: {
                        HStack(spacing: 6) {
                            Image(systemName: symbol(f)).foregroundStyle(Theme.folders).frame(width: 16)
                            Text(f.name).fontWeight(selected ? .semibold : .regular).lineLimit(1)
                            Spacer(minLength: 2)
                            if let n = model.waitingCounts[f.id], n > 0 { Text("\(n)").font(.caption).foregroundStyle(.secondary) }
                        }
                        .padding(.vertical, 1).padding(.horizontal, 4)
                        .background(RoundedRectangle(cornerRadius: Theme.folderSelection?.corner ?? 5).fill(selected ? (Theme.folderSelection?.fill ?? Theme.folders.opacity(0.18)) : .clear))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
                .padding(.leading, CGFloat(depth) * 12)
                .accessibilityIdentifier("tree-row-\(f.name)")
                .accessibilityAddTraits(selected ? .isSelected : [])
                .dropDestination(for: MailDrag.self) { items, _ in
                    let ids = Set(items.flatMap(\.ids))
                    let all = model.conversations.flatMap(\.messages).filter { ids.contains($0.id) }
                    guard let first = all.first, first.accountID == f.accountID else { return false }
                    model.move(all, to: f); return true
                }
                if kids && isOpen { FolderTree(index: index, parentPath: f.path, depth: depth + 1) }
            }
        }
    }
}
