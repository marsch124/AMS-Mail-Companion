import SwiftUI
import AppKit
import MailCompanionCore

/// `--demo --pictures <folder>`: draws every screen with invented mail, by day and by night, into PNG files, then quits.
/// It draws into memory, so it works while the Mac's display is asleep or locked. Used to check the look before a
/// release and to make the guide's pictures. (A web view and a real menu cannot be drawn this way.)
@MainActor
enum PictureMode {
    static var folder: String? {
        let a = CommandLine.arguments
        guard let i = a.firstIndex(of: "--pictures"), a.indices.contains(i + 1) else { return nil }
        return a[i + 1]
    }

    static func run(into dir: String) async {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        for night in [false, true] {
            let tag = night ? "night" : "day"
            func fresh() -> AppModel {
                let m = AppModel(demo: true)
                m.settings.favouriteFolderIDs = ["House", "Leisure/Travel 2027", "Receipts"].map { Demo.icloud.id + "|" + $0 }
                // 0.21: open a plain-text conversation (a designed mail is a web view, which cannot be drawn here and showed empty).
                if let c = m.conversations.first(where: { $0.subject == "Boat trip in June" }) { m.select(conversationID: c.id) }
                // The texts straight from the invented store: the shared body loader can still be busy for an earlier picture's model.
                for c in m.conversations { for msg in c.messages where m.bodies[msg.id] == nil { m.bodies[msg.id] = try? m.store.body(for: msg.id) } }
                return m
            }
            await shot("window-\(tag)", RootView(), fresh(), 1200, 760, night, dir)
            // New in 0.8: All Inboxes, several chosen, Sort by, Search in
            let both = fresh(); both.select(folderID: ListRules.allInboxesID)
            await shot("all-inboxes-\(tag)", RootView(), both, 1200, 760, night, dir)
            let chosen = fresh(); chosen.select(folderID: ListRules.allInboxesID)
            chosen.chosenIDs = Set(chosen.conversations.prefix(3).map(\.id))
            await shot("list-chosen-\(tag)", RootView(), chosen, 1200, 760, night, dir)
            let sorted = fresh(); sorted.settings.listSort = .sender; sorted.reload()
            await shot("list-swipe-\(tag)", RootView(), sorted, 1200, 760, night, dir)
            let scopedIn = fresh(); scopedIn.settings.searchField = .subject; scopedIn.settings.searchPlace = .thisFolder; scopedIn.searchText = "trip"
            await shot("search-in-\(tag)", RootView(), scopedIn, 1200, 760, night, dir)
            let searching = fresh(); searching.searchText = "ferry"
            await shot("search-\(tag)", RootView(), searching, 1200, 760, night, dir)
            let person = fresh(); person.perform(.everythingWithPerson)
            await shot("person-\(tag)", RootView(), person, 1200, 760, night, dir)
            let hidden = fresh(); hidden.settings.foldersHidden = true
            await shot("folders-hidden-\(tag)", RootView(), hidden, 1200, 760, night, dir)
            let moved = fresh()
            if let target = moved.folders.first(where: { $0.path == "Leisure/Travel 2027" }) { moved.move(moved.actionMessages, to: target) }
            try? await Task.sleep(for: .milliseconds(400))
            await shot("undo-\(tag)", RootView(), moved, 1200, 760, night, dir)
            await shot("move-\(tag)", MoveBox(purpose: .move, startTyped: "tra"), fresh(), 460, 420, night, dir)
            await shot("goto-\(tag)", MoveBox(purpose: .goTo), fresh(), 460, 480, night, dir)
            await shot("command-\(tag)", CommandBox(), fresh(), 480, 520, night, dir)
            await shot("keys-\(tag)", KeysSheet(), fresh(), 720, 640, night, dir)
            let writing = fresh(); writing.perform(.replyAll)
            if let id = writing.drafts.last?.id { await shot("write-\(tag)", ComposeView(draftID: id), writing, 640, 560, night, dir) }
            await shot("settings-accounts-\(tag)", AccountsPane(), fresh(), 600, 520, night, dir)
            await shot("settings-add-account-\(tag)", AccountSheet(kind: .icloud, existing: nil), fresh(), 480, 460, night, dir)
            await shot("settings-keys-\(tag)", KeysPane(), fresh(), 600, 900, night, dir)
            await shot("settings-look-\(tag)", LookPane(), fresh(), 680, 420, night, dir)
            // 0.22: the safety check with invented values — lock on, backup 9 days old and locked
            let checked = fresh(); checked.settings.appLock = true
            checked.settings.lastBackupAt = Date().addingTimeInterval(-9 * 86400); checked.settings.lastBackupLocked = true
            await shot("settings-safety-\(tag)", SafetyPane(), checked, 680, 760, night, dir)
            let blocked = fresh(); blocked.settings.blockedSenders = ["harbour-news@example.com", "@offers.example.com"]
            await shot("settings-blocked-\(tag)", BlockedPane(), blocked, 680, 420, night, dir)
            let answers = fresh()
            answers.settings.standardAnswers = [StandardAnswer(title: "Thank you — received", text: "Thank you, I have received it and will read it this week."),
                                                StandardAnswer(title: "I will come back to you", text: "Thank you for your mail. I will come back to you by Friday."),
                                                StandardAnswer(title: "Kind no", text: "Thank you for thinking of me. This time I have to say no.")]
            await shot("settings-answers-\(tag)", AnswersPane(), answers, 680, 420, night, dir)
            await shot("statistics-\(tag)", StatisticsView(), fresh(), 620, 900, night, dir)
            // New in 0.7: Add to calendar (the invented pottery class mail, invented calendars).
            let pottery = fresh()
            if let c = pottery.conversations.first(where: { $0.subject.hasPrefix("Pottery") }) { pottery.selectedConversationID = c.id }
            await shot("calendar-window-\(tag)", RootView(), pottery, 1200, 760, night, dir)
            let invented = [CalendarAdder.Choice(id: "home", title: "Home", color: .blue, account: "iCloud"),
                            CalendarAdder.Choice(id: "classes", title: "Classes", color: .orange, account: "iCloud")]
            await shot("calendar-add-\(tag)", AddToCalendarView(pictureCalendars: invented, pictureParagon: true), pottery, 460, 540, night, dir)
            // New in 0.3
            let filing = fresh()
            filing.settings.filingRules = [FilingRule(sender: "harbour-news@example.com", folderID: Demo.icloud.id + "|Receipts"),
                                           FilingRule(sender: "@example.org", subjectContains: "invoice", folderID: Demo.gmail.id + "|House/Contracts")]
            let three = FilingRule(match: .all, conditions: [RuleCondition(field: .from, words: "orders@harbour-shop.example"),
                                                             RuleCondition(field: .subject, words: "invoice, receipt"),
                                                             RuleCondition(field: .body, words: "order 1234")], folderID: Demo.icloud.id + "|Receipts")
            let either = FilingRule(match: .any, conditions: [RuleCondition(field: .from, words: "@sailing-club.example"),
                                                              RuleCondition(field: .subject, words: "boat trip")], folderID: Demo.icloud.id + "|Leisure/Travel 2027")
            filing.settings.filingRules.append(contentsOf: [three, either])
            await shot("settings-filing-\(tag)", FilingPane(), filing, 760, 420, night, dir)
            await shot("filing-rule-editor-\(tag)", FilingPane(showEditor: three), filing, 600, 330, night, dir)
            await shot("file-always-\(tag)", MoveBox(purpose: .rule, startTyped: "re"), fresh(), 460, 460, night, dir)
            let sentence = fresh()
            sentence.sentenceTyped = "the boat trip mail from Anna"
            var understood = SearchQuery(); understood.from = "Anna"
            sentence.searchFilters = understood; sentence.searchText = "boat trip"
            sentence.sentenceLine = "Looking for: mail from Anna · with the words “boat trip”"
            await shot("sentence-\(tag)", RootView(), sentence, 1200, 760, night, dir)
            let offered = fresh()
            if let c = offered.conversations.first(where: { $0.subject == "Invoice 114" }), let target = offered.folders.first(where: { $0.path == "Receipts" }) {
                offered.selectedConversationID = c.id; offered.move(offered.actionMessages, to: target)
            }
            try? await Task.sleep(for: .milliseconds(400))
            await shot("rule-offer-\(tag)", RootView(), offered, 1200, 760, night, dir)
            await shot("file-subject-\(tag)", MoveBox(purpose: .rule, startTyped: "rec", startSubject: true), fresh(), 460, 520, night, dir)
            let scoped = fresh(); scoped.searchText = "invoice"; scoped.searchFilters.accountID = Demo.icloud.id
                        await shot("search-scope-\(tag)", RootView(), scoped, 1200, 760, night, dir)
            let checking = fresh(); checking.isSyncing = true
            await shot("check-busy-\(tag)", FolderColumn(), checking, 300, 520, night, dir)
            await shot("settings-safety-done-\(tag)", SafetyPane(), fresh(), 760, 360, night, dir)
            let typing = fresh(); typing.searchText = "the boat trip mail from Anna"
            await shot("sentence-typing-\(tag)", RootView(), typing, 1200, 760, night, dir)
            let going = fresh(); going.perform(.goThrough)
            await shot("gothrough-\(tag)", RootView(), going, 1200, 760, night, dir)
            let news = fresh()
            if let c = news.conversations.first(where: { $0.messages.contains { $0.unsubscribe != nil } }) { news.select(conversationID: c.id) }
            await shot("newsletter-\(tag)", RootView(), news, 1200, 760, night, dir)
            await shot("window-narrow-\(tag)", RootView(), fresh(), 900, 520, night, dir)
            for look in AppLook.allCases where look != .classic {
                let m = fresh(); m.settings.look = look; Theme.look = look
                await shot("look-\(look.rawValue)-\(tag)", RootView(), m, 1200, 760, night, dir)
            }
            Theme.look = .classic
            let perAccount = fresh(); perAccount.settings.lookPerAccount = true
            if let g = perAccount.folder(.inbox, account: Demo.gmail.id) { perAccount.selectedFolderID = g.id; perAccount.reload() }
            await shot("look-per-account-gmail-\(tag)", RootView(), perAccount, 1200, 760, night, dir)
            Theme.look = .classic
            let lookPage = fresh(); lookPage.settings.lookPerAccount = true
            await shot("settings-look-per-account-\(tag)", LookPane(), lookPage, 760, 640, night, dir)
            Theme.look = .classic
            // New in 0.6: the menu bar list and its Settings page
            let menu = fresh(); menu.checkFinished = Date()
            await shot("menubar-\(tag)", MenuBarPanel(), menu, 400, 520, night, dir)
            let trouble = fresh(); trouble.syncProblem = "Gmail: the password was not accepted"
            await shot("menubar-problem-\(tag)", MenuBarPanel(), trouble, 400, 520, night, dir)
            await shot("settings-menubar-\(tag)", MenuBarPane(), fresh(), 680, 480, night, dir)
            await shot("settings-guide-\(tag)", GuideView(), fresh(), 600, 1500, night, dir)
            await shot("settings-whatsnew-\(tag)", WhatsNewView(), fresh(), 600, 1100, night, dir)
            // New in 0.21: notices, Safe mode strip, sender banners, link question, More menu, lock, Security page, signs.
            let told = fresh()
            told.tell("iCloud has no Archive folder yet — press C to check for mail", .warning, action: .checkAgain)
            await shot("notice-window-\(tag)", RootView(), told, 1200, 760, night, dir)
            await shot("notices-\(tag)", NoticeSamples(), fresh(), 760, 190, night, dir)
            let safe = fresh(); safe.settings.safeMode = true
            await shot("safe-mode-\(tag)", RootView(), safe, 1200, 760, night, dir)
            let faked = fresh()
            var odd = MailMessage(accountID: Demo.icloud.id, folderPath: "INBOX", uid: 40, messageID: "<f1@mailbox.example>", inReplyTo: nil, references: [],
                                  subject: "New bank details for the berth", from: Person(name: "anna@example.com", address: "anna.berg@mailbox.example"),
                                  to: [Demo.me], date: Date().addingTimeInterval(-600), isRead: false, hasAttachment: false,
                                  preview: "Please pay the berth to my new account this week.")
            odd.replyTo = "pay@other-place.example"; odd.authResults = "mx.example; dmarc=fail spf=fail"
            try? faked.store.save(messages: Threading.assign([odd]))
            try? faked.store.save(body: MailBody(text: "Hi,\nplease pay the berth to my new account this week.\nAnna"), for: odd.id)
            faked.reload()
            if let c = faked.conversations.first(where: { $0.subject.hasPrefix("New bank details") }) { faked.select(conversationID: c.id) }
            await shot("sender-banner-\(tag)", RootView(), faked, 1200, 760, night, dir)
            await shot("link-question-\(tag)", LinkQuestionSample(), fresh(), 520, 400, night, dir)
            await shot("more-menu-\(tag)", MoreMenuSample(), fresh(), 340, 360, night, dir)
            await shot("lock-\(tag)", LockScreen(), fresh(), 600, 360, night, dir)
            await shot("settings-security-\(tag)", SecurityPane(), fresh(), 680, 1100, night, dir)
            await shot("signs-\(tag)", SignsBoard(), fresh(), 760, 520, night, dir)
        }
        exit(0)
    }

