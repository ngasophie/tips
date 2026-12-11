import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

/// Colours from the app icon and the design canvas: ink green, paper, receipt, total orange.
enum Tokens {
    static let ink = Color(hex: 0x0E3B3A)
    static let text = Color(hex: 0x14201F)
    static let paper = Color(hex: 0xF4EFE4)
    static let slip = Color(hex: 0xFFFDF7)
    static let orange = Color(hex: 0xC8421A)
    static let green = Color(hex: 0x1F6B4F)
    static let brass = Color(hex: 0xF0C46A)
    static let tipOut = Color(hex: 0xB23A14)
    static let line = Color(hex: 0xE6DFCC)
    static let muted = Color(hex: 0x4A5A57)
    static let track = Color(hex: 0xD9D2C0)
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
    let caption: String
    let amount: Double
    var detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(caption).font(.ui(.footnote, .semibold)).textCase(.uppercase).tracking(0.5).opacity(0.8)
            Text(amount.money).font(.money(42)).minimumScaleFactor(0.6).lineLimit(1)
            if let detail { Text(detail).font(.ui(.subheadline)).opacity(0.9) }
        }
        .foregroundStyle(Tokens.paper)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.ink, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

struct AmountRow: View {
    let label: String
    let value: String
    var color: Color = Tokens.text
    var bold = false

    var body: some View {
        HStack {
            Text(label).font(.ui(.body, bold ? .heavy : .semibold))
            Spacer()
            Text(value).font(.money(16, bold ? .bold : .medium)).foregroundStyle(color)
        }
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }
}
