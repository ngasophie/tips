import SwiftUI

struct PaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var plan: ProPlan = .yearly

    private let features = [
        "Year-end tip report as PDF and CSV",
        "Several jobs, each with its own tip-out",
        "Best shifts and weekday averages",
        "Monthly goal and pace",
        "Import shifts from a CSV file",
    ]

    var body: some View {
        let pro = model.pro
        ZStack {
            Tokens.ink.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack { Spacer(); Button("Close") { dismiss() }.font(.ui(.subheadline, .semibold)).foregroundStyle(Tokens.paper.opacity(0.85)) }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Counted Pro").font(.ui(.footnote, .heavy)).textCase(.uppercase).tracking(1).foregroundStyle(Tokens.brass)
                        Text("Tax time shouldn't be a guessing game").font(.ui(.title, .heavy)).foregroundStyle(Tokens.paper)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(features, id: \.self) { f in
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: "checkmark").foregroundStyle(Tokens.brass).font(.footnote.weight(.heavy)).padding(.top, 3)
                                Text(f).font(.ui(.body)).foregroundStyle(Tokens.paper)
                            }
                        }
                    }
                    VStack(spacing: 10) {
                        planRow(.yearly, title: "Yearly", detail: "Best value · billed once a year")
                        planRow(.monthly, title: "Monthly", detail: "Cancel anytime")
                    }
                    if pro.isPro {
                        Label("Counted Pro is active", systemImage: "checkmark.seal.fill").font(.ui(.headline)).foregroundStyle(Tokens.brass)
                    } else {
                        Button {
                            Task { if await pro.purchase(plan) { dismiss() } }
                        } label: { Text(pro.isWorking ? "Please wait…" : "Continue") }
                            .buttonStyle(PrimaryButtonStyle(fill: Tokens.brass, text: Tokens.text))
                            .disabled(pro.isWorking)
                    }
                    if let message = pro.message { Text(message).font(.ui(.footnote)).foregroundStyle(Tokens.paper).accessibilityLabel(message) }
                    Text("Payment is charged to your Apple ID. The subscription renews automatically at the price shown unless you cancel at least 24 hours before the period ends. Manage or cancel it in your Apple ID settings.")
                        .font(.ui(.caption)).foregroundStyle(Tokens.paper.opacity(0.75))
                    HStack(spacing: 18) {
                        Button("Restore") { Task { await pro.restore() } }
                        Button("Terms") { openURL(URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!) }
                        Button("Privacy") { openURL(URL(string: "https://www.tnpixel.com/privacy-policy")!) }
                    }
                    .font(.ui(.caption, .semibold)).foregroundStyle(Tokens.paper.opacity(0.9)).frame(maxWidth: .infinity)
                }
                .padding(24)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func planRow(_ p: ProPlan, title: String, detail: String) -> some View {
        Button { plan = p } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.ui(.headline, .heavy))
                    Text(detail).font(.ui(.footnote)).foregroundStyle(Tokens.muted)
                }
                Spacer()
                Text(model.pro.prices[p] ?? "–").font(.money(20))
            }
            .foregroundStyle(Tokens.text)
            .padding(.horizontal, 18).padding(.vertical, 14)
            .background(Tokens.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Tokens.brass, lineWidth: plan == p ? 3 : 0))
        }
        .accessibilityAddTraits(plan == p ? .isSelected : [])
    }
}
