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
            await shot("settings-safety-\(tag)", SafetyPane(), fresh(), 680, 360, night, dir)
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
