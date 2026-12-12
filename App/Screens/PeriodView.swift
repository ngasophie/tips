import SwiftUI
import Charts
import CountedCore

/// The Week and Month tabs: a total, a chart by day and the list of shifts.
struct PeriodView: View {
    enum Period { case week, month }

    let period: Period
    @Environment(AppModel.self) private var model
    /// 0 = this period, -1 = the one before.
    @State private var offset = 0

    private var component: Calendar.Component { period == .week ? .weekOfYear : .month }
    private var interval: DateInterval { model.interval(component, offset: offset) }

    private var title: String {
        let start = interval.start, last = interval.end.addingTimeInterval(-1)
        switch period {
        case .week:
            return "\(start.formatted(.dateTime.month(.abbreviated).day())) – \(last.formatted(.dateTime.month(.abbreviated).day()))"
        case .month:
            return start.formatted(.dateTime.month(.wide).year())
        }
    }

    var body: some View {
        let shifts = model.ledger.shifts(in: interval)
        let summary = Ledger.summary(of: shifts)
        NavigationStack {
            List {
                Group {
                    HeroCard(caption: "Tips take-home", amount: summary.net, detail: detail(summary))
                    if period == .month { goalCard(summary) }
                    if summary.shifts > 0 { chart }
                    if shifts.isEmpty { empty } else {
                        ForEach(shifts) { shift in
                            Button { model.logTarget = LogTarget(shift: shift) } label: { ShiftRow(shift: shift, jobName: model.ledger.jobName(shift.jobID), showJob: model.ledger.jobs.count > 1) }
                                .buttonStyle(.plain)
                                .swipeActions {
                                    Button("Delete", role: .destructive) { model.delete(shift: shift.id) }
                                }
                        }
                    }
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Tokens.paper)
            .contentMargins(.bottom, 90, for: .scrollContent)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button { offset -= 1 } label: { Image(systemName: "chevron.left") }.accessibilityLabel(period == .week ? String(localized: "Previous week") : String(localized: "Previous month"))
                    Button { offset += 1 } label: { Image(systemName: "chevron.right") }.disabled(offset >= 0).accessibilityLabel(period == .week ? String(localized: "Next week") : String(localized: "Next month"))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { model.showsSettings = true } label: { Image(systemName: "gearshape") }.accessibilityLabel("Settings")
                }
            }
        }
    }

    private func detail(_ s: Summary) -> String? {
        guard let perHour = s.perHour else { return String(localized: "Shifts: \(s.shifts)") }
        return String(localized: "\(perHour.money) / hr incl. wage · \(s.hours.hoursText) h") + " · " + String(localized: "Shifts: \(s.shifts)")
    }

    @ViewBuilder private func goalCard(_ s: Summary) -> some View {
        if let goal = model.ledger.settings.monthlyGoal, model.isPro, goal > 0 {
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Monthly goal").font(.ui(.subheadline, .semibold))
                        Spacer()
                        Text("\(s.net.moneyWhole) of \(goal.moneyWhole)").font(.money(14, .medium))
                    }
                    ProgressView(value: min(s.net, goal), total: goal).tint(Tokens.green)
                }
            }
        }
    }

    private var chart: some View {
        let totals = model.ledger.dayTotals(in: interval, calendar: model.calendar)
        return Card(padding: 12) {
            Chart(totals) { d in
                BarMark(x: .value("Day", d.date, unit: .day), y: .value("Tips", d.net))
                    .foregroundStyle(d.net == totals.map(\.net).max() && d.net > 0 ? Tokens.orange : Tokens.ink)
                    .cornerRadius(4)
            }
            .chartXAxis {
                if period == .week {
                    AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.narrow)) }
                } else {
                    AxisMarks(values: .stride(by: .day, count: 7)) { _ in AxisValueLabel(format: .dateTime.day()) }
                }
            }
            .chartYAxis(.hidden)
            .frame(height: 120)
            .accessibilityLabel("Tips by day")
        }
    }

    private var empty: some View {
        Card {
            VStack(spacing: 8) {
                if offset == 0 {
                    Text("Nothing logged yet").font(.ui(.headline, .heavy))
                    Text("Tap the orange + after your next shift.").font(.ui(.subheadline)).foregroundStyle(Tokens.muted).multilineTextAlignment(.center)
                } else {
                    Text("No shifts in this period").font(.ui(.headline, .heavy))
                    Text("Use the arrows to look at another period.").font(.ui(.subheadline)).foregroundStyle(Tokens.muted).multilineTextAlignment(.center)
                }
            }.frame(maxWidth: .infinity)
        }
    }
}

struct ShiftRow: View {
    let shift: Shift
    let jobName: String
    let showJob: Bool

    var body: some View {
        Card {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(shift.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())).font(.ui(.body, .heavy))
                    Text(subtitle).font(.ui(.footnote)).foregroundStyle(Tokens.muted)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(shift.netTips.money).font(.money(17)).foregroundStyle(Tokens.green)
                    if let perHour = shift.perHour { Text("\(perHour.money)/hr").font(.ui(.caption)).foregroundStyle(Tokens.muted) }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        var parts: [String] = []
        if showJob { parts.append(jobName) }
        if !shift.position.isEmpty { parts.append(shift.position) }
        parts.append(shift.kind.name)
        if shift.hours > 0 { parts.append(String(localized: "\(shift.hours.hoursText) h")) }
        return parts.joined(separator: " · ")
    }
}
