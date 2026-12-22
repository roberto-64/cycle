import SwiftUI
import SwiftData

/// Statistiche: where the money goes, counted from the payments you confirmed (by their due date).
/// - Four period buttons: Mese / 3 mesi / 12 mesi / a calendar year (the 4th button shows the year; tap it again to
///   move to another year that has payments).
/// - Four tiles: Pagato, Pagamenti, Costo mensile, Risparmiato (what the interrupted subscriptions no longer cost).
/// - Andamento: one bar per month of cash actually paid, stacked in category colours. Tap a bar for its numbers.
/// - Per categoria (tap to open the subscriptions inside), Abbonamenti più cari, Prezzi cambiati, In breve.
/// Interrupted subscriptions keep their past payments here; only the current-cost figures leave them out.
struct StatisticsView: View {
    /// A year whose "Il tuo <anno>" page should open now (its notification was tapped), or nil. Cleared once opened.
    @Binding var requestedYear: Int?

    @Query(sort: \Payment.dueDate) private var payments: [Payment]
    @Query(sort: \Subscription.firstPaymentDate) private var subscriptions: [Subscription]
    @Environment(\.colorScheme) private var scheme
    @Environment(\.appAccent) private var accent

    @State private var period: StatsPeriod = .quarter
    @State private var year: Int = Calendar.current.component(.year, from: Date.now)
    /// The bar tapped in Andamento (index), or nil.
    @State private var selectedBar: Int?
    /// Category rows that are open.
    @State private var openCategories: Set<String> = []
    @State private var clock = EntranceClock()
    /// The year whose "Il tuo <anno>" page is open, or nil (build 21; a year since build 22).
    @State private var openReviewYear: Int?

    private let barMaxHeight: CGFloat = 112
    private let pieceGap: CGFloat = 4

    // MARK: Body

    var body: some View {
        NavigationStack {
            page
                // The page draws its own title; this one only names the year page's back button ("‹ Statistiche").
                .navigationTitle("Statistiche")
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(item: $openReviewYear) { year in
                    YearReviewView(review: YearReview(year: year, payments: payments, subscriptions: subscriptions))
                }
        }
        .tint(accent.color)
        .environment(\.entranceClock, clock)
        .task(id: requestedYear) {
            guard let wanted = requestedYear else { return }
            // Let the screen settle first: when the tap also started the app, it has only just been built.
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            openReviewYear = wanted
            requestedYear = nil
        }
    }

