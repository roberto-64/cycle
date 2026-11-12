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
/// - Paused subscriptions and charges inside a free trial create nothing. An interrupted subscription creates
///   nothing after the day it was interrupted (a payment that is already there stays, so it can still be confirmed).
/// - Running it twice changes nothing (one payment per subscription per day).
/// - A payment that is still unpaid follows its subscription: if the date or cycle is edited so that the day is
///   no longer a renewal, it is removed, and if the price changes the amount follows. Paid ones are never touched.
enum PaymentService {
    static func sync(_ context: ModelContext) {
        guard let subscriptions = try? context.fetch(FetchDescriptor<Subscription>()) else { return }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date.now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        var created = 0
        var removed = 0
        var repriced = 0

        for sub in subscriptions {
            let addedDay = calendar.startOfDay(for: sub.createdAt)
            var trialEndDay: Date?
            if sub.isTrial, let end = sub.trialEndDate {
                trialEndDay = calendar.startOfDay(for: end)
            }

            // Every renewal day from the first payment up to today (or up to the day it was interrupted).
            let lastDay = sub.endedAt.map { calendar.startOfDay(for: $0) }
            var scheduleDays = Set<Date>()
            var n = 0
            var date = sub.firstPaymentDate
            while date < tomorrow && n < 5000 {
                if let lastDay, calendar.startOfDay(for: date) > lastDay { break }
                scheduleDays.insert(calendar.startOfDay(for: date))
                n += 1
                date = sub.renewalDate(n, calendar: calendar)
            }

            var haveDays = Set<Date>()
            for payment in sub.payments {
                haveDays.insert(calendar.startOfDay(for: payment.dueDate))
            }

            // Unpaid payments follow the subscription.
            for payment in sub.payments where !payment.isPaid {
                if !scheduleDays.contains(calendar.startOfDay(for: payment.dueDate)) {
                    context.delete(payment)
                    removed += 1
                } else if payment.amountCents != sub.amountCents {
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

        if created + removed + repriced > 0 {
            try? context.save()
            AppLog.info("Pagamenti aggiornati: \(created) nuovi, \(removed) tolti, \(repriced) con importo cambiato")
        }
    }
}
