import SwiftUI
import MailCompanionCore

/// A row of small chips (one per address) and a text field; typed addresses become chips.
/// Comma, semicolon, Return or Tab ends one; Backspace on an empty field takes the last chip back.
struct AddressField: View {
    let title: String
    let id: String
    @Binding var people: [Person]
    @State private var typed = ""
    @FocusState private var focused: Bool

    private var invalid: [Person] { people.filter { !ComposeRules.isValid($0) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title).font(.callout).foregroundStyle(.secondary).frame(width: 96, alignment: .trailing)
                ChipFlow(spacing: 4) {
                    ForEach(Array(people.enumerated()), id: \.offset) { i, p in chip(p, at: i) }
                    TextField("", text: $typed)
                        .textFieldStyle(.plain).font(.body).frame(minWidth: 140)
                        .focused($focused)
                        .onSubmit { commit() }
                        .onChange(of: typed) { _, new in if new.contains(",") || new.contains(";") { commit() } }
                        .onChange(of: focused) { _, now in if !now { commit() } }
                        .onKeyPress(.tab) {
                            guard !typed.trimmingCharacters(in: .whitespaces).isEmpty else { return .ignored }
                            commit(); return .handled
                        }
                        .onKeyPress(.delete) { if typed.isEmpty, !people.isEmpty { people.removeLast(); return .handled }; return .ignored }
                        .accessibilityLabel(title)
                        .accessibilityIdentifier("compose-\(id)-field")
                }
                .padding(.vertical, 2)
            }
            ForEach(invalid, id: \.address) { p in
                Text("\(p.address) does not look like a mail address").font(.caption).foregroundStyle(Theme.danger)
                    .padding(.leading, 104).accessibilityIdentifier("compose-\(id)-invalid")
            }
        }
        .contentShape(Rectangle()).onTapGesture { focused = true }
    }

    private func chip(_ p: Person, at i: Int) -> some View {
        let ok = ComposeRules.isValid(p)
        return HStack(spacing: 3) {
            if !ok { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.danger).accessibilityHidden(true) }
            Text(p.name.isEmpty ? p.address : p.name).font(.callout).lineLimit(1)
            Button { if people.indices.contains(i) { people.remove(at: i) } } label: { Image(systemName: "xmark") .font(.caption2) }
                .buttonStyle(.plain).foregroundStyle(.secondary)
                .accessibilityLabel("Remove \(p.display)").help("Remove \(p.display)")
                .accessibilityIdentifier("compose-\(id)-remove-\(i)")
        }
        .padding(.horizontal, 6).padding(.vertical, 1)
        .background((ok ? Theme.list : Theme.danger).opacity(0.14), in: Capsule())
        .overlay(Capsule().stroke(ok ? Theme.list.opacity(0.4) : Theme.danger, lineWidth: ok ? 0.5 : 1))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("compose-\(id)-chip-\(i)")
    }

    private func commit() {
        let found = ComposeRules.parsePeople(typed)
        guard !found.isEmpty else { typed = ""; return }
        people += found.filter { n in !people.contains { $0.address.lowercased() == n.address.lowercased() } }
        typed = ""
    }
}

/// Lays small views out in rows, wrapping like words.
struct ChipFlow: Layout {
    var spacing: CGFloat = 4
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal.width ?? 400, subviews).size
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let a = arrange(bounds.width, subviews)
        for (i, f) in a.frames.enumerated() { subviews[i].place(at: CGPoint(x: bounds.minX + f.minX, y: bounds.minY + f.minY), proposal: ProposedViewSize(f.size)) }
    }
    private func arrange(_ width: CGFloat, _ subviews: Subviews) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = [], x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxW: CGFloat = 0
        for s in subviews {
            var size = s.sizeThatFits(.unspecified)
            size.width = min(size.width, width)
            if x > 0, x + size.width > width { x = 0; y += rowH + spacing; rowH = 0 }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing; rowH = max(rowH, size.height); maxW = max(maxW, x)
        }
        return (frames, CGSize(width: maxW, height: y + rowH))
    }
}
