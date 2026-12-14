import Foundation
import Observation
import MailCompanionCore

/// 0.10: settings travel between the Mac, iPhone and iPad through iCloud's key-value store (one JSON under one key).
/// Accounts, filing rules, blocked senders, standard answers, looks and keys travel; column widths, the menu bar,
/// Safe mode, Search in, the recent folders and "only not read" stay on each device (`SettingsSync`).
/// Passwords never come here — they go by iCloud Keychain (or stay on the device, see `Keychain`). Mail subjects never come here.
/// 0.21: lists are joined item by item with the set both devices last agreed on ("base"); a click is not a change;
/// lock off, an account added or removed, or a server changed from another device are asked first; a set too big for
/// iCloud is reported, never dropped in silence.
@MainActor final class SettingsCloud {
    static let key = "settings.v1", stampKey = "settings.v1.stamp", localStampKey = "settingsCloud.localStamp", baseKey = "settingsCloud.base"
    static let limit = 900_000                      // the store holds 1 MB in all
    private let kvs = NSUbiquitousKeyValueStore.default
    private weak var model: AppModel?
    private var applying = false
    private var allowOnce = false
    private var pushTask: Task<Void, Never>?
    private var lastLocal: AppSettings?
    private var localStamp: Date? {
        get { UserDefaults.standard.object(forKey: Self.localStampKey) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: Self.localStampKey) }
    }
    /// The set both devices last agreed on (what travels only).
    private var base: AppSettings? {
        get { UserDefaults.standard.data(forKey: Self.baseKey).flatMap { try? JSONDecoder().decode(AppSettings.self, from: $0) } }
        set { UserDefaults.standard.set(newValue.flatMap { try? JSONEncoder().encode(SettingsSync.travelling($0)) }, forKey: Self.baseKey) }
    }

    init(model: AppModel) {
        self.model = model
        lastLocal = model.settings
        NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: kvs, queue: .main) { [weak self] note in
            let reason = note.userInfo?[NSUbiquitousKeyValueStoreChangeReasonKey] as? Int
            Task { @MainActor in
                if reason == NSUbiquitousKeyValueStoreQuotaViolationChange {
                    let words = "iCloud has no more room for this app's settings, so changes stay on this device for now."
                    CloudNotice.shared.problem = words; self?.model?.status = words
                }
                self?.meet()
            }
        }
        kvs.synchronize()
        meet()
    }

    /// Called on every change of the settings on this device (debounced 2 s). A change of device-only things (a click on a
    /// folder, a column width) does not count, so it never sends the whole set over a newer one from another device.
    func localChange(_ s: AppSettings) {
        defer { lastLocal = s }
        guard !applying else { return }
        if let last = lastLocal, !SettingsSync.differ(s, last) { return }
        localStamp = Date()
        pushTask?.cancel()
        pushTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self?.meet()
        }
    }

    private func remote() -> (AppSettings, Date)? {
        guard let d = kvs.data(forKey: Self.key), let s = try? JSONDecoder().decode(AppSettings.self, from: d),
              let t = kvs.object(forKey: Self.stampKey) as? Date else { return nil }
        return (SettingsSync.fixedHosts(s), t)
    }

    /// Sends what travels. Too big: says so on the Security page and in the status line (never silent).
    private func push(_ s: AppSettings) {
        guard let m = model, !m.isDemoOnly, CloudQuestion.shared.lines.isEmpty, !CloudQuestion.shared.paused else { return }
        var t = SettingsSync.travelling(s)
        var d = try? JSONEncoder().encode(t)
        if (d?.count ?? 0) >= Self.limit {             // slimmer: snoozes and reminders that are long over
            let now = Date()
            t.snoozed.removeAll { $0.until < now }; t.reminders.removeAll { $0.fired && $0.due < now.addingTimeInterval(-30 * 86400) }
            d = try? JSONEncoder().encode(t)
        }
        guard let d else { return }
        guard d.count < Self.limit else {
            let words = "Your settings are too big to travel through iCloud (\(d.count / 1000) KB of \(Self.limit / 1000) KB). They stay on this device until some filing rules, blocked senders or answers are removed."
            CloudNotice.shared.problem = words; m.status = words
            return
        }
        CloudNotice.shared.problem = nil
        kvs.set(d, forKey: Self.key); kvs.set(localStamp ?? Date(), forKey: Self.stampKey); kvs.synchronize()
        base = t
    }

    /// At start, after a change here and when iCloud brings a change: join the two sets, ask what must be asked, send ours.
    func meet() {
        guard let m = model, !m.isDemoOnly else { return }
        let r = remote()
        let local = m.settings
        switch SettingsSync.step(local: local, localStamp: localStamp, remote: r?.0, remoteStamp: r?.1) {
        case .nothing: break
        case .sendLocal:
            guard let (rs, _) = r else { push(local); return }
            // Newer here: still keep what the other device added since the last agreement.
            let agreed = base ?? SettingsSync.firstBase(localIsNewer: true, local: local, remote: rs)   // 0.21 review (L1)
            let joined = SettingsSync.keepingSubjects(SettingsSync.merge(winner: SettingsSync.travelling(local), other: rs, base: agreed), from: local)
            take(SettingsSync.applying(joined, onto: local), from: local) { [weak self] in self?.push(m.settings) }
        case .takeRemote:
            guard let (rs, t) = r else { return }
            let agreed = base ?? SettingsSync.firstBase(localIsNewer: false, local: local, remote: rs)  // 0.21 review (L1)
            let joined = SettingsSync.keepingSubjects(SettingsSync.merge(winner: rs, other: SettingsSync.travelling(local), base: agreed), from: local)
            let wanted = SettingsSync.applying(joined, onto: local)
            take(wanted, from: local) { [weak self] in
                guard let self else { return }
                self.localStamp = t
                // Something of this device's was joined in: send the joined set back.
                if SettingsSync.differ(wanted, rs) { self.localStamp = Date(); self.push(m.settings) } else { self.base = rs }
            }
        }
    }

    /// Takes the joined set. What must be asked first waits for the answer; the rest is taken now.
    private func take(_ wanted: AppSettings, from local: AppSettings, then: @escaping () -> Void) {
        guard let m = model else { return }
        let asked = allowOnce ? [] : SettingsSync.questions(from: local, to: wanted)
        let now = asked.isEmpty ? wanted : SettingsSync.withoutAsked(wanted, local: local)
        if now != local { apply(now, to: m) }
        guard !asked.isEmpty else { then(); return }
        if CloudQuestion.shared.paused { return }                       // "Not now" was chosen: asked again at the next start
        CloudQuestion.shared.ask(asked, allow: { [weak self] in
            guard let self else { return }
            self.allowOnce = true; self.meet(); self.allowOnce = false   // joined again with what changed meanwhile
        }, notNow: {
            m.tell("Settings from your other device wait. They are asked again when the app starts next time.", .info)
        })
    }

    private func apply(_ s: AppSettings, to m: AppModel) {
        applying = true
        m.takeSettingsFromCloud(s)
        lastLocal = s
        applying = false
    }
}

/// "Your other device wants to …" — the question, shown by the window (Mac) or the app (iPhone).
@MainActor @Observable final class CloudQuestion {
    static let shared = CloudQuestion()
    private(set) var lines: [String] = []
    private(set) var paused = false                 // "Not now": nothing is sent or asked until the next start
    @ObservationIgnored private var onAllow: (() -> Void)?
    @ObservationIgnored private var onNotNow: (() -> Void)?

    var title: String {
        guard let last = lines.last else { return "" }
        return "Your other device wants to " + (lines.count == 1 ? last : lines.dropLast().joined(separator: ", ") + " and " + last)
    }
    func ask(_ lines: [String], allow: @escaping () -> Void, notNow: @escaping () -> Void) {
        self.lines = lines; onAllow = allow; onNotNow = notNow
    }
    func allow() { let a = onAllow; clear(); a?() }
    func notNow() { let n = onNotNow; clear(); paused = true; n?() }
    private func clear() { lines = []; onAllow = nil; onNotNow = nil }
}

/// A plain notice about settings travel, shown on the Security page (0.21).
@MainActor @Observable final class CloudNotice {
    static let shared = CloudNotice()
    var problem: String?
}
