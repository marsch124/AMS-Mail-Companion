import SwiftUI

/// One group of lines in a version's entry.
struct WhatsNewGroup: Identifiable { let title: String; let lines: [String]; var id: String { title } }
struct WhatsNewEntry: Identifiable { let version: String; let date: String; let groups: [WhatsNewGroup]; var id: String { version } }

enum WhatsNewLog {
    /// Every version, newest first. The same text lives in Docs/whats-new/<version>.md.
    static let entries: [WhatsNewEntry] = [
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
        case "Writing": Theme.list; case "Safety": Theme.conversation; default: .secondary
        }
    }
}
