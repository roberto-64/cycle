import Foundation
import SwiftData

// MARK: - Billing cycle

/// The unit of a billing cycle. A subscription renews every `cycleEvery` units:
/// monthly = every 1 month, yearly = every 1 year, custom = anything else.
enum CycleUnit: String, Codable, CaseIterable {
    case day
    case week
    case month
    case year

    var calendarComponent: Calendar.Component {
        switch self {
        case .day: return .day
        case .week: return .weekOfYear
        case .month: return .month
        case .year: return .year
        }
    }

    /// How many months one unit is worth (used for the monthly equivalent).
    var monthsPerUnit: Double {
        switch self {
        case .day: return 12.0 / 365.0
        case .week: return 12.0 / 52.0
        case .month: return 1
        case .year: return 12
        }
    }
}

// MARK: - Category

@Model
final class Category {
    var name: String = ""
    /// SF Symbol name.
    var symbol: String = "ellipsis"
    var sortOrder: Int = 0
    /// The fallback category ("Altro"): it cannot be deleted, and receives subscriptions
    /// whose own category was deleted.
    var isFallback: Bool = false
    /// Position in `CategoryPalette` (the colour of this category). -1 = not chosen yet:
    /// `CategoryStore.seedIfNeeded` gives it one.
    var colorIndex: Int = -1

    @Relationship(deleteRule: .nullify, inverse: \Subscription.category)
    var subscriptions: [Subscription] = []

    init(name: String, symbol: String, sortOrder: Int, isFallback: Bool = false, colorIndex: Int = -1) {
        self.name = name
        self.symbol = symbol
        self.sortOrder = sortOrder
        self.isFallback = isFallback
        self.colorIndex = colorIndex
    }
}

// MARK: - Subscription

@Model
final class Subscription {
    var name: String = ""
    /// Amount in euro cents (euros are the only currency).
    var amountCents: Int = 0
    var cycleEvery: Int = 1
    var cycleUnit: CycleUnit = CycleUnit.month
    /// Date of the first charge. Later renewals are counted from it.
    var firstPaymentDate: Date = Date.now
    /// No longer shown or asked for (build 21: it is not tracked). Kept so older data and backups still load.
    var paymentMethod: String = ""
    var reminderEnabled: Bool = true
    var reminderDaysBefore: Int = 1
    var notes: String = ""
    var isPaused: Bool = false
    var isTrial: Bool = false
    var trialEndDate: Date?
    var createdAt: Date = Date.now
    /// When the subscription was interrupted (cancelled), or nil while it is running. An interrupted subscription
    /// leaves Home, Calendario and the totals, but its past payments stay in the statistics.
    var endedAt: Date?
    /// Set when it is paid only a fixed number of times ("Quanto dura? › Per un periodo"): how many payments, the
    /// first one included. nil = it renews for ever. After the last paid period it moves to Interrotti by itself
    /// ("Terminato il …"), and it never counts in the "al mese" / "all'anno" totals.
    var paymentLimit: Int?
    /// While paused (`isPaused`): the day it resumes by itself, or nil = until "Riprendi" is tapped (build 21).
    var pauseUntil: Date?
    /// The day it was last restarted (Riprendi, Riattiva, or a pause that ended by itself). Waiting payments from
    /// before that day are left alone, although the renewal calendar now starts on that day (build 21).
    var restartedAt: Date?
    /// Free trial, "Alla fine della prova": true = it simply ends with the trial (renewal turned off), moving to
    /// Interrotti as "Prova finita"; false = it becomes a subscription. New trials start as true (build 21);
    /// older ones were made before the choice existed and keep false.
    var trialEndsAtEnd: Bool = false

    var category: Category?

    @Relationship(deleteRule: .cascade, inverse: \Payment.subscription)
    var payments: [Payment] = []

    init(name: String,
         amountCents: Int,
         cycleEvery: Int = 1,
         cycleUnit: CycleUnit = .month,
         firstPaymentDate: Date = Date.now,
         category: Category? = nil) {
        self.name = name
        self.amountCents = amountCents
        self.cycleEvery = max(1, cycleEvery)
        self.cycleUnit = cycleUnit
        self.firstPaymentDate = firstPaymentDate
        self.category = category
    }

    // MARK: Derived values

    /// A free trial that simply ends with the trial (see `trialEndsAtEnd`).
    var trialJustEnds: Bool { isTrial && trialEndsAtEnd && trialEndDate != nil }

    /// True when it has a known end: a fixed number of payments (see `paymentLimit`) or a trial that just ends.
    /// Such a subscription is never an ongoing cost.
    var hasPlannedEnd: Bool { paymentLimit != nil || trialJustEnds }

