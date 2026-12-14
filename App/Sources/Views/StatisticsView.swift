import SwiftUI
import Charts
import MailCompanionCore

/// Numbers about the user's own mail, counted from the copy on this Mac. Nothing leaves the Mac.
struct StatisticsView: View {
    @Environment(AppModel.self) private var model
    @State private var stats: MailStats?
    @State private var oldest: Date?

    private static let accent = Theme.people[4]

    private var caption: String {
        var t = "Counted from the mail on this Mac"
        if let d = oldest { t += " · back to " + d.formatted(.dateTime.month(.wide).year()) }
        return t
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Statistics").font(.title3.bold())
                Text(caption).font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("stats-caption")
            }
            ScrollView {
                if let s = stats {
                    if s.enoughMail { cards(s) } else { empty }
                } else {
                    ProgressView().controlSize(.small).frame(maxWidth: .infinity).padding(.top, 40)
                }
            }
            HStack {
                Spacer()
                Button("Done") { model.sheet = nil }
                    .buttonStyle(FilledButtonStyle(color: Theme.list))
                    .keyboardShortcut(.defaultAction).accessibilityIdentifier("stats-done")
            }
        }
        .padding(12).frame(width: 620).frame(minHeight: 360, idealHeight: 500, maxHeight: 640)   // 0.21: fits the 520-high window
        .onExitCommand { model.sheet = nil }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("statistics-sheet")
        .task { await load() }
    }

    private func load() async {
        let store = model.store, folders = model.folders
        let mine = model.accounts.map(\.address) + model.accounts.map(\.username)
        let result = await Task.detached(priority: .userInitiated) { () -> (MailStats, Date?) in
            var all: [MailMessage] = []
            for f in folders { all += (try? store.messages(inFolder: f.id)) ?? [] }
            return (StatsRules.compute(messages: all, folders: folders, myAddresses: mine, now: Date()), try? store.oldestDate())
        }.value
        stats = result.0; oldest = result.1
    }

    private var empty: some View {
        VStack(spacing: 4) {
            Image(systemName: "chart.bar").font(.largeTitle).foregroundStyle(.secondary)
            Text("Not enough mail on this Mac yet").font(.headline)
            Text("Statistics appear once a few days of mail have arrived.").font(.callout).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding(.top, 60).accessibilityIdentifier("stats-empty")
    }

    private func card<C: View>(_ title: String, period: String? = nil, colour: Color, id: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(title).font(.headline).foregroundStyle(colour)
                if let period { Text(period).font(.caption).foregroundStyle(.secondary) }
            }
            content()
        }
        .padding(8).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(colour.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(colour.opacity(0.25)))
        .accessibilityElement(children: .contain).accessibilityIdentifier(id)
    }

    private func cards(_ s: MailStats) -> some View {
        VStack(spacing: 8) {
            waiting(s); perDay(s); senders(s); wentWhere(s); answer(s); busiest(s)
        }
    }

    // MARK: Not read now

    private func waiting(_ s: MailStats) -> some View {
        card("Not read now", colour: Theme.list, id: "stats-waiting") {
            HStack(alignment: .firstTextBaseline, spacing: 18) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("\(s.waitingTotal)").font(.largeTitle.bold()).foregroundStyle(Theme.list)
                    Text("not read in all Inboxes").font(.callout)
                }
                ForEach(model.accounts) { a in
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("\(s.waitingByAccount.first { $0.accountID == a.id }?.count ?? 0)").font(.title2.bold()).foregroundStyle(Color(hex: a.colourHex))
                        Text(a.name).font(.callout)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: Mail per day

    private struct Point: Identifiable { let id: String; let date: Date; let kind: String; let count: Int }

    private func perDay(_ s: MailStats) -> some View {
        let points = s.days.flatMap { d in [Point(id: "r\(d.date)", date: d.date, kind: "Received", count: d.received),
                                            Point(id: "s\(d.date)", date: d.date, kind: "Sent", count: d.sent)] }
        return card("Mail per day", period: "last 28 days", colour: Theme.folders, id: "stats-per-day") {
            Chart(points) { p in
                BarMark(x: .value("Day", p.date, unit: .day), y: .value("Mails", p.count))
                    .foregroundStyle(by: .value("Kind", p.kind)).position(by: .value("Kind", p.kind))
            }
            .chartForegroundStyleScale(["Received": Theme.folders, "Sent": Theme.folders.opacity(0.4)])
            .chartLegend(position: .bottom, alignment: .leading)
            .chartXAxis { AxisMarks(values: .stride(by: .day, count: 7)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.day().month(.abbreviated)) } }
            .frame(height: 130)
            .accessibilityIdentifier("stats-per-day-chart")
            Text(perDaySentence(s)).font(.callout)
        }
    }

    private func perDaySentence(_ s: MailStats) -> String {
        var t = "\(s.receivedTotal) received, \(s.sentTotal) sent · about \(s.averageReceivedPerDay.formatted(.number.precision(.fractionLength(1)))) received per day"
        if let b = s.busiestDay { t += " · busiest day \(b.date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))) with \(b.received)" }
        return t
    }

    // MARK: Top senders

    private func senders(_ s: MailStats) -> some View {
        let top = s.topSenders.map(\.count).max() ?? 1
        return card("Top senders", period: "last 90 days", colour: Theme.conversation, id: "stats-top-senders") {
            if s.topSenders.isEmpty { Text("No mail received yet").font(.callout).foregroundStyle(.secondary) }
            ForEach(s.topSenders, id: \.address) { p in
                HStack(spacing: 6) {
                    Text(p.name).font(.callout).lineLimit(1).frame(width: 150, alignment: .leading)
                    Text("\(p.count)").font(.callout.monospacedDigit().bold()).frame(width: 30, alignment: .trailing)
                    GeometryReader { g in
                        RoundedRectangle(cornerRadius: 2).fill(Theme.conversation.opacity(0.7))
                            .frame(width: max(3, g.size.width * CGFloat(p.count) / CGFloat(top)))
                    }.frame(height: 8)
                    if p.inInbox > 0 { Text("\(p.inInbox) still in Inbox").font(.caption).foregroundStyle(.secondary).frame(width: 100, alignment: .leading) }
                    else { Color.clear.frame(width: 100, height: 1) }
                }
            }
        }
    }

    // MARK: Where it went

    private func wentWhere(_ s: MailStats) -> some View {
        let w = s.whereItWent
        let parts: [(String, Int, Int)] = [("Still in Inbox", w.inbox, w.inboxPercent), ("Archived or filed", w.filed, w.filedPercent),
                                           ("Trash", w.trash, w.trashPercent), ("Junk", w.junk, w.junkPercent)]
        // One colour for the whole card (as in Top senders): the words say which part is which, no colour to learn.
        return card("Where it went", period: "mail received in the last 28 days", colour: Theme.folders, id: "stats-where") {
            ForEach(parts, id: \.0) { p in
                HStack(spacing: 6) {
                    Text(p.0).font(.callout).frame(width: 130, alignment: .leading)
                    GeometryReader { g in
                        RoundedRectangle(cornerRadius: 2).fill(Theme.folders.opacity(0.7))
                            .frame(width: max(p.1 > 0 ? 2 : 0, g.size.width * CGFloat(p.1) / CGFloat(max(w.total, 1))))
                    }.frame(height: 10)
                    Text("\(p.1) · \(p.2)%").font(.caption).foregroundStyle(.secondary).frame(width: 80, alignment: .trailing)
                }
            }
        }
    }

    // MARK: Time to answer, busiest time

    private func answer(_ s: MailStats) -> some View {
        card("Time to answer", period: "last 90 days", colour: Theme.keys, id: "stats-answer-time") {
            if let a = s.answerTime {
                Text("Half of your answers go out within \(a.words) (based on \(a.count) answers).").font(.callout)
            } else { Text("Too few answers to say yet.").font(.callout).foregroundStyle(.secondary) }
        }
    }

    private func busiest(_ s: MailStats) -> some View {
        card("Busiest time", period: "last 90 days", colour: Self.accent, id: "stats-busiest") {
            if let h = s.busiestHour, let wd = s.busiestWeekday {
                let day = Calendar(identifier: .gregorian).weekdaySymbols[wd - 1]
                Text("Most mail arrives between \(String(format: "%02d:00", h)) and \(String(format: "%02d:00", (h + 1) % 24)), and on \(day)s.").font(.callout)
            } else { Text("No mail received yet.").font(.callout).foregroundStyle(.secondary) }
        }
    }
}
