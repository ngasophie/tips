import SwiftUI

struct PaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var selectedID = ProStore.yearlyID

    private let features: [LocalizedStringKey] = [
        "Year-end tip report as PDF and CSV",
        "Several jobs and positions, each with its own tip-out",
        "Best shifts and weekday averages",
        "Monthly goal and pace",
        "Lock-screen widget",
        "iCloud sync between your devices",
        "Import shifts from a CSV file",
    ]

    var body: some View {
        let pro = model.pro
        ZStack {
            Tokens.deep.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack { Spacer(); Button("Close") { dismiss() }.font(.ui(.subheadline, .semibold)).foregroundStyle(Tokens.cream.opacity(0.85)) }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Counted Pro").font(.ui(.footnote, .heavy)).textCase(.uppercase).tracking(1).foregroundStyle(Tokens.brass)
                        Text("Tax time shouldn't be a guessing game").font(.ui(.title, .heavy)).foregroundStyle(Tokens.cream)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(0..<features.count, id: \.self) { i in
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: "checkmark").foregroundStyle(Tokens.brass).font(.footnote.weight(.heavy)).padding(.top, 3)
                                Text(features[i]).font(.ui(.body)).foregroundStyle(Tokens.cream)
                            }
                        }
                    }
                    VStack(spacing: 10) {
                        ForEach(pro.plans) { plan in planRow(plan) }
                        if pro.plans.isEmpty { ProgressView().tint(.white).frame(maxWidth: .infinity).padding() }
                    }
                    if pro.isPro {
                        Label("Counted Pro is active", systemImage: "checkmark.seal.fill").font(.ui(.headline)).foregroundStyle(Tokens.brass)
                    } else {
                        Button {
                            guard let plan = pro.plans.first(where: { $0.id == selectedID }) else { return }
                            Task { if await pro.purchase(plan) { dismiss() } }
                        } label: { Text(pro.isWorking ? "Please wait…" : "Continue") }
                            .buttonStyle(PrimaryButtonStyle(fill: Tokens.brass, text: Color(hex: 0x14201F)))
                            .disabled(pro.plans.isEmpty || pro.isWorking)
                    }
                    if let message = pro.message { Text(message).font(.ui(.footnote)).foregroundStyle(Tokens.cream) }
                    Text("Payment is charged to your Apple ID. The subscription renews automatically at the price shown unless you cancel at least 24 hours before the period ends. Manage or cancel it in your Apple ID settings.")
                        .font(.ui(.caption)).foregroundStyle(Tokens.cream.opacity(0.75))
                    HStack(spacing: 18) {
                        Button("Restore") { Task { await pro.restore() } }
                        Button("Terms") { openURL(URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!) }
                        Button("Privacy") { openURL(URL(string: "https://www.tnpixel.com/privacy-policy")!) }
                    }
                    .font(.ui(.caption, .semibold)).foregroundStyle(Tokens.cream.opacity(0.9)).frame(maxWidth: .infinity)
                }
                .padding(24)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func planRow(_ plan: ProPlan) -> some View {
        let yearly = plan.id == ProStore.yearlyID
        let ink = Color(hex: 0x14201F), soft = Color(hex: 0x4A5A57)
        return Button { selectedID = plan.id } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(yearly ? "Yearly" : "Monthly").font(.ui(.headline, .heavy))
                    if yearly {
                        Text("\(plan.formatted(plan.price / 12)) per month").font(.ui(.footnote)).foregroundStyle(soft)
                    } else {
                        Text("Cancel anytime").font(.ui(.footnote)).foregroundStyle(soft)
                    }
                }
                Spacer()
                Text(plan.displayPrice).font(.money(20))
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 18).padding(.vertical, 14)
            .background(Tokens.cream, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Tokens.brass, lineWidth: selectedID == plan.id ? 3 : 0))
        }
        .accessibilityAddTraits(selectedID == plan.id ? .isSelected : [])
    }
}
