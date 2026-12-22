import SwiftUI
import UIKit
import SwiftData

/// Pagamenti: where each charge is confirmed.
/// - "Da confermare": charges that have come due (oldest first). HOLD a row down: it fills up from the bottom with
///   a rising buzz, and when it is full it gives a stronger tap and stays there, tinted, as confirmed. A confirmed
///   row only leaves this section the next time the app starts. Tap its tick to take the confirmation back.
///   "Conferma tutti" confirms the lot at once.
/// - "Prossimi 30 giorni": what is coming, nothing to do yet.
/// - Then the history of confirmed payments, one group per month. Tap a filled tick to take a confirmation back.
/// The charges themselves are created by `PaymentService`.
struct PaymentsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Payment.dueDate, order: .reverse) private var payments: [Payment]
    @Query(sort: \Subscription.firstPaymentDate) private var subscriptions: [Subscription]

    /// Payments confirmed since the app started. They stay in "Da confermare", looking confirmed, until the next
    /// start (this screen is built once per run, so the set simply starts empty each time).
    @State private var stay: Set<PersistentIdentifier> = []
    /// The payment whose "Quanto hai pagato?" sheet is open (a tap on a row, build 21).
    @State private var amountFor: Payment?
    /// True when that payment is in "Da confermare" (it stays there once confirmed); false for the history below.
    @State private var amountKeepsRow = false
    @State private var clock = EntranceClock()

    private var calendar: Calendar { .current }
    private var today: Date { calendar.startOfDay(for: Date.now) }
    private var tomorrow: Date { calendar.date(byAdding: .day, value: 1, to: today) ?? today }

    private struct Upcoming: Identifiable {
        let id: Int
        let subscription: Subscription
        let date: Date
    }

    private struct MonthGroup: Identifiable {
        let id: Date
        let items: [Payment]
    }

    // MARK: Data

    private func daysFromToday(_ date: Date) -> Int {
        calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: date)).day ?? 0
    }

    private func shortDate(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated)).replacingOccurrences(of: ".", with: "")
    }

    /// "12 nov · ieri", "12 nov · 3 giorni fa".
    private func pendingDetail(_ date: Date) -> String {
        let n = daysFromToday(date)
        let ago: String
        switch n {
        case 0: ago = "oggi"
        case -1: ago = "ieri"
        default: ago = "\(-n) giorni fa"
        }
        return "\(shortDate(date)) · \(ago)"
    }

    private func upcomingItems() -> [Upcoming] {
        var items: [(Subscription, Date)] = []
        for sub in subscriptions where sub.isActive {
            let date = sub.nextCharge(calendar: calendar)
            let n = daysFromToday(date)
            if n >= 1 && n <= 30 { items.append((sub, date)) }
        }
        items.sort { $0.1 < $1.1 }
        return items.enumerated().map { Upcoming(id: $0.offset, subscription: $0.element.0, date: $0.element.1) }
    }

    // MARK: Body

    var body: some View {
        let pending = payments
            .filter { ($0.isPaid ? stay.contains($0.persistentModelID) : $0.dueDate < tomorrow) && $0.subscription != nil }
            .sorted { $0.dueDate < $1.dueDate }
        let paid = payments.filter { $0.isPaid && !stay.contains($0.persistentModelID) && $0.subscription != nil }
        let upcoming = upcomingItems()
        let months = Dictionary(grouping: paid) { payment -> Date in
            calendar.date(from: calendar.dateComponents([.year, .month], from: payment.dueDate)) ?? payment.dueDate
        }
        .map { MonthGroup(id: $0.key, items: $0.value) }
        .sorted { $0.id > $1.id }

        return ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header(pending: pending)
                    if pending.isEmpty && upcoming.isEmpty && months.isEmpty {
                        emptyState
                    } else {
                        if !pending.isEmpty {
                            pendingSection(pending)
                        }
                        if !upcoming.isEmpty {
                            upcomingSection(upcoming)
                        }
                        ForEach(months) { group in
                            monthSection(group)
                        }
                    }
                }
                .padding(.horizontal, Space.s2)
                .padding(.bottom, Space.s6)
            }
            .tabBarSpace()
        }
        .environment(\.entranceClock, clock)
        .sheet(item: $amountFor) { payment in
            PaymentAmountSheet(payment: payment) {
                if amountKeepsRow { stay.insert(payment.persistentModelID) }
            }
        }
    }

    // MARK: Header

    private func header(pending: [Payment]) -> some View {
        let waiting = pending.filter { !$0.isPaid }
        let cents = waiting.reduce(0) { $0 + $1.amountCents }
        let line = waiting.isEmpty
            ? "Tutto confermato"
            : "\(waiting.count) da confermare · \(Money.string(Double(cents)))"
        return VStack(alignment: .leading, spacing: Space.s1) {
            Text("Pagamenti")
                .serif(32)
                .foregroundStyle(Theme.ink)
            Text(line)
                .font(AppFont.sans(15))
                .foregroundStyle(Theme.mut)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Space.s2)
        .popIn()
    }

    // MARK: Sections

    private func sectionTitle(_ title: String, trailing: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .serif(22)
                .foregroundStyle(Theme.ink)
            Spacer()
            Text(trailing)
                .font(AppFont.sans(13))
                .monospacedDigit()
                .foregroundStyle(Theme.mut)
        }
        .padding(.top, Space.s4)
        .padding(.bottom, Space.s1)
    }

    private func pendingSection(_ pending: [Payment]) -> some View {
        let waiting = pending.filter { !$0.isPaid }
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Da confermare")
                    .serif(22)
                    .foregroundStyle(Theme.ink)
                Spacer()
                if waiting.count > 1 {
                    Button {
                        confirmAll(waiting)
                    } label: {
                        Text("Conferma tutti")
                            .font(AppFont.sans(13, .semibold))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, Space.s2)
                            .padding(.vertical, Space.s1)
                            .background(Theme.tag, in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
            }
            // A fixed minimum height: the pill coming and going must never move the rows below.
            .frame(minHeight: 34)
            .padding(.top, Space.s4)
            .padding(.bottom, Space.s0)
            .popIn(delay: 0.1)

            // Stays (like confirmed rows) until the app restarts, so nothing jumps when you confirm the last one.
            if !pending.isEmpty {
                Text("Tieni premuta una riga per confermarla, toccala per cambiare l’importo")
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
                    .padding(.bottom, Space.s1)
                    .popIn(delay: 0.12)
            }

            ForEach(Array(pending.enumerated()), id: \.element.id) { pair in
                if let sub = pair.element.subscription {
                    PaymentRowView(subscription: sub,
                                   detail: pair.element.isPaid
                                       ? "\(shortDate(pair.element.dueDate)) · confermato"
                                       : pendingDetail(pair.element.dueDate),
                                   amountCents: pair.element.amountCents,
                                   isPaid: pair.element.isPaid,
                                   onHoldConfirm: { confirm(pair.element) },
                                   onToggle: { toggle(pair.element) },
                                   onTap: { openAmount(pair.element, keepsRow: true) })
                        .popIn(delay: 0.15 + 0.06 * Double(min(pair.offset, 8)))
                }
            }
        }
    }

    private func upcomingSection(_ upcoming: [Upcoming]) -> some View {
        let cents = upcoming.reduce(0) { $0 + $1.subscription.amountCents }
        return VStack(alignment: .leading, spacing: 0) {
            sectionTitle("Prossimi 30 giorni", trailing: "\(Money.string(Double(cents))) · \(upcoming.count)")
                .popIn(delay: 0.2)
            ForEach(upcoming) { item in
                let n = daysFromToday(item.date)
                PaymentRowView(subscription: item.subscription,
                               detail: "\(shortDate(item.date)) · \(RenewalText.string(days: n))",
                               amountCents: item.subscription.amountCents,
                               isPaid: nil,
                               onHoldConfirm: nil,
                               onToggle: {})
                    .popIn(delay: 0.25 + 0.06 * Double(min(item.id, 8)))
            }
        }
    }

    private func monthSection(_ group: MonthGroup) -> some View {
        let cents = group.items.reduce(0) { $0 + $1.amountCents }
        let title = group.id.formatted(.dateTime.month(.wide).year()).capitalized
        return VStack(alignment: .leading, spacing: 0) {
            sectionTitle(title, trailing: "\(Money.string(Double(cents))) · \(group.items.count)")
                .popIn(delay: 0.3)
            ForEach(group.items) { payment in
                if let sub = payment.subscription {
                    PaymentRowView(subscription: sub,
                                   detail: shortDate(payment.dueDate),
                                   amountCents: payment.amountCents,
                                   isPaid: true,
                                   onHoldConfirm: nil,
                                   onToggle: { toggle(payment) },
                                   onTap: { openAmount(payment, keepsRow: false) })
                        .popIn(delay: 0.3)
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: Space.s2) {
            Image(systemName: "creditcard")
                .font(.system(size: 44, weight: .regular))
                .foregroundStyle(Theme.mut)
            Text("Nessun pagamento")
                .serif(22)
                .foregroundStyle(Theme.ink)
            Text("Qui vedrai lo storico dei pagamenti.")
                .font(AppFont.sans(15))
                .foregroundStyle(Theme.mut)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Space.s7)
        .popIn()
    }

    // MARK: Actions

    private func openAmount(_ payment: Payment, keepsRow: Bool) {
        Haptics.selection()
        amountKeepsRow = keepsRow
        amountFor = payment
    }

    /// The hold finished: the payment is confirmed and stays in "Da confermare" (looking confirmed) until the next start.
    private func confirm(_ payment: Payment) {
        stay.insert(payment.persistentModelID)
        withAnimation(Motion.snap) {
            payment.isPaid = true
            payment.paidDate = Date.now
        }
        try? modelContext.save()
        // No haptic here: the row already played its "boing" when it filled up.
        AppLog.info("Pagamento confermato (tenendo premuto)")
    }

    /// Takes a confirmation back (tap on the filled tick). The payment goes back to waiting.
    private func toggle(_ payment: Payment) {
        stay.remove(payment.persistentModelID)
        withAnimation(Motion.bounce) {
            payment.isPaid = false
            payment.paidDate = nil
        }
        try? modelContext.save()
        Haptics.undo()
        AppLog.info("Conferma pagamento annullata")
    }

    private func confirmAll(_ waiting: [Payment]) {
        withAnimation(Motion.snap) {
            for payment in waiting {
                stay.insert(payment.persistentModelID)
                payment.isPaid = true
                payment.paidDate = Date.now
            }
        }
        try? modelContext.save()
        Haptics.cascade(waiting.count)
        AppLog.info("Confermati \(waiting.count) pagamenti in una volta")
    }
}

/// One payment: the pastel category circle, name and date, amount, and the confirm mark.
/// - `onHoldConfirm` set (rows in "Da confermare"): the WHOLE row is held down to confirm. It fills from the bottom
///   while held (rising buzz), a stronger tap when full, then it stays filled and tinted as confirmed. Let go early
///   and it drains back (nothing is confirmed). The right-hand mark is an empty ring until confirmed.
/// - Confirmed marks (a filled tick) can be tapped to take the confirmation back (`onToggle`).
/// - `isPaid` nil: information only (upcoming).
private struct PaymentRowView: View {
    let subscription: Subscription
    let detail: String
    let amountCents: Int
    let isPaid: Bool?
    let onHoldConfirm: (() -> Void)?
    let onToggle: () -> Void
    /// A quick tap on the row (not the tick): opens "Quanto hai pagato?" (build 21). Nil for upcoming rows.
    var onTap: (() -> Void)? = nil

    @Environment(\.appAccent) private var accent
    /// How full the row is while being held (0...1).
    @State private var progress: CGFloat = 0
    @State private var pressing = false
    @State private var completed = false
    @State private var pop = false
    @State private var hapticTask: Task<Void, Never>?

    /// How long the row has to be held.
    private let holdTime: Double = 0.7

    private var confirmed: Bool { isPaid == true }
    private var holdable: Bool { onHoldConfirm != nil }
    /// A confirmed row in "Da confermare" stays fully tinted; history rows do not.
    private var fillAmount: CGFloat { (confirmed && holdable) ? 1 : progress }

    var body: some View {
        holdWrapped(rowBody)
            // Squashes under the finger: a little while it fills up, like any other row when a tap only opens the amount.
            .scaleEffect(pop ? 1.03 : (pressing ? (confirmed ? 0.98 : 0.985) : 1))
            .animation(Motion.press, value: pressing)
            .onChange(of: confirmed) { _, now in
                // Confirmation taken back: the fill drains away.
                if !now {
                    completed = false
                    withAnimation(Motion.snap) { progress = 0 }
                }
            }
            .onDisappear { hapticTask?.cancel() }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(holdable ? .isButton : [])
            .accessibilityAction(named: confirmed ? "Annulla conferma" : "Conferma pagamento") {
                if confirmed { onToggle() } else { onHoldConfirm?() }
            }
    }

    @ViewBuilder
    private func holdWrapped<V: View>(_ content: V) -> some View {
        if holdable {
            // A quick tap opens the amount sheet; holding still confirms at the expected price.
            content
                .onTapGesture { onTap?() }
                .onLongPressGesture(minimumDuration: holdTime, maximumDistance: 12,
                                    perform: finishHold,
                                    onPressingChanged: pressChanged)
        } else if let onTap {
            content
                .onTapGesture { onTap() }
                // Never completes: it is only here so the row squashes while it is touched (build 24).
                .onLongPressGesture(minimumDuration: 60, maximumDistance: 12, perform: {},
                                    onPressingChanged: { down in
                                        withAnimation(Motion.press) { pressing = down }
                                    })
        } else {
            content
        }
    }

    private var rowBody: some View {
        HStack(spacing: Space.s2) {
            Image(systemName: subscription.category?.symbol ?? "square.stack")
                .font(.system(size: 19, weight: .regular))
                .foregroundStyle(subscription.tintInk)
                .frame(width: 40, height: 40)
                .background(subscription.tint.opacity(0.7), in: Circle())

            VStack(alignment: .leading, spacing: Space.s0) {
                Text(subscription.name)
                    .serif(17)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(detail)
                    .font(AppFont.sans(13))
                    .foregroundStyle(confirmed && holdable ? accent.color : Theme.mut)
                    .lineLimit(1)
            }

            Spacer(minLength: Space.s1)

            Text(Money.string(Double(amountCents)))
                .serif(17)
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            if isPaid != nil {
                mark
            }
        }
        .padding(.vertical, Space.s2)
        // The fill reaches a little past the text on both sides (and the outer padding takes it back).
        .padding(.horizontal, 12)
        .background { fill }
        .overlay(alignment: .top) {
            Hairline().padding(.horizontal, 12)
        }
        .padding(.horizontal, -12)
        .contentShape(Rectangle())
    }

    /// The soft green that rises from the bottom while held, and stays (lighter) once confirmed.
    private var fill: some View {
        RoundedRectangle(cornerRadius: Radius.square, style: .continuous)
            .fill(accent.color.opacity(confirmed && holdable ? 0.22 : 0.45))
            .overlay(alignment: .top) {
                // The bright edge of the rising fill.
                Rectangle()
                    .fill(Color.white.opacity(confirmed ? 0 : 0.55))
                    .frame(height: 2)
            }
            .clipShape(RoundedRectangle(cornerRadius: Radius.square, style: .continuous))
            .scaleEffect(x: 1, y: fillAmount, anchor: .bottom)
            .padding(.vertical, 4)
    }

    /// Right-hand mark: empty ring = waiting; filled tick = confirmed (tap it to take the confirmation back).
    @ViewBuilder
    private var mark: some View {
        if confirmed {
            Button {
                onToggle()
            } label: {
                ZStack {
                    Circle().fill(accent.color)
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.btnFg)
                }
                .frame(width: 32, height: 32)
                .transition(.scale.combined(with: .opacity))
                // A bigger touch area than the circle itself.
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle(scale: 0.85))
            .accessibilityLabel("Annulla conferma")
        } else {
            Circle()
                .stroke(Theme.mut.opacity(0.45), lineWidth: 2)
                .frame(width: 32, height: 32)
                .frame(width: 44, height: 44)
        }
    }

    // MARK: Holding

    private func pressChanged(_ down: Bool) {
        if down {
            withAnimation(Motion.press) { pressing = true }
            // Already confirmed: nothing to fill, the row only answers the touch.
            guard !confirmed else { return }
            completed = false
            withAnimation(.linear(duration: holdTime)) { progress = 1 }
            startBuzz()
        } else {
            withAnimation(Motion.press) { pressing = false }
            hapticTask?.cancel()
            hapticTask = nil
            // Let go too early: the fill drains back and nothing is confirmed.
            if !completed && !confirmed {
                withAnimation(Motion.snap) { progress = 0 }
            }
        }
    }

    private func finishHold() {
        guard !confirmed else { return }
        completed = true
        hapticTask?.cancel()
        hapticTask = nil
        Haptics.boing()
        withAnimation(Motion.bounce) { pop = true }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 160_000_000)
            withAnimation(Motion.bounce) { pop = false }
        }
        onHoldConfirm?()
    }

    /// A "winding up" ratchet while the row fills: crisp ticks that speed up and get stronger, like a spring being
    /// wound, so the boing at the end feels like its release. (Build 17: the old soft purr was too faint to feel.)
    private func startBuzz() {
        hapticTask?.cancel()
        let total = holdTime
        hapticTask = Task { @MainActor in
            let generator = UIImpactFeedbackGenerator(style: .rigid)
            generator.prepare()
            var elapsed = 0.0
            while !Task.isCancelled && elapsed < total - 0.03 {
                let t = elapsed / total
                // Strength 0.4 → 1.0; the gap between ticks shrinks from 0.11 s to 0.03 s (about 11 ticks).
                generator.impactOccurred(intensity: CGFloat(min(1, 0.4 + 0.6 * t)))
                let gap = 0.11 - 0.08 * t
                try? await Task.sleep(nanoseconds: UInt64(gap * 1_000_000_000))
                elapsed += gap
            }
        }
    }
}

