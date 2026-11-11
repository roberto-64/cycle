import SwiftUI
import UIKit

// MARK: - Tokens (see DESIGN.md). Never hard-code colours, sizes or radii in views.

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}

extension Color {
    /// A colour that switches by itself between light and dark mode.
    init(light: UIColor, dark: UIColor) {
        self.init(UIColor { trait in
            trait.userInterfaceStyle == .dark ? dark : light
        })
    }

    init(lightHex: UInt32, darkHex: UInt32) {
        self.init(light: UIColor(hex: lightHex), dark: UIColor(hex: darkHex))
    }
}

enum Theme {
    static let bg = Color(lightHex: 0xF3F1EC, darkHex: 0x121412)
    static let card = Color(lightHex: 0xFFFFFF, darkHex: 0x1B1D1B)
    static let ink = Color(lightHex: 0x1A1816, darkHex: 0xF1F0EB)
    static let mut = Color(lightHex: 0x6F6A63, darkHex: 0xA29E96)
    /// Tag and chip fill, empty progress track.
    static let tag = Color(light: UIColor(hex: 0xEFECE6),
                           dark: UIColor(white: 1, alpha: 0.07))
    /// Every separator line: 1 pt.
    static let line = Color(light: UIColor(hex: 0x281E14, alpha: 0.09),
                            dark: UIColor(white: 1, alpha: 0.12))
    /// Text on an accent-coloured button.
    static let btnFg = Color(lightHex: 0xFFFFFF, darkHex: 0x0C1711)
}

/// Spacing: the 8-pt scale. Nothing else.
enum Space {
    static let s0: CGFloat = 4
    static let s1: CGFloat = 8
    static let s2: CGFloat = 16
    static let s3: CGFloat = 24
    static let s4: CGFloat = 32
    static let s5: CGFloat = 40
    static let s6: CGFloat = 48
    static let s7: CGFloat = 56
    static let s8: CGFloat = 64
}

/// Radius: pills 24, squares 16, tags 8, bars 4.
enum Radius {
    static let pill: CGFloat = 24
    static let square: CGFloat = 16
    static let tag: CGFloat = 8
    static let bar: CGFloat = 4
}

// MARK: - Accent (the one user-changeable colour)

struct AccentPreset: Identifiable {
    let id: String
    let name: String
    let lightHex: UInt32
    let darkHex: UInt32
    var color: Color { Color(lightHex: lightHex, darkHex: darkHex) }
}

enum Accents {
    /// Dark values are the light accent brightened (see DESIGN.md, Dark mode).
    /// Nero is a special case: in dark mode it becomes the ink colour.
    static let all: [AccentPreset] = [
        AccentPreset(id: "forest", name: "Bosco", lightHex: 0x2F7A55, darkHex: 0x54A67B),
        AccentPreset(id: "sea", name: "Mare", lightHex: 0x2F6DB5, darkHex: 0x5298EB),
        AccentPreset(id: "plum", name: "Prugna", lightHex: 0x8E3F7B, darkHex: 0xC064A8),
        AccentPreset(id: "amber", name: "Ambra", lightHex: 0xB85C10, darkHex: 0xED8338),
        AccentPreset(id: "terracotta", name: "Terracotta", lightHex: 0xC8452C, darkHex: 0xFF6B4E),
        AccentPreset(id: "black", name: "Nero", lightHex: 0x161616, darkHex: 0xF1F0EB)
    ]

    static func preset(_ id: String) -> AccentPreset {
        all.first(where: { $0.id == id }) ?? all[0]
    }
}

private struct AppAccentKey: EnvironmentKey {
    static let defaultValue: AccentPreset = Accents.all[0]
}

extension EnvironmentValues {
    var appAccent: AccentPreset {
        get { self[AppAccentKey.self] }
        set { self[AppAccentKey.self] = newValue }
    }
}

// MARK: - Fonts: New York (serif) for headings and money, SF Pro for the rest.
// Allowed sizes: 11, 13, 15, 17, 22, 28, 32.

enum AppFont {
    /// The preview uses serif at bold (700).
    static func serif(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .serif)
    }

    static func sans(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
}

extension Text {
    /// Heading / money style from the preview: serif, bold, letter-spacing -0.01 em.
    func serif(_ size: CGFloat) -> Text {
        self.font(AppFont.serif(size)).tracking(-size * 0.01)
    }
}

// MARK: - Motion and haptics

enum Motion {
    /// The one everyday spring. Off when Reduce Motion is on.
    static var spring: Animation? {
        UIAccessibility.isReduceMotionEnabled ? nil : .spring(response: 0.35, dampingFraction: 0.85)
    }
}

enum Haptics {
    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}

// MARK: - Reusable pieces

/// A 1 pt separator line.
struct Hairline: View {
    var body: some View {
        Rectangle()
            .fill(Theme.line)
            .frame(height: 1)
    }
}

/// Primary button: accent fill, full width, 48 high, pill shape.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.appAccent) private var accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppFont.sans(17, .semibold))
            .foregroundStyle(Theme.btnFg)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(accent.color, in: RoundedRectangle(cornerRadius: Radius.pill, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// A pill-shaped choice button. Selected = accent fill, otherwise the tag fill.
struct ChipButton: View {
    let title: String
    let selected: Bool
    let action: () -> Void
    @Environment(\.appAccent) private var accent

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Text(title)
                .font(AppFont.sans(15))
                .foregroundStyle(selected ? Theme.btnFg : Theme.ink)
                .padding(.horizontal, Space.s2)
                .frame(height: 40)
                .background(selected ? accent.color : Theme.tag, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}
