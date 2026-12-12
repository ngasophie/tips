import XCTest
@testable import CountedCore

final class CountedCoreTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.firstWeekday = 2
        return c
    }()

    func day(_ y: Int, _ m: Int, _ d: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: d))! }

    func testTipOutRules() {
        XCTAssertEqual(TipOutRule.percentOfSales(3).amount(sales: 1040, card: 0, cash: 0), 31.2)
        XCTAssertEqual(TipOutRule.percentOfTips(10).amount(sales: 0, card: 100, cash: 50), 15)
        XCTAssertEqual(TipOutRule.fixed(20).amount(sales: 999, card: 1, cash: 1), 20)
        XCTAssertEqual(TipOutRule.none.amount(sales: 999, card: 100, cash: 100), 0)
    }

    func testShiftMathMatchesTheDesign() {
        let s = Shift(jobID: UUID(), date: day(2026, 12, 6), kind: .dinner, cardTips: 148, cashTips: 62, sales: 1040, tipOut: 31.2, hours: 6.5, wage: 5)
        XCTAssertEqual(s.grossTips, 210)
        XCTAssertEqual(s.netTips, 178.8)
        XCTAssertEqual(s.wages, 32.5)
        XCTAssertEqual(s.total, 211.3)
        XCTAssertEqual(s.perHour, 32.51)
    }

    func testPerHourIsNilWithoutHours() {
        XCTAssertNil(Shift(jobID: UUID(), date: day(2026, 1, 1), cashTips: 10).perHour)
    }

    func testSummaryAddsUp() {
        let j = UUID()
        let list = [Shift(jobID: j, date: day(2026, 1, 1), cardTips: 100, cashTips: 20, tipOut: 12, hours: 5, wage: 4),
                    Shift(jobID: j, date: day(2026, 1, 2), cardTips: 50, cashTips: 10.5, tipOut: 6, hours: 4, wage: 4)]
        let s = Ledger.summary(of: list)
        XCTAssertEqual(s.shifts, 2)
        XCTAssertEqual(s.gross, 180.5)
        XCTAssertEqual(s.net, 162.5)
        XCTAssertEqual(s.wages, 36)
        XCTAssertEqual(s.total, 198.5)
        XCTAssertEqual(s.hours, 9)
        XCTAssertEqual(s.perHour, 22.06)
    }

    func testWeekIntervalAndDayTotals() {
        let j = UUID()
        var l = Ledger(jobs: [Job(id: j, name: "A")])
        l.save(Shift(jobID: j, date: day(2026, 12, 1), cashTips: 100))   // Tuesday
        l.save(Shift(jobID: j, date: day(2026, 12, 6), cashTips: 40, tipOut: 4))   // Sunday, last day of the week
        l.save(Shift(jobID: j, date: day(2026, 12, 7), cashTips: 999))   // Monday, next week
        let week = cal.dateInterval(of: .weekOfYear, for: day(2026, 12, 3))!
        let totals = l.dayTotals(in: week, calendar: cal)
        XCTAssertEqual(totals.count, 7)
        XCTAssertEqual(totals[1].net, 100)
        XCTAssertEqual(totals[6].net, 36)
        XCTAssertEqual(l.summary(in: week).shifts, 2)
    }

    func testWeekdayAveragesAndBestShift() {
        let j = UUID()
        var l = Ledger(jobs: [Job(id: j, name: "A")])
        for (d, tips) in [(5, 250.0), (12, 280.0)] { l.save(Shift(jobID: j, date: day(2026, 12, d), kind: .dinner, cashTips: tips)) }   // Saturdays
        for (d, tips) in [(1, 100.0), (8, 130.0)] { l.save(Shift(jobID: j, date: day(2026, 12, d), kind: .lunch, cashTips: tips)) }      // Tuesdays
        l.save(Shift(jobID: j, date: day(2026, 12, 3), kind: .dinner, cashTips: 900))   // one lucky Thursday: below the minimum
        let range = DateInterval(start: day(2026, 12, 1), end: day(2026, 12, 31))
        let avgs = l.weekdayAverages(in: range, calendar: cal)
        XCTAssertEqual(avgs.first { $0.weekday == 7 }?.average, 265)
        XCTAssertEqual(avgs.first { $0.weekday == 3 }?.average, 115)
        let best = l.bestShift(in: range, calendar: cal)
        XCTAssertEqual(best?.weekday, 7)
        XCTAssertEqual(best?.kind, .dinner)
        XCTAssertEqual(best?.average, 265)
        XCTAssertEqual(best?.weakest?.average, 115)
        XCTAssertEqual(best?.multiple, 2.3)
    }

    func testBestShiftNeedsRepeatedShifts() {
        let j = UUID()
        var l = Ledger(jobs: [Job(id: j, name: "A")])
        l.save(Shift(jobID: j, date: day(2026, 12, 3), cashTips: 100))
        XCTAssertNil(l.bestShift(in: DateInterval(start: day(2026, 12, 1), end: day(2026, 12, 31)), calendar: cal))
    }

    func testPaceProjectsTheMonthEnd() {
        let j = UUID()
        var l = Ledger(jobs: [Job(id: j, name: "A")])
        l.save(Shift(jobID: j, date: day(2026, 12, 3), cashTips: 400))
        l.save(Shift(jobID: j, date: day(2026, 12, 10), cashTips: 600))
        l.save(Shift(jobID: j, date: day(2026, 12, 20), cashTips: 5000))   // after "today": ignored
        let pace = l.pace(goal: 3000, asOf: day(2026, 12, 10), calendar: cal)
        XCTAssertEqual(pace?.soFar, 1000)
        XCTAssertEqual(pace?.projected, 3100)   // 1000 / 10 days * 31
    }

    func testYearReportSplitsByJob() {
        let a = Job(name: "A"), b = Job(name: "B"), c = Job(name: "C")
        var l = Ledger(jobs: [a, b, c])
        l.save(Shift(jobID: a.id, date: day(2026, 3, 1), cardTips: 100, cashTips: 50, tipOut: 10))
        l.save(Shift(jobID: b.id, date: day(2026, 6, 1), cashTips: 70))
        l.save(Shift(jobID: a.id, date: day(2025, 12, 31), cashTips: 999))
        let r = l.yearReport(2026, calendar: cal)!
        XCTAssertEqual(r.total.net, 210)
        XCTAssertEqual(r.byJob.map(\.name), ["A", "B"])   // C has no shifts
        XCTAssertEqual(r.byJob[0].summary.cash, 50)
        XCTAssertEqual(r.byJob[0].summary.card, 100)
        XCTAssertEqual(r.byJob[0].summary.tipOut, 10)
    }

    func testDeletingAJobRemovesItsShiftsButNeverTheLastJob() {
        let a = Job(name: "A"), b = Job(name: "B")
        var l = Ledger(jobs: [a, b])
        l.save(Shift(jobID: a.id, date: day(2026, 1, 1)))
        l.save(Shift(jobID: b.id, date: day(2026, 1, 1)))
        l.delete(job: a.id)
        XCTAssertEqual(l.jobs.map(\.name), ["B"])
        XCTAssertEqual(l.shifts.count, 1)
        l.delete(job: b.id)
        XCTAssertEqual(l.jobs.count, 1)
    }

    func testSaveReplacesAnExistingShift() {
        let j = UUID()
        var l = Ledger(jobs: [Job(id: j, name: "A")])
        var s = Shift(jobID: j, date: day(2026, 1, 1), cashTips: 10)
        l.save(s)
        s.cashTips = 25
        l.save(s)
        XCTAssertEqual(l.shifts.count, 1)
        XCTAssertEqual(l.shifts[0].cashTips, 25)
    }

    func testCSVRoundTripKeepsQuotedNotes() {
        let a = Job(name: "Blue Door, Downtown", wage: 5)
        var l = Ledger(jobs: [a])
        l.save(Shift(jobID: a.id, date: day(2026, 12, 6), kind: .dinner, cardTips: 148, cashTips: 62.5, sales: 1040, tipOut: 31.2, hours: 6.5, wage: 5, note: "Party of 12, \"big\" tip"))
        let text = CSV.export(l, calendar: cal)
        var other = Ledger(jobs: [])
        let r = CSV.importShifts(text, into: &other, calendar: cal)
        XCTAssertEqual(r, CSV.ImportResult(added: 1, skipped: 0))
        XCTAssertEqual(other.jobs.map(\.name), ["Blue Door, Downtown"])
        let s = other.shifts[0]
        XCTAssertEqual(s.cashTips, 62.5)
        XCTAssertEqual(s.tipOut, 31.2)
        XCTAssertEqual(s.kind, .dinner)
        XCTAssertEqual(s.note, "Party of 12, \"big\" tip")
        XCTAssertEqual(s.date, day(2026, 12, 6))
    }

    func testCSVImportFromAnotherTrackerAndBadRows() {
        let text = "Date,Card,Cash,Hours\r\n2026-11-02,\"$80.50\",20,5\r\nnot a date,1,1,1\r\n2026-11-03,10,5,4\r\n"
        var l = Ledger()
        let r = CSV.importShifts(text, into: &l, calendar: cal)
        XCTAssertEqual(r, CSV.ImportResult(added: 2, skipped: 1))
        XCTAssertEqual(l.jobs.count, 1)   // rows without a job go to the existing job
        XCTAssertEqual(l.shifts[0].cardTips, 80.5)
        XCTAssertEqual(l.shifts[1].hours, 4)
    }

    func testCSVWithoutDateColumnImportsNothing() {
        var l = Ledger()
        XCTAssertEqual(CSV.importShifts("a,b\n1,2\n", into: &l, calendar: cal), CSV.ImportResult(added: 0, skipped: 1))
        XCTAssertTrue(l.shifts.isEmpty)
    }

    func testLedgerSurvivesJSON() throws {
        let l = Demo.ledger(today: day(2026, 12, 11), calendar: cal)
        let back = try JSONDecoder().decode(Ledger.self, from: JSONEncoder().encode(l))
        XCTAssertEqual(back, l)
        XCTAssertGreaterThan(l.shifts.count, 60)
    }
}

