import SwiftUI
import MailCompanionCore

/// The small list under the menu bar envelope: the newest Inbox mails, grouped by sender (0.6).
struct MenuBarPanel: View {
    @Environment(AppModel.self) private var model
    var close: () -> Void = {}
    @State private var foldedByHand: Set<String> = []     // senders with new mail the user folded
    @State private var openedByHand: Set<String> = []     // senders without new mail the user opened
    @State private var hovered: String?
    @State private var listHeight: CGFloat = 200           // measured: the list is as tall as its mails, up to 520

    var body: some View {
        if AppLock.shared.covers(enabled: model.settings.appLock) { locked } else { list }
    }

    /// 0.21: while the app is locked the list shows nothing of the mail — no sender, subject or preview, no Read or Archive.
    private var locked: some View {
        VStack(spacing: 8) {
            Label("Locked", systemImage: "lock.fill").font(.headline).foregroundStyle(Theme.conversation)
                .accessibilityIdentifier("menubar-locked")
            Button { close(); model.showMainWindow() } label: { Label("Open the app", systemImage: "macwindow") }
                .buttonStyle(.borderedProminent).tint(Theme.conversation).controlSize(.small).accessibilityIdentifier("menubar-open-locked")
        }
        .padding(10).frame(width: 240)
    }

    private var list: some View {
        let groups = model.menuGroups
        return VStack(alignment: .leading, spacing: 4) {
            header
            if let p = model.syncProblem {
                Label(p, systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(.orange)
                    .lineLimit(3).accessibilityIdentifier("menubar-problem")
            }
            if let n = model.notice, n.stays, !n.fromCheck { Label(n.text, systemImage: n.symbol).font(.caption).foregroundStyle(n.colour).lineLimit(2).accessibilityIdentifier("menubar-notice") }   // 0.21 (U-L16)
            if !CloudQuestion.shared.lines.isEmpty {
                // 0.21 review (L2): the question is asked in the main window; with only the menu bar in use it would wait unseen.
                Button { close(); model.showMainWindow() } label: {
                    Label(CloudQuestion.shared.title + "? Open the app to answer.", systemImage: "questionmark.circle.fill")
                        .font(.caption).multilineTextAlignment(.leading).lineLimit(3)
                }
                .buttonStyle(.plain).foregroundStyle(.orange).accessibilityIdentifier("menubar-cloud-question")
            }
            if groups.isEmpty {
                Text("No mail in your Inboxes").font(.callout).foregroundStyle(.secondary).padding(.vertical, 6)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) { ForEach(groups) { group($0) } }
                        .background(GeometryReader { g in Color.clear.preference(key: ListHeight.self, value: g.size.height) })
                }
                .onPreferenceChange(ListHeight.self) { listHeight = $0 }
                .frame(height: min(max(listHeight, 20), 520))
                .accessibilityIdentifier("menubar-list")
            }
            if let u = model.undoStep {
                HStack(spacing: 6) {
                    Text(u.words).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    Spacer()
                    Button { model.undo() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                        .controlSize(.small).accessibilityIdentifier("menubar-undo")
                }
            }
            Divider()
            footer
        }
        .padding(6)
        .frame(width: 400)
        .tint(Theme.list)
    }

    private var header: some View {
        HStack(spacing: 6) {
            Text("Mail").font(.headline).foregroundStyle(Theme.list)
            if model.menuUnread > 0 {
                Text("\(model.menuUnread) not read").font(.caption).foregroundStyle(Theme.list)
                    .padding(.horizontal, 5).background(Theme.list.opacity(0.15), in: Capsule())
                    .accessibilityIdentifier("menubar-new-count")
            }
            Spacer()
            Text(model.isSyncing ? "Checking…" : model.checkFinished.map { "Checked " + MenuBarRules.when($0, now: Date()) } ?? "Not checked yet")
                .font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("menubar-checked")
        }
    }