    private static func shot<V: View>(_ name: String, _ view: V, _ model: AppModel, _ w: CGFloat, _ h: CGFloat, _ night: Bool, _ dir: String) async {
        // `--only a,b`: draw only the pictures whose names start with one of these (a quick look round).
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--only"), args.indices.contains(i + 1),
           !args[i + 1].split(separator: ",").contains(where: { name.hasPrefix(String($0)) }) { return }
        let rect = NSRect(x: 0, y: 0, width: w, height: h)
        let root = view.environment(model).frame(width: w, height: h).background(Color(nsColor: .windowBackgroundColor))
        let host = NSHostingView(rootView: root)
        let window = NSWindow(contentRect: rect, styleMask: [.titled], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: night ? .darkAqua : .aqua)
        window.contentView = host
        host.frame = rect
        host.layoutSubtreeIfNeeded()
        try? await Task.sleep(for: .milliseconds(700))
        host.layoutSubtreeIfNeeded()
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        if let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
        }
        window.contentView = nil
    }
}

// MARK: Pictures of things that cannot be drawn directly (a menu, an alert) or that gather many marks in one place.
// Each uses the app's own words and colours: the real notice line, the real link question words, the real More list.

/// Four notice lines, one of each kind, as the window shows them (0.21).
private struct NoticeSamples: View {
    var body: some View {
        VStack(spacing: 0) {
            NoticeLine(notice: Notice(kind: .problem, text: "iCloud did not accept the password. Open Settings › Accounts and sign in again.", action: .signIn(nil)), close: {})
            NoticeLine(notice: Notice(kind: .warning, text: "iCloud has no Archive folder yet — press C to check for mail", action: .checkAgain), close: {})
            NoticeLine(notice: Notice(kind: .info, text: "Snooze is off while you search."), close: {})
            NoticeLine(notice: Notice(kind: .success, text: "Sent to Anna Berg."), close: {})
            Spacer(minLength: 0)
        }
    }
}

