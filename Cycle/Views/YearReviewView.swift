import SwiftUI
import SwiftData

/// "Il tuo 2026" (build 21): the year in subscriptions, one scrolling page opened from Statistiche.
/// The button shows whenever a year is picked with the year pill (any month, any year; build 22), and in December
/// and January on every period (January looks back at the year before). A year still running says "finora".
/// - A big ring drawn exactly like the app icon (tools/icon/make_icon.py): one piece per category, 6° gaps, straight
///   cuts towards the centre, corners rounded by 12% of the ring's width. The pieces pop into place one by one, and
///   the amount in the middle counts up.
/// - Category chips in their pastel colours.
/// - Neutral tiles (in Cycle a pastel colour always means a category, so the tiles stay grey and colour appears only
///   where it means one): Mese più caro (with the 12 months in category colours), Abbonamento più caro, Prezzi
///   aumentati, Risparmiato, Prove finite, Aggiunti · interrotti.
struct YearReviewView: View {
    let review: YearReview

    @State private var shown = false
    @State private var shownSpent: Double = 0

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 0) {
                    Text(review.title)
                        .serif(32)
                        .foregroundStyle(Theme.ink)
                    Text(review.subtitle)
                        .font(AppFont.sans(13))
                        .foregroundStyle(Theme.mut)
                        .multilineTextAlignment(.center)
                        .padding(.top, Space.s0)
                    ring
                        .padding(.top, Space.s2)
                        .padding(.bottom, Space.s2)
                    chips
                        .padding(.bottom, Space.s3)
                    tiles
                }
                .padding(.horizontal, Space.s2)
                .padding(.bottom, Space.s6)
            }
            .tabBarSpace()
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !shown else { return }
            shown = true
            withAnimation(Motion.count) { shownSpent = Double(review.spentCents) }
        }
    }

    // MARK: Ring

    private var ring: some View {
        let segments = review.segments
        let total = max(1, segments.reduce(0) { $0 + $1.cents })
        let gap = 6.0
        let free = 360.0 - Double(segments.count) * gap
        var starts: [Double] = []
        var angle = -90.0 + gap / 2
        for segment in segments {
            starts.append(angle)
            angle += free * Double(segment.cents) / Double(total) + gap
        }
        return ZStack {
            ForEach(Array(segments.enumerated()), id: \.element.id) { pair in
                let start = starts[pair.offset]
                let sweep = free * Double(pair.element.cents) / Double(total)
                let sector = IconRingSector(start: start, end: start + sweep)
                sector
                    .fill(pair.element.color)
                    // The rounded corners: a line as wide as two corner radii, drawn along the edge.
                    .overlay {
                        sector.stroke(pair.element.color,
                                      style: StrokeStyle(lineWidth: IconRingSector.cornerWidth(size: 260),
                                                         lineJoin: .round))
                    }
                    .scaleEffect(shown ? 1 : 0.55)
                    .rotationEffect(.degrees(shown ? 0 : -25))
                    .opacity(shown ? 1 : 0)
                    .animation(Motion.bounce?.delay(0.12 + 0.09 * Double(pair.offset)), value: shown)
            }
            VStack(spacing: 0) {
                Text("Speso")
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
                HStack(alignment: .firstTextBaseline, spacing: Space.s0) {
                    Text("€")
                        .serif(22)
                        .foregroundStyle(Theme.mut)
                    CountingEuros(value: shownSpent, size: 44)
                        .foregroundStyle(Theme.ink)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                Text(review.count == 1 ? "1 pagamento" : "\(review.count) pagamenti")
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
            }
            .frame(width: 140)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Speso \(Money.string(Double(review.spentCents))), \(review.count) pagamenti")
        }
        .frame(width: 260, height: 260)
    }

    // MARK: Chips

    private var chips: some View {
        CenteredFlow(spacing: Space.s1) {
            ForEach(review.segments) { segment in
                Text("\(segment.name) € \((Double(segment.cents) / 100).rounded().formatted(.number.precision(.fractionLength(0))))")
                    .font(AppFont.sans(13, .semibold))
                    .foregroundStyle(Color(hex: 0x2B2620))
                    .padding(.horizontal, 12)
                    .padding(.vertical, Space.s0)
                    .background(segment.color, in: Capsule())
            }
        }
        .popIn(delay: 0.4)
    }

    // MARK: Tiles

    private var tiles: some View {
        VStack(spacing: Space.s1) {
            tile("Mese più caro",
                 review.topMonth.map { Money.string(Double(review.monthTotals[$0])) } ?? "—",
                 review.topMonth.map { YearReview.monthName($0, year: review.year) } ?? "",
                 dot: nil, chart: true)
                .popIn(delay: 0.5)
            HStack(spacing: Space.s1) {
                tile("Abbonamento più caro",
                     review.topSub?.name ?? "—",
                     review.topSub.map { "\(Money.string($0.yearlyCents)) all’anno" } ?? "",
                     dot: review.topSub?.color)
                    .popIn(delay: 0.57)
                tile("Prezzi aumentati",
                     "\(review.raisedCount)",
                     review.raisedCount == 0 ? "nessun aumento" : "+\(Money.string(review.raisedYearlyCents)) all’anno",
                     dot: nil)
                    .popIn(delay: 0.64)
            }
            .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Space.s1) {
                tile("Risparmiato",
                     Money.string(review.savedYearlyCents),
                     review.stoppedCount == 0 ? "nessuno interrotto"
                        : "all’anno · \(review.stoppedCount) \(review.stoppedCount == 1 ? "interrotto" : "interrotti")",
                     dot: nil)
                    .popIn(delay: 0.71)
                tile("Prove finite",
                     "\(review.trialsEnded)",
                     "senza pagare nulla",
                     dot: nil)
                    .popIn(delay: 0.78)
            }
            .fixedSize(horizontal: false, vertical: true)
            tile("Aggiunti · interrotti",
                 "\(review.added) · \(review.stoppedCount)",
                 "nel \(String(review.year))",
                 dot: nil)
                .popIn(delay: 0.85)
        }
    }

    private func tile(_ label: String, _ value: String, _ caption: String, dot: Color?, chart: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: Space.s0) {
            Text(label)
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(value)
                .serif(28)
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            if !caption.isEmpty {
                HStack(spacing: 6) {
                    if let dot {
                        Circle().fill(dot).frame(width: 8, height: 8)
                    }
                    Text(caption)
                        .font(AppFont.sans(13))
                        .foregroundStyle(Theme.mut)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            if chart {
                miniChart
                    .padding(.top, Space.s1)
            }
        }
        .padding(Space.s2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.tag, in: RoundedRectangle(cornerRadius: Radius.square, style: .continuous))
    }

    /// The 12 months, stacked in the colours of what was paid; a short stub for a month with nothing.
    private var miniChart: some View {
        let top = max(1, review.monthTotals.max() ?? 1)
        let height: CGFloat = 56
        return HStack(alignment: .bottom, spacing: Space.s0) {
            ForEach(0..<12, id: \.self) { index in
                VStack(spacing: 2) {
                    let pieces = review.months[index]
                    if pieces.isEmpty {
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(Theme.line)
                            .frame(height: 3)
                    } else {
                        // Biggest piece at the bottom.
                        ForEach(Array(pieces.reversed())) { piece in
                            RoundedRectangle(cornerRadius: Radius.bar, style: .continuous)
                                .fill(piece.color)
                                .frame(height: max(2, (height - 2 * CGFloat(pieces.count - 1))
                                                   * CGFloat(piece.cents) / CGFloat(top)))
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: height, alignment: .bottom)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// One piece of the year ring, drawn like the pieces of the app icon (see tools/icon/make_icon.py): ring middle at
/// 96/260 of the size, width 0.40 × that radius, straight cuts that point at the centre. The shape is inset by the
/// corner radius; stroking it with `cornerWidth` brings it back to full size with round corners.
struct IconRingSector: Shape {
    /// Degrees, 0 = right, growing clockwise; -90 is the top.
    var start: Double
    var end: Double

    private static func sizes(_ size: CGFloat) -> (mid: Double, width: Double, corner: Double) {
        let mid = 96.0 * Double(size) / 260.0
        let width = mid * 0.115 / 0.285
        return (mid, width, width * 0.12)
    }

    static func cornerWidth(size: CGFloat) -> CGFloat {
        CGFloat(2 * sizes(size).corner)
    }

    func path(in rect: CGRect) -> Path {
        let size = min(rect.width, rect.height)
        let s = Self.sizes(size)
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outer = s.mid + s.width / 2 - s.corner
        let inner = s.mid - s.width / 2 + s.corner
        func degrees(_ x: Double) -> Double { asin(min(1, x)) * 180 / .pi }
        func point(_ radius: Double, _ angle: Double) -> CGPoint {
            let t = angle * .pi / 180
            return CGPoint(x: center.x + CGFloat(radius * cos(t)), y: center.y + CGFloat(radius * sin(t)))
        }
        let oa = start + degrees(s.corner / outer)
        let ob = end - degrees(s.corner / outer)
        let ia = start + degrees(s.corner / inner)
        let ib = end - degrees(s.corner / inner)
        let steps = max(4, Int(ceil((end - start) / 2)))

        var path = Path()
        for k in 0...steps {
            let p = point(outer, oa + (ob - oa) * Double(k) / Double(steps))
            if k == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        for k in 0...steps {
            path.addLine(to: point(inner, ib - (ib - ia) * Double(k) / Double(steps)))
        }
        path.closeSubpath()
        return path
    }
}

/// Whole euros that count up ("356", "1.234"), for the middle of the ring.
private struct CountingEuros: View, Animatable {
    var value: Double
    var size: CGFloat

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(Int((value / 100).rounded()).formatted(.number))
            .font(AppFont.serif(size))
            .tracking(-size * 0.01)
            .monospacedDigit()
    }
}

/// Lays its items out in rows, each row centred, wrapping when the width runs out.
struct CenteredFlow: Layout {
    var spacing: CGFloat = 8

    private func rows(_ subviews: Subviews, width: CGFloat) -> [[(index: Int, size: CGSize)]] {
        var rows: [[(index: Int, size: CGSize)]] = [[]]
        var x: CGFloat = 0
        for (index, view) in subviews.enumerated() {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + spacing + size.width > width {
                rows.append([])
                x = 0
            }
            x += (x > 0 ? spacing : 0) + size.width
            rows[rows.count - 1].append((index: index, size: size))
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 360
        let all = rows(subviews, width: width)
        let height = all.reduce(CGFloat(0)) { $0 + ($1.map { $0.size.height }.max() ?? 0) }
            + spacing * CGFloat(max(0, all.count - 1))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews, width: bounds.width) {
            let rowWidth = row.reduce(CGFloat(0)) { $0 + $1.size.width } + spacing * CGFloat(max(0, row.count - 1))
            let rowHeight = row.map { $0.size.height }.max() ?? 0
            var x = bounds.minX + (bounds.width - rowWidth) / 2
            for item in row {
                subviews[item.index].place(at: CGPoint(x: x, y: y + (rowHeight - item.size.height) / 2),
                                           proposal: ProposedViewSize(item.size))
                x += item.size.width + spacing
            }
            y += rowHeight + spacing
        }
    }
}

/// The numbers for "Il tuo <anno>", from the confirmed payments of that year.
struct YearReview {
    struct Segment: Identifiable {
        let id: String
        let name: String
        let color: Color
        let cents: Int
    }

    struct MonthPiece: Identifiable {
        let id: String
        let color: Color
        let cents: Int
    }

    let year: Int
    var spentCents = 0
    var count = 0
    var firstMonth = 0
    var segments: [Segment] = []
    var months: [[MonthPiece]] = Array(repeating: [], count: 12)
    var monthTotals: [Int] = Array(repeating: 0, count: 12)
    var topMonth: Int?
    var topSub: (name: String, color: Color, yearlyCents: Double)?
    var raisedCount = 0
    var raisedYearlyCents: Double = 0
    var savedYearlyCents: Double = 0
    var stoppedCount = 0
    var trialsEnded = 0
    var added = 0

    /// The year to look back at today: this year in December, last year in January, otherwise none.
    static func reviewYear(today: Date = Date.now, calendar: Calendar = .current) -> Int? {
        let month = calendar.component(.month, from: today)
        let year = calendar.component(.year, from: today)
        if month == 12 { return year }
        if month == 1 { return year - 1 }
        return nil
    }

    /// "Dicembre" (index 0 = January).
    static func monthName(_ index: Int, year: Int) -> String {
        let date = Calendar.current.date(from: DateComponents(year: year, month: index + 1, day: 1)) ?? Date.now
        return date.formatted(.dateTime.month(.wide)).capitalized
    }

    /// True for the current year before December: it is still running, so the page says "finora" (build 22).
    var isRunning: Bool {
        let calendar = Calendar.current
        return year == calendar.component(.year, from: Date.now) && calendar.component(.month, from: Date.now) < 12
    }

    /// "Il tuo 2026", or "Il tuo 2027 finora" while the year is still running.
    var title: String {
        "Il tuo \(String(year))" + (isRunning ? " finora" : "")
    }

    /// "Da novembre, quando hai iniziato a usare Cycle"; "Da gennaio a oggi" for a running year; "Da gennaio a
    /// dicembre" for a full one.
    var subtitle: String {
        if isRunning && firstMonth == 0 {
            return "Da gennaio a oggi"
        }
        if firstMonth > 0 {
            let name = YearReview.monthName(firstMonth, year: year).lowercased()
            return "Da \(name), quando hai iniziato a usare Cycle"
        }
        return "Da gennaio a dicembre"
    }

    var isEmpty: Bool { count == 0 }

    init(year: Int, payments: [Payment], subscriptions: [Subscription], calendar: Calendar = .current) {
        self.year = year
        guard let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1)),
              let end = calendar.date(from: DateComponents(year: year + 1, month: 1, day: 1)) else { return }
        func inYear(_ date: Date?) -> Bool {
            guard let date else { return false }
            return date >= start && date < end
        }

        let paid = payments.filter { $0.isPaid && $0.subscription != nil && inYear($0.dueDate) }
        spentCents = paid.reduce(0) { $0 + $1.amountCents }
        count = paid.count
        if let first = paid.map(\.dueDate).min() {
            firstMonth = calendar.component(.month, from: first) - 1
        }

        // Categories, biggest first.
        let byCategory = Dictionary(grouping: paid) { $0.subscription?.category?.name ?? "Altro" }
        segments = byCategory.map { name, list in
            Segment(id: name, name: name,
                    color: list.first?.subscription?.tint ?? CategoryPalette.color(-1),
                    cents: list.reduce(0) { $0 + $1.amountCents })
        }
        .filter { $0.cents > 0 }
        .sorted { $0.cents > $1.cents }

        // Month by month, in category colours.
        for index in 0..<12 {
            let items = paid.filter { calendar.component(.month, from: $0.dueDate) == index + 1 }
            monthTotals[index] = items.reduce(0) { $0 + $1.amountCents }
            let groups = Dictionary(grouping: items) { $0.subscription?.category?.name ?? "Altro" }
            months[index] = groups.map { name, list in
                MonthPiece(id: name, color: list.first?.subscription?.tint ?? CategoryPalette.color(-1),
                           cents: list.reduce(0) { $0 + $1.amountCents })
            }
            .filter { $0.cents > 0 }
            .sorted { $0.cents > $1.cents }
        }
        if let best = monthTotals.indices.max(by: { monthTotals[$0] < monthTotals[$1] }), monthTotals[best] > 0 {
            topMonth = best
        }

        // The priciest subscription (per year) among those paid this year.
        let paidSubs = subscriptions.filter { sub in sub.payments.contains { $0.isPaid && inYear($0.dueDate) } }
        if let top = paidSubs.max(by: { $0.yearlyCents < $1.yearlyCents }) {
            topSub = (top.name, top.tint, top.yearlyCents)
        }

        // Prices that went up this year (between two confirmed payments).
        for sub in subscriptions {
            let history = sub.payments.filter { $0.isPaid }.sorted { $0.dueDate < $1.dueDate }
            guard history.count > 1 else { continue }
            let perYear = 12.0 / (Double(max(1, sub.cycleEvery)) * sub.cycleUnit.monthsPerUnit)
            var raised = false
            for i in 1..<history.count where inYear(history[i].dueDate) {
                let delta = history[i].amountCents - history[i - 1].amountCents
                if delta > 0 && history[i - 1].amountCents > 0 {
                    raised = true
                    raisedYearlyCents += Double(delta) * perYear
                }
            }
            if raised { raisedCount += 1 }
        }

        // Interrupted by hand this year: what they would have cost per year.
        let stopped = subscriptions.filter { inYear($0.endedAt) && !$0.hasPlannedEnd }
        stoppedCount = stopped.count
        savedYearlyCents = stopped.reduce(0) { $0 + $1.yearlyCents }

        // Free trials that simply ended this year.
        trialsEnded = subscriptions.filter { $0.isTrialFinished && inYear($0.trialEndDate) }.count

        // Added this year: its first payment (or the day it was added, if it has none) falls in the year.
        added = subscriptions.filter { sub in
            inYear(sub.payments.map(\.dueDate).min() ?? sub.createdAt)
        }.count
    }
}
