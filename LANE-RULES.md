# Rules for every lane helper — AMS Mail Companion 0.5

You build ONE lane of version 0.5 of a Mac mail app (0.3.1 is released and runs on the user's real mail: 2 accounts, 1,089 folders; keep everything that works), in your OWN working copy (a git worktree named in your brief).
Other helpers build other lanes at the same time in their own copies. Read this file, then your brief.

## The app in five lines
An own mail app for iCloud Mail and Gmail, for one non-technical user. Mac first (macOS 26, SwiftUI), iPhone later.
Window: folders | mail list | conversation. A conversation reads like a chat (oldest first, each mail once, a colour per
person, own mails on the right, repeated quotes folded away). Search is instant. Move = press M, type letters of the folder.
Every action has a key, printed beside its button. Nothing is ever deleted for real. Calm, plain words.

## Where things are
- `Core/Sources/MailCompanionCore/` — the rules. `Model.swift` (the shared types), `Protocols.swift` (MailTransport, MailStoring),
  `Actions.swift` (MailAction + keys), the rule files (Threading, MailRules, KeyRules, ComposeRules …), `Settings.swift`, `MemoryStore.swift`, `Demo.swift` (invented mail), `Sync.swift`.
- `Core/Sources/MailEngine/` — talks to the servers (SwiftMail). `App/Sources/` — the screens. `AppModel.swift` is the one place
  where things happen: screens call `model.perform(.someAction)` and read its values.
- `App/Sources/Views/Stubs.swift` holds an empty first form of what the 0.4 lanes write, under a comment naming each lane.
  You REPLACE your stubs: delete YOUR lines from that file and write the real thing in the file your brief names. Touch nobody else's lines.
- New in 0.4, already on main: `AppLook` cases candy, bleached, sunny, sleepy (Model.swift; LookRules gives them the Classic colours until the looks lane fills them in);
  `MailboxNames.readable` — `MailFolder.name` and `.parents` are now readable ("&A6k- Legacy" → "Ω Legacy"), `path` stays the server's;
  `FilingRule.sender` may be "" (= anyone) when `subjectContains` is set; `SettingsButtons(changed:tint:cancel:save:)` = the bottom buttons of
  EVERY Settings page from now on (nothing changed → "Done" closes Settings; changed → Cancel + Save). His Mac has 1,089 folders: never draw them all.
  Filing: `App/Sources/Filing.swift`, `Core/…/FilingRules.swift`. Search: `App/Sources/Views/ListColumn.swift`, `App/Sources/SentenceSearch.swift`.
- The words "Remove" (a line leaving a list) and never "Delete" unless it is really gone for good.

## Never
- Never change `Model.swift`, `Protocols.swift`, `Actions.swift`, `project.yml`, `Package.swift`, or another lane's files.
  If you truly need a change there, do NOT make it: describe it under "Needs on main" in your report.
  `AppModel.swift`: read it; add behaviour in your own file with `extension AppModel { … }`. Only edit inside it where your brief says so.
- Never real people, real addresses or real mail anywhere — invented only (example.com, "Anna Berg", "Harbour office").
- Never run or `open` the built app, never run UI tests, never touch simulators: the user's Mac screen is shared. Build only.
- Never touch anything outside your working copy (no other app folders, no memory notes, no global settings, no git push).
- No passwords in code, logs, tests or files. Passwords live only in the Keychain (`App/Sources/Keychain.swift`).

## Look and words
- SF Symbols for every symbol inside the app. No emoji. No glow. NEVER teal or turquoise.
- Compact: small paddings (4–8), Apple's standard text styles (.body, .callout, .caption — never custom sizes), rows as tall as their words.
- Colourful: use `Theme` (folders violet, list blue, conversation warm red, search amber, keys green). The main button of a
  screen is full colour (`.borderedProminent` + its tint), never grey.
- Every page where something is changed has Cancel and Save (or Done); Escape = Cancel.
- A mark or colour means ONE thing in the whole app. A button that is only a symbol also gets a word (use `ActionButton`).
- Plain words on screen: Conversation (not thread), Put away (not archive), Also send to (cc), Secret copy to (bcc),
  "3 waiting" (not "3 unread"), kind error sentences ("Could not reach Gmail, will try again"). English only.
- Works by day and by night (use system colours + Theme; check contrast in both).
- Give every control you add an `.accessibilityIdentifier` (kebab-case). On a container use
  `.accessibilityElement(children: .contain)` first, or it hides its insides.

## Build and test — in YOUR copy only
- Rules: `swift test --package-path Core --filter <YourTestClass>` (seconds). Every new rule gets one small test.
- App: `xcodegen generate && xcodebuild -project AMSMailCompanion.xcodeproj -scheme AMSMailCompanion -destination 'platform=macOS' -derivedDataPath build build 2>&1 | grep -E "error|BUILD (SUCCEEDED|FAILED)" | sort -u | head -30`
  Your lane is done only when this says BUILD SUCCEEDED and your tests pass.
- Commit on your branch when done (`git add -A && git commit -m "<lane>: …"`). Do not push, do not merge.

## Your report — once, at most 15 lines
1. What now works, in plain words, with the EXACT words and numbers shown on screen.
2. Files you wrote or changed. 3. Tests added and their result (the real output line). 4. "Needs on main": changes you need in
shared files (or "none"). 5. What you could not do or did not verify — say it plainly; never claim something works that you did not build or test.
