import SwiftUI
import MailCompanionCore

/// 0.13 (Apple Mail look): the round sender picture — initials in the sender's colour.
struct SenderCircle: View {
    let person: Person
    var size: CGFloat = 30
    private var initials: String {
        let words = person.display.split(whereSeparator: { $0 == " " || $0 == "." || $0 == "@" }).filter { $0.first?.isLetter == true }
        let letters = words.prefix(2).compactMap { $0.first.map { String($0).uppercased() } }
        return letters.isEmpty ? "?" : letters.joined()
    }
    /// The same address always gets the same colour.
    private var colour: Color {
        let sum = person.address.lowercased().unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
        return Theme.people[sum % Theme.people.count]
    }
    @Environment(AppModel.self) private var model
    var body: some View {
        Group {
            if let own = SenderPictures.shared.image(for: person.address) {
                Image(nsImage: own).resizable().scaledToFill().frame(width: size, height: size).clipShape(Circle())
            } else if model.settings.contactPhotos, let img = ContactPhotos.shared.photo(for: person.address) {
                Image(nsImage: img).resizable().scaledToFill().frame(width: size, height: size).clipShape(Circle())
            } else {
                Text(initials).font(.system(size: max(11, size * 0.38), weight: .semibold)).foregroundStyle(.white)
                    .frame(width: size, height: size).background(Circle().fill(colour))
            }
        }
        .help("Right-click or drop a picture file here to choose your own picture for \(person.display)")
        .contextMenu {
            Button("Choose own picture…") { SenderPictures.shared.choose(for: person) }
            if SenderPictures.shared.has(person.address) {
                Button("Back to the automatic picture") { SenderPictures.shared.remove(person.address) }
            }
        }
        .dropDestination(for: URL.self) { urls, _ in SenderPictures.shared.drop(urls, for: person) }
        .accessibilityLabel("Picture of \(person.display)")
        .accessibilityIdentifier("sender-picture")
    }
}

/// 0.13: the row of icons over the mail, like Apple Mail's toolbar. Each shows its word and key when the pointer rests on it.
struct TopBar: View {
    @Environment(AppModel.self) private var model
    static let actions: [MailAction] = [.reply, .replyAll, .forward, .putAway, .move, .trash, .star]
    var body: some View {
        HStack(spacing: 2) {
            ForEach(Self.actions) { a in
                Button { model.perform(a) } label: {
                    Image(systemName: a == .star && model.selectedConversation?.messages.contains(where: \.isStarred) == true ? "star.fill" : a.symbol)
                        .frame(width: 24, height: 20)
                }
                .buttonStyle(.borderless).foregroundStyle(model.canPerform(a) ? Theme.conversation : Color.secondary.opacity(0.5))
                .disabled(!model.canPerform(a))
                .help(a.title + (model.settings.key(for: a).map { "  (\($0.label))" } ?? ""))
                .accessibilityLabel(a.title)
                .accessibilityIdentifier("top-\(a.rawValue)")
                if a == .forward || a == .move { Divider().frame(height: 14).padding(.horizontal, 2) }
            }
        }
        .padding(.horizontal, 6).padding(.vertical, 3)
        .background(Capsule().fill(Color.secondary.opacity(0.12)))
    }
}

/// 0.13: one mail as its sender designed it. JavaScript off; every remote load blocked until the conversation may load pictures.
struct DesignedMailBody: View {
    let html: String
    let blockRemote: Bool
    var dark: Bool = false
    let onLink: (URL) -> Void
    @State private var height: CGFloat = 60

    private var page: String {
        "<meta name=\"viewport\" content=\"width=device-width\"><style>\(dark ? ":root{color-scheme:dark} html{background:#1c1c1e}" : ":root{color-scheme:light}") html{overflow-y:hidden} body{margin:8px;font-family:-apple-system,Helvetica,sans-serif;font-size:14px;color:\(dark ? "#e8e8ed" : "#111");word-wrap:break-word} img{max-width:100%;height:auto} table{max-width:100%}</style>" + html
    }
    var body: some View {
        MailWebView(html: page, blockRemote: blockRemote, dark: dark, onHeight: { height = min(max($0, 40), 20000) }, onLink: onLink)
            .id(blockRemote)
            .frame(height: height)
            .background(dark ? Color(white: 0.11) : Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .accessibilityIdentifier("designed-mail")
    }
}


/// 0.15.1: the pictures switch beside the icon bar. Pink = pictures from the internet are hidden; green = shown. Press to swap.
struct PicturesButton: View {
    @Environment(AppModel.self) private var model
    let conversationID: String
    private static let pink = Color(red: 0.91, green: 0.30, blue: 0.52)
    private static let green = Color(red: 0.16, green: 0.62, blue: 0.34)
    var body: some View {
        let shown = model.picturesAllowed.contains(conversationID)
        let colour = shown ? Self.green : Self.pink
        Button {
            if shown { model.picturesAllowed.remove(conversationID) } else { model.picturesAllowed.insert(conversationID) }
        } label: {
            // 0.21: a word beside the sign, so it reads without resting the pointer on it.
            HStack(spacing: 3) { Image(systemName: shown ? "photo.fill" : "photo.badge.exclamationmark"); Text("Pictures").font(.caption).fixedSize() }
                .frame(height: 20)
        }
        .buttonStyle(.borderless).foregroundStyle(colour)
        .padding(.horizontal, 6).padding(.vertical, 3)
        .background(Capsule().fill(colour.opacity(0.16)))
        .focusEffectDisabled()
        .help(shown ? "Pictures shown — click to hide them" : "Pictures from the internet are hidden — click to show them")
        .accessibilityLabel(shown ? "Pictures shown" : "Pictures hidden")
        .accessibilityIdentifier("pictures-button")
    }
}

/// 0.18.2: the page switch beside the pictures icon. Sun = the mail sits on a light page (the start); moon = on a dark page. Press to swap.
/// 0.21: one calm grey-indigo for both (orange means "check this" only), with the words "Light page" / "Dark page".
struct DarkMailButton: View {
    @Environment(AppModel.self) private var model
    let conversationID: String
    var body: some View {
        let dark = model.darkMail.contains(conversationID)
        let colour = Color.indigo.mix(with: .gray, by: 0.45)
        Button {
            if dark { model.darkMail.remove(conversationID) } else { model.darkMail.insert(conversationID) }
        } label: {
            HStack(spacing: 3) { Image(systemName: dark ? "moon.fill" : "sun.max.fill"); Text(dark ? "Dark page" : "Light page").font(.caption).fixedSize() }
                .frame(height: 20)
        }
        .buttonStyle(.borderless).foregroundStyle(colour)
        .padding(.horizontal, 6).padding(.vertical, 3)
        .background(Capsule().fill(colour.opacity(0.16)))
        .focusEffectDisabled()
        .help(dark ? "Mail shown on a dark page — click for a light page" : "Mail shown on a light page — click for a dark page")
        .accessibilityLabel(dark ? "Dark page" : "Light page")
        .accessibilityIdentifier("dark-mail-button")
    }
}
