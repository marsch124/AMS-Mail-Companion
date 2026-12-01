import Foundation

// Add to calendar (0.7): a mail read into an event — its time (with the time zone people write after it) and its
// video call link. The reading rules are AMS Calendar Menu's (its 0.6 "drop a mail on the calendar"), copied here
// so both apps read a mail the same way. Change them in both apps together.

// MARK: - The event, as the "Add to calendar" page holds it

public struct CalendarDraft: Equatable, Sendable {
    public var title: String
    public var start: Date
    public var end: Date
    public var calendarID: String
    public var place: String
    public var notes: String
    public init(title: String, start: Date, end: Date, calendarID: String = "", place: String = "", notes: String = "") {
        self.title = title; self.start = start; self.end = end; self.calendarID = calendarID; self.place = place; self.notes = notes
    }
    /// Why it cannot be saved; nil when it can.
    public var problem: String? {
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Give the event a name." }
        return end <= start ? "It ends before it starts." : nil
    }
    /// Moving the start moves the end along, so the event keeps its length.
    public mutating func moveStart(to newStart: Date) {
        let length = end.timeIntervalSince(start); start = newStart; end = newStart.addingTimeInterval(length)
    }
}

/// What was read out of the mail.
public struct CalendarProposal: Equatable, Sendable {
    public var draft: CalendarDraft
    /// The video call link found, if any (also one hidden behind a mailing service's counting link).
    public var join: JoinLink?
    /// True when a time was found in the mail; false = the start is only a guess (the next full hour) and must be checked.
    public var timeFound: Bool
    /// What the time was read from, for the page: "1pm ET" or "in 1 hour".
    public var readFrom: String?
}

// MARK: - Joining a video call

/// A video call an event carries: where a click on "Join" goes.
public struct JoinLink: Equatable, Sendable {
    public let url: URL
    /// "Zoom", "Teams", "Meet" …
    public let service: String
}

public enum Join {
    /// The services whose links count as a video call, by the end of the link's host name.
    static let services: [(host: String, name: String)] = [
        ("zoom.us", "Zoom"), ("zoom.com", "Zoom"), ("teams.microsoft.com", "Teams"), ("teams.live.com", "Teams"),
        ("meet.google.com", "Meet"), ("facetime.apple.com", "FaceTime"), ("webex.com", "Webex"), ("whereby.com", "Whereby"),
        ("gotomeeting.com", "GoTo"), ("gotomeet.me", "GoTo"), ("meet.jit.si", "Jitsi"), ("join.skype.com", "Skype"),
        ("chime.aws", "Chime"), ("bluejeans.com", "BlueJeans"),
    ]

    public static func link(url: String?, place: String?, notes: String?) -> JoinLink? {
        for text in [url, place, notes].compactMap({ $0 }) {
            for candidate in links(in: text) {
                guard let host = candidate.host?.lowercased() else { continue }
                if let service = services.first(where: { host == $0.host || host.hasSuffix("." + $0.host) }) {
                    return JoinLink(url: candidate, service: service.name)
                }
            }
        }
        return nil
    }

    /// Every web link in a text, without the brackets and full stops people put around them.
    static func links(in text: String) -> [URL] {
        guard let pattern = try? NSRegularExpression(pattern: "https?://[^\\s<>\"')\\]]+", options: [.caseInsensitive]) else { return [] }
        let whole = NSRange(text.startIndex..., in: text)
        return pattern.matches(in: text, range: whole).compactMap { match in
            guard let range = Range(match.range, in: text) else { return nil }
            var found = String(text[range])
            while let last = found.last, ".,;:!?".contains(last) { found.removeLast() }
            return URL(string: found)
        }
    }
}

