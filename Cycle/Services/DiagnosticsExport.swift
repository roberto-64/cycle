import Foundation
import SwiftData
import UIKit

/// "Esporta diagnostica": one text file with the version, the state of the storage, counts (never names or amounts),
/// the log, and any crash reports. Shared by hand, so nothing leaves the phone on its own.
enum DiagnosticsExport {
    static func makeFile(context: ModelContext) -> URL? {
        var text = "Cycle – diagnostica\n"
        text += "Creata: \(Date().formatted(.iso8601))\n\n"

        text += "== App ==\n"
        text += "Versione: \(StoreInfo.versionText)\n"
        text += "iOS: \(UIDevice.current.systemVersion)\n"
        text += "Dispositivo: \(UIDevice.current.model)\n"
        text += "Lingua: \(Locale.current.identifier)\n\n"

        text += "== Database ==\n"
        text += "Percorso: \(StoreInfo.url.path)\n"
        text += "Condiviso tra app: \(StoreInfo.isShared(StoreInfo.url) ? "SI (PROBLEMA)" : "no")\n"
        let fm = FileManager.default
        if let names = try? fm.contentsOfDirectory(atPath: StoreInfo.folder.path) {
            for name in names.sorted() where name.hasPrefix(StoreInfo.fileName) {
                let path = StoreInfo.folder.appendingPathComponent(name).path
                let attrs = try? fm.attributesOfItem(atPath: path)
                let size = (attrs?[.size] as? NSNumber)?.intValue ?? 0
                let date = (attrs?[.modificationDate] as? Date)?.formatted(.iso8601) ?? "?"
                text += "\(name): \(size) byte, modificato \(date)\n"
            }
        }
        let subs = (try? context.fetchCount(FetchDescriptor<Subscription>())) ?? -1
        let pays = (try? context.fetchCount(FetchDescriptor<Payment>())) ?? -1
        let cats = (try? context.fetchCount(FetchDescriptor<Category>())) ?? -1
        text += "Elementi: \(subs) abbonamenti, \(pays) pagamenti, \(cats) categorie\n\n"

        text += "== Backup ==\n"
        let d = UserDefaults.standard
        text += "Backup automatico: \(AutoBackup.isOn ? "acceso" : "spento")\n"
        text += "Ultimo automatico: \(stamp(d.double(forKey: AutoBackup.lastKey)))\n"
        text += "Ultimo salvataggio fuori dall'iPhone: \(stamp(d.double(forKey: "lastBackup")))\n"
        if let folder = AutoBackup.folderURL() {
            let files = (try? fm.contentsOfDirectory(atPath: folder.path)) ?? []
            text += "File di backup automatici: \(files.count)\n"
        }
        text += "Elementi noti all'ultima chiusura: \(d.integer(forKey: "knownEntryCount"))\n\n"

        text += "== Chiusure inattese ==\n"
        text += "Ultima: \(stamp(d.double(forKey: CrashWatch.unexpectedExitKey)))\n\n"

        if let crash = try? String(contentsOf: CrashWatch.crashFileURL, encoding: .utf8) {
            text += "== Ultimo crash registrato ==\n\(crash)\n\n"
        }

        let folder = AppLog.folder
        let metric = ((try? fm.contentsOfDirectory(atPath: folder.path)) ?? [])
            .filter { $0.hasPrefix("metrickit-") }
            .sorted()
        for name in metric.suffix(3) {
            if let data = try? Data(contentsOf: folder.appendingPathComponent(name)), data.count < 300_000,
               let body = String(data: data, encoding: .utf8) {
                text += "== MetricKit \(name) ==\n\(body)\n\n"
            }
        }

        text += "== Registro ==\n\(AppLog.readAll())"

        let name = "cycle-diagnostica-\(Date().formatted(.iso8601.year().month().day())).txt"
        return BackupService.tempFile(named: name, data: Data(text.utf8))
    }

    private static func stamp(_ seconds: Double) -> String {
        seconds > 0 ? Date(timeIntervalSince1970: seconds).formatted(.iso8601) : "mai"
    }
}
