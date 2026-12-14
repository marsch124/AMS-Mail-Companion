import SwiftUI
import MailCompanionCore

/// 0.21: "Add account" on the iPhone and iPad — the same steps and the same real sign-in test as on the Mac
/// (`SignInCheck`): the password is tried against the server before the account is kept.
struct MobileAddAccount: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var kind: AccountKind = .icloud
    @State private var address = ""
    @State private var password = ""
    @State private var personName = ""
    @State private var busy = false
    @State private var problem: String?

    private var canSignIn: Bool { address.contains("@") && address.contains(".") && !password.isEmpty && !busy }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Mail service", selection: $kind) {
                        Text("iCloud Mail").tag(AccountKind.icloud); Text("Gmail").tag(AccountKind.gmail)
                    }.pickerStyle(.segmented).accessibilityIdentifier("add-account-kind")
                    TextField(kind == .icloud ? "you@icloud.com" : "you@gmail.com", text: $address)
                        .textContentType(.emailAddress).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                        .accessibilityIdentifier("add-account-address")
                    SecureField("App password", text: $password).textContentType(.password).accessibilityIdentifier("add-account-password")
                    TextField("Your name (shown to people you write to)", text: $personName).accessibilityIdentifier("add-account-name")
                }
                MobileAppPasswordSteps(kind: kind)
                if busy {
                    HStack(spacing: 6) { ProgressView(); Text("Checking with \(SignInCheck.service(kind))…").foregroundStyle(.secondary) }
                        .accessibilityIdentifier("add-account-busy")
                }
                if let problem {
                    Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Theme.danger).font(.callout)
                        .accessibilityIdentifier("add-account-problem")
                }
            }
            .navigationTitle("Add account").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("add-account-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sign in") { Task { await signIn() } }.buttonStyle(.borderedProminent).tint(Theme.list)
                        .disabled(!canSignIn).accessibilityIdentifier("add-account-sign-in")
                }
            }
        }
        .accessibilityIdentifier("add-account")
    }

    private func signIn() async {
        let addr = address.trimmingCharacters(in: .whitespaces)
        problem = nil
        if !model.isDemo, model.settings.accounts.contains(where: { $0.address.lowercased() == addr.lowercased() }) {
            problem = "This address is already in the list."; return
        }
        busy = true; defer { busy = false }
        var account = kind == .icloud ? MailAccount.icloud(address: addr) : MailAccount.gmail(address: addr)
        let name = personName.trimmingCharacters(in: .whitespaces)
        account.personName = name.isEmpty ? nil : name
        if let why = await SignInCheck.tryAccount(account, password: password) { problem = why; return }
        password = ""
        model.addAccount(account)
        model.wantsAddAccount = false
        dismiss()
    }
}

/// The four steps to make an app password, with the page to open as a real link.
struct MobileAppPasswordSteps: View {
    let kind: AccountKind
    var body: some View {
        Section("How to get an app password") {
            ForEach(Array(SignInCheck.steps(kind).enumerated()), id: \.offset) { i, s in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "\(i + 1).circle.fill").foregroundStyle(Theme.keys)
                    if let url = s.link { Link(s.words, destination: url).font(.callout) } else { Text(s.words).font(.callout) }
                }
            }
        }
    }
}

/// Only when a password has not come over through iCloud Keychain: type the app password once.
/// 0.21: it is tried against the server first, like on the Mac; a wrong one is not kept and the sheet says why.
struct MobileSignIn: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let account: MailAccount
    @State private var password = ""
    @State private var busy = false
    @State private var problem: String?
    var body: some View {
        NavigationStack {
            Form {
                Section { SecureField("App password", text: $password).textContentType(.password).accessibilityIdentifier("signin-password") }
                    footer: { Text("The app password you made for \(account.address). " + (Keychain.deviceOnly ? "It is kept in this device's Keychain only, never in a file." : "It is kept in your iCloud Keychain, encrypted so only your devices can read it, never in a file.")) }
                MobileAppPasswordSteps(kind: account.kind)
                if busy { HStack(spacing: 6) { ProgressView(); Text("Checking with \(SignInCheck.service(account.kind))…").foregroundStyle(.secondary) } }
                if let problem {
                    Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Theme.danger).font(.callout)
                        .accessibilityIdentifier("signin-problem")
                }
            }
            .navigationTitle(account.name).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sign in") { Task { await signIn() } }
                        .buttonStyle(.borderedProminent).tint(Theme.list).disabled(password.isEmpty || busy)
                        .accessibilityIdentifier("signin-save")
                }
            }
        }
    }
    private func signIn() async {
        problem = nil; busy = true; defer { busy = false }
        if let why = await SignInCheck.tryAccount(account, password: password) { problem = why; return }
        password = ""
        model.signInRefused.remove(account.id)   // 0.21 review: the new password was accepted
        model.becomeReal()
        dismiss()
    }
}
