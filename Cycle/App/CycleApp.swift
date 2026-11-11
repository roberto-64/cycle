import SwiftUI

@main
struct CycleApp: App {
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
    }
}
