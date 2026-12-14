import SwiftUI
import EventKit
import MailCompanionCore

/// Add to calendar (0.7): the open mail read into an event — name, start (with the time zone people write after a time),
/// one hour, and the video call Join link — on a page with Cancel and Save. Save puts it into the chosen calendar.
/// Asking for the calendar happens the first time the page opens, never before.
@MainActor
final class CalendarAdder {
    static let shared = CalendarAdder()
    let store = EKEventStore()

    struct Choice: Identifiable, Hashable { let id: String; let title: String; let color: Color; let account: String }

    /// Asks the Mac for the calendar once; true when the app may write into it.
    func access() async -> Bool {
        if EKEventStore.authorizationStatus(for: .event) == .fullAccess { return true }
        return (try? await store.requestFullAccessToEvents()) ?? false
    }

    var calendars: [Choice] {
        store.calendars(for: .event).filter(\.allowsContentModifications)
            .map { Choice(id: $0.calendarIdentifier, title: $0.title, color: Color(cgColor: $0.cgColor), account: $0.source.title) }
            .sorted { ($0.account, $0.title) < ($1.account, $1.title) }
    }

    var defaultCalendarID: String? { store.defaultCalendarForNewEvents?.calendarIdentifier }

    func add(_ draft: CalendarDraft) throws {
        let e = EKEvent(eventStore: store)
        e.title = draft.title; e.startDate = draft.start; e.endDate = draft.end
        e.calendar = store.calendar(withIdentifier: draft.calendarID) ?? store.defaultCalendarForNewEvents
        if !draft.place.isEmpty { e.location = draft.place; e.url = URL(string: draft.place) }
        if !draft.notes.isEmpty { e.notes = draft.notes }
        try store.save(e, span: .thisEvent, commit: true)
    }
}

struct AddToCalendarView: View {
    @Environment(AppModel.self) private var model
    @State private var proposal: CalendarProposal?
    @State private var draft = CalendarDraft(title: "", start: Date(), end: Date().addingTimeInterval(3600))
    @State private var calendars: [CalendarAdder.Choice] = []
    @State private var noAccess = false
    @State private var problem: String?
    @State private var paragonTask = false      // 0.7.1: also a "Prepare" task in PARAGON
    @State private var dayBefore = true
    /// Picture mode: invented calendars, nothing asked of the Mac.
    var pictureCalendars: [CalendarAdder.Choice]? = nil
    var pictureParagon = false

