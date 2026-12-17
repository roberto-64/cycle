import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case home, calendar, stats, payments

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .calendar: return "Calendario"
        case .stats: return "Statistiche"
        case .payments: return "Pagamenti"
        }
    }

    /// One icon per meaning (DESIGN.md).
    var symbol: String {
        switch self {
        case .home: return "house"
        case .calendar: return "calendar"
        case .stats: return "chart.xyaxis.line"
        case .payments: return "creditcard"
        }
    }
}

/// Bottom bar: Home, Calendario, the big round +, Statistiche, Pagamenti.
/// Thin line on top, `bg` fill, flat. The active tab is accent, the others `mut`.
struct CycleTabBar: View {
    /// The bar's height above the home indicator.
    static let height: CGFloat = 64

    @Binding var selection: AppTab
    /// A small number on a tab (Pagamenti: how many payments wait for confirmation).
    var badges: [AppTab: Int] = [:]
    let onAdd: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            tabButton(.home)
            tabButton(.calendar)
            TabPlusButton(action: onAdd)
                .frame(maxWidth: .infinity)
            tabButton(.stats)
            tabButton(.payments)
        }
        .padding(.horizontal, Space.s1)
        .frame(height: CycleTabBar.height)
        .frame(maxWidth: .infinity)
        .background(Theme.bg.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Hairline()
        }
    }

    private func tabButton(_ item: AppTab) -> some View {
        TabBarItem(tab: item, isSelected: selection == item, badge: badges[item] ?? 0) {
            guard selection != item else { return }
            Haptics.selection()
            selection = item
        }
        .frame(maxWidth: .infinity)
    }
}

/// One tab: icon (24) over a label (11). The chosen one turns accent, fills in, hops and bounces.
struct TabBarItem: View {
    let tab: AppTab
    let isSelected: Bool
    var badge: Int = 0
    let action: () -> Void
    @Environment(\.appAccent) private var accent

    var body: some View {
        Button(action: action) {
            VStack(spacing: Space.s0) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 22, weight: .regular))
                    .symbolVariant(isSelected ? .fill : .none)
                    .symbolEffect(.bounce, value: isSelected)
                    .frame(width: 28, height: 28)
                    .overlay(alignment: .topTrailing) {
                        if badge > 0 {
                            Text(badge > 99 ? "99+" : "\(badge)")
                                .font(AppFont.sans(11, .semibold))
                                .foregroundStyle(Theme.btnFg)
                                .padding(.horizontal, 5)
                                .frame(minWidth: 18, minHeight: 18)
                                .background(accent.color, in: Capsule())
                                .offset(x: 10, y: -5)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .animation(Motion.bounce, value: badge)
                    .scaleEffect(isSelected ? 1.12 : 1)
                    .offset(y: isSelected ? -2 : 0)
                Text(tab.title)
                    .font(AppFont.sans(11, isSelected ? .semibold : .regular))
            }
            .foregroundStyle(isSelected ? accent.color : Theme.mut)
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(Rectangle())
            .animation(Motion.bounce, value: isSelected)
        }
        .buttonStyle(PressStyle(scale: 0.9))
        .accessibilityLabel(badge > 0 ? "\(tab.title), \(badge) da confermare" : tab.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// The big round + in the middle. Bouncy: it arrives with a pop, hops by itself every few seconds to say
/// "tap me", squashes and turns when pressed, then wobbles back.
struct TabPlusButton: View {
    let action: () -> Void
    @Environment(\.appAccent) private var accent
    @State private var hop = false
    /// Starts at half size and springs up the moment the bar appears (always visible, no waiting).
    @State private var arrived = false

    var body: some View {
        Button {
            Haptics.light()
            action()
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Theme.btnFg)
                .frame(width: 56, height: 56)
                .background(accent.color, in: Circle())
        }
        .buttonStyle(PlusPressStyle())
        .offset(y: hop ? -10 : 0)
        .scaleEffect(hop ? 1.1 : 1)
        .scaleEffect(arrived ? 1 : 0.5)
        .onAppear {
            withAnimation(Motion.bounce) { arrived = true }
        }
        .task { await hopForever() }
        .accessibilityLabel("Nuovo abbonamento")
    }

    /// Waits, hops once with a bounce, repeats. Stops by itself when the bar leaves the screen.
    @MainActor
    private func hopForever() async {
        guard !Motion.reduced else { return }
        try? await Task.sleep(nanoseconds: 5_000_000_000)
        while !Task.isCancelled {
            withAnimation(Motion.press) { hop = true }
            try? await Task.sleep(nanoseconds: 220_000_000)
            withAnimation(Motion.press) { hop = false }
            try? await Task.sleep(nanoseconds: 6_000_000_000)
        }
    }
}

extension View {
    /// Leaves room at the bottom of a scrolling screen for the tab bar that floats over it (see `RootView`), so the
    /// last row can scroll clear of the bar, with the screen's own bottom padding as a cushion below it.
    func tabBarSpace() -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear.frame(height: CycleTabBar.height)
        }
    }
}
