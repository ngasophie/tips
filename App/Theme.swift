import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

extension Color {
    /// A colour that changes with light and dark appearance.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// Colours from the app icon and the design canvas. Most adapt to dark mode; `deep` and `cream`
/// are fixed, for the Pro screen and for text on the dark cards.
enum Tokens {
    static let deep = Color(hex: 0x0E3B3A)
    static let cream = Color(hex: 0xF4EFE4)
    static let brass = Color(hex: 0xF0C46A)

    /// Tint, outlines and chart bars.
    static let ink = Color(light: 0x0E3B3A, dark: 0x7FD0C8)
    /// The big card at the top of a screen.
    static let hero = Color(light: 0x0E3B3A, dark: 0x1F5753)
    static let text = Color(light: 0x14201F, dark: 0xF1ECDF)
    static let paper = Color(light: 0xF4EFE4, dark: 0x0F1918)
    static let slip = Color(light: 0xFFFDF7, dark: 0x1A2826)
    static let orange = Color(light: 0xC8421A, dark: 0xD9532B)
    static let green = Color(light: 0x1F6B4F, dark: 0x5CC79A)
    static let tipOut = Color(light: 0xB23A14, dark: 0xFF8A5C)
    static let line = Color(light: 0xE6DFCC, dark: 0x2C3D3A)
    static let muted = Color(light: 0x4A5A57, dark: 0xA9B8B4)
    static let note = Color(light: 0xE9E2CF, dark: 0x223230)
}

extension Font {
    /// Amounts use a monospaced face so the digits line up like a receipt.
    static func money(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    static func ui(_ style: Font.TextStyle, _ weight: Font.Weight = .regular) -> Font {
        .system(style, design: .rounded, weight: weight)
    }
}

extension Double {
    static var currencyCode: String { Locale.current.currency?.identifier ?? "USD" }

    /// "$178.80"
    var money: String { formatted(.currency(code: Self.currencyCode)) }

    /// "$1,412", for charts and goals.
    var moneyWhole: String { formatted(.currency(code: Self.currencyCode).precision(.fractionLength(0))) }

    /// "−$31.20" for a deduction.
    var deduction: String { self == 0 ? money : "−" + abs(self).money }

    /// "6.5"
    var hoursText: String { formatted(.number.precision(.fractionLength(0...2))) }
}

struct Card<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Tokens.slip, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var fill: Color = Tokens.orange
    var text: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ui(.headline, .heavy))
            .foregroundStyle(text)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(fill.opacity(configuration.isPressed ? 0.85 : 1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct OutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ui(.headline, .heavy))
            .foregroundStyle(Tokens.ink)
            .frame(maxWidth: .infinity, minHeight: 52)
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Tokens.ink, lineWidth: 2))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// The dark card at the top of a screen: a caption, one big amount, one detail line.
struct HeroCard: View {
    let caption: LocalizedStringKey
    let amount: Double
    var detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(caption).font(.ui(.footnote, .semibold)).textCase(.uppercase).tracking(0.5).opacity(0.8)
            Text(amount.money).font(.money(42)).minimumScaleFactor(0.6).lineLimit(1)
            if let detail { Text(detail).font(.ui(.subheadline)).opacity(0.9) }
        }
        .foregroundStyle(Tokens.cream)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.hero, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

struct AmountRow: View {
    let label: Text
    let value: String
    var color: Color = Tokens.text
    var bold = false

    init(label: LocalizedStringKey, value: String, color: Color = Tokens.text, bold: Bool = false) {
        self.label = Text(label); self.value = value; self.color = color; self.bold = bold
    }

    init(verbatim: String, value: String, color: Color = Tokens.text, bold: Bool = false) {
        self.label = Text(verbatim: verbatim); self.value = value; self.color = color; self.bold = bold
    }

    var body: some View {
        HStack {
            label.font(.ui(.body, bold ? .heavy : .semibold))
            Spacer()
            Text(value).font(.money(16, bold ? .bold : .medium)).foregroundStyle(color)
        }
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }
}
