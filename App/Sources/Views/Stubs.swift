import SwiftUI
import MailCompanionCore

// First, empty forms of every screen, so the app builds. Each lane REPLACES its own stub by deleting it here
// and writing the real view in its own file (named in LANE-RULES.md).

struct FolderColumn: View { var body: some View { Text("Folders").frame(maxWidth: .infinity, maxHeight: .infinity) } }
struct ListColumn: View { var body: some View { Text("Mail list").frame(maxWidth: .infinity, maxHeight: .infinity) } }
struct ConversationColumn: View { var body: some View { Text("Conversation").frame(maxWidth: .infinity, maxHeight: .infinity) } }
struct UndoBar: View { var body: some View { EmptyView() } }
struct MoveBox: View { enum Purpose { case move, goTo }; let purpose: Purpose; var body: some View { Text("Move").padding() } }
struct CommandBox: View { var body: some View { Text("Do anything").padding() } }
struct KeysSheet: View { var body: some View { Text("Keys").padding() } }
struct SettingsView: View { var body: some View { Text("Settings").padding() } }
struct MailCommands: Commands { let model: AppModel; var body: some Commands { CommandGroup(after: .toolbar) { EmptyView() } } }
struct ComposeView: View { let draftID: String; var body: some View { Text("Write").padding() } }
struct KeyEditorView: View { var body: some View { Text("Change keys").padding() } }
/// Shown above the window while the app runs on invented mail (settings lane).
struct DemoBanner: View { var body: some View { EmptyView() } }
