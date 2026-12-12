import Foundation

public extension Ledger {
    /// Combines this ledger with a copy from another device. Each shift and job keeps whichever
    /// version was changed last, and a removal wins over an older copy of the same item, so the
    /// result is the same whichever device merges first.
    func merged(with other: Ledger) -> Ledger {
        var tombstones = deleted
        for (id, date) in other.deleted where date > (tombstones[id] ?? .distantPast) { tombstones[id] = date }

        func pick<T: Identifiable>(_ a: [T], _ b: [T], modified: (T) -> Date) -> [T] where T.ID == UUID {
            var result: [UUID: T] = [:]
            for item in a + b {
                if let existing = result[item.id], modified(existing) >= modified(item) { continue }
                result[item.id] = item
            }
            return result.values.filter { item in
                guard let removed = tombstones[item.id] else { return true }
                return modified(item) > removed
            }.sorted { $0.id.uuidString < $1.id.uuidString }
        }

        var jobs = pick(self.jobs, other.jobs, modified: \.modified)
        if jobs.isEmpty { jobs = self.jobs.isEmpty ? other.jobs : self.jobs }
        let known = Set(jobs.map(\.id))
        let shifts = pick(self.shifts, other.shifts, modified: \.modified).filter { known.contains($0.jobID) }
        let settings = other.settings.modified > self.settings.modified ? other.settings : self.settings
        // Reminder time is a per-device choice, so keep this device's own.
        var merged = Ledger(jobs: jobs, shifts: shifts, settings: settings, deleted: tombstones)
        merged.settings.reminderMinutes = self.settings.reminderMinutes
        // Forget removals older than a year: no device will still hold the item.
        let cutoff = Date().addingTimeInterval(-365 * 86_400)
        merged.deleted = merged.deleted.filter { $0.value > cutoff }
        return merged
    }
}

/// What the widget shows, computed by the app and shared through the App Group.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public var updated: Date
    public var isPro: Bool
    public var weekNet: Double
    public var weekPerHour: Double?
    public var weekShifts: Int
    public var monthNet: Double
    public var monthGoal: Double?
    public var currencyCode: String

    public init(updated: Date, isPro: Bool, weekNet: Double, weekPerHour: Double?, weekShifts: Int,
                monthNet: Double, monthGoal: Double?, currencyCode: String) {
        self.updated = updated
        self.isPro = isPro
        self.weekNet = weekNet
        self.weekPerHour = weekPerHour
        self.weekShifts = weekShifts
        self.monthNet = monthNet
        self.monthGoal = monthGoal
        self.currencyCode = currencyCode
    }

    public static let sample = WidgetSnapshot(updated: Date(), isPro: true, weekNet: 958, weekPerHour: 33.6, weekShifts: 5,
                                              monthNet: 1412, monthGoal: 3600, currencyCode: "USD")
}

public extension Ledger {
    func widgetSnapshot(now: Date, calendar: Calendar, isPro: Bool, currencyCode: String) -> WidgetSnapshot {
        let week = calendar.dateInterval(of: .weekOfYear, for: now) ?? DateInterval(start: now, duration: 7 * 86_400)
        let month = calendar.dateInterval(of: .month, for: now) ?? DateInterval(start: now, duration: 30 * 86_400)
        let w = summary(in: week)
        return WidgetSnapshot(updated: now, isPro: isPro, weekNet: w.net, weekPerHour: w.perHour, weekShifts: w.shifts,
                              monthNet: summary(in: month).net, monthGoal: settings.monthlyGoal, currencyCode: currencyCode)
    }
}
