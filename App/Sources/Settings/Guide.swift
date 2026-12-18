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
                "Inboxes, Favourites and Recently used stay on top; each account's folders follow as a tree.",
                "The search field and the Sort and Unread only buttons sit above the list.",
                "The conversation shows on the right as soon as you pick a mail.",
                "\"Check for mail now\" (\(k(.checkNow))) checks at once; it also checks by itself every 5 minutes.",
                "Under the list: Write (\(k(.newMail))). Under the conversation: all buttons with their keys, and More.",
                "Drag a divider to change a width; a double-click goes back to the start width.",
                "Press \(k(.toggleFolders)) to hide or show the folders; \(k(.switchAccount)) switches account.",
            ], spots: [(0.30, 0.68), (0.075, 0.278), (0.305, 0.113), (0.75, 0.70), (0.15, 0.976), (0.275, 0.973), (0.46, 0.68)]),
            GuidePart(slug: "list-swipe", title: "The mail list", symbol: "hand.draw", tint: Theme.list, lines: [
                "Each row: round picture, sender, subject in grey, the first words, and the time.",
                "A blue dot means not read; read mail has no dot.",
                "\"Sort\" picks the order; \"Unread only\" hides mail you have read.",
                "Swipe right: a short swipe shows Move and Archive, a long swipe archives.",
                "Swipe left: a short swipe shows Read and Trash, a long swipe moves to the Trash.",
                "The Trash asks first, unless \"Long swipe moves to Trash without asking\" is on in Settings › Safety.",
                "An empty list says why: \"No unread mail\" (with Show all), \"Loading…\", \"No mail here\".",
                "Drag a mail onto a folder to move it there.",
            ], spots: [(0.445, 0.335), (0.17, 0.36), (0.305, 0.113)]),
            GuidePart(slug: "list-chosen", title: "Several mails", symbol: "checklist", tint: Theme.list, lines: [
                "\u{2318}-click adds or takes away one mail; \u{21E7}-click picks a run; \u{2318}A picks all.",
                "The right column says \"3 chosen\" with Archive, Move, Trash, Mark read, Mark not read and Choose none.",
                "The keys act on all chosen mails, and Undo takes all of them back.",
                "Move needs one account; Archive works across both.",
            ], spots: [(0.46, 0.27), (0.55, 0.07), (0.545, 0.14), (0.73, 0.21)]),
            GuidePart(slug: "all-inboxes", title: "All Inboxes", symbol: "tray.2", tint: Theme.folders, lines: [
                "\"All Inboxes\" shows iCloud and Gmail in one list, newest first.",
                "A small tag on each row says which account it came from.",
                "The folder rows say how many mails are not read, for example \"3 not read\".",
                "Point at a folder and press \"+ Favourite\" to keep it under Favourites.",
            ], spots: [(0.02, 0.10), (0.455, 0.17), (0.155, 0.143), (0.075, 0.277)]),
            GuidePart(slug: "menubar", title: "Menu bar", symbol: "menubar.rectangle", tint: Theme.list, lines: [
                "A click on the envelope opens the newest mails by sender; point at one for Read and Archive.",
                "At the bottom: Check for mail now, Settings and Open the app.",
                "The envelope in the menu bar: blue with a number = mails not read; orange with ! = a problem.",
                "A click on a mail opens it in the window.",
                "When the app is locked, the list shows only \"Locked\" and \"Open the app\".",
                "\"Your other device wants to …? Open the app to answer.\" means a question from your other device waits in the window.",
                "Closing the window keeps the envelope; Settings › Menu bar turns it off.",
            ], spots: [(0.38, 0.19), (0.336, 0.96)]),
            GuidePart(slug: "conversations", title: "Conversations", symbol: "bubble.left.and.bubble.right", tint: Theme.conversation, lines: [
                "The newest mail is on top and open; each person has a colour, and your own mails stand on the right.",
                "\"New\" in blue marks a mail that arrived since you last looked.",
                "Repeated quotes are folded away; \"Show earlier text\" brings them back.",
                "The icon bar has Reply, Reply to all, Forward, Archive, Move, Trash and Star.",
                "\"Light page\" or \"Dark page\": the page a designed mail sits on; press to switch.",
                "\"Show original\" shows the mail as it came.",
                "\"Pictures\": pink = pictures from the internet are hidden, green = shown; press to switch (\(k(.loadPictures))).",
                "With more than 4 mails, the older ones are grey one-liners; \"Open the N older messages\" opens them.",
                "A file shows with a paper clip, its name and size, and \"Save…\".",
                "A date or amount with a dotted line: tap a date to add it to the calendar, an amount to copy it.",
            ], spots: [(0.025, 0.13), (0.30, 0.111), (0.17, 0.171), (0.80, 0.065), (0.55, 0.029), (0.84, 0.135)]),
            GuidePart(slug: "more", title: "More", symbol: "ellipsis.circle", tint: Theme.conversation, lines: [
                "\"More\" at the end of the buttons under a conversation has what has no button of its own.",
                "Snooze (\(k(.snooze))): the conversation leaves the list and comes back at the time you pick, or when someone replies.",
                "Remind me if no reply (\(k(.remindIfNoReply))): when you wrote last and nobody answers in time, you are told.",
                "Waiting for a reply (\(k(.waitingList))) lists what you wait for and what is snoozed.",
                "Each line shows its key; a grey line says why it cannot be used now.",
            ], spots: [(0.25, 0.07), (0.40, 0.185), (0.64, 0.266), (0.60, 0.59)]),
            GuidePart(slug: "search", title: "Search", symbol: "magnifyingglass", tint: Theme.search, lines: [
                "Press \(k(.search)) and type; results appear while you type, and the found words are pink.",
                "The buttons under the field narrow it: sender, date, file, account, folder.",
                "Type a whole sentence and press Return: \"Looking for: …\" says what it understood.",
                "\"Search the server too\" also finds older mail that is not on this device.",
                "Press \(k(.back)) to leave the search.",
            ], spots: [(0.27, 0.071), (0.38, 0.108), (0.455, 0.168)]),
            GuidePart(slug: "search-in", title: "Search in", symbol: "line.3.horizontal.decrease.circle", tint: Theme.search, lines: [
                "The small menu at the right of the field picks where (All folders or This folder) and what (Everything, Subject, From, To).",
                "The grey words in the empty field follow, for example \"Search subjects in iCloud Inbox\".",
                "Your choice is remembered.",
            ], spots: [(0.462, 0.07)]),
            GuidePart(slug: "move", title: "Move and file", symbol: "folder", tint: Theme.folders, lines: [
                "Press \(k(.move)), type a few letters of a folder, press Return.",
                "Press \(k(.putAway)) to archive; \(k(.trash)) moves to the Trash.",
                "Press \(k(.goToFolder)) to jump to a folder.",
                "Press \(k(.undo)) while the Undo bar shows: the mail goes back, also on the server.",
                "If it cannot go back, a line says where it is now, for example \"It is in Trash.\"",
            ], spots: []),
            GuidePart(slug: "filing", title: "Filing by itself", symbol: "folder.badge.plus", tint: Theme.folders, lines: [
                "Press \(k(.fileSenderAlways)) on a mail and pick a folder: that sender's mail goes there by itself.",
                "After you move a mail from the Inbox, the Undo bar offers \"Always file … here\".",
                "Filed mail stays not read; the line says \"3 filed to Receipts\".",
                "Nothing is filed in Safe mode, and a blocked sender is never filed.",
            ], spots: [(0.94, 0.893), (0.83, 0.978), (0.11, 0.978)]),
            GuidePart(slug: "filing-rules", title: "Rules with several lines", symbol: "line.3.horizontal.decrease", tint: Theme.folders, lines: [
                "Settings › Filing › New rule makes a rule of several lines.",
                "Each line is From, To or Cc, Subject or Mail text, with the words it must have.",
                "\"all\" = every line must fit; \"any\" = one line is enough.",
                "Commas are choices: \"invoice, receipt\" = either word.",
                "The rule says how many Inbox mails it would catch.",
            ], spots: []),
            GuidePart(slug: "paragon", title: "PARAGON task and link", symbol: "checkmark.square", tint: Theme.keys, lines: [
                "Press \(k(.paragonTask)) to send this conversation to PARAGON as a task.",
                "The task reads \"Subject \u{2014} from Name\" with a link \"Open the mail\".",
                "Marks that PARAGON reads (> # @ ! ~ ^) in a subject are made harmless.",
                "If PARAGON does not open, a line says \"PARAGON could not be opened.\"",
                "More \u{203A} Copy link copies a link to the mail (Mac: also \(k(.copyLink)) or a right-click on a mail).",
                "Paste it in AMS File Mate's \"A mail\" link or a note; a click opens the mail here.",
                "More \u{203A} Send to Subscriptions (Mac: also \(k(.sendToSubscriptions))) opens AMS Subscriptions with this mail; press Save there to keep it in \"Not checked yet\".",
                "If AMS Subscriptions is not on this device, a line says so.",
            ], spots: [(0.47, 0.39)]),
            GuidePart(slug: "calendar", title: "Add to calendar", symbol: "calendar.badge.plus", tint: Theme.calendar, lines: [
                "Press \(k(.addToCalendar)) to make an event from the mail.",
                "The name, start time and Join link are read from the mail; \"1pm ET\" becomes your own time.",
                "Return in Notes makes a new line; Save or Cancel (Esc) closes the page.",
                "Tick \"Also a PARAGON task to prepare\" for a task the day before or on the day.",
                "An orange line means no time was found, so check the start.",
                "When Save is grey, a line under it says why.",
            ], spots: [(0.34, 0.034), (0.54, 0.318), (0.67, 0.565), (0.66, 0.68)]),
            GuidePart(slug: "keys", title: "Keys", symbol: "keyboard", tint: Theme.keys, lines: [
                "Press \(k(.showKeys)) to see all keys in cards; type to find one.",
                "Change a key in Settings › Keys, then Save (or Cancel); a green pencil marks a key you changed.",
                "Every button shows its key in a small box.",
                "Press \(k(.commandBox)) for Do anything; a grey line there says why it cannot be used now.",
                "A key that cannot act now says why in the line at the top.",
                "\u{2318}N, \u{2318}F, \u{2318}P, \u{2318}S and \u{2318}O are kept for Write, Search and the Mac.",
                "Letter keys work right after a click in a designed mail.",
            ], spots: [(0.30, 0.083), (0.48, 0.962)]),
            GuidePart(slug: "write", title: "Write and send", symbol: "square.and.pencil", tint: Theme.list, lines: [
                "From shows the account the mail goes out from.",
                "Answers puts in one of your standard answers; Ideas offers three short replies written on this Mac.",
                "\"Add copy lines\" adds lines for copies and secret copies.",
                "\"Add file…\" adds a file.",
                "Press \(k(.newMail)) to write, \(k(.reply)) to reply, \(k(.replyAll)) to reply to all, \(k(.forward)) to forward.",
                "An orange line warns when it goes to 8 or more people, or the greeting names someone else.",
                "A mail waits a few seconds before it leaves, so you can still take it back.",
                "If the copy in Sent fails, a line says so; the mail was still sent.",
            ], spots: [(0.27, 0.028), (0.157, 0.845), (0.36, 0.114), (0.14, 0.905)]),
            GuidePart(slug: "gothrough", title: "Go through", symbol: "rectangle.stack", tint: Theme.list, lines: [
                "Press \(k(.goThrough)) to go through the list one conversation at a time.",
                "The top says where you are, for example \"3 of 12\", with a thin blue bar.",
                "Press \(k(.nextConversation)) to skip, \(k(.previousConversation)) to go back, \(k(.back)) to stop.",
                "At the end a green seal says \"That is all for now\".",
            ], spots: [(0.40, 0.75), (0.58, 0.063), (0.39, 0.976)]),
            GuidePart(slug: "block", title: "Block and unsubscribe", symbol: "hand.raised", tint: Theme.conversation, lines: [
                "Press \(k(.blockSender)) to block the sender; it asks first, and their Inbox mail moves to Junk.",
                "Press \(k(.unsubscribe)) to unsubscribe; the question shows the sender's address and the site it goes to.",
                "A note says when that site is not the sender's own site.",
                "Press \(k(.undo)) right after a block to take it back; later, in Settings › Blocked.",
            ], spots: [(0.462, 0.975), (0.705, 0.975)]),
            GuidePart(slug: "statistics", title: "Statistics", symbol: "chart.bar", tint: Theme.search, lines: [
                "Press \(k(.statistics)) to see numbers about your mail.",
                "Not read now, Mail per day, Top senders, Where it went, Time to answer, Busiest time.",
                "All of it is counted on this Mac only.",
            ], spots: []),
            GuidePart(slug: "looks", title: "Looks", symbol: "paintpalette", tint: Theme.folders, lines: [
                "Settings › Look has 11 looks; the ring with a tick shows the one you chose.",
                "\"Each account its own look\" gives each account a look of its own.",
                "The page has three parts: Look, List and Mail.",
                "The signs keep their colour in every look.",
                "Cancel and Save are at the bottom; Esc is Cancel.",
            ], spots: [(0.323, 0.16), (0.30, 0.868)]),
            GuidePart(slug: "notices", title: "When something goes wrong", symbol: "exclamationmark.bubble", tint: Theme.conversation, lines: [
                "Red: a problem; it stays until you close it or it is fixed.",
                "Orange: check this; it stays too.",
                "Grey: for your information; it goes after 6 seconds.",
                "Green: done; it goes after 6 seconds.",
                "A button on the line helps, for example Settings or Check again.",
                "A read or star mark the server refused is kept and tried again at each check.",
            ], spots: [(0.70, 0.133), (0.70, 0.40), (0.70, 0.643), (0.70, 0.862), (0.80, 0.27)]),
            GuidePart(slug: "safe-mode", title: "Safe mode", symbol: "lock.shield", tint: Theme.warning, lines: [
                "A strip at the top says \"Safe mode is on — nothing is changed or sent.\"",
                "In Safe mode the app only reads: no Archive, Move, Trash, marks or sending.",
                "\"Turn off\" on the strip ends it.",
            ], spots: [(0.27, 0.06), (0.585, 0.875), (0.925, 0.06)]),
            GuidePart(slug: "sender-banner", title: "Warnings about a sender", symbol: "exclamationmark.triangle", tint: Theme.danger, lines: [
                "Red \"Looks like a fake sender\": the name and the address do not fit.",
                "Red \"could not be proven to come from …\": your mail server's check failed.",
                "Orange with a reply arrow: the mail asks that answers go to another place; Reply still writes to the sender.",
                "Be careful with links, files and any request for money or passwords.",
            ], spots: [(0.012, 0.28), (0.012, 0.446), (0.012, 0.58)]),
            GuidePart(slug: "link-question", title: "Links", symbol: "link", tint: Theme.list, lines: [
                "\"Open …?\" always names the site you really go to.",
                "\"Careful:\" means the link hides another address; you decide.",
                "A plain http link and a link to a number are told too.",
                "A mail link opens with only the address and the subject.",
            ], spots: [(0.13, 0.33), (0.06, 0.45)]),
            GuidePart(slug: "iphone", title: "On iPhone and iPad", symbol: "iphone", tint: Theme.list, lines: [
                "The iPhone shows one column at a time; the iPad starts with the list and the mail.",
                "Pull down to check for mail; the same coloured lines as on the Mac tell what happened.",
                "The four swipes work as on the Mac; a hint shows them once.",
                "Under a mail: Reply (hold for Reply to all and Forward), Archive, Move, Calendar, PARAGON and More.",
                "Write has Also send to, Secret copy to, and Add file….",
                "Settings › Accounts › Add account tests the password before it keeps it.",
                "When iCloud refuses a password, the line says so with \"Sign in\"; Settings shows \"Needs sign-in\" for that account.",
                "Invented mail has a strip with \"Add my mail account\".",
                "Settings › Safety check shows the lock, the passwords and the backup; Save now saves the backup from the iPhone too.",
            ], spots: []),
            GuidePart(slug: "safety", title: "Safety", symbol: "shield.lefthalf.filled", tint: Theme.conversation, lines: [
                "Safety check: the lock, the passwords and the backup in one place; a green seal is fine, an orange triangle needs a look.",
                "The button beside a row fixes it: Turn on, Sign in or Save now.",
                "\"Remind me every week\": while the backup is a week old, a notice asks once a week; closing it asks again a week later.",
                "Safe mode makes the app read only; press Save to switch it.",
                "\"Long swipe moves to Trash without asking\" switches the Trash question off.",
                "Nothing is ever deleted for real; Trash only.",
                "Pictures from the internet stay hidden until you allow them.",
                "A red line on a file means a program; an orange line means it can hide one (zip, macros, old Office files).",
            ], spots: [(0.02, 0.085), (0.80, 0.283), (0.02, 0.342), (0.02, 0.452), (0.02, 0.623), (0.02, 0.81), (0.02, 0.86)]),
            GuidePart(slug: "security", title: "Security and the lock", symbol: "lock", tint: Theme.conversation, lines: [
                "Lock: Touch ID, Face ID or your password; it covers every window and the menu bar list.",
                "It locks at once when the screen locks or the Mac sleeps, and after a minute away.",
                "Passwords live in your iCloud Keychain; \"Keep passwords on this Mac only\" keeps them here.",
                "The page lists what travels through iCloud and what never does.",
                "Sign out everywhere removes the passwords, and the mail copy on this Mac when ticked.",
                "Save my rules and answers to a file… asks \"Protect the file with a password?\"; at least 8 letters, and without it the file cannot be read back.",
                "When another device wants to turn the lock off or change an account, this one asks first.",
            ], spots: [(0.015, 0.367), (0.015, 0.41), (0.015, 0.226), (0.015, 0.632), (0.015, 0.828), (0.015, 0.962)]),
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

