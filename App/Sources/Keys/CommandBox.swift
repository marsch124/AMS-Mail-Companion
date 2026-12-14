import SwiftUI
import MailCompanionCore

/// Command-K: type letters, pick what to do. Green.
struct CommandBox: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var highlight = 0
    @FocusState private var focused: Bool

    private var matches: [MailAction] { KeyRules.filter(query) }
    private var chosen: MailAction? { matches.indices.contains(highlight) ? matches[highlight] : nil }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "command").foregroundStyle(Theme.keys)
                TextField("Type what you want to do", text: $query)
                    .textFieldStyle(.plain).font(.body).focused($focused)
                    .onSubmit(run)
                    .onKeyPress(.downArrow) { move(1); return .handled }
                    .onKeyPress(.upArrow) { move(-1); return .handled }
                    .accessibilityIdentifier("command-box-field")
            }
            .padding(6).background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(matches.enumerated()), id: \.element) { i, a in
                            row(a, selected: i == highlight).id(a)
                                .onTapGesture { highlight = i; run() }
                        }
                        if matches.isEmpty { Text("Nothing matches. Try another word.").foregroundStyle(.secondary).padding(8) }
                    }
                }
                .onChange(of: highlight) { _, i in if matches.indices.contains(i) { proxy.scrollTo(matches[i]) } }
            }
            HStack {
                Button("Cancel") { model.sheet = nil }.keyboardShortcut(.cancelAction).accessibilityIdentifier("command-box-cancel")
                Spacer()
                Button { run() } label: { Text(chosen.map { "Do: \($0.title)" } ?? "Do") }
                    .buttonStyle(FilledButtonStyle(color: Theme.keys))
                    .disabled(chosen.map { !model.canPerform($0) } ?? true)
                    .accessibilityIdentifier("command-box-do")
            }
        }
        .padding(10).frame(width: 420, height: 380)
        .onAppear { focused = true }
        .onChange(of: query) { _, _ in highlight = 0 }
        .accessibilityIdentifier("command-box")
    }

    private func row(_ a: MailAction, selected: Bool) -> some View {
        let ok = model.canPerform(a)
        return HStack(spacing: 6) {
            Image(systemName: a.symbol).frame(width: 20).foregroundStyle(ok ? Theme.keys : .secondary)
            Text(a.title).font(.body).foregroundStyle(ok ? .primary : .secondary)
            if !ok, let why = model.reasonCannot(a) { Text(why).font(.caption).foregroundStyle(.secondary).lineLimit(1) }   // 0.21 (U-M20)
            Spacer()
            KeyBox(action: a)
        }
        .padding(.horizontal, 6).padding(.vertical, 3)
        .background(selected ? Theme.keys.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 5))
        .contentShape(Rectangle())
        .help(model.reasonCannot(a) ?? a.title)
        .accessibilityIdentifier("command-row-\(a.rawValue)")
    }

    private func move(_ by: Int) { highlight = min(max(highlight + by, 0), max(matches.count - 1, 0)) }

    /// Closes the box first, then does the action (Move opens its own box).
    private func run() {
        guard let a = chosen, model.canPerform(a) else { return }
        model.sheet = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { model.perform(a) }
    }
}
