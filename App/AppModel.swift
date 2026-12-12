import SwiftUI
import Observation
import CountedCore

enum AppTab: Int { case week, month, insights, year }

/// What the log sheet opens: a new shift, or one to edit.
struct LogTarget: Identifiable {
    let id = UUID()
    var shift: Shift?
}

@MainActor
@Observable
final class AppModel {
    private(set) var ledger: Ledger
    var tab: AppTab = .week
    var showsPaywall = false
    var showsSettings = false
    var logTarget: LogTarget?
    let pro = ProStore(apiKey: Bundle.main.object(forInfoDictionaryKey: "RevenueCatAPIKey") as? String)
    @ObservationIgnored private let cloud = CloudSync()
    private(set) var syncStatus: CloudSync.Status = .off
    /// Whether Pro users want iCloud sync; on by default.
    var syncEnabled: Bool = UserDefaults.standard.object(forKey: "syncEnabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(syncEnabled, forKey: "syncEnabled"); updateSync() }
    }
    @ObservationIgnored private var isDebugData = false
    let calendar = Calendar.current

    @ObservationIgnored private let store: LedgerStore
    @ObservationIgnored private let notifier = Notifier()

    var isPro: Bool { pro.isPro }

    init() {
        var store = LedgerStore()
        var ledger = store.load() ?? Ledger()
        var debugData = false
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-demo") || args.contains("-empty") {
            // Launch arguments use their own file so they never touch real data.
            store = LedgerStore(fileName: "debug-ledger.json")
            debugData = true
            ledger = args.contains("-demo") ? Demo.ledger(today: Date(), calendar: .current) : Ledger()
        }
        #endif
        self.store = store
        self.ledger = ledger
        self.isDebugData = debugData
        #if DEBUG
        let args2 = ProcessInfo.processInfo.arguments
        if args2.contains("-pro") { pro.forcePro(true) }
        if let i = args2.firstIndex(of: "-tab"), i + 1 < args2.count, let n = Int(args2[i + 1]), let t = AppTab(rawValue: n) { tab = t }
        showsPaywall = args2.contains("-paywall")
        showsSettings = args2.contains("-settings")
        if args2.contains("-log") { logTarget = LogTarget(shift: nil) }
        #endif
    }

    func start() {
        pro.onChange = { [weak self] _ in self?.proChanged() }
        pro.start()
        cloud.onRemoteChange = { [weak self] merged in
            guard let self else { return }
            ledger = merged
            store.save(merged)
            publishWidget()
            syncStatus = cloud.status
        }
        publishWidget()
        updateSync()
    }

    private func proChanged() {
        publishWidget()
        updateSync()
    }

    /// Starts or stops iCloud sync: Pro, switched on, and not a debug data set.
    private func updateSync() {
        if isPro && syncEnabled && !isDebugData {
            cloud.start { [weak self] in self?.ledger ?? Ledger() }
            cloud.push(ledger)
        } else {
            cloud.stop()
        }
        syncStatus = cloud.status
    }

    private func publishWidget() {
        guard !isDebugData else { return }
        WidgetBridge.publish(ledger.widgetSnapshot(now: Date(), calendar: calendar, isPro: isPro, currencyCode: Double.currencyCode))
    }

    // MARK: Periods

    /// The week or month that is `offset` periods from now (0 = this one, -1 = the one before).
    func interval(_ component: Calendar.Component, offset: Int) -> DateInterval {
        let base = calendar.date(byAdding: component, value: offset, to: Date()) ?? Date()
        let unit: Calendar.Component = component == .weekOfYear ? .weekOfYear : .month
        return calendar.dateInterval(of: unit, for: base) ?? DateInterval(start: base, duration: 86_400)
    }

    /// The last 90 days including today, for Insights.
    var lastNinetyDays: DateInterval {
        let start = calendar.startOfDay(for: Date())
        return DateInterval(start: calendar.date(byAdding: .day, value: -89, to: start)!,
                            end: calendar.date(byAdding: .day, value: 1, to: start)!)
    }

    // MARK: Changes

    private func commit() {
        store.save(ledger)
        publishWidget()
        if isPro && syncEnabled && !isDebugData { cloud.push(ledger); syncStatus = cloud.status }
    }

    func save(_ shift: Shift) { ledger.save(shift); commit() }
    func delete(shift id: UUID) { ledger.delete(shift: id); commit() }

    func save(job: Job) { ledger.save(job: job); commit() }

    func delete(job id: UUID) { ledger.delete(job: id); commit() }

    func setGoal(_ goal: Double?) { ledger.setGoal(goal); commit() }

    func setReminder(minutes: Int?) async {
        if minutes != nil, await notifier.requestAuthorization() == false {
            ledger.settings.reminderMinutes = nil
            commit()
            return
        }
        ledger.settings.reminderMinutes = minutes
        commit()
        await notifier.schedule(minutes: minutes)
    }

    func importCSV(_ text: String) -> CSV.ImportResult {
        let result = CSV.importShifts(text, into: &ledger, calendar: calendar)
        commit()
        return result
    }

    func eraseEverything() async {
        store.erase()
        ledger = Ledger()
        await notifier.schedule(minutes: nil)
    }

    // MARK: Pro

    /// Runs `action` for Pro users and opens the paywall for everyone else.
    func requirePro(_ action: () -> Void) {
        if isPro { action() } else { showsPaywall = true }
    }

    /// Whether another job can be added.
    var canAddJob: Bool { isPro || ledger.jobs.count < 1 }

    /// Writes the year report as PDF and CSV into the temporary folder and returns their URLs.
    func makeExport(year: Int) -> (pdf: URL, csv: URL)? {
        guard let report = ledger.yearReport(year, calendar: calendar),
              let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1)),
              let end = calendar.date(from: DateComponents(year: year + 1, month: 1, day: 1)) else { return nil }
        let dir = FileManager.default.temporaryDirectory
        let pdf = dir.appendingPathComponent("Counted tips \(year).pdf")
        let csv = dir.appendingPathComponent("Counted shifts \(year).csv")
        let csvText = CSV.export(ledger, shifts: ledger.shifts(from: start, to: end), calendar: calendar)
        do {
            try ReportPDF.data(report: report).write(to: pdf, options: .atomic)
            try csvText.write(to: csv, atomically: true, encoding: .utf8)
        } catch { return nil }
        return (pdf, csv)
    }
}
