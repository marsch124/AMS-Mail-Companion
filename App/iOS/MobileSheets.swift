import SwiftUI
import MailCompanionCore

/// Move: type letters of any word of the folder; recently used first. One tap moves.
struct MobileMoveSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var typed = ""
    private var account: String? { model.actionMessages.first?.accountID }
    private var hits: [MailFolder] {
        let here = Set(model.actionMessages.map(\.folderID))
        let mine = model.folders.filter { $0.accountID == account && $0.role != .inbox && !here.contains($0.id) }
        if typed.trimmingCharacters(in: .whitespaces).isEmpty {
            let recent = model.settings.recentFolderIDs.compactMap { id in mine.first { $0.id == id } }
            return recent + mine.filter { f in f.role == .archive && !recent.contains(f) }
        }
        return FolderMatcher.hits(for: typed, in: mine, recent: model.settings.recentFolderIDs).prefix(40).map(\.folder)
    }
    var body: some View {
        NavigationStack {
            List(hits) { f in
                Button { model.move(model.actionMessages, to: f); dismiss() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "folder").foregroundStyle(Theme.folders)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(f.name).foregroundStyle(.primary)
                            Text(FolderMatcher.pathLabel(f, accountName: model.account(f.accountID)?.name ?? "")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }.accessibilityIdentifier("move-\(f.name)")
            }
            .searchable(text: $typed, placement: .navigationBarDrawer(displayMode: .always), prompt: "Type letters of a folder")
            .navigationTitle("Move to").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .overlay { if hits.isEmpty { ContentUnavailableView("Type letters of a folder", systemImage: "folder") } }
        }
        .accessibilityIdentifier("move-sheet")
    }
}

/// Write: From, To, Cc, Subject, the text; "Answers" puts in a standard answer. Cancel asks: keep as a draft or throw away.
struct MobileCompose: View {
    @Environment(AppModel.self) private var model
    let draftID: String
    @State private var d = OutgoingMail(accountID: "")
    @State private var to = ""
    @State private var cc = ""
    @State private var askCancel = false
    @State private var problems = MailProblems()
    @State private var showProblems = false

    var body: some View {
        NavigationStack {
            Form {
                DraftNoticeBar(draftID: draftID)
                if model.accounts.count > 1 {
                    Picker("From", selection: $d.accountID) { ForEach(model.accounts) { Text($0.address).tag($0.id) } }
                }
                LabeledContent("To") {
                    TextField("name@example.com", text: $to).textContentType(.emailAddress).keyboardType(.emailAddress).textInputAutocapitalization(.never)
                        .accessibilityIdentifier("compose-to")
                }
                LabeledContent("Cc") { TextField("", text: $cc).keyboardType(.emailAddress).textInputAutocapitalization(.never) }
                LabeledContent("Subject") { TextField("", text: $d.subject).accessibilityIdentifier("compose-subject") }
                Section {
                    TextEditor(text: $d.text).multilineTextAlignment(.leading).frame(minHeight: 240).accessibilityIdentifier("compose-text")
                }
            }
            .navigationTitle(d.subject.isEmpty ? "New mail" : d.subject).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { askCancel = true }.accessibilityIdentifier("compose-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button { send(ignore: false) } label: { HStack(spacing: 4) { Image(systemName: "paperplane.fill"); Text("Send") } }
                        .buttonStyle(.borderedProminent).tint(Theme.list).accessibilityIdentifier("compose-send")
                }
                ToolbarItem(placement: .bottomBar) {
                    Menu {
                        if model.settings.standardAnswers.isEmpty { Text("No answers yet — make them on the Mac") }
                        ForEach(model.settings.standardAnswers) { a in
                            Button(a.title) { d.text = d.text.isEmpty ? a.text : a.text + "\n\n" + d.text }
                        }
                    } label: { HStack(spacing: 4) { Image(systemName: "text.badge.plus"); Text("Answers") } }
                        .accessibilityIdentifier("compose-answers")
                }
            }
            .confirmationDialog("Keep this mail?", isPresented: $askCancel, titleVisibility: .visible) {
                Button("Keep as a draft") { save(); model.saveAsDraft(draftID: draftID) }
                Button("Throw away", role: .destructive) { model.discard(draftID: draftID) }
                Button("Go on writing", role: .cancel) {}
            }
            .alert("Before sending", isPresented: $showProblems) {
                if problems.blocking.isEmpty { Button("Send anyway") { send(ignore: true) } }
                Button("Go on writing", role: .cancel) {}
            } message: { Text((problems.blocking + problems.warnings).joined(separator: "\n")) }
        }
        .onAppear {
            if let x = model.draft(id: draftID) {
                d = x
                to = x.to.map(\.address).joined(separator: ", "); cc = x.cc.map(\.address).joined(separator: ", ")
            }
        }
        .accessibilityIdentifier("compose")
    }

    private func save() {
        d.to = ComposeRules.parsePeople(to); d.cc = ComposeRules.parsePeople(cc)
        model.update(draft: d)
    }
    private func send(ignore: Bool) {
        save()
        let p = model.send(draftID: draftID, ignoreWarnings: ignore)
        if model.draft(id: draftID) != nil, !p.isEmpty { problems = p; showProblems = true }
    }
}

