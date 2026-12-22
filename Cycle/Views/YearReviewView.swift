import SwiftUI
import SwiftData

/// "Il tuo 2026" (build 21, rebuilt in build 23 with ideas from Scoot's yearly recap): the year in subscriptions, one
/// scrolling page opened from Statistiche, or by tapping the 31 December notification.
/// The button shows whenever a year is picked with the year pill (any month, any year; build 22), and in December
/// and January on every period (January looks back at the year before). A year still running says "finora".
/// - The opening show: the title springs in word by word, then the ring is built one category at a time, and each
///   piece adds its amount to the total in the middle as it lands. Tapping the ring plays it again.
/// - The rest springs in as it is scrolled to. With Reduce Motion everything is simply in place.
/// - "Condividi" makes one long picture of the whole page.
struct YearReviewView: View {
    let review: YearReview

    @Environment(\.colorScheme) private var scheme
    @Environment(\.appAccent) private var accent
    @State private var stage = YearStage()
    @State private var show: Task<Void, Never>?
    @State private var played = false
    @State private var shareItem: ShareItem?
    @State private var shareFailed = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 0) {
                    YearReviewContent(review: review, stage: stage, onTapRing: replay)
                    Button("Condividi") { share() }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.top, Space.s4)
                }
                .padding(.horizontal, Space.s2)
                .padding(.bottom, Space.s6)
            }
            .tabBarSpace()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { share() } label: { Image(systemName: "square.and.arrow.up") }
                    .accessibilityLabel("Condividi")
            }
        }
        .onAppear {
            guard !played else { return }
            played = true
            play(opening: true)
        }
        .onDisappear {
            // Left half way: everything is in place when the page is seen again.
            show?.cancel()
            stage = .complete(review)
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(url: item.url)
                .presentationDetents([.medium, .large])
        }
        .alert("Impossibile creare l’immagine", isPresented: $shareFailed) {
            Button("OK", role: .cancel) {}
        }
    }

    // MARK: The show

    private func replay() {
        guard stage.finished, !Motion.reduced else { return }
        play(opening: false)
    }

    private func play(opening: Bool) {
        show?.cancel()
        guard !Motion.reduced else {
            stage = .complete(review)
            return
        }
        let segments = review.segments
        // Quicker when there are many categories, so the show never drags.
        let step = min(0.62, max(0.2, 1.7 / Double(max(1, segments.count))))
        show = Task { @MainActor in
            func wait(_ seconds: Double) async -> Bool {
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                return !Task.isCancelled
            }
            if opening {
                stage.titleIn = true
                guard await wait(0.42) else { return }
            } else {
                // The pieces fly off, then come back one by one. What is below stays in place.
                stage.landed = 0
                withAnimation(Motion.spring) { stage.spent = 0 }
                guard await wait(0.3) else { return }
            }
            var total = 0
            for (index, segment) in segments.enumerated() {
                total += segment.cents
                stage.landed = index + 1
                withAnimation(.easeOut(duration: step + 0.12)) { stage.spent = Double(total) }
                Haptics.pattern([(.rigid, min(1, 0.45 + 0.1 * CGFloat(index)), 0)])
                guard await wait(step) else { return }
            }
            stage.finished = true
            stage.pop = true
            Haptics.boing()
            guard await wait(0.14) else { return }
            stage.pop = false
        }
    }

    // MARK: Share

    /// One long picture of the whole page, in the look (light or dark) the app has now.
    @MainActor
    private func share() {
        Haptics.selection()
        let card = YearReviewContent(review: review, stage: .complete(review), still: true)
            .padding(.horizontal, Space.s2)
            .padding(.vertical, Space.s4)
            .frame(width: 390)
            .background(Theme.bg)
            .environment(\.colorScheme, scheme)
            .environment(\.appAccent, accent)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Cycle \(review.year).png")
        guard let data = renderer.uiImage?.pngData(), (try? data.write(to: url, options: .atomic)) != nil else {
            AppLog.error("Immagine dell'anno non creata")
            shareFailed = true
            return
        }
        shareItem = ShareItem(url: url)
    }
}

