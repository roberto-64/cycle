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

    /// The database could not be opened: rename it (and its two companion files) to
    /// "Cycle-non-leggibile-<date>.store" in the same private folder, so a fresh one can start.
    /// Nothing is deleted: the old file stays there in case it is ever needed.
    static func moveAsideUnreadable(now: Date = Date()) {
        let fm = FileManager.default
        let stamp = now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false))
            .replacingOccurrences(of: ":", with: "-")
        for suffix in ["", "-wal", "-shm"] {
            let from = URL(fileURLWithPath: url.path + suffix)
            guard fm.fileExists(atPath: from.path) else { continue }
            let to = folder.appending(path: "Cycle-non-leggibile-\(stamp).store" + suffix)
            do {
                try fm.moveItem(at: from, to: to)
            } catch {
                AppLog.error("Impossibile spostare il database non leggibile: \(error)")
            }
        }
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
