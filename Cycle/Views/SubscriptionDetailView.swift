import SwiftUI
import SwiftData

/// The page that slides in when a subscription is tapped on Home (build 21).
/// - Top: the category circle with its ring, name, "Categoria · Mensile", the price.
/// - Three numbers: Prossimo addebito, Speso finora, All'anno.
/// - The facts (category, cycle, start, reminder, and trial / duration / pause / notes when set).
/// - Storico pagamenti, newest first; a change of price shows as a small "12,99 → 13,99" between two payments.
/// - Actions: Metti in pausa / Riprendi (or Riattiva when interrupted), Interrompi, Elimina abbonamento.
/// "Modifica" at the top right opens the same edit sheet as before (without its delete row: deleting lives here).
struct SubscriptionDetailView: View {
    let subscription: Subscription
    /// Home leaves this page first, then deletes (a page must never show a subscription that no longer exists).
    var onDelete: (Subscription) -> Void
    /// Home opens its Interrotti list, so the subscription is easy to find there afterwards.
    var onStopped: () -> Void = {}

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appAccent) private var accent

    @State private var editing = false
    @State private var pausing = false
    @State private var confirmStop = false
    @State private var confirmDelete = false
    @State private var confirmRestart = false
    @State private var ringShown = false
    @State private var clock = EntranceClock()

    private var calendar: Calendar { .current }
    private var today: Date { calendar.startOfDay(for: Date.now) }

    var body: some View {
        // This page can be open under two tabs (Home and Calendario). If the subscription is deleted from the other one,
        // or replaced by a restored backup, there is nothing left to read: show an empty page and go back.
        if subscription.modelContext == nil {
            Theme.bg.ignoresSafeArea()
                .onAppear { dismiss() }
        } else {
            page
        }
    }

    private var page: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    hero
                    numbers
                    facts
                    history
                    actions
                }
                .padding(.horizontal, Space.s2)
                .padding(.bottom, Space.s6)
            }
            .tabBarSpace()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Modifica") {
                    Haptics.selection()
                    editing = true
                }
                .font(AppFont.sans(17))
            }
        }
        .tint(accent.color)
        .sheet(isPresented: $editing) {
            SubscriptionFormView(subscription: subscription, allowsDelete: false)
        }
        .sheet(isPresented: $pausing) {
            PauseSheet(subscription: subscription)
        }
        .confirmationDialog("Interrompere «\(subscription.name)»?", isPresented: $confirmStop, titleVisibility: .visible) {
            Button("Interrompi") { stop() }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Non sarà più contato nei totali e nel calendario. Lo storico resta nelle statistiche.")
        }
        .confirmationDialog("Eliminare «\(subscription.name)»?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Elimina", role: .destructive) { onDelete(subscription) }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Verrà eliminato anche tutto il suo storico dei pagamenti.")
        }
        .confirmationDialog(restartTitle, isPresented: $confirmRestart, titleVisibility: .visible) {
            Button(subscription.isInterrupted ? "Riattiva" : "Riprendi") { restart() }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text(restartMessage)
        }
        .environment(\.entranceClock, clock)
        .onAppear {
            guard !ringShown else { return }
            withAnimation(Motion.bounce?.delay(0.25)) { ringShown = true }
        }
    }

    // MARK: Top

    private var subtitle: String {
        if subscription.isInterrupted {
            let word = subscription.endedAt != nil ? "Interrotto"
                : (subscription.isTrialFinished ? "Prova finita" : "Terminato")
            if let day = subscription.stoppedDay { return "\(word) il \(Self.short(day))" }
            return word
        }
        if subscription.isPaused {
            if let until = subscription.pauseUntil { return "In pausa fino al \(Self.long(until))" }
            return "In pausa"
        }
        var parts: [String] = []
        if let name = subscription.category?.name { parts.append(name) }
        parts.append(subscription.cycleLabel)
        if subscription.isInTrialNow { parts.append("Prova") }
        return parts.joined(separator: " · ")
    }

    private var progress: Double {
        (subscription.isPaused || subscription.isInterrupted) ? 0 : subscription.currentPeriodProgress()
    }

    private var hero: some View {
        VStack(spacing: Space.s0) {
            ZStack {
                Circle()
                    .stroke(Theme.line, lineWidth: 5)
                Circle()
                    .trim(from: 0, to: ringShown ? progress : 0)
                    .stroke(subscription.tint, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: subscription.category?.symbol ?? "square.stack")
                    .font(.system(size: 32, weight: .regular))
                    .foregroundStyle(subscription.tintInk)
                    .frame(width: 80, height: 80)
                    .background(subscription.tint.opacity(0.7), in: Circle())
                    .opacity(subscription.isPaused || subscription.isInterrupted ? 0.5 : 1)
            }
            .frame(width: 96, height: 96)
            .padding(.bottom, Space.s1)

            Text(subscription.name)
                .serif(28)
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text(subtitle)
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
                .multilineTextAlignment(.center)
            HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
                Text(Money.string(Double(subscription.amountCents)))
                    .serif(32)
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                Text(subscription.perText)
                    .font(AppFont.sans(15))
                    .foregroundStyle(Theme.mut)
            }
            .padding(.top, Space.s1)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Space.s1)
        .padding(.bottom, Space.s3)
        .popIn()
    }

    // MARK: Three numbers

    private var paid: [Payment] { subscription.payments.filter { $0.isPaid } }

    private var spentCents: Int { paid.reduce(0) { $0 + $1.amountCents } }

    private var nextValue: (value: String, caption: String) {
        if subscription.isInterrupted { return ("—", "nessuno") }
        if subscription.isPaused {
            if let until = subscription.pauseUntil { return ("In pausa", "riprende il \(Self.short(until))") }
            return ("In pausa", "")
        }
        let next = subscription.nextCharge()
        guard next != .distantFuture else { return ("—", "nessuno") }
        let days = subscription.daysUntilCharge()
        return (Self.short(next), RenewalText.string(days: days).lowercased())
    }

    private var numbers: some View {
        let next = nextValue
        return HStack(alignment: .top, spacing: 0) {
            number("Prossimo addebito", next.value, next.caption)
            Rectangle().fill(Theme.line).frame(width: 1)
            number("Speso finora", Money.string(Double(spentCents)),
                   paid.count == 1 ? "1 pagamento" : "\(paid.count) pagamenti")
            Rectangle().fill(Theme.line).frame(width: 1)
            number("All’anno", Money.string(subscription.yearlyCents), "")
        }
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .top) { Hairline() }
        .overlay(alignment: .bottom) { Hairline() }
        .popIn(delay: 0.08)
    }

    private func number(_ label: String, _ value: String, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: Space.s0) {
            Text(label)
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(value)
                .serif(22)
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if !caption.isEmpty {
                Text(caption)
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .padding(.vertical, Space.s2)
        .padding(.horizontal, Space.s1)
        // Same height for the three columns, so the thin lines between them run top to bottom.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: Facts

    private var factLines: [(String, String)] {
        var lines: [(String, String)] = []
        lines.append(("Categoria", subscription.category?.name ?? "Nessuna"))
        lines.append(("Ciclo", subscription.cycleText))
        let start = subscription.payments.map(\.dueDate).min() ?? subscription.firstPaymentDate
        lines.append(("Iniziato il", Self.long(start)))
        lines.append(("Promemoria", reminderText))
        if subscription.isTrial, let end = subscription.trialEndDate {
            let after = subscription.trialEndsAtEnd ? "poi finisce" : "poi si rinnova"
            lines.append(("Prova gratuita", "fino al \(Self.short(end)) · \(after)"))
        }
        if let limit = subscription.paymentLimit {
            lines.append(("Quanto dura", limit == 1 ? "1 pagamento" : "\(limit) pagamenti"))
        }
        let note = subscription.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !note.isEmpty {
            lines.append(("Note", note))
        }
        return lines
    }

    private var reminderText: String {
        guard subscription.reminderEnabled else { return "No" }
        switch subscription.reminderDaysBefore {
        case 0: return "Il giorno stesso"
        case 1: return "1 giorno prima"
        default: return "\(subscription.reminderDaysBefore) giorni prima"
        }
    }

    private var facts: some View {
        VStack(spacing: 0) {
            ForEach(Array(factLines.enumerated()), id: \.offset) { pair in
                HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                    Text(pair.element.0)
                        .foregroundStyle(Theme.mut)
                    Spacer(minLength: Space.s2)
                    Text(pair.element.1)
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.trailing)
                }
                .font(AppFont.sans(15))
                .padding(.vertical, Space.s2)
                .overlay(alignment: .top) { Hairline() }
            }
        }
        .padding(.top, Space.s3)
        .popIn(delay: 0.14)
    }

    // MARK: Storico pagamenti

    /// Payments up to today, newest first.
    private var historyItems: [Payment] {
        subscription.payments
            .filter { calendar.startOfDay(for: $0.dueDate) <= today }
            .sorted { $0.dueDate > $1.dueDate }
    }

    private var history: some View {
        let items = historyItems
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Storico pagamenti")
                    .serif(22)
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text(Money.string(Double(spentCents)))
                    .font(AppFont.sans(13))
                    .monospacedDigit()
                    .foregroundStyle(Theme.mut)
            }
            .padding(.bottom, Space.s1)
            .popIn(delay: 0.2)

            if items.isEmpty {
                Text("Nessun pagamento ancora.")
                    .font(AppFont.sans(15))
                    .foregroundStyle(Theme.mut)
                    .padding(.vertical, Space.s2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .top) { Hairline() }
                    .popIn(delay: 0.26)
            }
            ForEach(Array(items.enumerated()), id: \.element.id) { pair in
                VStack(spacing: 0) {
                    historyRow(pair.element)
                    // The price changed between this payment and the one before it (both confirmed).
                    if pair.offset + 1 < items.count {
                        let older = items[pair.offset + 1]
                        if pair.element.isPaid && older.isPaid && older.amountCents != pair.element.amountCents {
                            priceChange(from: older.amountCents, to: pair.element.amountCents)
                        }
                    }
                }
                .popIn(delay: 0.26 + 0.06 * Double(min(pair.offset, 8)))
            }
        }
        .padding(.top, Space.s4)
    }

    private func historyRow(_ payment: Payment) -> some View {
        HStack(spacing: Space.s2) {
            VStack(spacing: 0) {
                Text(payment.dueDate.formatted(.dateTime.day()))
                    .serif(22)
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                Text(Self.month(payment.dueDate))
                    .font(AppFont.sans(11))
                    .foregroundStyle(Theme.mut)
            }
            .frame(width: 44)

            VStack(alignment: .leading, spacing: 0) {
                Text(Money.string(Double(payment.amountCents)))
                    .serif(17)
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                Text(payment.isPaid ? "Confermato" : "Da confermare")
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
            }
            Spacer(minLength: Space.s1)
            if payment.isPaid {
                ZStack {
                    Circle().fill(accent.color)
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Theme.btnFg)
                }
                .frame(width: 24, height: 24)
            } else {
                Circle()
                    .stroke(Theme.mut.opacity(0.45), lineWidth: 2)
                    .frame(width: 24, height: 24)
            }
        }
        .padding(.vertical, Space.s1)
        .overlay(alignment: .top) { Hairline() }
        .accessibilityElement(children: .combine)
    }

    /// "12,99 → 13,99" in a small pill, centred between two payments.
    private func priceChange(from old: Int, to new: Int) -> some View {
        HStack(spacing: Space.s0) {
            Text(Money.number(Double(old)))
            Image(systemName: "arrow.right")
                .font(.system(size: 11, weight: .semibold))
            Text(Money.number(Double(new)))
        }
        .font(AppFont.sans(13))
        .monospacedDigit()
        .foregroundStyle(Theme.mut)
        .padding(.horizontal, Space.s1)
        .padding(.vertical, Space.s0)
        .background(Theme.tag, in: RoundedRectangle(cornerRadius: Radius.tag, style: .continuous))
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.s1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Prezzo da \(Money.string(Double(old))) a \(Money.string(Double(new)))")
    }

    // MARK: Actions

    private var actions: some View {
        VStack(spacing: 0) {
            if subscription.isInterrupted {
                actionRow("Riattiva", symbol: "arrow.uturn.backward.circle", color: Theme.ink) {
                    confirmRestart = true
                }
            } else {
                if subscription.isPaused {
                    actionRow("Riprendi", symbol: "play.circle", color: Theme.ink) {
                        confirmRestart = true
                    }
                } else {
                    actionRow("Metti in pausa", symbol: "pause.circle", color: Theme.ink) {
                        pausing = true
                    }
                }
                actionRow("Interrompi", symbol: "stop.circle", color: Theme.ink) {
                    confirmStop = true
                }
            }
            actionRow("Elimina abbonamento", symbol: "trash", color: Theme.danger) {
                confirmDelete = true
            }
        }
        .padding(.top, Space.s4)
        .popIn(delay: 0.26)
    }

    private func actionRow(_ title: String, symbol: String, color: Color, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.soft(0.5)
            action()
        } label: {
            HStack(spacing: Space.s2) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .regular))
                    .frame(width: 24)
                Text(title)
                    .font(AppFont.sans(15))
                Spacer()
            }
            .foregroundStyle(color)
            .frame(minHeight: 48)
            .overlay(alignment: .top) { Hairline() }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(scale: 0.98))
    }

    // MARK: Doing

    private var restartTitle: String {
        subscription.isInterrupted ? "Riattivare «\(subscription.name)»?" : "Riprendere «\(subscription.name)»?"
    }

    /// "Oggi è un pagamento, poi ogni 17 del mese."
    private var restartMessage: String {
        let day = calendar.component(.day, from: Date.now)
        let then: String
        if subscription.cycleEvery == 1 {
            switch subscription.cycleUnit {
            case .day: then = "poi ogni giorno"
            case .week: then = "poi ogni \(Date.now.formatted(.dateTime.weekday(.wide)))"
            case .month: then = "poi ogni \(day) del mese"
            case .year: then = "poi ogni \(Self.long(Date.now).components(separatedBy: " ").prefix(2).joined(separator: " "))"
            }
        } else {
            then = "poi \(subscription.cycleText.lowercased()) da oggi"
        }
        return "Oggi è un pagamento, \(then)."
    }

    private func stop() {
        Haptics.soft(0.6)
        withAnimation(Motion.spring) {
            subscription.endedAt = Date.now
        }
        try? modelContext.save()
        PaymentService.sync(modelContext)
        onStopped()
        AppLog.info("Abbonamento interrotto (dettaglio)")
    }

    /// Riprendi / Riattiva: starts again today (today is a payment, then every cycle from today).
    private func restart() {
        let wasInterrupted = subscription.isInterrupted
        Haptics.soft(0.6)
        withAnimation(Motion.spring) {
            subscription.restart(on: Date.now)
        }
        try? modelContext.save()
        PaymentService.sync(modelContext)
        AppLog.info(wasInterrupted ? "Abbonamento riattivato (dettaglio)" : "Abbonamento ripreso")
    }

    // MARK: Dates

    /// "3 gen"
    static func short(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated)).replacingOccurrences(of: ".", with: "")
    }

    /// "3 ago 2026"
    static func long(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).year()).replacingOccurrences(of: ".", with: "")
    }

    /// "DIC"
    static func month(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated)).replacingOccurrences(of: ".", with: "").uppercased()
    }
}

