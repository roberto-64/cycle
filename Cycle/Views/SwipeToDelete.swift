import SwiftUI
import UIKit

/// A second button next to "Elimina" in the swipe panel (for example "Interrompi" or "Riattiva").
struct SwipeAction {
    let title: String
    let symbol: String
    let tint: Color
    let perform: () -> Void
}

/// Swipe a list row to the left to show a soft panel with a red trash icon and the word "Elimina" behind it,
/// and optionally a second soft button (`secondary`) to its left.
/// Copied from how Scoot does it (WhatsApp style): the page does not scroll while the row is dragged sideways,
/// a flick opens or closes it, pulling past the end stretches with resistance, and it settles with a bounce.
/// Tapping the panel calls `onDelete`; deleting itself is never done here, the parent asks "Eliminare «…»?" first.
/// The panel is the soft grey of the app's other buttons, with the icon and the word in red (the one place red
/// is used: it is about deleting).
///
/// Home's list is a plain stack inside a ScrollView (not a `List`), so `.swipeActions` is not available.
struct SwipeToDelete<Content: View>: View {
    /// Whether the row is resting open (owned by the parent, so that only one row is open at a time).
    let isOpen: Bool
    let onOpenChange: (Bool) -> Void
    /// Optional extra button shown to the left of "Elimina" (Home: "Interrompi"; Interrotti: "Riattiva").
    var secondary: SwipeAction? = nil
    /// Called when the panel is tapped: the parent asks "Eliminare «…»?".
    let onDelete: () -> Void
    /// A plain tap on the row when it is closed (while open, a tap just closes it).
    let onTap: () -> Void
    @ViewBuilder let content: () -> Content

    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var armed = false
    /// When the last sideways drag ended: a finger lifting right after a swipe must never count as a tap.
    @State private var lastDragEnd: Date = .distantPast

    /// How far the row slides, and the clear space between the sliding row and the panel.
    /// One button: 8 + 80. Two buttons: 8 + 76 + 8 + 76.
    private var reveal: CGFloat { secondary == nil ? 88 : 168 }
    private let gap: CGFloat = 8
    private let buttonGap: CGFloat = 8

    /// Resistance when pulling past the end of the panel.
    private func rubber(_ x: CGFloat) -> CGFloat {
        let c: CGFloat = 0.55, d: CGFloat = 120
        return (c * x * d) / (d + c * x)
    }

    private func position(_ raw: CGFloat) -> CGFloat {
        if raw >= 0 { return 0 }
        if -raw <= reveal { return raw }
        return -(reveal + rubber(-raw - reveal))
    }

    private var offset: CGFloat { position((isOpen ? -reveal : 0) + drag) }

    private func close() {
        withAnimation(Motion.snap) {
            onOpenChange(false)
            drag = 0
        }
    }

    private func handleTap() {
        // Ignore the "tap" a finger leaves behind when it lifts after a swipe.
        guard !dragging, Date.now.timeIntervalSince(lastDragEnd) > 0.3 else { return }
        if isOpen {
            close()
        } else {
            onTap()
        }
    }

    var body: some View {
        Button { handleTap() } label: { content() }
            .buttonStyle(PressStyle(scale: 0.98))
            .offset(x: offset)
            .background(alignment: .trailing) { deletePanel }
            // The bridge is laid on the row's own (unmoved) frame, so it always knows where the row is.
            .background(
                SwipeBridge(
                    isOpen: isOpen,
                    onBegan: { dragging = true; armed = isOpen },
                    onChanged: { dx in
                        drag = dx
                        // One tick when the drag crosses the point where the row will stay open.
                        let nowArmed = ((isOpen ? -reveal : 0) + dx) < -reveal * 0.5
                        if nowArmed != armed { armed = nowArmed; Haptics.selection() }
                    },
                    onEnded: { dx, vx in
                        let raw = (isOpen ? -reveal : 0) + dx
                        // Where the row would land if it kept moving for a moment: a flick counts.
                        let projected = raw + vx * 0.2
                        let willOpen = projected < -reveal * 0.5
                        // The settle starts at the finger's speed (build 19): speed divided by the distance
                        // still to travel, which is how a spring's starting speed is measured.
                        let from = position(raw)
                        let distance = (willOpen ? -reveal : 0) - from
                        let velocity = abs(distance) > 1 ? Double(vx / distance) : 0
                        withAnimation(Motion.snap(velocity: velocity)) {
                            onOpenChange(willOpen)
                            drag = 0
                        }
                        dragging = false
                        lastDragEnd = Date.now
                    },
                    onClose: { close() }
                )
            )
            .accessibilityAction(named: "Elimina") { onDelete() }
            .accessibilityActions {
                if let secondary {
                    Button(secondary.title) { secondary.perform() }
                }
            }
    }

