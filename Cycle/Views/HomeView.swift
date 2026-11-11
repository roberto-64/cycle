import SwiftUI
import SwiftData

/// Home: header, the four totals, and the list of subscriptions (or the empty state).
/// Search, filters and the tab bar come in later steps.
struct HomeView: View {
    @Environment(\.appAccent) private var accent
    @Environment(\.modelContext) private var modelContext
    @AppStorage("userName") private var userName = ""
    @Query(sort: \Subscription.firstPaymentDate) private var subscriptions: [Subscription]

    @State private var showSettings = false
    @State private var showNew = false
    @State private var editing: Subscription?

    /// Renewals within this many days count as "in arrivo".
    private let upcomingDays = 7

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    totals
                    if subscriptions.isEmpty {
                        emptyState
                    } else {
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
        .task {
            CategoryStore.seedIfNeeded(modelContext)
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

    private var upcomingCount: Int {
        subscriptions.filter { !$0.isPaused && $0.daysUntilRenewal() <= upcomingDays }.count
    }

    /// Default order: the next renewal first.
    private var sortedSubscriptions: [Subscription] {
        subscriptions.sorted { $0.nextRenewal() < $1.nextRenewal() }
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
                    .font(AppFont.sans(17))
                    .foregroundStyle(accent.color)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Nuovo abbonamento")
            Button {
                Haptics.selection()
                showSettings = true
            } label: {
                Image(systemName: "person")
                    .font(AppFont.sans(17))
                    .foregroundStyle(accent.color)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Impostazioni")
        }
        .padding(.top, Space.s2)
    }

    // MARK: Totals (2 x 2, flat, separated by thin lines only)

    private var totals: some View {
        VStack(spacing: 0) {
            Hairline()
            HStack(spacing: 0) {
                tile(icon: "clock", label: "Rinnovi in arrivo", value: "\(upcomingCount)", highlight: true)
                    .padding(.trailing, Space.s2)
                Rectangle().fill(Theme.line).frame(width: 1)
                tile(icon: "square.stack", label: "Abbonamenti", value: "\(subscriptions.count)", highlight: false)
                    .padding(.leading, Space.s2)
            }
            Hairline()
            HStack(spacing: 0) {
                tile(icon: "calendar", label: "Totale mensile", value: Money.string(monthlyCents), highlight: false)
                    .padding(.trailing, Space.s2)
                Rectangle().fill(Theme.line).frame(width: 1)
                tile(icon: "chart.xyaxis.line", label: "Totale annuo", value: Money.string(yearlyCents), highlight: false)
                    .padding(.leading, Space.s2)
            }
            Hairline()
        }
        .padding(.top, Space.s3)
    }

    /// Label on the left, icon on the right (24 pt box), big serif number below.
    private func tile(icon: String, label: String, value: String, highlight: Bool) -> some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            HStack(alignment: .top, spacing: Space.s1) {
                Text(LocalizedStringKey(label))
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
                Spacer(minLength: 0)
                Image(systemName: icon)
                    .font(AppFont.sans(17))
                    .foregroundStyle(Theme.mut)
                    .frame(width: 24, height: 24)
            }
            Text(value)
                .serif(28)
                .monospacedDigit()
                .foregroundStyle(highlight ? accent.color : Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.vertical, Space.s2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: List

    private var list: some View {
        VStack(spacing: 0) {
            ForEach(sortedSubscriptions) { item in
                Button {
                    Haptics.selection()
                    editing = item
                } label: {
                    SubscriptionRow(subscription: item)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, Space.s3)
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
    }
}
