import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Home: header, the big monthly total with the category bar, the "next 7 days" strip, and the list
/// of subscriptions (or the empty state). Everything arrives with a bounce.
/// Search, filters and the tab bar come in later steps.
struct HomeView: View {
    @Environment(\.appAccent) private var accent
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("userName") private var userName = ""
    /// How many items there were when the app last left the screen (for the missing-data alarm).
    @AppStorage("knownEntryCount") private var knownCount = 0
    @Query(sort: \Subscription.firstPaymentDate) private var subscriptions: [Subscription]

    @State private var showSettings = false
    @State private var showNew = false
    @State private var editing: Subscription?
    @State private var wipeAlarm: WipeAlarm?
    @State private var restoreFailed = false
    /// The monthly total as shown on screen: counts up from 0 when the app opens.
    @State private var shownMonthly: Double = 0

    /// Renewals within this many days count as "in arrivo".
    private let upcomingDays = 7

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    if subscriptions.isEmpty {
                        emptyState
                    } else {
                        hero
                        if !shares.isEmpty {
                            breakdown
                        }
                        if !upcoming.isEmpty {
                            upcomingStrip
                        }
                        listHeader
                        list
                    }
                }
                .padding(.horizontal, Space.s2)
                .padding(.bottom, Space.s6)
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showNew) {
            SubscriptionFormView()
        }
        .sheet(item: $editing) { item in
            SubscriptionFormView(subscription: item)
        }
        .overlay {
            if let alarm = wipeAlarm {
                WipeAlarmView(alarm: alarm,
                              onRestore: { found in restore(found.data, count: found.count) },
                              onPickFile: { pickFile() },
                              onLater: { withAnimation(Motion.spring) { wipeAlarm = nil } })
                    .transition(.opacity)
            }
        }
        .alert("Ripristino non riuscito", isPresented: $restoreFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Il file non è un backup valido di Cycle.")
        }
        .task {
            CategoryStore.seedIfNeeded(modelContext)
            appBecameActive()
            // The total counts up from 0 shortly after the screen appears.
            try? await Task.sleep(nanoseconds: 250_000_000)
            withAnimation(Motion.count) { shownMonthly = monthlyCents }
        }
        .onChange(of: monthlyCents) { _, newValue in
            withAnimation(Motion.count) { shownMonthly = newValue }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                appBecameActive()
            } else if phase == .background {
                // While the alarm is up the app is empty on purpose: keep the old count so it can come back.
                if wipeAlarm == nil { knownCount = BackupService.entryCount(modelContext) }
            }
        }
    }

    // MARK: Data safety (automatic backup + missing-data alarm)

    /// Runs when the app opens or comes back to the front.
    private func appBecameActive() {
        checkWipe()
        AutoBackup.runIfDue(modelContext)
        Notifier.rescheduleBackupReminder(hasData: BackupService.entryCount(modelContext) > 0)
    }

    /// If Cycle had data when it last left the screen and now opens empty, something wiped it:
    /// show the alarm with the newest automatic backup (looked up off the main thread, it may download).
    private func checkWipe() {
        guard wipeAlarm == nil, knownCount > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            guard wipeAlarm == nil, knownCount > 0, BackupService.entryCount(modelContext) == 0 else { return }
            let known = knownCount
            DispatchQueue.global(qos: .userInitiated).async {
                let found = AutoBackup.latest()
                DispatchQueue.main.async {
                    guard wipeAlarm == nil, BackupService.entryCount(modelContext) == 0 else { return }
                    Haptics.warning()
                    withAnimation(Motion.spring) { wipeAlarm = WipeAlarm(knownCount: known, found: found) }
                }
            }
        }
    }

    private func restore(_ data: Data, count: Int) {
        if BackupService.restore(data, into: modelContext) {
            Haptics.success()
            knownCount = count
            withAnimation(Motion.spring) { wipeAlarm = nil }
        } else {
            restoreFailed = true
        }
    }

    private func pickFile() {
        FilesPicker.present(types: [.json, .data]) { url in
            let opened = url.startAccessingSecurityScopedResource()
            defer { if opened { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url), let file = BackupService.decode(data) else {
                restoreFailed = true
                return
            }
            restore(data, count: BackupService.entryCount(file))
        }
    }

    // MARK: Numbers

    /// Paused subscriptions and running free trials cost nothing, so they are left out of the totals.
    private var counted: [Subscription] {
        subscriptions.filter { !$0.isPaused && !$0.isInTrialNow }
    }

    private var monthlyCents: Double {
        counted.reduce(0.0) { $0 + $1.monthlyCents }
    }

    private var yearlyCents: Double {
        counted.reduce(0.0) { $0 + $1.yearlyCents }
    }

    /// Renewals within the next week (paused ones do not renew).
    private var upcoming: [Subscription] {
        subscriptions.filter { !$0.isPaused && $0.daysUntilRenewal() <= upcomingDays }
    }

    /// Default order: the next renewal first.
    private var sortedSubscriptions: [Subscription] {
        subscriptions.sorted { $0.nextRenewal() < $1.nextRenewal() }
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
                Text("Personale · " + dateText)
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
                Text(greeting)
                    .serif(32)
                    .foregroundStyle(Theme.ink)
            }
            Spacer()
            // Temporary: the + moves to the middle of the tab bar when the tab bar is built.
            Button {
                Haptics.light()
                showNew = true
            } label: {
                Image(systemName: "plus")
                    .font(AppFont.sans(17, .semibold))
                    .foregroundStyle(Theme.btnFg)
                    .frame(width: 44, height: 44)
                    .background(accent.color, in: Circle())
            }
            .buttonStyle(PlusPressStyle())
            .accessibilityLabel("Nuovo abbonamento")
            Button {
                Haptics.selection()
                showSettings = true
            } label: {
                Image(systemName: "person")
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
        let count = subscriptions.count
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
                // The first rows arrive one after the other; later ones do not wait.
                let delay = 0.5 + 0.08 * Double(min(pair.offset, 8))
                Button {
                    Haptics.selection()
                    editing = pair.element
                } label: {
                    SubscriptionRow(subscription: pair.element, delay: delay)
                }
                .buttonStyle(PressStyle(scale: 0.97))
                .popIn(delay: delay)
            }
        }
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
                showNew = true
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, Space.s1)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Space.s7)
        .popIn()
    }
}
