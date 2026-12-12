import Foundation

/// Export and import of shifts as CSV, one row per shift.
public enum CSV {
    public static let header = ["date", "job", "position", "shift", "card_tips", "cash_tips", "tip_out", "sales", "hours", "hourly_wage", "note"]

    static func formatter(_ calendar: Calendar) -> DateFormatter {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }

    static func number(_ v: Double) -> String {
        v == v.rounded() ? String(Int(v)) : String(format: "%.2f", v)
    }

    static func quote(_ s: String) -> String {
        guard s.contains(where: { ",\"\n\r".contains($0) }) else { return s }
        return "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    public static func export(_ ledger: Ledger, shifts: [Shift]? = nil, calendar: Calendar) -> String {
        let f = formatter(calendar)
        let list = (shifts ?? ledger.shifts).sorted { $0.date < $1.date }
        var lines = [header.joined(separator: ",")]
        for s in list {
            let row = [f.string(from: s.date), ledger.jobName(s.jobID), s.position, s.kind.rawValue, number(s.cardTips), number(s.cashTips),
                       number(s.tipOut), number(s.sales), number(s.hours), number(s.wage), s.note]
            lines.append(row.map(quote).joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Splits CSV text into rows of fields. Handles quoted fields, doubled quotes and CRLF.
    public static func parse(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        var chars = Array(text)[...]
        while let c = chars.popFirst() {
            if inQuotes {
                if c == "\"" {
                    if chars.first == "\"" { field.append("\""); chars.removeFirst() } else { inQuotes = false }
                } else { field.append(c) }
            } else if c == "\"" {
                inQuotes = true
            } else if c == "," {
                row.append(field); field = ""
            } else if c == "\n" || c == "\r\n" || c == "\r" {
                row.append(field); field = ""
                if !(row.count == 1 && row[0].isEmpty) { rows.append(row) }
                row = []
            } else { field.append(c) }
        }
        if !field.isEmpty || !row.isEmpty { row.append(field); rows.append(row) }
        return rows
    }

    public struct ImportResult: Equatable, Sendable {
        public var added: Int
        public var skipped: Int
    }

    /// Adds the rows of `text` to the ledger. Needs a `date` column; other columns are matched by
    /// name, so a file from another tracker works when it uses the same headings. Jobs are matched
    /// by name and created when new. Rows without a valid date are skipped.
    public static func importShifts(_ text: String, into ledger: inout Ledger, calendar: Calendar) -> ImportResult {
        let rows = parse(text)
        guard let head = rows.first else { return ImportResult(added: 0, skipped: 0) }
        let names = head.map { $0.trimmingCharacters(in: .whitespaces).lowercased().replacingOccurrences(of: " ", with: "_") }
        func col(_ keys: String...) -> Int? { keys.lazy.compactMap { names.firstIndex(of: $0) }.first }
        guard let dateCol = col("date") else { return ImportResult(added: 0, skipped: max(0, rows.count - 1)) }
        let jobCol = col("job"), positionCol = col("position", "role"), kindCol = col("shift", "kind")
        let cardCol = col("card_tips", "card"), cashCol = col("cash_tips", "cash")
        let outCol = col("tip_out", "tipout"), salesCol = col("sales")
        let hoursCol = col("hours"), wageCol = col("hourly_wage", "wage"), noteCol = col("note", "notes")
        let f = formatter(calendar)
        func value(_ r: [String], _ c: Int?) -> String { c.flatMap { $0 < r.count ? r[$0] : nil } ?? "" }
        func num(_ r: [String], _ c: Int?) -> Double {
            Double(value(r, c).trimmingCharacters(in: CharacterSet(charactersIn: "$ ")).replacingOccurrences(of: ",", with: ".")) ?? 0
        }
        var added = 0, skipped = 0
        for r in rows.dropFirst() {
            guard let date = f.date(from: value(r, dateCol).trimmingCharacters(in: .whitespaces)) else { skipped += 1; continue }
            let jobName = value(r, jobCol).trimmingCharacters(in: .whitespaces)
            let name = jobName.isEmpty ? (ledger.jobs.first?.name ?? "My job") : jobName
            let jobID: UUID
            if let j = ledger.jobs.first(where: { $0.name.lowercased() == name.lowercased() }) { jobID = j.id } else {
                let j = Job(name: name, wage: num(r, wageCol), modified: Date())
                ledger.jobs.append(j)
                jobID = j.id
            }
            ledger.shifts.append(Shift(jobID: jobID, date: date, kind: ShiftKind(rawValue: value(r, kindCol).lowercased()) ?? .other,
                                       cardTips: num(r, cardCol), cashTips: num(r, cashCol), sales: num(r, salesCol),
                                       tipOut: num(r, outCol), hours: num(r, hoursCol), wage: num(r, wageCol), note: value(r, noteCol),
                                       position: value(r, positionCol).trimmingCharacters(in: .whitespaces), modified: Date()))
            added += 1
        }
        return ImportResult(added: added, skipped: skipped)
    }
}
