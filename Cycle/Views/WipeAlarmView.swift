import SwiftUI

/// What the missing-data alarm knows: how much data there was, and the newest automatic backup if found.
struct WipeAlarm: Identifiable {
    let id = UUID()
    let knownCount: Int
    let found: AutoBackup.Found?
}

/// Full-screen, flat notice shown when Cycle opens empty but had data the last time it was used.
/// Offers the newest automatic backup in one tap, or any backup file.
struct WipeAlarmView: View {
    let alarm: WipeAlarm
    let onRestore: (AutoBackup.Found) -> Void
    let onPickFile: () -> Void
    let onLater: () -> Void
    @Environment(\.appAccent) private var accent

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: Space.s4)
                Image(systemName: "exclamationmark.circle")
                    .font(.system(size: 44, weight: .regular))
                    .foregroundStyle(accent.color)
                Text("I tuoi dati sembrano spariti")
                    .serif(28)
                    .foregroundStyle(Theme.ink)
                    .padding(.top, Space.s2)
                Text("L’ultima volta Cycle aveva \(alarm.knownCount) elementi. Ora è vuoto.")
                    .font(AppFont.sans(15))
                    .foregroundStyle(Theme.mut)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Space.s1)

                Hairline().padding(.top, Space.s3)
                if let f = alarm.found {
                    VStack(alignment: .leading, spacing: Space.s0) {
                        Text("Backup automatico più recente")
                            .font(AppFont.sans(13))
                            .foregroundStyle(Theme.mut)
                        (Text(f.date, format: .dateTime.day().month().hour().minute())
                         + Text(verbatim: " · ")
                         + Text("\(f.count) elementi"))
                            .serif(17)
                            .foregroundStyle(Theme.ink)
                    }
                    .padding(.vertical, Space.s2)
                    Hairline()
                    Button("Ripristina questo backup") { onRestore(f) }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.top, Space.s3)
                    textButton("Scegli un altro file", color: accent.color, bold: true, action: onPickFile)
                } else {
                    Text("Nessun backup automatico trovato.")
                        .font(AppFont.sans(15))
                        .foregroundStyle(Theme.ink)
                        .padding(.vertical, Space.s2)
                    Hairline()
                    Button("Scegli un file di backup", action: onPickFile)
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.top, Space.s3)
                }
                textButton("Non ora", color: Theme.mut, bold: false, action: onLater)
                Spacer(minLength: Space.s4)
            }
            .padding(.horizontal, Space.s3)
        }
    }

    private func textButton(_ title: LocalizedStringKey, color: Color, bold: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(AppFont.sans(15, bold ? .semibold : .regular))
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .padding(.top, Space.s1)
    }
}
