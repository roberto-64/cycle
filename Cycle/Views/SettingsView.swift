import SwiftUI

/// Skeleton of Impostazioni: only Aspetto (theme + accent colour) for now,
/// so the light and dark colours can be checked on the phone.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appearance") private var appearance = "light"
    @AppStorage("accent") private var accentID = "forest"
    @AppStorage("userName") private var userName = ""

    /// Read straight from the stored choice, so the sheet updates at once.
    private var accent: AccentPreset { Accents.preset(accentID) }

    /// A sheet does not always follow the app's theme live, so it applies it itself.
    private var scheme: ColorScheme? {
        switch appearance {
        case "dark": return .dark
        case "auto": return nil
        default: return .light
        }
    }

    private struct ModeOption: Identifiable {
        let id: String
        let label: String
    }

    private let modes: [ModeOption] = [
        ModeOption(id: "auto", label: "Automatico"),
        ModeOption(id: "light", label: "Chiaro"),
        ModeOption(id: "dark", label: "Scuro")
    ]

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s3) {
                    HStack {
                        Text("Impostazioni")
                            .serif(22)
                            .foregroundStyle(Theme.ink)
                        Spacer()
                        Button("Chiudi") {
                            dismiss()
                        }
                        .font(AppFont.sans(15))
                        .foregroundStyle(Theme.ink)
                    }

                    VStack(alignment: .leading, spacing: Space.s1) {
                        Text("Nome")
                            .font(AppFont.sans(13))
                            .foregroundStyle(Theme.mut)
                        TextField("Il tuo nome", text: $userName)
                            .font(AppFont.sans(15))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, Space.s2)
                            .frame(height: 48)
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: Radius.square, style: .continuous))
                    }

                    Hairline()

                    VStack(alignment: .leading, spacing: Space.s1) {
                        Text("Tema")
                            .font(AppFont.sans(13))
                            .foregroundStyle(Theme.mut)
                        HStack(spacing: Space.s1) {
                            ForEach(modes) { mode in
                                modeChip(mode)
                            }
                        }
                    }

                    Hairline()

                    VStack(alignment: .leading, spacing: Space.s2) {
                        Text("Colore principale")
                            .font(AppFont.sans(13))
                            .foregroundStyle(Theme.mut)
                        HStack(spacing: Space.s2) {
                            ForEach(Accents.all) { preset in
                                swatch(preset)
                            }
                        }
                    }

                    Hairline()

                    infoSection
                }
                .padding(Space.s2)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .tint(accent.color)
        .preferredColorScheme(scheme)
    }

    /// Version, and where the database lives (so it can be checked on the phone).
    private var infoSection: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text("Informazioni")
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
            HStack {
                Text("Versione")
                    .font(AppFont.sans(15))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text(StoreInfo.versionText)
                    .font(AppFont.sans(15))
                    .foregroundStyle(Theme.mut)
            }
            VStack(alignment: .leading, spacing: Space.s0) {
                HStack {
                    Text("Database")
                        .font(AppFont.sans(15))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text(StoreInfo.isShared(StoreInfo.url) ? "CONDIVISO" : "Privato")
                        .font(AppFont.sans(15))
                        .foregroundStyle(Theme.mut)
                }
                Text(StoreInfo.url.path)
                    .font(AppFont.sans(11))
                    .foregroundStyle(Theme.mut)
                    .textSelection(.enabled)
            }
        }
    }

    private func modeChip(_ mode: ModeOption) -> some View {
        let selected = appearance == mode.id
        return Button {
            appearance = mode.id
            Haptics.selection()
        } label: {
            Text(LocalizedStringKey(mode.label))
                .font(AppFont.sans(15))
                .foregroundStyle(selected ? Theme.btnFg : Theme.ink)
                .padding(.horizontal, Space.s2)
                .frame(height: 40)
                .background(selected ? accent.color : Theme.tag, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func swatch(_ preset: AccentPreset) -> some View {
        let selected = accentID == preset.id
        return Button {
            accentID = preset.id
            Haptics.selection()
        } label: {
            Circle()
                .fill(preset.color)
                .frame(width: 32, height: 32)
                .overlay(
                    Circle()
                        .stroke(Theme.ink, lineWidth: 2)
                        .padding(-4)
                        .opacity(selected ? 1 : 0)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(preset.name)
    }
}
