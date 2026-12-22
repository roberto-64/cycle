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

    init(hex: UInt32) {
        self.init(UIColor(hex: hex))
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
    /// Red, used ONLY for deleting (the swipe action and its confirmation): the one exception to "no red".
    static let danger = Color(lightHex: 0xC23A30, darkHex: 0xFF7066)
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
    static var reduced: Bool { UIAccessibility.isReduceMotionEnabled }

    /// Something counts as "on screen" when its top edge is above this line (the tab bar covers about the last 100 pt).
    static var revealLine: CGFloat { UIScreen.main.bounds.height - 130 }

    /// Nothing waits to be scrolled to: with Reduce Motion there is no entrance, and VoiceOver must find everything.
    static var showsAtOnce: Bool { reduced || UIAccessibility.isVoiceOverRunning }

    /// The one everyday spring. Off when Reduce Motion is on.
    static var spring: Animation? {
        reduced ? nil : .spring(response: 0.35, dampingFraction: 0.85)
    }

    /// Bouncy spring: things arriving on screen, the category bar, the rings. Overshoots, then settles.
    static var bounce: Animation? {
        reduced ? nil : .spring(response: 0.6, dampingFraction: 0.62)
    }

    /// Settling after a swipe: lively, with a visible overshoot (same as Scoot).
    static var snap: Animation? {
        reduced ? nil : .spring(response: 0.36, dampingFraction: 0.6)
    }

    /// Smooth spring with NO overshoot: for things that must not go past their final size or position
    /// (the category bar would otherwise stretch beyond the screen edge before settling).
    static var glide: Animation? {
        reduced ? nil : .spring(response: 0.7, dampingFraction: 1)
    }

    /// `snap`, but starting at the finger's speed: after a flick the row keeps moving instead of restarting from
    /// standstill. `velocity` is the finger's speed divided by the distance left to travel (see SwipeToDelete).
    /// Same spring as `snap` (response 0.36, damping 0.6), written as stiffness and damping.
    static func snap(velocity: Double) -> Animation? {
        guard !reduced else { return nil }
        let response = 0.36, damping = 0.6
        let stiffness = pow(2 * Double.pi / response, 2)
        let friction = 4 * Double.pi * damping / response
        return .interpolatingSpring(mass: 1, stiffness: stiffness, damping: friction,
                                    initialVelocity: min(20, max(-20, velocity)))
    }

    /// Pressing and releasing a button: squashes fast, springs back with a wobble.
    static var press: Animation? {
        reduced ? nil : .spring(response: 0.4, dampingFraction: 0.5)
    }

    /// Counting a number up: smooth, slows down and lands exactly on the value (never passes it).
    static var count: Animation? {
        reduced ? nil : .easeOut(duration: 1.1)
    }
}

/// What a view inside a `popIn` block needs to know to play along (a ring that draws, a bar that grows): whether the
/// block has started to arrive, and how long that start waits. Outside a `popIn` block: already there.
struct Entrance: Equatable {
    var shown = true
    var delay: Double = 0
}

private struct EntranceKey: EnvironmentKey {
    static let defaultValue = Entrance()
}

/// Remembers when a screen started to arrive: the moment its first `popIn` block played. The `delay` of every block counts
/// from there, so the pieces arrive one after the other when the screen opens, while something added or scrolled to
/// later does not wait at all (build 24). Each screen keeps its own.
final class EntranceClock {
    var start: Date?
}

private struct EntranceClockKey: EnvironmentKey {
    static let defaultValue: EntranceClock? = nil
}

extension EnvironmentValues {
    var entrance: Entrance {
        get { self[EntranceKey.self] }
        set { self[EntranceKey.self] = newValue }
    }

    var entranceClock: EntranceClock? {
        get { self[EntranceClockKey.self] }
        set { self[EntranceClockKey.self] = newValue }
    }
}

/// Everything that arrives on screen jumps up with a bounce, one after the other (`delay`), and only when it is really
/// on screen: what is further down waits until it is scrolled to (build 24; it used to play unseen).
struct PopIn: ViewModifier {
    let delay: Double
    @Environment(\.entranceClock) private var clock
    @State private var shown = false
    /// The delay it really waited (see `EntranceClock`).
    @State private var waited: Double = 0

