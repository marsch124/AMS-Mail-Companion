# AMS Mail Companion 0.2 (build 2) — specification

Status: 30 Nov 2026, checked against the code of version 0.2. Every "(check at merge)" mark of 0.1 is resolved below. Where the code could not show a fact, it says "not verified". The app has still never been run on real mail.

## 1. What the app is
An own mail app for iCloud Mail and Gmail, for one non-technical user. Mac first (macOS 26, SwiftUI); the iPhone follows from the same code. Calm, plain words, English only. Nothing is ever deleted for real.

## 2. The window
- Three columns: folders (violet) | mail list (blue) | conversation (warm red). Search is amber; keys are green (`Theme`).
- The folder column can be hidden (`settings.foldersHidden`, key H). The window is at least 900 × 520 (`WindowRules`).
- **First size** (`WindowRules.startSize`, set as the scene's `defaultSize`): 90 % of the visible screen width (at most 1440) by 92 % of the visible height (at most 900), never below 900 × 520. On a 1312 × 820 visible area this is 1181 × 754. Before 0.2 only the smallest size was set and the Mac chose the rest. After the first start macOS remembers the size the user drags to (the standard window memory; not tested by hand: not verified on a real run).
- **Dividers** (`ColumnDivider`, `ThreeColumns`): a 1 pt line with a 7 pt grab area between folders | list and list | conversation. Dragging changes the width live; the value is written to `settings.folderColumnWidth` / `listColumnWidth` when the drag ends (remembered). A double-click sets the start width: folders 210, list 340. Pointer: column resize.
- **Limits** (`WindowRules`): folders 160–320, list 260–520, conversation at least 380. When the window is too narrow, the list shrinks first (down to 260), then the folders (down to 160); while dragging, a column may grow only as far as the conversation keeps 380. With the folder column hidden there is one divider. (The 0.1 text said the list was 280–420.)
- A demo strip (amber) sits on top while the app runs on invented mail. The undo bar (`UndoBar`) sits at the bottom while `undoStep` is set: its words, an Undo button with its key, and a thin red line that runs down over the Undo seconds.
- Windows: main (`WindowGroup id "main"`), Write (`id "compose"`, one per draft), Settings (the Mac Settings window).
- A link `amsmailcompanion://m?id=<Message-ID>` opens that mail (`AppModel.open(url:)`). PARAGON tasks carry it.

## 3. Conversations
- A conversation is the set of mails that belong together (`threadID`, made by `Threading`), shown oldest first, each Message-ID once, over all folders.
- A colour per person (`Theme.people`, 5 colours, steady per address); the user's own mails stand on the right.
- Repeated quotes are folded away (`QuoteFolder`). Summary line: "6 messages, 3 people".
- Filled dot = something not read yet; hollow ring = all read; the dot takes the account's colour. Counts read "3 waiting".
- Remote pictures stay blocked until `loadPictures` (P) is used for that conversation (`picturesAllowed`, kept only while the app runs).

## 4. Search
- Over the copy on this Mac (`MailStoring.search`), newest first, never ranked. A typed line is parsed by `SearchQuery.parse` (words, from, dates, attachment, folder).
- Buttons narrow by sender, date, attachment and folder. "Everything with this person" (E) lists every mail from that address (`messages(fromAddress:)`). `oldestDate()` tells how far back the copy reaches.

## 5. Moving and filing
- Move (M): type letters of a folder name, Return. Favourites and the 12 most recently used folders (`recentFolderIDs`, newest first) come first.
- Put away = the account's archive folder; Trash = its Trash folder. Nothing else removes mail. Mails only move inside one account.
- After a move the device copy changes at once, then the server; a failed move says so in the status line ("Could not move the mail: …") and syncs again. Undo (Z) is offered for `undoSeconds` (5, 10, 20 or 30; default 10); an Undo moves the mails back on the server too.
- Drag and drop onto a folder moves too.
- PARAGON task (T): opens `amspara://` capture link with a text that links back to the mail (`ParagonLink`).

## 6. Actions and default keys
Every button, menu line, the Command-K box and every key go through `MailAction`, so a key and its button cannot disagree. A key the user changes is stored in `settings.keys` by `rawValue`; only changed keys are stored.

| Action (`MailAction`) | Words on the button | SF Symbol | Default key |
|---|---|---|---|
| `reply` | Reply | `arrowshape.turn.up.left` | R |
| `replyAll` | Reply to all | `arrowshape.turn.up.left.2` | ⇧R |
| `forward` | Forward | `arrowshape.turn.up.right` | F |
| `newMail` | Write | `square.and.pencil` | N |
| `move` | Move | `folder` | M |
| `putAway` | Put away | `archivebox` | A |
| `trash` | Trash | `trash` | ⌫ (delete) |
| `paragonTask` | PARAGON task | `checkmark.square` | T |
| `star` | Star | `star` | S |
| `markUnread` | Mark as not read | `circle.fill` | U |
| `search` | Search | `magnifyingglass` | / |
| `goToFolder` | Go to folder | `folder.badge.gearshape` | G |
| `commandBox` | Do anything | `command` | ⌘K |
| `showKeys` | Show all keys | `keyboard` | ⇧? |
| `nextConversation` | Next | `chevron.down` | J |
| `previousConversation` | Previous | `chevron.up` | K |
| `openConversation` | Open | `return` | ↩ |
| `back` | Back | `chevron.left` | esc |
| `undo` | Undo | `arrow.uturn.backward` | Z |
| `toggleFolders` | Hide or show folders | `sidebar.left` | H |
| `checkNow` | Check for mail now | `arrow.clockwise` | C |
| `loadPictures` | Load pictures | `photo` | P |
| `everythingWithPerson` | Everything with this person | `person.crop.rectangle.stack` | E |
| `settings` | Settings | `gearshape` | ⌘, |
| `goThrough` | Go through | `rectangle.stack` | ⇧G |
| `blockSender` | Block sender | `hand.raised` | B |
| `unsubscribe` | Unsubscribe | `envelope.badge.shield.half.filled` | ⇧U |
| `statistics` | Statistics | `chart.bar` | ⇧S |

`KeyStroke` labels: ⌃ control, ⌥ option, ⇧ shift, ⌘ command, then the key. `canPerform` greys out actions that make no sense (nothing selected, Undo with nothing to undo, everything that changes mail while Safe mode is on). New in 0.2: Block sender needs a conversation and Safe mode off and a sender that is not yours and not blocked yet; Unsubscribe needs Safe mode off and a mail that offers a way; Go through needs a non-empty list (or is already on); Statistics is always available.

## 7. Writing and sending
- Write (N), Reply (R), Reply to all (⇧R), Forward (F) open a Write window; the From account is the conversation's account (for Write: the one being looked at, else the first). Words: "Also send to" (cc), "Secret copy to" (bcc), under "Add copy lines".
- A sent mail waits out the Undo seconds in `pendingSends` (`ComposeModel`) before it leaves; Undo takes it back into a draft. The server gets a copy in Sent (`MailTransport.send`).
- **From line (0.2):** each account has an optional `personName`. The Write window shows `ComposeRules.fromLine`: "Anna Berg <anna@example.com>" when a name is set, otherwise the bare address (before 0.2: always the bare address). The sent mail carries the same name (`EngineHeaders.senderName`, used in `EngineMapping`). The name is typed in the "Add iCloud Mail / Add Gmail / Sign in again" sheet (field "Your name", caption "Shown to people you write to"). To change it later the sheet is opened with "Sign in again", which asks for the app password again.
- **Forward keeps the files (0.2):** on Forward the app fetches each file of the mail (`attachmentData`) into a temporary folder `AMS Mail Companion forward/<draft id>` and adds it to the draft. A file that cannot be fetched or comes back empty is named in a note above the text ("Could not fetch … — add it by hand if it should go along"; in demo mail: "… is invented mail, so it has no file to forward"). Before 0.2 the files were dropped.
- **Standard answers (0.2):** `settings.standardAnswers`, each `StandardAnswer` (id, title, text). The Write window has an "Answers" button (symbol `text.bubble`, green) under the text: a menu of the titles; choosing one puts its text in at the cursor, else at the top of the new words above the quoted mail. The menu ends with "Edit answers…" (opens Settings); with no answers it says "No standard answers yet — add them in Settings › Answers". Beside it the caption "Help with English: select text, right-click, Writing Tools" — this is Apple's own Writing Tools; the app has no AI service of its own.
- **Settings › Answers:** title "Standard answers"; "Add answer" opens a sheet with Title and Text, Cancel and Save (Save is off until both are filled; Esc = Cancel). An empty list shows "No standard answers yet" and "Add three examples" (three invented friendly texts: "Thank you — received", "I will come back to you", "Kind no"). Rows are dragged to change the order (caption "Drag a line to change the order"); "Remove" takes one out of the list; a click on a row edits it.

## 8. Accounts
- `MailAccount`: id (a UUID), name, address, kind (`icloud`, `gmail`, `other`), colour (hex), IMAP and SMTP host and port, username. **No password.**
- iCloud: imap.mail.me.com:993, smtp.mail.me.com:587. Gmail: imap.gmail.com:993, smtp.gmail.com:587.
- Both sign in with an **app password** (still so in 0.2). Settings → Accounts shows the steps (iCloud: account.apple.com › Sign-In and Security › App-Specific Passwords; Gmail: 2-Step Verification, then myaccount.google.com/apppasswords; name it "Mail Companion"; paste it).
- "Sign in" really tries: saves the password with `Keychain.save`, asks `model.makeTransport(account, store).folders()`; a non-empty folder list = success. On success the account joins `settings.accounts`, the app leaves demo mode (`becomeReal()`) and syncs. On failure the password is removed again (or the earlier one restored) and a plain sentence is shown.
- The sign-in sheet also asks "Your name" (optional, see section 7).
- Colour per account from 8 fixed colours (blue, orange, violet, green, amber, pink, red, brown — never teal). "Sign in again" replaces the password. "Remove account from this Mac" asks first, removes the password, the device copy of that account's mail and its folder list; the mail stays on the server. Removing the last account returns to invented mail.
- Status word per account: "Signed in" (a password is in this Mac's Keychain), "Needs sign-in" (none; e.g. settings arrived from another device), "Invented" (demo accounts).

## 9. Where data lives, and what is never stored
| What | Where |
|---|---|
| Passwords | This Mac's Keychain only (service `com.schabbauer.AMSMailCompanion.account`, one item per account id). Never in iCloud, a file or a log. |
| Settings | One file `settings.json` (see section 10). No mail, no passwords. |
| Mail (headers, text, search) | The device copy on this Mac: `SQLiteStore` at `Application Support/AMS Mail Companion/mail.sqlite` (`AppModel.openMailStore`). If that file cannot be opened it is left untouched, the status line says so, and the app keeps the mail in memory (`MemoryStore`) for that run. The server holds the original. A database from 0.1 is kept: new tables and columns are added by migrations (`v2-unsubscribe-uidvalidity` adds each mail's unsubscribe fields and each folder's UIDVALIDITY) and no mail is dropped. |
| Code | GitHub (marsch124). Never real mail or addresses in the repository. |
Never stored: passwords outside the Keychain, mail in iCloud Drive, remote pictures, anything about the user's mail on a server of ours (there is none).

## 10. Settings and how they sync
`AppSettings` (Core, `Settings.swift`) — tolerant decoding: a missing or wrongly typed key falls back to its default, an unknown key is ignored, a file that is not JSON at all fails to load and is then **not** written over.

| Key | Meaning | Default |
|---|---|---|
| `accounts` | the accounts (no passwords) | none |
| `favouriteFolderIDs` | folders pinned in Move | none |
| `recentFolderIDs` | last folders used, newest first, at most 12 (`noteUse`) | none |
| `keys` | only the keys the user changed | none |
| `foldersHidden` | hide the folder column | off |
| `undoSeconds` | 5, 10, 20 or 30 | 10 |
| `safeMode` | read only | off |
| `previewLines` | 0, 1 or 2 lines of preview in the list | 1 |
| `blockedSenders` | lower-case addresses ("news@example.com") or whole domains ("@example.com") | none |
| `standardAnswers` | the standard answers (id, title, text), in order | none |
| `look` | `classic`, `calm` or `playful` | classic |
| `folderColumnWidth` | width of the folder column, remembered from the divider | 210 |
| `listColumnWidth` | width of the mail list, remembered from the divider | 340 |

- **Place:** the app's iCloud Drive container folder `Documents/settings.json` when `url(forUbiquityContainerIdentifier: nil)` gives one (asked off the main thread; asked again every 10 minutes until it does); otherwise `Application Support/AMS Mail Companion/settings.json`. No iCloud entitlement is in `project.yml` in 0.2, so in practice the local file is used: settings stay on this Mac, no iCloud sync yet (not verified on a real run).
- **Moving to iCloud:** iCloud has no file → the local one is copied up once. Both exist and differ → the one with the newer modification date is used; the other is kept as `settings (before merge).json` beside it (an older "before merge" file is moved into Safety copies first). Nothing is dropped silently. If iCloud's file is not downloaded or not readable, nothing moves yet.
- **Safe saving:** a change is saved after a pause of 0.8 s. The file is written to a temporary file and replaced in one step (`NSFileCoordinator` when in iCloud). Before replacing, the old file is kept in `Safety copies/` beside it as `settings <time>.json`, only when the content changed; the last 7 are kept.
- **Never write over what was not read:** a save only happens after the file was read successfully in this run (or was found not to exist). A file that is not downloaded yet or cannot be read is left alone; `model.status` says so in plain words and the save is tried again after 30 seconds.
- **Other devices:** an `NSMetadataQuery` on the file fires a reload. The other device's settings are taken, but a change of this Mac that is not saved yet is kept (it is newer) and saved over, with a safety copy of the other version.
- `--demo` uses a scratch settings file in the temporary folder and no iCloud, so pictures never show or change the real settings.

## 11. Start-up and syncing
- `AppModel.start()` reads the settings; `--demo` or no account → invented mail (`Demo.store()`, accounts `me@example.com` / `me@example.org`), nothing leaves the Mac. Otherwise a real model with the settings' accounts.
- First `sync()` at start, then every 5 minutes while the app runs, and on "Check for mail now" (C). The status line reads "Up to date · checked 14:02" or "Could not reach …".
- After each sync of the folders, `applyBlocks()` runs (section 12a). When the server's UIDVALIDITY of a folder differs from the one remembered (the server renumbered it), the sync removes that folder's mails from the device copy only (never from the server) and loads the folder afresh; the first time a value is seen it is only remembered (`Syncer`).
- Sending: IMAP port 993 and SMTP port 465 use TLS from the first byte; every other port (587) must upgrade with STARTTLS, and when the server cannot, the connection is closed before the password is sent (`ConnectionSecurity`, `IMAPTransport`). "Plain text" is honoured only for a server on this Mac.

## 12. Safety rules
- Safe mode: read only — no move, put away, trash, star, mark unread, reply, forward, write, block, unsubscribe or quiet blocking while on (`canPerform` and the model's actions both check it).
- Nothing is ever deleted for real: Trash only. A move can be undone for some seconds.
- Pictures stay blocked until allowed for that conversation.
- Passwords stay in the Keychain. Remove-account asks first.
- Errors are plain and kind: "Could not reach Gmail, will try again".

## 12a. New in 0.2: Go through, blocking, unsubscribing, statistics
**Go through (⇧G, `GoThroughView`, `GoThroughRules`, `AppModel.toggleGoThrough`).** Starts at the selected conversation, else the first; needs a non-empty list. The main window shows one conversation centred (at most 760 wide) instead of the three columns. Top line: "Go through · <folder> · 3 of 12" (when done: "Go through · <folder> · all 12 seen") with a thin blue bar (`fraction`). Buttons: "Skip" (J), "Back one" (K), "Stop" (Esc and ⇧G shown). Skip counts as skipped; moving to a later conversation with a key or a click counts the ones jumped over as skipped; Back one never goes before the first. A conversation that leaves the list (put away, moved, trashed) counts as handled and the next slides in; the total stays steady. J on the last conversation ends it. End screen: check mark, "That is all for now", "You handled 7 conversations · 2 skipped" (the skipped part only when there are any), main button "Back to the mail list" (Esc or Return). Esc leaves only when no sheet is open and no text field has focus. All other keys work as usual.

**Block sender (B, `Blocking.swift`, `BlockRules`).** Blocks the address of the newest mail of the open conversation; refused for your own addresses and for already blocked ones. A confirmation asks: "Block <address>?" with "Block" and "Cancel". The address is added to `settings.blockedSenders`; its mails in any Inbox move to the account's Junk folder, or to Trash when the account has no Junk folder (status line: "Blocked <address>. This account has no Junk folder, so its mail goes to Trash."; otherwise "Blocked <address>"). The Undo bar says "Blocked <address> · N moved to Junk · Undo unblocks and moves them back"; Undo removes the block again and moves back the mails of the first folder only when several accounts were hit. Only Inbox mail is moved; nothing is deleted. An entry is an address or `@domain` (`normalise`: lower case, "Name <a@b.example>" and a bare "example.com" are accepted). Pressing B blocks one address; a whole domain is added only by typing it in Settings › Blocked.
**Quiet blocking (`applyBlocks`):** after every sync and after Save in Settings › Blocked, mail of blocked senders that sits in an Inbox moves to Junk (an account without a Junk folder is skipped — the quiet way never uses Trash), without an Undo bar; entries that are an own address, the domain of an own address, or a shared provider domain (`BlockRules.sharedProviders`: gmail.com, icloud.com, me.com, outlook.com …) are ignored and refused in Settings › Blocked with a plain sentence; Save there applies only what was added or removed in the page, so a block made meanwhile with B is kept; a mail the server refused to move is tried only once per run. It runs only while the app is open and only with Safe mode off.
**Settings › Blocked:** a list of entries (symbol `person.crop.circle.badge.xmark` for an address, `building.2` for "Everyone at example.com"), "Remove" per line, a field "name@example.com or @example.com" with the button "Block an address or @domain", and Cancel and Save (changes apply on Save; Esc = Cancel). Empty: "Nobody is blocked. Press B on a mail to block its sender." A wrong entry says "That is not an address or a domain."

**Unsubscribe (⇧U, `UnsubscribeRules`).** The button is shown only when the newest mail of the conversation that has a List-Unsubscribe header offers a usable way (the header is stored per mail). Best way first: (1) one-click: an https link and the mail's List-Unsubscribe-Post header allow it; the app sends one POST "List-Unsubscribe=One-Click" and nothing else opens (asks: "This tells <who> to stop sending. Nothing else is opened."; done: "Asked <who> to stop sending"); (2) a short mail from the conversation's account address to the mailto address ("This sends a short mail from <address> to <to> asking to stop."); (3) their page opened in the browser ("This opens their page in your browser to finish there."; button "Open page"). Plain http links only ever count as a page. It always asks first (title "Unsubscribe from <who>?"). On invented mail it only says what it would do ("Demo: …"). Off while Safe mode is on.

**Statistics (⇧S, `StatisticsView`, `StatsRules`).** A sheet (620 × 640) with the caption "Counted from the mail on this Mac · back to <month year>" and "Done" (Esc closes). Counted from the device copy only; each Message-ID once; drafts are left out; a mail in several folders counts where it says most (Inbox, then Trash, then Junk, then filed). Mails from the user's own addresses count as sent. Cards: **Waiting now** (not read, in an Inbox; total and per account in the account's colour); **Mail per day** (last 28 days, received and sent as bars, "N received, N sent · about X received per day · busiest day …"); **Top senders** (last 90 days, 8 at most, count, bar, "N still in Inbox"); **Where it went** (mail received in the last 28 days: Still in Inbox, Put away or filed, Trash, Junk, with whole percents that add to 100); **Time to answer** (my mails that answer a received mail by In-Reply-To, last 90 days, the middle value, "Half of your answers go out within 3 hours (based on N answers)", needs at least 3 answers, else "Too few answers to say yet."); **Busiest time** (hour and weekday of received mail, last 90 days, "Most mail arrives between 09:00 and 10:00, and on Tuesdays."). With fewer than 5 different mails in 90 days the sheet says "Not enough mail on this Mac yet".

**Looks (`LookRules`, `AppLook`).** Three looks: Classic (exactly the colours of 0.1, the same by day and by night), Calm (softer, a little greyed; card corner 8, colour wash 0.07), Playful (brighter and friendlier, flat; corner 14, wash 0.14). Classic has corner 8 and wash 0.10. Each look has five part colours (folders violet, list blue, conversation warm red, search amber, keys green) plus two person colours; the meaning of each colour is the same in every look. Never teal. Settings redraws when the look changes.

## 13. Settings window
Window 680 × 560. Tabs, each with a symbol and a word: Accounts, Keys (the key editor), Look (`paintpalette`), Safety (`lock.shield`), Blocked (`hand.raised`), Answers (`text.bubble`), How it works, What's new. The version "AMS Mail Companion 0.2 (2)" is read from the bundle and shown at the bottom of every tab. **Look** (three look tiles, each with its five colours as dots and its name; the chosen tile has a thick frame and a tick; "Changes the colours of the whole app. The meaning of each colour stays the same."; lines of preview 0/1/2, hide the folder column, seconds to undo 5/10/20/30) and **Safety** (Safe mode; "Always true": "Nothing is ever deleted for real — Trash only", "Pictures in mails stay blocked until you allow them", "Passwords stay in the Keychain", each with a green lock with a shield) now work on a draft with Cancel and Save at the bottom right (`DraftBar`): Save is the full-colour main button and is off until something changed; Esc or Cancel throws the draft away; Return or ⌘S saves. Before 0.2 both applied at once. A change that arrives from another device replaces an untouched draft. Sheets (sign-in, answer, enlarged picture) have Cancel/Done and Escape.

## 14. In-app guide
How it works: parts The window · Conversations · Search · Move and file · PARAGON task · Keys · Write and send · Go through · Block and unsubscribe · Statistics · Looks · Safety · Signs in this app. Each part = a picture (named `guide-<part>-day` / `-night` in the app's assets; slugs: window, conversations, search, move, paragon, keys, write, gothrough, block, statistics, looks, safety, signs; a missing picture shows nothing; a click shows it bigger with Done) and 2–5 one-sentence lines with a small numbered circle each. `GuidePart.spots` places numbered black circles on the picture (spot 1 = line 1; positions as parts of width and height from the top left); empty until the pictures exist. Keys in the lines follow the user's own keys.
Signs: filled dot, hollow ring, dot colour, star, paper clip, "New", boxed letter, small dot in the key list, amber strip, card colour; new in 0.2: raised hand (Block sender and the Blocked list), ring with a tick on a look tile (the chosen look), thin blue bar in Go through (progress), thin red line on the Undo bar (time left), lock with a shield in Safety (always true), numbered black circle on a guide picture (matches the line). A mark or colour means one thing everywhere.

## 15. Look
SF Symbols for all marks, no emoji, no glow, never teal. Compact (paddings 4–8), Apple text styles only. Main buttons full colour (`.borderedProminent` + tint). Works day and night. Every control has a kebab-case accessibility identifier.

## 16. Not yet
The iPhone version (not started); Gmail with Google's own sign-in screen (app passwords for now); iCloud sync of the settings (the code can use an iCloud folder, but the app has no iCloud entitlement yet); running on real mail (never done).

## 17. Tests
Core rules: `swift test --package-path Core`. Settings: `SettingsTests` (empty, partial, unknown keys, wrong types, round trip, garbled file, `noteUse` keeps 12). Apple's run after each push is the safety net.
Version 0.2 added data tests for the window rules, the look palettes, blocking, unsubscribing, go-through, statistics and the UIDVALIDITY reload (see `Core/Tests`); the exact list is not repeated here.

**Fixes at the 0.2 fault check.** Unsubscribe by mail accepts exactly one plain address (no comma, semicolon, brackets, quotes or control characters) and strips control characters from subject and body (limits 200 / 2000 characters). Forwarded files are saved each in its own numbered folder, so two files with the same name both go along. The smallest window (900 wide) shows the conversation's buttons three to a row.

**0.2.1 — arrows.** A plain up or down arrow (no held key) in the main window performs Previous / Next (`KeyRules.arrowAction`), which selects the conversation and shows it on the right; not while typing, not under a sheet, and not when the user has given that arrow to another action in Settings › Keys.

**0.2.2 — night colours.** Classic now has its own night values (`LookRules`): folders #A79BFF, list #6AA6FF, conversation #FF8A66, search #F2B84B, keys #6CCB7E, person two #C29BFF, person five #FF86BC; day values unchanged. A mail card (`MailCard` in Theme.swift) is by day a 13 % wash of the person's colour, by night white at 7 % with a 4-pt bar in the person's colour at its left edge, in every look.

**0.2.3 — sign-in.** The sign-in test in the account sheet uses `AppModel.realTransport(for:)` (an `IMAPTransport`), never `model.makeTransport`, which is the invented-mail transport while no account exists. Checked on 30 Nov 2026 with an invented address and a wrong password: imap.mail.me.com:993 and imap.gmail.com:993 connect over TLS and answer "did not accept the password".

**0.2.4 — loading mail texts.** `BodyLoader` (App/Sources/BodyLoader.swift) fetches texts one at a time per account: the open conversation first (its newest mail first), then the next three and the previous one in the list, then the top 15 of the list; each mail once (ids in flight are skipped; a failed one is not asked again for 30 s and the status line says "Could not load this mail: …" when it is the one on screen). Texts are kept in the device copy. `IMAPTransport` remembers the open mailbox per connection (`OpenMailbox`) and sends SELECT only when it changes or after any error. A conversation is marked as read 0.9 s after it was selected, if it is still selected.