/// Go through: one conversation at a time — Archive, Move, Skip, Back, Stop.
struct MobileGoThrough: View {
    @Environment(AppModel.self) private var model
    @State private var rules = GoThroughRules(ids: [])
    private struct Snapshot: Equatable { var ids: [String]; var selected: String? }
    private var snapshot: Snapshot { Snapshot(ids: model.conversations.map(\.id), selected: model.selectedConversationID) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if rules.isDone {
                    ContentUnavailableView {
                        Label("That is all for now", systemImage: "checkmark.circle")
                    } description: { Text(rules.summaryWords) } actions: {
                        Button("Done") { model.goingThrough = false }.buttonStyle(.borderedProminent).tint(Theme.list)
                    }
                } else {
                    ProgressView(value: rules.fraction).tint(Theme.list).padding(.horizontal)
                    MobileMail(showsBar: false)
                    HStack(spacing: 0) {
                        step("Back", "backward") { model.perform(.previousConversation) }
                        step("Skip", "forward") { if rules.isAtLast { rules.skip() } else { model.perform(.nextConversation) } }
                        step("Move", MailAction.move.symbol, Theme.moveTint) { model.perform(.move) }
                        step("Archive", MailAction.putAway.symbol, Theme.folders) { model.perform(.putAway) }
                    }
                    .padding(.vertical, 6).background(.bar)
                }
            }
            .navigationTitle(rules.isDone ? "Go through" : rules.progressWords(folder: model.shownFolderName ?? "Mail"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button { model.goingThrough = false } label: { HStack(spacing: 4) { Image(systemName: "xmark.circle"); Text("Stop") } }.accessibilityIdentifier("go-through-stop") } }
            .sheet(item: Binding(get: { model.sheet == .move ? model.sheet : nil }, set: { model.sheet = $0 })) { _ in MobileMoveSheet().environment(model) }
        }
        .onAppear {
            rules = GoThroughRules(ids: model.conversations.map(\.id), startID: model.selectedConversationID)
            if let id = rules.current, id != model.selectedConversationID { model.select(conversationID: id) }
            model.goThroughDone = 0
        }
        .onChange(of: snapshot) { _, new in
            if new.ids != rules.ids {
                rules.advance(afterListChangedTo: new.ids)
                model.goThroughDone = rules.handled
                if let id = rules.current, id != model.selectedConversationID { model.select(conversationID: id) }
            } else if let id = new.selected { rules.moved(to: id) }
        }
        .accessibilityIdentifier("go-through")
    }
    private func step(_ title: String, _ symbol: String, _ tint: Color = Theme.list, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            VStack(spacing: 2) { Image(systemName: symbol).font(.title3); Text(title).font(.caption2) }.foregroundStyle(tint).frame(maxWidth: .infinity)
        }.accessibilityIdentifier("go-through-\(title.lowercased())")
    }
}