/// "Quanto hai pagato?" (build 21): a tap on a payment in Pagamenti. Confirms it with the amount actually paid.
/// When that differs from the subscription's price, "Aggiorna anche il prezzo dell'abbonamento" (on by default) makes
/// it the new price from this payment on. Never retroactive: earlier payments keep their amounts, so Prezzi cambiati
/// and the totals change only from this payment's date.
private struct PaymentAmountSheet: View {
    let payment: Payment
    /// Pagamenti keeps the row in "Da confermare", looking confirmed, until the next start.
    var onConfirmed: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appAccent) private var accent
    @State private var text = ""
    @State private var updatePrice = true
    @State private var loaded = false
    @FocusState private var focused: Bool

    private var cents: Int? {
        guard let value = Money.parseCents(text), value > 0, value <= Money.maxCents else { return nil }
        return value
    }

    /// The subscription's price now, for comparison.
    private var priceCents: Int { payment.subscription?.amountCents ?? payment.amountCents }

    private var differs: Bool {
        guard let cents else { return false }
        return cents != priceCents
    }

    private var subtitle: String {
        let day = payment.dueDate.formatted(.dateTime.day().month(.abbreviated)).replacingOccurrences(of: ".", with: "")
        return "\(payment.subscription?.name ?? "") · \(day)"
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: Space.s2) {
                VStack(alignment: .leading, spacing: Space.s0) {
                    Text("Quanto hai pagato?")
                        .serif(22)
                        .foregroundStyle(Theme.ink)
                    Text(subtitle)
                        .font(AppFont.sans(15))
                        .foregroundStyle(Theme.mut)
                }
                HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
                    Text("€")
                        .serif(22)
                        .foregroundStyle(Theme.mut)
                    TextField("0,00", text: $text)
                        .keyboardType(.decimalPad)
                        .font(AppFont.serif(32))
                        .monospacedDigit()
                        .foregroundStyle(Theme.ink)
                        .focused($focused)
                }
                .padding(.horizontal, Space.s2)
                .padding(.vertical, Space.s1)
                .background(Theme.tag, in: RoundedRectangle(cornerRadius: Radius.square, style: .continuous))
                .accessibilityLabel("Importo pagato")

                if differs {
                    Toggle(isOn: $updatePrice) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Aggiorna anche il prezzo dell’abbonamento")
                                .font(AppFont.sans(15))
                                .foregroundStyle(Theme.ink)
                            Text("Da questo pagamento in poi")
                                .font(AppFont.sans(13))
                                .foregroundStyle(Theme.mut)
                        }
                    }
                    .toggleStyle(BounceToggleStyle())
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                Spacer(minLength: 0)

                Button("Conferma pagamento") {
                    save()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(cents == nil)
                .opacity(cents == nil ? 0.5 : 1)
            }
            .padding(.horizontal, Space.s2)
            .padding(.top, Space.s4)
            .padding(.bottom, Space.s2)
            .animation(Motion.bounce, value: differs)
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
        .presentationBackground(Theme.bg)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            text = Money.editText(cents: payment.amountCents)
            focused = true
        }
    }

    private func save() {
        guard let cents else { return }
        let changePrice = differs && updatePrice
        // First, so the row knows to stay where it is; then the row fills up like after a hold.
        onConfirmed()
        withAnimation(Motion.snap) {
            payment.amountCents = cents
            if !payment.isPaid {
                payment.isPaid = true
                payment.paidDate = Date.now
            }
            if changePrice, let sub = payment.subscription {
                sub.amountCents = cents
            }
        }
        try? modelContext.save()
        // A new price moves today's waiting payment with it (earlier waiting ones keep theirs).
        PaymentService.sync(modelContext)
        Haptics.success()
        AppLog.info(changePrice ? "Pagamento confermato con un nuovo prezzo" : "Pagamento confermato con importo scelto")
        dismiss()
    }
}
