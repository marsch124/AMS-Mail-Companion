import SwiftUI
import MailCompanionCore

/// Settings › Answers: short texts saved once, put into a mail from the Write window's "Answers" menu.
struct AnswersPane: View {
    @Environment(AppModel.self) private var model
    @State private var editing: StandardAnswer?
    @State private var isNew = false

    @State private var draft: [StandardAnswer] = []     // the page works on a copy; Save writes it
    @State private var seeded = false

    private var answers: [StandardAnswer] { draft }
    private var changed: Bool { draft != model.settings.standardAnswers }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Standard answers").font(.title3.weight(.semibold)).foregroundStyle(Theme.keys)
            Text("Texts you use again and again. In the Write window, Answers puts one into your mail.").font(.callout).foregroundStyle(.secondary)
            if answers.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No standard answers yet").font(.body).accessibilityIdentifier("answers-empty")
                    Button { draft = Self.examples } label: { Label("Add three examples", systemImage: "text.badge.plus") }
                        .buttonStyle(.bordered).tint(Theme.keys).accessibilityIdentifier("answers-add-examples")
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4)
                Spacer(minLength: 0)
            } else {
                List {
                    ForEach(answers) { a in row(a) }
                        .onMove { from, to in draft.move(fromOffsets: from, toOffset: to) }
                }
                .listStyle(.inset)
                .accessibilityIdentifier("answers-list")
                Label("Drag a line to change the order", systemImage: "hand.draw").font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Button { isNew = true; editing = StandardAnswer(title: "", text: "") } label: { Label("Add answer", systemImage: "plus") }
                    .buttonStyle(.bordered).tint(Theme.keys).accessibilityIdentifier("answers-add")
                Spacer()
                Button("Cancel") { draft = model.settings.standardAnswers }
                    .keyboardShortcut(.cancelAction).disabled(!changed).accessibilityIdentifier("answers-cancel")
                Button("Save") { model.settings.standardAnswers = draft }
                    .buttonStyle(.borderedProminent).tint(Theme.keys).keyboardShortcut(.defaultAction)
                    .disabled(!changed).accessibilityIdentifier("answers-save")
            }
        }
        .padding(12)
        .accessibilityElement(children: .contain).accessibilityIdentifier("settings-answers")
        .onAppear { if !seeded { draft = model.settings.standardAnswers; seeded = true } }   // coming back from another tab keeps unsaved changes
        .onChange(of: model.settings.standardAnswers) { old, new in if draft == old { draft = new } }
        .sheet(item: $editing) { a in
            AnswerSheet(answer: a) { saved in
                if let i = draft.firstIndex(where: { $0.id == saved.id }) { draft[i] = saved } else { draft.append(saved) }
            }
        }
    }

    private func row(_ a: StandardAnswer) -> some View {
        HStack(spacing: 8) {
            Button { isNew = false; editing = a } label: {
                VStack(alignment: .leading, spacing: 1) {
                    Text(a.title.isEmpty ? "Untitled" : a.title).font(.body.weight(.semibold))
                    Text(a.text.components(separatedBy: "\n").first ?? "").font(.callout).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityIdentifier("answer-row-\(a.id)")
            Button { draft.removeAll { $0.id == a.id } } label: { Label("Remove", systemImage: "minus.circle") }
                .buttonStyle(.borderless).font(.callout).tint(Theme.conversation).accessibilityIdentifier("answer-remove-\(a.id)")
        }
    }

    /// Invented, friendly English texts he can change.
    static let examples: [StandardAnswer] = [
        StandardAnswer(title: "Thank you — received", text: "Thank you, I have received your mail. I will have a look and get back to you if I have any questions.\n\nKind regards"),
        StandardAnswer(title: "I will come back to you", text: "Thank you for your message. I need a little time to think about this. I will come back to you by the end of the week.\n\nKind regards"),
        StandardAnswer(title: "Kind no", text: "Thank you so much for thinking of me. Unfortunately I cannot say yes this time, but I hope we can talk again soon.\n\nKind regards"),
    ]
}

/// Add or change one answer: Title and Text, Cancel and Save (Escape = Cancel).
struct AnswerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State var answer: StandardAnswer
    let save: (StandardAnswer) -> Void

    private var canSave: Bool { !answer.title.trimmingCharacters(in: .whitespaces).isEmpty && !answer.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Standard answer").font(.title3.weight(.semibold)).foregroundStyle(Theme.keys)
            TextField("Title", text: $answer.title, prompt: Text("Thank you — received")).textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("answer-title")
            Text("Text").font(.callout).foregroundStyle(.secondary)
            TextEditor(text: $answer.text).font(.body).frame(minHeight: 140)
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(.separator))
                .accessibilityLabel("Text of the answer").accessibilityIdentifier("answer-text")
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("answer-cancel")
                Button("Save") {
                    var a = answer; a.title = a.title.trimmingCharacters(in: .whitespaces)
                    save(a); dismiss()
                }
                .buttonStyle(.borderedProminent).tint(Theme.keys).keyboardShortcut(.defaultAction)
                .disabled(!canSave).accessibilityIdentifier("answer-save")
            }
        }
        .padding(16).frame(width: 440)
    }
}
