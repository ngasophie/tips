import SwiftUI
import WidgetKit
import CountedCore

// The widget shows numbers the app computed (WidgetSnapshot), read from the App Group.

private let appGroup = "group.com.ngatrinh.counted"

private func loadSnapshot() -> WidgetSnapshot? {
    guard let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?.appendingPathComponent("widget.json"),
          let data = try? Data(contentsOf: url) else { return nil }
    return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
}

struct TipsEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct TipsProvider: TimelineProvider {
    func placeholder(in context: Context) -> TipsEntry { TipsEntry(date: Date(), snapshot: .sample) }

    func getSnapshot(in context: Context, completion: @escaping (TipsEntry) -> Void) {
        completion(TipsEntry(date: Date(), snapshot: context.isPreview ? .sample : loadSnapshot()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TipsEntry>) -> Void) {
        // The app reloads the timeline whenever a shift changes; this refresh only catches a new week.
        let next = Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_400)
        completion(Timeline(entries: [TipsEntry(date: Date(), snapshot: loadSnapshot())], policy: .after(next)))
    }
}

private extension WidgetSnapshot {
    func money(_ v: Double, whole: Bool = false) -> String {
        whole ? v.formatted(.currency(code: currencyCode).precision(.fractionLength(0))) : v.formatted(.currency(code: currencyCode))
    }
}

struct TipsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TipsEntry

    private let deep = Color(red: 0.055, green: 0.231, blue: 0.227)
    private let cream = Color(red: 0.957, green: 0.937, blue: 0.894)
    private let brass = Color(red: 0.941, green: 0.769, blue: 0.416)

    var body: some View {
        Group {
            if let s = entry.snapshot, s.isPro { content(s) } else { locked }
        }
        .containerBackground(for: .widget) { family.isAccessory ? Color.clear : deep }
    }

    private var locked: some View {
        VStack(spacing: 4) {
            Image(systemName: "lock.fill")
            if family != .accessoryCircular { Text("Counted Pro").font(.caption.weight(.bold)) }
            if family != .accessoryCircular && family != .accessoryInline { Text("Unlock the widget in the app").font(.caption2).multilineTextAlignment(.center) }
        }
        .foregroundStyle(family.isAccessory ? Color.primary : cream)
    }

    @ViewBuilder private func content(_ s: WidgetSnapshot) -> some View {
        switch family {
        case .accessoryInline:
            Text("This week: \(s.money(s.weekNet, whole: true))")
        case .accessoryCircular:
            if let goal = s.monthlyGoalValue {
                Gauge(value: min(s.monthNet, goal), in: 0...goal) {
                    Text("Month")
                } currentValueLabel: {
                    Text(s.money(s.weekNet, whole: true)).font(.caption2.weight(.bold)).minimumScaleFactor(0.5)
                }.gaugeStyle(.accessoryCircular)
            } else {
                VStack(spacing: 0) {
                    Text("Week").font(.system(size: 9, weight: .semibold))
                    Text(s.money(s.weekNet, whole: true)).font(.system(size: 14, weight: .bold, design: .monospaced)).minimumScaleFactor(0.5)
                }
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text("This week").font(.caption2.weight(.semibold)).textCase(.uppercase)
                Text(s.money(s.weekNet)).font(.system(size: 22, weight: .bold, design: .monospaced)).minimumScaleFactor(0.6)
                if let h = s.weekPerHour { Text("\(s.money(h)) / hr").font(.caption2) }
            }.frame(maxWidth: .infinity, alignment: .leading)
        case .systemMedium:
            HStack(alignment: .top, spacing: 16) {
                block(title: "This week", amount: s.money(s.weekNet), detail: s.weekPerHour.map { "\(s.money($0)) / hr" })
                VStack(alignment: .leading, spacing: 6) {
                    block(title: "This month", amount: s.money(s.monthNet, whole: true), detail: nil)
                    if let goal = s.monthlyGoalValue {
                        ProgressView(value: min(s.monthNet, goal), total: goal).tint(brass)
                        Text("Goal \(s.money(goal, whole: true))").font(.caption2).foregroundStyle(cream.opacity(0.8))
                    }
                }
            }
        default:
            block(title: "This week", amount: s.money(s.weekNet), detail: s.weekPerHour.map { "\(s.money($0)) / hr" })
        }
    }

    private func block(title: LocalizedStringKey, amount: String, detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption.weight(.semibold)).textCase(.uppercase).foregroundStyle(brass)
            Text(amount).font(.system(size: 26, weight: .bold, design: .monospaced)).minimumScaleFactor(0.5).lineLimit(1).foregroundStyle(cream)
            if let detail { Text(detail).font(.caption).foregroundStyle(cream.opacity(0.85)) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private extension WidgetFamily {
    var isAccessory: Bool { self == .accessoryInline || self == .accessoryCircular || self == .accessoryRectangular }
}

private extension WidgetSnapshot {
    var monthlyGoalValue: Double? { (monthGoal ?? 0) > 0 ? monthGoal : nil }
}

struct TipsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CountedTips", provider: TipsProvider()) { entry in
            TipsWidgetView(entry: entry)
        }
        .configurationDisplayName("Tips this week")
        .description("Your take-home tips this week and this month.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

@main
struct CountedWidgets: WidgetBundle {
    var body: some Widget { TipsWidget() }
}
