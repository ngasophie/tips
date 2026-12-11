import SwiftUI
import CountedCore

/// Close out a shift: the amounts, the hours and the tip-out, with the result updating live.
struct LogView: View {
    let target: LogTarget
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var jobID: UUID
    @State private var date: Date
    @State private var kind: ShiftKind
    @State private var card: String
    @State private var cash: String
    @State private var sales: String
    @State private var tipOut: String
    @State private var hours: String
    @State private var wage: String
    @State private var note: String
    @State private var tipOutEdited: Bool
    @State private var confirmDelete = false
    @State private var newJob: Job?
    @FocusState private var focused: Bool

    private let ledger: Ledger

    init(target: LogTarget, ledger: Ledger) {
        self.target = target
        self.ledger = ledger
        func text(_ v: Double) -> String { v == 0 ? "" : (v == v.rounded() ? String(Int(v)) : String(v)) }
        if let s = target.shift {
            _jobID = State(initialValue: s.jobID); _date = State(initialValue: s.date); _kind = State(initialValue: s.kind)
            _card = State(initialValue: text(s.cardTips)); _cash = State(initialValue: text(s.cashTips)); _sales = State(initialValue: text(s.sales))
            _tipOut = State(initialValue: text(s.tipOut)); _hours = State(initialValue: text(s.hours)); _wage = State(initialValue: text(s.wage))
            _note = State(initialValue: s.note); _tipOutEdited = State(initialValue: true)
        } else {
            let last = ledger.shifts.max { $0.date < $1.date }
            let job = last.flatMap { ledger.job($0.jobID) } ?? ledger.jobs[0]
            _jobID = State(initialValue: job.id); _date = State(initialValue: Date())
            _kind = State(initialValue: Calendar.current.component(.hour, from: Date()) < 16 ? .lunch : .dinner)
            _card = State(initialValue: ""); _cash = State(initialValue: ""); _sales = State(initialValue: "")
            _tipOut = State(initialValue: ""); _hours = State(initialValue: ""); _wage = State(initialValue: text(job.wage))
            _note = State(initialValue: ""); _tipOutEdited = State(initialValue: false)
        }
    }

    private func num(_ s: String) -> Double { Double(s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) ?? 0 }

    private var job: Job? { ledger.job(jobID) }

    private var draft: Shift {
        Shift(id: target.shift?.id ?? UUID(), jobID: jobID, date: date, kind: kind, cardTips: num(card), cashTips: num(cash),
              sales: num(sales), tipOut: num(tipOut), hours: num(hours), wage: num(wage), note: note)
    }

    private var canSave: Bool { draft.grossTips > 0 || draft.hours > 0 }

    private func recomputeTipOut() {
        guard !tipOutEdited, let rule = job?.tipOut else { return }
        let value = rule.amount(sales: num(sales), card: num(card), cash: num(cash))
        tipOut = value == 0 ? "" : String(value)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HeroCard(caption: "Tips take-home", amount: draft.netTips,
                             detail: draft.perHour.map { "\($0.money) / hr incl. wage · \(draft.hours.hoursText) h" })
                    Card {
                        VStack(spacing: 0) {
                            if ledger.jobs.count > 1 { jobPicker; Divider() }
                            HStack {
                                DatePicker("Date", selection: $date, in: ...Date(), displayedComponents: .date).font(.ui(.body, .semibold))
                            }.padding(.vertical, 6)
                            Divider()
                            Picker("Shift", selection: $kind) {
                                ForEach(ShiftKind.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                            }.pickerStyle(.segmented).padding(.vertical, 10)
                        }
                    }
                    Card {
                        VStack(spacing: 0) {
                            field("Card tips", $card)
                            Divider()
                            field("Cash tips", $cash)
                            Divider()
                            field("Total sales", $sales, prompt: "Optional")
                            Divider()
                            field("Tip-out", $tipOut, color: Tokens.tipOut, edited: true)
                            if let rule = job?.tipOut, rule != .none {
                                Text(ruleText(rule)).font(.ui(.caption)).foregroundStyle(Tokens.muted).frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 8)
                            }
                            Divider()
                            field("Hours worked", $hours)
                            Divider()
                            field("Hourly wage", $wage, prompt: "0")
                        }
                    }
                    Card {
                        TextField("Note (optional)", text: $note, axis: .vertical).font(.ui(.body)).lineLimit(1...3).focused($focused)
                    }
                    Button("Save shift") { save() }.buttonStyle(PrimaryButtonStyle()).disabled(!canSave).opacity(canSave ? 1 : 0.5)
                    if target.shift != nil {
                        Button("Delete shift", role: .destructive) { confirmDelete = true }.font(.ui(.body, .semibold)).padding(.top, 4)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Tokens.paper)
            .navigationTitle(target.shift == nil ? "Close out" : "Edit shift")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { focused = false } }
            }
            .confirmationDialog("Delete this shift?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { if let id = target.shift?.id { model.delete(shift: id) }; dismiss() }
            }
            .sheet(item: $newJob) { job in
                JobEditor(job: job, isNew: true) { saved in
                    model.save(job: saved)
                    jobID = saved.id
                    wage = saved.wage == 0 ? "" : String(saved.wage)
                    tipOutEdited = false
                    recomputeTipOut()
                }
            }
            .onChange(of: card) { recomputeTipOut() }
            .onChange(of: cash) { recomputeTipOut() }
            .onChange(of: sales) { recomputeTipOut() }
        }
    }

    private var jobPicker: some View {
        HStack {
            Text("Job").font(.ui(.body, .semibold))
            Spacer(minLength: 12)
            Picker("Job", selection: $jobID) {
                ForEach(ledger.jobs) { Text($0.name).tag($0.id) }
            }
            .labelsHidden()
            .fixedSize()
            .onChange(of: jobID) {
                guard let j = ledger.job(jobID) else { return }
                wage = j.wage == 0 ? "" : String(j.wage)
                tipOutEdited = false
                recomputeTipOut()
            }
        }
    }

    private func field(_ label: String, _ text: Binding<String>, prompt: String = "0", color: Color = Tokens.text, edited: Bool = false) -> some View {
        HStack {
            Text(label).font(.ui(.body, .semibold))
            Spacer()
            TextField(prompt, text: text)
                .font(.money(17, .medium)).foregroundStyle(color)
                .multilineTextAlignment(.trailing)
                .keyboardType(.decimalPad)
                .focused($focused)
                .frame(maxWidth: 140)
                .onChange(of: text.wrappedValue) { if edited && focused { tipOutEdited = true } }
        }
        .padding(.vertical, 11)
    }

    private func ruleText(_ rule: TipOutRule) -> String {
        switch rule {
        case .none: return ""
        case .percentOfSales(let p): return "\(p.formatted())% of total sales for this job. Change the amount to override it."
        case .percentOfTips(let p): return "\(p.formatted())% of tips for this job. Change the amount to override it."
        case .fixed(let a): return "\(a.money) a shift for this job. Change the amount to override it."
        }
    }

    private func save() {
        model.save(draft)
        dismiss()
    }
}
