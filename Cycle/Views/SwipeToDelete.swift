import SwiftUI
import UIKit

/// Wraps a list row so it can be swiped to the left: a soft panel with a trash icon and the word "Elimina" shows
/// behind it. The panel is elastic: it stretches with your finger, the icon pops when a long swipe is "armed",
/// the row springs open and rests there. A long swipe asks to delete straight away. The panel is the soft grey of
/// the app's other buttons, with the icon and the word in red (the one place red is used: it is about deleting).
/// Deleting itself is never done here: `onDelete` only asks the parent, which shows the confirmation.
///
/// Home's list is a plain stack inside a ScrollView (not a `List`), so `.swipeActions` is not available; this does
/// the same job by hand.
///
/// Why UIKit underneath: a SwiftUI drag gesture cannot stop the page from scrolling, and the row's own button
/// still received the finger (so a swipe sometimes opened the edit sheet). Here a transparent UIKit layer sits on
/// the row and owns every touch: it only starts for mostly-horizontal drags (vertical ones go to the page), and
/// the row itself is not touchable, so a swipe can never count as a tap.
struct SwipeToDelete<Content: View>: View {
    /// Whether the row is resting open (owned by the parent, so that only one row is open at a time).
    let isOpen: Bool
    let onOpenChange: (Bool) -> Void
    /// Called when the trash button is tapped or the row is swiped far: the parent asks "Eliminare «…»?".
    let onDelete: () -> Void
    /// A plain tap on the row (when it is closed). While the row is open, a tap just closes it.
    let onTap: () -> Void
    @ViewBuilder let content: () -> Content

    /// Finger movement while dragging (negative = to the left).
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    /// The finger is down on the row (for the little squash).
    @State private var pressed = false
    /// Haptic bookkeeping: each threshold buzzes once per gesture, and again if you cross it back and forth.
    @State private var passedOpen = false
    @State private var armed = false

    /// How far the row slides to show the button, and how far counts as "a long swipe".
    private let reveal: CGFloat = 88
    private let farSwipe: CGFloat = 230
    private let gap: CGFloat = 8

    /// Where the row is right now, with a rubber band once it is pulled past the button.
    private var offset: CGFloat {
        let raw = (isOpen ? -reveal : 0) + drag
        if raw < -reveal {
            return -reveal + (raw + reveal) * 0.6
        }
        return min(0, raw)
    }

    /// 0 = row closed, 1 = button fully shown (can pass 1 while stretching).
    private var progress: CGFloat {
        max(0, -offset / reveal)
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            deleteButton
            content()
                // The row is only to look at: every touch is taken by the layer below.
                .allowsHitTesting(false)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { handleTap() }
                .background(Theme.bg)
                .overlay {
                    SwipeGestureLayer(
                        isOpen: isOpen,
                        onTap: handleTap,
                        onPress: { down in
                            withAnimation(Motion.press) { pressed = down }
                        },
                        onPan: handlePan
                    )
                }
                .scaleEffect(pressed && !dragging && !isOpen ? 0.97 : 1)
                .offset(x: offset)
        }
        .accessibilityAction(named: "Elimina") { onDelete() }
    }

    // MARK: The panel

    private var panelWidth: CGFloat {
        max(0, -offset - gap)
    }

    private var deleteButton: some View {
        Button {
            Haptics.warning()
            onDelete()
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: Radius.square, style: .continuous)
                    .fill(Theme.tag)
                RoundedRectangle(cornerRadius: Radius.square, style: .continuous)
                    .fill(Theme.danger.opacity(armed ? 0.14 : 0))
                // The label keeps its size while the panel stretches around it.
                VStack(spacing: Space.s0) {
                    Image(systemName: "trash")
                        .font(.system(size: 20, weight: .regular))
                    Text("Elimina")
                        .font(AppFont.sans(13, .semibold))
                }
                .fixedSize()
                .foregroundStyle(Theme.danger)
                .scaleEffect((0.6 + 0.4 * min(progress, 1)) * (armed ? 1.18 : 1))
                .opacity(min(1, progress * 1.4))
            }
            .frame(width: panelWidth)
            .frame(maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: Radius.square, style: .continuous))
        }
        .buttonStyle(PressStyle())
        // It never touches the row's separator line (8 clear above and below).
        .padding(.vertical, Space.s1)
        .allowsHitTesting(progress > 0.6)
        .accessibilityHidden(true)
    }

    // MARK: Gestures

    private func handleTap() {
        if isOpen {
            withAnimation(Motion.bounce) { onOpenChange(false) }
        } else {
            onTap()
        }
    }

    private func handlePan(_ event: SwipeGestureLayer.PanEvent) {
        switch event {
        case .changed(let x):
            if !dragging { dragging = true }
            // Follows the finger exactly (no animation while dragging).
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { drag = x }
            let raw = (isOpen ? -reveal : 0) + x
            let nowPassedOpen = raw < -reveal * 0.5
            if nowPassedOpen != passedOpen {
                passedOpen = nowPassedOpen
                Haptics.selection()
            }
            let nowArmed = raw < -farSwipe
            if nowArmed != armed {
                withAnimation(Motion.press) { armed = nowArmed }
                if nowArmed { Haptics.light() }
            }
        case .ended(let x, let velocity):
            let base: CGFloat = isOpen ? -reveal : 0
            let raw = base + x
            // Where the finger was heading (a short glide ahead of the current speed).
            let projected = raw + velocity * 0.12
            dragging = false
            passedOpen = false
            withAnimation(Motion.bounce) {
                drag = 0
                armed = false
                if raw < -farSwipe || projected < -farSwipe * 1.15 {
                    // A long swipe: ask right away; the row springs back while the question is on screen.
                    onOpenChange(false)
                    onDelete()
                } else if projected < -reveal * 0.5 {
                    onOpenChange(true)
                } else {
                    onOpenChange(false)
                }
            }
        case .cancelled:
            dragging = false
            passedOpen = false
            withAnimation(Motion.bounce) {
                drag = 0
                armed = false
            }
        }
    }
}

