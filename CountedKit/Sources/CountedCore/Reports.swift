import Foundation

/// Totals over any set of shifts.
public struct Summary: Equatable, Sendable {
    public var shifts = 0
    public var cash = 0.0
    public var card = 0.0
    public var tipOut = 0.0
    public var hours = 0.0
    public var wages = 0.0

    public init() {}

    public var gross: Double { Money.round(cash + card) }
    public var net: Double { Money.round(gross - tipOut) }
    public var total: Double { Money.round(net + wages) }
    public var perHour: Double? { hours > 0 ? Money.round(total / hours) : nil }
}

public struct DayTotal: Equatable, Identifiable, Sendable {
    public var date: Date
    public var net: Double
    public var id: Date { date }
}

public struct WeekdayAverage: Equatable, Identifiable, Sendable {
    /// Calendar weekday, 1 = Sunday.
    public var weekday: Int
    public var average: Double
    public var shifts: Int
    public var id: Int { weekday }
}

public struct BestShift: Equatable, Sendable {
    public var weekday: Int
    public var kind: ShiftKind
    public var average: Double
    public var count: Int
    /// The weakest repeated shift pattern, for the comparison line. Nil with only one pattern.
    public var weakest: (weekday: Int, kind: ShiftKind, average: Double)?

    public static func == (a: BestShift, b: BestShift) -> Bool {
        a.weekday == b.weekday && a.kind == b.kind && a.average == b.average && a.count == b.count
    }

    public var multiple: Double? {
        guard let w = weakest, w.average > 0 else { return nil }
        return (average / w.average * 10).rounded() / 10
    }
}

public struct Pace: Equatable, Sendable {
    public var goal: Double
    public var soFar: Double
    public var projected: Double
}

public struct YearReport: Equatable, Sendable {
    public var year: Int
    public var total: Summary
    public var byJob: [(name: String, summary: Summary)]

    public static func == (a: YearReport, b: YearReport) -> Bool {
        a.year == b.year && a.total == b.total && a.byJob.map(\.name) == b.byJob.map(\.name) && a.byJob.map(\.summary) == b.byJob.map(\.summary)
    }
}

public extension Ledger {
    static func summary(of shifts: [Shift]) -> Summary {
        var s = Summary()
        for x in shifts {
            s.shifts += 1
            s.cash += x.cashTips
            s.card += x.cardTips
            s.tipOut += x.tipOut
            s.hours += x.hours
            s.wages += x.wages
        }
        s.cash = Money.round(s.cash); s.card = Money.round(s.card); s.tipOut = Money.round(s.tipOut)
        s.hours = (s.hours * 100).rounded() / 100; s.wages = Money.round(s.wages)
        return s
    }

    /// Shifts with `from <= date < to`, newest first.
    func shifts(from: Date, to: Date) -> [Shift] {
        shifts.filter { $0.date >= from && $0.date < to }.sorted { $0.date > $1.date }
    }

    func shifts(in interval: DateInterval) -> [Shift] { shifts(from: interval.start, to: interval.end) }

    func summary(in interval: DateInterval) -> Summary { Self.summary(of: shifts(in: interval)) }

    /// One entry per calendar day in the interval, zero when nothing was logged.
    func dayTotals(in interval: DateInterval, calendar: Calendar) -> [DayTotal] {
        var result: [DayTotal] = []
        var day = calendar.startOfDay(for: interval.start)
        while day < interval.end {
            let next = calendar.date(byAdding: .day, value: 1, to: day)!
            let net = shifts(from: day, to: next).reduce(0) { $0 + $1.netTips }
            result.append(DayTotal(date: day, net: Money.round(net)))
            day = next
        }
        return result
    }

    /// Average net tips per shift for each weekday that has shifts.
    func weekdayAverages(in interval: DateInterval, calendar: Calendar) -> [WeekdayAverage] {
        let grouped = Dictionary(grouping: shifts(in: interval)) { calendar.component(.weekday, from: $0.date) }
        return grouped.map { weekday, list in
            WeekdayAverage(weekday: weekday, average: Money.round(list.reduce(0) { $0 + $1.netTips } / Double(list.count)), shifts: list.count)
        }.sorted { $0.weekday < $1.weekday }
    }

    /// The weekday and shift type with the highest average. A pattern needs at least `minimum`
    /// shifts, so one lucky night does not win.
    func bestShift(in interval: DateInterval, calendar: Calendar, minimum: Int = 2) -> BestShift? {
        struct Key: Hashable { var weekday: Int; var kind: ShiftKind }
        let grouped = Dictionary(grouping: shifts(in: interval)) { Key(weekday: calendar.component(.weekday, from: $0.date), kind: $0.kind) }
        let rows = grouped.filter { $0.value.count >= minimum }.map { key, list in
            (key: key, average: list.reduce(0) { $0 + $1.netTips } / Double(list.count), count: list.count)
        }.sorted { $0.average > $1.average }
        guard let best = rows.first else { return nil }
        var result = BestShift(weekday: best.key.weekday, kind: best.key.kind, average: Money.round(best.average), count: best.count, weakest: nil)
        if rows.count > 1, let low = rows.last {
            result.weakest = (low.key.weekday, low.key.kind, Money.round(low.average))
        }
        return result
    }

    /// Net tips so far this month and the month-end total at the current pace.
    func pace(goal: Double, asOf date: Date, calendar: Calendar) -> Pace? {
        guard let month = calendar.dateInterval(of: .month, for: date) else { return nil }
        let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date))!
        let soFar = Money.round(shifts(from: month.start, to: end).reduce(0) { $0 + $1.netTips })
        let elapsed = Double(calendar.component(.day, from: date))
        let days = Double(calendar.range(of: .day, in: .month, for: date)?.count ?? 30)
        return Pace(goal: goal, soFar: soFar, projected: Money.round(soFar / elapsed * days))
    }

    func yearReport(_ year: Int, calendar: Calendar) -> YearReport? {
        guard let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1)),
              let end = calendar.date(from: DateComponents(year: year + 1, month: 1, day: 1)) else { return nil }
        let list = shifts(from: start, to: end)
        let byJob = jobs.map { job in (name: job.name, summary: Self.summary(of: list.filter { $0.jobID == job.id })) }
            .filter { $0.summary.shifts > 0 }
        return YearReport(year: year, total: Self.summary(of: list), byJob: byJob)
    }
}
