import SwiftUI
import CountedCore

struct YearView: View {
    @Environment(AppModel.self) private var model
    @State private var year = Calendar.current.component(.year, from: Date())
    @State private var files: (pdf: URL, csv: URL)?

    var body: some View {
        let report = model.ledger.yearReport(year, calendar: model.calendar)
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if let report, report.total.shifts > 0 {
                        Card {
                            VStack(spacing: 0) {
                                AmountRow(label: "Cash tips", value: report.total.cash.money)
                                Divider()
                                AmountRow(label: "Card tips", value: report.total.card.money)
                                Divider()
                                AmountRow(label: "Tip-outs paid", value: report.total.tipOut.deduction, color: Tokens.tipOut)
                                Divider()
                                AmountRow(label: "Net tips", value: report.total.net.money, color: Tokens.green, bold: true)
                            }
                        }
                        if report.byJob.count > 1 {
                            Card {
                                VStack(alignment: .leading, spacing: 0) {
                                    Text("By job").font(.ui(.footnote, .heavy)).textCase(.uppercase).tracking(0.5).foregroundStyle(Tokens.muted).padding(.top, 4)
                                    ForEach(Array(report.byJob.enumerated()), id: \.offset) { i, job in
                                        if i > 0 { Divider() }
                                        AmountRow(label: job.name, value: job.summary.net.money)
                                    }
                                }
                            }
                        }
                        Text("Totals come from the shifts you logged. Check them against your W-2, 1099 and Form 4137 before you file. This is not tax advice.")
                            .font(.ui(.footnote)).foregroundStyle(Tokens.muted)
                            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(hex: 0xE9E2CF), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        exportButtons
                    } else {
                        Card {
                            VStack(spacing: 8) {
                                Text("No shifts in \(String(year))").font(.ui(.headline, .heavy))
                                Text("Your year-end tip report builds itself from the shifts you log.").font(.ui(.subheadline)).foregroundStyle(Tokens.muted).multilineTextAlignment(.center)
                            }.frame(maxWidth: .infinity)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 90)
            }
            .background(Tokens.paper)
            .navigationTitle("Tips for \(String(year))")
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button { year -= 1 } label: { Image(systemName: "chevron.left") }.accessibilityLabel("Previous year")
                    Button { year += 1 } label: { Image(systemName: "chevron.right") }
                        .disabled(year >= model.calendar.component(.year, from: Date())).accessibilityLabel("Next year")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { model.showsSettings = true } label: { Image(systemName: "gearshape") }.accessibilityLabel("Settings")
                }
            }
            .task(id: "\(year)-\(model.isPro)-\(model.ledger.shifts.count)") {
                files = model.isPro ? model.makeExport(year: year) : nil
            }
        }
    }

    @ViewBuilder private var exportButtons: some View {
        if model.isPro, let files {
            ShareLink(item: files.pdf) { Text("Export PDF") }.buttonStyle(PrimaryButtonStyle())
            ShareLink(item: files.csv) { Text("Export CSV") }.buttonStyle(OutlineButtonStyle())
        } else {
            Button("Export PDF and CSV · Pro") { model.showsPaywall = true }.buttonStyle(PrimaryButtonStyle())
        }
    }
}