/// Settings on iPhone and iPad: the accounts (they come from the Mac), How it works, What's new, the version.
struct MobileSettings: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var signIn: MailAccount?
    private var version: String {
        let i = Bundle.main.infoDictionary
        return "\(i?["CFBundleShortVersionString"] as? String ?? "") (\(i?["CFBundleVersion"] as? String ?? ""))"
    }
    var body: some View {
        @Bindable var m = model
        return NavigationStack {
            List {
                Section {
                    if model.settings.accounts.isEmpty {
                        Text("Your accounts come over from the Mac through iCloud. Until then you see invented mail.").font(.callout).foregroundStyle(.secondary)
                    }
                    ForEach(model.settings.accounts) { a in
                        let ok = Keychain.password(accountID: a.id) != nil
                        HStack {
                            VStack(alignment: .leading, spacing: 0) { Text(a.name); Text(a.address).font(.caption).foregroundStyle(.secondary) }
                            Spacer()
                            if ok { Label("Signed in", systemImage: "checkmark.circle").foregroundStyle(Theme.keys).labelStyle(.titleAndIcon).font(.caption) }
                            else { Button("Needs sign-in") { signIn = a }.font(.caption).foregroundStyle(Theme.conversation) }
                        }
                    }
                } header: { Text("Accounts") } footer: { Text("Accounts, rules and answers come from your Mac. Passwords come through iCloud Keychain.") }
                Section {
                    Toggle("Safe mode", isOn: $m.settings.safeMode).tint(.orange).accessibilityIdentifier("settings-safe-mode")
                    if model.settings.safeMode {
                        Button("Turn off") { model.settings.safeMode = false }.buttonStyle(.borderedProminent).tint(.orange)
                            .accessibilityIdentifier("settings-safe-mode-off")
                    }
                } header: { Text("Safe mode") } footer: { Text("On: nothing is changed or sent from this iPhone or iPad — no Archive, Move, Trash, star, read marks or sending. It is set on each device by itself.") }
                Section {
                    Toggle("Long swipe deletes without asking", isOn: $m.settings.trashWithoutAsking).tint(Theme.conversation).accessibilityIdentifier("settings-trash-no-ask")
                } header: { Text("Swipes") } footer: { Text("Off: a long swipe from right to left asks before the mail goes to the Trash. On: it goes at once. Undo brings it back.") }
                Section {
                    NavigationLink { MobileSecurity() } label: { Label("Security", systemImage: "lock.fill") }.accessibilityIdentifier("settings-security-link")
                    NavigationLink { ScrollView { GuideView().padding() }.navigationTitle("How it works") } label: { Label("How it works", systemImage: "questionmark.circle") }
                    NavigationLink { ScrollView { WhatsNewView().padding() }.navigationTitle("What's new") } label: { Label("What's new", systemImage: "sparkles") }
                }
                Section { LabeledContent("Version", value: version).accessibilityIdentifier("version") }
            }
            .safeAreaInset(edge: .top, spacing: 0) { NoticeBanner() }
            .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.buttonStyle(.borderedProminent).tint(Theme.list) } }
            .sheet(item: $signIn) { a in MobileSignIn(account: a).environment(model) }
        }
    }
}

/// Only when a password has not come over through iCloud Keychain: type the app password once.
struct MobileSignIn: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let account: MailAccount
    @State private var password = ""
    var body: some View {
        NavigationStack {
            Form {
                Section { SecureField("App password", text: $password).textContentType(.password).accessibilityIdentifier("signin-password") }
                    footer: { Text("The app password you made for \(account.address). It is kept in your iCloud Keychain, never in a file.") }
            }
            .navigationTitle(account.name).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if Keychain.save(password: password, accountID: account.id) { model.becomeReal() }
                        dismiss()
                    }.buttonStyle(.borderedProminent).tint(Theme.list).disabled(password.isEmpty)
                }
            }
        }
    }
}