    /// False for renewal number `n` (0 = the first payment) once the fixed number of payments is used up.
    func isWithinLimit(_ n: Int) -> Bool {
        guard let limit = paymentLimit else { return true }
        return n < max(1, limit)
    }

    /// With a fixed number of payments: the last day the last payment covers (the day before the renewal that
    /// will not happen). For 1 monthly payment on 14 Dec: 13 Jan.
    /// A trial that just ends: the trial's last day.
    var plannedEndDay: Date? {
        let calendar = Calendar.current
        var ends: [Date] = []
        if let limit = paymentLimit {
            let next = calendar.startOfDay(for: renewalDate(max(1, limit), calendar: calendar))
            ends.append(calendar.date(byAdding: .day, value: -1, to: next) ?? next)
        }
        if trialJustEnds, let end = trialEndDate {
            ends.append(calendar.startOfDay(for: end))
        }
        return ends.min()
    }

    /// True for a day after its planned end (see `plannedEndDay`): nothing is charged then.
    func isAfterEnd(_ date: Date, calendar: Calendar = .current) -> Bool {
        guard let end = plannedEndDay else { return false }
        return calendar.startOfDay(for: date) > end
    }

    /// True once its trial has ended and it simply stopped ("Prova finita il …" in Interrotti).
    var isTrialFinished: Bool { trialJustEnds && isFinished && endedAt == nil }

    /// Starts it again on `day` (Riprendi, Riattiva, or a pause that reached its date): that day is a payment and the
    /// renewals count from it ("resume on 14 Feb: 14 Feb, 14 Mar…"). Past payments stay as they are (build 21).
    func restart(on day: Date, calendar: Calendar = .current) {
        let start = calendar.startOfDay(for: day)
        firstPaymentDate = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: start) ?? start
        createdAt = start
        restartedAt = start
        isPaused = false
        pauseUntil = nil
        endedAt = nil
        paymentLimit = nil
        // A trial that is over and is brought back is now a normal subscription.
        if let end = trialEndDate, calendar.startOfDay(for: end) < start {
            isTrial = false
            trialEndDate = nil
            trialEndsAtEnd = false
        }
    }

    /// True from the day after `plannedEndDay`.
    var isFinished: Bool {
        guard let end = plannedEndDay else { return false }
        return Calendar.current.startOfDay(for: Date.now) > end
    }

    /// True once it has been interrupted by hand (see `endedAt`) or its fixed number of payments has run out.
    var isInterrupted: Bool { endedAt != nil || isFinished }

    /// Counts in the lists, calendar and new payments: neither paused nor interrupted nor finished.
    var isActive: Bool { !isPaused && !isInterrupted }

    /// The day it stopped: when it was interrupted by hand, or the end of its last paid period.
    var stoppedDay: Date? {
        endedAt ?? (isFinished ? plannedEndDay : nil)
    }

    /// What this subscription costs per month, in cents (may have decimals).
    var monthlyCents: Double {
        Double(amountCents) / (Double(max(1, cycleEvery)) * cycleUnit.monthsPerUnit)
    }

    /// What it costs per year, in cents.
    var yearlyCents: Double {
        monthlyCents * 12
    }

    /// The date of the n-th charge (n = 0 is the first). Counted from the first date,
    /// so a charge on the 31st does not drift to the 28th for good.
    func renewalDate(_ n: Int, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: cycleUnit.calendarComponent,
                      value: max(1, cycleEvery) * n,
                      to: firstPaymentDate) ?? firstPaymentDate
    }

    /// The next charge on or after `today`.
    func nextRenewal(from today: Date = Date.now, calendar: Calendar = .current) -> Date {
        let start = calendar.startOfDay(for: today)
        var n = 0
        var date = firstPaymentDate
        while date < start && n < 5000 {
            n += 1
            date = renewalDate(n, calendar: calendar)
        }
        return date
    }

    /// Whole days from `today` until the next charge.
    func daysUntilRenewal(from today: Date = Date.now, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: today)
        let next = calendar.startOfDay(for: nextRenewal(from: today, calendar: calendar))
        return calendar.dateComponents([.day], from: start, to: next).day ?? 0
    }
}

// MARK: - Payment

/// One charge of a subscription. The user confirms each one by hand:
/// it starts as "to confirm" and becomes "paid" when they tap it.
@Model
final class Payment {
    var dueDate: Date = Date.now
    var amountCents: Int = 0
    var isPaid: Bool = false
    var paidDate: Date?

    var subscription: Subscription?

    init(dueDate: Date, amountCents: Int, isPaid: Bool = false, paidDate: Date? = nil) {
        self.dueDate = dueDate
        self.amountCents = amountCents
        self.isPaid = isPaid
        self.paidDate = paidDate
    }
}
