import SwiftUI
import SwiftData

/// Home: header, the big monthly total with the category bar, the "next 7 days" strip, and the list
/// of subscriptions (or the empty state). Everything arrives with a bounce.
/// Search and filters come in a later step.
struct HomeView: View {
    @Environment(\.appAccent) private var accent
    @Environment(\.modelContext) private var modelContext
    @AppStorage("userName") private var userName = ""
    @Query(sort: \Subscription.firstPaymentDate) private var subscriptions: [Subscription]

    @State private var showSettings = false
    /// The subscription whose detail page is open (build 21: a tap on a row opens it).
    @State private var detail: Subscription?
    /// The row that is swiped open (only one at a time), and the one waiting for "Eliminare?".
    @State private var openRow: PersistentIdentifier?
    @State private var deleting: Subscription?
    /// The one waiting for "Interrompere?", and whether the Interrotti list at the bottom is open.
    @State private var stopping: Subscription?
    @State private var showInterrupted = false
    /// The name shown in the "Interrompere?" / "Eliminare?" titles. Kept after the dialog closes, so the title
    /// never flashes empty quotes («») while the dialog slides away.
    @State private var dialogName = ""
    /// The monthly total as shown on screen: counts up from 0 when the app opens.
    @State private var shownMonthly: Double = 0
    @State private var clock = EntranceClock()

    /// Opens "Nuovo abbonamento" (the + lives in the tab bar, owned by `RootView`).
    var onAdd: () -> Void = {}

    /// Renewals within this many days count as "in arrivo".
    private let upcomingDays = 7

    var body: some View {
        NavigationStack {
            content
                // Home draws its own header; the title only names the detail page's back button ("‹ Home").
                .navigationTitle("Home")
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(item: $detail) { item in
                    SubscriptionDetailView(subscription: item,
                                           onDelete: { leaveAndDelete($0) },
                                           onStopped: { showInterrupted = true })
                }
        }
        // The back button ("‹ Home") and "Modifica" in the accent colour.
        .tint(accent.color)
        .environment(\.entranceClock, clock)
    }

