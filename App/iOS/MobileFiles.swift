import SwiftUI
import QuickLook
import MailCompanionCore

/// 0.11: a mail's files on the iPhone and iPad — one row each; a tap fetches that one file and opens it in Quick Look
/// (Share, Save to Files and Print are in Quick Look's own bar). A fetched file stays in the caches folder.
struct MobileFiles: View {
    @Environment(AppModel.self) private var model
    let m: MailMessage
    let files: [MailAttachment]
    let tint: Color
    @State private var loading: String?
    @State private var failed: Set<String> = []
    @State private var shown: URL?
    @State private var askOpen: MailAttachment?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(files) { a in
                Button { if RiskyFileRules.check(a.filename).risk == .danger { askOpen = a } else { open(a) } } label: {
                    HStack(spacing: 8) {
                        Image(systemName: AttachmentRules.symbol(for: a)).font(.title3).foregroundStyle(tint).frame(width: 26)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(a.filename.isEmpty ? "File" : a.filename).font(.subheadline).foregroundStyle(.primary).lineLimit(1).truncationMode(.middle)
                            Text(loading == a.id ? "Loading…" : AttachmentRules.sizeWords(a.size)).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 4)
                        if loading == a.id { ProgressView().controlSize(.small) }
                        else { Label("Open", systemImage: "eye").labelStyle(.titleAndIcon).font(.caption.weight(.semibold)).foregroundStyle(tint) }
                    }
                    .padding(.horizontal, 8).padding(.vertical, 6)
                    .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(loading != nil)
                .accessibilityIdentifier("file-row")
                .accessibilityLabel("Open \(a.filename)")
                FileRiskLine(finding: RiskyFileRules.check(a.filename))
                if failed.contains(a.id) {
                    Text("Could not get the file. Check the connection and tap again.").font(.caption).foregroundStyle(Theme.danger)
                        .accessibilityIdentifier("file-problem")
                }
            }
        }
        .quickLookPreview($shown)
        .confirmationDialog("Open anyway?", isPresented: Binding(get: { askOpen != nil }, set: { if !$0 { askOpen = nil } }), titleVisibility: .visible, presenting: askOpen) { a in
            Button("Open anyway", role: .destructive) { open(a); askOpen = nil }
            Button("Cancel", role: .cancel) { askOpen = nil }
        } message: { a in Text("\(a.filename) is a program file. Do not open it unless you expected it.") }
        .task {
            // Pictures: open the first file at once.
            if PictureSetup.name == "file-open", let a = files.first { open(a) }
        }
    }

    private func open(_ a: MailAttachment) {
        let url = Self.cacheURL(for: m, a)
        failed.remove(a.id)
        if FileManager.default.fileExists(atPath: url.path) { shown = url; return }
        guard let t = model.transport(for: m.accountID) else { failed.insert(a.id); return }
        loading = a.id
        Task {
            do {
                let data = try await t.attachmentData(a, of: m)
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: url, options: .atomic)
                loading = nil; shown = url
            } catch {
                loading = nil; failed.insert(a.id)
                model.tellProblem("Could not open \(a.filename).", error, service: model.account(m.accountID)?.name)
            }
        }
    }

    static func cacheURL(for m: MailMessage, _ a: MailAttachment) -> URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return caches.appendingPathComponent(AttachmentRules.cachePath(messageID: m.id, attachment: a))
    }
}
