import Foundation
import UserNotifications

/// Local notifications. For now only the "save a copy of your data" reminder;
/// the renewal reminders of the subscriptions will be added here later.
enum Notifier {
    static let prefix = "cy."
    static let backupID = prefix + "backup"

    static func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    /// Re-plans the backup reminder from the saved settings. Called whenever the app opens and after an export.
    /// "Mai" (0 days) or an empty app means no reminder. If the copy is already overdue, the reminder
    /// goes to the next 9:00, so it comes once instead of never.
    static func rescheduleBackupReminder(hasData: Bool) {
        let d = UserDefaults.standard
        let days = d.object(forKey: "backupReminderDays") as? Int ?? 30
        guard hasData, days > 0 else {
            cancelBackupReminder()
            return
        }
        // The system asks for permission only once; do it the first time a reminder is actually wanted.
        if !d.bool(forKey: "askedNotifications") {
            d.set(true, forKey: "askedNotifications")
            requestAuthorization()
        }
        // Count from the last export; before the first one, from the first time the app saw data.
        let last = d.double(forKey: "lastBackup")
        if last == 0, d.double(forKey: "dataSince") == 0 {
            d.set(Date().timeIntervalSince1970, forKey: "dataSince")
        }
        let base = Date(timeIntervalSince1970: last > 0 ? last : d.double(forKey: "dataSince"))
        let cal = Calendar.current
        let dueDay = cal.date(byAdding: .day, value: days, to: base) ?? base
        var fire = cal.date(bySettingHour: 9, minute: 0, second: 0, of: dueDay) ?? dueDay
        if fire <= Date() {
            // Overdue: next 9:00 (today if it is still ahead, otherwise tomorrow).
            let today = cal.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()
            fire = today > Date() ? today : (cal.date(byAdding: .day, value: 1, to: today) ?? today)
        }
        schedule(at: fire)
    }

    static func cancelBackupReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [backupID])
    }

    private static func schedule(at fire: Date) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [backupID])
        let content = UNMutableNotificationContent()
        content.title = "Backup dei dati"
        content.body = "È ora di salvare una copia dei tuoi abbonamenti fuori dall’iPhone."
        content.sound = .default
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        center.add(UNNotificationRequest(identifier: backupID, content: content, trigger: trigger))
    }
}