/// A transparent UIKit view laid over the row. It owns the touches so that:
/// - a horizontal drag moves the row and the page never scrolls sideways or up and down during it,
/// - a vertical drag is refused (it never begins), so the page scrolls as usual,
/// - a drag can never also count as a tap.
struct SwipeGestureLayer: UIViewRepresentable {
    enum PanEvent {
        case changed(CGFloat)
        /// Final translation and horizontal speed (points per second).
        case ended(CGFloat, CGFloat)
        case cancelled
    }

    let isOpen: Bool
    let onTap: () -> Void
    let onPress: (Bool) -> Void
    let onPan: (PanEvent) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> TouchView {
        let view = TouchView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.panned(_:)))
        pan.delegate = context.coordinator
        pan.maximumNumberOfTouches = 1
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped))
        tap.delegate = context.coordinator
        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ view: TouchView, context: Context) {
        let c = context.coordinator
        c.isOpen = isOpen
        c.onTap = onTap
        c.onPan = onPan
        view.onPress = onPress
    }

    /// Reports the finger going down and up (for the squash), including when a scroll or a swipe takes over.
    final class TouchView: UIView {
        var onPress: ((Bool) -> Void)?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            super.touchesBegan(touches, with: event)
            onPress?(true)
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            super.touchesEnded(touches, with: event)
            onPress?(false)
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            super.touchesCancelled(touches, with: event)
            onPress?(false)
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var isOpen = false
        var onTap: () -> Void = {}
        var onPan: (PanEvent) -> Void = { _ in }

        @objc func tapped() {
            onTap()
        }

        @objc func panned(_ pan: UIPanGestureRecognizer) {
            // Measured in the window, not in the row: the row itself moves while dragging.
            let x = pan.translation(in: pan.view?.window).x
            switch pan.state {
            case .changed:
                onPan(.changed(x))
            case .ended:
                onPan(.ended(x, pan.velocity(in: pan.view?.window).x))
            case .cancelled, .failed:
                onPan(.cancelled)
            default:
                break
            }
        }

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let v = pan.velocity(in: pan.view)
            let t = pan.translation(in: pan.view)
            // Only clearly horizontal drags; and a closed row only starts towards the left.
            guard abs(v.x) > abs(v.y) * 1.2, abs(t.x) >= abs(t.y) else { return false }
            return isOpen || v.x < 0
        }
    }
}
