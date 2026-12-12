import SwiftUI
import CountedCore

/// Name, wage and tip-out rule of one job.
struct JobEditor: View {
    enum RuleKind: CaseIterable {
        case none, sales, tips, fixed
        var title: LocalizedStringKey {
            switch self {
            case .none: "None"
            case .sales: "Percent of sales"
            case .tips: "Percent of tips"
            case .fixed: "Fixed"
            }
        }
    }

    let job: Job
    let isNew: Bool
    let onSave: (Job) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var wage: String
    @State private var kind: RuleKind
    @State private var value: String
    @State private var positions: String

    init(job: Job, isNew: Bool, onSave: @escaping (Job) -> Void) {
        self.job = job
        self.isNew = isNew
        self.onSave = onSave
        _name = State(initialValue: isNew ? "" : job.name)
        _wage = State(initialValue: job.wage == 0 ? "" : String(job.wage))
        _positions = State(initialValue: job.positions.joined(separator: ", "))
        func text(_ v: Double) -> String { v == v.rounded() ? String(Int(v)) : String(v) }
        switch job.tipOut {
        case .none: _kind = State(initialValue: .none); _value = State(initialValue: "")
        case .percentOfSales(let p): _kind = State(initialValue: .sales); _value = State(initialValue: text(p))
        case .percentOfTips(let p): _kind = State(initialValue: .tips); _value = State(initialValue: text(p))
        case .fixed(let a): _kind = State(initialValue: .fixed); _value = State(initialValue: text(a))
        }
    }

    private func num(_ s: String) -> Double { Double(s.replacingOccurrences(of: ",", with: ".")) ?? 0 }

    private var rule: TipOutRule {
        switch kind {
        case .none: return .none
        case .sales: return .percentOfSales(num(value))
        case .tips: return .percentOfTips(num(value))
        case .fixed: return .fixed(num(value))
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Job") {
                    TextField("Name, e.g. Blue Door Bistro", text: $name)
                    HStack {
                        Text("Hourly wage")
                        Spacer()
                        TextField("0", text: $wage).keyboardType(.decimalPad).multilineTextAlignment(.trailing).font(.money(17, .medium)).frame(maxWidth: 120)
                    }
                }
                Section {
                    TextField("Server, Bartender, Host", text: $positions)
                } header: { Text("Positions") } footer: { Text("Optional. Separate roles with commas; you pick one when you close out a shift.") }
                Section {
                    Picker("Tip-out", selection: $kind) { ForEach(RuleKind.allCases, id: \.self) { Text($0.title).tag($0) } }
                    if kind != .none {
                        HStack {
                            Text(kind == .fixed ? "Amount per shift" : "Percent")
                            Spacer()
                            TextField("0", text: $value).keyboardType(.decimalPad).multilineTextAlignment(.trailing).font(.money(17, .medium)).frame(maxWidth: 120)
                        }
                    }
                } header: { Text("Tip-out") } footer: { Text("What you hand to the bar, hosts or kitchen. Counted fills it in for you when you close out.") }
            }
            .navigationTitle(isNew ? "New job" : "Edit job")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        var j = job
                        j.name = name.trimmingCharacters(in: .whitespaces)
                        j.wage = num(wage)
                        j.tipOut = rule
                        j.positions = positions.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                        onSave(j)
                        dismiss()
                    }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