    private var page: some View {
        let stats = StatsSnapshot(payments: payments, subscriptions: subscriptions, period: period, year: year)
        // Which year the button offers (build 22): the year picked with the year pill, in any month; otherwise, in
        // December and January only, the year to look back at.
        let reviewYear: Int? = period == .year ? year : YearReview.reviewYear()
        let review = reviewYear.map {
            YearReview(year: $0, payments: payments, subscriptions: subscriptions)
        }
        return ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header(stats)
                    periodButtons(stats)
                    // Under the pills, since it follows them; only once something was paid that year.
                    if let review, review.count > 0 {
                        yearButton(review)
                    }
                    tiles(stats)
                    trendSection(stats)
                    categorySection(stats)
                    priciestSection(stats)
                    priceChangeSection(stats)
                    briefSection(stats)
                }
                .padding(.horizontal, Space.s2)
                .padding(.bottom, Space.s6)
            }
            .tabBarSpace()
        }
    }

    // MARK: Header and period buttons

    private func header(_ stats: StatsSnapshot) -> some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            Text("Statistiche")
                .serif(32)
                .foregroundStyle(Theme.ink)
            Text(stats.rangeText)
                .font(AppFont.sans(15))
                .foregroundStyle(Theme.mut)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Space.s2)
        .popIn()
    }

    /// "Il tuo 2026 ›" with a thin stripe of that year's category colours along the bottom.
    private func yearButton(_ review: YearReview) -> some View {
        let total = max(1, review.segments.reduce(0) { $0 + $1.cents })
        return Button {
            Haptics.selection()
            openReviewYear = review.year
        } label: {
            HStack(spacing: Space.s2) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(review.title)
                        .serif(22)
                        .foregroundStyle(Theme.ink)
                    Text("L’anno in abbonamenti")
                        .font(AppFont.sans(13))
                        .foregroundStyle(Theme.mut)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.mut)
            }
            .padding(Space.s2)
            .background(Theme.tag)
            .overlay(alignment: .bottom) {
                GeometryReader { geo in
                    HStack(spacing: 0) {
                        ForEach(review.segments) { segment in
                            Rectangle()
                                .fill(segment.color)
                                .frame(width: geo.size.width * CGFloat(segment.cents) / CGFloat(total))
                        }
                    }
                }
                .frame(height: 4)
            }
            .clipShape(RoundedRectangle(cornerRadius: Radius.square, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(scale: 0.98))
        .padding(.top, Space.s2)
        // Between the pills (0.05) and the tiles (0.1). It plays both when the page opens and when the button turns up
        // later because a year was picked (build 24; a transition only covered the second case).
        .popIn(delay: 0.08)
    }

    private func periodButtons(_ stats: StatsSnapshot) -> some View {
        HStack(spacing: Space.s1) {
            periodButton("Mese", selected: period == .month) { pick(.month) }
            periodButton("3 mesi", selected: period == .quarter) { pick(.quarter) }
            periodButton("12 mesi", selected: period == .twelve) { pick(.twelve) }
            periodButton(String(year), selected: period == .year) { tapYear(stats) }
        }
        .padding(.top, Space.s3)
        .popIn(delay: 0.05)
    }

    private func periodButton(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(AppFont.sans(15, .semibold))
                .monospacedDigit()
                .foregroundStyle(selected ? Theme.btnFg : Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Space.s1 + 2)
                .background(selected ? Theme.ink : Theme.tag, in: Capsule())
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func pick(_ new: StatsPeriod) {
        guard period != new else { return }
        Haptics.selection()
        withAnimation(Motion.spring) {
            period = new
            selectedBar = nil
            openCategories = []
        }
    }

    /// First tap selects the calendar-year view; tapping it again moves to the next year that has payments.
    private func tapYear(_ stats: StatsSnapshot) {
        Haptics.selection()
        withAnimation(Motion.spring) {
            if period == .year {
                let years = stats.years
                if years.count > 1, let index = years.firstIndex(of: year) {
                    year = years[(index + 1) % years.count]
                } else if let first = years.first, !years.contains(year) {
                    year = first
                }
            } else {
                period = .year
            }
            selectedBar = nil
            openCategories = []
        }
    }

    // MARK: Tiles

    private func tiles(_ stats: StatsSnapshot) -> some View {
        let savedValue = stats.interruptedCount > 0 ? Money.string(stats.savedYearlyCents) : "—"
        let savedLine = stats.interruptedCount > 0
            ? "all'anno · \(stats.interruptedCount) \(stats.interruptedCount == 1 ? "interrotto" : "interrotti")"
            : "nessun abbonamento interrotto"
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                tile("Pagato", Money.string(Double(stats.paidCents)), "nel periodo")
                Rectangle().fill(Theme.line).frame(width: 1)
                tile("Pagamenti", "\(stats.paidCount)", "confermati")
            }
            Hairline()
            HStack(spacing: 0) {
                tile("Costo mensile", Money.string(stats.monthlyCents), "annuali divisi per 12")
                Rectangle().fill(Theme.line).frame(width: 1)
                tile("Risparmiato", savedValue, savedLine)
            }
        }
        .padding(.top, Space.s3)
        .popIn(delay: 0.1)
    }

    private func tile(_ label: String, _ value: String, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
            Text(value)
                .serif(28)
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(caption)
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
                .lineLimit(2)
        }
        .padding(Space.s2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Section title

    private func sectionTitle(_ title: String, trailing: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .serif(22)
                .foregroundStyle(Theme.ink)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(AppFont.sans(13))
                    .monospacedDigit()
                    .foregroundStyle(Theme.mut)
            }
        }
        .padding(.top, Space.s4)
        .padding(.bottom, Space.s1)
    }

    // MARK: Andamento (the chart)

    private func trendSection(_ stats: StatsSnapshot) -> some View {
        let maxTotal = max(1, stats.bars.map { $0.total }.max() ?? 1)
        return VStack(alignment: .leading, spacing: 0) {
            sectionTitle("Andamento", trailing: stats.chartText)
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(stats.bars) { bar in
                    barButton(bar, maxTotal: maxTotal)
                }
            }
            .padding(.top, Space.s2)
            Text(barCaption(stats))
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
                .monospacedDigit()
                .frame(maxWidth: .infinity, minHeight: 20, alignment: .leading)
                .padding(.top, Space.s1)
        }
        .popIn(delay: 0.15)
    }

    private func barCaption(_ stats: StatsSnapshot) -> String {
        guard let index = selectedBar, index >= 0, index < stats.bars.count else {
            return "Tocca una barra per vedere il mese"
        }
        let bar = stats.bars[index]
        return "\(StatsFormat.monthYear(bar.start)) · \(Money.string(Double(bar.total))) · \(StatsFormat.payments(bar.count))"
    }

    private func barButton(_ bar: StatsSnapshot.Bar, maxTotal: Int) -> some View {
        let dimmed = !bar.inRange || (selectedBar != nil && selectedBar != bar.id)
        return Button {
            Haptics.selection()
            withAnimation(Motion.spring) {
                selectedBar = (selectedBar == bar.id) ? nil : bar.id
            }
        } label: {
            VStack(spacing: Space.s1) {
                barStack(bar, maxTotal: maxTotal)
                    .frame(height: barMaxHeight, alignment: .bottom)
                Text(StatsFormat.shortMonth(bar.start))
                    .font(AppFont.sans(11))
                    .foregroundStyle(Theme.mut)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Circle()
                    .fill(selectedBar == bar.id ? Theme.ink : Color.clear)
                    .frame(width: 4, height: 4)
            }
            .frame(maxWidth: .infinity)
            .opacity(dimmed ? 0.3 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(scale: 0.9))
        .accessibilityLabel("\(StatsFormat.monthYear(bar.start)), \(Money.string(Double(bar.total)))")
        .accessibilityAddTraits(selectedBar == bar.id ? .isSelected : [])
    }

    /// One month: flat pastel pieces stacked from the bottom (biggest category at the bottom), same look as the
    /// Calendario strip. A month with nothing paid is a thin stub.
    private func barStack(_ bar: StatsSnapshot.Bar, maxTotal: Int) -> some View {
        let height = barMaxHeight * CGFloat(Double(bar.total) / Double(maxTotal))
        let usable = max(0, height - pieceGap * CGFloat(max(0, bar.pieces.count - 1)))
        return VStack(spacing: pieceGap) {
            if bar.pieces.isEmpty {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Theme.line)
                    .frame(height: 4)
            } else {
                ForEach(bar.pieces.reversed()) { piece in
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(piece.color)
                        .shadow(color: .black.opacity(scheme == .dark ? 0.3 : 0.10), radius: 3, x: 0, y: 2)
                        .frame(height: max(6, usable * CGFloat(Double(piece.cents) / Double(max(1, bar.total)))))
                }
            }
        }
        .modifier(GrowUp(delay: 0.04 * Double(bar.id)))
    }

    // MARK: Per categoria

    private func categorySection(_ stats: StatsSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle("Per categoria", trailing: stats.categories.isEmpty ? nil : Money.string(Double(stats.paidCents)))
                .popIn(delay: 0.2)
            if stats.categories.isEmpty {
                emptyLine("Ancora nessun pagamento confermato in questo periodo.")
                    .popIn(delay: 0.25)
            } else {
                ForEach(Array(stats.categories.enumerated()), id: \.element.id) { pair in
                    categoryRow(pair.element, total: stats.paidCents)
                        .popIn(delay: 0.25 + 0.08 * Double(min(pair.offset, 8)))
                }
            }
        }
    }

    private func emptyLine(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Hairline()
            Text(text)
                .font(AppFont.sans(15))
                .foregroundStyle(Theme.mut)
                .padding(.vertical, Space.s2)
        }
    }

    private func categoryRow(_ row: StatsSnapshot.CategoryRow, total: Int) -> some View {
        let open = openCategories.contains(row.id)
        let share = total > 0 ? Double(row.cents) / Double(total) : 0
        let percent = Int((share * 100).rounded())
        return VStack(alignment: .leading, spacing: 0) {
            Hairline()
            Button {
                Haptics.selection()
                withAnimation(Motion.spring) {
                    if open { openCategories.remove(row.id) } else { openCategories.insert(row.id) }
                }
            } label: {
                VStack(alignment: .leading, spacing: Space.s1) {
                    HStack(spacing: Space.s2) {
                        ZStack {
                            Circle().fill(row.color)
                            Image(systemName: row.symbol)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(row.ink)
                        }
                        .frame(width: 36, height: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.name)
                                .font(AppFont.sans(15, .semibold))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                            Text("\(percent)% · \(StatsFormat.payments(row.count))")
                                .font(AppFont.sans(13))
                                .foregroundStyle(Theme.mut)
                                .monospacedDigit()
                        }
                        Spacer(minLength: Space.s1)
                        Text(Money.string(Double(row.cents)))
                            .font(AppFont.sans(17, .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Theme.ink)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.mut)
                            .rotationEffect(.degrees(open ? 180 : 0))
                    }
                    ShareBar(fraction: share, color: row.color)
                }
                .padding(.vertical, Space.s2)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle(scale: 0.98))
            .accessibilityLabel("\(row.name), \(Money.string(Double(row.cents)))")
            .accessibilityHint(open ? "Nasconde gli abbonamenti" : "Mostra gli abbonamenti")

            if open {
                VStack(spacing: Space.s1) {
                    ForEach(row.lines) { line in
                        HStack {
                            Text(line.name)
                                .font(AppFont.sans(15))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                            Spacer(minLength: Space.s1)
                            Text(Money.string(Double(line.cents)))
                                .font(AppFont.sans(15))
                                .monospacedDigit()
                                .foregroundStyle(Theme.mut)
                        }
                    }
                }
                .padding(.leading, 36 + Space.s2)
                .padding(.bottom, Space.s2)
                .transition(.opacity)
            }
        }
    }

    // MARK: Abbonamenti più cari

    private func priciestSection(_ stats: StatsSnapshot) -> some View {
        let top = stats.priciest.first?.yearlyCents ?? 1
        return VStack(alignment: .leading, spacing: 0) {
            sectionTitle("Abbonamenti più cari", trailing: stats.priciest.isEmpty ? nil : "all'anno")
                .popIn(delay: 0.25)
            if stats.priciest.isEmpty {
                emptyLine("Nessun abbonamento attivo.")
                    .popIn(delay: 0.3)
            } else {
                ForEach(Array(stats.priciest.enumerated()), id: \.element.id) { pair in
                    let line = pair.element
                    VStack(alignment: .leading, spacing: 0) {
                        Hairline()
                        VStack(alignment: .leading, spacing: Space.s1) {
                            HStack(alignment: .firstTextBaseline) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(line.name)
                                        .font(AppFont.sans(15, .semibold))
                                        .foregroundStyle(Theme.ink)
                                        .lineLimit(1)
                                    Text("\(Money.string(line.monthlyCents))/mese · \(Money.string(line.dailyCents))/giorno")
                                        .font(AppFont.sans(13))
                                        .foregroundStyle(Theme.mut)
                                        .monospacedDigit()
                                        .lineLimit(1)
                                }
                                Spacer(minLength: Space.s1)
                                Text(Money.string(line.yearlyCents))
                                    .font(AppFont.sans(17, .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Theme.ink)
                            }
                            ShareBar(fraction: top > 0 ? line.yearlyCents / top : 0, color: line.color)
                        }
                        .padding(.vertical, Space.s2)
                    }
                    .popIn(delay: 0.3 + 0.08 * Double(min(pair.offset, 8)))
                }
            }
        }
    }

    // MARK: Prezzi cambiati

    private func priceChangeSection(_ stats: StatsSnapshot) -> some View {
        let trailing: String? = stats.priceChanges.isEmpty || abs(stats.priceChangeYearlyCents) < 0.5
            ? nil
            : StatsFormat.signedMoney(stats.priceChangeYearlyCents) + " all'anno"
        return VStack(alignment: .leading, spacing: 0) {
            sectionTitle("Prezzi cambiati", trailing: trailing)
            if stats.priceChanges.isEmpty {
                emptyLine("Nessun cambio di prezzo in questo periodo.")
            } else {
                ForEach(stats.priceChanges) { change in
                    VStack(alignment: .leading, spacing: 0) {
                        Hairline()
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(change.name)
                                    .font(AppFont.sans(15, .semibold))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1)
                                Text("\(Money.number(Double(change.oldCents))) → \(Money.number(Double(change.newCents))) · da \(StatsFormat.shortMonth(change.date))")
                                    .font(AppFont.sans(13))
                                    .foregroundStyle(Theme.mut)
                                    .monospacedDigit()
                                    .lineLimit(1)
                            }
                            Spacer(minLength: Space.s1)
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(StatsFormat.signedMoney(Double(change.newCents - change.oldCents)))
                                    .font(AppFont.sans(17, .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Theme.ink)
                                Text(StatsFormat.signedPercent(change.percent))
                                    .font(AppFont.sans(13))
                                    .monospacedDigit()
                                    .foregroundStyle(Theme.mut)
                            }
                        }
                        .padding(.vertical, Space.s2)
                    }
                }
            }
        }
        .popIn(delay: 0.3)
    }

    // MARK: In breve

    private func briefSection(_ stats: StatsSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle("In breve", trailing: nil)
            VStack(spacing: Space.s1) {
                HStack(spacing: Space.s1) {
                    briefCard("Costo al giorno", Money.string(stats.yearlyCents / 365), "tutti gli abbonamenti attivi")
                    briefCard("Costo all'anno", Money.string(stats.yearlyCents), "se nulla cambia")
                }
                HStack(spacing: Space.s1) {
                    briefCard("Mensili · annuali", stats.cycleMixValue, stats.cycleMixLine)
                    briefCard("Da quando usi Cycle", stats.allTimeCents > 0 ? Money.string(Double(stats.allTimeCents)) : "—",
                              stats.allTimeSince.map { "da \(StatsFormat.monthYear($0))" } ?? "nessun pagamento ancora")
                }
                HStack(spacing: Space.s1) {
                    briefCard("Mese più caro", stats.priciestMonth.map { Money.string(Double($0.total)) } ?? "—",
                              stats.priciestMonth.map { StatsFormat.monthYear($0.start) } ?? "nel periodo")
                    briefCard("Addebito più grande", stats.biggestCharge.map { Money.string(Double($0.cents)) } ?? "—",
                              stats.biggestCharge.map { "\($0.name) · \(StatsFormat.day($0.date))" } ?? "nel periodo")
                }
            }
        }
        .popIn(delay: 0.35)
    }

    private func briefCard(_ label: String, _ value: String, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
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
            Text(caption)
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
                .lineLimit(2)
        }
        .padding(Space.s2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.tag, in: RoundedRectangle(cornerRadius: Radius.square, style: .continuous))
    }
}

