import SwiftUI
import MailCompanionCore

/// 0.21: before saving the rules and answers file — lock it with a password, or not.
/// The password lives only in these fields while the sheet is open; it is cleared when the sheet closes.
struct BackupPasswordSheet: View {
    /// nil = save without password.
    let choose: (String?) -> Void
    let cancel: () -> Void
    @State private var password = ""
    @State private var again = ""

    var body: some View {
        let problem = SettingsBackup.passwordProblem(password, again: again)
        VStack(alignment: .leading, spacing: 8) {
            Label("Protect the file with a password?", systemImage: "lock.doc").font(.headline).foregroundStyle(Theme.keys)
            SecureField("Password", text: $password).textContentType(.newPassword)
                .accessibilityIdentifier("backup-password")
            SecureField("Password again", text: $again).textContentType(.newPassword)
                .accessibilityIdentifier("backup-password-again")
            Text("Without the password the file cannot be read back — there is no way to recover it.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button("Cancel") { cancel() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("backup-password-cancel")
                Spacer()
                Button("Save without password") { choose(nil) }.buttonStyle(.bordered)
                    .accessibilityIdentifier("backup-password-skip")
                Button("Save with password") { choose(password) }
                    .buttonStyle(FilledButtonStyle(color: Theme.keys)).disabled(problem != nil)
                    .keyboardShortcut(.defaultAction).accessibilityIdentifier("backup-password-save")
            }
            if let problem, !password.isEmpty || !again.isEmpty {
                Text(problem).font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityIdentifier("backup-password-reason")
            } else if problem != nil {
                Text("Type a password of at least \(SettingsBackup.minimumPasswordLength) characters twice to lock the file.")
                    .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityIdentifier("backup-password-reason")
            }
        }
        .padding(12)
        #if os(macOS)
        .frame(width: 420)
        #endif
        .onDisappear { password = ""; again = "" }
        .accessibilityElement(children: .contain).accessibilityIdentifier("backup-password-sheet")
    }
}

/// 0.21: reading back a locked file — asks for its password. A wrong one keeps the sheet open with a plain line.
struct BackupOpenSheet: View {
    /// True when the password opened the file.
    let open: (String) -> Bool
    let cancel: () -> Void
    @State private var password = ""
    @State private var wrong = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("This file is locked with a password", systemImage: "lock.doc").font(.headline).foregroundStyle(Theme.keys)
            SecureField("Password", text: $password).textContentType(.password)
                .onChange(of: password) { wrong = false }
                .onSubmit { try_() }
                .accessibilityIdentifier("backup-open-password")
            if wrong {
                Label("That password does not open this file.", systemImage: "exclamationmark.triangle.fill")
                    .font(.callout).foregroundStyle(.orange).accessibilityIdentifier("backup-open-wrong")
            }
            HStack(spacing: 8) {
                Spacer()
                Button("Cancel") { cancel() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("backup-open-cancel")
                Button("Open") { try_() }
                    .buttonStyle(FilledButtonStyle(color: Theme.keys)).disabled(password.isEmpty)
                    .keyboardShortcut(.defaultAction).accessibilityIdentifier("backup-open-open")
            }
        }
        .padding(12)
        #if os(macOS)
        .frame(width: 380)
        #endif
        .onDisappear { password = ""; wrong = false }
        .accessibilityElement(children: .contain).accessibilityIdentifier("backup-open-sheet")
    }

    private func try_() {
        guard !password.isEmpty else { return }
        if !open(password) { wrong = true }
    }
}