final class SyncTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    func at(_ s: Double) -> Date { t0.addingTimeInterval(s) }

    func ledger(_ job: Job) -> Ledger { Ledger(jobs: [job]) }

    func testNewestVersionOfAShiftWins() {
        let job = Job(name: "A")
        var a = ledger(job), b = ledger(job)
        let s = Shift(jobID: job.id, date: at(0), cashTips: 10)
        a.save(s, now: at(1))
        var edited = s; edited.cashTips = 99
        b.save(edited, now: at(5))
        XCTAssertEqual(a.merged(with: b).shifts[0].cashTips, 99)
        XCTAssertEqual(b.merged(with: a).shifts[0].cashTips, 99)
    }

    func testShiftsAddedOnTwoDevicesBothSurvive() {
        let job = Job(name: "A")
        var a = ledger(job), b = ledger(job)
        a.save(Shift(jobID: job.id, date: at(0), cashTips: 1), now: at(1))
        b.save(Shift(jobID: job.id, date: at(10), cashTips: 2), now: at(2))
        XCTAssertEqual(a.merged(with: b).shifts.count, 2)
        XCTAssertEqual(a.merged(with: b), b.merged(with: a))
    }

    func testARemovalBeatsAnOlderCopyButNotANewerEdit() {
        let job = Job(name: "A")
        var a = ledger(job)
        let s = Shift(jobID: job.id, date: at(0), cashTips: 10)
        a.save(s, now: at(1))
        var b = a
        a.delete(shift: s.id, now: at(5))
        XCTAssertTrue(a.merged(with: b).shifts.isEmpty)
        XCTAssertTrue(b.merged(with: a).shifts.isEmpty)
        var edited = s; edited.cashTips = 50
        b.save(edited, now: at(9))   // edited after the removal
        XCTAssertEqual(a.merged(with: b).shifts.count, 1)
    }

    func testDeletingAJobOnOneDeviceRemovesItsShiftsEverywhere() {
        let a1 = Job(name: "A"), b1 = Job(name: "B")
        var x = Ledger(jobs: [a1, b1])
        x.save(Shift(jobID: b1.id, date: at(0), cashTips: 5), now: at(1))
        var y = x
        x.delete(job: b1.id, now: at(4))
        let m = y.merged(with: x)
        XCTAssertEqual(m.jobs.map(\.name), ["A"])
        XCTAssertTrue(m.shifts.isEmpty)
        y.settings.reminderMinutes = 60
        XCTAssertEqual(y.merged(with: x).settings.reminderMinutes, 60)   // reminder stays per device
    }

    func testGoalFromTheNewerDeviceWins() {
        let job = Job(name: "A")
        var a = ledger(job), b = ledger(job)
        a.setGoal(1000, now: at(1))
        b.setGoal(2000, now: at(2))
        XCTAssertEqual(a.merged(with: b).settings.monthlyGoal, 2000)
        XCTAssertEqual(b.merged(with: a).settings.monthlyGoal, 2000)
    }

    func testOldDataWithoutNewFieldsStillDecodes() throws {
        let id = UUID().uuidString, jid = UUID().uuidString
        let json = #"{"jobs":[{"id":"\#(jid)","name":"A","wage":5,"tipOut":{"none":{}}}],"shifts":[{"id":"\#(id)","jobID":"\#(jid)","date":700000000,"kind":"dinner","cardTips":10,"cashTips":5,"sales":0,"tipOut":0,"hours":4,"wage":5,"note":""}],"settings":{}}"#
        let l = try JSONDecoder().decode(Ledger.self, from: Data(json.utf8))
        XCTAssertEqual(l.shifts[0].position, "")
        XCTAssertEqual(l.jobs[0].positions, [])
    }

    func testWidgetSnapshotCountsTheCurrentWeekAndMonth() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!; cal.firstWeekday = 2
        let job = Job(name: "A", wage: 5)
        var l = ledger(job)
        func day(_ d: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: d))! }
        l.save(Shift(jobID: job.id, date: day(8), cashTips: 100, hours: 5, wage: 5))
        l.save(Shift(jobID: job.id, date: day(2), cashTips: 50))   // earlier week, same month
        l.setGoal(3000)
        let snap = l.widgetSnapshot(now: day(10), calendar: cal, isPro: true, currencyCode: "USD")
        XCTAssertEqual(snap.weekNet, 100)
        XCTAssertEqual(snap.weekPerHour, 25)
        XCTAssertEqual(snap.monthNet, 150)
        XCTAssertEqual(snap.monthGoal, 3000)
    }
}
