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

    /// True while a free trial is still running (it costs nothing until it ends).
    var isInTrialNow: Bool {
        guard isTrial, let end = trialEndDate else { return false }
        let calendar = Calendar.current
        return calendar.startOfDay(for: end) >= calendar.startOfDay(for: Date.now)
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
