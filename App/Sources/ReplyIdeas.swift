import SwiftUI
import FoundationModels
import MailCompanionCore

/// 0.17: three one-line ways to answer the mail in front of you, written by Apple's on-device model.
/// Nothing leaves the Mac; the user picks one (it goes into the text like a standard answer) or ignores them.
@Generable(description: "Three short ways to answer a mail")
struct ReplyIdeaAnswer {
    @Guide(description: "Three different one-sentence replies, in the language of the mail: first agrees or says yes, second politely says no or cannot, third asks a question or asks for more time. No greeting, no signature.", .count(3)) var replies: [String]
}

@MainActor
enum ReplyIdeaWriter {
    static var isAvailable: Bool { SystemLanguageModel.default.isAvailable }
    private static let instructions = "You help a person answer a mail. You write very short, friendly, plain replies. Never invent facts, dates, prices or names that are not in the mail."

    /// nil on any trouble (not available, took longer than 20 seconds).
    static func ask(about mailText: String) async -> [String]? {
        guard isAvailable else { return nil }
        let session = LanguageModelSession(instructions: instructions)
        let prompt = "The mail:\n" + String(mailText.prefix(1500))
        let work = Task { () -> [String]? in
            guard let r = try? await session.respond(to: prompt, generating: ReplyIdeaAnswer.self) else { return nil }
            return r.content.replies.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        }
        let timer = Task { try? await Task.sleep(for: .seconds(20)); work.cancel() }
        let out = await work.value
        timer.cancel()
        return out
    }
}

extension AppModel {
    /// The new words of the mail this draft answers (quotes cut away), from the texts already on this device.
    func textAnswered(by draft: OutgoingMail) -> String? {
        guard let id = draft.inReplyTo else { return nil }
        let all = conversations.flatMap(\.messages)
        guard let m = all.first(where: { $0.messageID == id }),
              let body = bodies[m.id] ?? (try? store.body(for: m.id)) else { return nil }
        let fresh = QuoteFolder.split(body.text).fresh.trimmingCharacters(in: .whitespacesAndNewlines)
        return fresh.isEmpty ? nil : fresh
    }
}

/// The "Ideas" button in the Write window of a reply, with the three lines in a small popover.
struct ReplyIdeasButton: View {
    @Environment(AppModel.self) private var model
    let draft: OutgoingMail
    let pick: (String) -> Void
    @State private var open = false
    @State private var busy = false
    @State private var ideas: [String] = []
    @State private var failed = false

    private func start() {
        open = true
        guard ideas.isEmpty, !busy else { return }
        guard let text = model.textAnswered(by: draft) else { failed = true; return }
        busy = true; failed = false
        Task {
            let r = await ReplyIdeaWriter.ask(about: text)
            busy = false
            if let r, !r.isEmpty { ideas = r } else { failed = true }
        }
    }

    var body: some View {
        if draft.inReplyTo != nil, ReplyIdeaWriter.isAvailable {
            Button { start() } label: { Label("Ideas", systemImage: "sparkles") }
                .buttonStyle(.plain).font(.callout).foregroundStyle(Theme.search)
                .accessibilityIdentifier("compose-ideas")
                .popover(isPresented: $open) { popover }
        }
    }

    private var popover: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Reply ideas", systemImage: "sparkles").font(.headline).foregroundStyle(Theme.search)
            if busy { HStack { ProgressView().controlSize(.small); Text("Thinking…") } }
            if failed { Text("No ideas this time — the mail is not on this Mac yet, or the writing helper on this Mac was busy.").font(.caption).foregroundStyle(.secondary) }
            ForEach(ideas, id: \.self) { line in
                Button { pick(line); open = false } label: { Text(line).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading) }
                    .buttonStyle(.bordered).tint(Theme.search).accessibilityIdentifier("compose-idea")
            }
            Text("Written on this Mac by Apple's own model. Nothing is sent anywhere. Check it before you send.").font(.caption2).foregroundStyle(.secondary)
        }.padding(12).frame(width: 320)
    }
}