    func body(content: Content) -> some View {
        content
            .environment(\.entrance, Entrance(shown: shown, delay: waited))
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown ? 1 : 0.9)
            .offset(y: shown ? 0 : 36)
            // Measured on the resting place, not on the moving content. Gone once it has played.
            .background {
                if !shown {
                    GeometryReader { geo in
                        Color.clear
                            .onChange(of: geo.frame(in: .global).minY < Motion.revealLine, initial: true) { _, near in
                                if near || Motion.showsAtOnce { enter() }
                            }
                    }
                }
            }
    }

    private func enter() {
        guard !shown else { return }
        let start = clock?.start ?? Date.now
        clock?.start = start
        waited = max(0, delay - Date.now.timeIntervalSince(start))
        withAnimation(Motion.bounce?.delay(waited)) { shown = true }
    }
}

/// A bar that grows up from the floor with a bounce, together with the `popIn` block it is in.
struct GrowUp: ViewModifier {
    /// Extra wait after the block (bars grow one after the other).
    var delay: Double
    @Environment(\.entrance) private var entrance
    @State private var grown = false
    @State private var base: Double = 0

    func body(content: Content) -> some View {
        content
            .scaleEffect(x: 1, y: grown ? 1 : 0.001, anchor: .bottom)
            .animation(Motion.bounce?.delay(base + delay), value: grown)
            .onChange(of: entrance.shown, initial: true) { old, now in
                guard now, !grown else { return }
                // A bar added to a chart that is already there (another period) does not wait for the block again.
                base = old == now ? 0 : entrance.delay + 0.15
                grown = true
            }
    }
}

extension View {
    func popIn(delay: Double = 0) -> some View {
        modifier(PopIn(delay: delay))
    }
}

/// Squashes a little while pressed, springs back when let go.
struct PressStyle: ButtonStyle {
    var scale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(Motion.press, value: configuration.isPressed)
    }
}

/// Like `PressStyle` but bigger: the + shrinks, turns 135° while held, and swings back with a wobble.
struct PlusPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .rotationEffect(.degrees(configuration.isPressed ? 135 : 0))
            .scaleEffect(configuration.isPressed ? 0.8 : 1)
            .animation(Motion.press, value: configuration.isPressed)
    }
}

// MARK: - Category colours

/// One colour per category: the "Pastello" set chosen on 12 Nov 2026 (the hues of the app icon in soft tones).
/// Same in light and dark. The category circle is filled with the pastel at 70% and the icon inside is drawn in
/// `inks` (the pastel mixed with dark), because a pastel icon on a pastel circle cannot be read.
/// The last one is the neutral grey of "Altro".
enum CategoryPalette {
    private static let fills: [UInt32] = [
        0xCFE0A0,  // 0 Lime (Salute)
        0xF2DC9B,  // 1 Burro (Streaming)
        0xD9A8CC,  // 2 Rosa (Musica)
        0xA5DAD6,  // 3 Menta (Giochi)
        0xA9C9F5,  // 4 Cielo (Cloud)
        0xF5C49A,  // 5 Pesca (Casa)
        0xA8D8B9,  // 6 Salvia (Software)
        0xBFC3F0,  // 7 Lavanda (Notizie)
        0xEFB9AB,  // 8 Corallo (Assicurazioni)
        0xCFCBC4  // 9 Neutro (Altro)
    ]
    private static let inkHex: [UInt32] = [0x6F7456, 0x7E7254, 0x745C68, 0x5E716C, 0x5F6A79, 0x7F6853, 0x5F7060, 0x696777, 0x7D635A, 0x6F6B65]

    static let colors: [Color] = fills.map { Color(hex: $0) }
    static let inks: [Color] = inkHex.map { Color(hex: $0) }

/// How many colours a user-made category can get (all but the neutral one).
    static var pickableCount: Int { colors.count - 1 }
    static var neutralIndex: Int { colors.count - 1 }

    static func color(_ index: Int) -> Color {
        guard index >= 0, index < colors.count else { return colors[neutralIndex] }
        return colors[index]
    }

    /// The dark version of a category colour, for icons drawn on top of its pastel circle.
    static func ink(_ index: Int) -> Color {
        guard index >= 0, index < inks.count else { return inks[neutralIndex] }
        return inks[index]
    }
}

extension Category {
    var tint: Color { CategoryPalette.color(colorIndex) }
    /// Icon colour on the pastel circle.
    var tintInk: Color { CategoryPalette.ink(colorIndex) }
}

extension Subscription {
    /// The colour of its category (grey when it has none).
    var tint: Color { category?.tint ?? CategoryPalette.color(-1) }
    var tintInk: Color { category?.tintInk ?? CategoryPalette.ink(-1) }
}

