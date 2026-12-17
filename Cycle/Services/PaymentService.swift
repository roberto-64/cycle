import Foundation
import SwiftData

/// Keeps the list of payments up to date.
///
/// Every time a subscription renews, a `Payment` is created for that day as "da confermare" (not paid yet);
/// the person confirms it in Pagamenti when the money has really gone. Nothing is ever marked paid by itself.
///
/// Rules (all decided on 12 Nov 2026):
/// - Charges are only created from the day the subscription was added to the app (`createdAt`) onwards, so a
///   Netflix that started in 2019 does not suddenly show years of unconfirmed payments.
/// - Only dates up to and including today (a charge in the future is not "to confirm" yet).
/// - Paused subscriptions and charges inside a free trial create nothing; a pause with a date ends by itself on that
///   day, and the subscription restarts from it (`Subscription.restart`). An interrupted subscription creates
///   nothing after the day it was interrupted (a payment that is already there stays, so it can still be confirmed).
/// - Running it twice changes nothing (one payment per subscription per day).
/// - A payment that is still unpaid follows its subscription: if the date or cycle is edited so that the day is
///   no longer a renewal, it is removed. If the price changes, only a waiting payment dated TODAY takes the new price
///   (decided 19 Nov 2026: earlier ones were charged at the old price). Paid ones are never touched.
enum PaymentService {
    /// The calendar day a payment belongs to. Payments are saved at midnight of their day in the time zone the phone
    /// was in when they were created. Read in another time zone that midnight can land late on the evening before
    /// (or early in the morning), so the day is taken from the NEAREST midnight: travelling, up to 11 hours either
    /// way, never makes a payment look like it belongs to a different day (which used to create a duplicate).
    static func day(of payment: Payment, calendar: Calendar = .current) -> Date {
        calendar.startOfDay(for: payment.dueDate.addingTimeInterval(12 * 3600))
    }

    static func sync(_ context: ModelContext) {
        guard let subscriptions = try? context.fetch(FetchDescriptor<Subscription>()) else { return }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date.now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        var created = 0
        var removed = 0
        var repriced = 0
        var resumed = 0

        for sub in subscriptions {
            // A pause with a date resumes by itself on that day (build 21).
            if sub.isPaused, let until = sub.pauseUntil, calendar.startOfDay(for: until) <= today {
                sub.restart(on: until, calendar: calendar)
                resumed += 1
            }
            let addedDay = calendar.startOfDay(for: sub.createdAt)
            var trialEndDay: Date?
            if sub.isTrial, let end = sub.trialEndDate {
                trialEndDay = calendar.startOfDay(for: end)
            }

            // Every renewal day from the first payment up to today (or up to the day it was interrupted, or the end
            // of its last paid period / of a trial that just ends).
            let lastDay = [sub.endedAt.map { calendar.startOfDay(for: $0) }, sub.plannedEndDay].compactMap { $0 }.min()
            let restartDay = sub.restartedAt.map { calendar.startOfDay(for: $0) }
            var scheduleDays = Set<Date>()
            var n = 0
            var date = sub.firstPaymentDate
            while date < tomorrow && n < 5000 && sub.isWithinLimit(n) {
                if let lastDay, calendar.startOfDay(for: date) > lastDay { break }
                scheduleDays.insert(calendar.startOfDay(for: date))
                n += 1
                date = sub.renewalDate(n, calendar: calendar)
            }

            var haveDays = Set<Date>()
            for payment in sub.payments {
                haveDays.insert(day(of: payment, calendar: calendar))
            }

            // Unpaid payments follow the subscription.
            for payment in sub.payments where !payment.isPaid {
                // Waiting payments from before a restart belong to the old calendar: they stay as they are.
                if let restartDay, day(of: payment, calendar: calendar) < restartDay { continue }
                if !scheduleDays.contains(day(of: payment, calendar: calendar)) {
                    context.delete(payment)
                    removed += 1
                } else if payment.amountCents != sub.amountCents,
                          day(of: payment, calendar: calendar) == today {
                    // Only today's payment follows a new price (most likely a typo being fixed). Waiting payments
                    // from earlier days were charged at the old price, so they keep it.
                    payment.amountCents = sub.amountCents
                    repriced += 1
                }
            }

            guard !sub.isPaused else { continue }
            for day in scheduleDays.sorted() where day >= addedDay && !haveDays.contains(day) {
                if let end = trialEndDay, day <= end { continue }
                let payment = Payment(dueDate: day, amountCents: sub.amountCents)
                context.insert(payment)
                payment.subscription = sub
                created += 1
            }
        }

        if created + removed + repriced + resumed > 0 {
            try? context.save()
            AppLog.info("Pagamenti aggiornati: \(created) nuovi, \(removed) tolti, \(repriced) con importo cambiato")
        }
    }
}
