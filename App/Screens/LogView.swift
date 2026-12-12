import SwiftUI
import CountedCore

/// Close out a shift: the amounts, the hours and the tip-out, typed on a built-in keypad, with the
/// result updating live.
struct LogView: View {
    enum Field: CaseIterable { case card, cash, sales, tipOut, hours, wage }

    let target: LogTarget
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var jobID: UUID
    @State private var date: Date
    @State private var kind: ShiftKind
    @State private var position: String
    @State private var values: [Field: String]
    @State private var note: String
    @State private var tipOutEdited: Bool
    @State private var active: Field? = .card
    @State private var confirmDelete = false
    @State private var newJob: Job?
    @FocusState private var noteFocused: Bool

    private let ledger: Ledger

    init(target: LogTarget, ledger: Ledger) {
        self.target = target
        self.ledger = ledger
        func text(_ v: Double) -> String { v == 0 ? "" : (v == v.rounded() ? String(Int(v)) : String(v)) }
        if let s = target.shift {
            _jobID = State(initialValue: s.jobID); _date = State(initialValue: s.date); _kind = State(initialValue: s.kind)
            _position = State(initialValue: s.position)
            _values = State(initialValue: [.card: text(s.cardTips), .cash: text(s.cashTips), .sales: text(s.sales),
                                           .tipOut: text(s.tipOut), .hours: text(s.hours), .wage: text(s.wage)])
            _note = State(initialValue: s.note); _tipOutEdited = State(initialValue: true)
        } else {
            let last = ledger.shifts.max { $0.date < $1.date }
            let job = last.flatMap { ledger.job($0.jobID) } ?? ledger.jobs[0]
            _jobID = State(initialValue: job.id); _date = State(initialValue: Date())
            _kind = State(initialValue: Calendar.current.component(.hour, from: Date()) < 16 ? .lunch : .dinner)
            _position = State(initialValue: last?.jobID == job.id ? last?.position ?? "" : "")
            _values = State(initialValue: [.wage: text(job.wage)])
            _note = State(initialValue: ""); _tipOutEdited = State(initialValue: false)
        }
    }

    private func num(_ f: Field) -> Double { num(values[f] ?? "") }
    private func num(_ s: String) -> Double { Double(s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) ?? 0 }

    private var job: Job? { ledger.job(jobID) }

    private var draft: Shift {
        Shift(id: target.shift?.id ?? UUID(), jobID: jobID, date: date, kind: kind, cardTips: num(.card), cashTips: num(.cash),
              sales: num(.sales), tipOut: num(.tipOut), hours: num(.hours), wage: num(.wage), note: note, position: position)
    }

    private var canSave: Bool { draft.grossTips > 0 || draft.hours > 0 }

    private func recomputeTipOut() {
        guard !tipOutEdited, let rule = job?.tipOut else { return }
        let value = rule.amount(sales: num(.sales), card: num(.card), cash: num(.cash))
        values[.tipOut] = value == 0 ? "" : String(value)
    }

