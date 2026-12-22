import SwiftUI

/// One subscription in the Home list: a ring (how far the current period has run) around the category icon in a circle,
/// name and details, amount, and when it renews. Renewals within a week get a coloured tag.
struct SubscriptionRow: View {
    let subscription: Subscription
    /// The ring draws a moment after the row has arrived.
    @Environment(\.entrance) private var entrance

    @State private var ringShown = false
    @State private var wiggle = false

    private var tint: Color { subscription.tint }

    private var progress: Double {
        subscription.isPaused ? 0 : subscription.currentPeriodProgress()
    }

    private var details: String {
        var parts: [String] = []
        if let name = subscription.category?.name {
            parts.append(name)
        }
        parts.append(subscription.cycleLabel)
        if subscription.isInTrialNow {
            parts.append("Prova")
        }
        return parts.joined(separator: " · ")
    }

    private var symbol: String {
        subscription.category?.symbol ?? "square.stack"
    }

    /// Renews within a week (and is not paused): worth a tag.
    private var isSoon: Bool {
        !subscription.isPaused && subscription.daysUntilCharge() <= 7
    }

    var body: some View {
        HStack(spacing: Space.s2) {
            ringIcon

            VStack(alignment: .leading, spacing: Space.s0) {
                Text(subscription.name)
                    .serif(17)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(details)
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
                    .lineLimit(1)
            }

            Spacer(minLength: Space.s1)

            VStack(alignment: .trailing, spacing: Space.s0) {
                Text(Money.string(Double(subscription.amountCents)))
                    .serif(17)
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                whenView
            }
        }
        .padding(.vertical, Space.s2)
        .overlay(alignment: .top) {
            Hairline()
        }
        .contentShape(Rectangle())
        .onChange(of: entrance.shown, initial: true) { _, now in
            guard now, !ringShown else { return }
            withAnimation(Motion.bounce?.delay(entrance.delay + 0.2)) { ringShown = true }
        }
    }

    // MARK: Pieces

    private var ringIcon: some View {
        ZStack {
            Circle()
                .stroke(Theme.line, lineWidth: 3)
            Circle()
                .trim(from: 0, to: ringShown ? progress : 0)
                .stroke(tint, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
            // A circle that fills the whole ring (the ring is 3 thick, so 48 leaves a hair of space).
            Image(systemName: symbol)
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(subscription.tintInk)
                .frame(width: 48, height: 48)
                .background(tint.opacity(0.7), in: Circle())
                .opacity(subscription.isPaused ? 0.5 : 1)
        }
        .frame(width: 56, height: 56)
    }

    @ViewBuilder
    private var whenView: some View {
        if subscription.isPaused {
            Label("In pausa", systemImage: "pause.circle")
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
        } else if let end = subscription.plannedEndDay {
            // Paid only a fixed number of times: when it ends, instead of when it renews.
            Text(EndText.string(end))
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
        } else if isSoon {
            // Gives a little wiggle every few seconds, to catch the eye.
            Text(RenewalText.string(days: subscription.daysUntilCharge()))
                .font(AppFont.sans(13, .semibold))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, Space.s1)
                .padding(.vertical, Space.s0)
                .background(tint.opacity(0.2), in: RoundedRectangle(cornerRadius: Radius.tag, style: .continuous))
                .rotationEffect(.degrees(wiggle ? -6 : 0))
                .scaleEffect(wiggle ? 1.12 : 1)
                .task { await wiggleForever() }
        } else {
            Text(RenewalText.string(days: subscription.daysUntilCharge()))
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
        }
    }

    /// Waits a few seconds, wiggles the tag once, repeats. Stops by itself when the row leaves the screen.
    @MainActor
    private func wiggleForever() async {
        guard !Motion.reduced else { return }
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        while !Task.isCancelled {
            withAnimation(Motion.press) { wiggle = true }
            try? await Task.sleep(nanoseconds: 180_000_000)
            withAnimation(Motion.press) { wiggle = false }
            try? await Task.sleep(nanoseconds: 4_500_000_000)
        }
    }
}
