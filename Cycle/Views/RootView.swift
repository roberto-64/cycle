import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// The app's frame: the four screens, the tab bar at the bottom, the "Nuovo abbonamento" sheet opened by the
/// centre +, and the data safety net (automatic backup + missing-data alarm), which sits above everything.
struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    /// How many items there were when the app last left the screen (for the missing-data alarm).
    @AppStorage("knownEntryCount") private var knownCount = 0

    /// Charges that have not been confirmed yet (the number on the Pagamenti tab).
    @Query(filter: #Predicate<Payment> { $0.isPaid == false }) private var unpaid: [Payment]
    /// All subscriptions, only to notice when anything that affects a renewal reminder changes.
    @Query private var subscriptions: [Subscription]

    /// Set when "Il tuo <anno> è pronto!" is tapped (31 December, build 23).
    @ObservedObject private var yearLink = YearReviewLink.shared

    @State private var tab: AppTab = .home
    /// The screens opened so far. A screen is only built the first time you open it, so its entrance animation
    /// plays once (Home when the app starts, the others the first time you visit them) and never again.
    @State private var visited: Set<AppTab> = [.home]
    @State private var showNew = false
    @State private var wipeAlarm: WipeAlarm?
    @State private var restoreFailed = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            screens
        }
        // The tab bar floats over the screens; each screen leaves room for it with `tabBarSpace()`. (Build 22: it
        // used to be a safe-area inset here, but Home and Statistiche sit inside a NavigationStack since build 21,
        // which ignored that inset, so their lists ran under the bar with no room at the bottom.)
        .overlay(alignment: .bottom) {
            CycleTabBar(selection: $tab, badges: [.payments: pendingCount], onAdd: openNew)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .sheet(isPresented: $showNew) {
            SubscriptionFormView()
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
        }
        // The 31 December notification was tapped (also when that tap started the app): go to Statistiche, which
        // opens the page. An open sheet stays, so nothing being typed is lost; the page waits behind it.
        .onChange(of: yearLink.year, initial: true) { _, year in
            if year != nil { tab = .stats }
        }
        // Any change that moves a reminder (added, edited, interrupted, deleted, restored) re-plans them all.
        .onChange(of: reminderSignature) { _, _ in
            Notifier.rescheduleRenewals(subscriptions)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                CrashWatch.markRunning()
                appBecameActive()
            } else if phase == .background {
                CrashWatch.markCleanExit()
                // While the alarm is up the app is empty on purpose: keep the old count so it can come back.
                if wipeAlarm == nil { knownCount = BackupService.entryCount(modelContext) }
            }
        }
    }

    /// Screens stay alive once opened and the chosen one fades in (so nothing replays its entrance when you come
    /// back to it). A screen that has not been opened yet is not built, so its entrance plays on the first visit.
    private var screens: some View {
        ZStack {
            HomeView(onAdd: openNew)
                .opacity(tab == .home ? 1 : 0)
                .allowsHitTesting(tab == .home)
                .accessibilityHidden(tab != .home)
            if visited.contains(.calendar) {
                CalendarView()
                    .opacity(tab == .calendar ? 1 : 0)
                    .allowsHitTesting(tab == .calendar)
                    .accessibilityHidden(tab != .calendar)
            }
            if visited.contains(.stats) {
                StatisticsView(requestedYear: $yearLink.year)
                    .opacity(tab == .stats ? 1 : 0)
                    .allowsHitTesting(tab == .stats)
                    .accessibilityHidden(tab != .stats)
            }
            if visited.contains(.payments) {
                PaymentsView()
                    .opacity(tab == .payments ? 1 : 0)
                    .allowsHitTesting(tab == .payments)
                    .accessibilityHidden(tab != .payments)
            }
        }
        .animation(Motion.spring, value: tab)
        .onChange(of: tab) { _, new in
            visited.insert(new)
        }
    }

    /// Unpaid charges that have already come due.
    private var pendingCount: Int {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date.now)) ?? Date.now
        return unpaid.filter { $0.dueDate < tomorrow }.count
    }

    /// A fingerprint of everything that decides when and what a renewal reminder says.
    private var reminderSignature: Int {
        var hasher = Hasher()
        for sub in subscriptions {
            hasher.combine(sub.persistentModelID)
            hasher.combine(sub.name)
            hasher.combine(sub.amountCents)
            hasher.combine(sub.cycleEvery)
            hasher.combine(sub.cycleUnit.rawValue)
            hasher.combine(sub.firstPaymentDate)
            hasher.combine(sub.reminderEnabled)
            hasher.combine(sub.reminderDaysBefore)
            hasher.combine(sub.isPaused)
            hasher.combine(sub.pauseUntil)
            hasher.combine(sub.trialEndsAtEnd)
            hasher.combine(sub.isTrial)
            hasher.combine(sub.trialEndDate)
            hasher.combine(sub.endedAt)
            hasher.combine(sub.paymentLimit)
            // Confirming today's payment removes today's "si rinnova oggi" reminder.
            hasher.combine(sub.payments.filter { $0.isPaid }.count)
        }
        return hasher.finalize()
    }

    private func openNew() {
        showNew = true
    }

    // MARK: Data safety (automatic backup + missing-data alarm)

    /// Runs when the app opens or comes back to the front.
    private func appBecameActive() {
        checkWipe()
        // New renewals since the last time become "da confermare" (before the backup, so it includes them).
        PaymentService.sync(modelContext)
        AutoBackup.runIfDue(modelContext)
        Notifier.rescheduleBackupReminder(hasData: BackupService.entryCount(modelContext) > 0)
        // Time has passed since last time: plan the next renewal reminders.
        Notifier.rescheduleRenewals(modelContext)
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
                    AppLog.error("Allarme dati mancanti: l'app era a \(known) elementi, ora è vuota (backup trovato: \(found == nil ? "no" : "sì"))")
                    withAnimation(Motion.spring) { wipeAlarm = WipeAlarm(knownCount: known, found: found) }
                }
            }
        }
    }

    private func restore(_ data: Data, count: Int) {
        if BackupService.restore(data, into: modelContext) {
            AppLog.info("Ripristino da backup riuscito (\(count) elementi)")
            Haptics.success()
            knownCount = count
            withAnimation(Motion.spring) { wipeAlarm = nil }
        } else {
            AppLog.error("Ripristino da backup NON riuscito")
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
}