/// How far the opening show has got.
private struct YearStage {
    var titleIn = false
    /// How many pieces of the ring are in place.
    var landed = 0
    /// The amount in the middle, in cents.
    var spent: Double = 0
    /// The ring is complete: what is below may spring in.
    var finished = false
    /// The amount swells for a moment when the last piece has landed.
    var pop = false

    static func complete(_ review: YearReview) -> YearStage {
        YearStage(titleIn: true, landed: review.segments.count, spent: Double(review.spentCents), finished: true)
    }
}

/// Springs up into place when `shown` becomes true.
private struct RiseIn: ViewModifier {
    var shown: Bool
    var delay: Double = 0
    var from: CGFloat = 34

    func body(content: Content) -> some View {
        content
            .offset(y: shown ? 0 : from)
            .scaleEffect(shown ? 1 : 0.96)
            .opacity(shown ? 1 : 0)
            .animation(Motion.bounce?.delay(delay), value: shown)
    }
}

/// Tells its content when it has been scrolled into view (and `ready` is true). Stays true from then on, also when
/// the ring is played again. With `still` it is true from the start (the shared picture).
private struct Reveal<Content: View>: View {
    var still: Bool
    var ready: Bool
    @ViewBuilder var content: (Bool) -> Content
    @State private var seen = false
    @State private var opened = false

    var body: some View {
        content(still || opened)
            .background {
                if !still {
                    GeometryReader { geo in
                        // The tab bar covers about the last 100 pt of the screen.
                        Color.clear
                            .onChange(of: geo.frame(in: .global).minY < Motion.revealLine, initial: true) { _, near in
                                if near || Motion.showsAtOnce {
                                    seen = true
                                    if ready { opened = true }
                                }
                            }
                    }
                }
            }
            .onChange(of: ready, initial: true) { _, now in
                if now && seen { opened = true }
            }
    }
}

/// Everything on the page: shared by the screen and by the picture made with "Condividi" (`still`).
private struct YearReviewContent: View {
    let review: YearReview
    var stage: YearStage
    var still = false
    var onTapRing: () -> Void = {}

    /// The subscription rows come in one at a time: how many have been scrolled to, how many are in, and when the
    /// last one started.
    @State private var rowsSeen = 0
    @State private var rowsIn = 0
    @State private var lastRowIn = Date.distantPast

    var body: some View {
        VStack(spacing: 0) {
            title
            Text(review.subtitle)
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
                .multilineTextAlignment(.center)
                .padding(.top, Space.s0)
            ring
                .padding(.vertical, Space.s2)
            chips
            subscriptionList
            tiles
                .padding(.top, Space.s3)
            if !review.moments.isEmpty { momentsList }
        }
    }

    private func reveal<C: View>(@ViewBuilder _ content: @escaping (Bool) -> C) -> some View {
        Reveal(still: still, ready: stage.finished, content: content)
    }

    // MARK: Title

