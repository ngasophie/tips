import Foundation

/// Sample data for screenshots and the `-demo` launch argument. Deterministic for a given date.
public enum Demo {
    public static func ledger(today: Date, calendar: Calendar) -> Ledger {
        let bistro = Job(name: "Blue Door Bistro", wage: 5, tipOut: .percentOfSales(3))
        let tap = Job(name: "Harbor Tap", wage: 7.25, tipOut: .percentOfTips(10))
        var ledger = Ledger(jobs: [bistro, tap])
        ledger.settings.monthlyGoal = 3600
        // Average net tips per weekday (1 = Sunday) for a dinner shift.
        let base: [Int: Double] = [1: 162, 2: 0, 3: 118, 4: 96, 5: 124, 6: 219, 7: 264]
        var rng = SplitMix(seed: 7)
        let start = calendar.startOfDay(for: today)
        for back in 0..<150 {
            let day = calendar.date(byAdding: .day, value: -back, to: start)!
            let weekday = calendar.component(.weekday, from: day)
            guard let mean = base[weekday], mean > 0 else { continue }
            if rng.unit() < 0.18 { continue }
            let net = mean * (0.8 + 0.4 * rng.unit())
            let lunch = weekday == 3 || weekday == 5
            let hours = lunch ? 5.0 : 6.5
            let sales = (net / 0.17 / 10).rounded() * 10
            let tipOut = bistro.tipOut.amount(sales: sales, card: 0, cash: 0)
            let gross = net + tipOut
            let cash = Money.round(gross * 0.3)
            ledger.shifts.append(Shift(jobID: bistro.id, date: day, kind: lunch ? .lunch : .dinner,
                                       cardTips: Money.round(gross - cash), cashTips: cash, sales: sales, tipOut: tipOut,
                                       hours: hours, wage: bistro.wage))
        }
        return ledger
    }
}

struct SplitMix {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
}