    private var footer: some View {
        EqualWidthRow(spacing: 6) {   // 0.21: one width side by side; the main button full colour
            Button { model.perform(.checkNow) } label: { Label("Check for mail now", systemImage: "arrow.clockwise").fillsSlot() }
                .controlSize(.small).disabled(model.isSyncing).accessibilityIdentifier("menubar-check")
            Button { close(); model.showSettingsWindow() } label: { Label("Settings", systemImage: "gearshape").fillsSlot() }
                .controlSize(.small).accessibilityIdentifier("menubar-settings")
            Button { close(); model.showMainWindow() } label: { Label("Open Mail Companion", systemImage: "macwindow").fillsSlot() }
                .buttonStyle(FilledButtonStyle(color: Theme.list)).controlSize(.small).accessibilityIdentifier("menubar-open")
        }
    }

    private func isOpen(_ g: MenuBarRules.SenderGroup) -> Bool {
        g.unread > 0 ? !foldedByHand.contains(g.id) : openedByHand.contains(g.id)
    }

    private func toggle(_ g: MenuBarRules.SenderGroup) {
        if g.unread > 0 { if foldedByHand.remove(g.id) == nil { foldedByHand.insert(g.id) } }
        else { if openedByHand.remove(g.id) == nil { openedByHand.insert(g.id) } }
    }

    private func group(_ g: MenuBarRules.SenderGroup) -> some View {
        let open = isOpen(g)
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: open ? "chevron.down" : "chevron.right").font(.caption2).foregroundStyle(.secondary).frame(width: 10)
                Text(g.person.display).font(.callout).foregroundStyle(g.unread > 0 ? .primary : .secondary).lineLimit(1)
                if g.unread > 0 { Text("\(g.unread) not read").font(.caption2).foregroundStyle(Theme.list) }
                else { Text("\(g.messages.count) mail\(g.messages.count == 1 ? "" : "s")").font(.caption2).foregroundStyle(.secondary) }
                Spacer()
                if hovered == "g:" + g.id && g.unread > 0 {
                    Button { model.menuMarkRead(g.messages) } label: { Label("Read all", systemImage: "envelope.open") }
                        .controlSize(.mini).accessibilityIdentifier("menubar-read-all")
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { toggle(g) }
            .onHover { hovered = $0 ? "g:" + g.id : (hovered == "g:" + g.id ? nil : hovered) }
            .accessibilityIdentifier("menubar-sender")
            if open { ForEach(g.messages) { row($0) } }
        }
        .padding(4)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 5))
    }

    private func row(_ m: MailMessage) -> some View {
        HStack(alignment: .top, spacing: 5) {
            Group { if m.isRead { Color.clear.frame(width: 7, height: 7) } else { UnreadDot(size: 7) } }.padding(.top, 5)   // 0.21: the dot = not read only
                .help(model.account(m.accountID)?.name ?? "")
            VStack(alignment: .leading, spacing: 0) {
                Text(m.subject.isEmpty ? "(no subject)" : m.subject).font(.callout).lineLimit(1)
                    .foregroundStyle(m.isRead ? .secondary : .primary)
                if !m.preview.isEmpty { Text(m.preview).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
            }
            Spacer(minLength: 4)
            if hovered == m.id {
                if !m.isRead {
                    Button { model.menuMarkRead([m]) } label: { Label("Read", systemImage: "envelope.open") }
                        .controlSize(.mini).accessibilityIdentifier("menubar-read")
                }
                Button { model.menuPutAway(m) } label: { Label("Archive", systemImage: "archivebox") }
                    .controlSize(.mini).accessibilityIdentifier("menubar-put-away")
            } else {
                Text(MenuBarRules.when(m.date, now: Date())).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.leading, 14)
        .contentShape(Rectangle())
        .onHover { hovered = $0 ? m.id : (hovered == m.id ? nil : hovered) }
        .onTapGesture { close(); model.show(message: m) }
        .help("Click to open this mail in the window")
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(m.isRead ? "" : "Not read. ")\(m.from.display): \(m.subject.isEmpty ? "no subject" : m.subject)")
        .accessibilityAction { close(); model.show(message: m) }
        .accessibilityAction(named: "Archive") { model.menuPutAway(m) }
        .accessibilityAction(named: "Mark read") { model.menuMarkRead([m]) }
        .accessibilityIdentifier("menubar-mail")
    }

    private func accountColour(_ m: MailMessage) -> Color {
        model.account(m.accountID).map { Color(hex: $0.colourHex) } ?? .secondary
    }
}

private struct ListHeight: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}