    /// The soft panel: it stretches with the row, the icons pop once the row is far enough to stay open.
    /// With two buttons they share the width equally, the extra one on the left.
    private var deletePanel: some View {
        let popped = -offset >= reveal * 0.5
        // The buttons get EXACT widths from the panel width. (Letting them size themselves made each one at least
        // as wide as its label, so with the row closed the panel spilled out past the right edge of the screen.)
        let panelWidth = max(0, -offset - gap)
        let count: CGFloat = secondary == nil ? 1 : 2
        let spacing: CGFloat = secondary == nil ? 0 : buttonGap
        let buttonWidth = max(0, (panelWidth - spacing * (count - 1)) / count)
        return HStack(spacing: spacing) {
            if let secondary {
                panelButton(title: secondary.title, symbol: secondary.symbol, tint: secondary.tint,
                            popped: popped, width: buttonWidth) {
                    Haptics.soft(0.5)
                    secondary.perform()
                }
            }
            panelButton(title: "Elimina", symbol: "trash", tint: Theme.danger,
                        popped: popped, width: buttonWidth) {
                Haptics.soft(0.5)
                onDelete()
            }
        }
        .frame(width: panelWidth)
        // Nothing may show outside the panel's own width (it is 0 while the row is closed).
        .clipped()
        .frame(maxHeight: .infinity)
        // It never touches the row's separator line (8 clear above and below).
        .padding(.vertical, Space.s1)
        .allowsHitTesting(isOpen)
        .accessibilityHidden(true)
    }

    private func panelButton(title: String, symbol: String, tint: Color, popped: Bool, width: CGFloat,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: Radius.square, style: .continuous)
                    .fill(Theme.tag)
                // Nothing is ever cut by the button's edge while dragging (build 19): a sliver of a button shows
                // nothing, a narrow one only the icon, and the word appears once it fits whole.
                if width >= 30 {
                    ViewThatFits(in: .horizontal) {
                        VStack(spacing: Space.s0) {
                            Image(systemName: symbol)
                                .font(.system(size: 20, weight: .regular))
                            Text(title)
                                .font(AppFont.sans(13, .semibold))
                                .lineLimit(1)
                        }
                        Image(systemName: symbol)
                            .font(.system(size: 20, weight: .regular))
                    }
                    .padding(.horizontal, 6)
                    .foregroundStyle(tint)
                    .scaleEffect(popped ? 1 : 0.7)
                    .animation(Motion.bounce, value: popped)
                }
            }
            .frame(width: width)
            .frame(maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: Radius.square, style: .continuous))
        }
        .buttonStyle(PressStyle(scale: 0.94))
    }
}

/// Connects a list row to the page's scroll view so the row can be swiped sideways the way
/// WhatsApp rows are: while the row is being dragged sideways the page cannot scroll, and
/// scrolling the page or tapping somewhere else slides an open row back.
/// (Taken from Scoot's `SwipeRow.swift`.)
struct SwipeBridge: UIViewRepresentable {
    var isOpen: Bool
    var onBegan: () -> Void
    var onChanged: (CGFloat) -> Void
    /// Final sideways distance and speed (points per second, negative = leftwards).
    var onEnded: (CGFloat, CGFloat) -> Void
    var onClose: () -> Void

    func makeUIView(context: Context) -> SwipeBridgeView {
        let v = SwipeBridgeView()
        v.isUserInteractionEnabled = false
        v.backgroundColor = .clear
        return v
    }

    func updateUIView(_ v: SwipeBridgeView, context: Context) {
        v.onBegan = onBegan
        v.onChanged = onChanged
        v.onEnded = onEnded
        v.onClose = onClose
        v.isOpen = isOpen
    }
}

