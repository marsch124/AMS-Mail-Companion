import SwiftUI

/// One group of lines in a version's entry.
struct WhatsNewGroup: Identifiable { let title: String; let lines: [String]; var id: String { title } }
struct WhatsNewEntry: Identifiable { let version: String; let date: String; let groups: [WhatsNewGroup]; var id: String { version } }

enum WhatsNewLog {
    /// Every version, newest first. The same text lives in Docs/whats-new/<version>.md.
    static let entries: [WhatsNewEntry] = [
        WhatsNewEntry(version: "0.2.4", date: "1 Dec 2026", groups: [
            WhatsNewGroup(title: "Speed", lines: [
                "Faster: walking the list with the down arrow no longer waits long for each mail.",
                "Before, every arrow press started new downloads for the whole conversation, again and again, and they all waited in one line, so the mail on screen came last.",
                "Now the mail on screen is always fetched first, each mail is fetched only once, and the next three in the list plus the top fifteen are fetched ahead.",
                "A folder is opened on the server once, not again for every mail.",
                "Changed: a mail is marked as read after it has been on screen for about a second. Walking past it with the arrows leaves it waiting.",
                "A mail you have opened once is kept on this Mac and shows at once the next time.",
            ]),
        ]),
        WhatsNewEntry(version: "0.2.3", date: "30 Nov 2026", groups: [
            WhatsNewGroup(title: "Signing in", lines: [
                "Fixed: adding your first mail account never worked. It always said \"The server answered, but showed no folders\".",
                "The cause: while the app still showed invented mail, the sign-in test asked the invented mail instead of the real server. Your password was not sent anywhere.",
                "Now the sign-in test always goes to the real iCloud or Gmail server over a secure line.",
                "A wrong app password now says so: \"iCloud did not accept the password\".",
            ]),
        ]),
        WhatsNewEntry(version: "0.2.2", date: "30 Nov 2026", groups: [
            WhatsNewGroup(title: "Night colours", lines: [
                "Night colours are new: before, the app used the day colours unchanged at night, so names and links looked dim and the mail cards turned muddy.",
                "Now every colour has a brighter night version of the same family (violet, blue, warm red, amber, green).",
                "At night a mail card is quiet grey with a thin bar in the person's colour; by day the cards keep their soft colour wash.",
                "Daylight looks exactly as before. The Calm and Playful looks get the same grey night cards.",
            ]),
        ]),
        WhatsNewEntry(version: "0.2.1", date: "30 Nov 2026", groups: [
            WhatsNewGroup(title: "Mail list", lines: [
                "The up and down arrows now walk the mail list and show each mail on the right at once.",
                "Before, the arrows only worked when the list itself had been clicked, and the mail on the right could stay the old one.",
                "J and K still do the same as the down and up arrows.",
            ]),
        ]),
        WhatsNewEntry(version: "0.2", date: "30 Nov 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "Go through, blocking, unsubscribing, statistics, standard answers, three looks and a window you can shape.",
                "The app has still never been run on real mail, and you are the first.",
                "Switch on Safe mode first (Settings › Safety) and keep Spark beside it.",
            ]),
            WhatsNewGroup(title: "Window", lines: [
                "The first time, the window now opens at a size that fits your screen, about 1181 × 754 on your MacBook Pro. Before, only a smallest size (900 × 520) was set and the Mac picked the rest.",
                "The Mac remembers the size you drag the window to.",
                "Two dividers now sit between the three columns; drag them to make a column wider or narrower. The widths are remembered.",
                "Double-click a divider to bring that column back to its start width: folders 210, mail list 340.",
                "Folders can be 160 to 320 wide and the mail list 260 to 520 (before, the list stayed between 280 and 420).",
                "The conversation never gets narrower than 380; when the window is small, the list gives way first, then the folders.",
            ]),
            WhatsNewGroup(title: "Go through", lines: [
                "Press Shift-G to go through the mail list one conversation at a time, centred and calm.",
                "The top says where you are, for example \"Go through · Inbox · 3 of 12\", with a thin blue bar under it.",
                "Skip (J) moves on without doing anything, Back one (K) goes back one, Stop (Esc or Shift-G) leaves.",
                "All the usual keys work inside it: put away, move, reply, star and the rest.",
                "When a conversation leaves the list because you filed it, it counts as handled and the next one slides in.",
                "At the end you see \"That is all for now\", how many you handled and skipped, and a button \"Back to the mail list\".",
            ]),
            WhatsNewGroup(title: "Blocking and unsubscribing", lines: [
                "Block sender (B) asks first, then blocks that address, and its mail in your Inbox moves to Junk.",
                "If the account has no Junk folder, the mail goes to Trash instead, and the line at the bottom says so.",
                "Undo (Z) takes the block away again and moves those mails back while the Undo bar is showing.",
                "To remove a block, open Settings › Blocked, press Remove beside it and press Save.",
                "In Settings › Blocked you can also block a whole domain by typing it, for example @example.com; pressing B blocks one address only.",
                "New mail from a blocked sender goes to Junk each time the app checks for mail, quietly and without an Undo bar. This works only while the app is open, and only for accounts that have a Junk folder.",
                "You cannot block your own addresses, your own mail provider as a whole, or a big provider such as gmail.com or icloud.com as a whole. Nothing is ever deleted: blocked mail only moves to Junk or Trash.",
                "Unsubscribe (Shift-U): the button shows only on a conversation whose mail offers it.",
                "It always asks first and tells you what will happen: send one request that asks them to stop (nothing else opens), send a short mail from your address, or open their page in your browser.",
                "Block sender and Unsubscribe are greyed out while Safe mode is on.",
            ]),
            WhatsNewGroup(title: "Statistics", lines: [
                "Press Shift-S for Statistics, counted from the mail on this Mac only; nothing leaves the Mac.",
                "Waiting now: how many are waiting in all Inboxes and in each account.",
                "Mail per day: received and sent over the last 28 days, with the busiest day.",
                "Top senders: the 8 who wrote most in the last 90 days, and how many of their mails are still in the Inbox.",
                "Where it went: the mail you received in the last 28 days, split into still in Inbox, put away or filed, Trash and Junk, with percents.",
                "Time to answer: the middle time between a mail arriving and your answer going out, last 90 days; it needs at least 3 answers.",
                "Busiest time: the hour and the weekday when most mail arrives, last 90 days.",
                "With fewer than 5 mails on this Mac it says \"Not enough mail on this Mac yet\".",
            ]),
            WhatsNewGroup(title: "Writing", lines: [
                "Standard answers: Settings › Answers keeps texts you use again and again. Add answer opens a small page with a title and a text, with Cancel and Save.",
                "Add three examples fills an empty list with three friendly texts you can change.",
                "Drag a line to change the order; Remove takes an answer out of the list.",
                "In the Write window the new Answers button puts an answer into your mail, at the cursor, or above the quoted mail when you have not clicked into the text yet. Edit answers… opens Settings.",
                "A line in the Write window reads \"Help with English: select text, right-click, Writing Tools\"; that is Apple's own help. The app has no AI service of its own.",
                "Your name: when you add an account, or sign in again, you can type \"Your name\". Mails now go out as \"Anna Berg <anna@example.com>\"; before, only the bare address.",
                "Forward now takes the files of the forwarded mail along; before, they were dropped. A file that cannot be fetched is named above the text, so you can add it by hand.",
            ]),
            WhatsNewGroup(title: "Looks and settings", lines: [
                "Settings › Look has three looks: Classic (the colours of 0.1), Calm (softer) and Playful (brighter, rounder corners). The meaning of each colour stays the same in every look.",
                "A look is shown as a tile with its five colours; the chosen one has a ring with a tick.",
                "Look and Safety now have Cancel and Save. Before, a change applied at once; now nothing changes until you press Save, and Escape is Cancel.",
                "Settings has two new tabs: Blocked and Answers.",
            ]),
            WhatsNewGroup(title: "Under the hood", lines: [
                "When the server renumbers a folder, the app notices and loads that folder again from the server. Only this Mac's copy is cleared, never the server.",
                "On port 587 the app refuses to send your password unless the line is secure first.",
                "The mail copy from 0.1 is kept: the database is updated in place and no mail has to be loaded again.",
            ]),
            WhatsNewGroup(title: "Not yet", lines: [
                "The app has still never been run on real mail. You are the first. Switch on Safe mode first and keep Spark beside it.",
                "Your settings stay on this Mac for now; they do not sync through iCloud yet.",
                "The iPhone version is not started.",
                "Gmail with Google's own sign-in screen: for now Gmail uses an app password.",
            ]),
        ]),
        WhatsNewEntry(version: "0.1", date: "30 Nov 2026", groups: [
            WhatsNewGroup(title: "Reading", lines: [
                "One window with three columns: your folders, the mail list, and the conversation.",
                "A conversation reads like a chat: oldest mail first, each mail shown once, even when it sits in several folders.",
                "Each person has their own colour; your own mails stand on the right.",
                "Text that is only a repeat of an earlier mail is folded away, so you read only what is new.",
                "A filled dot in the list means something in that conversation is not read yet; a hollow ring means all is read. The dot takes the colour of its account.",
                "Counts say \"3 waiting\", never \"3 unread\".",
                "Pictures in mails stay blocked until you allow them for that conversation.",
                "A mail with a file shows a paper clip; a mail that arrived since you last looked shows \"New\".",
                "The list shows 0, 1 or 2 lines of preview, as you choose in Look.",
            ]),
            WhatsNewGroup(title: "Search", lines: [
                "Search is instant: it looks through the copy of your mail kept on this Mac, never ranked, newest first.",
                "Narrow it by sender, date, a file, or a folder.",
                "\"Everything with this person\" gathers every mail to and from one person, across all accounts.",
                "Search tells you how far back it has looked.",
            ]),
            WhatsNewGroup(title: "Filing", lines: [
                "Move: press M, type a few letters of a folder's name, press Return. Folders you use most come first.",
                "Put away files a conversation in the archive; Trash moves it to Trash. Nothing is ever deleted for real.",
                "Go to folder (G) jumps to any folder the same way.",
                "Drag mails onto a folder to move them.",
                "After a move, Undo is offered for 5, 10, 20 or 30 seconds, as you choose in Look.",
                "PARAGON task (T) sends the conversation to PARAGON as a task with a link back to the mail.",
            ]),
            WhatsNewGroup(title: "Keys", lines: [
                "Every action has a key, printed in a small box beside its button.",
                "Command-K opens \"Do anything\": type what you want, press Return.",
                "Shift-? lists all keys. In Settings, Keys lets you change any key; a small dot marks the ones you changed.",
            ]),
            WhatsNewGroup(title: "Writing", lines: [
                "Write (N), Reply (R), Reply to all (Shift-R) and Forward (F) open a Write window.",
                "A sent mail waits for the Undo seconds before it leaves, so you can still take it back.",
                "Mails are sent from the account the conversation belongs to.",
            ]),
            WhatsNewGroup(title: "Accounts and settings", lines: [
                "Add iCloud Mail or Gmail with an app password; Settings explains how to make one in four short steps.",
                "Your password is kept in this Mac's Keychain. It is never written to iCloud or to a file.",
                "Each account has its own colour, chosen from 8, and can be signed in again or removed from this Mac. Your mail stays on the server.",
                "Until you add an account, the app shows invented mail with an amber strip on top. Nothing there is real and nothing leaves the Mac.",
                "Your settings (not your mail, never your passwords) are one small file that syncs through iCloud when this Mac has the app's iCloud folder. Each save keeps a safety copy, the last 7.",
            ]),
            WhatsNewGroup(title: "Safety", lines: [
                "Safe mode makes the app read only: nothing is moved, sent or changed while it is on.",
                "Nothing is ever deleted for real. Trash only.",
                "Pictures in mails stay blocked until you allow them.",
                "Passwords stay in the Keychain.",
            ]),
            WhatsNewGroup(title: "Not yet", lines: [
                "The iPhone: the same app will follow from the same code.",
                "Gmail with Google's own sign-in screen: for now Gmail uses an app password.",
                "Calm features: they are planned for a later version.",
            ]),
        ]),
    ]
}

struct WhatsNewView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(WhatsNewLog.entries) { e in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Version \(e.version)").font(.title3.weight(.semibold)).foregroundStyle(Theme.list)
                            Text(e.date).font(.callout).foregroundStyle(.secondary)
                        }
                        ForEach(e.groups) { g in
                            Text(g.title).font(.callout.weight(.semibold)).foregroundStyle(color(g.title)).padding(.top, 4)
                            ForEach(g.lines, id: \.self) { l in
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Text("•").foregroundStyle(.secondary); Text(l).font(.callout).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("settings-whats-new")
    }
    private func color(_ title: String) -> Color {
        switch title {
        case "Reading": Theme.conversation; case "Search": Theme.search; case "Filing": Theme.folders; case "Keys": Theme.keys
        case "Writing": Theme.list; case "Safety": Theme.conversation
        case "Read this first": Theme.search; case "Window": Theme.folders; case "Go through": Theme.list
        case "Blocking and unsubscribing": Theme.conversation; case "Statistics": Theme.search; case "Looks and settings": Theme.folders
        default: .secondary
        }
    }
}
