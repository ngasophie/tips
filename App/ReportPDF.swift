import UIKit
import CountedCore

/// A one-page tip summary for the tax year, drawn with UIKit's PDF renderer.
enum ReportPDF {
    static func data(report: YearReport) -> Data {
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let ink = UIColor(red: 0.055, green: 0.231, blue: 0.227, alpha: 1)
        let gray = UIColor(red: 0.29, green: 0.35, blue: 0.34, alpha: 1)
        let margin: CGFloat = 56
        let width = page.width - margin * 2

        return renderer.pdfData { ctx in
            ctx.beginPage()
            var y: CGFloat = margin

            func text(_ s: String, size: CGFloat, weight: UIFont.Weight = .regular, color: UIColor = .black, mono: Bool = false, right: Bool = false, x: CGFloat = margin, w: CGFloat = width) {
                let font = mono ? UIFont.monospacedSystemFont(ofSize: size, weight: weight) : UIFont.systemFont(ofSize: size, weight: weight)
                let style = NSMutableParagraphStyle()
                style.alignment = right ? .right : .left
                (s as NSString).draw(in: CGRect(x: x, y: y, width: w, height: size * 1.4), withAttributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
            }
            func row(_ label: String, _ value: String, bold: Bool = false) {
                text(label, size: 13, weight: bold ? .bold : .regular, w: width * 0.6)
                text(value, size: 13, weight: bold ? .bold : .medium, mono: true, right: true)
                y += 22
                ctx.cgContext.setStrokeColor(UIColor(white: 0.88, alpha: 1).cgColor)
                ctx.cgContext.move(to: CGPoint(x: margin, y: y - 4))
                ctx.cgContext.addLine(to: CGPoint(x: margin + width, y: y - 4))
                ctx.cgContext.strokePath()
            }
            func block(_ title: String, _ s: Summary) {
                text(title, size: 15, weight: .bold, color: ink)
                y += 26
                row("Cash tips", s.cash.money)
                row("Card tips", s.card.money)
                row("Tip-outs paid", s.tipOut.deduction)
                row("Net tips", s.net.money, bold: true)
                row("Shifts logged", "\(s.shifts)")
                row("Hours", s.hours.hoursText)
                y += 14
            }

            text("Tips for \(String(report.year))", size: 26, weight: .heavy, color: ink)
            y += 40
            text("Counted · totals from the shifts you logged", size: 11, color: gray)
            y += 32
            block("All jobs", report.total)
            for job in report.byJob where report.byJob.count > 1 {
                if y > 600 { ctx.beginPage(); y = margin }
                block(job.name, job.summary)
            }
            y = max(y, 680)
            text("These figures come from the shifts you entered in Counted. Check them against your W-2, 1099 and Form 4137 before you file. This is not tax advice.",
                 size: 10, color: gray)
        }
    }
}
