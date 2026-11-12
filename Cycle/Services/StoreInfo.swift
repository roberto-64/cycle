import Foundation

/// Where Cycle keeps its database, and a safety check on that place.
///
/// STORAGE RULE: the database is private and has its own name. Signulous gives every sideloaded app
/// the same shared App Group folder, and two apps sharing a database file wipe each other
/// (this happened on 11 Nov 2026). So the file lives in Cycle's own Application Support folder,
/// and the app refuses to start if that folder is ever a shared one.
enum StoreInfo {
    static let fileName = "Cycle.store"

    static var folder: URL {
        URL.applicationSupportDirectory
    }

    static var url: URL {
        folder.appending(path: fileName)
    }

    /// True if the path is inside a folder that several apps share.
    static func isShared(_ url: URL) -> Bool {
        url.path.contains("/Shared/AppGroup/")
    }

    /// "0.1 (3)"
    static var versionText: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }
}