/// The "Open …?" question for a link whose site carries another address inside it (the words come from LinkRules).
private struct LinkQuestionSample: View {
    var body: some View {
        let q = LinkRules.question(for: URL(string: "https://harbour-offers.example/go/https://bank.example/login")!)
        VStack(spacing: 10) {
            Image(systemName: "link").font(.largeTitle).foregroundStyle(Theme.warning)
            Text(q.title).font(.headline)
            Text(q.detail).font(.callout).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button("Cancel") {}.controlSize(.large).frame(maxWidth: .infinity)
                Button("Open") {}.controlSize(.large).frame(maxWidth: .infinity)
            }
        }
        .padding(18).frame(width: 300)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .windowBackgroundColor)).shadow(radius: 8))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The list the "More" button under a conversation opens, with each line's key.
private struct MoreMenuSample: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("More", systemImage: "ellipsis.circle").foregroundStyle(Theme.conversation).font(.headline)
            VStack(alignment: .leading, spacing: 5) {
                ForEach(MoreActionsMenu.actions) { a in
                    Label(MenuWords.line(a, model.settings), systemImage: a.symbol).font(.body)
                }
            }
            .padding(8).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .controlBackgroundColor)).shadow(radius: 3))
            Spacer(minLength: 0)
        }
        .padding(10)
    }
}

