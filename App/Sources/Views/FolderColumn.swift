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
                Section {
                    Button { model.perform(.goToFolder) } label: {
                        HStack(spacing: 4) {
                            Image(systemName: MailAction.goToFolder.symbol).foregroundStyle(Theme.folders)
                            Text("Go to folder"); KeyHint(action: .goToFolder)
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier("go-to-folder")
                    Text("\(moreCount) more folders").font(.caption).foregroundStyle(.secondary)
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
