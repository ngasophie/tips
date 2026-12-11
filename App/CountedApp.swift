import SwiftUI
import CountedCore

@main
struct CountedApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(Tokens.ink)
                .task { model.start() }
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        ZStack(alignment: .bottomTrailing) {
            TabView(selection: $model.tab) {
                PeriodView(period: .week).tabItem { Label("Week", systemImage: "calendar") }.tag(AppTab.week)
                PeriodView(period: .month).tabItem { Label("Month", systemImage: "calendar.badge.clock") }.tag(AppTab.month)
                InsightsView().tabItem { Label("Insights", systemImage: "chart.bar.xaxis") }.tag(AppTab.insights)
                YearView().tabItem { Label("Year", systemImage: "doc.text") }.tag(AppTab.year)
            }
            Button {
                model.logTarget = LogTarget(shift: nil)
            } label: {
                Image(systemName: "plus").font(.title2.weight(.heavy)).foregroundStyle(.white)
                    .frame(width: 60, height: 60).background(Tokens.orange, in: Circle())
                    .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
            }
            .accessibilityLabel("Close out a shift")
            .padding(.trailing, 20).padding(.bottom, 64)
        }
        .sheet(item: $model.logTarget) { target in LogView(target: target, ledger: model.ledger) }
        .sheet(isPresented: $model.showsPaywall) { PaywallView() }
        .sheet(isPresented: $model.showsSettings) { SettingsView() }
    }
}
