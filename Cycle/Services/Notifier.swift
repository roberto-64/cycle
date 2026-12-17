import Foundation
import SwiftData
import UserNotifications

/// Local notifications (planned on the phone, no server): the "save a copy of your data" reminder and the
/// renewal reminders ("Netflix si rinnova domani").
enum Notifier {
    static let prefix = "cy."
    static let backupID = prefix + "backup"
    /// Every renewal reminder's identifier starts with this, so they can all be replaced at once.
    static let renewalPrefix = prefix + "r."

    // Settings (Impostazioni › Promemoria)
    static let renewalsOnKey = "renewalRemindersOn"
    static let hourKey = "renewalReminderHour"
    static let minuteKey = "renewalReminderMinute"
    /// iPhone keeps at most 64 planned notifications per app; leave room for the backup reminder.
    static let maxRenewalReminders = 60
    /// How many upcoming charges of each subscription get a reminder (re-planned every time the app opens).
    static let chargesPerSubscription = 2

    static func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    // MARK: Showing reminders while Cycle is open

    /// By default iPhone throws away a notification that arrives while its app is on screen. This delegate asks
    /// for the normal banner, sound and a place in Notification Centre instead. Set once, when the app starts.
    private final class ForegroundBanners: NSObject, UNUserNotificationCenterDelegate {
        func userNotificationCenter(_ center: UNUserNotificationCenter,
                                    willPresent notification: UNNotification,
                                    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
            completionHandler([.banner, .list, .sound])
        }
    }

    /// Kept alive here: the notification centre only holds the delegate weakly.
    private static let foregroundBanners = ForegroundBanners()

    static func installForegroundBanners() {
        UNUserNotificationCenter.current().delegate = foregroundBanners
    }

    // MARK: Test reminder (Impostazioni › Promemoria › Invia un avviso di prova)

    static let testID = prefix + "test"

    /// Sends a sample reminder in 5 seconds, worded like a real one for the subscription that renews next
    /// (or a plain sample if there are none). Asks for permission first if it was never asked.
    static func sendTest(_ context: ModelContext) {
        let subscriptions = (try? context.fetch(FetchDescriptor<Subscription>())) ?? []
        let next = subscriptions.filter { $0.isActive }.min { $0.nextCharge() < $1.nextCharge() }
        let sample: (title: String, body: String)
        if let next {
            let planned = text(for: next, daysBefore: 1, firstAfterTrial: false, fire: Date())
            sample = (planned.title, planned.body)
        } else {
            sample = ("Avviso di prova", "Così arriveranno i promemoria dei rinnovi.")
        }
        let center = UNUserNotificationCenter.current()
        UserDefaults.standard.set(true, forKey: "askedNotifications")
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else {
                AppLog.info("Avviso di prova: notifiche non permesse")
                return
            }
            let content = UNMutableNotificationContent()
            content.title = sample.title
            content.body = sample.body
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
            center.removePendingNotificationRequests(withIdentifiers: [testID])
            center.add(UNNotificationRequest(identifier: testID, content: content, trigger: trigger))
            AppLog.info("Avviso di prova pianificato tra 5 secondi")
        }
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

    // MARK: Renewal reminders

    /// Re-plans every renewal reminder from the saved subscriptions. Called when the app opens, whenever a
    /// subscription changes (added, edited, interrupted, reactivated, deleted, restored) and when the settings change.
    static func rescheduleRenewals(_ context: ModelContext) {
        let subscriptions = (try? context.fetch(FetchDescriptor<Subscription>())) ?? []
        rescheduleRenewals(subscriptions)
    }

    /// One planned reminder, worked out on the main thread (the subscriptions are not read anywhere else).
    private struct Planned {
        let fire: Date
        let title: String
        let body: String
    }

