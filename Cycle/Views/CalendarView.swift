import SwiftUI
import SwiftData

/// Calendario: a timeline, not a month grid (with few subscriptions most months would be empty).
/// Top: a strip of the next 12 months, one bar per month as high as that month's total, stacked in category
/// colours; tap a month to see only its renewals. Below: the renewals in date order, grouped as
/// "Questa settimana", "Questo mese", "Prossimi mesi" (or all of the chosen month).
struct CalendarView: View {
    @Query(sort: \Subscription.firstPaymentDate) private var subscriptions: [Subscription]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var scheme
    @Environment(\.appAccent) private var accent

    /// The month picked in the strip (0 = this month ... 11), or nil for the whole timeline.
    @State private var selectedMonth: Int?
    /// The subscription whose page is open: a tap on a renewal opens it, like on Home (build 24; it used to open the
    /// edit sheet).
    @State private var detail: Subscription?
    @State private var clock = EntranceClock()

    private let barMaxHeight: CGFloat = 112
    private let pieceGap: CGFloat = 4

    // MARK: Data

    /// One charge of one subscription on one day.
    private struct Occurrence: Identifiable {
        let id: Int
        let subscription: Subscription
        let date: Date
        /// The subscription's very next charge (the timeline lists only these when no month is chosen).
        let isNext: Bool
    }

    /// A slice of a month's bar: all the charges of one category in that month.
    private struct Piece: Identifiable {
        let id: String
        let color: Color
        var cents: Int
    }

    private struct RenewalGroup: Identifiable {
        let id: String
        let title: String
        let items: [Occurrence]
    }

    private var calendar: Calendar { .current }

    private var today: Date { calendar.startOfDay(for: Date.now) }

