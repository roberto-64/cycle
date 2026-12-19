import Foundation

// Text and small calculations used by the screens (kept apart from the stored data).

extension CycleUnit {
    /// "giorno/giorni", "settimana/settimane", "mese/mesi", "anno/anni".
    func label(count: Int) -> String {
        switch self {
        case .day: return count == 1 ? "giorno" : "giorni"
        case .week: return count == 1 ? "settimana" : "settimane"
        case .month: return count == 1 ? "mese" : "mesi"
        case .year: return count == 1 ? "anno" : "anni"
        }
    }
}

extension Subscription {
    /// "Mensile", "Annuale", "Ogni 3 mesi"...
    var cycleLabel: String {
        if cycleEvery == 1 {
            switch cycleUnit {
            case .day: return "Ogni giorno"
            case .week: return "Settimanale"
            case .month: return "Mensile"
            case .year: return "Annuale"
            }
        }
        return "Ogni \(cycleEvery) \(cycleUnit.label(count: cycleEvery))"
    }

    /// The day that places it in the Home list (build 23): its next charge, or, when no charge is coming because it
    /// ends (last payment already made, a trial that just ends), the day it ends. So "finisce il 13 gen" sorts by
    /// 13 Jan instead of falling to the bottom.
    func listDay(calendar: Calendar = .current) -> Date {
        let next = nextCharge(calendar: calendar)
        if next == .distantFuture, let end = plannedEndDay { return end }
        return next
    }

    /// "al mese", "all’anno", "ogni 3 mesi"... (next to an amount).
    var perText: String {
        if cycleEvery == 1 {
            switch cycleUnit {
            case .day: return "al giorno"
            case .week: return "a settimana"
            case .month: return "al mese"
            case .year: return "all’anno"
            }
        }
        return "ogni \(cycleEvery) \(cycleUnit.label(count: cycleEvery))"
    }

    /// "Ogni mese", "Ogni anno", "Ogni 3 mesi" (the Ciclo line on the detail page).
    var cycleText: String {
        if cycleEvery == 1 {
            switch cycleUnit {
            case .day: return "Ogni giorno"
            case .week: return "Ogni settimana"
            case .month: return "Ogni mese"
            case .year: return "Ogni anno"
            }
        }
        return "Ogni \(cycleEvery) \(cycleUnit.label(count: cycleEvery))"
    }

    /// True while a free trial is still running (it costs nothing until it ends).
    var isInTrialNow: Bool {
        guard isTrial, let end = trialEndDate else { return false }
        let calendar = Calendar.current
        return calendar.startOfDay(for: end) >= calendar.startOfDay(for: Date.now)
    }

    /// True when a charge on this day falls inside the free trial, so no money is taken
    /// (the same rule `PaymentService` uses: up to and including the trial's last day).
    func isInTrial(on date: Date, calendar: Calendar = .current) -> Bool {
        guard isTrial, let end = trialEndDate else { return false }
        return calendar.startOfDay(for: date) <= calendar.startOfDay(for: end)
    }

    /// True when today's charge has already been confirmed in Pagamenti, so it no longer counts as "coming up".
    /// (Only today can be confirmed ahead of the rest: payments exist only up to today.)
    func isConfirmedToday(_ date: Date, today: Date = Date.now, calendar: Calendar = .current) -> Bool {
        let start = calendar.startOfDay(for: today)
        guard calendar.startOfDay(for: date) == start else { return false }
        return payments.contains { $0.isPaid && PaymentService.day(of: $0, calendar: calendar) == start }
    }

    /// The next day money is actually taken: the next renewal on or after today that is not inside the free trial
    /// and not already confirmed (a subscription added and paid today next renews in a month, not "oggi").
    func nextCharge(from today: Date = Date.now, calendar: Calendar = .current) -> Date {
        let start = calendar.startOfDay(for: today)
        var n = 0
        var date = firstPaymentDate
        while (date < start
               || isInTrial(on: date, calendar: calendar)
               || isConfirmedToday(date, today: today, calendar: calendar)) && n < 5000 {
            n += 1
            date = renewalDate(n, calendar: calendar)
        }
        // Its fixed number of payments is used up, or it ends with its trial: nothing more is coming.
        if !isWithinLimit(n) || isAfterEnd(date, calendar: calendar) { return .distantFuture }
        return date
    }

    /// Whole days from today until the next real charge (see `nextCharge`).
    func daysUntilCharge(from today: Date = Date.now, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: today)
        let next = calendar.startOfDay(for: nextCharge(from: today, calendar: calendar))
        return calendar.dateComponents([.day], from: start, to: next).day ?? 0
    }

    /// How far the current period has run, from 0 to 1 (for the progress bar).
    func currentPeriodProgress(from today: Date = Date.now, calendar: Calendar = .current) -> Double {
        let start = calendar.startOfDay(for: today)
        var n = 0
        var next = firstPaymentDate
        while next < start && n < 5000 {
            n += 1
            next = renewalDate(n, calendar: calendar)
        }
        guard n > 0 else { return 0 }
        let previous = renewalDate(n - 1, calendar: calendar)
        let total = next.timeIntervalSince(previous)
        guard total > 0 else { return 0 }
        return min(1, max(0, start.timeIntervalSince(previous) / total))
    }
}

/// "finisce il 13 gen", "finisce oggi", "finisce domani" (a subscription paid only a fixed number of times).
enum EndText {
    static func string(_ end: Date, today: Date = Date.now, calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: today),
                                           to: calendar.startOfDay(for: end)).day ?? 0
        switch days {
        case 0: return "finisce oggi"
        case 1: return "finisce domani"
        default:
            let day = end.formatted(.dateTime.day().month(.abbreviated)).replacingOccurrences(of: ".", with: "")
            return "finisce il \(day)"
        }
    }
}

enum RenewalText {
    /// "Oggi", "Domani", "tra 5 giorni".
    static func string(days: Int) -> String {
        switch days {
        case 0: return "Oggi"
        case 1: return "Domani"
        default: return "tra \(days) giorni"
        }
    }
}
