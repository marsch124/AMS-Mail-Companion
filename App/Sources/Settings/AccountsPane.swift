import SwiftUI
import MailCompanionCore

/// The 8 account colours: pleasant by day and by night, no teal.
enum AccountColours {
    static let all: [(name: String, hex: String)] = [
        ("Blue", "#2F6FDE"), ("Orange", "#D9542B"), ("Violet", "#6B5BD6"), ("Green", "#3D8C4A"),
        ("Amber", "#CC8C1A"), ("Pink", "#C74080"), ("Red", "#C0392B"), ("Brown", "#8A6A4A"),
    ]
}

struct AccountsPane: View {
    @Environment(AppModel.self) private var model
    @State private var adding: AccountKind?
    @State private var signingAgain: MailAccount?
    @State private var removing: MailAccount?
    @State private var colours: [String: String] = [:]   // 0.21: account id → picked colour, kept until Save

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if model.isDemo {
                Label("You are looking at invented mail. Add your account to use the app for real.", systemImage: "info.circle.fill")
                    .font(.callout).foregroundStyle(Theme.calm)
            }
            List {
                ForEach(model.accounts) { a in row(a) }
            }
            .listStyle(.inset).frame(minHeight: 150)
            .accessibilityIdentifier("accounts-list")
            EqualWidthRow {
                Button { adding = .icloud } label: { Label("Add iCloud Mail", systemImage: "plus").fillsSlot() }
                    .buttonStyle(FilledButtonStyle(color: Theme.list)).accessibilityIdentifier("accounts-add-icloud")
                Button { adding = .gmail } label: { Label("Add Gmail", systemImage: "plus").fillsSlot() }
                    .buttonStyle(FilledButtonStyle(color: Theme.list)).accessibilityIdentifier("accounts-add-gmail")
            }.fixedSize()
            Spacer(minLength: 0)
            Divider()
            // 0.21: a picked account colour waits for Save, like every other Settings page.
            SettingsButtons(changed: !colours.isEmpty, cancel: { colours = [:] }, save: {
                for (id, hex) in colours { if let i = model.settings.accounts.firstIndex(where: { $0.id == id }) { model.settings.accounts[i].colourHex = hex } }
                colours = [:]
            }, idPrefix: "accounts")
        }
        .padding(12)
        .sheet(item: Binding(get: { adding.map(AddKind.init) }, set: { adding = $0?.kind })) { AccountSheet(kind: $0.kind, existing: nil) }
        .sheet(item: $signingAgain) { AccountSheet(kind: $0.kind, existing: $0) }
        .confirmationDialog("Remove \(removing?.address ?? "this account")?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) {
            Button("Remove account", role: .destructive) { if let r = removing { model.removeAccount(r.id) }; removing = nil }
            Button("Cancel", role: .cancel) { removing = nil }
        } message: {
            Text("The password is removed from this Mac and from iCloud Keychain, so your iPhone and iPad lose it too; they ask you before they remove the account there. The copy of its mail on this Mac is removed. Your mail stays on the server.")
        }
    }

    private func status(_ a: MailAccount) -> (String, Color) {
        if model.isDemo { return ("Invented", Theme.calm) }
        return Keychain.password(accountID: a.id) != nil ? ("Signed in", Theme.success) : ("Needs sign-in", Theme.warning)
    }

    private func row(_ a: MailAccount) -> some View {
        let st = status(a), hex = colours[a.id] ?? a.colourHex
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 3).fill(Color(hex: hex)).frame(width: 12, height: 12).accessibilityHidden(true)
                Text(a.name).font(.body.weight(.semibold))
                Text(a.address).font(.callout).foregroundStyle(.secondary)
                Spacer()
                Text(st.0).font(.caption.weight(.semibold)).foregroundStyle(st.1)
            }
            if !model.isDemo {
                HStack(spacing: 6) {
                    ForEach(AccountColours.all, id: \.hex) { c in
                        Button { setColour(a, c.hex) } label: {
                            RoundedRectangle(cornerRadius: 3).fill(Color(hex: c.hex)).frame(width: 16, height: 16)
                                .overlay { if hex.uppercased() == c.hex { Image(systemName: "checkmark").font(.caption2.bold()).foregroundStyle(.white) } }
                        }
                        .buttonStyle(.plain).help(c.name).accessibilityLabel("\(c.name) for \(a.address)")
                        .accessibilityAddTraits(hex.uppercased() == c.hex ? .isSelected : [])
                        .accessibilityIdentifier("account-colour-\(c.name.lowercased())")
                    }
                    Spacer()
                    Button("Sign in again") { signingAgain = a }.accessibilityIdentifier("account-sign-in-again")
                    Button("Remove account") { removing = a }.tint(Theme.conversation).accessibilityIdentifier("account-remove")
                }
                .controlSize(.small)
            }
        }
        .padding(.vertical, 2)
    }

    private func setColour(_ a: MailAccount, _ hex: String) {
        colours[a.id] = hex.uppercased() == a.colourHex.uppercased() ? nil : hex
    }
    private struct AddKind: Identifiable { let kind: AccountKind; var id: String { kind.rawValue } }
}

