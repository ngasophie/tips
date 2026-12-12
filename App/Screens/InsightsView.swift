import SwiftUI
import CountedCore

struct InsightsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if model.isPro { content } else { locked }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 90)
            }
            .background(Tokens.paper)
            .navigationTitle("Insights")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { model.showsSettings = true } label: { Image(systemName: "gearshape") }.accessibilityLabel("Settings")
                }
            }
        }
    }

    @ViewBuilder private var content: some View {
        let range = model.lastNinetyDays
        let cal = model.calendar
        let ledger = model.ledger
        if ledger.shifts(in: range).count < 4 {
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Not enough shifts yet").font(.ui(.headline, .heavy))
                    Text("Insights appear after you have logged a few shifts in the last 90 days.").font(.ui(.subheadline)).foregroundStyle(Tokens.muted)
                }
            }
        } else {
            if let best = ledger.bestShift(in: range, calendar: cal) { bestCard(best) }
            weekdayChart(ledger.weekdayAverages(in: range, calendar: cal))
            paceCard
        }
    }

    private func weekdayName(_ weekday: Int) -> String { model.calendar.weekdaySymbols[weekday - 1] }

    private func bestCard(_ best: BestShift) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Best shift · last 90 days").font(.ui(.footnote, .heavy)).textCase(.uppercase).tracking(0.5).foregroundStyle(Tokens.brass)
            Text(String(localized: "\(weekdayName(best.weekday)) \(best.kind.name)")).font(.ui(.title2, .heavy))
            Group {
                if let multiple = best.multiple, let weak = best.weakest {
                    Text("Averages \(best.average.moneyWhole) a shift, about \(multiple.formatted(.number.precision(.fractionLength(0...1))))× your \(weekdayName(weak.weekday)) \(weak.kind.name) (\(weak.average.moneyWhole)).")
                } else {
                    Text("Averages \(best.average.moneyWhole) a shift over \(best.count) shifts.")
                }
            }.font(.ui(.subheadline))
        }
        .foregroundStyle(Tokens.cream)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.hero, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func weekdayChart(_ averages: [WeekdayAverage]) -> some View {
        let top = averages.map(\.average).max() ?? 0
        let symbols = model.calendar.shortWeekdaySymbols
        let order = (0..<7).map { (model.calendar.firstWeekday - 1 + $0) % 7 + 1 }
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("Average tips by weekday").font(.ui(.footnote, .heavy)).textCase(.uppercase).tracking(0.5).foregroundStyle(Tokens.muted)
                ForEach(order, id: \.self) { weekday in
                    let value = averages.first { $0.weekday == weekday }?.average
                    HStack(spacing: 10) {
                        Text(symbols[weekday - 1]).font(.ui(.footnote, .semibold)).foregroundStyle(Tokens.muted).frame(width: 36, alignment: .leading)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Tokens.line)
                                if let value, top > 0 {
                                    Capsule().fill(value == top ? Tokens.orange : Tokens.ink).frame(width: max(8, geo.size.width * value / top))
                                }
                            }
                        }.frame(height: 20)
                        Text(value?.moneyWhole ?? "–").font(.money(13, .medium)).frame(width: 64, alignment: .trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    @ViewBuilder private var paceCard: some View {
        if let goal = model.ledger.settings.monthlyGoal, goal > 0,
           let pace = model.ledger.pace(goal: goal, asOf: Date(), calendar: model.calendar) {
            Card {
                VStack(spacing: 0) {
                    AmountRow(label: "Goal this month", value: pace.goal.moneyWhole)
                    Divider()
                    AmountRow(label: "So far", value: pace.soFar.moneyWhole, color: Tokens.green)
                    Divider()
                    AmountRow(label: "On pace for", value: pace.projected.moneyWhole, color: pace.projected >= pace.goal ? Tokens.green : Tokens.tipOut)
                }
            }
        } else {
            Card {
                HStack {
                    Text("Set a monthly goal to see your pace.").font(.ui(.subheadline))
                    Spacer()
                    Button("Set goal") { model.showsSettings = true }.font(.ui(.subheadline, .heavy))
                }
            }
        }
    }

    private var locked: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Find your best shifts").font(.ui(.title2, .heavy))
            Text("Counted Pro looks at your last 90 days and shows which weekday and shift earn the most, and whether you are on pace for your monthly goal.")
                .font(.ui(.body)).foregroundStyle(Tokens.muted)
            Button("See Counted Pro") { model.showsPaywall = true }.buttonStyle(PrimaryButtonStyle())
        }
        .padding(18)
        .background(Tokens.slip, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