// MARK: - A thin bar showing a share

/// It runs out from the left once its row has arrived (build 24; it used to be full from the start).
private struct ShareBar: View {
    var fraction: Double
    var color: Color
    @Environment(\.entrance) private var entrance
    @State private var grown = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.line)
                Capsule()
                    .fill(color)
                    .frame(width: grown ? max(6, geo.size.width * CGFloat(min(1, max(0, fraction)))) : 0)
            }
        }
        .frame(height: 6)
        .animation(Motion.spring, value: fraction)
        .onChange(of: entrance.shown, initial: true) { _, now in
            guard now, !grown else { return }
            withAnimation(Motion.glide?.delay(entrance.delay + 0.25)) { grown = true }
        }
    }
}

// MARK: - Period

enum StatsPeriod: Equatable {
    case month, quarter, twelve, year
}

// MARK: - Text helpers

enum StatsFormat {
    /// "novembre 2026" with a capital: "Novembre 2026".
    static func monthYear(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide).year()).capitalized
    }

    /// "nov"
    static func shortMonth(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated)).replacingOccurrences(of: ".", with: "")
    }

    /// "12 nov"
    static func day(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated)).replacingOccurrences(of: ".", with: "")
    }

    /// "1 pagamento", "3 pagamenti"
    static func payments(_ count: Int) -> String {
        count == 1 ? "1 pagamento" : "\(count) pagamenti"
    }

    /// "+€ 1,00" / "−€ 1,00" (cents in).
    static func signedMoney(_ cents: Double) -> String {
        (cents < 0 ? "−" : "+") + Money.string(abs(cents))
    }

    /// "+7,70%" / "−3,10%".
    static func signedPercent(_ percent: Double) -> String {
        (percent < 0 ? "−" : "+") + Money.number(abs(percent) * 100) + "%"
    }
}

