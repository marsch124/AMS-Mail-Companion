import SwiftUI
import MailCompanionCore

/// "How it works": each part = a picture (added later as `guide-<part>-day` / `-night`) and a few one-sentence lines.
struct GuidePart: Identifiable {
    let slug: String, title: String, symbol: String, tint: Color, lines: [String]
    /// Where the numbered circles sit on the picture: spot 1 belongs to line 1, and so on. Each is (x, y) as parts of
    /// the picture's width and height, 0…1 from the top left. Fewer spots than lines is fine (a line without a place).
    var spots: [(Double, Double)] = []
    var id: String { slug }
}

enum GuideContent {
    /// `key` gives the key the user has now for an action ("R", "⇧R").
    static func parts(key k: (MailAction) -> String) -> [GuidePart] {
        [
            GuidePart(slug: "window", title: "The window", symbol: "rectangle.split.3x1", tint: Theme.folders, lines: [
                "Three columns: folders on the left, the mail list in the middle, the conversation on the right.",
                "The folders are a tree: each account has its own folders, and a small arrow opens or closes the sub-folders.",
                "Inboxes, Favourites and Recently used stay on top; a number shows only for the waiting mail in the Inboxes.",
                "Drag a divider between the columns to change a width; double-click it to go back to the start width.",
                "The window opens at a size that fits your screen, and the Mac remembers the size you drag it to.",
                "Press \(k(.toggleFolders)) to hide or show the folder column.",
                "On the Mac each row in the list starts with a round picture (the sender's photo from your Contacts, or else the sender's letters), then the sender, the subject in grey, and a light-grey line with the first words of the mail.",
                "A filled dot in front of a row means not read yet; the sender's name is never bold.",
                "Press \(k(.checkNow)) to check for new mail now: the button says \"Checking…\" while it runs and \"Checked just now\" when it went well; it also checks by itself every 5 minutes.",
                "The down and up arrows (or \(k(.nextConversation)) and \(k(.previousConversation))) walk the mail list; each mail shows on the right at once.",
                "Press \(k(.switchAccount)) to switch to the other account's Inbox, \(k(.firstInbox)) for the first account's and \(k(.secondInbox)) for the second's; the boxes sit beside the Inboxes.",
            ], spots: [(0.32, 0.045), (0.175, 0.5)]),
            GuidePart(slug: "list-swipe", title: "The mail list", symbol: "hand.draw", tint: Theme.list, lines: [
                "Swipe a mail from left to right: a short swipe uncovers Move and Archive, and a long swipe archives it.",
                "Swipe a mail from right to left: a short swipe uncovers Read or Unread and Trash, and a long swipe moves it to the Trash.",
                "The Trash asks first (\"Move this mail to the Trash?\"), unless \"Long swipe deletes without asking\" is on in Settings; Undo brings it back.",
                "A right-click on a row gives the same choices.",
                "The small menu \"Sort by\" above the list has Newest first, Oldest first, Sender A\u{2013}Z, Subject A\u{2013}Z and Not read first; it is remembered.",
                "The button next to Sort (an envelope with a dot; hover says \"Unread only\") shows only mail you have not read; the mail you have open stays in the list until you pick another; it is remembered.",
                "The size of a mail, such as \"86 KB\", shows beside the time; small mails show none. At every check the newest 200 mails of a checked folder get their size filled in, so older mail shows it too.",
                "Right-click a round picture to choose your own for that sender, or drag a picture file (or a picture from a web page or Photos) onto it; \"Back to the automatic picture\" undoes it. Your own pictures travel through iCloud to your other devices.",
                "Photos come from your Contacts app; Settings under Look has the switch \"Use photos from Contacts\", and they stay on this Mac.",
            ]),
            GuidePart(slug: "list-chosen", title: "Several mails", symbol: "checklist", tint: Theme.list, lines: [
                "\u{2318}-click adds or takes away one mail; \u{21E7}-click picks a run; \u{2318}A picks all.",
                "The right column says \"3 chosen\" and offers Archive (\(k(.putAway))), Move\u{2026} (\(k(.move))), Move to Trash, Mark read and Mark not read.",
                "The keys act on all chosen mails, and Undo takes back all of them.",
                "Move needs all chosen mails in one account; Archive works across both accounts.",
                "Reply, Forward, Add to calendar, PARAGON task and Block are greyed out until one mail is chosen.",
            ]),
            GuidePart(slug: "all-inboxes", title: "All Inboxes", symbol: "tray.2", tint: Theme.folders, lines: [
                "The top row of \"Inboxes\" shows iCloud and Gmail in one list, newest first.",
                "Each row's dot has the colour of its account.",
                "Archive and Move work there as in each inbox.",
            ]),
            GuidePart(slug: "menubar", title: "Menu bar", symbol: "menubar.rectangle", tint: Theme.list, lines: [
                "An envelope in the menu bar shows your mail; Settings › Menu bar turns it off.",
                "A plain envelope means no new mail, a blue filled envelope with a number means that many mails are not read, an orange one with ! means a problem.",
                "Rest the pointer on the envelope to see the newest mail and when it was last checked; on an orange one it says what is wrong.",
                "A click opens a list of the newest mails, grouped by sender; point at a mail to see Read and Archive.",
                "A click on a mail opens the window at that mail; the bottom has Check now, Settings and Open Mail Companion.",
                "A two-finger click on the envelope gives a menu to check, open, go through the Inbox, open Settings or quit.",
                "Closing the window keeps the app running in the menu bar; Quit ends it, and \"Open at login\" brings the envelope back after a restart.",
            ]),
            GuidePart(slug: "conversations", title: "Conversations", symbol: "bubble.left.and.bubble.right", tint: Theme.conversation, lines: [
                "A conversation shows the newest mail first, at the top and open; the next-newest is open too, and older mails follow as grey one-liners (iPhone and iPad: newest first too, all open).",
                "Every person has a colour, and your own mails stand on the right.",
                "Repeated quotes are folded away, also in designed mail; \"Show earlier text\" brings them back. A button under the one-liners, \"Open the 12 older messages\", opens them all.",
                "On the Mac a mail shows as its sender designed it, with colours and layout, always on a light page so it stays readable at night (the sun/moon icon beside the icon bar switches to a dark page); Settings under Look has the switch \"Show mail as designed\".",
                "A bar of icons over the mail has Reply, Reply to all, Forward, Archive, Move, Trash and Star; rest the pointer on one to see its key.",
                "Under the mail the bottom bar has all the buttons with their keys: Reply, Reply to all, Move, Archive, PARAGON task, Add to calendar, Star, Trash, Always file this sender, Block sender, and Unsubscribe when the mail offers it.",
                "Pictures from the internet stay hidden. A mail that has some shows a small round picture icon beside the icon bar: pink = hidden, green = shown; press it to switch (or press \(k(.loadPictures))).",
                "A long web address shows as a short link, such as \"example.so \u{2197}\"; click it to open the page; the app asks before it opens.",
                "Press \(k(.snooze)) to snooze a conversation until a time you pick; it leaves the list and comes back as waiting.",
                "Press \(k(.remindIfNoReply)) when you wrote last: if nobody answers by the time you pick, a line says so and the waiting list shows it.",
                "Press \(k(.waitingList)) to see what you wait for, and what is snoozed.",
                "A date or an amount in the mail text has a dotted underline: tap a date to add it to the calendar, tap an amount to copy it.",
                "Press \(k(.readingView)) for bigger text and a wider column; it is off at the start and remembered.",
            ]),
            GuidePart(slug: "search", title: "Search", symbol: "magnifyingglass", tint: Theme.search, lines: [
                "Press \(k(.search)) and type; results appear while you type.",
                "Narrow it by sender, date, file, account or folder with the buttons under the search line: \"All accounts\" picks one mail service, \"In folder…\" one folder.",
                "The button \"Search the server too\" under the search line also asks the mail server, so older mail that is not kept on this device is found.",
                "Or type a whole sentence, such as \"the invoice from Harbour office last spring\", and press \"Read my sentence\" or Return: the line \"Looking for: …\" says what it picked out.",
                "\"Search my exact words instead\" searches your sentence word by word, without the filters.",
                "A sentence is read on this Mac only, in English only; nothing leaves the Mac.",
                "Press \(k(.everythingWithPerson)) to see everything with the person of this conversation.",
                "Press \(k(.back)) to leave the search.",
            ], spots: [(0.252, 0.117), (0.252, 0.177), (0.252, 0.238), (0.705, 0.240)]),
            GuidePart(slug: "move", title: "Move and file", symbol: "folder", tint: Theme.folders, lines: [
                "Press \(k(.move)), type a few letters of a folder, press \(k(.openConversation)).",
                "Press \(k(.putAway)) to archive a conversation; \(k(.trash)) moves it to Trash.",
                "Press \(k(.goToFolder)) to jump to a folder.",
                "Press \(k(.undo)) to take a move back while the Undo bar is showing.",
            ]),
            GuidePart(slug: "filing", title: "Filing by itself", symbol: "folder.badge.plus", tint: Theme.folders, lines: [
                "Press \(k(.fileSenderAlways)) on an open mail, pick a folder, and mail from that sender goes there by itself from now on.",
                "After you move a mail from the Inbox into one of your folders, the Undo bar offers \"Always file <name> here\".",
                "It happens each time the app checks for mail; filed mail stays not read, and the bottom line says \"3 filed to Receipts\".",
                "Nothing is filed while Safe mode is on, and a blocked sender is never filed.",
            ], spots: [(0.572, 0.761), (0.735, 0.928)]),
            GuidePart(slug: "filing-rules", title: "Rules with several lines", symbol: "line.3.horizontal.decrease", tint: Theme.folders, lines: [
                "Settings › Filing › New rule makes a rule of several lines; Edit changes one.",
                "Each line is From, To or Cc, Subject or Mail text, plus the words it must have.",
                "\"all\" = every line must fit (and); \"any\" = one line is enough (or).",
                "Commas in one line are choices: \"invoice, receipt\" = either word.",
                "\"@shop.example\" = everyone there; subject and text words count as whole words.",
                "Mail text rules may need one more check for older mail.",
                "Each line can also say \"does not have\"; a rule of only those lines is refused.",
                "The rule shows how many Inbox mails it would catch, and \"Look in\" lets it file from another folder of the account.",
                "The Move box starts with the folders where that sender's mail went before.",
            ]),
            GuidePart(slug: "search-in", title: "Search in", symbol: "line.3.horizontal.decrease.circle", tint: Theme.search, lines: [
                "The small menu at the right end of the search field has two groups: where (All folders or This folder) and what to look in (Everything, Subject, From or To).",
                "Your choice is remembered, and Sort by also works on the results.",
                "The grey words in the empty field follow, for example \"Search subjects in iCloud Inbox\".",
            ]),
            GuidePart(slug: "paragon", title: "PARAGON task", symbol: "checkmark.square", tint: Theme.keys, lines: [
                "Press \(k(.paragonTask)) to send this conversation to PARAGON as a task.",
                "The task reads \"Subject \u{2014} from Name\", with a link \"Open the mail\" that brings you back to the mail.",
            ]),
            GuidePart(slug: "calendar", title: "Add to calendar", symbol: "calendar.badge.plus", tint: .red, lines: [
                "Press \(k(.addToCalendar)) or the button \"Add to calendar\" under a mail to make an event from it.",
                "The name, the start time and the Join link are read from the mail; the time zone (\"1pm ET\") becomes your own time.",
                "The grey line says which words the time came from; orange means no time was found, so check the start.",
                "Pick the calendar, change what you like, then Save — or Cancel (Esc) and nothing is added.",
                "Tick \"Also a PARAGON task to prepare\" to get a task in PARAGON's Inbox, due the day before or on the day.",
            ]),
            GuidePart(slug: "keys", title: "Keys", symbol: "keyboard", tint: Theme.keys, lines: [
                "Every button shows its key in a small box beside it.",
                "Press \(k(.commandBox)) to open Do anything, and type what you want.",
                "Press \(k(.showKeys)) to see all keys, in cards by topic.",
                "Press \(k(.filesList)) to see every mail that has files, newest first.",
                "In that window, type in the search box to find a key; Help opens this guide.",
                "Switch account has keys too: \(k(.switchAccount)), \(k(.firstInbox)) and \(k(.secondInbox)); they are also in the menu Go.",
                "Change a key in Settings under Keys.",
            ]),
            GuidePart(slug: "write", title: "Write and send", symbol: "square.and.pencil", tint: Theme.list, lines: [
                "Press \(k(.newMail)) to write, \(k(.reply)) to reply, \(k(.replyAll)) to reply to all, \(k(.forward)) to forward; a forward takes the files along.",
                "The Answers button puts one of your standard answers into the mail; \"Edit answers…\" there opens Settings under Answers, where Done, or Cancel and Save after a change, are at the bottom.",
                "A mail waits a few seconds before it leaves, so you can still take it back.",
                "Before it leaves, a note warns when it goes to 8 or more people, or when the greeting names someone you do not write to.",
                "On the Mac, \"Ideas\" in a reply offers three short answers written on this Mac; click one to use it.",
                "Mails go out from the account the conversation belongs to, with the name you typed under \"Your name\" for that account; change it later under Accounts by leaving the password empty and pressing \"Save name\".",
            ]),
            GuidePart(slug: "gothrough", title: "Go through", symbol: "rectangle.stack", tint: Theme.list, lines: [
                "Press \(k(.goThrough)) to go through the list one conversation at a time.",
                "The top says where you are, for example \"Go through · Inbox · 3 of 12\", with a thin blue bar.",
                "Press \(k(.nextConversation)) to skip, \(k(.previousConversation)) to go back one, \(k(.back)) to stop; all the usual keys work.",
                "At the end you see \"That is all for now\".",
            ]),
            GuidePart(slug: "block", title: "Block and unsubscribe", symbol: "hand.raised", tint: Theme.conversation, lines: [
                "Press \(k(.blockSender)) to block the sender; it asks first, and their Inbox mail moves to Junk.",
                "Press \(k(.unsubscribe)) to unsubscribe; the button shows only on mail that offers it, and it asks first.",
                "Press \(k(.undo)) right after a block to take it back; later, remove a block in Settings under Blocked.",
                "Nothing is deleted, and both are off while Safe mode is on.",
            ], spots: [(0.78, 0.94), (0.895, 0.94)]),
            GuidePart(slug: "statistics", title: "Statistics", symbol: "chart.bar", tint: Theme.search, lines: [
                "Press \(k(.statistics)) to see numbers about your mail.",
                "Waiting now, Mail per day, Top senders, Where it went, Time to answer and Busiest time.",
                "Each card has one colour; the words and numbers say which part is which.",
                "All of it is counted on this Mac only.",
            ]),
            GuidePart(slug: "looks", title: "Looks", symbol: "paintpalette", tint: Theme.folders, lines: [
                "Settings under Look has 11 looks in 4 rows of 3 tiles: Classic, Calm, Playful, Candy, Bleached, Sunny, Sleepy, iCloud, Google, Apple Mail and Gmail.",
                "Apple Mail looks very much like Apple's Mail; Gmail looks very much like Gmail on the web; Google is the look in Google's four colours.",
                "Each look has its own colours behind the three columns, its own mail cards, its own letters and its own corners.",
                "The meaning of each colour stays the same in every look.",
                "Switch on \"Each account its own look\" and the window takes the Apple Mail look on iCloud mail and the Gmail look on Gmail mail; a menu per account changes that.",
                "Look, Safety, Filing, Blocked and Answers change only when you press Save; Done shows while nothing changed, and Esc is Cancel.",
            ]),
            GuidePart(slug: "iphone", title: "On iPhone and iPad", symbol: "iphone", tint: Theme.list, lines: [
                "The iPad shows three columns like the Mac; the iPhone shows one at a time: folders, list, mail.",
                "Pull the list or the folders down to check for mail: a small note floats at the top: spinner, then a green tick and the time, gone after 3 seconds (orange ! = a problem, stays). It also checks every 5 minutes while open.",
                "The four swipes work as on the Mac.",
                "At the bottom of a mail: Reply, Archive, Move, Calendar and PARAGON.",
                "Tap a file under the mail text to look at it; Share from there sends it on.",
                "Filing rules, blocking, statistics, sentence search, keys and looks stay on the Mac.",
                "Settings and passwords come over through iCloud; if \"Needs sign-in\" shows in Settings, type the app password once.",
                "Snooze, reminders, the waiting list, All files, tappable dates and amounts and the Reading view work here too; Ideas are on the Mac only.",
            ]),
            GuidePart(slug: "safety", title: "Safety", symbol: "lock.shield", tint: Theme.conversation, lines: [
                "Nothing is ever deleted for real; Trash only.",
                "Safe mode in Settings makes the app read only; press Save there to switch it.",
                "The Trash question of the long swipe can be switched off there: \"Long swipe deletes without asking\".",
                "Pictures stay blocked until you allow them.",
                "Passwords stay in your iCloud Keychain.",
                "A red line on a file means a program or script: do not open it unless you expected it.",
                "A red banner \"Looks like a fake sender\" means the name and the address do not fit.",
                "A link that goes somewhere other than its words shows says where first; you decide.",
                "Settings › Security: lock with Touch ID or Face ID, FileVault check, Sign out everywhere, backup file of your rules.",
            ]),
        ]
    }
}

