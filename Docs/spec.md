# AMS Mail Companion 0.1 — specification

Status: written from `LANE-RULES.md`, the lane briefs and the code of the settings lane's copy. Anything marked **(check at merge)** could not be confirmed from code in that copy, because the other lanes were being written at the same time.

## 1. What the app is
An own mail app for iCloud Mail and Gmail, for one non-technical user. Mac first (macOS 26, SwiftUI); the iPhone follows from the same code. Calm, plain words, English only. Nothing is ever deleted for real.

## 2. The window
- Three columns: folders (violet) | mail list (blue) | conversation (warm red). Search is amber; keys are green (`Theme`).
- The folder column can be hidden (`settings.foldersHidden`, key H). The list is 280–420 pt wide; the window is at least 900 × 520.
- A demo strip (amber) sits on top while the app runs on invented mail. An undo bar sits at the bottom (undo lane) **(check at merge)**.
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
- After a move the device copy changes at once, then the server; a failed move says so in the status line and syncs again. Undo (Z) is offered for `undoSeconds` (5, 10, 20 or 30; default 10).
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

`KeyStroke` labels: ⌃ control, ⌥ option, ⇧ shift, ⌘ command, then the key. `canPerform` greys out actions that make no sense (nothing selected, Undo with nothing to undo, everything that changes mail while Safe mode is on).

## 7. Writing and sending
- Write (N), Reply (R), Reply to all (⇧R), Forward (F) open a Write window; the From account is the conversation's account. Words: "Also send to" (cc), "Secret copy to" (bcc).
- A sent mail waits out the Undo seconds in `pendingSends` before it leaves (compose lane) **(check at merge)**. The server gets a copy in Sent (`MailTransport.send`).