    /// Word by word, so each one can spring in. The picture is the user's own, so it says "Il mio".
    private var title: some View {
        let text = still ? review.title.replacingOccurrences(of: "Il tuo", with: "Il mio") : review.title
        let words = text.split(separator: " ").map(String.init)
        return HStack(spacing: Space.s1) {
            ForEach(Array(words.enumerated()), id: \.offset) { pair in
                Text(pair.element)
                    .serif(32)
                    .foregroundStyle(Theme.ink)
                    .modifier(RiseIn(shown: stage.titleIn, delay: 0.09 * Double(pair.offset)))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isHeader)
    }

    // MARK: Ring

    /// Drawn exactly like the app icon (tools/icon/make_icon.py): one piece per category, 6° gaps, straight cuts
    /// towards the centre, corners rounded by 12% of the ring's width.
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
                let landed = stage.landed > pair.offset
                sector
                    .fill(pair.element.color)
                    // The rounded corners: a line as wide as two corner radii, drawn along the edge.
                    .overlay {
                        sector.stroke(pair.element.color,
                                      style: StrokeStyle(lineWidth: IconRingSector.cornerWidth(size: 260),
                                                         lineJoin: .round))
                    }
                    .scaleEffect(landed ? 1 : 0.55)
                    .rotationEffect(.degrees(landed ? 0 : -25))
                    .opacity(landed ? 1 : 0)
                    .animation(Motion.bounce, value: landed)
            }
            VStack(spacing: 0) {
                Text("Speso")
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
                HStack(alignment: .firstTextBaseline, spacing: Space.s0) {
                    Text("€")
                        .serif(22)
                        .foregroundStyle(Theme.mut)
                    CountingEuros(value: stage.spent, size: 44)
                        .foregroundStyle(Theme.ink)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .scaleEffect(stage.pop ? 1.09 : 1)
                .animation(Motion.press, value: stage.pop)
                Text(review.count == 1 ? "1 pagamento" : "\(review.count) pagamenti")
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
            }
            .frame(width: 140)
        }
        .frame(width: 260, height: 260)
        .contentShape(Circle())
        .onTapGesture { onTapRing() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Speso \(Money.string(Double(review.spentCents))), \(review.count) pagamenti")
    }

    // MARK: Chips

    /// Each chip lands together with its piece of the ring.
    private var chips: some View {
        CenteredFlow(spacing: Space.s1) {
            ForEach(Array(review.segments.enumerated()), id: \.element.id) { pair in
                let landed = stage.landed > pair.offset
                Text("\(pair.element.name) € \((Double(pair.element.cents) / 100).rounded().formatted(.number.precision(.fractionLength(0))))")
                    .font(AppFont.sans(13, .semibold))
                    .foregroundStyle(Color(hex: 0x2B2620))
                    .padding(.horizontal, 12)
                    .padding(.vertical, Space.s0)
                    .background(pair.element.color, in: Capsule())
                    .scaleEffect(landed ? 1 : 0.4)
                    .offset(y: landed ? 0 : -30)
                    .opacity(landed ? 1 : 0)
                    .animation(Motion.bounce?.delay(landed ? 0.14 : 0), value: landed)
            }
        }
    }

    // MARK: I tuoi abbonamenti

