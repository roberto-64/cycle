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
    @Binding var selection: AppTab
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
        .frame(height: 64)
        .frame(maxWidth: .infinity)
        .background(Theme.bg.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Hairline()
        }
    }

    private func tabButton(_ item: AppTab) -> some View {
        TabBarItem(tab: item, isSelected: selection == item) {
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
        .accessibilityLabel(tab.title)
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

/// Placeholder for the screens not built yet.
struct ComingSoonView: View {
    let tab: AppTab

    private var line: String {
        switch tab {
        case .calendar: return "Qui vedrai i rinnovi giorno per giorno."
        case .stats: return "Qui vedrai dove vanno i tuoi soldi."
        case .payments: return "Qui vedrai lo storico dei pagamenti."
        case .home: return ""
        }
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: Space.s2) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 44, weight: .regular))
                    .foregroundStyle(Theme.mut)
                Text(tab.title)
                    .serif(22)
                    .foregroundStyle(Theme.ink)
                Text(line)
                    .font(AppFont.sans(15))
                    .foregroundStyle(Theme.mut)
                    .multilineTextAlignment(.center)
                Text("Arriva presto.")
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
            }
            .padding(.horizontal, Space.s3)
        }
    }
}
