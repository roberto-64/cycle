import SwiftUI
import SwiftData
import UIKit

/// Skeleton of Impostazioni: only Aspetto (theme + accent colour) for now,
/// so the light and dark colours can be checked on the phone.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appearance") private var appearance = "light"
    @AppStorage("accent") private var accentID = "forest"
    @AppStorage("userName") private var userName = ""
    @Environment(\.modelContext) private var modelContext
    // Data safety (see Services/AutoBackup.swift and Services/Backup.swift)
    @AppStorage(AutoBackup.enabledKey) private var autoBackup = true
    @AppStorage(AutoBackup.lastKey) private var lastAutoBackup: Double = 0
    @AppStorage("lastBackup") private var lastBackup: Double = 0
    @AppStorage("backupReminderDays") private var reminderDays = 30
    // Renewal reminders (see Services/Notifier.swift)
    @AppStorage(Notifier.renewalsOnKey) private var renewalsOn = true
    @AppStorage(Notifier.hourKey) private var reminderHour = 9
    @AppStorage(Notifier.minuteKey) private var reminderMinute = 0
    /// False when notifications for Cycle are turned off in iPhone's own Settings.
    @State private var notificationsAllowed = true
    /// Shows "Arriva tra 5 secondi…" under the test button for a moment.
    @State private var testSent = false
    @State private var shareItem: ShareItem?
    @State private var showImport = false
    @State private var exportFailed = false
    @State private var diagShare: ShareItem?
    @AppStorage(CrashWatch.unexpectedExitKey) private var lastUnexpectedExit: Double = 0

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
                        .buttonStyle(PressStyle())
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

                    reminderSection

                    Hairline()

                    dataSection

                    Hairline()

                    infoSection
                }
                .padding(Space.s2)
                // Switching the reminders on or off opens and closes their options smoothly, sections below included.
                .animation(Motion.spring, value: renewalsOn)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .tint(accent.color)
        .preferredColorScheme(scheme)
        .backupImporter(isPresented: $showImport)
        .sheet(item: $shareItem) { item in
            ShareSheet(url: item.url) { completed in
                // Only a copy that was really saved or sent counts for the reminder.
                if completed {
                    lastBackup = Date().timeIntervalSince1970
                    Notifier.rescheduleBackupReminder(hasData: BackupService.entryCount(modelContext) > 0)
                }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(item: $diagShare) { item in
            ShareSheet(url: item.url)
                .presentationDetents([.medium, .large])
        }
        .alert("Esportazione non riuscita", isPresented: $exportFailed) {
            Button("OK", role: .cancel) {}
        }
        .onAppear { Notifier.checkAllowed { notificationsAllowed = $0 } }
        // Coming back from iPhone Settings: check again.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            Notifier.checkAllowed { notificationsAllowed = $0 }
        }
    }

    // MARK: Promemoria (renewal reminders)

    /// The reminder time as a date, for the time picker (only hour and minute are kept).
    private var reminderTime: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: reminderHour, minute: reminderMinute, second: 0, of: Date()) ?? Date()
        } set: { new in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: new)
            reminderHour = parts.hour ?? 9
            reminderMinute = parts.minute ?? 0
            Notifier.rescheduleRenewals(modelContext)
        }
    }

    /// One switch for all renewal reminders and the time they arrive. Each subscription keeps its own switch
    /// and "how many days before" in its form (Più dettagli › Promemoria).
    private var reminderSection: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text("Promemoria")
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)

            Toggle(isOn: $renewalsOn) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Avvisi di rinnovo")
                        .font(AppFont.sans(17))
                        .foregroundStyle(Theme.ink)
                    Text("Quanti giorni prima lo scegli in ogni abbonamento, in Più dettagli.")
                        .font(AppFont.sans(13))
                        .foregroundStyle(Theme.mut)
                }
            }
            .toggleStyle(BounceToggleStyle())
            .onChange(of: renewalsOn) { _, _ in
                Notifier.rescheduleRenewals(modelContext)
            }

            if renewalsOn {
                DatePicker(selection: reminderTime, displayedComponents: .hourAndMinute) {
                    Text("Ora dell’avviso")
                        .font(AppFont.sans(17))
                        .foregroundStyle(Theme.ink)
                }
                .frame(minHeight: 44)

                Hairline()
                actionRow("Invia un avviso di prova", symbol: "bell") {
                    Notifier.sendTest(modelContext)
                    withAnimation(Motion.spring) { testSent = true }
                    // Permission may have just been asked: check again shortly after.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        Notifier.checkAllowed { notificationsAllowed = $0 }
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
                        withAnimation(Motion.spring) { testSent = false }
                    }
                }
                if testSent && notificationsAllowed {
                    Text("Arriva tra 5 secondi, anche con l’app aperta.")
                        .font(AppFont.sans(13))
                        .foregroundStyle(Theme.mut)
                        .transition(.opacity)
                }

                if !notificationsAllowed {
                    VStack(alignment: .leading, spacing: Space.s1) {
                        Text("Le notifiche di Cycle sono spente nelle Impostazioni dell’iPhone, quindi gli avvisi non arrivano.")
                            .font(AppFont.sans(13))
                            .foregroundStyle(Theme.mut)
                        actionRow("Apri Impostazioni iPhone", symbol: "arrow.up.right") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Dati (backup + diagnostica)

    private var reminderOptions: [(label: String, days: Int)] {
        [("Mai", 0), ("7 giorni", 7), ("30 giorni", 30)]
    }

    /// Automatic daily backup, manual export / import, and the "save a copy" reminder.
    private var dataSection: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text("Dati")
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)

            Toggle(isOn: $autoBackup) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Backup automatico")
                        .font(AppFont.sans(17))
                        .foregroundStyle(Theme.ink)
                    Text("Ogni giorno, quando apri l’app. Tiene gli ultimi 30.")
                        .font(AppFont.sans(13))
                        .foregroundStyle(Theme.mut)
                }
            }
            .toggleStyle(BounceToggleStyle())
            .onChange(of: autoBackup) { _, on in
                if on { AutoBackup.write(modelContext) }
            }
            if autoBackup {
                VStack(alignment: .leading, spacing: Space.s0) {
                    if lastAutoBackup > 0 {
                        (Text("Ultimo automatico:") + Text(verbatim: " " + Date(timeIntervalSince1970: lastAutoBackup).formatted(.dateTime.day().month().hour().minute())))
                            .font(AppFont.sans(13))
                            .foregroundStyle(Theme.mut)
                    }
                    Text("File › Sul mio iPhone › Cycle › Backup automatici")
                        .font(AppFont.sans(13))
                        .foregroundStyle(Theme.mut)
                }
            }

            Hairline()

            actionRow("Esporta backup", symbol: "square.and.arrow.up") { exportBackup() }
            Hairline()
            actionRow("Importa backup", symbol: "square.and.arrow.down") { showImport = true }
            Hairline()
            actionRow("Esporta diagnostica", symbol: "stethoscope") { exportDiagnostics() }
            Text("Un file di testo con versione, registro ed eventuali crash. Nessun nome o importo dei tuoi abbonamenti. Lo condividi tu, a mano.")
                .font(AppFont.sans(13))
                .foregroundStyle(Theme.mut)
            if lastUnexpectedExit > 0 {
                (Text("Ultima chiusura inattesa:") + Text(verbatim: " " + Date(timeIntervalSince1970: lastUnexpectedExit).formatted(.dateTime.day().month().hour().minute())))
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
            }
            Hairline()

            if lastBackup > 0 {
                (Text("Ultimo salvataggio fuori dall’iPhone:") + Text(verbatim: " " + Date(timeIntervalSince1970: lastBackup).formatted(.dateTime.day().month().year())))
                    .font(AppFont.sans(13))
                    .foregroundStyle(Theme.mut)
            }
            Text("Ricordami di salvare una copia")
                .font(AppFont.sans(15))
                .foregroundStyle(Theme.ink)
            HStack(spacing: Space.s1) {
                ForEach(reminderOptions, id: \.days) { option in
                    ChipButton(title: option.label, selected: reminderDays == option.days) {
                        reminderDays = option.days
                        Notifier.rescheduleBackupReminder(hasData: BackupService.entryCount(modelContext) > 0)
                    }
                }
            }
        }
    }

    private func actionRow(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            HStack {
                Text(LocalizedStringKey(title))
                    .font(AppFont.sans(17))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Image(systemName: symbol)
                    .font(AppFont.sans(17))
                    .foregroundStyle(accent.color)
                    .frame(width: 24, height: 24)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(scale: 0.98))
    }

    private func exportDiagnostics() {
        if let url = DiagnosticsExport.makeFile(context: modelContext) {
            Haptics.light()
            AppLog.info("Diagnostica esportata")
            diagShare = ShareItem(url: url)
        } else {
            exportFailed = true
        }
    }

    private func exportBackup() {
        let day = Date().formatted(.iso8601.year().month().day())
        if let data = BackupService.makeJSON(modelContext),
           let url = BackupService.tempFile(named: "cycle-\(day).json", data: data) {
            Haptics.light()
            shareItem = ShareItem(url: url)
        } else {
            exportFailed = true
        }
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
        .buttonStyle(PressStyle())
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
        .buttonStyle(PressStyle(scale: 0.85))
        .accessibilityLabel(preset.name)
    }
}