    private func sectionTitle(_ text: String, trailing: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text)
                .serif(22)
                .foregroundStyle(Theme.ink)
            Spacer(minLength: Space.s1)
            if let trailing {
                Text(trailing)
                    .serif(17)
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
            }
        }
        .padding(.top, Space.s4)
        .padding(.bottom, Space.s1)
    }

    private var subscriptionList: some View {
        let top = max(1, review.lines.first?.cents ?? 1)
        return VStack(spacing: 0) {
            reveal { on in
                sectionTitle("I tuoi abbonamenti", trailing: Money.string(Double(review.spentCents)))
                    .modifier(RiseIn(shown: on))
            }
            ForEach(review.lines) { line in
                subscriptionRow(line, share: CGFloat(line.cents) / CGFloat(top), on: still || rowsIn > line.id)
                    .background {
                        if !still {
                            GeometryReader { geo in
                                Color.clear
                                    .onChange(of: geo.frame(in: .global).minY < Motion.revealLine, initial: true) { _, near in
                                        if near || Motion.showsAtOnce { rowsSeen = max(rowsSeen, line.id + 1) }
                                    }
                            }
                        }
                    }
            }
        }
        .task(id: stage.finished ? rowsSeen : 0) { await bringRowsIn() }
    }

    /// Lets in the rows that have been scrolled to, one after the other, never two together (build 24).
    @MainActor
    private func bringRowsIn() async {
        guard !still, stage.finished else { return }
        if Motion.reduced {
            rowsIn = review.lines.count
            return
        }
        // A little quicker with a long list.
        let gap = min(0.28, 2.4 / Double(max(1, review.lines.count)))
        while rowsIn < rowsSeen {
            let wait = gap - Date.now.timeIntervalSince(lastRowIn)
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
            // Scrolled further meanwhile: a new round has taken over.
            if Task.isCancelled { return }
            lastRowIn = Date.now
            rowsIn += 1
        }
    }

    /// The row springs up, its icon pops, then the bar runs out from the left while the amount counts up with it.
    private func subscriptionRow(_ line: YearReview.Line, share: CGFloat, on: Bool) -> some View {
        HStack(alignment: .top, spacing: Space.s2) {
            Image(systemName: line.symbol)
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(line.ink)
                .frame(width: 40, height: 40)
                .background(line.color.opacity(0.7), in: Circle())
                .scaleEffect(on ? 1 : 0.3)
                .animation(Motion.bounce?.delay(0.1), value: on)
            VStack(alignment: .leading, spacing: Space.s1) {
                HStack(spacing: Space.s1) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(line.name)
                            .serif(17)
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                        Text(line.count == 1 ? "1 pagamento" : "\(line.count) pagamenti")
                            .font(AppFont.sans(13))
                            .foregroundStyle(Theme.mut)
                    }
                    Spacer(minLength: Space.s1)
                    HStack(spacing: Space.s0) {
                        Text("€").serif(17)
                        CountingNumber(value: on ? Double(line.cents) : 0, size: 17)
                            .animation(Motion.reduced ? nil : .easeOut(duration: 0.7).delay(0.3), value: on)
                    }
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                }
                GeometryReader { geo in
                    RoundedRectangle(cornerRadius: Radius.bar, style: .continuous)
                        .fill(line.color)
                        .frame(width: on ? max(6, geo.size.width * share) : 0)
                        .animation(Motion.glide?.delay(0.3), value: on)
                }
                .frame(height: 6)
            }
        }
        .padding(.vertical, Space.s2)
        .overlay(alignment: .top) { Hairline() }
        // The row moves as one block, bar included.
        .geometryGroup()
        .modifier(RiseIn(shown: on, from: 54))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(line.name), \(Money.string(Double(line.cents))), \(line.count == 1 ? "1 pagamento" : "\(line.count) pagamenti")")
    }

    // MARK: Tiles

    /// One half-width tile; tiles with nothing to say are never made.
    private struct Tile: Identifiable {
        let id: String
        let value: String
        let caption: String
    }

    private var countTiles: [Tile] {
        var out: [Tile] = []
        if review.raisedCount > 0 {
            out.append(Tile(id: "Prezzi aumentati", value: "\(review.raisedCount)",
                            caption: "+\(Money.string(review.raisedYearlyCents)) all’anno"))
        }
        if review.trialsEnded > 0 {
            out.append(Tile(id: "Prove finite", value: "\(review.trialsEnded)", caption: "senza pagare nulla"))
        }
        return out
    }

    private var costTiles: [Tile] {
        var out: [Tile] = []
        if let day = review.perDayCents {
            out.append(Tile(id: "Al giorno", value: Money.string(day), caption: "in media"))
        }
        if let next = review.nextYearCents {
            out.append(Tile(id: "Nel \(String(review.year + 1))", value: Money.string(next),
                            caption: "con gli abbonamenti di oggi"))
        }
        return out
    }

    private var tiles: some View {
        VStack(spacing: Space.s1) {
            if let month = review.topMonth {
                reveal { on in
                    tile("Mese più caro", caption: YearReview.monthName(month, year: review.year), chart: on) {
                        Text(Money.string(Double(review.monthTotals[month]))).serif(28)
                    }
                    .modifier(RiseIn(shown: on))
                }
            }
            tileRow(countTiles)
            if let cost = review.monthlyCost {
                reveal { on in
                    tile("Costo mensile", caption: review.isRunning ? "da gennaio a oggi" : "da gennaio a dicembre") {
                        HStack(spacing: Space.s1) {
                            Text(Money.string(cost.from)).serif(28)
                            Image(systemName: "arrow.right")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(Theme.mut)
                                .accessibilityLabel("diventato")
                            Text(Money.string(cost.to)).serif(28)
                        }
                    }
                    .modifier(RiseIn(shown: on))
                }
            }
            tileRow(costTiles)
        }
    }

    /// Two tiles side by side, or a single wide one.
    @ViewBuilder
    private func tileRow(_ items: [Tile]) -> some View {
        if !items.isEmpty {
            reveal { on in
                HStack(spacing: Space.s1) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { pair in
                        tile(pair.element.id, caption: pair.element.caption) {
                            Text(pair.element.value).serif(28)
                        }
                        .modifier(RiseIn(shown: on, delay: 0.07 * Double(pair.offset)))
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// `chart` nil = no chart; otherwise whether its bars have grown.
    private func tile<Value: View>(_ label: String, caption: String, chart: Bool? = nil,
                                   @ViewBuilder value: () -> Value) -> some View {
        VStack(alignment: .leading, spacing: Space.s0) {
            Text(label)
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            value()
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(caption)
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if let chart {
                miniChart(grown: chart)
                    .padding(.top, Space.s1)
            }
        }
        .padding(Space.s2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.tag, in: RoundedRectangle(cornerRadius: Radius.square, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// The 12 months, stacked in the colours of what was paid; a short stub for a month with nothing.
    private func miniChart(grown: Bool) -> some View {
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
                .scaleEffect(x: 1, y: grown ? 1 : 0.001, anchor: .bottom)
                .animation(Motion.bounce?.delay(0.045 * Double(index)), value: grown)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }

    // MARK: I momenti dell'anno

    private var momentsList: some View {
        VStack(spacing: 0) {
            reveal { on in
                sectionTitle("I momenti dell’anno")
                    .modifier(RiseIn(shown: on))
            }
            ForEach(review.moments) { moment in
                reveal { on in
                    HStack(spacing: Space.s2) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(moment.id)
                                .serif(17)
                                .foregroundStyle(Theme.ink)
                            Text(moment.detail)
                                .font(AppFont.sans(13))
                                .foregroundStyle(Theme.mut)
                                .lineLimit(1)
                        }
                        Spacer(minLength: Space.s1)
                        Text(moment.value)
                            .serif(22)
                            .monospacedDigit()
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .padding(.vertical, Space.s2)
                    .overlay(alignment: .top) { Hairline() }
                    .modifier(RiseIn(shown: on))
                    .accessibilityElement(children: .combine)
                }
            }
        }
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

    /// One subscription and what it cost this year.
    struct Line: Identifiable {
        let id: Int
        let name: String
        let symbol: String
        let color: Color
        let ink: Color
        let cents: Int
        let count: Int
    }

    /// One row of "I momenti dell'anno"; `id` is its title.
    struct Moment: Identifiable {
        let id: String
        let detail: String
        let value: String
    }

    let year: Int
    var spentCents = 0
    var count = 0
    var firstMonth = 0
    var segments: [Segment] = []
    var months: [[MonthPiece]] = Array(repeating: [], count: 12)
    var monthTotals: [Int] = Array(repeating: 0, count: 12)
    var topMonth: Int?
    /// What each subscription cost, the most expensive first.
    var lines: [Line] = []
    var moments: [Moment] = []
    var raisedCount = 0
    var raisedYearlyCents: Double = 0
    var trialsEnded = 0
    /// Average cost of one day (see `averagePerDay`).
    var perDayCents: Double?
    /// What the subscriptions active today cost in a year. Only for the year just ended or still running.
    var nextYearCents: Double?
    /// Monthly cost in January and at the end, when it changed. Only for a year tracked since January.
    var monthlyCost: (from: Double, to: Double)?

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

        // Subscription by subscription.
        struct Paid { let sub: Subscription; let payments: [Payment]; let cents: Int; let first: Date }
        let bySub: [Paid] = subscriptions.compactMap { sub in
            let list = sub.payments.filter { $0.isPaid && inYear($0.dueDate) }
            guard let first = list.map(\.dueDate).min() else { return nil }
            return Paid(sub: sub, payments: list, cents: list.reduce(0) { $0 + $1.amountCents }, first: first)
        }
        lines = bySub
            .filter { $0.cents > 0 }
            .sorted { $0.cents != $1.cents ? $0.cents > $1.cents : $0.sub.name < $1.sub.name }
            .enumerated()
            .map { index, item in
                Line(id: index, name: item.sub.name, symbol: item.sub.category?.symbol ?? "square.stack",
                     color: item.sub.tint, ink: item.sub.tintInk, cents: item.cents, count: item.payments.count)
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

        // Free trials that simply ended this year.
        trialsEnded = subscriptions.filter { $0.isTrialFinished && inYear($0.trialEndDate) }.count

        // What the subscriptions going on today cost in a year: the same ones, and the same figure, as on Home.
        let now = Date.now
        let current = subscriptions.filter {
            $0.isActive && !$0.isInTrialNow && !$0.hasPlannedEnd
        }
        let thisYear = calendar.component(.year, from: now)
        if year == thisYear || year == YearReview.reviewYear(today: now, calendar: calendar) {
            let next = current.reduce(0.0) { $0 + $1.yearlyCents }
            if next > 0 { nextYearCents = next }
        }

        let allPaid = payments.filter { $0.isPaid && $0.subscription != nil }
        let firstEver = allPaid.map(\.dueDate).min()
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        if let firstEver {
            perDayCents = YearReview.averagePerDay(from: max(start, calendar.startOfDay(for: firstEver)),
                                                   to: min(end, tomorrow), subscriptions: subscriptions,
                                                   calendar: calendar)
        }

        // The last month that is over (0 = January): in a running year the current month does not count yet.
        let lastMonth = tomorrow >= end ? 11 : calendar.component(.month, from: tomorrow) - 2

        // Monthly cost, January against now (or December).
        if let firstEver, let february = calendar.date(byAdding: .month, value: 1, to: start),
           firstEver < february, lastMonth >= 2 {
            let from = YearReview.monthlyCost(at: february.addingTimeInterval(-1), subscriptions: subscriptions)
            let to = year == thisYear ? current.reduce(0.0) { $0 + $1.monthlyCents }
                : YearReview.monthlyCost(at: end.addingTimeInterval(-1), subscriptions: subscriptions)
            if from > 0, to > 0, abs(from - to) >= 1 { monthlyCost = (from, to) }
        }

        // I momenti dell'anno.
        var weekCalendar = calendar
        weekCalendar.firstWeekday = 2
        var weeks: [Date: Int] = [:]
        for payment in paid {
            if let week = weekCalendar.dateInterval(of: .weekOfYear, for: payment.dueDate) {
                weeks[week.start, default: 0] += payment.amountCents
            }
        }
        // On a tie the earlier one wins, so the answer never changes from one opening to the next.
        if count > 1, let week = weeks.min(by: { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }) {
            let sunday = calendar.date(byAdding: .day, value: 6, to: week.key) ?? week.key
            let lastDay = calendar.date(byAdding: .day, value: -1, to: end) ?? end
            moments.append(Moment(id: "Settimana più cara",
                                  detail: YearReview.span(max(week.key, start), min(sunday, lastDay), calendar),
                                  value: Money.string(Double(week.value))))
        }
        if let loyal = bySub.min(by: {
            $0.payments.count != $1.payments.count ? $0.payments.count > $1.payments.count : $0.first < $1.first
        }), loyal.payments.count > 1 {
            moments.append(Moment(id: "Il più fedele", detail: loyal.sub.name,
                                  value: "\(loyal.payments.count) pagamenti"))
        }
        // The month tracking started in is not a whole month, so it does not count.
        let firstWhole = firstMonth > 0 ? firstMonth + 1 : 0
        if lastMonth - firstWhole >= 2,
           let light = (firstWhole...lastMonth).min(by: { monthTotals[$0] < monthTotals[$1] }) {
            moments.append(Moment(id: "Mese più leggero", detail: YearReview.monthName(light, year: year),
                                  value: Money.string(Double(monthTotals[light]))))
        }
        // The longest run of days between two charges.
        let days = Set(paid.map { calendar.startOfDay(for: $0.dueDate) }).sorted()
        var quiet: (days: Int, from: Date, to: Date)?
        for (before, after) in zip(days, days.dropFirst()) {
            let free = (calendar.dateComponents([.day], from: before, to: after).day ?? 0) - 1
            if free > (quiet?.days ?? 1),
               let from = calendar.date(byAdding: .day, value: 1, to: before),
               let to = calendar.date(byAdding: .day, value: -1, to: after) {
                quiet = (free, from, to)
            }
        }
        if let quiet {
            moments.append(Moment(id: "Più giorni senza addebiti",
                                  detail: YearReview.span(quiet.from, quiet.to, calendar),
                                  value: "\(quiet.days) giorni"))
        }
    }

    /// Average cost of one day between two dates. Every payment is spread over the days it pays for (a yearly one
    /// over a year), so a big yearly payment does not weigh all on the few weeks tracked so far. Nil under a week.
    private static func averagePerDay(from: Date, to: Date, subscriptions: [Subscription], calendar: Calendar) -> Double? {
        func days(_ a: Date, _ b: Date) -> Int { calendar.dateComponents([.day], from: a, to: b).day ?? 0 }
        let length = days(from, to)
        guard length >= 7 else { return nil }
        var total = 0.0
        for sub in subscriptions {
            let list = sub.payments.filter { $0.isPaid }.sorted { $0.dueDate < $1.dueDate }
            for (index, payment) in list.enumerated() {
                let begins = calendar.startOfDay(for: payment.dueDate)
                guard var ends = calendar.date(byAdding: sub.cycleUnit.calendarComponent,
                                               value: max(1, sub.cycleEvery), to: begins) else { continue }
                // Renewed earlier than expected (restarted): the new payment takes over from its own day.
                if index + 1 < list.count {
                    let next = calendar.startOfDay(for: list[index + 1].dueDate)
                    if next > begins { ends = min(ends, next) }
                }
                let covered = days(max(begins, from), min(ends, to))
                let whole = days(begins, ends)
                if covered > 0, whole > 0 {
                    total += Double(payment.amountCents) * Double(covered) / Double(whole)
                }
            }
        }
        return total > 0 ? total / Double(length) : nil
    }

    /// What the subscriptions going on at that moment cost per month, at the price paid then.
    private static func monthlyCost(at date: Date, subscriptions: [Subscription]) -> Double {
        subscriptions.reduce(0.0) { sum, sub in
            guard !sub.hasPlannedEnd else { return sum }
            let history = sub.payments.filter { $0.isPaid }.sorted { $0.dueDate < $1.dueDate }
            let began = min(sub.createdAt, history.first?.dueDate ?? sub.createdAt)
            guard began <= date else { return sum }
            if let ended = sub.endedAt, ended <= date { return sum }
            if sub.isTrial, let trialEnd = sub.trialEndDate, trialEnd >= date { return sum }
            let price = history.last { $0.dueDate <= date }?.amountCents ?? history.first?.amountCents ?? sub.amountCents
            return sum + Double(price) / (Double(max(1, sub.cycleEvery)) * sub.cycleUnit.monthsPerUnit)
        }
    }

    /// "6–27 agosto", or "29 nov – 12 dic" across two months.
    private static func span(_ from: Date, _ to: Date, _ calendar: Calendar) -> String {
        if calendar.isDate(from, equalTo: to, toGranularity: .month) {
            let month = to.formatted(.dateTime.month(.wide))
            let first = calendar.component(.day, from: from), last = calendar.component(.day, from: to)
            return first == last ? "\(first) \(month)" : "\(first)–\(last) \(month)"
        }
        func short(_ date: Date) -> String {
            date.formatted(.dateTime.day().month(.abbreviated)).replacingOccurrences(of: ".", with: "")
        }
        return "\(short(from)) – \(short(to))"
    }
}
