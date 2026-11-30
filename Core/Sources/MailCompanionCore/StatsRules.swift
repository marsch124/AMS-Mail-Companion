import Foundation

/// The numbers of the Statistics sheet, counted only from the copy on this Mac. Pure rules: no store, no clock of their own.
public struct MailStats: Equatable, Sendable {
    public struct Waiting: Equatable, Sendable { public var accountID: String; public var count: Int }
    public struct Day: Equatable, Sendable { public var date: Date; public var received: Int; public var sent: Int }
    public struct Sender: Equatable, Sendable { public var name: String; public var address: String; public var count: Int; public var inInbox: Int }
    public struct Where: Equatable, Sendable {
        public var inbox = 0, filed = 0, trash = 0, junk = 0
        public var inboxPercent = 0, filedPercent = 0, trashPercent = 0, junkPercent = 0
        public var total: Int { inbox + filed + trash + junk }
    }
    public struct AnswerTime: Equatable, Sendable { public var median: TimeInterval; public var words: String; public var count: Int }

    public static let perDayWindow = 28, sendersWindow = 90
    public var waitingByAccount: [Waiting] = []
    public var waitingTotal = 0
    public var days: [Day] = []                       // oldest first, 28 days, the last one is today
    public var receivedTotal = 0, sentTotal = 0       // over the 28 days
    public var averageReceivedPerDay = 0.0
    public var busiestDay: Day?                       // most received; nil when none
    public var topSenders: [Sender] = []
    public var whereItWent = Where()
    public var answerTime: AnswerTime?
    public var busiestHour: Int?                      // 0...23, received, last 90 days
    public var busiestWeekday: Int?                   // Calendar weekday 1...7
    public var mailCounted = 0                        // different mails (Message-ID) in the last 90 days
    public var enoughMail: Bool { mailCounted >= 5 }
    public init() {}
}

public enum StatsRules {
    public static func compute(messages: [MailMessage], folders: [MailFolder], myAddresses: [String], now: Date, calendar: Calendar = .current) -> MailStats {
        var s = MailStats()
        let mine = Set(myAddresses.map { $0.lowercased() })
        let role: [String: FolderRole] = Dictionary(folders.map { ($0.id, $0.role) }, uniquingKeysWith: { a, _ in a })
        func isMine(_ m: MailMessage) -> Bool { mine.contains(m.from.address.lowercased()) }

        // Each Message-ID once. For "where it is now" the copy that says most wins: Inbox, then Trash, Junk, then filed.
        func rank(_ r: FolderRole?) -> Int { switch r { case .inbox?: 0; case .trash?: 1; case .junk?: 2; default: 3 } }
        var unique: [String: MailMessage] = [:]
        var inboxIDs = Set<String>()
        for m in messages where role[m.folderID] != .drafts {
            let key = m.messageID.isEmpty ? m.id : m.messageID
            if role[m.folderID] == .inbox { inboxIDs.insert(key) }
            if let old = unique[key], rank(role[old.folderID]) <= rank(role[m.folderID]) { continue }
            unique[key] = m
        }

        // 1. Waiting now: not read, in an Inbox.
        var perAccount: [String: Int] = [:]
        for (key, m) in unique where inboxIDs.contains(key) {
            // A mail in two Inboxes is not a case; count the copy that sits in an Inbox.
            let inboxCopy = role[m.folderID] == .inbox ? m : messages.first { ($0.messageID.isEmpty ? $0.id : $0.messageID) == key && role[$0.folderID] == .inbox } ?? m
            if !inboxCopy.isRead { perAccount[inboxCopy.accountID, default: 0] += 1 }
        }
        s.waitingByAccount = perAccount.map { .init(accountID: $0.key, count: $0.value) }.sorted { $0.accountID < $1.accountID }
        s.waitingTotal = perAccount.values.reduce(0, +)

        let today = calendar.startOfDay(for: now)
        let first28 = calendar.date(byAdding: .day, value: -(MailStats.perDayWindow - 1), to: today)!
        let first90 = calendar.date(byAdding: .day, value: -(MailStats.sendersWindow - 1), to: today)!
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)!
        func within(_ m: MailMessage, from: Date) -> Bool { m.date >= from && m.date < tomorrow }
        s.mailCounted = unique.values.filter { within($0, from: first90) }.count

