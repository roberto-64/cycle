import Foundation
import Darwin
import MetricKit

/// Notices crashes and keeps what is needed to understand them. Everything stays on the phone.
///
/// Three layers, because no single one catches everything:
/// 1. A "running" flag: created at launch, removed when the app goes to the background. If it is still there
///    at the next launch, the app ended unexpectedly (crash, or killed while in front).
/// 2. Handlers for uncaught exceptions and for crash signals: write a short report (reason + stack) to a file
///    the moment it happens.
/// 3. MetricKit: iOS itself hands the app proper crash diagnostics (with full call stacks) at a later launch.
///
/// `start()` must run first thing when the app launches (see `CycleApp`).
enum CrashWatch {
    private static var flagURL: URL { AppLog.folder.appendingPathComponent("running.flag") }
    static var crashFileURL: URL { AppLog.folder.appendingPathComponent("last-crash.txt") }

    /// UserDefaults key: when the previous run ended unexpectedly (seconds since 1970), 0 = never seen.
    static let unexpectedExitKey = "lastUnexpectedExit"

    private static let metricSubscriber = MetricSubscriber()

    static func start() {
        // 1. Did the last run end badly?
        if FileManager.default.fileExists(atPath: flagURL.path) {
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: unexpectedExitKey)
            AppLog.error("La volta scorsa l'app si è chiusa in modo inatteso (possibile crash)")
        }
        markRunning()
        AppLog.info("Avvio: versione \(StoreInfo.versionText), database \(StoreInfo.isShared(StoreInfo.url) ? "CONDIVISO" : "privato")")

        // 2. Handlers.
        NSSetUncaughtExceptionHandler { exception in
            CrashWatch.writeException(exception)
        }
        crashPath = strdup(crashFileURL.path)
        crashPrefix = strdup("Crash (segnale ")
        for sig in [SIGABRT, SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGTRAP] {
            signal(sig, crashSignalHandler)
        }

        // 3. MetricKit.
        MXMetricManager.shared.add(metricSubscriber)
    }

    /// Called when the app comes to the front.
    static func markRunning() {
        FileManager.default.createFile(atPath: flagURL.path, contents: Data())
    }

    /// Called when the app goes to the background: from here on, ending is normal.
    static func markCleanExit() {
        try? FileManager.default.removeItem(at: flagURL)
    }

    fileprivate static func writeException(_ exception: NSException) {
        var text = "Crash (eccezione non gestita)\n"
        text += "Data: \(Date().formatted(.iso8601))\n"
        text += "Versione: \(StoreInfo.versionText)\n"
        text += "Nome: \(exception.name.rawValue)\n"
        text += "Motivo: \(exception.reason ?? "-")\n\n"
        text += exception.callStackSymbols.joined(separator: "\n")
        try? text.write(to: crashFileURL, atomically: true, encoding: .utf8)
        AppLog.error("Eccezione non gestita: \(exception.name.rawValue)")
    }
}

// MARK: - Crash signals
//
// A signal handler may only do a few very simple things (no Swift strings, no allocation), so the path and the
// first words are prepared in advance as plain C strings, and the report is just those words, the signal
// number and the stack, written straight to the file.

private var crashPath: UnsafeMutablePointer<CChar>?
private var crashPrefix: UnsafeMutablePointer<CChar>?

private func crashSignalHandler(_ sig: Int32) {
    if let path = crashPath {
        let fd = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0o644)
        if fd >= 0 {
            if let prefix = crashPrefix {
                _ = write(fd, prefix, strlen(prefix))
            }
            var tail: (UInt8, UInt8, UInt8, UInt8) = (UInt8(48 + (sig / 10) % 10), UInt8(48 + sig % 10), 41, 10)   // "NN)\n"
            withUnsafeBytes(of: &tail) { buffer in
                _ = write(fd, buffer.baseAddress, 4)
            }
            withUnsafeTemporaryAllocation(of: UnsafeMutableRawPointer?.self, capacity: 64) { frames in
                let count = backtrace(frames.baseAddress, 64)
                backtrace_symbols_fd(frames.baseAddress, count, fd)
            }
            close(fd)
        }
    }
    // Hand the signal back to the system so iOS still records the crash as usual.
    signal(sig, SIG_DFL)
    raise(sig)
}

// MARK: - MetricKit

/// iOS delivers crash and hang diagnostics here, usually the next day or at the next launch.
private final class MetricSubscriber: NSObject, MXMetricManagerSubscriber {
    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for payload in payloads {
            let stamp = Date().formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false))
                .replacingOccurrences(of: ":", with: "-")
            let url = AppLog.folder.appendingPathComponent("metrickit-\(stamp).json")
            try? payload.jsonRepresentation().write(to: url, options: .atomic)
            let crashes = payload.crashDiagnostics?.count ?? 0
            let hangs = payload.hangDiagnostics?.count ?? 0
            AppLog.info("MetricKit: diagnostica ricevuta (\(crashes) crash, \(hangs) blocchi)")
        }
    }

    func didReceive(_ payloads: [MXMetricPayload]) {
        // Usage numbers are not needed.
    }
}
