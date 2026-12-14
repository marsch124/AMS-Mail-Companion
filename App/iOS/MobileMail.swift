import SwiftUI
import MailCompanionCore

/// One conversation: every mail with its new words; earlier quoted text folded away. Buttons at the bottom.
struct MobileMail: View {
    @Environment(AppModel.self) private var model
    var showsBar = true
    @State private var risky: RiskyLink?

    var body: some View {
        let _ = model.bodyStamp
        if let c = model.selectedConversation {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(c.newest?.subject ?? "").font(.title3.weight(.semibold)).accessibilityIdentifier("mail-subject")
                    SenderBanners(conversation: c)
                    ForEach(c.messages.reversed()) { m in MobileMessage(m: m, c: c) }
                }
                .padding(.horizontal, 14).padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationBarTitleDisplayMode(.inline)
            .environment(\.openURL, OpenURLAction { url in
                // 0.21: a mail link opens with the address (and subject) only.
                if url.scheme?.lowercased() == "mailto" { UIApplication.shared.open(LinkRules.safeToOpen(url)); return .handled }
                guard let w = LinkCheckRules.warning(text: nil, url: url) else { return .systemAction }
                risky = RiskyLink(url: url, reason: w.reason); return .handled
            })
            .alert("Check this link before you open it", isPresented: Binding(get: { risky != nil }, set: { if !$0 { risky = nil } }), presenting: risky) { r in
                Button("Don't open", role: .cancel) {}
                Button("Open anyway", role: .destructive) { UIApplication.shared.open(r.url) }
            } message: { r in Text(r.reason + "\n\nThis link goes to:\n" + r.url.absoluteString) }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 4) {
                    MobileUndoBar()
                    if showsBar { MobileActionBar() }
                }
            }
            .accessibilityIdentifier("mail")
        }
    }
}

struct MobileMessage: View {
    @Environment(AppModel.self) private var model
    let m: MailMessage
    let c: Conversation
    @State private var showQuoted = false
    var body: some View {
        let color = Theme.person(m.from, in: c)
        let text = model.bodies[m.id]?.text
        let parts = text.map(QuoteFolder.split)
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(m.from.display).font(.subheadline.weight(.semibold)).foregroundStyle(color)
                Spacer()
                Text(m.date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
            }
            if !m.to.isEmpty {
                Text("To " + m.to.map(\.display).joined(separator: ", ")).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            if let parts {
                Text(mobileReadable(parts.fresh)).font(.body).textSelection(.enabled)
                if let q = parts.quoted {
                    Button(showQuoted ? "Hide earlier text" : "Show earlier text") { showQuoted.toggle() }.font(.caption)
                    if showQuoted { Text(mobileReadable(q)).font(.callout).foregroundStyle(.secondary) }
                }
            } else {
                Text(m.preview.isEmpty ? "Loading…" : m.preview).foregroundStyle(.secondary)
            }
            if let files = model.bodies[m.id]?.attachments, !files.isEmpty { MobileFiles(m: m, files: files, tint: color) }
        }
        .padding(10)
        .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }
}

/// Reply (with Reply all and Forward), Archive, Move, Calendar, PARAGON — each a symbol with its word.
struct MobileActionBar: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        HStack(spacing: 0) {
            Menu {
                Button { model.perform(.reply) } label: { Label("Reply", systemImage: MailAction.reply.symbol) }
                Button { model.perform(.replyAll) } label: { Label("Reply all", systemImage: MailAction.replyAll.symbol) }
                Button { model.perform(.forward) } label: { Label("Forward", systemImage: MailAction.forward.symbol) }
            } label: { item("Reply", MailAction.reply.symbol, Theme.list) } primaryAction: { model.perform(.reply) }
                .accessibilityIdentifier("bar-reply")
            button("Archive", MailAction.putAway.symbol, Theme.folders, .putAway, "bar-archive")
            button("Move", MailAction.move.symbol, Theme.moveTint, .move, "bar-move")
            button("Calendar", MailAction.addToCalendar.symbol, .red, .addToCalendar, "bar-calendar")
            button("PARAGON", MailAction.paragonTask.symbol, Theme.keys, .paragonTask, "bar-paragon")
            Menu {     // 0.17
                ForEach([MailAction.snooze, .remindIfNoReply, .waitingList, .filesList], id: \.self) { a in
                    Button { model.perform(a) } label: { Label(a.title, systemImage: a.symbol) }.disabled(!model.canPerform(a))
                }
            } label: { item("More", "ellipsis.circle", Theme.search) }
                .accessibilityIdentifier("bar-more")
        }
        .padding(.vertical, 6).padding(.horizontal, 4)
        .background(.bar)
    }
    private func item(_ title: String, _ symbol: String, _ tint: Color) -> some View {
        VStack(spacing: 2) { Image(systemName: symbol).font(.title3); Text(title).font(.caption2) }
            .foregroundStyle(tint).frame(maxWidth: .infinity)
    }
    private func button(_ title: String, _ symbol: String, _ tint: Color, _ a: MailAction, _ id: String) -> some View {
        Button { model.perform(a) } label: { item(title, symbol, tint) }
            .disabled(!model.canPerform(a)).accessibilityIdentifier(id)
    }
}
