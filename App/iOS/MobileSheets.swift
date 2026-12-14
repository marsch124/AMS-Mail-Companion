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

/// Write: From, To, Also send to, Secret copy to, Subject, the text, the files; "Answers" puts in a standard answer.
/// Cancel asks: save as a draft or discard. 0.21: the same words as on the Mac.
struct MobileCompose: View {
    @Environment(AppModel.self) private var model
    let draftID: String
    @State private var d = OutgoingMail(accountID: "")
    @State private var to = ""
    @State private var cc = ""
    @State private var bcc = ""
    @State private var picking = false
    @State private var fileProblem: String?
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
                LabeledContent("Also send to") {
                    TextField("a copy for others", text: $cc).keyboardType(.emailAddress).textInputAutocapitalization(.never)
                        .accessibilityIdentifier("compose-cc")
                }
                LabeledContent("Secret copy to") {
                    TextField("the others do not see it", text: $bcc).keyboardType(.emailAddress).textInputAutocapitalization(.never)
                        .accessibilityIdentifier("compose-bcc")
                }
                LabeledContent("Subject") { TextField("what the mail is about", text: $d.subject).accessibilityIdentifier("compose-subject") }
                Section {
                    TextEditor(text: $d.text).multilineTextAlignment(.leading).frame(minHeight: 240).accessibilityIdentifier("compose-text")
                }
                Section {
                    ForEach(d.attachmentPaths, id: \.self) { p in
                        HStack(spacing: 6) {
                            Image(systemName: "paperclip").foregroundStyle(.secondary)
                            Text((p as NSString).lastPathComponent).lineLimit(1)
                            Spacer()
                            Button("Remove") { d.attachmentPaths.removeAll { $0 == p }; removed.insert(p) }.font(.callout).accessibilityIdentifier("compose-remove-file")
                        }
                    }
                    ForEach(model.forwardNotes(for: draftID), id: \.self) { n in
                        Label(n, systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(Theme.warning)
                    }
                    if let fileProblem { Label(fileProblem, systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(Theme.danger) }
                    Button { picking = true } label: { Label("Add file…", systemImage: "paperclip") }.accessibilityIdentifier("compose-add-file")
                } header: { Text("Files") }
            }
            .fileImporter(isPresented: $picking, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in addFiles(result) }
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
            .confirmationDialog("Close this mail?", isPresented: $askCancel, titleVisibility: .visible) {
                Button("Save as draft and close") { save(); model.saveAsDraft(draftID: draftID) }
                Button("Discard", role: .destructive) { model.discard(draftID: draftID) }
                Button("Keep writing", role: .cancel) {}
            }
            .alert("Before sending", isPresented: $showProblems) {
                if problems.blocking.isEmpty { Button("Send anyway") { send(ignore: true) } }
                Button("Keep writing", role: .cancel) {}
            } message: { Text((problems.blocking + problems.warnings).joined(separator: "\n")) }
        }
        .onAppear {
            if let x = model.draft(id: draftID) {
                d = x
                to = x.to.map(\.address).joined(separator: ", "); cc = x.cc.map(\.address).joined(separator: ", ")
                bcc = x.bcc.map(\.address).joined(separator: ", ")
            }
        }
        // A forward's files arrive a moment later: show them as they come.
        .onChange(of: model.draft(id: draftID)?.attachmentPaths ?? []) { _, paths in
            for p in paths where !d.attachmentPaths.contains(p) && !removed.contains(p) { d.attachmentPaths.append(p) }
        }
        .accessibilityIdentifier("compose")
    }

    private func save() {
        d.to = ComposeRules.parsePeople(to); d.cc = ComposeRules.parsePeople(cc); d.bcc = ComposeRules.parsePeople(bcc)
        if let x = model.draft(id: draftID) {   // files a forward fetched meanwhile come along
            for p in x.attachmentPaths where !d.attachmentPaths.contains(p) && !removed.contains(p) { d.attachmentPaths.append(p) }
        }
        model.update(draft: d)
    }
    @State private var removed: Set<String> = []
    /// A picked file is copied into the app's own folder first (the Files app only lends it for a moment).
    private func addFiles(_ result: Result<[URL], Error>) {
        fileProblem = nil
        guard case .success(let urls) = result else { fileProblem = "Could not open that file. Please pick it again."; return }
        for u in urls {
            let ok = u.startAccessingSecurityScopedResource(); defer { if ok { u.stopAccessingSecurityScopedResource() } }
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("AMS Mail Companion files", isDirectory: true)
                .appendingPathComponent(UUID().uuidString, isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let copy = folder.appendingPathComponent(AppModel.safeFileName(u.lastPathComponent))
                try FileManager.default.copyItem(at: u, to: copy)
                d.attachmentPaths.append(copy.path)
            } catch { fileProblem = "Could not add \(u.lastPathComponent). Please pick it again." }
        }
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
                        Label("That is all for now", systemImage: "checkmark.seal")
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
            VStack(spacing: 2) { Image(systemName: symbol).font(.title3); Text(title).font(.caption2).lineLimit(1).minimumScaleFactor(0.7) }.foregroundStyle(tint).frame(maxWidth: .infinity)
        }.accessibilityIdentifier("go-through-\(title.lowercased())")
    }
}