/// A number that counts up smoothly: change `value` inside `withAnimation` and the digits run.
struct CountingNumber: View, Animatable {
    var value: Double
    var size: CGFloat

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(Money.number(value))
            .font(AppFont.serif(size))
            .tracking(-size * 0.01)
            .monospacedDigit()
    }
}

enum Haptics {
    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    /// A gentle tap (soft impact style) for actions that used to use the strong notification buzz,
    /// like tapping Elimina. `intensity` is 0...1.
    static func soft(_ intensity: CGFloat = 0.5) {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: intensity)
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    // MARK: Playful patterns (hold-to-confirm payments)

    /// One tap: style, strength 0...1, wait before the NEXT tap in seconds.
    typealias Tap = (style: UIImpactFeedbackGenerator.FeedbackStyle, intensity: CGFloat, wait: Double)

    private static let boingTaps: [Tap] = [(.heavy, 1.0, 0.09), (.medium, 0.75, 0.08), (.light, 0.5, 0)]

    /// Plays taps one after another.
    static func pattern(_ taps: [Tap]) {
        Task { @MainActor in
            for tap in taps {
                UIImpactFeedbackGenerator(style: tap.style).impactOccurred(intensity: tap.intensity)
                if tap.wait > 0 { try? await Task.sleep(nanoseconds: UInt64(tap.wait * 1_000_000_000)) }
            }
        }
    }

    /// The row is full: a big thump that bounces twice and settles ("boing"), in time with the row's bounce.
    static func boing() {
        pattern(boingTaps)
    }

    /// A confirmation taken back: a quick step down, the opposite of the boing.
    static func undo() {
        let taps: [Tap] = [(.medium, 0.8, 0.07), (.soft, 0.6, 0)]
        pattern(taps)
    }

    /// "Conferma tutti": one quick tap per payment (up to 6), then the boing.
    static func cascade(_ count: Int) {
        var taps: [Tap] = []
        for i in 0..<min(max(count, 1), 6) {
            taps.append((.rigid, CGFloat(0.5 + 0.08 * Double(i)), 0.06))
        }
        pattern(taps + boingTaps)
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
            // Squashes and springs back like every other button (build 19; it used to only dim).
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(Motion.press, value: configuration.isPressed)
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
        .buttonStyle(PressStyle())
    }
}


// MARK: - Toggle

/// The on/off switch used everywhere: flat (no shadow), a pill track and a round knob.
/// Fun but calm: the knob stretches while pressed, slides with a bounce and a small overshoot,
/// the track changes colour, and a light tap is felt. Off: grey knob on a quiet track. On: accent track, light knob.
struct BounceToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Space.s2) {
            configuration.label
            Spacer(minLength: Space.s2)
            Button {
                configuration.isOn.toggle()
                Haptics.selection()
            } label: {
                Color.clear.frame(width: BounceSwitch.trackWidth, height: BounceSwitch.trackHeight)
            }
            .buttonStyle(BounceSwitchButtonStyle(isOn: configuration.isOn))
            .accessibilityValue(configuration.isOn ? "Attivo" : "Disattivo")
        }
    }
}

private enum BounceSwitch {
    static let trackWidth: CGFloat = 56
    static let trackHeight: CGFloat = 32
    static let inset: CGFloat = 4
    static let knob: CGFloat = 24
}

/// Draws the switch for the current state; `isPressed` makes the knob stretch.
private struct BounceSwitchButtonStyle: ButtonStyle {
    let isOn: Bool
    @Environment(\.appAccent) private var accent

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let knobWidth = pressed ? BounceSwitch.knob + 8 : BounceSwitch.knob
        let travel = BounceSwitch.trackWidth - BounceSwitch.inset - knobWidth
        return ZStack(alignment: .leading) {
            Capsule()
                .fill(isOn ? accent.color : Theme.tag)
                .overlay(Capsule().stroke(isOn ? accent.color : Theme.line, lineWidth: 1))
            Capsule()
                .fill(isOn ? Theme.btnFg : Theme.mut)
                .frame(width: knobWidth, height: BounceSwitch.knob)
                .offset(x: isOn ? travel : BounceSwitch.inset)
        }
        .frame(width: BounceSwitch.trackWidth, height: BounceSwitch.trackHeight)
        // The slide overshoots a little (bouncy); the stretch and the colour follow the press.
        .animation(Motion.bounce, value: isOn)
        .animation(Motion.press, value: pressed)
        .contentShape(Rectangle())
    }
}