// MARK: - All the numbers of the page, worked out once per draw

struct StatsSnapshot {
    struct Piece: Identifiable {
        let id: String
        let color: Color
        let cents: Int
    }

    struct Bar: Identifiable {
        let id: Int
        let start: Date
        let inRange: Bool
        let pieces: [Piece]
        let total: Int
        let count: Int
    }

    struct SubLine: Identifiable {
        let id: Int
        let name: String
        let cents: Int
    }

    struct CategoryRow: Identifiable {
        let id: String
        let name: String
        let symbol: String
        let color: Color
        let ink: Color
        let cents: Int
        let count: Int
        let lines: [SubLine]
    }

    struct PriciestLine: Identifiable {
        let id: Int
        let name: String
        let color: Color
        let yearlyCents: Double
        let monthlyCents: Double
        let dailyCents: Double
    }

    struct PriceChange: Identifiable {
        let id: Int
        let name: String
        let oldCents: Int
        let newCents: Int
        let date: Date
        let percent: Double
        let yearlyDelta: Double
        let isActive: Bool
    }

    struct Charge {
        let name: String
        let cents: Int
        let date: Date
    }

    // Period
    var rangeText = ""
    var chartText = ""
    var years: [Int] = []

    // Tiles
    var paidCents = 0
    var paidCount = 0
    var monthlyCents: Double = 0
    var interruptedCount = 0
    var savedYearlyCents: Double = 0

