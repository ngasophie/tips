import Foundation
import CountedCore

/// Keeps shifts in step between a person's devices through iCloud key-value storage.
///
/// The whole ledger is stored compressed under one key. Each device merges the other copy into its
/// own (see `Ledger.merged(with:)`), so changes made on two devices at once are both kept.
/// iCloud allows about 1 MB per app, which holds many years of shifts once compressed.
@MainActor
final class CloudSync {
    enum Status: Equatable { case off, ready, tooLarge }

    private static let key = "ledger.v1"
    private static let limit = 900_000
    private let store = NSUbiquitousKeyValueStore.default
    private var observer: NSObjectProtocol?

    /// Called with the merged ledger when another device's copy brought changes.
    var onRemoteChange: ((Ledger) -> Void)?
    private(set) var status: Status = .off
    private var local: () -> Ledger = { Ledger() }

    func start(local: @escaping () -> Ledger) {
        self.local = local
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: store, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.pull() }
        }
        store.synchronize()
        pull()
    }

    func stop() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        status = .off
    }

    /// Writes the current ledger to iCloud.
    func push(_ ledger: Ledger) {
        guard observer != nil, let data = try? JSONEncoder().encode(ledger),
              let packed = try? (data as NSData).compressed(using: .zlib) as Data else { return }
        guard packed.count <= Self.limit else { status = .tooLarge; return }
        status = .ready
        store.set(packed, forKey: Self.key)
        store.synchronize()
    }

    private func pull() {
        guard let packed = store.data(forKey: Self.key),
              let data = try? (packed as NSData).decompressed(using: .zlib) as Data,
              let remote = try? JSONDecoder().decode(Ledger.self, from: data) else { push(local()); return }
        let mine = local()
        let merged = mine.merged(with: remote)
        status = .ready
        if merged != mine { onRemoteChange?(merged) }
        if merged != remote { push(merged) }
    }
}