## 8. Accounts
- `MailAccount`: id (a UUID), name, address, kind (`icloud`, `gmail`, `other`), colour (hex), IMAP and SMTP host and port, username. **No password.**
- iCloud: imap.mail.me.com:993, smtp.mail.me.com:587. Gmail: imap.gmail.com:993, smtp.gmail.com:587.
- Both sign in with an **app password** in 0.1. Settings → Accounts shows the steps (iCloud: account.apple.com › Sign-In and Security › App-Specific Passwords; Gmail: 2-Step Verification, then myaccount.google.com/apppasswords; name it "Mail Companion"; paste it).
- "Sign in" really tries: saves the password with `Keychain.save`, asks `model.makeTransport(account, store).folders()`; a non-empty folder list = success. On success the account joins `settings.accounts`, the app leaves demo mode (`becomeReal()`) and syncs. On failure the password is removed again (or the earlier one restored) and a plain sentence is shown.
- Colour per account from 8 fixed colours (blue, orange, violet, green, amber, pink, red, brown — never teal). "Sign in again" replaces the password. "Remove account from this Mac" asks first, removes the password, the device copy of that account's mail and its folder list; the mail stays on the server. Removing the last account returns to invented mail.
- Status word per account: "Signed in" (a password is in this Mac's Keychain), "Needs sign-in" (none; e.g. settings arrived from another device), "Invented" (demo accounts).

## 9. Where data lives, and what is never stored
| What | Where |
|---|---|
| Passwords | This Mac's Keychain only (service `com.schabbauer.AMSMailCompanion.account`, one item per account id). Never in iCloud, a file or a log. |
| Settings | One file `settings.json` (see section 10). No mail, no passwords. |
| Mail (headers, text, search) | The device copy on this Mac: `MemoryStore` for now; `SQLiteStore` at `Application Support/AMS Mail Companion/mail.sqlite` **(check at merge)**. The server holds the original. |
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

- **Place:** the app's iCloud Drive container folder `Documents/settings.json` when `url(forUbiquityContainerIdentifier: nil)` gives one (asked off the main thread; asked again every 10 minutes until it does); otherwise `Application Support/AMS Mail Companion/settings.json`. The iCloud container is not set up yet (entitlement and container id come from main) — until then the local file is used.
- **Moving to iCloud:** iCloud has no file → the local one is copied up once. Both exist and differ → the one with the newer modification date is used; the other is kept as `settings (before merge).json` beside it (an older "before merge" file is moved into Safety copies first). Nothing is dropped silently. If iCloud's file is not downloaded or not readable, nothing moves yet.
- **Safe saving:** a change is saved after a pause of 0.8 s. The file is written to a temporary file and replaced in one step (`NSFileCoordinator` when in iCloud). Before replacing, the old file is kept in `Safety copies/` beside it as `settings <time>.json`, only when the content changed; the last 7 are kept.
- **Never write over what was not read:** a save only happens after the file was read successfully in this run (or was found not to exist). A file that is not downloaded yet or cannot be read is left alone; `model.status` says so in plain words and the save is tried again after 30 seconds.
- **Other devices:** an `NSMetadataQuery` on the file fires a reload. The other device's settings are taken, but a change of this Mac that is not saved yet is kept (it is newer) and saved over, with a safety copy of the other version.
- `--demo` uses a scratch settings file in the temporary folder and no iCloud, so pictures never show or change the real settings.

## 11. Start-up and syncing
- `AppModel.start()` reads the settings; `--demo` or no account → invented mail (`Demo.store()`, accounts `me@example.com` / `me@example.org`), nothing leaves the Mac. Otherwise a real model with the settings' accounts.
- First `sync()` at start, then every 5 minutes while the app runs, and on "Check for mail now" (C). The status line reads "Up to date · checked 14:02" or "Could not reach …".
- Hooks left for main: store swap to `SQLiteStore(path:)`, and `useRealMailIfAvailable()` for the engine lane.

## 12. Safety rules
- Safe mode: read only — no move, put away, trash, star, mark unread, reply, forward or write while on (`canPerform` and the model's actions both check it).
- Nothing is ever deleted for real: Trash only. A move can be undone for some seconds.
- Pictures stay blocked until allowed for that conversation.
- Passwords stay in the Keychain. Remove-account asks first.
- Errors are plain and kind: "Could not reach Gmail, will try again".

## 13. Settings window
Tabs, each with a symbol and a word: Accounts, Keys (the key editor of the keys lane), Look (preview lines 0/1/2, hide the folder column, undo seconds 5/10/20/30), Safety (Safe mode, three fixed facts with a tick), How it works, What's new. The version "AMS Mail Companion 0.1 (1)" is read from the bundle and shown at the bottom of every tab. Look and Safety apply at once (no Save needed); sheets (sign-in, enlarged picture) have Cancel/Done and Escape.

## 14. In-app guide
How it works: parts The window · Conversations · Search · Move and file · PARAGON task · Keys · Write and send · Safety · Signs in this app. Each part = a picture (named `guide-<part>-day` / `-night` in the app's assets; parts: window, conversations, search, move, paragon, keys, write, safety, signs; a missing picture shows nothing; a click shows it bigger with Done) and 2–4 numbered one-sentence lines. Keys in the lines follow the user's own keys.
Signs: filled dot, hollow ring, dot colour, star, paper clip, "New", boxed letter, small dot in the key list, amber strip, card colour. A mark or colour means one thing everywhere.

## 15. Look
SF Symbols for all marks, no emoji, no glow, never teal. Compact (paddings 4–8), Apple text styles only. Main buttons full colour (`.borderedProminent` + tint). Works day and night. Every control has a kebab-case accessibility identifier.

## 16. Not in 0.1
iPhone; Gmail with Google's own sign-in screen (app passwords for now); calm features.

## 17. Tests
Core rules: `swift test --package-path Core`. Settings: `SettingsTests` (empty, partial, unknown keys, wrong types, round trip, garbled file, `noteUse` keeps 12). Apple's run after each push is the safety net.