/// "Add iCloud Mail" / "Add Gmail" / "Sign in again": tries the sign-in for real.
struct AccountSheet: View {
    let kind: AccountKind
    let existing: MailAccount?
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var address = ""
    @State private var password = ""
    @State private var personName = ""
    @State private var busy = false
    @State private var problem: String?

    private var steps: [(words: String, link: URL?)] { SignInCheck.steps(kind) }
    /// Signed in already and the password field left empty: only the name is saved, no sign-in.
    private var onlyName: Bool { existing != nil && password.isEmpty }
    private var canSignIn: Bool { address.contains("@") && address.contains(".") && !busy && (!password.isEmpty || (onlyName && personName.trimmingCharacters(in: .whitespaces) != (existing?.personName ?? ""))) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(existing != nil ? "Sign in again" : (kind == .icloud ? "Add iCloud Mail" : "Add Gmail")).font(.title3.weight(.semibold)).foregroundStyle(Theme.list)
            TextField("Address", text: $address, prompt: Text(kind == .icloud ? "you@icloud.com" : "you@gmail.com"))
                .textFieldStyle(.roundedBorder).disabled(existing != nil).accessibilityIdentifier("sign-in-address")
            SecureField("App password", text: $password).textFieldStyle(.roundedBorder).accessibilityIdentifier("sign-in-password")
            VStack(alignment: .leading, spacing: 2) {
                TextField("Your name", text: $personName, prompt: Text("Anna Berg")).textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("sign-in-person-name")
                Text(existing != nil ? "Shown to people you write to. To change only the name, leave the password empty and press Save name." : "Shown to people you write to").font(.caption).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("How to get an app password").font(.callout.weight(.semibold))
                ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: "\(i + 1).circle.fill").foregroundStyle(Theme.keys)
                        if let url = s.link { Link(s.words, destination: url).font(.callout).accessibilityIdentifier("sign-in-link-\(i + 1)") }
                        else { Text(s.words).font(.callout) }
                    }
                }
            }
            Label(Keychain.deviceOnly ? "Your password is kept in this Mac's Keychain only (Settings › Security). Your iPhone and iPad ask for it themselves. Never in a file."
                  : "Your password is kept in your iCloud Keychain, encrypted so only your devices can read it, and your iPhone and iPad can use it. Never in a file.", systemImage: "lock.fill")
                .font(.caption).foregroundStyle(.secondary)
            if let problem { Text(problem).font(.callout).foregroundStyle(Theme.danger).accessibilityIdentifier("sign-in-problem") }
            HStack {
                if busy {
                    ProgressView().controlSize(.small)
                    Text("Checking with \(SignInCheck.service(kind))…").font(.callout).foregroundStyle(.secondary).accessibilityIdentifier("sign-in-busy")
                }
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("sign-in-cancel")
                Button(onlyName ? "Save name" : "Sign in") { Task { await signIn() } }
                    .buttonStyle(FilledButtonStyle(color: Theme.list)).keyboardShortcut(.defaultAction)
                    .disabled(!canSignIn).accessibilityIdentifier("sign-in-main")
            }
        }
        .padding(16).frame(width: 440)
        .onAppear { if let e = existing { address = e.address; personName = e.personName ?? "" } }
    }

    private func signIn() async {
        let addr = address.trimmingCharacters(in: .whitespaces)
        problem = nil
        if existing == nil, model.accounts.contains(where: { $0.address.lowercased() == addr.lowercased() }) && !model.isDemo {
            problem = "This address is already in the list."; return
        }
        busy = true; defer { busy = false }
        var account = existing ?? (kind == .icloud ? MailAccount.icloud(address: addr) : MailAccount.gmail(address: addr))
        let typedName = personName.trimmingCharacters(in: .whitespaces)
        account.personName = typedName.isEmpty ? nil : typedName
        if onlyName { model.saveName(of: account); dismiss(); return }
        let earlier = Keychain.password(accountID: account.id)
        guard Keychain.save(password: password, accountID: account.id) else { problem = "The password could not be kept in the Keychain."; return }
        do {
            // Always the real server, never the invented mail (0.1–0.2.2 asked the invented store while no account existed yet).
            let found = try await AppModel.realTransport(for: account).folders()
            guard !found.isEmpty else { throw SignInError.noFolders }
            password = ""
            model.addAccount(account)
            dismiss()
        } catch {
            if let earlier { _ = Keychain.save(password: earlier, accountID: account.id) } else { Keychain.delete(accountID: account.id) }
            problem = Self.plain(error, kind: kind)
        }
    }

    enum SignInError: LocalizedError { case noFolders
        var errorDescription: String? { "The server let you in, but showed no folders" } }

    static func plain(_ error: Error, kind: AccountKind) -> String { SignInCheck.plain(error, kind: kind) }   // 0.21: one clean sentence
}
