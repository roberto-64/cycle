import SwiftUI
import SwiftData

@main
struct CycleApp: App {
    /// The database lives in Cycle's own private folder under its own name. Never use the default
    /// `.modelContainer(for:)`: under Signulous every sideloaded app gets the same shared App Group,
    /// SwiftData's default store ("default.store") goes there, and two apps then overwrite each other's
    /// database (this wiped Scoot's data on 11 Nov 2026).
    private let container: ModelContainer = {
        let schema = Schema([Subscription.self, Payment.self, Category.self])
        try? FileManager.default.createDirectory(at: StoreInfo.folder, withIntermediateDirectories: true)
        // Safety stop: never run with a database in a folder shared between apps.
        if StoreInfo.isShared(StoreInfo.url) {
            fatalError("Il database sarebbe in una cartella condivisa tra le app: \(StoreInfo.url.path)")
        }
        let config = ModelConfiguration("Cycle", schema: schema, url: StoreInfo.url)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Impossibile creare il database: \(error)")
        }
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
            HomeView()
                .environment(\.appAccent, Accents.preset(accentID))
                .tint(Accents.preset(accentID).color)
                .preferredColorScheme(scheme)
        }
        .modelContainer(container)
    }
}
