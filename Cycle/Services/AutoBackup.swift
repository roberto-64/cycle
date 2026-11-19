import Foundation
import SwiftData

/// Daily automatic backups into Cycle's own folder in Files. They live outside the database,
/// so a database wipe (like the one of 11 Nov 2026) leaves them intact.
/// One file per day ("cycle-auto-2026-11-12.json"); the last 30 are kept.
/// An empty app is never backed up, so a wipe can never push good backups out.
///
/// Where to find them: Files › Sul mio iPhone › Cycle › Backup automatici
/// (needs UIFileSharingEnabled in project.yml). Picking a folder elsewhere, e.g. iCloud Drive,
/// did not work on the phone (the folder was never handed over), so this is the one place.
enum AutoBackup {
    static let enabledKey = "autoBackup"
    static let lastKey = "lastAutoBackup"       // time of the last automatic backup
    static let keep = 30
    static let prefix = "cycle-auto-"

    /// A backup found in the folder, ready to restore.
    struct Found {
        let date: Date
        let count: Int
        let data: Data
    }

    // MARK: Folder

    static func folderURL() -> URL? {
        guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return nil }
        let folder = docs.appendingPathComponent("Backup automatici", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// On unless the user switched it off.
    static var isOn: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

    // MARK: Writing

    /// Writes today's backup if automatic backups are on and none was written today.
    @discardableResult
    static func runIfDue(_ context: ModelContext, now: Date = Date()) -> Bool {
        guard isOn, BackupService.entryCount(context) > 0 else { return false }
        let last = UserDefaults.standard.double(forKey: lastKey)
        if last > 0, Calendar.current.isDate(Date(timeIntervalSince1970: last), inSameDayAs: now) { return false }
        return write(context, now: now)
    }

    /// Writes (or replaces) today's backup file now.
    @discardableResult
    static func write(_ context: ModelContext, now: Date = Date()) -> Bool {
        guard BackupService.entryCount(context) > 0,
              let folder = folderURL(),
              let json = BackupService.makeJSON(context) else { return false }
        let target = folder.appendingPathComponent(prefix + now.formatted(.iso8601.year().month().day()) + ".json")
        var ok = false
        var coordError: NSError?
        NSFileCoordinator().coordinate(writingItemAt: target, options: .forReplacing, error: &coordError) { url in
            ok = (try? json.write(to: url, options: .atomic)) != nil
        }
        guard ok else {
            AppLog.error("Backup automatico NON scritto")
            return false
        }
        AppLog.info("Backup automatico scritto (\(BackupService.entryCount(context)) elementi)")
        // Not counted as "Ultimo salvataggio": that one (and the reminder) is for copies kept off the phone.
        UserDefaults.standard.set(now.timeIntervalSince1970, forKey: lastKey)
        prune(folder)
        return true
    }

    /// Saves what is in the app right now as "cycle-prima-del-ripristino-2026-11-19-15-30.json", next to the automatic
    /// backups, just before a restore replaces everything (so picking the wrong file can be undone from Files).
    /// Has its own name, so it is never pruned and never mistaken for a daily backup. Nothing is written for an empty app.
    @discardableResult
    static func writeSafetyCopy(_ context: ModelContext, now: Date = Date()) -> Bool {
        guard BackupService.entryCount(context) > 0,
              let folder = folderURL(),
              let json = BackupService.makeJSON(context) else { return false }
        let stamp = now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false))
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: "T", with: "-")
            .replacingOccurrences(of: "Z", with: "")
        let target = folder.appendingPathComponent("cycle-prima-del-ripristino-" + stamp + ".json")
        var ok = false
        var coordError: NSError?
        NSFileCoordinator().coordinate(writingItemAt: target, options: .forReplacing, error: &coordError) { url in
            ok = (try? json.write(to: url, options: .atomic)) != nil
        }
        if ok {
            AppLog.info("Copia di sicurezza prima del ripristino scritta (\(BackupService.entryCount(context)) elementi)")
        } else {
            AppLog.error("Copia di sicurezza prima del ripristino NON scritta")
        }
        return ok
    }

    /// Keeps the newest `keep` automatic backups and deletes the older ones.
    private static func prune(_ folder: URL) {
        let files = backupFiles(in: folder)
        guard files.count > keep else { return }
        for old in files.dropFirst(keep) {
            var coordError: NSError?
            NSFileCoordinator().coordinate(writingItemAt: old, options: .forDeleting, error: &coordError) { url in
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    /// Automatic backup files in the folder, newest first. Files in iCloud that are not on the phone
    /// show up as ".cycle-auto-….json.icloud"; they are mapped back to their real name
    /// (reading them downloads them).
    private static func backupFiles(in folder: URL) -> [URL] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        var real = Set<String>()
        for n in names {
            var name = n
            if name.hasPrefix("."), name.hasSuffix(".icloud") {
                name = String(name.dropFirst().dropLast(".icloud".count))
            }
            if name.hasPrefix(prefix), name.hasSuffix(".json") { real.insert(name) }
        }
        return real.sorted(by: >).map { folder.appendingPathComponent($0) }
    }

    // MARK: Reading

    /// The newest valid automatic backup that has data in it, or nil.
    /// Can take a moment (it may download from iCloud), so call it off the main thread.
    static func latest() -> Found? {
        guard let folder = folderURL() else { return nil }
        for file in backupFiles(in: folder) {
            var data: Data?
            var coordError: NSError?
            NSFileCoordinator().coordinate(readingItemAt: file, options: [], error: &coordError) { url in
                data = try? Data(contentsOf: url)
            }
            if let data, let decoded = BackupService.decode(data), BackupService.entryCount(decoded) > 0 {
                return Found(date: decoded.exportedAt, count: BackupService.entryCount(decoded), data: data)
            }
        }
        return nil
    }
}
