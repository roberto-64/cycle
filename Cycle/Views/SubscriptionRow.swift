import SwiftUI

/// One subscription in the Home list: logo tile, name, details, amount, renewal and progress bar.
struct SubscriptionRow: View {
    let subscription: Subscription
    @Environment(\.appAccent) private var accent

    private var initial: String {
        String(subscription.name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased()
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

    var body: some View {
        let days = subscription.daysUntilRenewal()
        VStack(spacing: Space.s1) {
            HStack(spacing: Space.s2) {
                Text(initial)
                    .serif(17)
                    .foregroundStyle(accent.color)
                    .frame(width: 40, height: 40)
                    .background(accent.color.opacity(0.14),
                                in: RoundedRectangle(cornerRadius: Radius.square, style: .continuous))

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
                    if subscription.isPaused {
                        Label("In pausa", systemImage: "pause.circle")
                            .font(AppFont.sans(13))
                            .foregroundStyle(Theme.mut)
                    } else {
                        Text(RenewalText.string(days: days))
                            .font(AppFont.sans(13))
                            .foregroundStyle(Theme.mut)
                    }
                }
            }

            progressBar
        }
        .padding(.vertical, Space.s2)
        .overlay(alignment: .bottom) {
            Hairline()
        }
        .contentShape(Rectangle())
    }

    private var progressBar: some View {
        let progress = subscription.isPaused ? 0 : subscription.currentPeriodProgress()
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: Radius.bar, style: .continuous)
                    .fill(Theme.tag)
                RoundedRectangle(cornerRadius: Radius.bar, style: .continuous)
                    .fill(accent.color)
                    .frame(width: geo.size.width * progress)
            }
        }
        .frame(height: 4)
    }
}
