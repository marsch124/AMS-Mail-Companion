import SwiftUI
import AppKit
import UniformTypeIdentifiers
import MailCompanionCore

/// One Write window. Blue (the main button and the marks), a clear From line first.
struct ComposeView: View {
    @Environment(AppModel.self) private var model
    let draftID: String
    @State private var opened: OutgoingMail?          // how the draft looked at the start: "has text" means changed from this
    @State private var showCopies = false
    @State private var showBlocking = false
    @State private var warnedOnce = false
    @State private var askDiscard = false
    @State private var dropping = false
    @State private var closer = WindowCloser()
    @State private var selection: TextSelection?
    @Environment(\.openSettings) private var openSettings

    private var mail: Binding<OutgoingMail> {
        Binding(get: { model.draft(id: draftID) ?? opened ?? OutgoingMail(accountID: "") },
                set: { model.update(draft: $0) })
    }
    private var current: OutgoingMail { mail.wrappedValue }
    private var problems: MailProblems { ComposeRules.problems(current) }
    private var hasText: Bool {
        guard let o = opened else { return false }
        var a = current, b = o; a.id = ""; b.id = ""
        return a != b
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            fromLine
            AddressField(title: "To", id: "to", people: mail.to)
            if showCopies || !current.cc.isEmpty || !current.bcc.isEmpty {
                AddressField(title: "Also send to", id: "cc", people: mail.cc)
                AddressField(title: "Secret copy to", id: "bcc", people: mail.bcc)
            } else {
                HStack { Spacer().frame(width: 104)
                    Button { showCopies = true } label: { Label("Add copy lines", systemImage: "plus") }
                        .buttonStyle(.borderless).font(.callout).foregroundStyle(Theme.list)
                        .accessibilityIdentifier("compose-add-copy-lines")
                }
            }
            HStack(spacing: 8) {
                Text("Subject").font(.callout).foregroundStyle(.secondary).frame(width: 96, alignment: .trailing)
                TextField("", text: mail.subject).textFieldStyle(.plain).font(.body)
                    .accessibilityLabel("Subject").accessibilityIdentifier("compose-subject")
            }
            Divider()
            TextEditor(text: mail.text, selection: $selection).font(.body).scrollContentBackground(.hidden)
                .frame(minHeight: 160, maxHeight: .infinity)
                .accessibilityLabel("Text of the mail").accessibilityIdentifier("compose-text")
            toolsRow
            attachments
            Divider()
            bottom
        }
        .padding(8)
        .frame(minWidth: 520, minHeight: 440)
        .overlay { if dropping { RoundedRectangle(cornerRadius: 8).stroke(Theme.list, style: StrokeStyle(lineWidth: 2, dash: [6])).padding(2).allowsHitTesting(false) } }
        .dropDestination(for: URL.self) { urls, _ in add(urls); return true } isTargeted: { dropping = $0 }
        .navigationTitle(current.subject.trimmingCharacters(in: .whitespaces).isEmpty ? "New mail" : current.subject)
        .background(WindowFinder { w in closer.attach(to: w) })
        .onAppear {
            opened = model.draft(id: draftID)
            closer.shouldClose = { [weak closer] in askBeforeClosing(closer) }
        }
        .onChange(of: model.draft(id: draftID) == nil) { _, gone in if gone { closer.close() } }
        .onChange(of: current) { _, _ in warnedOnce = false }
        .confirmationDialog("Discard this mail?", isPresented: $askDiscard) {
            Button("Discard", role: .destructive) { model.discard(draftID: draftID); closer.close() }
            Button("Cancel", role: .cancel) {}
        }
        .background { // Escape asks to close, like the close button
            Button("") { closer.window?.performClose(nil) }.keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true)
        }
    }

    // MARK: From

    private var fromLine: some View {
        HStack(spacing: 8) {
            Text("From").font(.callout).foregroundStyle(.secondary).frame(width: 96, alignment: .trailing)
            if model.accounts.count >= 2 {
                Menu {
                    ForEach(model.accounts) { a in
                        Button { var m = current; m.accountID = a.id; model.update(draft: m) } label: {
                            Label("\(a.name) — \(a.address)", systemImage: a.id == current.accountID ? "checkmark.circle.fill" : "circle.fill")
                        }
                        .accessibilityIdentifier("compose-from-\(a.id)")
                    }
                } label: { fromLabel }
                .menuStyle(.borderlessButton).fixedSize()
                .accessibilityLabel("From").accessibilityIdentifier("compose-from")
            } else { fromLabel }
            Spacer()
        }
    }
    @ViewBuilder private var fromLabel: some View {
        if let a = model.account(current.accountID) {
            HStack(spacing: 5) {
                Circle().fill(Color(hex: a.colourHex)).frame(width: 9, height: 9).accessibilityHidden(true)
                Text(a.name).font(.body.weight(.semibold))
                Text(ComposeRules.fromLine(a)).font(.body).foregroundStyle(.secondary).accessibilityIdentifier("compose-from-line")
            }
        } else { Text("No account").font(.body).foregroundStyle(.red) }
    }

    // MARK: Standard answers

    private var toolsRow: some View {
        HStack(spacing: 10) {
            answersMenu
            ReplyIdeasButton(draft: current) { line in insertText(line) }
            Text("Help with English: select text, right-click, Writing Tools").font(.caption).foregroundStyle(.secondary)
                .accessibilityIdentifier("compose-writing-tools-hint")
            Spacer()
        }
    }

    private var answersMenu: some View {
        Menu {
            let answers = model.settings.standardAnswers
            if answers.isEmpty {
                Text("No standard answers yet — add them in Settings › Answers")
            } else {
                ForEach(answers) { a in
                    Button(a.title.isEmpty ? "Untitled" : a.title) { insert(a) }.accessibilityIdentifier("compose-answer-\(a.id)")
                }
            }
            Divider()
            Button("Edit answers…") { model.settingsTab = "answers"; openSettings() }.accessibilityIdentifier("compose-answers-edit")
        } label: { Label("Answers", systemImage: "text.bubble") }
        .menuStyle(.borderlessButton).fixedSize().font(.callout).foregroundStyle(Theme.keys)
        .accessibilityIdentifier("compose-answers")
    }

    /// At the cursor when the text has one; else at the top of the new words, above the quoted mail.
    private func insertText(_ text: String) { insert(StandardAnswer(title: "", text: text)) }

    private func insert(_ a: StandardAnswer) {
        var offset: Int?
        if let sel = selection, case .selection(let r) = sel.indices, r.upperBound <= current.text.endIndex {
            offset = current.text.distance(from: current.text.startIndex, to: r.upperBound)
        }
        var m = current
        m.text = ComposeRules.insertAnswer(a.text, into: m.text, atOffset: offset)
        selection = nil
        model.update(draft: m)
    }

    // MARK: Attachments

    private var attachments: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(Array(model.forwardNotes(for: draftID).enumerated()), id: \.offset) { _, note in
                Label(note, systemImage: "info.circle").font(.caption).foregroundStyle(.secondary)
                    .accessibilityIdentifier("compose-forward-note")
            }
            ForEach(Array(current.attachmentPaths.enumerated()), id: \.offset) { i, path in
                HStack(spacing: 6) {
                    Image(systemName: "paperclip").foregroundStyle(Theme.list).accessibilityHidden(true)
                    Text(URL(fileURLWithPath: path).lastPathComponent).font(.callout).lineLimit(1)
                    Text(size(of: path)).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button { var m = current; if m.attachmentPaths.indices.contains(i) { m.attachmentPaths.remove(at: i) }; model.update(draft: m) } label: {
                        Label("Remove", systemImage: "xmark.circle")
                    }.buttonStyle(.borderless).font(.callout).accessibilityIdentifier("compose-attachment-remove-\(i)")
                }
                .accessibilityElement(children: .contain).accessibilityIdentifier("compose-attachment-\(i)")
            }
            Button { chooseFiles() } label: { Label("Add file…", systemImage: "paperclip") }
                .buttonStyle(.borderless).font(.callout).foregroundStyle(Theme.list)
                .accessibilityIdentifier("compose-add-file")
        }
    }
    private func size(of path: String) -> String {
        let n = (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? Int) ?? 0
        return ByteCountFormatter.string(fromByteCount: Int64(n), countStyle: .file)
    }
    private func chooseFiles() {
        let p = NSOpenPanel(); p.allowsMultipleSelection = true; p.canChooseDirectories = false; p.prompt = "Add"
        if p.runModal() == .OK { add(p.urls) }
    }
    private func add(_ urls: [URL]) {
        var m = current
        for u in urls where u.isFileURL && !m.attachmentPaths.contains(u.path) { m.attachmentPaths.append(u.path) }
        model.update(draft: m)
    }

    // MARK: Bottom

    private var bottom: some View {
        VStack(alignment: .leading, spacing: 4) {
            if showBlocking { ForEach(problems.blocking, id: \.self) { Text($0).font(.callout).foregroundStyle(.red).accessibilityIdentifier("compose-blocking") } }
            if !problems.warnings.isEmpty {
                ForEach(problems.warnings, id: \.self) { Label($0, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(Theme.search).accessibilityIdentifier("compose-warning") }
            }
            if model.settings.safeMode { Text("Safe mode is on — nothing is sent").font(.callout).foregroundStyle(.secondary).accessibilityIdentifier("compose-safe-mode") }
            HStack {
                Button("Discard", role: .destructive) { if hasText { askDiscard = true } else { model.discard(draftID: draftID); closer.close() } }
                    .accessibilityIdentifier("compose-discard")
                Button("Save as draft and close") { model.saveAsDraft(draftID: draftID); closer.close() }
                    .accessibilityIdentifier("compose-save-draft")
                Spacer()
                Menu {
                    ForEach(WhenRules.snoozeChoices(now: Date()), id: \.id) { c in
                        Button("\(c.title) · \(WhenRules.words(c.date, now: Date()))") { laterPressed(c.date) }
                    }
                } label: { Label("Send later", systemImage: "clock") }
                    .menuStyle(.borderlessButton).fixedSize().font(.callout).foregroundStyle(Theme.list)
                    .disabled(model.settings.safeMode).accessibilityIdentifier("compose-send-later")
                Button { sendPressed() } label: {
                    HStack(spacing: 6) { Text(warnedOnce ? "Send anyway" : "Send"); Text("⌘↩").font(.caption.monospaced()).opacity(0.85) }
                }
                .buttonStyle(.borderedProminent).tint(Theme.list)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(model.settings.safeMode)
                .accessibilityIdentifier("compose-send")
            }
        }
    }

    private func laterPressed(_ date: Date) {
        showBlocking = true
        let p = problems
        guard p.blocking.isEmpty else { return }
        if !p.warnings.isEmpty && !warnedOnce { warnedOnce = true; return }
        if model.sendLater(draftID: draftID, at: date) { closer.close() }
    }

    private func sendPressed() {
        showBlocking = true
        let p = problems
        guard p.blocking.isEmpty else { return }
        if !p.warnings.isEmpty && !warnedOnce { warnedOnce = true; return }
        model.send(draftID: draftID, ignoreWarnings: true)
    }

    /// The close button and Escape: an untouched window just closes; one with text asks.
    private func askBeforeClosing(_ closer: WindowCloser?) -> Bool {
        guard model.draft(id: draftID) != nil else { return true }
        guard hasText else { model.discard(draftID: draftID); return true }
        let alert = NSAlert()
        alert.messageText = "Close this mail?"
        alert.informativeText = "You can keep it as a draft or throw it away."
        alert.addButton(withTitle: "Save as draft and close"); alert.addButton(withTitle: "Discard"); alert.addButton(withTitle: "Keep writing")
        guard let w = closer?.window else { return false }
        alert.beginSheetModal(for: w) { r in
            switch r {
            case .alertFirstButtonReturn: model.saveAsDraft(draftID: draftID); closer?.close()
            case .alertSecondButtonReturn: model.discard(draftID: draftID); closer?.close()
            default: break
            }
        }
        return false
    }
}

/// Finds the window a view sits in, and lets the view decide whether it may close.
@MainActor
final class WindowCloser: NSObject, NSWindowDelegate {
    weak var window: NSWindow?
    var shouldClose: () -> Bool = { true }
    private var allowed = false
    private weak var original: NSWindowDelegate?

    func attach(to w: NSWindow) {
        guard window !== w else { return }
        window = w
        if w.delegate !== self { original = w.delegate; w.delegate = self }
    }
    func close() { allowed = true; window?.close() }
    func windowShouldClose(_ sender: NSWindow) -> Bool { allowed || shouldClose() }
    override func responds(to s: Selector!) -> Bool { super.responds(to: s) || (original?.responds(to: s) ?? false) }
    override func forwardingTarget(for s: Selector!) -> Any? { original?.responds(to: s) == true ? original : super.forwardingTarget(for: s) }
}

private struct WindowFinder: NSViewRepresentable {
    let found: (NSWindow) -> Void
    func makeNSView(context: Context) -> NSView { let v = NSView(); DispatchQueue.main.async { if let w = v.window { found(w) } }; return v }
    func updateNSView(_ v: NSView, context: Context) { DispatchQueue.main.async { if let w = v.window { found(w) } } }
}
