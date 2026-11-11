import SwiftUI

/// Skeleton of the Home screen: header, the four totals, and the empty state.
/// Real data, search, the list and the tab bar come in later steps.
struct HomeView: View {
    @State private var showSettings = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    totals
                    emptyState
                }
                .padding(.horizontal, Space.s2)
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: Space.s0) {
                Text("CYCLE")
                    .font(AppFont.sans(11, .semibold))
                    .tracking(1)
                    .foregroundStyle(Theme.mut)
                Text("Ciao")
                    .font(AppFont.serif(28))
                    .foregroundStyle(Theme.ink)
            }
            Spacer()
            Button {
                Haptics.selection()
                showSettings = true
            } label: {
                Image(systemName: "person")
                    .font(AppFont.sans(17))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 40, height: 40)
                    .background(Theme.tag, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Impostazioni")
        }
        .padding(.top, Space.s2)
        .padding(.bottom, Space.s3)
    }

    // MARK: Totals (2 x 2, flat, separated by thin lines only)

    private var totals: some View {
        VStack(spacing: 0) {
            Hairline()
            HStack(spacing: 0) {
                tile(icon: "calendar", label: "Totale mensile", value: "€ 0,00")
                    .padding(.trailing, Space.s2)
                Rectangle().fill(Theme.line).frame(width: 1)
                tile(icon: "chart.xyaxis.line", label: "Totale annuo", value: "€ 0,00")
                    .padding(.leading, Space.s2)
            }
            Hairline()
            HStack(spacing: 0) {
                tile(icon: "square.stack", label: "Abbonamenti", value: "0")
                    .padding(.trailing, Space.s2)
                Rectangle().fill(Theme.line).frame(width: 1)
                tile(icon: "clock", label: "Rinnovi in arrivo", value: "0")
                    .padding(.leading, Space.s2)
            }
            Hairline()
        }
    }

    private func tile(icon: String, label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            HStack(spacing: Space.s1) {
                Image(systemName: icon)
                    .font(AppFont.sans(13))
                Text(LocalizedStringKey(label))
                    .font(AppFont.sans(13))
            }
            .foregroundStyle(Theme.mut)
            Text(value)
                .font(AppFont.serif(22))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.vertical, Space.s2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Empty state

    private var emptyState: some View {
        VStack(spacing: Space.s2) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 44, weight: .regular))
                .foregroundStyle(Theme.mut)
            Text("Nessun abbonamento")
                .font(AppFont.serif(22))
                .foregroundStyle(Theme.ink)
            Text("Aggiungi il primo per vedere quanto spendi.")
                .font(AppFont.sans(15))
                .foregroundStyle(Theme.mut)
                .multilineTextAlignment(.center)
            Button("Aggiungi abbonamento") {
                Haptics.light()
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, Space.s1)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Space.s7)
    }
}
