import Foundation

public enum Money {
    /// Rounds to cents so stored amounts do not carry floating point noise.
    public static func round(_ value: Double) -> Double { (value * 100).rounded() / 100 }
}

/// How a job takes tip-out from a shift.
public enum TipOutRule: Codable, Equatable, Sendable {
    case none
    case percentOfSales(Double)
    case percentOfTips(Double)
    case fixed(Double)

    public func amount(sales: Double, card: Double, cash: Double) -> Double {
        switch self {
        case .none: return 0
        case .percentOfSales(let p): return Money.round(sales * p / 100)
        case .percentOfTips(let p): return Money.round((card + cash) * p / 100)
        case .fixed(let a): return Money.round(a)
        }
    }
}

public struct Job: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    /// Base hourly wage before tips. Zero when the job pays no wage.
    public var wage: Double
    public var tipOut: TipOutRule

    public init(id: UUID = UUID(), name: String, wage: Double = 0, tipOut: TipOutRule = .none) {
        self.id = id
        self.name = name
        self.wage = wage
        self.tipOut = tipOut
    }
}

public enum ShiftKind: String, Codable, CaseIterable, Sendable {
    case lunch, dinner, other
}

public struct Shift: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var jobID: UUID
    public var date: Date
    public var kind: ShiftKind
    public var cardTips: Double
    public var cashTips: Double
    /// Total sales rung in, used for tip-out. Zero when not tracked.
    public var sales: Double
    public var tipOut: Double
    public var hours: Double
    /// The wage at the time of the shift, so later wage changes do not rewrite history.
    public var wage: Double
    public var note: String

    public init(id: UUID = UUID(), jobID: UUID, date: Date, kind: ShiftKind = .other,
                cardTips: Double = 0, cashTips: Double = 0, sales: Double = 0, tipOut: Double = 0,
                hours: Double = 0, wage: Double = 0, note: String = "") {
        self.id = id
        self.jobID = jobID
        self.date = date
        self.kind = kind
        self.cardTips = cardTips
        self.cashTips = cashTips
        self.sales = sales
        self.tipOut = tipOut
        self.hours = hours
        self.wage = wage
        self.note = note
    }

    public var grossTips: Double { Money.round(cardTips + cashTips) }
    /// Tips kept after tip-out.
    public var netTips: Double { Money.round(grossTips - tipOut) }
    public var wages: Double { Money.round(hours * wage) }
    public var total: Double { Money.round(netTips + wages) }
    /// Tips plus wage per hour worked, or nil when no hours were logged.
    public var perHour: Double? { hours > 0 ? Money.round(total / hours) : nil }
}

public struct Settings: Codable, Equatable, Sendable {
    public var monthlyGoal: Double?
    /// Minutes after midnight for the daily reminder, or nil when it is off.
    public var reminderMinutes: Int?

    public init(monthlyGoal: Double? = nil, reminderMinutes: Int? = nil) {
        self.monthlyGoal = monthlyGoal
        self.reminderMinutes = reminderMinutes
    }
}

public struct Ledger: Codable, Equatable, Sendable {
    public var jobs: [Job]
    public var shifts: [Shift]
    public var settings: Settings

    public init(jobs: [Job] = [Job(name: "My job")], shifts: [Shift] = [], settings: Settings = Settings()) {
        self.jobs = jobs
        self.shifts = shifts
        self.settings = settings
    }

    public func job(_ id: UUID) -> Job? { jobs.first { $0.id == id } }
    public func jobName(_ id: UUID) -> String { job(id)?.name ?? "Deleted job" }

    public mutating func save(_ shift: Shift) {
        if let i = shifts.firstIndex(where: { $0.id == shift.id }) { shifts[i] = shift } else { shifts.append(shift) }
    }

    public mutating func delete(shift id: UUID) { shifts.removeAll { $0.id == id } }

    /// Removes a job and its shifts. The last job cannot be removed.
    public mutating func delete(job id: UUID) {
        guard jobs.count > 1 else { return }
        jobs.removeAll { $0.id == id }
        shifts.removeAll { $0.jobID == id }
    }
}
