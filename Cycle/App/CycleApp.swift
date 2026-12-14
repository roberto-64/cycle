import SwiftUI
import SwiftData

@main
struct CycleApp: App {
    /// Must be the first stored property: crash watching starts before anything else can fail
    /// (stored properties are set up in the order they are written).
    private let crashWatch: Bool = {
        CrashWatch.start()
        return true
    }()

    /// The database lives in Cycle's own private folder under its own name. Never use the default
    /// `.modelContainer(for:)`: under Signulous every sideloaded app gets the same shared App Group,
    /// SwiftData's default store ("default.store") goes there, and two apps then overwrite each other's
    /// database (this wiped Scoot's data on 11 Nov 2026).
    private let container: ModelContainer = {
        let schema = Schema([Subscription.self, Payment.self, Category.self])
        try? FileManager.default.createDirectory(at: StoreInfo.folder, withIntermediateDirectories: true)
        // Safety stop: never run with a database in a folder shared between apps.
        if StoreInfo.isShared(StoreInfo.url) {
            AppLog.error("Database in cartella condivisa: stop all'avvio")
            AppLog.flush()
            fatalError("Il database sarebbe in una cartella condivisa tra le app: \(StoreInfo.url.path)")
        }
        let config = ModelConfiguration("Cycle", schema: schema, url: StoreInfo.url)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            // The database cannot be opened. Instead of stopping at every launch, keep the unreadable file (renamed,
            // never deleted) and start on a fresh one: the app then opens empty and the missing-data alarm offers
            // the newest automatic backup, one tap away.
            AppLog.error("Database non leggibile, messo da parte: \(error)")
            StoreInfo.moveAsideUnreadable()
            do {
                return try ModelContainer(for: schema, configurations: [config])
            } catch {
                AppLog.error("Impossibile creare il database: \(error)")
                AppLog.flush()
                fatalError("Impossibile creare il database: \(error)")
            }
        }
    }()

    /// Lets reminders show as a banner even while Cycle is open (iPhone hides them otherwise).
    private let notifications: Bool = {
        Notifier.installForegroundBanners()
        return true
    }()

    @AppStorage("accent") private var accentID = "forest"
    @AppStorage("appearance") private var appearance = "light"

    /// "auto" follows the iPhone; the default is light.
    private var scheme: ColorScheme? {
        switch appearance {
        case "dark": return .dark
        case "auto": return nil
        default: return .light
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.appAccent, Accents.preset(accentID))
                .tint(Accents.preset(accentID).color)
                .preferredColorScheme(scheme)
        }
        .modelContainer(container)
    }
}
