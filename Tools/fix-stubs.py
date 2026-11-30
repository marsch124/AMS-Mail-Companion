#!/usr/bin/env python3
# After merging a lane: rewrite Stubs.swift so it holds only the screens no lane has written yet.
import re, pathlib
root = pathlib.Path(__file__).resolve().parent.parent / "App/Sources"
stubs = {
 "FolderColumn": 'struct FolderColumn: View { var body: some View { Text("Folders").frame(maxWidth: .infinity, maxHeight: .infinity) } }',
 "ListColumn": 'struct ListColumn: View { var body: some View { Text("Mail list").frame(maxWidth: .infinity, maxHeight: .infinity) } }',
 "ConversationColumn": 'struct ConversationColumn: View { var body: some View { Text("Conversation").frame(maxWidth: .infinity, maxHeight: .infinity) } }',
 "UndoBar": 'struct UndoBar: View { var body: some View { EmptyView() } }',
 "MoveBox": 'struct MoveBox: View { enum Purpose { case move, goTo }; let purpose: Purpose; var body: some View { Text("Move").padding() } }',
 "CommandBox": 'struct CommandBox: View { var body: some View { Text("Do anything").padding() } }',
 "KeysSheet": 'struct KeysSheet: View { var body: some View { Text("Keys").padding() } }',
 "SettingsView": 'struct SettingsView: View { var body: some View { Text("Settings").padding() } }',
 "MailCommands": 'struct MailCommands: Commands { let model: AppModel; var body: some Commands { CommandGroup(after: .toolbar) { EmptyView() } } }',
 "ComposeView": 'struct ComposeView: View { let draftID: String; var body: some View { Text("Write").padding() } }',
 "KeyEditorView": 'struct KeyEditorView: View { var body: some View { Text("Change keys").padding() } }',
 "DemoBanner": 'struct DemoBanner: View { var body: some View { EmptyView() } }',
}
others = "\n".join(p.read_text() for p in root.rglob("*.swift") if p.name != "Stubs.swift")
left = [v for k, v in stubs.items() if not re.search(r"\bstruct\s+" + k + r"\b", others)]
(root / "Views/Stubs.swift").write_text("import SwiftUI\nimport MailCompanionCore\n\n// Empty first forms of the screens no lane has written yet.\n\n" + "\n".join(left) + "\n")
print("stubs left:", len(left))