/// Settings on iPhone and iPad: the accounts (they come from the Mac), How it works, What's new, the version.
struct MobileSettings: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var signIn: MailAccount?
    @State private var addAccount = false
    @State private var openCheck = PictureSetup.name == "safety-check"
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
                        Text("Your accounts come over from the Mac through iCloud. Until then you see invented mail — or add an account here.").font(.callout).foregroundStyle(.secondary)
                    }
                    ForEach(model.settings.accounts) { a in
                        // 0.21 review (H2): "Needs sign-in" also when the last check said the password was refused.
                        let ok = Keychain.password(accountID: a.id) != nil && !model.signInRefused.contains(a.id)
                        HStack {
                            VStack(alignment: .leading, spacing: 0) { Text(a.name); Text(a.address).font(.caption).foregroundStyle(.secondary) }
                            Spacer()
                            if ok { Label("Signed in", systemImage: "checkmark.seal.fill").foregroundStyle(Theme.success).labelStyle(.titleAndIcon).font(.caption) }
                            else { Button("Needs sign-in") { signIn = a }.font(.caption).foregroundStyle(Theme.warning).accessibilityIdentifier("settings-needs-sign-in") }
                        }
                    }
                    Button { addAccount = true } label: { Label("Add account", systemImage: "plus.circle") }.accessibilityIdentifier("settings-add-account")
                } header: { Text("Accounts") } footer: { Text(Keychain.deviceOnly ? "Accounts, rules and answers come from your Mac. Passwords are kept on this device only: type each app password once." : "Accounts, rules and answers come from your Mac. Passwords come through iCloud Keychain.") }
                Section {
                    Toggle("Safe mode", isOn: $m.settings.safeMode).tint(.orange).accessibilityIdentifier("settings-safe-mode")
                    if model.settings.safeMode {
                        Button("Turn off") { model.settings.safeMode = false }.buttonStyle(.borderedProminent).tint(.orange)
                            .accessibilityIdentifier("settings-safe-mode-off")
                    }
                } header: { Text("Safe mode") } footer: { Text("On: nothing is changed or sent from this iPhone or iPad — no Archive, Move, Trash, star, read marks or sending. It is set on each device by itself.") }
                Section {
                    Toggle("Long swipe moves to Trash without asking", isOn: $m.settings.trashWithoutAsking).tint(Theme.list).accessibilityIdentifier("settings-trash-no-ask")
                } header: { Text("Swipes") } footer: { Text("Off: a long swipe from right to left asks before the mail goes to the Trash. On: it goes at once. Undo brings it back. Switches here work at once — no Save needed.") }
                Section {
                    NavigationLink { MobileSafetyCheck() } label: { Label("Safety check", systemImage: "checkmark.shield") }.accessibilityIdentifier("settings-safety-check-link")
                    NavigationLink { MobileSecurity() } label: { Label("Security", systemImage: "lock.fill") }.accessibilityIdentifier("settings-security-link")
                    NavigationLink { ScrollView { GuideView().padding() }.navigationTitle("How it works") } label: { Label("How it works", systemImage: "questionmark.circle") }
                    NavigationLink { ScrollView { WhatsNewView().padding() }.navigationTitle("What's new") } label: { Label("What's new", systemImage: "sparkles") }
                }
                Section { LabeledContent("Version", value: version).accessibilityIdentifier("version") }
            }
            .safeAreaInset(edge: .top, spacing: 0) { NoticeBanner() }
            .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $openCheck) { MobileSafetyCheck() }   // the guide picture opens it
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.buttonStyle(.borderedProminent).tint(Theme.list) } }
            .sheet(item: $signIn) { a in MobileSignIn(account: a).environment(model) }
            .sheet(isPresented: $addAccount) { MobileAddAccount().environment(model) }
            // 0.21 review (L8): "Sign in" on a notice while Settings is open opens the password field here.
            .onAppear { takeWishes() }
            .onChange(of: model.wantsSignIn) { _, _ in takeWishes() }
            .onChange(of: model.wantsAddAccount) { _, _ in takeWishes() }
        }
        // 0.22: "Save now" on the weekly reminder while Settings is open — on the whole stack, so a pushed page works too
        .modifier(MobileBackupWish(enabled: true))
    }
    private func takeWishes() {
        if let id = model.wantsSignIn, let a = model.settings.accounts.first(where: { $0.id == id }) { model.wantsSignIn = nil; signIn = a }
        if model.wantsAddAccount { model.wantsAddAccount = false; addAccount = true }
    }
}
