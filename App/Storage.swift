import Foundation
import CountedCore

/// Saves the ledger as one JSON file in Application Support.
struct LedgerStore {
    private let url: URL

    init(fileName: String = "ledger.json") {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent(fileName)
    }

    func load() -> Ledger? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Ledger.self, from: data)
    }

    func save(_ ledger: Ledger) {
        guard let data = try? JSONEncoder().encode(ledger) else { return }
        try? data.write(to: url, options: .atomic)
    }

    func erase() { try? FileManager.default.removeItem(at: url) }
}
