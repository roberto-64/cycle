import SwiftUI

/// One interrupted subscription in the "Interrotti" list at the bottom of Home: a quiet row (muted colours, no ring,
/// no renewal date) saying when it was interrupted, with what it used to cost.
struct InterruptedRow: View {
    let subscription: Subscription

    private var endedText: String {
        // Stopped by hand: "Interrotto il …"; a free trial that just ended: "Prova finita il …"; its fixed number of
        // payments ran out: "Terminato il …".
        let word = subscription.endedAt != nil ? "Interrotto"
            : (subscription.isTrialFinished ? "Prova finita" : "Terminato")
        guard let end = subscription.stoppedDay else { return word }
        let day = end.formatted(.dateTime.day().month(.abbreviated)).replacingOccurrences(of: ".", with: "")
        return "\(word) il \(day)"
    }

    var body: some View {
        HStack(spacing: Space.s2) {
            Image(systemName: subscription.category?.symbol ?? "square.stack")
                .font(.system(size: 19, weight: .regular))
                .foregroundStyle(subscription.tintInk)
                .frame(width: 40, height: 40)
                .background(subscription.tint.opacity(0.7), in: Circle())
                .opacity(0.55)

            VStack(alignment: .leading, spacing: Space.s0) {
                Text(subscription.name)
                    .serif(17)
                    .foregroundStyle(Theme.mut)
                    .lineLimit(1)
                Text(endedText)
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
                    .lineLimit(1)
            }

            Spacer(minLength: Space.s1)

            VStack(alignment: .trailing, spacing: Space.s0) {
                Text(Money.string(Double(subscription.amountCents)))
                    .serif(17)
                    .monospacedDigit()
                    .foregroundStyle(Theme.mut)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(subscription.perText)
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
            }
        }
        .padding(.vertical, Space.s2)
        .overlay(alignment: .top) {
            Hairline()
        }
        .contentShape(Rectangle())
    }
}