    private var content: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    if activeSubscriptions.isEmpty {
                        emptyState
                    } else {
                        hero
                        if !shares.isEmpty {
                            breakdown
                        }
                        if !upcoming.isEmpty {
                            upcomingStrip
                        }
                        if !trials.isEmpty {
                            trialsSection
                        }
                        if !sortedSubscriptions.isEmpty {
                            listHeader
                            list
                        }
                    }
                    if !interrupted.isEmpty {
                        interruptedSection
                    }
                }
                .padding(.horizontal, Space.s2)
                .padding(.bottom, Space.s6)
            }
            .tabBarSpace()
            // "Interrompere?" (a second dialog, on the scroll view so the two never compete).
            .confirmationDialog("Interrompere «\(dialogName)»?",
                                isPresented: Binding(get: { stopping != nil }, set: { if !$0 { stopping = nil } }),
                                titleVisibility: .visible,
                                presenting: stopping) { item in
                Button("Interrompi") {
                    stop(item)
                }
                Button("Annulla", role: .cancel) {
                    withAnimation(Motion.bounce) { openRow = nil }
                }
            } message: { _ in
                Text("Non sarà più contato nei totali e nel calendario. Lo storico resta nelle statistiche.")
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                // Stops just short of full height (like the add sheet's 88%): at full height the iPhone shrinks
                // Home behind it into a card with small corners, which clashed with these 32 ones (build 20).
                .presentationDetents([.fraction(0.94)])
                .presentationCornerRadius(32)
        }
        .confirmationDialog("Eliminare «\(dialogName)»?",
                            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible,
                            presenting: deleting) { item in
            Button("Elimina", role: .destructive) {
                delete(item)
            }
            Button("Annulla", role: .cancel) {
                withAnimation(Motion.bounce) { openRow = nil }
            }
        } message: { _ in
            Text("Verrà eliminato anche tutto il suo storico dei pagamenti.")
        }
        .onAppear {
            // The total starts counting up the moment the screen appears, while it is still bouncing in
            // (no waiting: the 0,00 must never sit on screen).
            withAnimation(Motion.count) { shownMonthly = monthlyCents }
        }
        .onChange(of: monthlyCents) { _, newValue in
            withAnimation(Motion.count) { shownMonthly = newValue }
        }
    }

    // MARK: Numbers

    /// Everything that has not been interrupted (those live in the Interrotti list at the bottom).
    private var activeSubscriptions: [Subscription] {
        subscriptions.filter { !$0.isInterrupted }
    }

    /// Interrupted subscriptions, the most recently interrupted first.
    private var interrupted: [Subscription] {
        subscriptions
            .filter { $0.isInterrupted }
            .sorted { ($0.stoppedDay ?? .distantPast) > ($1.stoppedDay ?? .distantPast) }
    }

    /// Paused subscriptions and running free trials cost nothing, so they are left out of the totals.
    private var counted: [Subscription] {
        // Not counted: paused, in a running free trial, or paid only a fixed number of times (not an ongoing cost).
        activeSubscriptions.filter { !$0.isPaused && !$0.isInTrialNow && !$0.hasPlannedEnd }
    }

    private var monthlyCents: Double {
        counted.reduce(0.0) { $0 + $1.monthlyCents }
    }

    private var yearlyCents: Double {
        counted.reduce(0.0) { $0 + $1.yearlyCents }
    }

    /// Real charges within the next week (paused ones do not renew; renewals inside a free trial cost nothing).
    private var upcoming: [Subscription] {
        activeSubscriptions.filter { !$0.isPaused && $0.daysUntilCharge() <= upcomingDays }
    }

    /// Free trials still running (and not paused): they live in "Prove in corso" above the list (build 21).
    private var trials: [Subscription] {
        activeSubscriptions
            .filter { $0.isInTrialNow && !$0.isPaused }
            .sorted { ($0.trialEndDate ?? .distantFuture) < ($1.trialEndDate ?? .distantFuture) }
    }

    /// Default order: the next renewal first (running trials are listed above, in "Prove in corso").
    private var sortedSubscriptions: [Subscription] {
        activeSubscriptions
            .filter { !($0.isInTrialNow && !$0.isPaused) }
            .sorted { $0.listDay() < $1.listDay() }
    }

    /// What each category costs per month, biggest first (drives the bar and the legend).
    private struct CategoryShare: Identifiable {
        let id: Int
        let name: String
        let color: Color
        let cents: Double
    }

    private var shares: [CategoryShare] {
        var buckets: [(name: String, color: Color, cents: Double)] = []
        var position: [String: Int] = [:]
        for item in counted {
            let key = item.category.map { "\($0.persistentModelID)" } ?? "none"
            if let i = position[key] {
                buckets[i].cents += item.monthlyCents
            } else {
                position[key] = buckets.count
                buckets.append((item.category?.name ?? "Senza categoria", item.tint, item.monthlyCents))
            }
        }
        let sorted = buckets.sorted { $0.cents > $1.cents }
        return sorted.enumerated().map { pair in
            CategoryShare(id: pair.offset, name: pair.element.name, color: pair.element.color, cents: pair.element.cents)
        }
    }

    // MARK: Header

    private var greeting: String {
        userName.isEmpty ? "Ciao" : "Ciao, \(userName)"
    }

    private var dateText: String {
        Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    private var header: some View {
        HStack(alignment: .center, spacing: Space.s1) {
            VStack(alignment: .leading, spacing: Space.s1) {
                Text(dateText)
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
                Text(greeting)
                    .serif(32)
                    .foregroundStyle(Theme.ink)
            }
            Spacer()
            Button {
                Haptics.selection()
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(AppFont.sans(17))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Theme.tag, in: Circle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Impostazioni")
        }
        .padding(.top, Space.s2)
    }

    // MARK: Hero: the monthly total, big

    private var yearlyLine: String {
        // Interrupted ones live in the Interrotti list, so they are not counted here.
        let count = activeSubscriptions.count
        let word = count == 1 ? "abbonamento" : "abbonamenti"
        return "\(Money.string(yearlyCents)) all’anno · \(count) \(word)"
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            Text("Spesa mensile")
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
            HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
                Text("€")
                    .serif(32)
                    .foregroundStyle(Theme.mut)
                CountingNumber(value: shownMonthly, size: 64)
                    .foregroundStyle(Theme.ink)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            Text(yearlyLine)
                .font(AppFont.sans(15))
                .foregroundStyle(Theme.mut)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Space.s4)
        .popIn()
    }

    // MARK: Breakdown by category (bar + the three biggest)

    private var breakdown: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            CategoryBar(segments: shares.map { CategoryBar.Segment(id: $0.id, color: $0.color, weight: $0.cents) },
                        delay: 0.15)
            legend
        }
        .padding(.top, Space.s3)
        .popIn(delay: 0.1)
    }

    private var legend: some View {
        let top = Array(shares.prefix(3))
        let rest = Array(shares.dropFirst(3))
        let restCents = rest.reduce(0.0) { $0 + $1.cents }
        return VStack(spacing: Space.s1) {
            ForEach(top) { share in
                legendRow(color: share.color, name: share.name, cents: share.cents)
            }
            if !rest.isEmpty {
                legendRow(color: Theme.mut.opacity(0.5),
                          name: rest.count == 1 ? rest[0].name : "Altre \(rest.count)",
                          cents: restCents)
            }
        }
    }

    private func legendRow(color: Color, name: String, cents: Double) -> some View {
        HStack(spacing: Space.s1) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(name)
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
            Spacer(minLength: Space.s1)
            Text(Money.string(cents))
                .font(AppFont.sans(13))
                .monospacedDigit()
                .foregroundStyle(Theme.mut)
        }
    }

    // MARK: "N renewals in the next 7 days"

    private var upcomingStrip: some View {
        let items = upcoming
        let total = items.reduce(0) { $0 + $1.amountCents }
        let text = items.count == 1
            ? "1 rinnovo nei prossimi \(upcomingDays) giorni"
            : "\(items.count) rinnovi nei prossimi \(upcomingDays) giorni"
        return HStack(spacing: Space.s1) {
            Image(systemName: "clock")
                .font(AppFont.sans(17))
                .foregroundStyle(accent.color)
                .frame(width: 24, height: 24)
            Text(text)
                .font(AppFont.sans(15, .semibold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: Space.s1)
            Text(Money.string(Double(total)))
                .serif(17)
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
        }
        .padding(Space.s2)
        .background(accent.color.opacity(0.16),
                    in: RoundedRectangle(cornerRadius: Radius.square, style: .continuous))
        .padding(.top, Space.s3)
        .popIn(delay: 0.3)
    }

    // MARK: List

    private var listHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Prossimi rinnovi")
                .serif(22)
                .foregroundStyle(Theme.ink)
            Spacer()
            Text("in ordine di data")
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
        }
        .padding(.top, Space.s4)
        .padding(.bottom, Space.s1)
        .popIn(delay: 0.4)
    }

    private var list: some View {
        VStack(spacing: 0) {
            ForEach(Array(sortedSubscriptions.enumerated()), id: \.element.id) { pair in
                // The first rows arrive one after the other when Home opens; one added later comes in at once.
                let delay = 0.5 + 0.08 * Double(min(pair.offset, 8))
                SwipeToDelete(
                    isOpen: openRow == pair.element.persistentModelID,
                    onOpenChange: { open in openRow = open ? pair.element.persistentModelID : nil },
                    secondary: SwipeAction(title: "Stop", symbol: "stop.circle", tint: Theme.ink,
                                           perform: { askStop(pair.element) }),
                    onDelete: { askDelete(pair.element) },
                    onTap: {
                        Haptics.selection()
                        detail = pair.element
                    }
                ) {
                    SubscriptionRow(subscription: pair.element)
                }
                .popIn(delay: delay)
                // New rows grow in, deleted rows shrink away, the others slide to fill the gap.
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.9).combined(with: .opacity),
                    removal: .scale(scale: 0.9).combined(with: .opacity)))
            }
        }
        .animation(Motion.bounce, value: sortedSubscriptions.map(\.persistentModelID))
    }

    /// Deletes for real (after the confirmation) and lets the list close the gap.
    private func delete(_ item: Subscription) {
        Haptics.soft(0.6)
        withAnimation(Motion.spring) {
            openRow = nil
            modelContext.delete(item)
            try? modelContext.save()
        }
        AppLog.info("Abbonamento eliminato (scorrimento)")
    }

    /// "Elimina abbonamento" on the detail page: leave the page first, then delete once it has slid away, so the page
    /// never shows a subscription that no longer exists.
    private func leaveAndDelete(_ item: Subscription) {
        detail = nil
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            delete(item)
        }
    }

    /// Opens "Interrompere «…»?" (the name is stored first, see `dialogName`).
    private func askStop(_ item: Subscription) {
        dialogName = item.name
        stopping = item
    }

    /// Opens "Eliminare «…»?" (the name is stored first, see `dialogName`).
    private func askDelete(_ item: Subscription) {
        dialogName = item.name
        deleting = item
    }

    /// Interrupts for real (after the confirmation): it leaves the lists and totals, its history stays.
    private func stop(_ item: Subscription) {
        Haptics.soft(0.6)
        withAnimation(Motion.spring) {
            openRow = nil
            item.endedAt = Date.now
            showInterrupted = true
        }
        try? modelContext.save()
        PaymentService.sync(modelContext)
        AppLog.info("Abbonamento interrotto (scorrimento)")
    }

    /// Brings an interrupted subscription back. It starts again today: today is a payment, then every cycle from
    /// today (build 21), so the months it was interrupted never turn into payments "da confermare".
    private func reactivate(_ item: Subscription) {
        Haptics.soft(0.6)
        withAnimation(Motion.spring) {
            openRow = nil
            item.restart(on: Date.now)
        }
        try? modelContext.save()
        PaymentService.sync(modelContext)
        AppLog.info("Abbonamento riattivato")
    }

    // MARK: Prove in corso

    /// Running free trials, in a quiet filled box above the list: how long is left, and what happens after.
    private var trialsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Prove in corso")
                    .serif(22)
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text("\(trials.count)")
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
            }
            .padding(.top, Space.s4)
            .padding(.bottom, Space.s1)

            VStack(spacing: 0) {
                ForEach(Array(trials.enumerated()), id: \.element.id) { pair in
                    Button {
                        Haptics.selection()
                        detail = pair.element
                    } label: {
                        TrialRow(subscription: pair.element)
                            .overlay(alignment: .top) {
                                if pair.offset > 0 { Hairline() }
                            }
                    }
                    .buttonStyle(PressStyle(scale: 0.98))
                }
            }
            .padding(.horizontal, Space.s2)
            .background(Theme.tag, in: RoundedRectangle(cornerRadius: Radius.square, style: .continuous))
        }
        .popIn(delay: 0.35)
        .animation(Motion.bounce, value: trials.map(\.persistentModelID))
    }

    // MARK: Interrotti

    /// A quiet list at the very bottom: tap the title to open it. Rows swipe too: Riattiva and Elimina.
    private var interruptedSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                Haptics.selection()
                withAnimation(Motion.bounce) { showInterrupted.toggle() }
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
                    Text("Interrotti")
                        .serif(22)
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(interrupted.count)")
                        .font(AppFont.sans(13))
                        .foregroundStyle(Theme.mut)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.mut)
                        .rotationEffect(.degrees(showInterrupted ? 90 : 0))
                }
                .padding(.top, Space.s4)
                .padding(.bottom, Space.s1)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle(scale: 0.98))
            .popIn(delay: 0.5)

            if showInterrupted {
                VStack(spacing: 0) {
                    ForEach(interrupted, id: \.id) { item in
                        SwipeToDelete(
                            isOpen: openRow == item.persistentModelID,
                            onOpenChange: { open in openRow = open ? item.persistentModelID : nil },
                            secondary: SwipeAction(title: "Riattiva", symbol: "arrow.uturn.backward",
                                                   tint: accent.color, perform: { reactivate(item) }),
                            onDelete: { askDelete(item) },
                            onTap: {
                                Haptics.selection()
                                detail = item
                            }
                        ) {
                            InterruptedRow(subscription: item)
                        }
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.9).combined(with: .opacity),
                            removal: .scale(scale: 0.9).combined(with: .opacity)))
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(Motion.bounce, value: interrupted.map(\.persistentModelID))
    }

    // MARK: Empty state

    private var emptyState: some View {
        VStack(spacing: Space.s2) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 44, weight: .regular))
                .foregroundStyle(Theme.mut)
            Text("Nessun abbonamento")
                .serif(22)
                .foregroundStyle(Theme.ink)
            Text("Aggiungi il primo per vedere quanto spendi.")
                .font(AppFont.sans(15))
                .foregroundStyle(Theme.mut)
                .multilineTextAlignment(.center)
            Button("Aggiungi abbonamento") {
                Haptics.light()
                onAdd()
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, Space.s1)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Space.s7)
        .popIn()
    }
}

/// One running free trial in "Prove in corso": "finisce tra 5 giorni", and on the right what follows:
/// "Gratis · poi finisce" when it just ends, or "€ 8,99 · poi € 8,99 al mese" when it becomes a subscription.
private struct TrialRow: View {
    let subscription: Subscription

    private var leftText: String {
        guard let end = subscription.trialEndDate else { return "Prova" }
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: Date.now),
                                           to: calendar.startOfDay(for: end)).day ?? 0
        switch days {
        case ...0: return "finisce oggi"
        case 1: return "finisce domani"
        default: return "finisce tra \(days) giorni"
        }
    }

    var body: some View {
        let amount = Money.string(Double(subscription.amountCents))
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
                Text(leftText)
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
                    .lineLimit(1)
            }

            Spacer(minLength: Space.s1)

            VStack(alignment: .trailing, spacing: Space.s0) {
                Text(subscription.trialEndsAtEnd ? "Gratis" : amount)
                    .serif(17)
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(subscription.trialEndsAtEnd ? "poi finisce" : "poi \(amount) \(subscription.perText)")
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .padding(.vertical, Space.s2)
        .contentShape(Rectangle())
    }
}