struct GuideView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Link("Course: learn it with a practice screen \u{2197}", destination: URL(string: "https://claude.ai/artifact/SqbSxR9zQn6Gx4fsSNkgu2")!)
                    .font(.headline)
                    .foregroundStyle(.blue)
                    .accessibilityIdentifier("guide-course")
                ForEach(GuideContent.parts(key: { model.settings.key(for: $0)?.label ?? "—" })) { part in
                    GuideSection(part: part)
                }
                SignsSection()
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("settings-guide")
    }
}

private struct GuideSection: View {
    let part: GuidePart
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(part.title, systemImage: part.symbol).font(.headline).foregroundStyle(part.tint)
            GuidePicture(slug: part.slug, spots: part.spots)
            LinesView(lines: part.lines)
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("guide-\(part.slug)")
    }
}

private struct LinesView: View {
    let lines: [String]
    var body: some View {
        ForEach(Array(lines.enumerated()), id: \.offset) { i, l in
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "\(i + 1).circle.fill").foregroundStyle(.secondary).imageScale(.small)
                Text(l).font(.callout).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// The picture of a part, found by name in the bundle. Missing → nothing. A click shows it bigger.
struct GuidePicture: View {
    #if os(macOS)
    static func picture(_ i: NSImage) -> Image { Image(nsImage: i) }
    #else
    static func picture(_ i: UIImage) -> Image { Image(uiImage: i) }
    #endif
    let slug: String
    var spots: [(Double, Double)] = []
    @Environment(\.colorScheme) private var scheme
    @State private var big = false
    #if os(macOS)
    private var image: NSImage? {
        NSImage(named: "guide-\(slug)-\(scheme == .dark ? "night" : "day")") ?? NSImage(named: "guide-\(slug)")
    }
    #else
    private var image: UIImage? {
        UIImage(named: "guide-\(slug)-\(scheme == .dark ? "night" : "day")") ?? UIImage(named: "guide-\(slug)")
    }
    #endif
    var body: some View {
        if let image {
            Button { big = true } label: {
                Self.picture(image).resizable().scaledToFit().overlay { GuideSpots(spots: spots, size: 15) }.frame(maxHeight: 170)
                    .clipShape(RoundedRectangle(cornerRadius: 6)).overlay(RoundedRectangle(cornerRadius: 6).stroke(.secondary.opacity(0.3)))
            }
            .buttonStyle(.plain).help("Click to see it bigger").accessibilityIdentifier("guide-picture-\(slug)")
            .sheet(isPresented: $big) {
                VStack(spacing: 8) {
                    Self.picture(image).resizable().scaledToFit().overlay { GuideSpots(spots: spots, size: 24) }
                    HStack { Spacer(); Button("Done") { big = false }.buttonStyle(FilledButtonStyle(color: Theme.list)).keyboardShortcut(.cancelAction).accessibilityIdentifier("guide-picture-done") }
                }
                .padding(12).frame(minWidth: 640, minHeight: 420)
            }
        }
    }
}

/// Every mark and colour in the app, with its meaning in a few plain words.
private struct SignsSection: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Signs in this app", systemImage: "info.circle").font(.headline).foregroundStyle(Theme.search)
            GuidePicture(slug: "signs")
            sign(AnyView(Circle().fill(Theme.list).frame(width: 9, height: 9)), "Filled dot: something in this conversation is not read yet.")
            sign(AnyView(Circle().stroke(Theme.list, lineWidth: 1.5).frame(width: 9, height: 9)), "Hollow ring: everything in this conversation is read.")
            sign(AnyView(HStack(spacing: 2) { ForEach(model.accounts.prefix(3)) { Circle().fill(Color(hex: $0.colourHex)).frame(width: 9, height: 9) } }), "Dot colour: the account the conversation belongs to; the same dot sits on each mail in the menu bar list.")
            sign(AnyView(Image(systemName: "envelope").foregroundStyle(.secondary)), "Plain outline envelope in the menu bar: no new mail.")
            sign(AnyView(Image(systemName: "envelope.fill").foregroundStyle(Theme.list)), "Blue filled envelope with a number: that many mails are not read in your Inboxes.")
            sign(AnyView(Image(systemName: "envelope.badge").foregroundStyle(.orange)), "Orange envelope with !: a problem; rest the pointer on it to see what.")
            sign(AnyView(Image(systemName: "star.fill").foregroundStyle(Theme.search)), "Star: you starred it.")
            sign(AnyView(Image(systemName: "video").foregroundStyle(.red)), "Red camera on the Add to calendar page: the mail has a video call link; it goes into the event.")
            sign(AnyView(Image(systemName: "paperclip")), "Paper clip: it has a file.")
            sign(AnyView(Text("New").font(.caption.weight(.semibold)).foregroundStyle(Theme.conversation)), "\"New\": it arrived since you last looked.")
            sign(AnyView(GuideKeyBox("R")), "Boxed letter beside a button: the key for that button.")
            sign(AnyView(Circle().fill(.orange).frame(width: 6, height: 6)), "Small dot in the key list: you changed this key.")
            sign(AnyView(Rectangle().fill(Theme.search.opacity(0.3)).frame(width: 22, height: 10)), "Amber strip: this is invented demo mail, nothing is real.")
            sign(AnyView(Image(systemName: "hand.raised").foregroundStyle(Theme.conversation)), "Raised hand: Block sender, and the Blocked list of Settings.")
            sign(AnyView(Image(systemName: "folder.badge.plus").foregroundStyle(Theme.folders)), "Folder with a plus: a filing rule (Always file this sender, and the Filing list of Settings).")
            sign(AnyView(Image(systemName: "person.crop.circle").foregroundStyle(Theme.folders)), "Person in a circle: a filing line about the sender (From).")
            sign(AnyView(Image(systemName: "person.2").foregroundStyle(Theme.folders)), "Two people: a filing line about who it went to (To or Cc).")
            sign(AnyView(Image(systemName: "text.bubble").foregroundStyle(Theme.folders)), "Speech bubble: a filing line about the subject.")
            sign(AnyView(Image(systemName: "doc.text").foregroundStyle(Theme.folders)), "Page with lines: a filing line about the words in the mail text.")
            sign(AnyView(Text("all \u{25BE}").font(.caption.weight(.semibold)).foregroundStyle(Theme.folders)), "\"all\" or \"any\" menu on a filing rule: all = every line must fit, any = one line is enough.")
            sign(AnyView((Text("Looking for:").bold().foregroundStyle(Theme.search)).font(.caption)), "\"Looking for:\" in amber under the search: what was picked out of your typed sentence.")
            sign(AnyView(Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.list)), "Ring with a tick on a look tile: the look you chose.")
            sign(AnyView(Capsule().fill(Theme.list).frame(width: 30, height: 3)), "Thin blue bar in Go through: how far you are through the list.")
            sign(AnyView(Capsule().fill(Theme.conversation).frame(width: 30, height: 2)), "Thin red line on the Undo bar: the time left to take it back.")
            sign(AnyView(Image(systemName: "lock.shield.fill").foregroundStyle(Theme.keys)), "Lock with a shield in Safety: always true, whatever you set.")
            sign(AnyView(HStack(spacing: 2) { Rectangle().fill(Theme.folders).frame(width: 14, height: 10); Rectangle().fill(Theme.list).frame(width: 14, height: 10); Rectangle().fill(.red).frame(width: 14, height: 10) }), "On a swipe: violet = Archive, lighter violet = Move, blue = Read or Unread, red = Trash (it asks \"Move this mail to the Trash?\" first, unless you switched the question off in Settings).")
            sign(AnyView(Label("Open", systemImage: "eye").font(.caption).foregroundStyle(Theme.list)), "A row with a file symbol, a name and \"Open\" (in the sender's colour): a file of the mail; tap to look at it.")
            sign(AnyView(Text("Could not get\u{2026}").font(.caption).foregroundStyle(.red)), "Red words under a file: it could not be fetched; tap again.")
            sign(AnyView(Text("example.so \u{2197}").font(.caption).foregroundStyle(Theme.list)), "\"example.so \u{2197}\": a link to a web page; click it to open.")
            sign(AnyView(Text("1 250 kr").font(.caption).underline(pattern: .dot).foregroundStyle(Theme.conversation)), "Dotted underline in the mail text: tap it; a date opens Add to calendar, an amount is copied.")
            sign(AnyView(Text("3 chosen").font(.caption.weight(.semibold)).foregroundStyle(Theme.list)), "\"3 chosen\" on the right: that many mails are picked; the buttons act on all of them.")
            sign(AnyView(Text("1").font(.system(size: 9, weight: .bold)).foregroundStyle(.white).frame(width: 15, height: 15).background(Circle().fill(Color.black.opacity(0.78)))), "Numbered black circle on a guide picture: the line with the same number under the picture.")
            sign(AnyView(Text("AB").font(.caption.weight(.bold)).foregroundStyle(.white).frame(width: 24, height: 24).background(Circle().fill(Theme.list))), "Round letters: who sent it (the sender's initials, in the sender's colour).")
            sign(AnyView(Image(systemName: "envelope.badge").font(.caption).foregroundStyle(Theme.list)), "Envelope with a dot above the list (hover: \"Unread only\"): filled with colour = only mail you have not read; press again to see all.")
            sign(AnyView(Text("86 KB").font(.caption).foregroundStyle(.secondary)), "\"86 KB\" beside the time: how big the mail is.")
            sign(AnyView(Image(systemName: "sun.max.fill").font(.caption).foregroundStyle(.orange)), "Orange sun beside the icon bar over a mail: the mail sits on a light page; press it for a dark page (indigo moon).")
            sign(AnyView(Image(systemName: "photo.badge.exclamationmark").font(.caption).foregroundStyle(.pink)), "Pink picture icon beside the icon bar over a mail: pictures from the internet are hidden; press it to show them.")
            sign(AnyView(Image(systemName: "photo.fill").font(.caption).foregroundStyle(.green)), "Green picture icon: pictures from the internet are shown; press it to hide them again.")
            sign(AnyView(HStack(spacing: 2) { ForEach(0..<3) { Circle().fill(Theme.people[$0]).frame(width: 9, height: 9) } }), "Colour in a conversation: one colour per person — the whole card by day, the name and a thin bar at night; in Candy the card's outline, in Bleached, iCloud and Gmail the name; your own mails stand on the right.")
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("guide-signs")
    }
    private func sign(_ mark: AnyView, _ words: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            mark.frame(width: 44, alignment: .center)
            Text(words).font(.callout).fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct GuideKeyBox: View {
    let text: String
    init(_ t: String) { text = t }
    var body: some View {
        Text(text).font(.caption.monospaced()).foregroundStyle(.secondary)
            .padding(.horizontal, 4).padding(.vertical, 1).overlay(RoundedRectangle(cornerRadius: 4).stroke(.secondary.opacity(0.5)))
    }
}

/// The numbered circles on a guide picture; the numbers match the lines under it.
private struct GuideSpots: View {
    let spots: [(Double, Double)]
    let size: CGFloat
    var body: some View {
        GeometryReader { g in
            ForEach(Array(spots.enumerated()), id: \.offset) { i, s in
                Text("\(i + 1)").font(.system(size: size * 0.62, weight: .bold)).foregroundStyle(.white)
                    .frame(width: size, height: size).background(Circle().fill(Color.black.opacity(0.78)))
                    .overlay(Circle().stroke(.white, lineWidth: 1))
                    .position(x: g.size.width * s.0, y: g.size.height * s.1)
            }
        }
        .allowsHitTesting(false)
    }
}
