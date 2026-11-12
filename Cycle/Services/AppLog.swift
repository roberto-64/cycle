import Foundation
import os

/// Cycle's own log: a small text file in the app's private folder (the newest ~200 KB are kept), plus the
/// system log. It stays on the phone; it only leaves through "Esporta diagnostica" in Settings, when you share it.
///
/// PRIVACY RULE: never log what you subscribe to. No names, amounts, notes or payment methods;
/// only events and counts ("backup written, 12 items").
enum AppLog {
    private static let logger = Logger(subsystem: "com.personal.cycle", category: "app")
    private static let queue = DispatchQueue(label: "com.personal.cycle.log")
    private static let maxBytes = 200_000

    /// Private folder for the log and the crash reports (inside Application Support, next to the database).
    static var folder: URL {
        let url = URL.applicationSupportDirectory.appendingPathComponent("Diagnostica", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static var logURL: URL {
        folder.appendingPathComponent("cycle-log.txt")
    }

    static func info(_ message: String) {
        logger.info("\(message, privacy: .public)")
        append("INFO", message)
    }

    static func error(_ message: String) {
        logger.error("\(message, privacy: .public)")
        append("ERRORE", message)
    }

    private static func append(_ level: String, _ message: String) {
        let url = logURL
        let line = "\(Date().formatted(.iso8601)) [\(level)] \(message)\n"
        queue.async {
            let fm = FileManager.default
            if !fm.fileExists(atPath: url.path) {
                fm.createFile(atPath: url.path, contents: nil)
            }
            guard let handle = try? FileHandle(forWritingTo: url) else { return }
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: Data(line.utf8))
            // Too big: keep only the newest half.
            if let size = try? handle.offset(), size > UInt64(maxBytes) {
                try? handle.close()
                if let data = try? Data(contentsOf: url) {
                    let tail = data.suffix(maxBytes / 2)
                    try? tail.write(to: url, options: .atomic)
                }
            }
        }
    }

    /// Waits until everything logged so far is on disk (use right before a deliberate crash).
    static func flush() {
        queue.sync {}
    }

    /// The whole log as text (for the diagnostics report).
    static func readAll() -> String {
        queue.sync {
            (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""
        }
    }
}