public enum CalendarRules {
    /// Time zones people write after a time, and their names for Apple.
    static let zones: [String: String] = [
        "ET": "America/New_York", "EST": "America/New_York", "EDT": "America/New_York", "EASTERN": "America/New_York",
        "CT": "America/Chicago", "CST": "America/Chicago", "CDT": "America/Chicago", "CENTRAL": "America/Chicago",
        "MT": "America/Denver", "MST": "America/Denver", "MDT": "America/Denver",
        "PT": "America/Los_Angeles", "PST": "America/Los_Angeles", "PDT": "America/Los_Angeles", "PACIFIC": "America/Los_Angeles",
        "GMT": "Europe/London", "BST": "Europe/London", "UK": "Europe/London", "UTC": "UTC",
        "CET": "Europe/Stockholm", "CEST": "Europe/Stockholm", "SWEDISH": "Europe/Stockholm",
        "EET": "Europe/Helsinki", "EEST": "Europe/Helsinki", "AEST": "Australia/Sydney", "AEDT": "Australia/Sydney",
        "IST": "Asia/Kolkata", "JST": "Asia/Tokyo",
    ]

    /// Reads a mail into an event: name = the subject, start = the time in the mail (in the Mac's own time),
    /// one hour long unless the mail gives an end, place = the video call link.
    /// `now` is the moment of the click; with no time in the mail the start is the next full hour (to be checked).
    public static func proposal(subject: String, sender: String, sent: Date?, text: String, html: String?,
                                now: Date, calendar: Calendar) -> CalendarProposal {
        let all = subject + "\n" + text
        let base = sent ?? now
        var start: Date?, end: Date?, readFrom: String?
        if let found = clockTime(in: all, base: base, calendar: calendar) { start = found.start; end = found.end; readFrom = found.words }
        else if let found = relative(in: all, base: base) { start = found.start; readFrom = found.words }
        else if let found = detected(in: all, base: base, calendar: calendar) { start = found.start; end = found.end; readFrom = found.words }
        let timeFound = start != nil
        let begin = start ?? nextFullHour(after: now, calendar: calendar)
        let finish = end.flatMap { $0 > begin ? $0 : nil } ?? begin.addingTimeInterval(3600)
        let join = joinLink(links: html.map(hrefs(in:)) ?? [], text: text)
        let name = cleanTitle(subject)
        var notes: [String] = []
        if !sender.isEmpty { notes.append("From the mail of \(sender)" + (name.isEmpty ? "" : ": \(name)")) }
        if let join { notes.append(join.url.absoluteString) }
        let draft = CalendarDraft(title: name.isEmpty ? "Event from mail" : name, start: begin, end: finish,
                                  place: join?.url.absoluteString ?? "", notes: notes.joined(separator: "\n"))
        return CalendarProposal(draft: draft, join: join, timeFound: timeFound, readFrom: readFrom)
    }