final class SwipeBridgeView: UIView, UIGestureRecognizerDelegate {
    var onBegan: () -> Void = {}
    var onChanged: (CGFloat) -> Void = { _ in }
    var onEnded: (CGFloat, CGFloat) -> Void = { _, _ in }
    var onClose: () -> Void = {}

    var isOpen = false {
        didSet {
            guard isOpen != oldValue else { return }
            if isOpen { startWatchingOutside() } else { stopWatchingOutside() }
        }
    }

    private static let all = NSHashTable<SwipeBridgeView>.weakObjects()
    private weak var scroll: UIScrollView?
    private var pan: UIPanGestureRecognizer?
    private var tap: UITapGestureRecognizer?
    private var lockedScrolling = false
    private var dragging = false

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { attach() } else { detach() }
    }

    private func attach() {
        guard pan == nil else { return }
        var v: UIView? = superview
        while let x = v, !(x is UIScrollView) { v = x.superview }
        guard let sv = v as? UIScrollView else { return }
        scroll = sv
        let p = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        p.delegate = self
        p.maximumNumberOfTouches = 1
        sv.addGestureRecognizer(p)
        pan = p
        Self.all.add(self)
        if isOpen { startWatchingOutside() }
    }

    private func detach() {
        stopWatchingOutside()
        if lockedScrolling { scroll?.isScrollEnabled = true; lockedScrolling = false }
        if let p = pan { p.view?.removeGestureRecognizer(p) }
        pan = nil
        scroll = nil
        Self.all.remove(self)
    }

    deinit {
        if lockedScrolling { scroll?.isScrollEnabled = true }
    }

    // MARK: sideways drag

    // UIView already has a method with this name, so this one must say `override`.
    // It also answers the same question when our pan or tap asks its delegate.
    override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard window != nil else { return false }
        if g === tap { return true }
        guard let pan = g as? UIPanGestureRecognizer else { return false }
        guard bounds.contains(pan.location(in: self)) else { return false }
        let v = pan.velocity(in: self)
        guard abs(v.x) > abs(v.y) * 1.5 else { return false }
        return isOpen || v.x < 0
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }

    @objc private func handlePan(_ g: UIPanGestureRecognizer) {
        switch g.state {
        case .began:
            dragging = true
            // Lock the page: it must not scroll while a row is being dragged sideways.
            if let sv = scroll, sv.isScrollEnabled { sv.isScrollEnabled = false; lockedScrolling = true }
            // Only one row open at a time.
            for other in Self.all.allObjects where other !== self && other.isOpen { other.onClose() }
            onBegan()
        case .changed:
            onChanged(g.translation(in: self).x)
        case .ended, .cancelled, .failed:
            if lockedScrolling { scroll?.isScrollEnabled = true; lockedScrolling = false }
            if dragging {
                dragging = false
                onEnded(g.translation(in: self).x, g.velocity(in: self).x)
            }
        default:
            break
        }
    }

    // MARK: slide back when the person touches or scrolls elsewhere

    private func startWatchingOutside() {
        guard let sv = scroll else { return }
        if tap == nil {
            let t = UITapGestureRecognizer(target: self, action: #selector(handleOutsideTap(_:)))
            t.cancelsTouchesInView = false
            t.delegate = self
            sv.addGestureRecognizer(t)
            tap = t
        }
        sv.panGestureRecognizer.addTarget(self, action: #selector(handleScroll(_:)))
    }

    private func stopWatchingOutside() {
        if let t = tap { t.view?.removeGestureRecognizer(t) }
        tap = nil
        scroll?.panGestureRecognizer.removeTarget(self, action: #selector(handleScroll(_:)))
    }

    @objc private func handleOutsideTap(_ g: UITapGestureRecognizer) {
        guard g.state == .ended, isOpen else { return }
        // A tap on the open row itself is handled by the row (its panel or its own tap).
        if !bounds.contains(g.location(in: self)) { onClose() }
    }

    @objc private func handleScroll(_ g: UIPanGestureRecognizer) {
        guard isOpen, !dragging, g.state == .began || g.state == .changed else { return }
        let t = g.translation(in: g.view)
        if abs(t.y) > abs(t.x) && abs(t.y) > 4 { onClose() }
    }
}