    private func label(_ f: Field) -> LocalizedStringKey {
        switch f {
        case .card: "Card tips"
        case .cash: "Cash tips"
        case .sales: "Total sales"
        case .tipOut: "Tip-out"
        case .hours: "Hours worked"
        case .wage: "Hourly wage"
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HeroCard(caption: "Tips take-home", amount: draft.netTips,
                             detail: draft.perHour.map { String(localized: "\($0.money) / hr incl. wage · \(draft.hours.hoursText) h") })
                    Card {
                        VStack(spacing: 0) {
                            if ledger.jobs.count > 1 { jobPicker; Divider() }
                            if let positions = job?.positions, !positions.isEmpty { positionPicker(positions); Divider() }
                            DatePicker("Date", selection: $date, in: ...Date(), displayedComponents: .date).font(.ui(.body, .semibold)).padding(.vertical, 6)
                            Divider()
                            Picker("Shift", selection: $kind) {
                                ForEach(ShiftKind.allCases, id: \.self) { Text($0.title).tag($0) }
                            }.pickerStyle(.segmented).padding(.vertical, 10)
                        }
                    }
                    Card {
                        VStack(spacing: 0) {
                            ForEach(Array(Field.allCases.enumerated()), id: \.element) { i, f in
                                if i > 0 { Divider() }
                                row(f)
                                if f == .tipOut, let rule = job?.tipOut, rule != .none {
                                    Text(ruleText(rule)).font(.ui(.caption)).foregroundStyle(Tokens.muted)
                                        .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 8)
                                }
                            }
                        }
                    }
                    Card {
                        TextField("Note (optional)", text: $note, axis: .vertical).font(.ui(.body)).lineLimit(1...3)
                            .focused($noteFocused)
                            .onChange(of: noteFocused) { if noteFocused { active = nil } }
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
            .safeAreaInset(edge: .bottom, spacing: 0) { if active != nil { keypad } }
            .navigationTitle(target.shift == nil ? "Close out" : "Edit shift")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) { Button("Save") { save() }.disabled(!canSave) }
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { noteFocused = false } }
            }
            .confirmationDialog("Delete this shift?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { if let id = target.shift?.id { model.delete(shift: id) }; dismiss() }
            }
            .sheet(item: $newJob) { job in
                JobEditor(job: job, isNew: true) { saved in
                    model.save(job: saved)
                    jobID = saved.id
                    values[.wage] = saved.wage == 0 ? "" : String(saved.wage)
                    tipOutEdited = false
                    recomputeTipOut()
                }
            }
        }
    }

    // MARK: Rows

    private func row(_ f: Field) -> some View {
        let isActive = active == f
        let raw = values[f] ?? ""
        let shown = raw.replacingOccurrences(of: ".", with: Locale.current.decimalSeparator ?? ".")
        return Button {
            noteFocused = false
            active = f
        } label: {
            HStack {
                Text(label(f)).font(.ui(.body, .semibold)).foregroundStyle(Tokens.text)
                Spacer()
                Text(shown.isEmpty ? (f == .sales ? String(localized: "Optional") : "0") : shown)
                    .font(.money(17, .medium))
                    .foregroundStyle(shown.isEmpty ? Tokens.muted.opacity(0.6) : (f == .tipOut ? Tokens.tipOut : Tokens.text))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(isActive ? Tokens.ink.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(isActive ? Tokens.ink : .clear, lineWidth: 2))
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(shown.isEmpty ? "0" : shown)
        .accessibilityAddTraits(isActive ? .isSelected : [])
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
                values[.wage] = j.wage == 0 ? "" : String(j.wage)
                if !j.positions.contains(position) { position = "" }
                tipOutEdited = false
                recomputeTipOut()
            }
        }
    }

    private func positionPicker(_ positions: [String]) -> some View {
        HStack {
            Text("Position").font(.ui(.body, .semibold))
            Spacer(minLength: 12)
            Picker("Position", selection: $position) {
                Text("None").tag("")
                ForEach(positions, id: \.self) { Text($0).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
        }
    }

    private func ruleText(_ rule: TipOutRule) -> String {
        switch rule {
        case .none: return ""
        case .percentOfSales(let p): return String(localized: "\((p / 100).formatted(.percent)) of total sales for this job. Change the amount to override it.")
        case .percentOfTips(let p): return String(localized: "\((p / 100).formatted(.percent)) of tips for this job. Change the amount to override it.")
        case .fixed(let a): return String(localized: "\(a.money) a shift for this job. Change the amount to override it.")
        }
    }

    // MARK: Keypad

    private var keypad: some View {
        let decimal = Locale.current.decimalSeparator ?? "."
        return HStack(spacing: 8) {
            VStack(spacing: 8) {
                ForEach([["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], [".", "0", "⌫"]], id: \.self) { rowKeys in
                    HStack(spacing: 8) {
                        ForEach(rowKeys, id: \.self) { key in
                            Button { press(key) } label: {
                                Group {
                                    if key == "⌫" { Image(systemName: "delete.left") } else { Text(key == "." ? decimal : key).font(.money(22, .medium)) }
                                }
                                .frame(maxWidth: .infinity, minHeight: 46)
                                .foregroundStyle(Tokens.text)
                                .background(Tokens.slip, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .accessibilityLabel(key == "⌫" ? String(localized: "Delete") : (key == "." ? decimal : key))
                        }
                    }
                }
            }
            Button { next() } label: {
                VStack(spacing: 6) {
                    Image(systemName: active == Field.allCases.last ? "checkmark" : "chevron.down")
                    Text(active == Field.allCases.last ? "Done" : "Next").font(.ui(.footnote, .heavy))
                }
                .foregroundStyle(.white)
                .frame(width: 70).frame(maxHeight: .infinity)
                .background(Tokens.orange, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .frame(height: 46 * 4 + 24)
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(.ultraThinMaterial)
    }

    private func press(_ key: String) {
        guard let f = active else { return }
        var s = values[f] ?? ""
        switch key {
        case "⌫": if !s.isEmpty { s.removeLast() }
        case ".":
            if !s.contains(".") { s += s.isEmpty ? "0." : "." }
        default:
            if let dot = s.firstIndex(of: "."), s.distance(from: dot, to: s.endIndex) > 2 { return }   // two decimals
            if s == "0" { s = key } else if s.count < 9 { s += key }
        }
        values[f] = s
        if f == .tipOut { tipOutEdited = true } else if f == .card || f == .cash || f == .sales { recomputeTipOut() }
    }

    private func next() {
        guard let f = active, let i = Field.allCases.firstIndex(of: f) else { return }
        active = i + 1 < Field.allCases.count ? Field.allCases[i + 1] : nil
    }

    private func save() {
        model.save(draft)
        dismiss()
    }
}

extension ShiftKind {
    var title: LocalizedStringKey {
        switch self {
        case .lunch: "Lunch"
        case .dinner: "Dinner"
        case .other: "Other"
        }
    }

    var name: String {
        switch self {
        case .lunch: String(localized: "Lunch")
        case .dinner: String(localized: "Dinner")
        case .other: String(localized: "Other")
        }
    }
}