    static func rescheduleRenewals(_ subscriptions: [Subscription], now: Date = Date()) {
        let d = UserDefaults.standard
        let on = d.object(forKey: renewalsOnKey) as? Bool ?? true
        let hour = d.object(forKey: hourKey) as? Int ?? 9
        let minute = d.object(forKey: minuteKey) as? Int ?? 0

        var planned: [Planned] = []
        if on {
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: now)
            // Interrupted and paused ones never renew; each subscription has its own switch and "days before".
            for sub in subscriptions where sub.isActive && sub.reminderEnabled {
                let daysBefore = max(0, sub.reminderDaysBefore)
                var found = 0
                var n = 0
                var previousWasTrial = false
                // A trial that just ends: one reminder before its last day ("La prova di … finisce domani").
                if sub.trialJustEnds, let end = sub.trialEndDate {
                    let endDay = calendar.startOfDay(for: end)
                    if let reminderDay = calendar.date(byAdding: .day, value: -daysBefore, to: endDay),
                       let fire = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: reminderDay),
                       fire > now {
                        planned.append(trialEndText(for: sub, daysBefore: daysBefore, fire: fire))
                    }
                }
                while found < chargesPerSubscription && n < 5000 && sub.isWithinLimit(n) {
                    let date = sub.renewalDate(n, calendar: calendar)
                    if sub.isAfterEnd(date, calendar: calendar) { break }
                    n += 1
                    if sub.isInTrial(on: date, calendar: calendar) {
                        previousWasTrial = true
                        continue
                    }
                    // True only for the very first charge right after the trial.
                    let firstAfterTrial = previousWasTrial
                    previousWasTrial = false
                    let chargeDay = calendar.startOfDay(for: date)
                    guard chargeDay >= today else { continue }
                    // Already confirmed today: no "si rinnova oggi" reminder for something already paid.
                    if sub.isConfirmedToday(date, today: now, calendar: calendar) { continue }
                    found += 1
                    guard let reminderDay = calendar.date(byAdding: .day, value: -daysBefore, to: chargeDay),
                          let fire = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: reminderDay),
                          fire > now else { continue }
                    // The first charge after a free trial gets its own wording: it is the moment to cancel.
                    planned.append(text(for: sub, daysBefore: daysBefore, firstAfterTrial: firstAfterTrial, fire: fire))
                }
            }
            planned.sort { $0.fire < $1.fire }
            if planned.count > maxRenewalReminders { planned = Array(planned.prefix(maxRenewalReminders)) }
            if !planned.isEmpty { askOnce() }
        }

        let toAdd = planned
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let old = requests.map(\.identifier).filter { $0.hasPrefix(renewalPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: old)
            for (index, item) in toAdd.enumerated() {
                let content = UNMutableNotificationContent()
                content.title = item.title
                content.body = item.body
                content.sound = .default
                let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: item.fire)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                center.add(UNNotificationRequest(identifier: renewalPrefix + String(index), content: content, trigger: trigger))
            }
            AppLog.info("Promemoria rinnovi pianificati: \(toAdd.count)")
        }
    }

    /// "oggi", "domani", "tra 3 giorni".
    private static func whenText(_ daysBefore: Int) -> String {
        switch daysBefore {
        case 0: return "oggi"
        case 1: return "domani"
        default: return "tra \(daysBefore) giorni"
        }
    }

    /// A trial that just ends (renewal turned off): "La prova di Disney+ finisce domani".
    private static func trialEndText(for sub: Subscription, daysBefore: Int, fire: Date) -> Planned {
        Planned(fire: fire,
                title: "La prova di \(sub.name) finisce \(whenText(daysBefore))",
                body: "")
    }

    /// "Netflix si rinnova domani" / "€ 13,99", or for the first charge after a free trial
    /// "La prova di Disney+ sta per finire" / "Primo addebito domani: € 8,99". (The payment method was removed in
    /// build 21: it is not tracked.)
    private static func text(for sub: Subscription, daysBefore: Int, firstAfterTrial: Bool, fire: Date) -> Planned {
        let when = whenText(daysBefore)
        let amount = Money.string(Double(sub.amountCents))
        if firstAfterTrial {
            return Planned(fire: fire,
                           title: "La prova di \(sub.name) sta per finire",
                           body: "Primo addebito \(when): \(amount)")
        }
        return Planned(fire: fire,
                       title: "\(sub.name) si rinnova \(when)",
                       body: amount)
    }

    /// The system asks for permission only once; do it the first time a reminder is actually wanted.
    private static func askOnce() {
        let d = UserDefaults.standard
        if !d.bool(forKey: "askedNotifications") {
            d.set(true, forKey: "askedNotifications")
            requestAuthorization()
        }
    }

    /// Whether iPhone currently lets Cycle show notifications (false if they were turned off in iPhone Settings).
    static func checkAllowed(_ done: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            let allowed = settings.authorizationStatus == .authorized
                || settings.authorizationStatus == .provisional
                || settings.authorizationStatus == .notDetermined
            DispatchQueue.main.async { done(allowed) }
        }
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