/// "Metti in pausa <name>": until it is resumed by hand (the default), or until a day when it resumes by itself.
/// While paused it stays in the Home list as "In pausa", out of the totals, with no payments or reminders.
struct PauseSheet: View {
    let subscription: Subscription

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appAccent) private var accent
    @State private var byDate = false
    @State private var until: Date = Calendar.current.date(byAdding: .month, value: 1, to: Date.now) ?? Date.now

    private var tomorrow: Date {
        let calendar = Calendar.current
        return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date.now)) ?? Date.now
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: Space.s2) {
                Text("Metti in pausa \(subscription.name)")
                    .serif(22)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                HStack(spacing: Space.s1) {
                    ChipButton(title: "Finché non lo riprendo", selected: !byDate) {
                        withAnimation(Motion.bounce) { byDate = false }
                    }
                    ChipButton(title: "Fino al…", selected: byDate) {
                        withAnimation(Motion.bounce) { byDate = true }
                    }
                }
                if byDate {
                    HStack {
                        Text("Riprende il")
                            .font(AppFont.sans(15))
                            .foregroundStyle(Theme.ink)
                        Spacer()
                        DatePicker("", selection: $until, in: tomorrow..., displayedComponents: .date)
                            .labelsHidden()
                            .tint(accent.color)
                    }
                    .padding(.top, Space.s1)
                    .overlay(alignment: .top) { Hairline() }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
                Spacer(minLength: 0)
                Button("Metti in pausa") {
                    pause()
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            .padding(.horizontal, Space.s2)
            .padding(.top, Space.s4)
            .padding(.bottom, Space.s2)
        }
        .presentationDetents([.height(300)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
        .presentationBackground(Theme.bg)
    }

    private func pause() {
        let calendar = Calendar.current
        Haptics.soft(0.6)
        var end: Date?
        if byDate {
            let day = max(calendar.startOfDay(for: until), tomorrow)
            end = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
        }
        // With the spring, like Interrompi and Riprendi.
        withAnimation(Motion.spring) {
            subscription.isPaused = true
            subscription.pauseUntil = end
        }
        try? modelContext.save()
        PaymentService.sync(modelContext)
        AppLog.info(byDate ? "Abbonamento in pausa fino a una data" : "Abbonamento in pausa")
        dismiss()
    }
}