    // Sections
    var bars: [Bar] = []
    var categories: [CategoryRow] = []
    var priciest: [PriciestLine] = []
    var priceChanges: [PriceChange] = []
    var priceChangeYearlyCents: Double = 0

    // In breve
    var yearlyCents: Double = 0
    var cycleMixValue = "—"
    var cycleMixLine = ""
    var allTimeCents = 0
    var allTimeSince: Date?
    var priciestMonth: Bar?
    var biggestCharge: Charge?

    init(payments: [Payment], subscriptions: [Subscription], period: StatsPeriod, year: Int) {
        let calendar = Calendar.current
        let thisMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: Date.now)) ?? Date.now
        func months(_ n: Int, from date: Date) -> Date {
            calendar.date(byAdding: .month, value: n, to: date) ?? date
        }

        // The period asked for.
        let start: Date
        let end: Date
        switch period {
        case .month:
            start = thisMonth
            end = months(1, from: thisMonth)
            rangeText = StatsFormat.monthYear(thisMonth)
        case .quarter:
            start = months(-2, from: thisMonth)
            end = months(1, from: thisMonth)
            rangeText = "Ultimi 3 mesi"
        case .twelve:
            start = months(-11, from: thisMonth)
            end = months(1, from: thisMonth)
            rangeText = "Ultimi 12 mesi"
        case .year:
            start = calendar.date(from: DateComponents(year: year, month: 1, day: 1)) ?? thisMonth
            end = months(12, from: start)
            rangeText = String(year)
        }

        // Only confirmed payments count.
        let paidAll = payments.filter { $0.isPaid && $0.subscription != nil }
        let inRange = paidAll.filter { $0.dueDate >= start && $0.dueDate < end }

        // Years that have payments (newest first), plus this year.
        var yearSet = Set(paidAll.map { calendar.component(.year, from: $0.dueDate) })
        yearSet.insert(calendar.component(.year, from: Date.now))
        years = yearSet.sorted(by: >)

        // Tiles.
        paidCents = inRange.reduce(0) { $0 + $1.amountCents }
        paidCount = inRange.count
        // What costs money now: not paused, not interrupted, and not in a free trial that is still running.
        // A subscription paid only a fixed number of times is not an ongoing cost either.
        let active = subscriptions.filter { $0.isActive && !$0.isInTrialNow && !$0.hasPlannedEnd }
        monthlyCents = active.reduce(0) { $0 + $1.monthlyCents }
        yearlyCents = active.reduce(0) { $0 + $1.yearlyCents }
        // Risparmiato: only what was cancelled. One paid a fixed number of times was never going to renew,
        // so finishing it saves nothing.
        let interrupted = subscriptions.filter { $0.isInterrupted && !$0.hasPlannedEnd }
        interruptedCount = interrupted.count
        savedYearlyCents = interrupted.reduce(0) { $0 + $1.yearlyCents }

        // The chart: 6 months for Mese / 3 mesi, 12 for 12 mesi, January to December for a year.
        let chartStart: Date
        let chartCount: Int
        switch period {
        case .month, .quarter:
            chartStart = months(-5, from: thisMonth)
            chartCount = 6
            chartText = "ultimi 6 mesi"
        case .twelve:
            chartStart = months(-11, from: thisMonth)
            chartCount = 12
            chartText = "ultimi 12 mesi"
        case .year:
            chartStart = start
            chartCount = 12
            chartText = String(year)
        }
        var builtBars: [Bar] = []
        for index in 0..<chartCount {
            let monthStart = months(index, from: chartStart)
            let monthEnd = months(1, from: monthStart)
            let items = paidAll.filter { $0.dueDate >= monthStart && $0.dueDate < monthEnd }
            builtBars.append(Bar(id: index,
                                 start: monthStart,
                                 inRange: monthStart >= start && monthStart < end,
                                 pieces: StatsSnapshot.pieces(items),
                                 total: items.reduce(0) { $0 + $1.amountCents },
                                 count: items.count))
        }
        bars = builtBars
        priciestMonth = builtBars.filter { $0.inRange && $0.total > 0 }.max { $0.total < $1.total }

        // Per categoria.
        categories = StatsSnapshot.categoryRows(inRange)

        // Biggest single charge in the period.
        if let top = inRange.max(by: { $0.amountCents < $1.amountCents }) {
            biggestCharge = Charge(name: top.subscription?.name ?? "", cents: top.amountCents, date: top.dueDate)
        }

        // Abbonamenti più cari (active ones, by what they cost per year).
        let ranked = active.sorted { $0.yearlyCents > $1.yearlyCents }.prefix(6)
        priciest = ranked.enumerated().map { pair in
            PriciestLine(id: pair.offset,
                         name: pair.element.name,
                         color: pair.element.tint,
                         yearlyCents: pair.element.yearlyCents,
                         monthlyCents: pair.element.monthlyCents,
                         dailyCents: pair.element.yearlyCents / 365)
        }

        // Prezzi cambiati: a different amount from one confirmed payment to the next.
        var changes: [PriceChange] = []
        for sub in subscriptions {
            let history = sub.payments.filter { $0.isPaid }.sorted { $0.dueDate < $1.dueDate }
            guard history.count > 1 else { continue }
            let perYear = 12.0 / (Double(max(1, sub.cycleEvery)) * sub.cycleUnit.monthsPerUnit)
            for i in 1..<history.count {
                let before = history[i - 1]
                let now = history[i]
                guard now.amountCents != before.amountCents, before.amountCents > 0 else { continue }
                guard now.dueDate >= start && now.dueDate < end else { continue }
                let delta = now.amountCents - before.amountCents
                changes.append(PriceChange(id: changes.count,
                                           name: sub.name,
                                           oldCents: before.amountCents,
                                           newCents: now.amountCents,
                                           date: now.dueDate,
                                           percent: Double(delta) / Double(before.amountCents) * 100,
                                           yearlyDelta: Double(delta) * perYear,
                                           isActive: sub.isActive))
            }
        }
        changes.sort { $0.date > $1.date }
        priceChanges = changes.enumerated().map { pair in
            PriceChange(id: pair.offset, name: pair.element.name, oldCents: pair.element.oldCents,
                        newCents: pair.element.newCents, date: pair.element.date, percent: pair.element.percent,
                        yearlyDelta: pair.element.yearlyDelta, isActive: pair.element.isActive)
        }
        priceChangeYearlyCents = changes.filter { $0.isActive }.reduce(0) { $0 + $1.yearlyDelta }

        // In breve.
        let annual = active.filter { Double(max(1, $0.cycleEvery)) * $0.cycleUnit.monthsPerUnit >= 12 }
        let monthlyCount = active.count - annual.count
        cycleMixValue = "\(monthlyCount) · \(annual.count)"
        if yearlyCents > 0 {
            let annualShare = annual.reduce(0) { $0 + $1.yearlyCents } / yearlyCents
            cycleMixLine = "\(Int((annualShare * 100).rounded()))% della spesa è annuale"
        } else {
            cycleMixLine = "nessun abbonamento attivo"
        }
        allTimeCents = paidAll.reduce(0) { $0 + $1.amountCents }
        allTimeSince = paidAll.map { $0.dueDate }.min()
    }

    /// Category pieces of one month, biggest first.
    private static func pieces(_ items: [Payment]) -> [Piece] {
        let groups = Dictionary(grouping: items) { $0.subscription?.category?.name ?? "Altro" }
        return groups.map { key, list in
            Piece(id: key,
                  color: list.first?.subscription?.tint ?? CategoryPalette.color(-1),
                  cents: list.reduce(0) { $0 + $1.amountCents })
        }
        .sorted { $0.cents > $1.cents }
    }

    /// One row per category, biggest first, each with the subscriptions inside it.
    private static func categoryRows(_ items: [Payment]) -> [CategoryRow] {
        let groups = Dictionary(grouping: items) { $0.subscription?.category?.name ?? "Altro" }
        let rows: [CategoryRow] = groups.map { key, list in
            let category = list.first?.subscription?.category
            let bySub = Dictionary(grouping: list) { $0.subscription?.persistentModelID }
            let sorted = bySub.values
                .map { group -> (String, Int) in
                    (group.first?.subscription?.name ?? "", group.reduce(0) { $0 + $1.amountCents })
                }
                .sorted { $0.1 > $1.1 }
            let lines = sorted.enumerated().map { SubLine(id: $0.offset, name: $0.element.0, cents: $0.element.1) }
            return CategoryRow(id: key,
                               name: key,
                               symbol: category?.symbol ?? "ellipsis",
                               color: category?.tint ?? CategoryPalette.color(-1),
                               ink: category?.tintInk ?? CategoryPalette.ink(-1),
                               cents: list.reduce(0) { $0 + $1.amountCents },
                               count: list.count,
                               lines: lines)
        }
        return rows.sorted { $0.cents > $1.cents }
    }
}
