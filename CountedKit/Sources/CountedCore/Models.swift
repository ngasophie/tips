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
    /// Roles at this job, e.g. "Server" and "Bartender", offered when logging a shift.
    public var positions: [String]
    /// When this job was last changed; used to merge copies from several devices.
    public var modified: Date

    public init(id: UUID = UUID(), name: String, wage: Double = 0, tipOut: TipOutRule = .none,
                positions: [String] = [], modified: Date = .distantPast) {
        self.id = id
        self.name = name
        self.wage = wage
        self.tipOut = tipOut
        self.positions = positions
        self.modified = modified
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        wage = try c.decodeIfPresent(Double.self, forKey: .wage) ?? 0
        tipOut = try c.decodeIfPresent(TipOutRule.self, forKey: .tipOut) ?? .none
        positions = try c.decodeIfPresent([String].self, forKey: .positions) ?? []
        modified = try c.decodeIfPresent(Date.self, forKey: .modified) ?? .distantPast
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
    /// The role worked this shift, empty when the job has no positions.
    public var position: String
    /// When this shift was last changed; used to merge copies from several devices.
    public var modified: Date

    public init(id: UUID = UUID(), jobID: UUID, date: Date, kind: ShiftKind = .other,
                cardTips: Double = 0, cashTips: Double = 0, sales: Double = 0, tipOut: Double = 0,
                hours: Double = 0, wage: Double = 0, note: String = "", position: String = "",
                modified: Date = .distantPast) {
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
        self.position = position
        self.modified = modified
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        jobID = try c.decode(UUID.self, forKey: .jobID)
        date = try c.decode(Date.self, forKey: .date)
        kind = try c.decodeIfPresent(ShiftKind.self, forKey: .kind) ?? .other
        cardTips = try c.decodeIfPresent(Double.self, forKey: .cardTips) ?? 0
        cashTips = try c.decodeIfPresent(Double.self, forKey: .cashTips) ?? 0
        sales = try c.decodeIfPresent(Double.self, forKey: .sales) ?? 0
        tipOut = try c.decodeIfPresent(Double.self, forKey: .tipOut) ?? 0
        hours = try c.decodeIfPresent(Double.self, forKey: .hours) ?? 0
        wage = try c.decodeIfPresent(Double.self, forKey: .wage) ?? 0
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        position = try c.decodeIfPresent(String.self, forKey: .position) ?? ""
        modified = try c.decodeIfPresent(Date.self, forKey: .modified) ?? .distantPast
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
    /// When the goal was last changed, to merge copies from several devices.
    public var modified: Date

    public init(monthlyGoal: Double? = nil, reminderMinutes: Int? = nil, modified: Date = .distantPast) {
        self.monthlyGoal = monthlyGoal
        self.reminderMinutes = reminderMinutes
        self.modified = modified
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        monthlyGoal = try c.decodeIfPresent(Double.self, forKey: .monthlyGoal)
        reminderMinutes = try c.decodeIfPresent(Int.self, forKey: .reminderMinutes)
        modified = try c.decodeIfPresent(Date.self, forKey: .modified) ?? .distantPast
    }
}

public struct Ledger: Codable, Equatable, Sendable {
    public var jobs: [Job]
    public var shifts: [Shift]
    public var settings: Settings
    /// Ids of removed shifts and jobs with the time they were removed, so a removal made on one
    /// device is not undone when another device syncs an older copy.
    public var deleted: [UUID: Date]

    public init(jobs: [Job] = [Job(name: "My job")], shifts: [Shift] = [], settings: Settings = Settings(), deleted: [UUID: Date] = [:]) {
        self.jobs = jobs
        self.shifts = shifts
        self.settings = settings
        self.deleted = deleted
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        jobs = try c.decodeIfPresent([Job].self, forKey: .jobs) ?? [Job(name: "My job")]
        shifts = try c.decodeIfPresent([Shift].self, forKey: .shifts) ?? []
        settings = try c.decodeIfPresent(Settings.self, forKey: .settings) ?? Settings()
        deleted = try c.decodeIfPresent([UUID: Date].self, forKey: .deleted) ?? [:]
    }

    public func job(_ id: UUID) -> Job? { jobs.first { $0.id == id } }
    public func jobName(_ id: UUID) -> String { job(id)?.name ?? "Deleted job" }

    public mutating func save(_ shift: Shift, now: Date = Date()) {
        var s = shift
        s.modified = now
        deleted[s.id] = nil
        if let i = shifts.firstIndex(where: { $0.id == s.id }) { shifts[i] = s } else { shifts.append(s) }
    }

    public mutating func save(job: Job, now: Date = Date()) {
        var j = job
        j.modified = now
        deleted[j.id] = nil
        if let i = jobs.firstIndex(where: { $0.id == j.id }) { jobs[i] = j } else { jobs.append(j) }
    }

    public mutating func delete(shift id: UUID, now: Date = Date()) {
        shifts.removeAll { $0.id == id }
        deleted[id] = now
    }

    /// Removes a job and its shifts. The last job cannot be removed.
    public mutating func delete(job id: UUID, now: Date = Date()) {
        guard jobs.count > 1 else { return }
        for s in shifts where s.jobID == id { deleted[s.id] = now }
        jobs.removeAll { $0.id == id }
        shifts.removeAll { $0.jobID == id }
        deleted[id] = now
    }

    public mutating func setGoal(_ goal: Double?, now: Date = Date()) {
        settings.monthlyGoal = goal
        settings.modified = now
    }
}