/// Every mark and colour in the app, with its meaning in a few plain words (0.21: one meaning per sign).
private struct SignsSection: View {
    @Environment(AppModel.self) private var model
    private static let pink = Color(red: 0.91, green: 0.30, blue: 0.52)
    private static let pageColour = Color.indigo.mix(with: .gray, by: 0.45)
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Signs in this app", systemImage: "info.circle").font(.headline).foregroundStyle(Theme.search)
            GuidePicture(slug: "signs")
            group("Colours")
            sign(AnyView(Image(systemName: "trash.fill").foregroundStyle(Theme.danger)), "Red: Trash, danger or something went wrong — nothing else.")
            sign(AnyView(Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.warning)), "Orange triangle: check this (Needs sign-in, a warning in Write, no time found, a refused key, a safety check row).")
            sign(AnyView(Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.success)), "Green seal with a tick: done, signed in, or fine in the safety check.")
            sign(AnyView(Image(systemName: "star.fill").foregroundStyle(Theme.star)), "Gold star: you starred it.")
            sign(AnyView(UnreadDot()), "Blue dot: not read. Read mail has no dot.")
            sign(AnyView(Text("New").font(.caption.bold()).foregroundStyle(.white).padding(.horizontal, 5).background(Capsule().fill(Theme.list))), "Blue \"New\": arrived since you last looked.")
            sign(AnyView(Image(systemName: "magnifyingglass").foregroundStyle(Theme.search)), "Pink: search, and the found words.")
            sign(AnyView(Image(systemName: "calendar.badge.plus").foregroundStyle(Theme.calendar)), "Violet calendar: Add to calendar.")
            sign(AnyView(HStack(spacing: 2) { ForEach(0..<3) { Circle().fill(Theme.people[$0]).frame(width: 9, height: 9) } }), "Colour in a conversation: one colour per person; your own mails stand on the right.")
            group("Lines at the top")
            sign(AnyView(Image(systemName: "exclamationmark.octagon.fill").foregroundStyle(.red)), "Red line: a problem; it stays until you close it.")
            sign(AnyView(Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)), "Orange line: check this; it stays until you close it.")
            sign(AnyView(Image(systemName: "info.circle.fill").foregroundStyle(.secondary)), "Grey line: for your information; it goes after 6 seconds.")
            sign(AnyView(Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)), "Green line: done; it goes after 6 seconds.")
            sign(AnyView(Image(systemName: "lock.shield.fill").foregroundStyle(.orange)), "Orange strip with a shield: Safe mode is on, nothing is changed or sent.")
            sign(AnyView(Image(systemName: "info.circle.fill").foregroundStyle(Theme.calm)), "Slate strip with (i) on the Mac: invented mail to try the app.")
            group("Warnings with a mail")
            sign(AnyView(Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.danger)), "Red banner: the sender may be fake, or could not be proven.")
            sign(AnyView(Image(systemName: "arrowshape.turn.up.left.fill").foregroundStyle(.orange)), "Orange reply arrow: the mail asks that answers go to another place.")
            sign(AnyView(Image(systemName: "exclamationmark.octagon.fill").foregroundStyle(Theme.danger)), "Red line under a file: a program; do not open it unless you expected it.")
            sign(AnyView(Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.warning)), "Orange line under a file: it can hide a program (zip, macros, old Office file).")
            sign(AnyView(Image(systemName: "link").foregroundStyle(Theme.warning)), "\"Careful:\" in the link question: the link hides another address.")
            group("Marks and buttons")
            sign(AnyView(AccountTag(account: model.accounts.first ?? Demo.icloud)), "Small tag with a name: which account the mail or folder belongs to.")
            sign(AnyView(Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.list)), "Ring with a tick: the one you chose (a look, an account colour, From).")
            sign(AnyView(Image(systemName: "line.3.horizontal.decrease.circle").foregroundStyle(Theme.list)), "Filter sign \"Unread only\": shows only mail you have not read.")
            sign(AnyView(Image(systemName: "envelope.badge").foregroundStyle(Theme.list)), "Envelope with a dot: Mark not read.")
            sign(AnyView(Image(systemName: "pencil.circle.fill").foregroundStyle(Theme.keys)), "Green pencil in the key list: you changed this key.")
            sign(AnyView(GuideKeyBox("R")), "Boxed letter beside a button: the key for that button.")
            sign(AnyView(Label("Pictures", systemImage: "photo.badge.exclamationmark").font(.caption).foregroundStyle(Self.pink)), "Pink \"Pictures\": pictures from the internet are hidden; green = shown.")
            sign(AnyView(Label("Light page", systemImage: "sun.max.fill").font(.caption).foregroundStyle(Self.pageColour)), "\"Light page\" or \"Dark page\": the page a designed mail sits on.")
            sign(AnyView(Image(systemName: "ellipsis.circle").foregroundStyle(Theme.conversation)), "\"More\": the actions without a button of their own.")
            sign(AnyView(Image(systemName: MailAction.copyLink.symbol).foregroundStyle(Theme.keys)), "Two sheets: Copy link \u{2014} a link that opens this mail again.")
            sign(AnyView(Image(systemName: MailAction.sendToSubscriptions.symbol).foregroundStyle(Theme.keys)), "Arrow out of a box: Send to Subscriptions \u{2014} hands this mail to the other app AMS Subscriptions.")
            sign(AnyView(Image(systemName: "envelope.fill").foregroundStyle(Theme.unread)), "Blue envelope with a number in the menu bar: mails not read; orange with ! = a problem.")
            sign(AnyView(Image(systemName: "paperclip")), "Paper clip: the mail has a file.")
            sign(AnyView(Image(systemName: "lock.doc").foregroundStyle(Theme.keys)), "Document with a lock: the rules and answers file is protected with a password.")
            sign(AnyView(Image(systemName: "hand.raised").foregroundStyle(Theme.conversation)), "Raised hand: Block sender, and the Blocked list.")
            sign(AnyView(Image(systemName: "folder.badge.plus").foregroundStyle(Theme.folders)), "Folder with a plus: a filing rule.")
            sign(AnyView(Image(systemName: "moon.zzz").foregroundStyle(Theme.folders)), "Moon: snoozed; it comes back later.")
            sign(AnyView(Image(systemName: "hourglass").foregroundStyle(Theme.search)), "Hourglass: waiting for a reply.")
            sign(AnyView(Image(systemName: "sparkles").foregroundStyle(Theme.search)), "Sparkles: Ideas for a reply, written on this Mac.")
            sign(AnyView(Text("example.so \u{2197}").font(.caption).foregroundStyle(Theme.list)), "Short link with an arrow: a web page; it asks before it opens.")
            sign(AnyView(Text("1 250 kr").font(.caption).underline(pattern: .dot).foregroundStyle(Theme.conversation)), "Dotted line under words: tap a date to add it to the calendar, an amount to copy it.")
            sign(AnyView(Capsule().fill(Theme.list).frame(width: 30, height: 3)), "Thin blue bar: how far you are in Go through, and the time left to Undo.")
            sign(AnyView(HStack(spacing: 2) { Rectangle().fill(Theme.folders).frame(width: 14, height: 10); Rectangle().fill(Theme.moveTint).frame(width: 14, height: 10); Rectangle().fill(Theme.list).frame(width: 14, height: 10); Rectangle().fill(Theme.danger).frame(width: 14, height: 10) }), "On a swipe: violet = Archive, indigo = Move, blue = Read or not read, red = Trash.")
            sign(AnyView(Text("1").font(.caption2.bold()).foregroundStyle(.white).frame(width: 16, height: 16).background(Circle().fill(Color.black.opacity(0.78)))), "Numbered black circle on a picture here: the line with the same number.")
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("guide-signs")
    }
    private func group(_ title: String) -> some View {
        Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 4)
    }
    private func sign(_ mark: AnyView, _ words: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            mark.frame(width: 64, alignment: .center)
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
    private var big: Bool { size > 18 }
    var body: some View {
        GeometryReader { g in
            ForEach(Array(spots.enumerated()), id: \.offset) { i, s in
                Text("\(i + 1)").font(big ? .callout.bold() : .caption2.bold()).foregroundStyle(.white)
                    .frame(width: size, height: size).background(Circle().fill(Color.black.opacity(0.78)))
                    .overlay(Circle().stroke(.white, lineWidth: 1))
                    .position(x: g.size.width * s.0, y: g.size.height * s.1)
            }
        }
        .allowsHitTesting(false)
    }
}
