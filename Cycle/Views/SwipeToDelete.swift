import SwiftUI

/// Wraps a list row so it can be swiped to the left: a soft panel with a trash icon and the word "Elimina" shows
/// behind it (it grows and fades in as you pull), the row springs open and rests there. A long swipe asks to delete
/// straight away. The panel is the soft grey of the app's other buttons, with the icon and the word in red
/// (the one place red is used: it is about deleting).
/// Deleting itself is never done here: `onDelete` only asks the parent, which shows the confirmation.
///
/// Home's list is a plain stack inside a ScrollView (not a `List`), so `.swipeActions` is not available; this does
/// the same job by hand. Only mostly-horizontal drags are used, so vertical scrolling is untouched.
struct SwipeToDelete<Content: View>: View {
    /// Whether the row is resting open (owned by the parent, so that only one row is open at a time).
    let isOpen: Bool
    let onOpenChange: (Bool) -> Void
    /// Called when the trash button is tapped or the row is swiped far: the parent asks "Eliminare «…»?".
    let onDelete: () -> Void
    @ViewBuilder let content: () -> Content

    /// Finger movement while dragging (negative = to the left).
    @State private var drag: CGFloat = 0
    @State private var dragging = false

    /// How far the row slides to show the button, and how far counts as "a long swipe".
    private let reveal: CGFloat = 88
    private let panelWidth: CGFloat = 80
    private let farSwipe: CGFloat = 230

    /// Where the row is right now, with a rubber band once it is pulled past the button.
    private var offset: CGFloat {
        let raw = (isOpen ? -reveal : 0) + drag
        if raw < -reveal {
            return -reveal + (raw + reveal) * 0.5
        }
        return min(0, raw)
    }

    private var progress: CGFloat {
        min(1, max(0, -offset / reveal))
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            deleteButton
            content()
                .background(Theme.bg)
                .overlay {
                    // While open, a tap on the row closes it (instead of opening the row's own action).
                    if isOpen {
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture {
                                withAnimation(Motion.bounce) { onOpenChange(false) }
                            }
                    }
                }
                .offset(x: offset)
        }
        .simultaneousGesture(dragGesture)
        .accessibilityAction(named: "Elimina") { onDelete() }
    }

    private var deleteButton: some View {
        Button {
            Haptics.warning()
            onDelete()
        } label: {
            VStack(spacing: Space.s0) {
                Image(systemName: "trash")
                    .font(.system(size: 20, weight: .regular))
                Text("Elimina")
                    .font(AppFont.sans(13, .semibold))
            }
            .foregroundStyle(Theme.danger)
            .frame(width: panelWidth)
            .frame(maxHeight: .infinity)
            .background(Theme.tag, in: RoundedRectangle(cornerRadius: Radius.square, style: .continuous))
        }
        .buttonStyle(PressStyle())
        // It never touches the row's separator line (8 clear above and below).
        .padding(.vertical, Space.s1)
        .scaleEffect(0.8 + 0.2 * progress, anchor: .trailing)
        .opacity(progress)
        .allowsHitTesting(progress > 0.6)
        .accessibilityHidden(true)
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 16)
            .onChanged { value in
                if !dragging {
                    // Vertical drags are the list scrolling: ignore them.
                    guard abs(value.translation.width) > abs(value.translation.height) * 1.5 else { return }
                    dragging = true
                }
                drag = value.translation.width
            }
            .onEnded { value in
                guard dragging else { return }
                dragging = false
                let base: CGFloat = isOpen ? -reveal : 0
                let raw = base + value.translation.width
                let predicted = base + value.predictedEndTranslation.width
                withAnimation(Motion.bounce) {
                    drag = 0
                    if raw < -farSwipe {
                        // A long swipe: ask right away; the row springs back while the question is on screen.
                        onOpenChange(false)
                        onDelete()
                    } else if raw < -reveal * 0.5 || predicted < -reveal * 1.5 {
                        if !isOpen { Haptics.light() }
                        onOpenChange(true)
                    } else {
                        onOpenChange(false)
                    }
                }
            }
    }
}