    /// First day of the current month: where the strip starts.
    private var firstMonth: Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
    }

    private func monthStart(_ index: Int) -> Date {
        calendar.date(byAdding: .month, value: index, to: firstMonth) ?? firstMonth
    }

    /// Position of a date in the strip (0 = this month).
    private func monthIndex(_ date: Date) -> Int {
        let a = calendar.dateComponents([.year, .month], from: firstMonth)
        let b = calendar.dateComponents([.year, .month], from: date)
        return ((b.year ?? 0) - (a.year ?? 0)) * 12 + (b.month ?? 0) - (a.month ?? 0)
    }

    /// Every charge from today to the end of the 12th month, in date order. Paused subscriptions do not renew,
    /// and renewals inside a free trial are left out.
    private func makeOccurrences() -> [Occurrence] {
        let start = today
        let end = monthStart(12)
        var found: [(Subscription, Date, Bool)] = []
        for sub in subscriptions where sub.isActive {
            var n = 0
            var date = sub.firstPaymentDate
            while date < start && n < 5000 {
                n += 1
                date = sub.renewalDate(n, calendar: calendar)
            }
            var isFirst = true
            var count = 0
            // `isWithinLimit`: a subscription paid only a fixed number of times shows no charge after its last one.
            while date < end && count < 400 && sub.isWithinLimit(n) && !sub.isAfterEnd(date, calendar: calendar) {
                // A renewal inside the free trial costs nothing, so it is not shown.
                if !sub.isInTrial(on: date, calendar: calendar) {
                    found.append((sub, date, isFirst))
                    isFirst = false
                }
                count += 1
                n += 1
                date = sub.renewalDate(n, calendar: calendar)
            }
        }
        found.sort { $0.1 < $1.1 }
        return found.enumerated().map { Occurrence(id: $0.offset, subscription: $0.element.0, date: $0.element.1, isNext: $0.element.2) }
    }

    /// The 12 bars: for each month the category pieces, biggest first.
    private func makeBuckets(_ occ: [Occurrence]) -> [[Piece]] {
        var result = [[Piece]](repeating: [], count: 12)
        for o in occ {
            let m = monthIndex(o.date)
            guard (0..<12).contains(m) else { continue }
            let key = o.subscription.category.map { "\($0.persistentModelID)" } ?? "none"
            if let i = result[m].firstIndex(where: { $0.id == key }) {
                result[m][i].cents += o.subscription.amountCents
            } else {
                result[m].append(Piece(id: key, color: o.subscription.tint, cents: o.subscription.amountCents))
            }
        }
        return result.map { $0.sorted { $0.cents > $1.cents } }
    }

    private func daysFromToday(_ date: Date) -> Int {
        calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: date)).day ?? 0
    }

    private func makeGroups(_ occ: [Occurrence]) -> [RenewalGroup] {
        if let month = selectedMonth {
            let items = occ.filter { monthIndex($0.date) == month }
            guard !items.isEmpty else { return [] }
            let title = monthStart(month).formatted(.dateTime.month(.wide).year()).capitalized
            return [RenewalGroup(id: "month", title: title, items: items)]
        }
        let next = occ.filter { $0.isNext }
        let week = next.filter { daysFromToday($0.date) <= 7 }
        let weekIDs = Set(week.map { $0.id })
        let month = next.filter {
            !weekIDs.contains($0.id) && calendar.isDate($0.date, equalTo: today, toGranularity: .month)
        }
        let monthIDs = Set(month.map { $0.id })
        let later = next.filter { !weekIDs.contains($0.id) && !monthIDs.contains($0.id) }
        return [RenewalGroup(id: "week", title: "Questa settimana", items: week),
                RenewalGroup(id: "month", title: "Questo mese", items: month),
                RenewalGroup(id: "later", title: "Prossimi mesi", items: later)]
            .filter { !$0.items.isEmpty }
    }

    // MARK: Body

    var body: some View {
        NavigationStack {
            page
                // The page draws its own title; this one only names the back button ("‹ Calendario").
                .navigationTitle("Calendario")
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(item: $detail) { item in
                    SubscriptionDetailView(subscription: item, onDelete: { leaveAndDelete($0) })
                }
        }
        .tint(accent.color)
        .environment(\.entranceClock, clock)
    }

    /// Leaves the page first, then deletes, so it never shows a subscription that no longer exists (same as Home).
    private func leaveAndDelete(_ item: Subscription) {
        detail = nil
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            Haptics.soft(0.6)
            withAnimation(Motion.spring) {
                modelContext.delete(item)
                try? modelContext.save()
            }
            AppLog.info("Abbonamento eliminato (calendario)")
        }
    }

    private var page: some View {
        let occ = makeOccurrences()
        let total = occ.reduce(0) { $0 + $1.subscription.amountCents }
        return ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header(total: total)
                    if occ.isEmpty {
                        emptyState(title: "Nessun rinnovo",
                                   line: "Aggiungi un abbonamento per vederlo qui.")
                    } else {
                        strip(makeBuckets(occ))
                        timeline(makeGroups(occ))
                    }
                }
                .padding(.horizontal, Space.s2)
                .padding(.bottom, Space.s6)
            }
            .tabBarSpace()
        }
    }

    // MARK: Header

    private func header(total: Int) -> some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            Text("Calendario")
                .serif(32)
                .foregroundStyle(Theme.ink)
            Text("Prossimi 12 mesi · \(Money.string(Double(total)))")
                .font(AppFont.sans(15))
                .foregroundStyle(Theme.mut)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Space.s2)
        .popIn()
    }

    // MARK: The 12-month strip

    private func monthLabel(_ index: Int) -> String {
        monthStart(index).formatted(.dateTime.month(.abbreviated)).replacingOccurrences(of: ".", with: "")
    }

    private func strip(_ buckets: [[Piece]]) -> some View {
        let totals = buckets.map { $0.reduce(0) { $0 + $1.cents } }
        let maxTotal = max(1, totals.max() ?? 1)
        return HStack(alignment: .bottom, spacing: 6) {
            ForEach(0..<12, id: \.self) { i in
                Button {
                    Haptics.selection()
                    // The new list starts at once: the pause before the list is only for when the screen opens.
                    clock.start = Date.now.addingTimeInterval(-0.25)
                    withAnimation(Motion.spring) {
                        selectedMonth = (selectedMonth == i) ? nil : i
                    }
                } label: {
                    VStack(spacing: Space.s1) {
                        bar(buckets[i], total: totals[i], maxTotal: maxTotal, index: i)
                            .frame(height: barMaxHeight, alignment: .bottom)
                        Text(monthLabel(i))
                            .font(AppFont.sans(11))
                            .foregroundStyle(Theme.mut)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        // A dot marks the chosen month.
                        Circle()
                            .fill(selectedMonth == i ? Theme.ink : Color.clear)
                            .frame(width: 4, height: 4)
                    }
                    .frame(maxWidth: .infinity)
                    .opacity(selectedMonth == nil || selectedMonth == i ? 1 : 0.3)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle(scale: 0.9))
                .accessibilityLabel("\(monthLabel(i)), \(Money.string(Double(totals[i])))")
                .accessibilityAddTraits(selectedMonth == i ? .isSelected : [])
            }
        }
        .padding(.top, Space.s4)
        .popIn(delay: 0.1)
    }

    /// One month: flat pastel pieces stacked from the bottom (biggest category at the bottom), same style as the
    /// Home bar (radius 6, small gaps, soft neutral shadow). An empty month is a thin stub.
    private func bar(_ pieces: [Piece], total: Int, maxTotal: Int, index: Int) -> some View {
        let height = barMaxHeight * CGFloat(Double(total) / Double(maxTotal))
        let usable = max(0, height - pieceGap * CGFloat(max(0, pieces.count - 1)))
        return VStack(spacing: pieceGap) {
            if pieces.isEmpty {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Theme.line)
                    .frame(height: 4)
            } else {
                ForEach(pieces.reversed()) { piece in
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(piece.color)
                        .shadow(color: .black.opacity(scheme == .dark ? 0.3 : 0.10), radius: 3, x: 0, y: 2)
                        .frame(height: max(6, usable * CGFloat(Double(piece.cents) / Double(max(1, total)))))
                }
            }
        }
        // The bars grow up from the floor one after the other, with a bounce.
        .modifier(GrowUp(delay: 0.04 * Double(index)))
    }

    // MARK: The list under the strip

    @ViewBuilder
    private func timeline(_ groups: [RenewalGroup]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if groups.isEmpty {
                emptyState(title: "Nessun rinnovo",
                           line: "Niente da pagare in questo mese.")
            } else {
                ForEach(Array(groups.enumerated()), id: \.element.id) { pair in
                    groupView(pair.element, groupIndex: pair.offset)
                }
            }
        }
        // Choosing another month builds the list again, so its rows pop in anew.
        .id(selectedMonth ?? -1)
    }

    private func groupView(_ group: RenewalGroup, groupIndex: Int) -> some View {
        let cents = group.items.reduce(0) { $0 + $1.subscription.amountCents }
        let count = group.items.count
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(group.title)
                    .serif(22)
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text("\(Money.string(Double(cents))) · \(count)")
                    .font(AppFont.sans(13))
                    .monospacedDigit()
                    .foregroundStyle(Theme.mut)
            }
            .padding(.top, Space.s4)
            .padding(.bottom, Space.s1)
            .popIn(delay: 0.25 + 0.1 * Double(groupIndex))

            ForEach(Array(group.items.enumerated()), id: \.element.id) { pair in
                let delay = 0.3 + 0.1 * Double(groupIndex) + 0.06 * Double(min(pair.offset, 8))
                Button {
                    Haptics.selection()
                    detail = pair.element.subscription
                } label: {
                    CalendarRow(subscription: pair.element.subscription,
                                date: pair.element.date,
                                days: daysFromToday(pair.element.date))
                }
                .buttonStyle(PressStyle(scale: 0.98))
                .popIn(delay: delay)
            }
        }
    }

    // MARK: Empty

    private func emptyState(title: String, line: String) -> some View {
        VStack(spacing: Space.s2) {
            Image(systemName: "calendar")
                .font(.system(size: 44, weight: .regular))
                .foregroundStyle(Theme.mut)
            Text(title)
                .serif(22)
                .foregroundStyle(Theme.ink)
            Text(line)
                .font(AppFont.sans(15))
                .foregroundStyle(Theme.mut)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Space.s7)
        .popIn()
    }
}

/// One renewal in the timeline: day over month, the pastel category circle, name and cycle, amount and how far away.
private struct CalendarRow: View {
    let subscription: Subscription
    let date: Date
    let days: Int

    var body: some View {
        HStack(spacing: Space.s2) {
            VStack(spacing: 0) {
                Text(date.formatted(.dateTime.day()))
                    .serif(22)
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                Text(date.formatted(.dateTime.month(.abbreviated)).replacingOccurrences(of: ".", with: "").uppercased())
                    .font(AppFont.sans(11))
                    .foregroundStyle(Theme.mut)
            }
            .frame(width: 40)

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
                Text(RenewalText.string(days: days))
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

    private var details: String {
        var parts: [String] = []
        if let name = subscription.category?.name {
            parts.append(name)
        }
        parts.append(subscription.cycleLabel)
        return parts.joined(separator: " · ")
    }
}
