import SwiftUI
import AppKit

/// Tidy's design system: one brand accent, semantic risk colours, spacing, radii and shared styles.
enum Theme {
    // MARK: Colours
    static func dynamic(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light })
    }
    static let accent = dynamic(light: NSColor(red: 0.00, green: 0.60, blue: 0.60, alpha: 1),
                                dark: NSColor(red: 0.20, green: 0.78, blue: 0.74, alpha: 1))
    static let accentDeep = dynamic(light: NSColor(red: 0.00, green: 0.45, blue: 0.50, alpha: 1),
                                    dark: NSColor(red: 0.07, green: 0.58, blue: 0.60, alpha: 1))
    static let safe = Color.green
    static let checkFirst = Color.orange
    static let careful = Color.red
    static let warning = Color.orange
    static let danger = Color.red

    static let cardFill = dynamic(light: NSColor.white.withAlphaComponent(0.85),
                                  dark: NSColor.white.withAlphaComponent(0.06))
    static let cardStroke = dynamic(light: NSColor.black.withAlphaComponent(0.07),
                                    dark: NSColor.white.withAlphaComponent(0.10))

    static var brandGradient: LinearGradient {
        LinearGradient(colors: [accent, accentDeep], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    // MARK: Metrics
    enum Space { static let xs: CGFloat = 4, s: CGFloat = 8, m: CGFloat = 16, l: CGFloat = 24, xl: CGFloat = 32 }
    enum Radius { static let s: CGFloat = 8, m: CGFloat = 12, l: CGFloat = 18 }

    // MARK: Typography
    enum Font {
        static let hero = SwiftUI.Font.system(size: 30, weight: .bold, design: .rounded)
        static let title = SwiftUI.Font.system(size: 20, weight: .semibold, design: .rounded)
        static let number = SwiftUI.Font.system(size: 34, weight: .bold, design: .rounded)
    }

    /// Colour for how full the disk is: brand colour, then orange at 75%, red at 90%.
    static func fillColor(_ fraction: Double) -> Color {
        fraction > 0.9 ? danger : (fraction > 0.75 ? warning : accent)
    }
}

/// Soft window backdrop with a hint of brand colour.
struct TidyBackground: View {
    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            RadialGradient(colors: [Theme.accent.opacity(0.14), .clear],
                           center: .topLeading, startRadius: 0, endRadius: 520)
            RadialGradient(colors: [Theme.accent.opacity(0.07), .clear],
                           center: .bottomTrailing, startRadius: 0, endRadius: 480)
        }
        .ignoresSafeArea()
    }
}

struct CardModifier: ViewModifier {
    var padding: CGFloat = Theme.Space.m
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Theme.cardFill, in: RoundedRectangle(cornerRadius: Theme.Radius.l, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.l, style: .continuous).strokeBorder(Theme.cardStroke))
            .shadow(color: .black.opacity(0.06), radius: 10, y: 3)
    }
}
extension View {
    func tidyCard(padding: CGFloat = Theme.Space.m) -> some View { modifier(CardModifier(padding: padding)) }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 28).padding(.vertical, 12)
            .frame(minWidth: 180)
            .background(Theme.brandGradient, in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.25)))
            .shadow(color: Theme.accent.opacity(configuration.isPressed ? 0.2 : 0.45), radius: configuration.isPressed ? 4 : 12, y: 4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(isEnabled ? 1 : 0.5)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .medium, design: .rounded))
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(Theme.accent.opacity(configuration.isPressed ? 0.22 : 0.12), in: Capsule())
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle { static var tidyPrimary: PrimaryButtonStyle { .init() } }
extension ButtonStyle where Self == SecondaryButtonStyle { static var tidySecondary: SecondaryButtonStyle { .init() } }