        // 2 + 3. Per day.
        var days = (0..<MailStats.perDayWindow).map { MailStats.Day(date: calendar.date(byAdding: .day, value: $0, to: first28)!, received: 0, sent: 0) }
        for m in unique.values where within(m, from: first28) {
            let i = calendar.dateComponents([.day], from: first28, to: calendar.startOfDay(for: m.date)).day ?? -1
            guard days.indices.contains(i) else { continue }
            if isMine(m) { days[i].sent += 1 } else { days[i].received += 1 }
        }
        s.days = days
        s.receivedTotal = days.reduce(0) { $0 + $1.received }; s.sentTotal = days.reduce(0) { $0 + $1.sent }
        s.averageReceivedPerDay = Double(s.receivedTotal) / Double(MailStats.perDayWindow)
        if let top = days.max(by: { ($0.received, $1.date) < ($1.received, $0.date) }), top.received > 0 { s.busiestDay = top }

        // 4. Top senders, last 90 days.
        struct Acc { var name: String; var date: Date; var count = 0; var inInbox = 0 }
        var senders: [String: Acc] = [:]
        for (key, m) in unique where !isMine(m) && within(m, from: first90) {
            let a = m.from.address.lowercased()
            var acc = senders[a] ?? Acc(name: m.from.name, date: m.date)
            acc.count += 1; if inboxIDs.contains(key) { acc.inInbox += 1 }
            if m.date >= acc.date, !m.from.name.isEmpty { acc.name = m.from.name; acc.date = m.date }
            senders[a] = acc
        }
        s.topSenders = senders.map { MailStats.Sender(name: $0.value.name.isEmpty ? Person(address: $0.key).display : $0.value.name, address: $0.key, count: $0.value.count, inInbox: $0.value.inInbox) }
            .sorted { ($0.count, $1.address) > ($1.count, $0.address) }.prefix(8).map { $0 }

        // 5. Where the last 28 days' received mail is now.
        var w = MailStats.Where()
        for m in unique.values where !isMine(m) && within(m, from: first28) {
            switch role[m.folderID] { case .inbox?: w.inbox += 1; case .trash?: w.trash += 1; case .junk?: w.junk += 1; default: w.filed += 1 }
        }
        let parts = percents([w.inbox, w.filed, w.trash, w.junk])
        (w.inboxPercent, w.filedPercent, w.trashPercent, w.junkPercent) = (parts[0], parts[1], parts[2], parts[3])
        s.whereItWent = w

        // 6. Time to answer: my mail whose inReplyTo is a received mail's Message-ID, last 90 days.
        let received = unique.values.filter { !isMine($0) }
        var receivedDate: [String: Date] = [:]
        for m in received { receivedDate[m.messageID] = m.date }
        let gaps = unique.values.compactMap { m -> TimeInterval? in
            guard isMine(m), within(m, from: first90), let r = m.inReplyTo, let d = receivedDate[r], m.date > d else { return nil }
            return m.date.timeIntervalSince(d)
        }.sorted()
        if gaps.count >= 3 {
            let mid = gaps.count % 2 == 1 ? gaps[gaps.count / 2] : (gaps[gaps.count / 2 - 1] + gaps[gaps.count / 2]) / 2
            s.answerTime = .init(median: mid, words: durationWords(mid), count: gaps.count)
        }

        // 7. Busiest hour and weekday, received, last 90 days.
        var hours = [Int: Int](), weekdays = [Int: Int]()
        for m in received where within(m, from: first90) {
            hours[calendar.component(.hour, from: m.date), default: 0] += 1
            weekdays[calendar.component(.weekday, from: m.date), default: 0] += 1
        }
        s.busiestHour = hours.max { ($0.value, $1.key) < ($1.value, $0.key) }?.key
        s.busiestWeekday = weekdays.max { ($0.value, $1.key) < ($1.value, $0.key) }?.key
        return s
    }

    /// Whole percents that add to 100 (largest remainder). All zero when there is nothing.
    public static func percents(_ counts: [Int]) -> [Int] {
        let total = counts.reduce(0, +)
        guard total > 0 else { return counts.map { _ in 0 } }
        var base = counts.map { $0 * 100 / total }
        let order = counts.indices.sorted { (counts[$0] * 100 % total, counts[$0]) > (counts[$1] * 100 % total, counts[$1]) }
        for i in order.prefix(100 - base.reduce(0, +)) { base[i] += 1 }
        return base
    }

    /// "40 minutes", "3 hours", "2 days".
    public static func durationWords(_ t: TimeInterval) -> String {
        func n(_ v: Int, _ unit: String) -> String { "\(v) \(unit)\(v == 1 ? "" : "s")" }
        let minutes = Int((t / 60).rounded())
        if minutes < 60 { return n(max(minutes, 1), "minute") }
        let hours = Int((t / 3600).rounded())
        if hours < 48 { return n(hours, "hour") }
        return n(Int((t / 86400).rounded()), "day")
    }
}