/// Every sign of the app in one picture, two columns, each with its meaning in a few words (the guide's "Signs in this app").
private struct SignsBoard: View {
    var body: some View {
        let rows: [(AnyView, String)] = [
            (AnyView(UnreadDot()), "Not read"),
            (AnyView(Text("New").font(.caption.bold()).foregroundStyle(.white).padding(.horizontal, 5).background(Capsule().fill(Theme.list))), "Arrived since you last looked"),
            (AnyView(Image(systemName: "star.fill").foregroundStyle(Theme.star)), "Starred"),
            (AnyView(AccountTag(account: Demo.icloud)), "Which account"),
            (AnyView(Image(systemName: "trash.fill").foregroundStyle(Theme.danger)), "Red: Trash, danger, went wrong"),
            (AnyView(Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.warning)), "Orange: check this"),
            (AnyView(Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.success)), "Done, signed in"),
            (AnyView(Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.list)), "Chosen"),
            (AnyView(Image(systemName: "pencil.circle.fill").foregroundStyle(Theme.keys)), "A key you changed"),
            (AnyView(Image(systemName: "line.3.horizontal.decrease.circle").foregroundStyle(Theme.list)), "Unread only"),
            (AnyView(Image(systemName: "calendar.badge.plus").foregroundStyle(Theme.calendar)), "Add to calendar"),
            (AnyView(Image(systemName: "magnifyingglass").foregroundStyle(Theme.search)), "Search"),
            (AnyView(Label("Pictures", systemImage: "photo.badge.exclamationmark").font(.caption).foregroundStyle(Color(red: 0.91, green: 0.30, blue: 0.52))), "Pictures hidden"),
            (AnyView(Label("Light page", systemImage: "sun.max.fill").font(.caption).foregroundStyle(Color.indigo.mix(with: .gray, by: 0.45))), "Mail on a light page"),
            (AnyView(Image(systemName: "info.circle.fill").foregroundStyle(Theme.calm)), "Invented mail"),
            (AnyView(Image(systemName: "lock.shield.fill").foregroundStyle(.orange)), "Safe mode is on"),
            (AnyView(Image(systemName: "exclamationmark.octagon.fill").foregroundStyle(Theme.danger)), "A problem; stays until closed"),
            (AnyView(Image(systemName: "arrowshape.turn.up.left.fill").foregroundStyle(.orange)), "Answers asked to go elsewhere"),
        ]
        let half = (rows.count + 1) / 2
        HStack(alignment: .top, spacing: 18) {
            ForEach(0..<2, id: \.self) { col in
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(Array(rows.enumerated()).filter { col == 0 ? $0.offset < half : $0.offset >= half }, id: \.offset) { _, r in
                        HStack(spacing: 10) {
                            r.0.frame(width: 90, alignment: .center)
                            Text(r.1).font(.body)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(16).frame(maxHeight: .infinity, alignment: .top)
    }
}
