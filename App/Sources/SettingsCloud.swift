import Foundation
import MailCompanionCore

/// 0.10: settings travel between the Mac, iPhone and iPad through iCloud's key-value store (one JSON under one key).
/// Accounts, filing rules, blocked senders, standard answers, looks and keys travel; column widths, the menu bar,
/// Safe mode and Search in stay on each device (`SettingsSync`). Passwords never come here — they go by iCloud Keychain.
@MainActor final class SettingsCloud {
    static let key = "settings.v1", stampKey = "settings.v1.stamp", localStampKey = "settingsCloud.localStamp"
    private let kvs = NSUbiquitousKeyValueStore.default
    private weak var model: AppModel?
    private var applying = false
    private var pushTask: Task<Void, Never>?
    private var localStamp: Date? {
        get { UserDefaults.standard.object(forKey: Self.localStampKey) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: Self.localStampKey) }
    }

    init(model: AppModel) {
        self.model = model
        NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: kvs, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.meet() }
        }
        kvs.synchronize()
        meet()
    }

    /// Called on every change of the settings on this device (debounced 2 s).
    func localChange() {
        guard !applying else { return }
        localStamp = Date()
        pushTask?.cancel()
        pushTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self?.push()
        }
    }

    private func remote() -> (AppSettings, Date)? {
        guard let d = kvs.data(forKey: Self.key), let s = try? JSONDecoder().decode(AppSettings.self, from: d),
              let t = kvs.object(forKey: Self.stampKey) as? Date else { return nil }
        return (s, t)
    }

    private func push() {
        guard let m = model, !m.isDemoOnly else { return }
        guard let d = try? JSONEncoder().encode(m.settings), d.count < 900_000 else { return }   // the store holds 1 MB
        kvs.set(d, forKey: Self.key); kvs.set(localStamp ?? Date(), forKey: Self.stampKey); kvs.synchronize()
    }

    /// At start and when iCloud brings a change: take the newer settings, or send ours.
    func meet() {
        guard let m = model else { return }
        let r = remote()
        switch SettingsSync.step(local: m.settings, localStamp: localStamp, remote: r?.0, remoteStamp: r?.1) {
        case .nothing: break
        case .sendLocal: if !m.isDemoOnly { push() }
        case .takeRemote:
            guard let (s, t) = r else { return }
            applying = true
            m.takeSettingsFromCloud(SettingsSync.applying(s, onto: m.settings))
            localStamp = t
            applying = false
        }
    }
}
