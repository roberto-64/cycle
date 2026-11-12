import Foundation

/// Money helpers. Euros are the only currency; amounts are stored in cents.
enum Money {
    /// One shared formatter (the count-up asks for a new text on every frame).
    private static let formatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        formatter.locale = Locale.current
        return formatter
    }()

    /// "74,12" (the decimal sign follows the phone's region).
    static func number(_ cents: Double) -> String {
        formatter.string(from: NSNumber(value: cents / 100)) ?? "0"
    }

    /// "€ 74,12"
    static func string(_ cents: Double) -> String {
        "€ " + number(cents)
    }

    /// Reads what the user typed ("13,99" or "13.99") and returns cents, or nil if it is not a valid amount.
    static func parseCents(_ text: String) -> Int? {
        let cleaned = text
            .trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty, let value = Double(cleaned), value >= 0 else { return nil }
        return Int((value * 100).rounded())
    }

    /// Cents turned back into editable text: "13,99".
    static func editText(cents: Int) -> String {
        String(format: "%.2f", Double(cents) / 100).replacingOccurrences(of: ".", with: ",")
    }
}