    private static var accent: Color { Theme.calendar }   // the calendar's own colour: its heading, its mark, its Save button (0.21: no longer red)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "calendar.badge.plus").foregroundStyle(Self.accent)
                Text("Add to calendar").font(.title3.bold())
            }
            if noAccess {
                Text("The app may not use your calendar. Allow it in System Settings › Privacy & Security › Calendars, then try again.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("calendar-no-access")
            } else if proposal != nil {
                form   // drawn only once the mail is read, so the time fields never start from a stand-in
            } else {
                ProgressView().controlSize(.small).frame(maxWidth: .infinity, minHeight: 80)
            }
            // 0.21 (U-M19): why Save is grey, under the form (before, the reason never showed).
            if !noAccess, proposal != nil, let why = draft.problem { Text(why).font(.caption).foregroundStyle(.orange).accessibilityIdentifier("calendar-why-not") }
            HStack {
                if let problem { Text(problem).font(.caption).foregroundStyle(Theme.danger) }
                Spacer()
                Button("Cancel") { model.sheet = nil }.keyboardShortcut(.cancelAction).accessibilityIdentifier("calendar-cancel")
                Button("Save") { save() }
                    .buttonStyle(FilledButtonStyle(color: Self.accent))
                    .keyboardShortcut(.defaultAction).disabled(noAccess || draft.problem != nil)
                    .accessibilityIdentifier("calendar-save")
            }
        }
        .padding(12).frame(maxWidth: 460)
        #if os(macOS)
        .onExitCommand { model.sheet = nil }
        #endif
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("add-to-calendar-sheet")
        .task { await start() }
    }

    /// 0.21: plain rows, not a Mac Form (where typed text runs from the right); Notes is a text box where Return starts a new line
    /// and never saves the event.
    private var form: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 8, verticalSpacing: 6) {
            GridRow {
                label("Name")
                TextField("Name", text: $draft.title).textFieldStyle(.roundedBorder).labelsHidden().accessibilityIdentifier("calendar-name")
            }
            GridRow {
                label("Starts")
                DatePicker("Starts", selection: Binding(get: { draft.start }, set: { draft.moveStart(to: $0) })).labelsHidden()
                    .accessibilityIdentifier("calendar-start")
            }
            GridRow {
                label("Ends")
                DatePicker("Ends", selection: $draft.end, in: draft.start...).labelsHidden().accessibilityIdentifier("calendar-end")
            }
            if let p = proposal {
                GridRow {
                    Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                    // Says where the time came from, so a wrong guess is caught before Save.
                    Group {
                        if p.timeFound { Text("Time read from the mail: “\(p.readFrom ?? "")”").foregroundStyle(.secondary) }
                        else { Label("No time found in the mail — please check the start.", systemImage: "exclamationmark.triangle.fill").foregroundStyle(Theme.warning) }
                    }
                    .font(.caption).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("calendar-read-from")
                }
            }
            GridRow {
                label("Calendar")
                Picker("Calendar", selection: $draft.calendarID) {
                    ForEach(calendars) { c in
                        Text(c.title + "  ·  " + c.account).tag(c.id)
                    }
                }.labelsHidden().fixedSize().accessibilityIdentifier("calendar-calendar")
            }
            if let join = proposal?.join {
                GridRow {
                    label("Join link")
                    Label(join.service, systemImage: "video").foregroundStyle(Self.accent)
                        .help(join.url.absoluteString).accessibilityIdentifier("calendar-join")
                }
            }
            GridRow(alignment: .top) {
                label("Notes")
                TextEditor(text: $draft.notes).font(.body).frame(height: 54)
                    .scrollContentBackground(.hidden).padding(3)
                    .background(RoundedRectangle(cornerRadius: 5).strokeBorder(.secondary.opacity(0.4)))
                    .accessibilityIdentifier("calendar-notes")
            }
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                Toggle(isOn: $paragonTask) {
                    Text("Also a PARAGON task to prepare").foregroundStyle(Theme.keys)
                }
                #if os(macOS)
                .toggleStyle(.checkbox)
                #endif
                .accessibilityIdentifier("calendar-paragon")
            }
            if paragonTask {
                GridRow {
                    label("Task due")
                    Picker("Task due", selection: $dayBefore) {
                        Text("The day before").tag(true); Text("On the day").tag(false)
                    }.pickerStyle(.segmented).labelsHidden().fixedSize().accessibilityIdentifier("calendar-paragon-due")
                }
                GridRow {
                    Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                    Text("PARAGON's Inbox gets “Prepare: \(draft.title)”, due \(dueWords), with a link back to this mail.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("calendar-paragon-line")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func label(_ s: String) -> some View {
        Text(s).font(.callout).foregroundStyle(.secondary).gridColumnAlignment(.trailing)
    }

    private var dueWords: String {
        ParagonLink.prepareDay(eventStart: draft.start, dayBefore: dayBefore)
            .formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    private func start() async {
        guard let c = model.selectedConversation, let m = c.newest else { return }
        let body = model.bodies[m.id]
        var p = CalendarRules.proposal(subject: m.subject, sender: m.from.name.isEmpty ? m.from.address : m.from.name, sent: m.date,
                                       text: body?.text ?? m.preview, html: body?.html, now: Date(), calendar: .current)
        var d = p.draft
        if let hint = model.calendarStartHint { d.moveStart(to: hint); p.timeFound = true; model.calendarStartHint = nil; p.readFrom = "the date you tapped" }   // 0.17
        if let pictures = pictureCalendars {
            calendars = pictures; d.calendarID = pictures.first?.id ?? ""
        } else if await CalendarAdder.shared.access() {
            calendars = CalendarAdder.shared.calendars
            d.calendarID = CalendarAdder.shared.defaultCalendarID ?? calendars.first?.id ?? ""
        } else {
            noAccess = true
        }
        draft = d
        if pictureParagon { paragonTask = true }
        proposal = p
    }

    private func save() {
        if let p = draft.problem { problem = p; return }
        if pictureCalendars != nil { model.sheet = nil; return }
        do {
            try CalendarAdder.shared.add(draft)
            let when = draft.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour(.twoDigits(amPM: .omitted)).minute())
            let added = "Added to your calendar: \(draft.title), \(when)."
            model.tell(added, .success)
            if paragonTask, let m = model.selectedConversation?.newest {
                let due = dueWords
                model.openChecked(ParagonLink.prepareLink(for: m, event: draft.title,
                                                          due: ParagonLink.prepareDay(eventStart: draft.start, dayBefore: dayBefore))) { [weak model] ok in
                    model?.tell(ok ? added + " Task sent to PARAGON's Inbox, due \(due)." : added + " PARAGON could not be opened, so there is no task.",
                                ok ? .success : .warning)
                }
            }
            model.sheet = nil
        } catch {
            problem = "Could not save. " + PlainErrors.sentence(error, service: "the calendar")
        }
    }
}

/// The main button, always in full colour (also in a window that is not in front, where Apple's own style turns grey).
struct FilledButtonStyle: ButtonStyle {
    let color: Color
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.foregroundStyle(.white).padding(.horizontal, 12).padding(.vertical, 4)
            .background(color.opacity(enabled ? (configuration.isPressed ? 0.75 : 1) : 0.45), in: RoundedRectangle(cornerRadius: 6))
    }
}
