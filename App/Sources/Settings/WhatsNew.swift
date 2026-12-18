import SwiftUI

/// One group of lines in a version's entry.
struct WhatsNewGroup: Identifiable { let title: String; let lines: [String]; var id: String { title } }
struct WhatsNewEntry: Identifiable { let version: String; let date: String; let groups: [WhatsNewGroup]; var id: String { version } }

enum WhatsNewLog {
    /// Every version, newest first. The same text lives in Docs/whats-new/<version>.md.
    static let entries: [WhatsNewEntry] = [
        WhatsNewEntry(version: "0.24", date: "18 Dec 2026", groups: [
            WhatsNewGroup(title: "New", lines: [
                "Send to Subscriptions: a new action that opens AMS Subscriptions with a mail ready; press Save there and it goes into its \"Not checked yet\" list (nothing is stored before you save). It carries the link to the mail, the sender (name and address) and the subject.",
                "Mac: in the Mail menu (after Copy link), under More beneath a conversation, and in the right-click menu of a mail in the list (that mail, without opening it). Its key is \u{21E7}L (Shift and L; \u{21E7}S was already Statistics).",
                "iPhone and iPad: in the More menu at the bottom of a mail.",
                "A green line says \"Opened in AMS Subscriptions \u{2014} press Save there\". If AMS Subscriptions is not on the device, an orange line says \"AMS Subscriptions isn't installed on this device\" \u{2014} it never fails silently.",
                "Marks like \"&\", \"=\", \"+\" and \"#\" in a subject or a name arrive unchanged. Sender and subject are cut at 300 letters.",
                "It works in Safe mode (nothing on the server changes), but not while the app is locked.",
            ]),
            WhatsNewGroup(title: "Changed", lines: [
                "The guide's \"PARAGON task and link\" part has 2 more lines (8 lines; before 6).",
                "Signs in this app: one more sign \u{2014} arrow out of a box = Send to Subscriptions (44 signs; before 43).",
                "The All keys window has one more key in \"Tasks & blocking\": Send to Subscriptions, \u{21E7}L (6 keys there; before 5).",
            ]),
        ]),
        WhatsNewEntry(version: "0.23", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "New", lines: [
                "Copy link: a new action that puts a link to the open mail on the clipboard. Paste it in AMS File Mate (\"A mail\" link) or in any note; a click on it opens the mail here again.",
                "Mac: in the Mail menu (after Add to calendar), under More beneath a conversation, and in the right-click menu of a mail in the list (that mail, without opening it). Its key is L (for Link).",
                "iPhone and iPad: in the More menu at the bottom of a mail.",
                "It is the same link a PARAGON task already carries, so both open the same mail.",
                "A short green line says \"Link to the mail copied\". A mail without an address to link to says so in an orange line and copies nothing.",
                "It works in Safe mode (nothing on the server changes), but not while the app is locked.",
            ]),
            WhatsNewGroup(title: "Changed", lines: [
                "The guide's PARAGON part is now \"PARAGON task and link\" with 2 more lines (6 lines; before 4).",
                "Signs in this app: one more sign — two sheets = Copy link (43 signs; before 42).",
                "The All keys window has one more key in \"Tasks & blocking\": Copy link, L (5 keys there; before 4).",
            ]),
        ]),
        WhatsNewEntry(version: "0.22", date: "14 Dec 2026", groups: [
            WhatsNewGroup(title: "New", lines: [
                "Safety check: one place that shows the lock (on or off), where your passwords are kept (iCloud Keychain or this device only, and how many accounts need their password again) and how old your backup is, and whether it is locked with a password. Mac: at the top of Settings › Safety. iPhone and iPad: Settings › Safety check.",
                "Each row has a green seal (fine) or an orange triangle (check this), and a button beside it that fixes it: Turn on (the lock), Sign in (passwords), Save now (the backup).",
                "Weekly backup reminder: while your last rules and answers backup is a week old or older (or you have none), an orange notice asks once a week: \"Save a fresh copy, locked with your password\", with a Save now button. Save now opens the password question at once. Closing the notice asks again a week later.",
                "New switch \"Remind me every week to save the backup\" (on at the start), on the Safety check.",
                "A backup saved on any of your devices counts on all of them (through iCloud).",
            ]),
            WhatsNewGroup(title: "Changed", lines: [
                "The guide's iPhone picture is new: the list, an open mail and the Safety check (before: a picture from 0.11).",
                "The guide's Safety part has a new picture and 3 more lines (8 lines, 7 numbered circles; before 5 lines, 4 circles).",
                "Signs in this app: the green seal also means \"fine in the safety check\"; the orange triangle also marks a safety check row that needs a look.",
                "The All keys window uses the newest shared keys page (AMS-Keys 1.1.3; before 1.1.0).",
            ]),
        ]),
        WhatsNewEntry(version: "0.21", date: "14 Dec 2026", groups: [
            WhatsNewGroup(title: "Safety and privacy", lines: [
                "The lock now covers everything. Before: the menu bar list still showed your mail while the app was locked. Now: it shows only \"Locked\" and a button \"Open the app\". Every window and box is covered too.",
                "The lock closes at once when the screen locks, the Mac sleeps or someone switches user. Before: only after the app had been away for more than 60 seconds (that rule stays as well).",
                "A link from PARAGON (\"Open the mail\") does nothing while the app is locked; you are told to unlock first. It also opens in the window you already have, not a new one.",
                "\"Turn the lock off\" shows only when your device has no passcode at all. Otherwise the button says \"Try again\".",
                "While the Mac app is locked, keys, the Mail and Go menus and the menu bar's buttons no longer act on your mail.",
                "Opening the menu bar list no longer restarts the 1-minute lock timer.",
                "The password sentence is now correct: passwords live in your iCloud Keychain, encrypted so only your devices can read them, never in a file.",
                "New switch \"Keep passwords on this Mac only\" (iPhone: \"on this device only\"). Off at the start. When on, your other devices ask for the app password once.",
                "With \"Keep passwords on this device only\" on, signing in there no longer removes the iCloud copy your other devices use.",
                "If moving the passwords fails, the notice names the accounts and the ones already moved are put back.",
                "Remove account now says that the password also goes from iCloud Keychain and that your other devices ask first. It also removes that account's drafts, snoozes, reminders and favourite and recent folders. Before: those stayed behind.",
                "Snoozes and reminders of conversations that also belong to the other account stay when you remove one account.",
                "Sign out everywhere has a new switch \"Also remove the mail copy on this Mac\" (on at the start). It removes the mail copy, drafts, iPhone files and sender pictures from this device. Your mail stays on the servers.",
                "Settings that travel through iCloud are joined item by item. Before: the newer device's whole settings could replace the other's.",
                "When another device turns the lock off, adds or removes an account or changes a mail server, this device asks first: \"Your other device wants to \u{2026}\" with Allow and Not now. Before: it just happened.",
                "The menu bar list shows that question too (\"\u{2026} Open the app to answer.\").",
                "The first iCloud meeting after the update no longer brings back filing rules, blocked senders or answers you had removed.",
                "Recent folders and \"Unread only\" now stay on each device. The iCloud and Gmail server names are fixed and can no longer be changed by a settings file.",
                "Too many settings for iCloud: older snoozes and reminders are left out first; if it is still too big, a notice says so. Before: it failed without a word.",
                "Safety copies of your settings: at most one per hour, the 6 newest kept plus the newest of each of the last 7 days.",
                "The Security page now lists what travels through iCloud and what never does. Reminder subjects no longer travel at all.",
                "On the iPhone and iPad your files are protected while the device is locked; a file you opened is removed when you leave the app, or after a day at the latest.",
                "On the iPhone and iPad, settings and drafts are also saved just after the device locks.",
                "The backup file of your rules and answers now ends in \"(private)\".",
                "\"Save my rules and answers to a file\u{2026}\" now asks \"Protect the file with a password?\" (optional, at least 8 letters). Without the password the file cannot be read back; reading it back asks for it. Before: always plain text.",
                "Links: the \"Open \u{2026}?\" question now always names the site you really go to. \"Goes on to \u{2026}\" shows only for known click counters. An unknown site that carries another address inside the link gets a warning that starts with \"Careful:\" and names both.",
                "A link to a number instead of a name (like 192.168.1.1), in any spelling, is caught. A plain http link (not https) says that others on the network could see the page.",
                "A mail link (\"Write to \u{2026}?\") now opens with the address and subject only, and the question lists what was left out (copies, hidden copies, ready text, files).",
                "Designed mail can only load its own empty page. Pictures, web sockets, ftp and files are blocked before the mail is shown. If that cannot be set up, the mail shows as plain text with a note. Before: other apps or network places could be opened from a mail.",
                "A specially made mail can no longer freeze the window: very long mails are read in one pass, and only the first 1 MB of text (300 KB for folding old text and checking links) is worked on.",
                "Unsubscribe now shows the sender's address and the site it goes to. It refuses number addresses, this computer and home-network addresses, and does not follow a jump to another site.",
                "New: when the unsubscribe site is not the sender's own site, the question adds a note, for example \"Note: list.mailer.example is not shop.example, the sender's own site.\"",
                "Marks that PARAGON reads (> # @ ! ~ ^) in a subject or a name are made harmless, so a mail cannot set a date, tag or project in your task.",
                "About 60 more risky file kinds get a warning, and hidden letters that turn a file name backwards are caught.",
                "New: old Office files (.doc .dot .xls .xlt .ppt .pot .pps) get an orange line \"Older Office file \u{2014} it can carry macros. Open it only if you expected it\". Before: no warning.",
                "One cleaner for all file names; the ending is always kept. Files saved on the Mac get the mark \"came from a mail\", so the Mac checks them before they open.",
                "New red banners: \"known name, unknown address\" (a name you know on an address you never had), and \"This mail could not be proven to come from \u{2026}\" when the mail server's own check failed.",
                "Only the top check lines from your own mail service count, so a forged \"passed\" line in a mail cannot hide that warning.",
                "The fake-name check runs beside the window, so opening a mail stays quick.",
                "Big brand names hidden inside a longer address, and look-alike letters from other alphabets, are now caught as a fake sender.",
                "New orange line with a reply arrow when a mail asks that answers go to another place. Reply in this app still writes to the sender.",
            ]),
            WhatsNewGroup(title: "When something goes wrong", lines: [
                "One notice line at the top of the window, the same on the Mac and the iPhone. Red = a problem, stays until you close it. Orange = check this, stays too. Grey (info) and green (done) go away after 6 seconds. It can carry one button, and VoiceOver reads it.",
                "It also shows in the Write window and in the menu bar list. The grey line below now only says \"Up to date · checked 14:02\".",
                "Undo after Archive or Trash now waits for the server and moves the real mails back. If that cannot be done, it says \"Could not move it back. It is in Trash.\" This works for several mails, filing and block too.",
                "Undo brings back every copy, also mails that have no mail id.",
                "Archive or Trash when the account has no such folder yet: an orange notice \"iCloud has no Archive folder yet \u{2014} press C to check for mail\" with Check again. Before: nothing happened.",
                "Star, Read and Not read that the server refuses are kept and tried again at each check. You are told once (\"Could not tell iCloud that you read this. I will try again.\"), and the mail no longer flips back.",
                "A star or read mark set right after a move or an Undo is no longer lost: it waits until the server has given the mail its number.",
                "These waiting changes keep only the folder, the number and the mail's id (no subject, sender or words), and go away with the account or the mail copy.",
                "A snoozed mail wakes up when someone else sends a new mail in it, with the line \"A reply came: \u{2026}\". Before: it slept until its time.",
                "When the copy in Sent fails: \"Sent to Anna. A copy could not be put in Sent.\" Before: it said nothing.",
                "PARAGON is reported only when it really opened, else \"PARAGON could not be opened.\"",
                "Add to calendar says why Save is grey.",
                "Plain sentences everywhere: no codes, no doubled sentences. A wrong password now says \"iCloud did not accept the password. Open Settings \u{203A} Accounts and sign in again.\" with a Settings button. Before: \"Could not reach \u{2026}\".",
                "A grey action gives its reason: in the Command box, when you point at it, or as a notice, for example \"Snooze is off while you search.\"",
                "A key that cannot act says why in the notice line. Before: only a beep.",
                "Empty lists say why: \"No unread mail\" with Show all, \"Loading\u{2026}\", \"No mail here\", \"No mail matches this search\". \"That is all for now\" is only the end of Go through.",
                "Safe mode shows a strip at the top: \"Safe mode is on \u{2014} nothing is changed or sent.\" with Turn off (Mac and iPhone).",
            ]),
            WhatsNewGroup(title: "Signs and colours", lines: [
                "Each sign now means one thing in the whole app.",
                "Red = Trash, danger or went wrong only. Undo and the \"New\" label were red, now blue. Add to calendar was red, now its own violet. Add Gmail was red, now blue.",
                "Orange triangle = check this: Needs sign-in, warnings in Write (were amber), No time found, a key that was refused, an overdue reminder, lock and FileVault problems.",
                "The sun/moon page switch was orange/indigo, now one calm grey-indigo with the words \"Light page\" or \"Dark page\".",
                "A key you changed: before an orange dot, now a green pencil in a circle.",
                "The gold star means a star only. Search was amber, now pink (the field and the found words).",
                "The invented-mail strip on the Mac was amber with ⚠, now a calm slate-grey with an (i).",
                "The blue dot means \"not read\" only. Before: on the Mac it had the account's colour and a ring for read mail.",
                "Which account: a small named tag \"iCloud\" or \"Gmail\", in All Inboxes, search results, favourite and recent folders and the From menu of Write.",
                "Seal with a tick = done or signed in. Ring with a tick = chosen (look tiles, From menu, account colour).",
                "Unread only has a filter sign now (before: an envelope with a dot). The envelope with a dot now means Mark not read, everywhere.",
                "The Safety tab has a half-filled shield (before: lock with a shield).",
                "\"N waiting\" is now \"N not read\" (folders, menu bar, iPhone).",
                "The signal colours are the same in all 11 looks, and every look's text is easy to read by day and by night (at least 4.5 to 1). For example Classic search 2.9 \u{2192} 4.6, Playful keys 2.9 \u{2192} 4.6, Candy list 3.1 \u{2192} 4.6.",
            ]),
            WhatsNewGroup(title: "Mac", lines: [
                "New \"More\" menu under a conversation: Snooze, Remind me, Mark not read, Everything with this person, All files, Waiting list, Go through, Statistics, Reading view and Show all keys, each with its key.",
                "Point at a folder to see \"+ Favourite\"; a hint under Favourites says how.",
                "Look settings are split into three parts: Look, List and Mail.",
                "Add to calendar: Return in Notes makes a new line and no longer saves; text no longer types from the right.",
                "Sign-in: the real links are named \"AMS Mail Companion\", it says \"Checking with iCloud\u{2026}\" while it checks, and one clear sentence when it fails.",
                "Dates follow your region.",
                "Main buttons stay full colour when the window is in the back; buttons side by side are the same width.",
                "The Safety switch is now called \"Long swipe moves to Trash without asking\" (before: \"\u{2026} deletes \u{2026}\").",
                "Searching and changing folder are faster: they no longer read the Inboxes again.",
            ]),
            WhatsNewGroup(title: "iPhone and iPad", lines: [
                "The invented mail now has a strip at the top with \"Add my mail account\". Before: nothing said the mail was invented.",
                "Add account on the iPhone tests the password for real before it is saved.",
                "When iCloud refuses a password on the iPhone, the notice has \"Sign in\", which opens that account's password field, and Settings shows \"Needs sign-in\". Before: Add account refused the address as already there.",
                "Write has Also send to and Secret copy to, and files with Add file\u{2026} and Remove.",
                "More has Star, Mark not read and Move to Trash. Reply shows \u{25BE} for Reply to all and Forward.",
                "A one-time hint shows the swipes. The search field says where it looks.",
                "The iPad starts with two columns.",
                "Settings has the Safe mode switch, and the same words as on the Mac.",
                "Mails that are not read are no longer bold; the blue dot shows it.",
            ]),
            WhatsNewGroup(title: "Keys", lines: [
                "Search was \"/\", now ⌘F. \"/\" needs Shift on a Swedish keyboard.",
                "⌘N, ⌘F, ⌘P, ⌘S and ⌘O can no longer be given to other actions.",
                "⌘N no longer opens a second window.",
                "The Keys page and the account colours have Cancel and Save.",
                "Letter keys keep working after a click in a designed mail.",
            ]),
            WhatsNewGroup(title: "Smaller things", lines: [
                "How it works: every picture is new (day and night, invented mail), with numbered circles on the busy ones, and \"Signs in this app\" is rewritten.",
                "GitHub now runs the 214 rule tests after every push.",
                "Behind the scenes: the release helper reads its keys from your Mac, not from the code; the parts the app is built from are pinned.",
                "Honest word: tested with invented mail only. Undo after Archive, a mail with a strange link, the lock with the menu bar, a reply to a snoozed mail, settings reaching the iPhone and adding an account on the iPhone still need a try on real mail.",
            ]),
        ]),
        WhatsNewEntry(version: "0.20", date: "14 Dec 2026", groups: [
            WhatsNewGroup(title: "Changed: the PARAGON task reads tidy", lines: [
                "Before: the task for a mail read \"Subject [Mail from Name: Subject](link)\". The subject was there twice, and PARAGON showed the whole long piece as a link.",
                "Now: it reads \"Subject \u{2014} from Name\" and, after it, one link: \"Open the mail\". With PARAGON build 404, PARAGON shows only \"Open the mail\" as a link. A click on it opens the mail here in Mail Companion.",
                "This is the same for the button \"PARAGON task\" (key T) and for the tick \"Also a PARAGON task to prepare\" on the Add to calendar page.",
            ]),
            WhatsNewGroup(title: "Changed: the prepare task", lines: [
                "Before: \"Prepare: Event >2026-12-02 [Mail from Name: Subject](link)\".",
                "Now: \"Prepare: Event >2026-12-02 [Open the mail](link)\". The day still sets the task's date in PARAGON.",
            ]),
            WhatsNewGroup(title: "Fixed: odd mails", lines: [
                "A mail with no subject now reads \"Mail with no subject\".",
                "Square brackets in a subject or a name become round ones, so they cannot break the link.",
            ]),
            WhatsNewGroup(title: "Honest word", lines: [
                "Tested with invented mail only. A real press of T into PARAGON 404, on the Mac and on the iPhone, is not tried yet.",
            ]),
        ]),
        WhatsNewEntry(version: "0.19.1", date: "8 Dec 2026", groups: [
            WhatsNewGroup(title: "New: a course line in How it works", lines: [
                "Before: How it works began with the first part of the guide.",
                "Now: it begins with the line \"Course: learn it with a practice screen \u{2197}\". It opens this app's course in the browser \u{2014} a practice screen where you try every part without touching your own mail. The arrow means it opens a web page, as in the sign \"example.so \u{2197}\".",
            ]),
        ]),
        WhatsNewEntry(version: "0.19", date: "7 Dec 2026", groups: [
            WhatsNewGroup(title: "New: long swipe to the Trash without the question", lines: [
                "Before: a long swipe from right to left on a mail, and the red Trash button of the short swipe, always asked \"Move this mail to the Trash?\" first.",
                "Now: there is a switch \"Long swipe deletes without asking\". When it is on, a long swipe from right to left moves the mail to the Trash at once, with no question. The red Trash button of the short swipe does the same.",
                "It is off at the start, so nothing changes until you turn it on. While it is off, the question is asked as before.",
                "The Undo bar still brings the mail back. Nothing is deleted for real: the mail only goes to the Trash.",
                "In Safe mode the swipe stays switched off.",
            ]),
            WhatsNewGroup(title: "Where the switch is", lines: [
                "Mac: Settings, then Safety. Press Save to keep the change; Cancel throws it away.",
                "iPhone and iPad: Settings, under the heading \"Swipes\". It works at once; press Done to close the page.",
                "Your choice travels through iCloud to your other devices.",
            ]),
            WhatsNewGroup(title: "Not changed", lines: [
                "Right-click Trash, the Delete key and the panel for several chosen mails never asked a question, and still do not.",
            ]),
        ]),
        WhatsNewEntry(version: "0.18.2", date: "5 Dec 2026", groups: [
            WhatsNewGroup(title: "New: light or dark page for a mail (Mac)", lines: [
                "Before: a designed mail was always shown on a light page, with no way to change it.",
                "Now: a small round icon beside the icon bar switches the page. Orange sun = light page (the start), indigo moon = dark page. Press it to swap; it is remembered for that conversation while the app is open.",
                "On a dark page, mails that have their own night styling use them, and plain mail gets light text. Show original follows the same choice.",
            ]),
        ]),
        WhatsNewEntry(version: "0.18.1", date: "5 Dec 2026", groups: [
            WhatsNewGroup(title: "Fixed: mail that was unreadable at night (Mac)", lines: [
                "Before: in night mode some designed mail, such as an Uber receipt, showed dark text on a dark page, so parts like Total, Trip fare and Tip could not be read.",
                "Now: a mail shown as its sender designed it is always drawn on a light, paper-like page, so every part can be read. The same goes for Show original.",
                "The rest of the app stays dark at night.",
            ]),
        ]),
        WhatsNewEntry(version: "0.18", date: "5 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "A conversation now starts with the newest mail, open at the top. A long thread is no longer endless.",
            ]),
            WhatsNewGroup(title: "Changed: newest mail first (Mac)", lines: [
                "Before: a conversation showed the oldest mail first and the newest last, so you had to scroll down to reach it. With more than 4 mails, the oldest were grey one-liners and only the last 2 were open.",
                "Now: the newest mail is at the top and open, the next-newest is open too, and the older ones follow as grey one-liners, newest first.",
                "The header, such as \"14 messages, 2 people\", is unchanged.",
            ]),
            WhatsNewGroup(title: "Changed: the button under the one-liners (Mac)", lines: [
                "Before: the button said \"Show 12 earlier messages\".",
                "Now: it says \"Open the 12 older messages\" and opens all of them in full.",
            ]),
            WhatsNewGroup(title: "Changed: designed mail folds away the old conversation (Mac)", lines: [
                "Before: a mail shown as its sender designed it repeated the whole earlier conversation inside, so a thread of 14 mails was endless.",
                "Now: the repeated earlier text (quoted replies, \"From:\" and \"Från:\" blocks, Outlook reply headers) is folded away behind a small \"Show earlier text\" button. Press it to read the text, and \"Hide earlier text\" to fold it again.",
                "Plain-text mail already worked like this; designed mail now does too.",
            ]),
            WhatsNewGroup(title: "Changed: newest mail first (iPhone and iPad)", lines: [
                "Before: the conversation showed the oldest mail first.",
                "Now: the newest mail is at the top. All mails stay open there; the grey one-liners and the \"Open the older messages\" button are on the Mac only.",
            ]),
        ]),
        WhatsNewEntry(version: "0.17.3", date: "5 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "The question before a link opens is now readable: it names the real site and keeps the rest short.",
            ]),
            WhatsNewGroup(title: "Changed: the \"Open …?\" question (Mac)", lines: [
                "Before: a mail's tracking link gave \"Open c.vialoops.com/CL0/https://drime.cloud/docs/1/010001a2469b74…?\" with the whole long address underneath.",
                "Now: \"Open drime.cloud?\", then one short line \"drime.cloud/docs/1/010001a2469b74…\". When the link first goes through a click counter, a plain note says so (\"The link first goes through c.vialoops.com, which usually counts who clicks.\"). The long tail after a \"?\" is left out of the question.",
                "Plain links get the same short question. The Open button still opens the link exactly as the mail has it.",
            ]),
        ]),
        WhatsNewEntry(version: "0.17.2", date: "4 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "On iPhone and iPad you now SEE that mail is being checked, and when it last was.",
            ]),
            WhatsNewGroup(title: "Changed: the check line moved to the top, without taking space (iPhone and iPad)", lines: [
                "Before: \"Up to date · checked 14:02\" sat at the very bottom of the mail list, far below the mails, and the Folders page showed nothing.",
                "Now: a tiny floating note appears over the top of the Folders page and the mail list only while it checks and for 3 seconds after. It takes no room: nothing is pushed down, and it is gone by itself (an orange ! stays if something went wrong).",
            ]),
            WhatsNewGroup(title: "New: a visible check when you pull down (iPhone and iPad)", lines: [
                "While it checks, the line shows a small spinner and \"Checking for mail…\".",
                "When it ends, a green tick bounces and the line says \"Up to date · checked\" with the time. An orange ! shows instead when something went wrong.",
                "Pulling down now also works on the Folders page and checks your Inboxes.",
            ]),
        ]),
        WhatsNewEntry(version: "0.17.1", date: "4 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "Send later is gone, as you asked. Restoring a backup file is safer now.",
            ]),
            WhatsNewGroup(title: "Changed: Send later is removed (Mac)", lines: [
                "Before: the Write window had a \"Send later\" menu beside Send, and a \"Scheduled to send\" block in the Shift-W list.",
                "Now: both are gone. A mail that was still waiting from 0.17 goes back to your drafts when the app starts, so nothing is lost.",
            ]),
            WhatsNewGroup(title: "Fixed: restoring a backup file (Mac, iPhone and iPad)", lines: [
                "Before: a file that lacked a part, or whose part could not be read, silently emptied that part in your settings, and the question did not say so.",
                "Now: only the parts the file really holds replace anything. The question lists each of them with the number now and the number in the file, for example \"Blocked senders: 3 now → 5 from the file\", and names the parts that stay as they are.",
            ]),
            WhatsNewGroup(title: "Guide", lines: [
                "How it works: the lines about Send later and \"Scheduled to send\" are removed. No sign changed.",
            ]),
        ]),
        WhatsNewEntry(version: "0.17", date: "4 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "New things: seven safety helps (risky files, fake sender, link check, app lock, privacy cover, Security page, backup file), Snooze, Remind me if no reply, a list of what you wait for, All files, dates and amounts you can tap, a Reading view, Send later (Mac), two new warnings before you send, Reply ideas (Mac) and four new filing rule helps.",
                "Not tried on your real mail yet.",
            ]),
            WhatsNewGroup(title: "New: Snooze (Mac, iPhone and iPad)", lines: [
                "Before: a mail you could not deal with now stayed in the Inbox.",
                "Now: press ⇧Z (menu Mail › Snooze, or Command-K; on iPhone the More menu in the mail bar). A sheet \"Snooze until …\" shows 5 times, picked with 1 to 5: In 3 hours, This evening (only before 17:00), Tomorrow morning 08:00, This weekend Saturday 09:00 (on weekdays), Next week Monday 08:00.",
                "The conversation leaves the list; search still finds it. At its time it comes back as waiting (not read, also on the server).",
                "It works while the app is open; the app looks every minute.",
                "It is hidden in this app only: Apple Mail and Spark still show the mail in the Inbox.",
                "The snoozes travel through iCloud to your other devices.",
            ]),
            WhatsNewGroup(title: "New: Remind me if no reply (Mac, iPhone and iPad)", lines: [
                "Before: you had to remember who had not answered.",
                "Now: press W on a conversation where you wrote last. Pick In 1 day, 3 days, 1 week or 2 weeks, always at 08:00.",
                "At that time, if nobody but you has written since, a line at the bottom says \"No reply yet: …\" once, and the list Shift-W shows it in reddish words; your sent mail is not marked as not read. If an answer came, the reminder goes away by itself.",
            ]),
            WhatsNewGroup(title: "New: Waiting for a reply (Mac, iPhone and iPad)", lines: [
                "Before: no list of what you wait for.",
                "Now: press ⇧W (menu Go). One list with three blocks.",
                "\"Waiting for a reply\": each line has Open and Remove; a reddish line says \"No reply yet — asked again …\" when a reminder has fired.",
                "\"Snoozed\": each has \"Bring back now\".",
                "\"Scheduled to send\": each has \"Send now\" and \"Back to drafts\".",
            ]),
            WhatsNewGroup(title: "New: All files (Mac, iPhone and iPad)", lines: [
                "Before: files could only be found inside each mail.",
                "Now: press ⇧F (menu Go). A list of every mail that has files, newest first.",
                "Search looks in subject, sender and file names. File names are known after the mail was opened once.",
                "A click opens the mail. The list shows up to 200 mails.",
            ]),
            WhatsNewGroup(title: "New: Dates and amounts in the mail text (Mac, iPhone and iPad)", lines: [
                "Before: dates and amounts were plain text.",
                "Now: a clearly written date (with a number) or amount (a number with kr, SEK, EUR, USD, GBP, NOK, DKK, CHF, €, $ or £) has a dotted underline.",
                "Tap a date: Add to calendar opens, starting there; its grey line says \"read from: the date you tapped\".",
                "Tap an amount: it is copied, and the line at the bottom says \"Copied 1 250 kr\".",
                "Web links keep their look: bluish with ↗.",
            ]),
            WhatsNewGroup(title: "New: Reading view (Mac, iPhone and iPad)", lines: [
                "Before: one text size and a 560 pt wide column.",
                "Now: press V (menu View) for bigger text, a wider column (720 pt instead of 560) and more space between lines.",
                "It is off at the start. It is remembered and travels through iCloud.",
            ]),
            WhatsNewGroup(title: "New: Send later (Mac only)", lines: [
                "Before: a mail went out when you pressed Send.",
                "Now: in the Write window a menu \"Send later\" with a clock sits beside Send. It has the same 5 times as Snooze.",
                "The mail leaves the Write window and waits under \"Scheduled to send\" (⇧W list).",
                "It goes out at its time only while the app is open; otherwise when the app is opened next.",
                "It is kept in a file on this Mac (scheduled.json), which only you can read.",
                "The usual warnings (no subject, a file you forgot) show first.",
                "Not on iPhone yet.",
            ]),
            WhatsNewGroup(title: "New: Two more warnings before you send (Mac, iPhone and iPad)", lines: [
                "\"This goes to 12 people — is that right?\" shows with 8 or more recipients, copies included.",
                "\"The mail says “Jonas”, but nobody you write to is called Jonas\" shows when the mail starts with Hi, Hello, Dear or Hej and a name that is in no recipient's name or address. \"Hi all\", \"Hi team\" and \"Hi everyone\" are ignored.",
                "Both use the same \"Send anyway\" step as the other warnings.",
            ]),
            WhatsNewGroup(title: "New: Reply ideas (Mac only)", lines: [
                "Before: you wrote every answer yourself or took one of your standard answers.",
                "Now: in the Write window of a reply the button \"Ideas\" (sparkles) offers three one-line answers: a yes, a no, and a question or a wish for more time.",
                "They are written by Apple's own model on this Mac, in the language of the mail. Click one to put it in the text. Nothing leaves the Mac.",
                "The button shows only when the Mac's model is available and the mail text is on this Mac.",
            ]),
            WhatsNewGroup(title: "New: Filing rules, four helps (Mac)", lines: [
                "Move box: its first group \"Where this sender's mail went before\" shows up to 3 folders of the same account, never Inbox, Sent, Drafts, Trash or Junk. Same address first; same domain only if the address has none, and not for gmail.com, icloud.com and the like.",
                "Preview: a line such as \"This rule would catch 14 mails in the Inbox\", with up to 3 grey \"e.g. <subject>\" lines. Other lines: \"at least N … mail text is only checked when the app checks for mail\" and \"No mail in the Inbox fits\".",
                "Look in: a menu \"Look in: Inbox\" or \"Another folder…\". A rule can file from another folder of the same account: at most the 200 newest mails of it, never from Sent, Drafts, Trash or Junk, never into itself. The list says for example \"In Receipts: From “shop@example.com”\".",
                "Has or does not have: each line can say \"has\" or \"does not have\", for example \"Subject does not have “invoice”\". A rule of only \"does not have\" lines, or an \"any\" rule with one, is refused with a plain sentence.",
            ]),
            WhatsNewGroup(title: "New keys", lines: [
                "⇧Z Snooze, W Remind me if no reply, ⇧W Waiting for a reply, ⇧F All files, V Reading view. They show in the All keys window and in Settings under Keys.",
            ]),
            WhatsNewGroup(title: "New: Safety and Security (Mac, iPhone and iPad)", lines: [
                "Before: Safety had only Safe mode; a program file or a fake sender looked like any other mail, and nobody could lock the app.",
                "Risky files: a program or script file shows a red line \"Program file — do not open unless you expected it\"; zip files, Office files with macros and web-page files show an orange line. A name like invoice.pdf.exe is called out as a program dressed up as a document. The Mac asks \"Save anyway?\", the iPhone \"Open anyway?\".",
                "Fake sender: a red banner at the top of a conversation, for example \"Looks like a fake sender: the name says Apple, the address is …\". It also fires when the name shows a different address, for xn-- look-alike domains and for a domain one letter off a big name such as paypa1.com.",
                "Link check: when a link's words show one web address but it goes to another, or to a number address or a link shortener, the app asks first and shows the real address in full. Normal links open as before.",
                "App lock (Settings › Security, Save to switch): \"AMS Mail Companion is locked\" with an Unlock button, using Touch ID or Face ID with your password as the way back. The Mac locks at start and after more than a minute away; the iPhone whenever the app was in the background. The Mac lock covers the main window only.",
                "iPhone: when the app is not in front, the picture in the app switcher shows a lock, not your mail. Always on.",
                "Mail copy: on the iPhone the copy of your mail is protected by Apple's file protection and left out of backups. On the Mac the Security page says whether FileVault is on, or that the app cannot check. The copy is not encrypted by the app itself.",
                "Security page (new tab on the Mac, Settings › Security on the iPhone): what the app can reach, the accounts and where the passwords live, the lock, the FileVault line, and a red \"Sign out everywhere\" that asks first and removes the saved passwords of all accounts from this device and iCloud Keychain.",
                "Backup: \"Save my rules and answers to a file…\" and \"Read them back from a file…\" (rules, blocked senders, answers, your own keys, favourite folders). Never passwords, accounts or mail. Reading back asks \"Replace your current rules and answers?\".",
                "Not done: a \"new sender\" note on files, and a name-with-another-address check beyond the brand list.",
            ]),
            WhatsNewGroup(title: "Guide", lines: [
                "How it works: new one-sentence lines in Conversations, Write and send, Filing rules, Keys and On iPhone and iPad. Signs in this app: the dotted underline is new. No new pictures.",
            ]),
        ]),
        WhatsNewEntry(version: "0.16", date: "4 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "Search can now ask the mail server too, so older mail that is not kept on this device is found. Not tried on your real mail yet.",
            ]),
            WhatsNewGroup(title: "New: Search the server too", lines: [
                "Before, search looked only at the mail kept on this device: the Inbox and the folders you had opened. Older mail was never found, although Apple Mail and Spark found it.",
                "Now, under the search field, the results line has a button \"Search the server too\". It asks the mail server itself, folder by folder.",
                "Gmail: only its \"All Mail\" folder is asked, as it holds everything. iCloud and other services: every folder except Junk and Trash. If you chose a folder, or \"Search in: This folder\", only that folder is asked.",
                "While it runs, a line says for example \"Searching the server\u{2026} 12 of 165 folders \u{00B7} 7 found\". The button turns into a Stop button; Esc stops it too.",
                "What it finds joins the list at once, newest first, shown with the normal list rows. It is saved on this device, so you can open and answer it.",
                "Limits: at most 40 found per folder and 300 in all.",
                "Works the same on the Mac and on iPhone and iPad: the button sits under the list's results line.",
            ]),
            WhatsNewGroup(title: "Guide", lines: [
                "How it works: the Search part has one new line about the button. It is a plain text button, so there is no new sign; no mark or colour changed its meaning.",
            ]),
        ]),
        WhatsNewEntry(version: "0.15.3", date: "3 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "Mac. The key for All keys is now Shift-Command-? (⇧⌘?), the same key as in every AMS app.",
            ]),
            WhatsNewGroup(title: "Changed: the All keys key", lines: [
                "Before, the All keys window opened with Shift and ? alone.",
                "Now it opens with Shift-Command-? (⇧⌘?). The key shows in the menu and in the window. Shift and ? alone no longer opens it.",
                "If you chose another key for Show all keys in Settings under Keys, your key stays.",
                "In the Gmail look the key is ⇧⌘? too.",
            ]),
            WhatsNewGroup(title: "Changed: the All keys window", lines: [
                "The cursor starts in the search box. Tab goes to Open Settings, Tab again to Help. Return = Done, Esc closes.",
            ]),
            WhatsNewGroup(title: "Guide", lines: [
                "How it works: the Keys part names the new key. No new sign; no mark changed its meaning.",
            ]),
        ]),
        WhatsNewEntry(version: "0.15.2", date: "3 Dec 2026", groups: [
            WhatsNewGroup(title: "Fixed: scrolling in a mail (Mac)", lines: [
                "Before, a mail shown as designed could not be scrolled with the mouse wheel or trackpad: the page inside the mail kept the scrolling for itself.",
                "Now the wheel and trackpad scroll the whole mail, also when the pointer is over the mail's text or pictures.",
                "The mail no longer has a second scroll bar inside it.",
            ]),
        ]),
        WhatsNewEntry(version: "0.15.1", date: "3 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "Mac. The grey bar above a mail that said \"Pictures from the internet are hidden\" is gone. A small round picture icon takes its place.",
                "Not tried on your real mail yet.",
            ]),
            WhatsNewGroup(title: "Changed: pictures from the internet", lines: [
                "Before, a grey bar above the mail said \"Pictures from the internet are hidden\" with a \"Load pictures\" button. Once you loaded them, they stayed.",
                "Now a small round picture icon sits beside the icon bar at the top right of the mail. It shows only on mail that has pictures from the internet.",
                "Pink icon (a photo with an exclamation mark) = pictures hidden. Press it and it turns green (a plain photo) = pictures shown. Press again and they are hidden again.",
                "Hover says \"Pictures hidden - click to show\" or \"Pictures shown - click to hide\".",
                "The \"Load pictures\" key and command still work.",
            ]),
            WhatsNewGroup(title: "Guide", lines: [
                "How it works: the mail list part tells about the new icon.",
                "Signs in this app: the \"Load pictures\" bar is replaced by two signs, pink picture icon = pictures hidden, green picture icon = pictures shown.",
            ]),
        ]),
        WhatsNewEntry(version: "0.15", date: "3 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "Mac. The Unread only button is just a symbol now, your own sender pictures travel through iCloud, mail already on this Mac gets its size, and you can drag a picture onto a sender's round picture.",
                "Not tried on your real mail yet.",
            ]),
            WhatsNewGroup(title: "Changed: the Unread only button (Mac)", lines: [
                "Before, the button above the list showed a symbol, the words \"Unread only\" and a yellow frame around it.",
                "Now only the symbol (an envelope with a dot) is left. It is filled with colour when it is on. Hover it and the tip says \"Unread only\".",
                "The yellow frame (the focus ring) is gone.",
            ]),
            WhatsNewGroup(title: "Changed: your own sender pictures travel through iCloud", lines: [
                "Before, a picture you chose for a sender stayed on this Mac.",
                "Now it goes through iCloud to your other devices. It is saved as a small 96-pixel photo (before: 160 pixels), for up to about 150 senders.",
                "A picture you remove goes away on all your devices too.",
            ]),
            WhatsNewGroup(title: "Changed: sizes for mail already on this Mac", lines: [
                "Before, only mail fetched after 0.14 had a size.",
                "Now, at every check, the sizes of the newest 200 mails of a checked folder are filled in.",
            ]),
            WhatsNewGroup(title: "New: drag a picture onto a sender", lines: [
                "Drag a picture file, or a picture from a web page or from Photos, onto a sender's round picture. It becomes that sender's own picture.",
                "Before, the only way was Right-click, then \"Choose own picture\u{2026}\". That still works.",
            ]),
            WhatsNewGroup(title: "Guide", lines: [
                "How it works: the mail list part is updated (Unread only, sizes, own pictures).",
                "Signs in this app: the Unread only sign is now the symbol alone.",
            ]),
        ]),
        WhatsNewEntry(version: "0.14", date: "3 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "Mac only. The buttons under a mail are all back, a new button shows only unread mail, each row shows the mail's size, and rows show the sender's photo from your Contacts.",
                "The iPhone is unchanged.",
                "Not tried on your real mail yet.",
            ]),
            WhatsNewGroup(title: "Changed: all buttons under the mail are back (Mac)", lines: [
                "In 0.13 some buttons moved to the icon bar over the mail, and the bottom bar kept only five. Now the bottom bar has all of them again, each with its key, as before 0.13.",
                "Reply, Reply to all, Move, Archive, PARAGON task, Add to calendar, Star, Trash, Always file this sender, Block sender, and Unsubscribe when the mail offers it.",
                "The icon bar over the mail stays too.",
            ]),
            WhatsNewGroup(title: "New: Unread only (Mac)", lines: [
                "New button \"Unread only\" in the bar above the mail list, next to Sort. Before, you had to sort by Not read first and look.",
                "Press it and the list shows only mail you have not read. Press again to see all mail.",
                "The mail you have open stays in the list until you pick another one, so it does not vanish while you read it.",
                "The app remembers your choice.",
            ]),
            WhatsNewGroup(title: "New: the size of a mail (Mac)", lines: [
                "Before, a row showed only the time. Now the size, such as \"86 KB\", shows beside the time, like Apple Mail.",
                "It shows for mail the app fetches from now on. Mail already on this Mac shows no size.",
                "A mail under 1 KB shows no size.",
            ]),
            WhatsNewGroup(title: "New: sender photos (Mac)", lines: [
                "The round picture beside a mail now uses the sender's photo from your Contacts app when there is one. Before, it always showed the coloured letters. Without a photo you still see the letters.",
                "The app asks once for permission to read your Contacts.",
                "New switch in Settings under Look: \"Use photos from Contacts\" (on). Switch it off and the letters come back.",
                "The photos stay on this Mac. Nothing is sent anywhere.",
            ]),
            WhatsNewGroup(title: "New: your own picture for a sender (Mac)", lines: [
                "Not happy with the automatic picture? Right-click the round picture (in the list or over the mail) and choose \"Choose own picture…\". Right-click a row in the list also has it. Before, there was no way to change it.",
                "Your picture is cut to a square, made small, and shown round. It beats the Contacts photo and the letters.",
                "\"Back to the automatic picture\" in the same menu takes it away again.",
                "Pictures are kept on this Mac only (they do not travel to your other devices).",
                "The round picture now also shows over the mail in the conversation, so it is easy to find.",
            ]),
            WhatsNewGroup(title: "Guide", lines: [
                "How it works: the window, the mail list and conversations parts are updated.",
                "Signs in this app has two new signs: the Unread only button, and the size beside the time.",
            ]),
        ]),
        WhatsNewEntry(version: "0.13", date: "3 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "The Mac window now looks like Apple Mail. Mail shows as its sender designed it, mail rows have a round picture with the sender's letters, the folders form a tree, and a row of icons sits over the mail.",
                "The iPhone is unchanged.",
                "Not tried on your real mail yet.",
            ]),
            WhatsNewGroup(title: "New: mail as its sender designed it (Mac)", lines: [
                "Before, every mail showed as plain words. Now the reading pane shows the mail with the sender's colours, layout and pictures.",
                "Pictures from the internet stay hidden at first. A small bar above the mail says \"Load pictures\". Press it and they come.",
                "A mail that has no designed version still shows as plain text, as before.",
                "Links ask before they open.",
                "New switch in Settings under Look: \"Show mail as designed\". Switch it off and every mail shows as plain text again.",
            ]),
            WhatsNewGroup(title: "New: round letters in the mail list (Mac)", lines: [
                "Before, a row began with the sender's name. Now each row has a round picture with the sender's initials, in the sender's colour, like Apple Mail.",
                "The same sender always has the same colour.",
            ]),
            WhatsNewGroup(title: "Changed: the folder column is a tree (Mac)", lines: [
                "Before, the folders were one flat list. Now each account (iCloud, Gmail) has its own folders under its name.",
                "A folder with sub-folders has a small arrow. Click it to open or close the sub-folders.",
                "Inboxes, Favourites and Recently used stay on top.",
                "A number shows only for the waiting mail in the Inboxes. Other folders show no number now.",
            ]),
            WhatsNewGroup(title: "Changed: a bar of icons over the mail (Mac)", lines: [
                "New bar over the mail with seven icons: Reply, Reply to all, Forward, Archive, Move, Trash and Star.",
                "Rest the pointer on an icon to see its word and its key.",
                "The buttons under the mail stay for PARAGON task, Add to calendar, Always file this sender, Block sender and Unsubscribe.",
                "The keys are the same as before.",
            ]),
            WhatsNewGroup(title: "Guide", lines: [
                "How it works: the window, conversations and Look parts are updated.",
                "Signs in this app has two new signs: round letters, and the Load pictures bar.",
            ]),
        ]),
        WhatsNewEntry(version: "0.12.1", date: "3 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "The key list in Settings, under Keys, is tidier. Before, each key sat at the far right of the window, away from its words, and the list touched the window's edge.",
                "Now each key sits right after its words, then the Change button. All lines line up in the same columns from top to bottom.",
                "The list has a margin around it now.",
                "Nothing else changed.",
            ]),
        ]),
        WhatsNewEntry(version: "0.12", date: "3 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "The All keys window looks different now: eight small cards, a search box, and a Help button.",
                "Before, the keys sat far to the right of their words, in two long lists. Now each key sits right after its words.",
                "Fixed: ⇧M could make the open mail change by itself. Not proven on your real mail yet.",
            ]),
            WhatsNewGroup(title: "Changed: the All keys window", lines: [
                "Eight cards, each with its own colour: Write & reply, File & sort, Mark & undo, Tasks & blocking, Go & find, Move around, Accounts & mail, View & help.",
                "Each key sits right after its words, so you do not have to look across the window.",
                "A search box at the top. Type a word (\"arch\") or a key (\"/\") and only the matching lines stay. Cards with no match go away.",
                "New button \"Help\": opens Settings at How it works.",
                "\"Open Settings\" is still there and opens Settings at Keys.",
                "\"Done\" and Esc close the window, as before.",
                "The window is bigger: at least 680 wide and 520 high.",
                "Every key is in exactly one card.",
            ]),
            WhatsNewGroup(title: "Fixed", lines: [
                "A letter that has no job in this app no longer moves the mail list to the row that starts with that letter.",
                "This is the likely cause of ⇧M opening \"Always file\" for the next mail, not the one you had open.",
            ]),
            WhatsNewGroup(title: "Inside", lines: [
                "The All keys window now comes from a shared package, AMS-Keys, so all AMS apps can use the same window.",
            ]),
        ]),
        WhatsNewEntry(version: "0.11", date: "2 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "On the iPhone and iPad you can now open the files of a mail. Before, a mail with files only said \"Has files \u{2014} open them on the Mac for now\".",
                "The Mac is unchanged. It still has \"Save\u{2026}\" for each file.",
                "Not tried on your real mail yet.",
            ]),
            WhatsNewGroup(title: "New: open a mail's files on iPhone and iPad", lines: [
                "Under the mail text there is now one row for each file.",
                "Each row shows a symbol for the kind of file, the file name, its size (for example \"48 KB\"), and the word \"Open\".",
                "The symbols: PDF, picture, film, sound, table, text or Word, zip, calendar invite, and one plain page for anything else.",
                "The rows are blue, the colour of the conversation.",
                "Tap a row. It says \"Loading\u{2026}\" while the file comes from the mail server.",
                "Only that one file is fetched, and only when you tap it. The other files stay on the server.",
                "Then the file opens full screen in Apple's Quick Look.",
                "From there the Share button sends the file on, saves it to Files, prints it, and so on.",
                "The cross at the top left closes it.",
                "The file is kept on your device, so opening it a second time is instant.",
                "iOS may clear that space when your device is short of room. Then the file is simply fetched again.",
                "If the server says no, or there is no connection, the row shows in red: \"Could not get the file. Check the connection and tap again.\"",
                "The files appear once the mail text has loaded, because they come with it.",
            ]),
            WhatsNewGroup(title: "In the demo mail", lines: [
                "The invented \"Your ticket\" mail from Nordic Rail has \"Ticket Oslo\u{2013}Bergen.pdf\", a small invented PDF.",
                "The invented \"Invoice 114\" mail from Harbour office has \"Invoice 114.pdf\".",
            ]),
            WhatsNewGroup(title: "Fixed", lines: [
                "In the demo mail, the Nordic Rail ticket was wrongly called \"Invoice 114.pdf\". It now has its own name and its own file.",
            ]),
            WhatsNewGroup(title: "Not tried yet", lines: [
                "A real mail's files from your real iCloud and Gmail servers.",
                "Very big files.",
            ]),
            WhatsNewGroup(title: "How it works", lines: [
                "\"On iPhone and iPad\" has a new line about files.",
                "\"Signs in this app\" has two new signs: the file row, and the red words under a file.",
            ]),
        ]),
        WhatsNewEntry(version: "0.10", date: "2 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "Mail Companion now runs on your iPhone and iPad too. It is the same app, with the same name and the same TestFlight app.",
                "The swipes changed on the Mac as well, and now work the same everywhere.",
                "Your settings and passwords now travel through iCloud, so a new device is ready after one sign-in at most.",
                "Not tried on your real mail and your real devices yet.",
            ]),
            WhatsNewGroup(title: "New: the iPhone and iPad app", lines: [
                "On the iPad you see three columns like on the Mac: folders, the mail list, and the mail.",
                "On the iPhone you see one column at a time: folders, then the list, then the mail.",
                "The app opens on the list. With two accounts it opens on All Inboxes.",
                "You can read, reply, reply to all, forward, and write a new mail. The \"Answers\" menu gives your standard answers.",
                "All Inboxes shows the Inboxes of both accounts in one list.",
                "Search is the plain search: the field above the list looks in all folders. There is no sentence search and no \"Search in\" here.",
                "Go through takes one conversation at a time, with Archive, Move, Skip, Back and Stop.",
                "PARAGON task sends the conversation to the Inbox of PARAGON, with a link back to the mail.",
                "Add to calendar makes an event from the mail.",
                "Move has a folder search: type a few letters and the folder appears.",
                "After a move a bar says, for example, \"Archived \u{00B7} Undo\".",
                "At the bottom of a mail there are five buttons: Reply, Archive, Move, Calendar and PARAGON.",
                "Pull the list down to check for mail.",
                "The app checks by itself every 5 minutes while it is open, and when you come back to it.",
                "There are no notices and no number on the app icon. That was your choice.",
            ]),
            WhatsNewGroup(title: "iPhone Settings", lines: [
                "Accounts: each account shows \"Signed in\" or \"Needs sign-in\".",
                "Below the accounts: How it works, What's new, and the version number.",
            ]),
            WhatsNewGroup(title: "Only on the Mac", lines: [
                "Filing rules, blocking, unsubscribe, statistics, search by sentence, \"Search in\", keys, looks and the menu bar stay on the Mac.",
                "Filing rules keep filing your mail whenever the Mac checks.",
            ]),
            WhatsNewGroup(title: "Changed: the four swipes, on the Mac and on iPhone and iPad", lines: [
                "Before, on the Mac: a swipe from right to left uncovered Archive and Move to Trash, and a long swipe archived. A swipe from left to right marked the mail read or not read.",
                "Now, from left to right: a short swipe uncovers Move and Archive, and you press one. A long swipe archives.",
                "Now, from right to left: a short swipe uncovers Read or Unread and Trash, and you press one. A long swipe moves the mail to the Trash.",
                "Trash always asks first: \"Move this mail to the Trash?\" with \"Move to Trash\" and \"Cancel\".",
                "Undo brings a mail back from the Trash.",
                "Colours: Archive is violet, Move is a lighter violet, Read or Unread is blue, Trash is red.",
                "Move to Trash is no longer one swipe away without a question.",
            ]),
            WhatsNewGroup(title: "New: settings travel through iCloud", lines: [
                "These go between your Mac, iPhone and iPad: accounts, filing rules, blocked senders, standard answers, favourites, looks and keys.",
                "The newer setting wins.",
                "Each device keeps its own: column widths, hidden folders, the menu bar, Safe mode and \"Search in\".",
            ]),
            WhatsNewGroup(title: "New: passwords travel through iCloud Keychain", lines: [
                "The iPhone and iPad sign in by themselves with the password from iCloud Keychain.",
                "A password kept by an older Mac version is copied into iCloud Keychain the first time the Mac reads it.",
                "If a password has not come over yet, Settings on the iPhone shows \"Needs sign-in\" with a field. Type the app password there once.",
            ]),
            WhatsNewGroup(title: "How it works", lines: [
                "New part \"On iPhone and iPad\".",
                "\"The mail list\" and \"Signs in this app\" tell about the four swipes, their colours and the Trash question.",
                "\"Safety\" now says passwords stay in your iCloud Keychain.",
            ]),
        ]),
        WhatsNewEntry(version: "0.9", date: "2 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "A filing rule can now have several lines. Before, a rule looked at one thing: the sender, or the subject words. Now it can look at the sender, the receiver, the subject and the mail text together.",
                "Old rules keep working exactly as before, and can now be edited.",
                "Not tried on your real mail yet.",
            ]),
            WhatsNewGroup(title: "A rule with several lines", lines: [
                "A rule reads: \"Move mail to <folder> when it fits all of these lines\", or \"any of these lines\".",
                "Each line has a field and words. The fields are From, To or Cc, Subject and Mail text.",
                "\"All\" means every line must fit. Example: From anna@example.com, and Subject has \"invoice\", and Mail text has \"order 1234\".",
                "\"Any\" means one line is enough, so you can make an \"or\" rule.",
                "Inside one line you can write several choices with commas. One of them is enough. Example: From \"anna@example.com, @shop.example\".",
            ]),
            WhatsNewGroup(title: "What the words match", lines: [
                "From and To or Cc: a full address means exactly that address. \"@shop.example\" means everyone at that web address. Other words are looked for in the name and the address.",
                "Subject and Mail text: whole words, in that order. Capitals and accents do not matter. \"app\" never catches \"happy\".",
            ]),
            WhatsNewGroup(title: "New rule button and the editor", lines: [
                "Settings \u{203A} Filing has a new button \"New rule\".",
                "It opens a window: \"When a mail fits all of these:\". The word \"all\" is a menu; switch it to \"any\".",
                "Each line shows a field menu, the word \"has\", a box for the words, and a minus button that removes the line.",
                "\"+ Add line\" adds another line.",
                "\"Move to\" finds the folder as you type a few letters.",
                "Cancel and Save are at the bottom. Esc is Cancel.",
                "Every rule in the list has \"Edit\" and \"Remove\". Edit opens the same window with the rule filled in.",
                "The list shows each rule as its lines joined with \"and\" or \"or\", then \"\u{2192} Folder\".",
                "Each line has its own small mark: a person for From, two people for To or Cc, a speech bubble for Subject, a page for Mail text. All are violet, like the rest of Filing.",
            ]),
            WhatsNewGroup(title: "Mail text rules", lines: [
                "The app now fetches the text of new Inbox mail first, at most 40 mails per check.",
                "So a rule that looks at the mail text may need one more check before it catches older mail.",
            ]),
            WhatsNewGroup(title: "Safety, the same as before", lines: [
                "Only the Inbox is filed, only in the same account, and never your own mail.",
                "A rule with no From line needs subject or text words of at least 4 letters.",
                "Your own address, or a big provider such as @gmail.com, is refused in From and in To or Cc.",
                "Nothing is filed while Safe mode is on, and a blocked sender is never filed.",
            ]),
            WhatsNewGroup(title: "Old rules", lines: [
                "Rules made with \u{21E7}M or with \"Always file \u{2026} here\" keep working unchanged.",
                "They show in the same list and can now be edited too.",
            ]),
            WhatsNewGroup(title: "How it works", lines: [
                "\"Filing by itself\" tells about rules with several lines, New rule, Edit and Remove.",
                "\"Signs in this app\" has the four line marks and the all / any menu.",
            ]),
        ]),
        WhatsNewEntry(version: "0.8.1", date: "2 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "Two changes: \"Put away\" is now called \"Archive\", and long web addresses in a mail show as short links.",
                "Not tried on your real mail yet.",
            ]),
            WhatsNewGroup(title: "Archive", lines: [
                "The word changed from \"Put away\" to \"Archive\", the same word as in Apple Mail and Gmail.",
                "Nothing else changed: the key is still A, the symbol is still the box, the swipe is still violet, and the mail still moves to the account's Archive folder. Nothing is deleted.",
                "The Undo bar says \"Archived\". The menu bar list says \"Archive\". Statistics says \"Archived or filed\".",
                "The guide uses the new word everywhere.",
            ]),
            WhatsNewGroup(title: "Short links in a mail", lines: [
                "A long web address in a mail's text, such as \"( https://email.notification.example.so/c/eJwUzz3\u{2026} )\", now shows as \"example.so \u{2197}\".",
                "It is a link in the link colour; click it to open the page. The brackets around it are gone.",
                "An address that the sender's mail program broke over several lines is joined back into one.",
                "A mail address written as mailto: shows the address.",
                "Plain words such as \"example.com\" in a sentence stay as they are.",
                "The grey preview line in the mail list no longer shows web addresses.",
                "\"Show original\" still shows the mail exactly as sent.",
            ]),
            WhatsNewGroup(title: "How it works", lines: [
                "Conversations has a line about the short links. \"Signs in this app\" has \"example.so \u{2197}\": a link to a web page; click it to open.",
            ]),
        ]),
        WhatsNewEntry(version: "0.8", date: "1 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "This version builds your five own ideas about the mail list: swipe, mark several mails, one list for both inboxes, sort, and a search that says where and what to look in.",
                "Not tried on your real mail yet.",
            ]),
            WhatsNewGroup(title: "Swipe on a mail", lines: [
                "Swipe a mail to the left with two fingers: \"Put away\" and \"Move to Trash\" show. A full swipe to the left puts the mail away at once.",
                "Swipe to the right: \"Mark read\", or \"Mark not read\" when it is read already.",
                "The same three are in the menu of a right-click on the row.",
            ]),
            WhatsNewGroup(title: "Mark more than one mail", lines: [
                "\u{2318}-click adds one mail or takes it away. \u{21E7}-click picks a run. \u{2318}A picks all.",
                "With 2 or more chosen, the right column says \"3 chosen\" and has the buttons Put away (A), Move\u{2026} (M), Move to Trash, Mark read and Mark not read.",
                "A grey line under them says: \"\u{2318}-click adds or takes away one \u{00B7} \u{21E7}-click picks a run\".",
                "The keys act on all chosen mails, and Undo takes back all of them at once.",
                "Move needs all chosen mails in one account; if they are not, it says so in words. Put away works across both accounts.",
                "Reply, Forward, Add to calendar, PARAGON task and Block are only for one mail, so they are greyed out while several are chosen.",
            ]),
            WhatsNewGroup(title: "All Inboxes", lines: [
                "A new row at the top of \"Inboxes\" in the folder column shows iCloud and Gmail in one list, newest first.",
                "Each row's dot has the colour of its account.",
                "Put away and Move work there just as in each inbox.",
            ]),
            WhatsNewGroup(title: "Sort by", lines: [
                "A small menu above the list: Newest first (the start), Oldest first, Sender A\u{2013}Z, Subject A\u{2013}Z, Not read first.",
                "The app remembers your choice. It works in folders, in All Inboxes and in search.",
                "When sorting by subject, \"Re:\" and \"Fwd:\" are skipped.",
            ]),
            WhatsNewGroup(title: "Search in", lines: [
                "A small menu at the right end of the search field with two groups. Where: All folders or This folder. Look in: Everything, Subject, From or To.",
                "The app remembers your choice.",
                "The grey words in the empty field follow, for example \"Search subjects in iCloud Inbox\".",
            ]),
            WhatsNewGroup(title: "How it works", lines: [
                "New parts with pictures: The mail list, Several mails, All Inboxes and Search in.",
                "\"Signs in this app\" has the swipe colours (blue = mark read, red = Trash) and \"3 chosen\".",
            ]),
        ]),
        WhatsNewEntry(version: "0.7.1", date: "1 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "This version answers your yes of 1 Dec 2026 to the idea \"Add to calendar could also put a PARAGON task with the same date in one go\".",
                "Not tried on your real calendar and PARAGON yet: built and tested with an invented mail only.",
            ]),
            WhatsNewGroup(title: "New on the Add to calendar page", lines: [
                "A tick box \"Also a PARAGON task to prepare\", under Notes. It starts empty, so nothing changes unless you tick it.",
                "When ticked, you choose \"The day before\" (chosen first) or \"On the day\".",
                "A grey line says exactly what PARAGON gets, for example \"Prepare: Pottery class\", due Wed, 2 Dec, with a link back to this mail.",
                "Save then adds the event AND sends the task to PARAGON's Inbox, with its due date set. The line at the bottom of the window says both.",
                "The link in the task opens this mail again in AMS Mail Companion, the same as the PARAGON task button.",
            ]),
            WhatsNewGroup(title: "Fixed", lines: [
                "The page could show the end one minute off (20:01 instead of 20:00) when it opened. Now the fields are drawn only after the mail is read, so the end is exactly one hour after the start.",
            ]),
        ]),
        WhatsNewEntry(version: "0.7", date: "1 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "This version answers your idea of 1 Dec 2026: an \"Add to calendar\" button inside AMS Mail Companion, so a mail with a meeting becomes an event in one go.",
                "Before, you had to drag the mail onto the AMS Calendar Menu mark, or type the event by hand.",
                "Not tried on your real mail and calendar yet: it was built and tested with an invented mail only, so tell me what you see.",
            ]),
            WhatsNewGroup(title: "New: Add to calendar", lines: [
                "A new button \"Add to calendar\" sits under every conversation, between \"PARAGON task\" and \"Star\". Its key is Shift-C (⇧C). It is also in the Mail menu and in the Do anything box (⌘K).",
                "It opens a small page with the event already filled in from the newest mail of the conversation.",
                "Name: the mail's subject, without \"Re:\", emoji or \"starts at …\" words.",
                "Starts: the time written in the mail. A time zone after it (\"1pm ET\", \"7:30 PM PST\", \"13:00 CET\") is turned into your own time. \"In 1 hour\" counts from when the mail was sent.",
                "Ends: one hour later, unless the mail gives an end (\"1-2:30pm ET\"). Moving the start moves the end along.",
                "A grey line says which words the time was read from. When the mail has no time, the line is orange and the start is the next full hour — check it.",
                "Calendar: every calendar you can write to, your usual one chosen first.",
                "Join link: a Zoom, Teams, Meet, FaceTime, Webex or similar link is found — also one hidden behind a newsletter's counting link — and goes into the event's place and link, so the calendar shows a Join button.",
                "Notes: who sent the mail and its subject, plus the link.",
                "Save (red) puts it into your calendar; the line at the bottom of the window then says \"Added to your calendar: …\". Cancel or Esc adds nothing.",
                "The first time, the Mac asks once whether AMS Mail Companion may use your calendar. If you say no, the page says where to allow it.",
                "The rules that read the time and the link are the same as AMS Calendar Menu's, so both apps read a mail the same way.",
            ]),
            WhatsNewGroup(title: "Also", lines: [
                "How it works has a new part \"Add to calendar\" with its picture, and Signs in this app explains the red camera.",
                "The invented mail you see before adding an account has a new pottery class mail to try the button on.",
                "The 10-minute reminder with a Join button is in AMS Calendar Menu 0.7, so it works for every call in your calendar, not only those made from a mail.",
            ]),
        ]),
        WhatsNewEntry(version: "0.6.1", date: "1 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "This version answers what you chose on 1 Dec 2026: the \"Quiet\" look for the mail list, picked from three.",
                "Only the rows of the mail list change. Nothing else moved.",
                "Not tried on your real mail yet: it was built and tested with invented mail only, so tell me what you see.",
            ]),
            WhatsNewGroup(title: "Changed in the mail list", lines: [
                "The sender's name is never bold now. Before, it was bold while a mail was not read. Now it is plain text in the normal size.",
                "The filled dot alone says \"not read yet\", and the hollow ring says everything is read. That has not changed.",
                "The subject is grey now. Before, it was dark.",
                "The rows have more air: 5 points above and below each row. Before, it was 1 point.",
            ]),
            WhatsNewGroup(title: "New in the mail list", lines: [
                "A light-grey line under the subject shows the first new words of the newest mail.",
                "Before, real mail had no such line, because the mail server gave none.",
                "Now the app quietly fetches the text of the newest mail for the rows that come into view, and the line fills in a moment later.",
                "Settings › Look › \"Lines of preview\" still decides how many lines show (it can be set to none, 1 or 2).",
            ]),
        ]),
        WhatsNewEntry(version: "0.6", date: "1 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "This version answers what you chose on 1 Dec 2026: \"Move it into Companion\". Your separate menu bar app \"AMS Mail Menu\" is retired, and its job now lives inside AMS Mail Companion.",
                "Before, Mail Menu read your mail through Apple Mail, so it only worked while Apple Mail was open. When Apple Mail was closed for about 22 hours on 28 and 29 Nov, it showed nothing new.",
                "Now there is one app and one sign-in, and the envelope works without Apple Mail.",
                "Not tried on your real mail yet: it was built and tested with invented mail only, so tell me what you see.",
            ]),
            WhatsNewGroup(title: "The envelope in the menu bar", lines: [
                "New: an envelope sits in the menu bar. Settings › Menu bar can turn it off.",
                "A plain outline envelope means no new mail.",
                "A blue filled envelope with a number means that many mails are not read in your Inboxes.",
                "An orange envelope with \"!\" means a problem, for example a password that was not accepted, or no internet.",
                "Rest the pointer on the orange envelope and it says what is wrong.",
                "Rest the pointer on any envelope and it says, for example, \"3 new mails, newest at 08:47\", and below it \"Checked 11:20\".",
            ]),
            WhatsNewGroup(title: "The small list", lines: [
                "A click on the envelope opens a small list of your newest 20 mails from both Inboxes. You can set 5 to 100.",
                "The mails are grouped by sender, and the sender with the newest mail is on top.",
                "Each line has the account's colour dot, the subject, the time and the first line of the text.",
                "Mails not read are in full black, and read ones are grey.",
                "A sender with mail not read is open. A click on the sender's name folds it.",
                "Point at a mail line and two buttons appear: \"Read\" marks it read, and \"Put away\" does the same as A in the window.",
                "After \"Put away\" an Undo line shows for your Undo seconds.",
                "A click on a mail opens the main window at that mail.",
                "At the top right: \"Checked 11:20\". At the bottom: \"Check now\", \"Settings\" and the blue \"Open Mail Companion\".",
            ]),
            WhatsNewGroup(title: "The two-finger click on the envelope", lines: [
                "A two-finger click on the envelope opens a menu: Check for new mail now, Open AMS Mail Companion, Go through the Inbox, Settings…, Quit AMS Mail Companion.",
            ]),
            WhatsNewGroup(title: "Settings and the window", lines: [
                "New Settings page \"Menu bar\" with four things: show the envelope (on or off), what it shows when mail waits (the number, a filled envelope only, or nothing), how many mails are in the list (5 to 100), and \"Open at login\", so the envelope is there after a restart.",
                "It has Cancel and Save like every page.",
                "Closing the main window now keeps the app running in the menu bar. Quit ends it.",
                "It still checks for mail every 5 minutes, and now also while the window is closed.",
            ]),
            WhatsNewGroup(title: "Not copied", lines: [
                "Mail Menu's Triage is not copied: \"Go through\" in the window already does that job, one conversation at a time.",
            ]),
        ]),
        WhatsNewEntry(version: "0.5.1", date: "1 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "This version answers what you said right after 0.5: you wanted two more looks, one very much like Apple Mail and one very much like Gmail.",
                "Not tried on your real mail yet: it was built and tested with invented mail only, so tell me what you see.",
            ]),
            WhatsNewGroup(title: "Two new looks", lines: [
                "New look \"Apple Mail\": a grey side bar, a white list and white mail, blue for what you act on, black headings, grey for the quiet things, plain paper cards with small corners (6) and a grey search field.",
                "In the Apple Mail look the folder you chose sits in a grey bar, the way Apple Mail shows it.",
                "New look \"Gmail\": Gmail on the web, with a pale blue-grey page, white panels, navy headings in the side bar, Gmail's blue and red, rounded letters, round cards (16) and a pill-shaped search field (24).",
                "In the Gmail look the folder you chose sits in a light-blue pill, the way Gmail shows it.",
                "At night both looks use their own dark greys, and every colour still reads well on its page.",
                "Settings › Look now has 11 looks instead of 9, in 4 rows of 3 tiles. Before, it was 3 rows of 3.",
            ]),
            WhatsNewGroup(title: "The old Gmail look is now called Google", lines: [
                "Before, the look in Google's four colours was called \"Gmail\". Now it is called \"Google\", so the new Gmail look has the name that fits it.",
                "Its side bar is now Google's light blue (#E8F0FE). Before, it was the pale blue-grey page (#F6F8FC), which now belongs to the new Gmail look.",
                "If you had picked that look, you keep it under its new name.",
            ]),
            WhatsNewGroup(title: "Each account its own look", lines: [
                "With \"Each account its own look\" on, your iCloud mail now starts in the Apple Mail look. Before, it started in the iCloud look.",
                "Your Gmail mail now starts in the new Gmail look. Before, it started in Google's colours.",
                "Each account can still be changed to any look from its menu, and a look you picked yourself stays as it was.",
            ]),
            WhatsNewGroup(title: "Fixed", lines: [
                "The small \"New\" label on a mail was hard to read at night in looks with light night colours, such as Apple Mail. Its letters are now dark at night. Before, they were white.",
            ]),
        ]),
        WhatsNewEntry(version: "0.5", date: "1 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "This version answers what you said after trying 0.4: the looks must be much more distinct, and there should be a shortcut between Gmail and iCloud, and a look for each.",
                "Not tried on your real mail yet: it was built and tested with invented mail only, so tell me what you see.",
            ]),
            WhatsNewGroup(title: "Looks made really different", lines: [
                "Before, Candy, Bleached, Sunny and Sleepy changed only the small coloured words and a faint background, so they looked almost the same. Now each look has its own colours behind the three columns, its own mail cards, its own letters, its own corners and its own search field.",
                "The three columns (folders, mail list, conversation) now each have their own colour behind them in every one of the new looks, by day and by night.",
                "Mail cards in a conversation: Candy shows a white card with a coloured outline; Bleached, iCloud and Gmail show plain paper with a thin line, and the person's colour stays in the name; Classic, Calm, Playful, Sunny and Sleepy keep the colour wash by day and the grey card with a coloured bar by night.",
                "Letters: Candy and Sleepy are now rounded, Bleached is now a serif (like a printed page), all the others are standard. The sizes are still Apple's standard sizes, only the design of the letters changes.",
                "Corners are now different too: Candy 18 (was 14), Bleached 3 (was 12), Sunny 12 (was 10), Sleepy 16 (was 12).",
                "The search field has its own shape: a pill in Gmail (corner 18), round in Candy (14) and Sleepy (12), almost square in Bleached (2), and the usual 6 in the rest.",
                "Candy is a sweet shop: bubble-gum pink behind the folders, cotton-candy pink behind the list, a lilac haze behind the conversation; at night raspberry and plum.",
                "Bleached is a page left in the sun: sand, paper and cream, with faded lilac, denim, dusty rose, mustard and olive; at night a warm grey-brown.",
                "Sunny is sunshine: sunflower yellow behind the folders, butter behind the list, cream behind the conversation, with warm violet, orange and leafy green; at night dark amber.",
                "Sleepy is dusk and bedtime: dusky lavender and mist, with deep lavender, twilight blue, muted rose, honey and sage; at night the sky after sunset.",
                "The colours were picked from candy, sun-faded, sunshine and dusk mood boards on the web. Every colour still reads well on its own page, by day and by night, and none is teal.",
            ]),
            WhatsNewGroup(title: "Two new looks: iCloud and Gmail", lines: [
                "Settings › Look now has 9 looks instead of 7: the new ones are iCloud and Gmail.",
                "iCloud is in the manner of Apple's own mail: a light grey side bar, white mail, Apple's own colours, plain paper cards; at night Apple's dark greys.",
                "Gmail is in the manner of Gmail: a pale blue-grey page with white panels, Google's colours (blue, green, red, yellow, purple), plain paper cards with round corners (16) and a pill-shaped search field; at night its dark grey.",
                "The tiles now sit in a grid of 3 × 3. Before, they sat in 4 above 3.",
                "Each tile is now a tiny window: the three column colours of the look behind it, the five colours as dots, and the look's name in its own letters. Before, a tile showed only dots and a name on a grey plate.",
            ]),
            WhatsNewGroup(title: "Each account its own look", lines: [
                "New switch in Settings › Look: \"Each account its own look\". It is off at the start, so nothing changes for you until you switch it on.",
                "On: the window takes the look of the account you are looking at by itself. Your iCloud mail shows in the iCloud look, your Gmail mail in the Gmail look.",
                "Under the switch, each account has a menu to pick another look for it.",
                "Off: one look for everything, the tile you chose above, as before.",
                "A line under the switch says which of the two is true.",
            ]),
            WhatsNewGroup(title: "Switch account", lines: [
                "Write windows now take the look and its letters too.",
                "The switch-account keys do nothing while a box like Move is open or during Go through, so the list never changes under you.",
                "With \"Each account its own look\" on, the look follows the folder you look at; walking a search list with the arrows never flips it.",
                "New key I: \"Switch account\" shows the Inbox of the other account. With more than two accounts it goes to the next one, and round again. It does nothing while there is only one account.",
                "New key ⌘1: \"First account's Inbox\". New key ⌘2: \"Second account's Inbox\".",
                "The key boxes ⌘1 and ⌘2 now sit beside the two Inbox rows in the folder column, and a line under them says \"Switch account:\" with the box for I.",
                "The three also sit in the menu Go and in the Do anything box, and you can change their keys in Settings › Keys.",
            ]),
        ]),
        WhatsNewEntry(version: "0.4", date: "1 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "This version answers your field-test notes of 1 Dec 2026: reading and everything else was too slow, Check for mail seemed to do nothing, the search words were unclear, Settings said Cancel instead of Done, and folder names showed the server's code.",
                "Not tried on your real mail yet: it was built and tested with invented mail only, so tell me what you see.",
            ]),
            WhatsNewGroup(title: "Faster: reading", lines: [
                "Reading a mail's text and files now has its own second connection to the mail server. Before, one connection did everything, so a check for mail made the mail on screen wait; now it does not.",
                "A mail's plain text and its formatted text now come in one go. Before, they were two waits for the server; now it is one.",
                "A text that is fetched ahead no longer redraws the conversation on screen. Before, the conversation was redrawn up to about 15 times after each click; now only a text of the conversation you are reading redraws it.",
            ]),
            WhatsNewGroup(title: "Faster: checking", lines: [
                "A check now fetches the whole details only of new mail, plus just the read, starred and answered marks of the newest 200 mails. Before, every check fetched the whole details of the newest 200 mails again, every 5 minutes and on every folder click.",
                "Clicking a folder now checks only that folder. Before, it checked both accounts; now a click on a Gmail folder never checks iCloud, and the other way round.",
                "The very first load of a folder still reads the whole details, as before.",
                "The folder list and the mail list are now redrawn only when they really changed. Before, every check redrew them, with all 1,089 of your folders.",
                "The numbers of mails waiting beside the Inboxes are now counted once per check. Before, they were counted again every time the folder column was redrawn.",
            ]),
            WhatsNewGroup(title: "Faster: folder boxes", lines: [
                "Go to folder, Move and the box of \"Always file\" now work out their list once for every letter you type. Before, it was worked out 4 or 5 times.",
                "They draw at most 60 rows. Before, with nothing typed, they drew all 1,089 folders.",
                "With nothing typed, they show your recent folders (and, when moving, the suggested ones) and the line \"Type letters to find any of your 1,089 folders\".",
            ]),
            WhatsNewGroup(title: "Check for mail", lines: [
                "The button now shows a turning wheel and \"Checking…\" while a check runs. Before, it looked the same all the time.",
                "When a whole check went well it shows \"Checked just now\" for about 2 and a half seconds, then goes back to its normal words; a check that failed says so in the line above instead.",
                "Fixed: pressing C while a check was already running did nothing, because the second check was dropped. Now it waits and runs right after the first.",
            ]),
            WhatsNewGroup(title: "Four new looks", lines: [
                "Settings › Look now has 7 looks instead of 3: the new ones are Candy, Bleached, Sunny and Sleepy.",
                "The tiles sit in a grid of 4 above 3, and are a little smaller (52 high, was 64) so that all 7 fit.",
                "Candy: saturated sweet-shop colours (grape, sky blue, bubble-gum, lemon, mint-apple) with very round corners (14) and a strong tint (16 %).",
                "Bleached: faded, washed-out pastels with a little grey, with corners 12 and a light tint (8 %).",
                "Sunny: warm sunshine colours (golden, orange-coral, warm sky blue, leafy green) with corners 10 and a tint of 12 %.",
                "Sleepy: drowsy lavender, twilight blue, muted rose, honey and sage, with corners 12 and the lightest tint (7 %).",
                "Every colour reads well by day and by night, and none is teal. The meaning of each colour stays the same in every look.",
            ]),
            WhatsNewGroup(title: "Settings buttons", lines: [
                "Every Settings page now has one full-colour \"Done\" at the bottom right while nothing has changed; it closes Settings. Before, there was only a greyed-out \"Cancel\" and \"Save\".",
                "Once you change something, \"Cancel\" and \"Save\" take its place, as before.",
                "Escape closes Settings while nothing has changed, and is Cancel once something has.",
                "Look, Safety, Filing, Blocked and Answers all work this way now.",
                "Blocked and Answers keep what you typed but did not save when you look at another tab and come back. Before, Blocked could lose it.",
            ]),
            WhatsNewGroup(title: "Search", lines: [
                "The button for typing a sentence is now \"Read my sentence ↩\". Before, it said \"Understand ↩\".",
                "Under it, a line says what it does: \"Press ↩ and I pick out who, when and which words from your sentence — like “the invoice from Anna last spring”.\" Before, the line was \"turns your sentence into filters, on this Mac only\".",
                "The line that says what was found now starts with \"Looking for:\". Before, it started with \"Understood:\".",
                "It now reads like \"Looking for: mail from Anna · with the words “boat trip”\". Before: \"Understood: from Anna · words: boat trip\".",
                "The way back is now the button \"Search my exact words instead\", with a line under it: \"Searches the sentence word by word, without the filters\". Before, it was \"Back to my words\".",
                "New filter button \"All accounts\": a menu to search one mail service only. After a choice it shows that account's name.",
                "New filter button \"In folder…\": press it and type letters of a folder; the best 8 come up, and \"Any folder\" takes the filter away. Once chosen it shows \"In: <folder name>\".",
                "With nothing typed, \"In folder…\" shows your recent folders and the line \"Showing your recent folders — type letters to find any other\".",
                "Choosing an account also drops a chosen folder that belongs to the other account.",
                "Gone: the button \"This folder\". \"In folder…\" does the same, and any folder you like.",
                "The filter buttons now go onto a second line when the list column is narrow.",
            ]),
            WhatsNewGroup(title: "Filing by subject", lines: [
                "New: mail can now be filed by its subject. Before, a rule always needed a sender.",
                "Press ⇧M on an open mail: the box now has two choices, \"From <sender>\" and \"Subject has the words:\".",
                "With \"Subject has the words:\" the field below is already filled with the mail's subject, without \"Re:\" or \"Fwd:\" in front; change it to the words that matter.",
                "The box then asks \"Always file mail with this subject in\", and the bottom line says \"Rule made: mail with “<words>” in the subject goes to <folder>\".",
                "Such a rule files mail from anyone whose subject has the words; capital letters and accents do not matter.",
                "Too little is refused with \"Type a few more words of the subject — this would catch too much mail.\" That is the case for fewer than 4 letters, or only filler words like Re, Fwd, the, and, for, your. The words must stand as whole words in the subject, in this order: \"tax\" never catches \"Taxi\".",
                "Your own mail is never filed by a subject rule.",
                "Settings › Filing lists such a rule as \"Any sender · subject has “<words>”\", with its own symbol. There, leave \"Address or @domain (empty: anyone)\" empty and fill in \"Subject has (optional)\".",
            ]),
            WhatsNewGroup(title: "Folder names", lines: [
                "A search that finds nothing now says \"No mail matches this search\" (before: \"That is all for now\", the words of an empty Inbox).",
                "Folder names with letters outside plain English are now readable. Before, the server's code showed, for example \"&A6k- Legacy\"; now it reads \"Ω Legacy\".",
                "This holds everywhere a folder name shows: the folder column, Move, Go to folder, the search, Settings › Filing and the grey path lines.",
                "A name that cannot be read is shown as it is, never lost. Mail is still moved by the server's own name, so nothing changes there.",
            ]),
            WhatsNewGroup(title: "The grey path line", lines: [
                "The grey line under a folder in the Move, Go to folder and search boxes now ends with the folder itself, for example \"iCloud · 03 Home · 02 IT · SW\". Before, it stopped at the folder above and left the folder's own name out.",
            ]),
        ]),
        WhatsNewEntry(version: "0.3.1", date: "1 Dec 2026", groups: [
            WhatsNewGroup(title: "App icon", lines: [
                "Before, the app's icon had a calm warm red background; now it is bright blue.",
                "You see it on the app's page in TestFlight, in the Dock and in Finder.",
                "The white hand-drawn envelope is the same, and nothing inside the app changes: its colours, keys and Gmail's warm red dot stay as they were.",
                "It is your pick number 1 from the four blues, 1 Dec 2026.",
            ]),
        ]),
        WhatsNewEntry(version: "0.3", date: "1 Dec 2026", groups: [
            WhatsNewGroup(title: "Read this first", lines: [
                "Three big things are new: mail that files itself, search by typing a sentence, and a much faster check for mail with many folders.",
                "Not tried on your real mail yet: this version was built and tested with invented mail only, so tell me what you see.",
            ]),
            WhatsNewGroup(title: "Filing by itself", lines: [
                "New: mail from a sender can go to a folder by itself. Before, every mail from the same sender had to be moved by hand, every time.",
                "Press ⇧M on an open mail: the box \"Always file <name> in\" asks for a folder; type a few letters and press Return.",
                "The box has a tick \"Everyone at <domain>\" to file the whole domain; it is not shown for big mail providers.",
                "After you move a mail out of the Inbox into one of your own folders, the Undo bar now also offers \"Always file <name> here\". Before, it offered only Undo.",
                "That offer shows only when all the mails you moved are from one sender who has no rule yet.",
                "Making a rule files that sender's mail that is in the Inbox right now. The bottom line says \"Rule made: mail from <name> goes to <folder>\".",
                "Undo right after making a rule takes the rule away again and moves those mails back.",
                "New page Settings › Filing: every rule is listed with its folder and a \"Remove\" button.",
                "To add a rule there, fill in \"Address or @domain\", \"Subject has (optional)\" and \"Type letters of a folder\", then press \"Add\".",
                "The page works on a copy: Cancel and Save at the bottom, and Save files what fits at once.",
                "A rule runs each time the app checks for mail: every 5 minutes, and on \"Check for mail now\".",
                "Filed mail stays marked as not read.",
                "When a check files mail, the bottom line says for example \"Up to date · checked 14:02 · 3 filed to Receipts\", or \"3 filed to Receipts, 1 to Travel 2027\".",
                "The first rule that fits a mail wins; \"Subject has\" ignores capital letters and accents.",
                "Only mail in an Inbox is filed, only into a folder of the same account, and never into Inbox, Sent, Drafts, Trash or Junk.",
                "Nothing is filed while Safe mode is on, and \"Always file this sender\" is greyed out then.",
                "A blocked sender is never filed: blocking comes first.",
                "Your own address, your own mail provider's whole domain and big providers' whole domains (gmail.com, icloud.com and the like) are refused, with a plain sentence.",
                "A mail the server refuses to move is tried only once until the app is opened again, so it can never loop.",
                "Under every conversation there is a new button \"Always file this sender\" with its key ⇧M. Before, there were 8 buttons there; now there are 9.",
                "When you take the offer on the Undo bar, Undo still moves your own mail back, and it removes the rule as well.",
                "\"Always file this sender\" (⇧M) is also in the Mail menu, in the key list and in the Do anything box.",
            ]),
            WhatsNewGroup(title: "Search by sentence", lines: [
                "New: type a sentence in Search, for example \"the invoice from Harbour office last spring\", and press Return. Before, you had to use the filter buttons or type from: and the like.",
                "A full-colour button \"Understand ↩\" shows under the search line as soon as what you typed looks like a sentence (three words or more); it does the same as Return.",
                "The sentence becomes filters: who it is from, which days, with a file, and a few words to look for.",
                "A line under the buttons says what was understood, for example \"Understood: from Harbour office · 1 Mar – 31 May 2026 · words: invoice\".",
                "\"Back to my words\" puts your sentence back as you typed it and takes the filters away. Clearing the search does the same.",
                "It is read on this Mac only: first by plain rules, then, when Apple Intelligence is on, by Apple's model on the Mac. Nothing leaves the Mac and it costs nothing.",
                "While the model reads, the line says \"reading…\"; after 20 seconds the plain rules' reading simply stays.",
                "The model may only name what is written in your sentence; dates are always worked out by the app, never by the model.",
                "English sentences only.",
                "Time words it knows: today, yesterday, this and last week, month, year; last or past 3 days, weeks or months; two years ago; a month (March, Mar) with or without a year; spring, summer, autumn (fall), winter; a year such as 2025.",
                "\"In\", \"during\", \"the\" and \"of\" in front are fine (\"in March 2025\"). A month alone means its latest one that has begun, so \"March\" in January means last March. \"Last winter\" said in winter means the winter before this one.",
                "A range runs from the start of its first day to the end of its last day, so \"yesterday\" is exactly yesterday.",
                "Not read as a sentence: fewer than three words, a line in quotation marks, or a line that already has from:, has:, after:, before: or in:.",
            ]),
            WhatsNewGroup(title: "Faster with many folders", lines: [
                "Faster: a check for mail on an account with hundreds of folders (Gmail has 900 and more labels).",
                "Before, every check read the whole folder list three times from the server, which is slow with that many folders, and opened each folder three times.",
                "Now the folder list is read once, at most every 10 minutes, and again when you press \"Check for mail now\".",
                "Each folder is opened once per check (before, three times).",
                "When the folder list cannot be read this time, the folders remembered from last time are used and the check goes on.",
            ]),
            WhatsNewGroup(title: "First load", lines: [
                "Fixed: the first check of a big Gmail could say \"Could not reach Gmail: The mail server took too long.\"",
                "Now it says \"Loading Gmail for the first time…\".",
                "If it takes too long it says \"Still loading Gmail for the first time — trying again in a minute\" and tries again by itself, one minute apart, up to 5 tries in all.",
                "After that it says \"Gmail could not be loaded yet. Press C to try again.\"; pressing the key starts counting afresh.",
                "A wrong password is still told at once: waiting does not cure it.",
            ]),
            WhatsNewGroup(title: "Smaller things", lines: [
                "Settings › Answers now works on a copy with Cancel and Save. Before, every change was saved at once. Save is the full-colour main button; \"Add answer\" is now a quiet button.",
                "\"Edit answers…\" in the Write window now opens the Answers page of Settings. Before, it opened the first page (Accounts).",
                "\"Your name\" can be changed without signing in again: leave the password empty and press \"Save name\". Before, only signing in again with the password could change it.",
                "Statistics: each card now has one colour, and \"Where it went\" is four rows with their words (Still in Inbox, Put away or filed, Trash, Junk), a bar, the number and the percent.",
                "Before, the same colours meant different things in two cards (violet was Received in Mail per day and Put away or filed in Where it went; amber was Sent and Junk).",
                "In Mail per day, Received is the full violet and Sent a lighter violet.",
                "Files fetched for a forward are tidied away when the app starts, for drafts that no longer exist.",
                "The Settings window is 760 wide (was 680) so the ninth tab, Filing, fits.",
                "Fixed: when the app moved mail by itself (a blocked sender to Junk), the mail you were reading could jump to the next one. Now the open mail stays open, and such moves no longer count as \"recently used\" folders.",
                "Fixed: when the server refused a move, the mail could vanish from the list on this Mac although it was still in its folder on the server. Now it is put back exactly where it was.",
                "Fixed: clicking a folder after a search with filters left the filters on. Now a click on a folder always leaves the search completely.",
                "How it works has a new part \"Filing by itself\", three new lines about search by sentence, and two new signs.",
            ]),
        ]),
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
        case "Looks made really different": Theme.folders; case "Two new looks: iCloud and Gmail": Theme.list
        case "Each account its own look": Theme.search; case "Switch account": Theme.keys
        default: .secondary
        }
    }
}
