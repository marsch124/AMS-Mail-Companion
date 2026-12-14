import SwiftUI
import MailCompanionCore

/// 0.10: the iPhone and iPad app. The same AppModel, engine and rules as the Mac; its own screens.
/// iPad: three columns (folders, list, mail). iPhone: one at a time, starting on the list.
@main
struct MobileApp: App {
    @State private var model = AppModel.start()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            MobileGate { MobileRoot() }.environment(model)
                .onOpenURL { model.openLink($0) }   // 0.21: not while locked
                .onChange(of: phase) { _, now in
                    // Back in the app: check for mail at once (the repeat every 5 minutes only runs while it is open).
                    if now == .active, !model.isDemo { Task { await model.sync() } }
                }
        }
    }
}

struct MobileRoot: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var size
    @State private var column: NavigationSplitViewColumn = .content
    @State private var openID: String?          // the mail shown on the iPhone; on the iPad the selected one
    @State private var showSettings = PictureSetup.name == "settings" || PictureSetup.name == "safety-check"   // --picture settings opens the Settings page
    /// iPad: 0.21 starts with the list and the mail (folders one tap away) — three columns were cramped in portrait.
    @State private var columns: NavigationSplitViewVisibility = .doubleColumn

    var body: some View {
        @Bindable var m = model
        NavigationSplitView(columnVisibility: $columns, preferredCompactColumn: $column) {
            MobileFolders(showSettings: $showSettings)
        } content: {
            MobileList(openID: $openID)
        } detail: {
            if openID != nil, model.selectedConversation != nil {
                MobileMail().safeAreaInset(edge: .top, spacing: 0) { if size == .compact { MobileTopStrips() } }   // the iPad shows them over the list
            }
            else { ContentUnavailableView("No mail open", systemImage: "envelope", description: Text("Choose a mail in the list.")) }
        }
        .navigationSplitViewStyle(.balanced)
        .tint(Theme.list)
        .task { await model.reminderClock() }
        .onAppear {
            if model.accounts.count > 1 { model.select(folderID: ListRules.allInboxesID) }
            if size == .regular { openID = model.selectedConversationID }
            if let p = PictureSetup.apply(model) { openID = p }
        }
        // After Archive or Move from an open mail the next one shows, like on the Mac.
        .onChange(of: model.selectedConversationID) { _, id in if openID != nil || size == .regular { openID = id } }
        .sheet(item: Binding(get: { m.sheet.flatMap { [.move, .addToCalendar, .snooze, .remind, .waiting, .files].contains($0) ? $0 : nil } }, set: { m.sheet = $0 })) { s in
            switch s {
            case .addToCalendar:
                NavigationStack { ScrollView { AddToCalendarView().padding() }.navigationTitle("Add to calendar").navigationBarTitleDisplayMode(.inline) }
                    .environment(model)
            case .snooze: NavigationStack { WhenBox(kind: .snooze).navigationBarTitleDisplayMode(.inline) }.environment(model)
            case .remind: NavigationStack { WhenBox(kind: .remind).navigationBarTitleDisplayMode(.inline) }.environment(model)
            case .waiting: NavigationStack { WaitingListView().navigationBarTitleDisplayMode(.inline) }.environment(model)
            case .files: NavigationStack { FilesListView().navigationBarTitleDisplayMode(.inline) }.environment(model)
            default: MobileMoveSheet().environment(model)
            }
        }
        .sheet(item: Binding(get: { m.drafts.last.map { DraftRef(id: $0.id) } }, set: { _ in })) { ref in
            MobileCompose(draftID: ref.id).environment(model).interactiveDismissDisabled()
        }
        .fullScreenCover(isPresented: Binding(get: { m.goingThrough }, set: { if !$0 { m.goingThrough = false } })) {
            MobileGoThrough().environment(model)
        }
        .sheet(isPresented: $showSettings) { MobileSettings().environment(model) }
        // 0.21 review (L8): while Settings is open, Settings itself shows these two (a second sheet here would wait behind it).
        .sheet(isPresented: Binding(get: { m.wantsAddAccount && !showSettings }, set: { if !$0 { m.wantsAddAccount = false } })) { MobileAddAccount().environment(model) }
        .sheet(item: Binding(get: { showSettings ? nil : m.wantsSignIn.flatMap { id in m.settings.accounts.first { $0.id == id } } },
                             set: { if $0 == nil { m.wantsSignIn = nil } })) { a in MobileSignIn(account: a).environment(model) }
        // 0.22: "Save now" on the weekly reminder (Settings shows it itself while it is open)
        .modifier(MobileBackupWish(enabled: !showSettings))
        .trashQuestion()
    }
}

struct DraftRef: Identifiable, Hashable { let id: String }

/// The bar after a move or a send: what happened and "Undo", for the seconds set in the Settings.
struct MobileUndoBar: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        if let step = model.undoStep, step.until > Date() {
            HStack(spacing: 8) {
                Text(step.words).font(.subheadline).lineLimit(1)
                Spacer()
                Button { model.undo() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                    .buttonStyle(.borderedProminent).tint(Theme.list).controlSize(.small).accessibilityIdentifier("undo")
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 8).padding(.bottom, 4)
            .task(id: step.id) {
                try? await Task.sleep(for: .seconds(max(0, step.until.timeIntervalSinceNow)))
                if model.undoStep?.id == step.id { model.undoStep = nil }
            }
            .accessibilityIdentifier("undo-bar")
            .onAppear { AccessibilityNotification.Announcement("\(step.words). Undo is possible for a few seconds.").post() }
        }
    }
}

/// The mail's text with long web addresses shown as short links ("example.so ↗"), as on the Mac.
func mobileReadable(_ text: String) -> AttributedString {
    var out = AttributedString()
    for part in LinkRules.parts(text) {
        switch part {
        case let .text(t): out += AttributedString(t)
        case let .link(label, url):
            var a = AttributedString(label); a.link = url; a.foregroundColor = Theme.list; out += a
        }
    }
    return out
}

/// Pictures for the guide (launch with --demo --picture <name>): sets up one screen with invented mail.
enum PictureSetup {
    static var name: String? {
        let a = CommandLine.arguments
        guard let i = a.firstIndex(of: "--picture"), a.indices.contains(i + 1) else { return nil }
        return a[i + 1]
    }
    /// Returns the conversation to open, if the picture shows one.
    @MainActor static func apply(_ m: AppModel) -> String? {
        guard let n = name else { return nil }
        switch n {
        case "mail": return m.conversations.first?.id
        case "files", "file-open":
            guard let c = m.conversations.first(where: { $0.messages.contains(where: \.hasAttachment) }) else { return nil }
            m.select(conversationID: c.id); return c.id
        case "swipe": return nil
        case "safety-check":   // 0.22 guide picture: invented values — lock off, backup 3 days old and locked
            m.settings.lastBackupAt = Date().addingTimeInterval(-3 * 86400); m.settings.lastBackupLocked = true
            return nil
        case "move": m.selectedConversationID = m.conversations.first?.id; m.sheet = .move; return nil
        case "write": m.selectedConversationID = m.conversations.first?.id; m.perform(.reply); return nil
        case "go-through": m.perform(.goThrough); return nil
        case "trash": m.trashAsk = m.conversations.first; return nil
        default: return nil
        }
    }
}