    /// Every web link inside the HTML's links (`href`).
    public static func hrefs(in html: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: "href\\s*=\\s*[\"']([^\"']+)[\"']", options: [.caseInsensitive]) else { return [] }
        return regex.matches(in: html, range: NSRange(html.startIndex..., in: html)).compactMap {
            Range($0.range(at: 1), in: html).map { String(html[$0]).replacingOccurrences(of: "&amp;", with: "&") }
        }.filter { $0.lowercased().hasPrefix("http") }
    }

    /// The subject as an event name: no "Re:"/"Fwd:", no emoji, no "starts in 1 hour" countdown words.
    public static func cleanTitle(_ subject: String) -> String {
        var title = subject
        title = title.replacingOccurrences(of: "^\\s*((re|fw|fwd|sv|vs|aw|wg)\\s*:\\s*)+", with: "", options: [.regularExpression, .caseInsensitive])
        title = String(title.unicodeScalars.filter { !($0.properties.isEmojiPresentation || ($0.properties.isEmoji && $0.value > 0x2000)) || $0.value == 0x20 }.map(Character.init))
        title = title.replacingOccurrences(of: "\u{FE0F}", with: "")
        title = title.replacingOccurrences(of: "\\s*(starts|starting|begins|is live|goes live)\\s+(in|at)\\s+\\S+(\\s+(hours?|hrs?|minutes?|mins?|[a-z]{2,4}))?\\s*[!.]*\\s*$",
                                           with: "", options: [.regularExpression, .caseInsensitive])
        title = title.replacingOccurrences(of: "\\s{2,}", with: " ", options: .regularExpression)
        return title.trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: "-–—:|·")))
    }

    // MARK: Times

    struct Found { var start: Date; var end: Date?; var words: String }

    /// "1pm ET", "at 13:00 CET", "7:30 PM EST", "1-2pm ET": a clock time, mostly with a time zone.
    /// A date written near it ("December 3", "3 Dec", "Thursday") sets the day; else the mail's own day in that zone.
    static func clockTime(in text: String, base: Date, calendar: Calendar) -> Found? {
        let zoneNames = zones.keys.sorted { $0.count > $1.count }.joined(separator: "|")
        let pattern = "(?<![\\d:])(\\d{1,2})(?:[:.](\\d{2}))?\\s*(am|pm|a\\.m\\.|p\\.m\\.)?" +
            "(?:\\s*(?:-|–|to|until)\\s*(\\d{1,2})(?:[:.](\\d{2}))?\\s*(am|pm|a\\.m\\.|p\\.m\\.)?)?" +
            "\\s*(?:\\(?\\s*(\(zoneNames))\\b\\)?)?"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let whole = NSRange(text.startIndex..., in: text)
        var best: (Found, Int)?
        for match in regex.matches(in: text, range: whole) {
            func group(_ i: Int) -> String? { Range(match.range(at: i), in: text).map { String(text[$0]) } }
            let ampm = group(3)?.lowercased().replacingOccurrences(of: ".", with: "")
            let zoneWord = group(7)?.uppercased()
            // A bare number is no time: it needs am/pm, minutes, or a time zone.
            guard ampm != nil || group(2) != nil || zoneWord != nil else { continue }
            guard var hour = Int(group(1) ?? ""), hour <= 24 else { continue }
            let minute = Int(group(2) ?? "0") ?? 0
            guard minute < 60 else { continue }
            if group(2) == nil && ampm == nil && zoneWord != nil && hour > 24 { continue }
            var endHour = group(4).flatMap { Int($0) }
            let endMinute = Int(group(5) ?? "0") ?? 0
            let endAmpm = group(6)?.lowercased().replacingOccurrences(of: ".", with: "") ?? ampm
            if let a = ampm ?? endAmpm { hour = twelve(hour, a) }
            if let e = endHour, let a = endAmpm { endHour = twelve(e, a) }
            // Years, prices and counts look like numbers too: "2026 ET" is no time.
            if group(2) == nil && ampm == nil && hour > 24 { continue }
            var zone = calendar.timeZone
            if let zoneWord, let id = zones[zoneWord], let tz = TimeZone(identifier: id) { zone = tz }
            var local = calendar
            local.timeZone = zone
            let day = dayNear(match.range, in: text, base: base, calendar: local)
            guard let start = local.date(bySettingHour: hour % 24, minute: minute, second: 0, of: day) else { continue }
            var end: Date?
            if let e = endHour, e <= 24 { end = local.date(bySettingHour: e % 24, minute: endMinute, second: 0, of: day) }
            let words = (Range(match.range, in: text).map { String(text[$0]) } ?? "").trimmingCharacters(in: .whitespaces)
            // A time with a zone beats one without; am/pm beats a plain 24-hour time.
            let score = (zoneWord != nil ? 2 : 0) + (ampm != nil ? 1 : 0)
            if best == nil || score > best!.1 { best = (Found(start: start, end: end, words: words), score) }
        }
        return best?.0
    }

    static func twelve(_ hour: Int, _ ampm: String) -> Int {
        if ampm.hasPrefix("p") { return hour == 12 ? 12 : hour + 12 }
        return hour == 12 ? 0 : hour
    }

    /// The day a time belongs to: a date written within the same line or sentence, or else the mail's own day.
    static func dayNear(_ range: NSRange, in text: String, base: Date, calendar: Calendar) -> Date {
        let ns = text as NSString
        let lineRange = ns.lineRange(for: range)
        let line = ns.substring(with: lineRange)
        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) {
            for match in detector.matches(in: line, range: NSRange(location: 0, length: (line as NSString).length)) {
                guard let date = match.date else { continue }
                let piece = (line as NSString).substring(with: match.range).lowercased()
                // Only a real date in the line moves the day: a weekday or a month name or a day number with a dot/slash.
                let hasDay = piece.range(of: "(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec|mon|tue|wed|thu|fri|sat|sun|today|tomorrow|\\d+[./-]\\d+)", options: .regularExpression) != nil
                if hasDay {
                    let parts = calendar.dateComponents([.year, .month, .day], from: date)
                    if let day = calendar.date(from: parts) { return day }
                }
            }
        }
        return calendar.startOfDay(for: base)
    }

    /// "starts in 1 hour", "in 30 minutes", "in an hour": the mail's sent time plus that, to the nearest 5 minutes.
    static func relative(in text: String, base: Date) -> Found? {
        let pattern = "\\bin\\s+(an?|one|two|three|\\d+(?:[.,]5)?)\\s*(hours?|hrs?|h|minutes?|mins?)\\b"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let amountRange = Range(match.range(at: 1), in: text), let unitRange = Range(match.range(at: 2), in: text),
              let words = Range(match.range, in: text) else { return nil }
        let words_ = ["a": 1.0, "an": 1, "one": 1, "two": 2, "three": 3]
        let amountText = text[amountRange].lowercased().replacingOccurrences(of: ",", with: ".")
        guard let amount = words_[amountText] ?? Double(amountText) else { return nil }
        let minutes = text[unitRange].lowercased().hasPrefix("m") ? amount : amount * 60
        guard minutes > 0, minutes <= 24 * 60 else { return nil }
        let raw = base.addingTimeInterval(minutes * 60)
        let rounded = (raw.timeIntervalSinceReferenceDate / 300).rounded() * 300
        return Found(start: Date(timeIntervalSinceReferenceDate: rounded), end: nil, words: String(text[words]))
    }

    /// Apple's own date finder, for "on December 3 at 7pm" and the like (in the Mac's own time zone).
    static func detected(in text: String, base: Date, calendar: Calendar) -> Found? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else { return nil }
        let ns = text as NSString
        for match in detector.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            guard let date = match.date else { continue }
            let piece = ns.substring(with: match.range)
            // Only one with a time of day; a bare date is no start time.
            guard piece.range(of: "\\d{1,2}([:.]\\d{2}|\\s*(am|pm))", options: [.regularExpression, .caseInsensitive]) != nil else { continue }
            guard date > base.addingTimeInterval(-86_400) else { continue }
            let end = match.duration > 0 ? date.addingTimeInterval(match.duration) : nil
            return Found(start: date, end: end, words: piece)
        }
        return nil
    }

    static func nextFullHour(after now: Date, calendar: Calendar) -> Date {
        let hourStart = calendar.dateInterval(of: .hour, for: now)?.start ?? now
        return hourStart.addingTimeInterval(3600)
    }

    // MARK: The video call link

    /// The first video call link in the mail. Mailing services hide links behind their own counting links;
    /// those carry the real link inside (as base64 in the path, or in a "url=" part), and it is taken out.
    public static func joinLink(links: [String], text: String) -> JoinLink? {
        var candidates: [String] = []
        for link in links { candidates.append(link); candidates += hidden(in: link) }
        candidates += Join.links(in: text).map(\.absoluteString)
        for candidate in candidates {
            if let found = Join.link(url: candidate, place: nil, notes: nil) { return found }
        }
        return nil
    }

    /// Links hidden inside a tracking link.
    static func hidden(in link: String) -> [String] {
        guard let url = URL(string: link) else { return [] }
        var found: [String] = []
        for piece in url.pathComponents + (URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.compactMap(\.value) ?? []) {
            if let plain = piece.removingPercentEncoding, plain.lowercased().hasPrefix("http") { found.append(plain); continue }
            var b64 = piece.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
            while b64.count % 4 != 0 { b64 += "=" }
            if piece.count >= 16, let data = Data(base64Encoded: b64), let text = String(data: data, encoding: .utf8), text.lowercased().hasPrefix("http") {
                found.append(text)
            }
        }
        return found
    }
}
