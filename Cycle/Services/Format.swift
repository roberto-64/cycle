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

    /// The largest amount accepted: € 999.999,99 (much bigger numbers would not fit and would crash the app).
    static let maxCents = 99_999_999

    /// Reads what the user typed and returns cents, or nil if it is not a valid amount.
    /// Understands the Italian way ("1.299,50", "13,99"), the English way ("1,299.50", "13.99"),
    /// and plain numbers ("1299"). Spaces and a "€" are ignored.
    static func parseCents(_ text: String) -> Int? {
        var cleaned = text
            .replacingOccurrences(of: "€", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .trimmingCharacters(in: .whitespaces)
        guard !cleaned.isEmpty,
              cleaned.allSatisfy({ $0.isNumber || $0 == "," || $0 == "." }) else { return nil }

        let lastComma = cleaned.lastIndex(of: ",")
        let lastDot = cleaned.lastIndex(of: ".")
        if let comma = lastComma, let dot = lastDot {
            // Both signs: the one that comes last is the decimal sign, the other separates thousands.
            if comma > dot {
                cleaned = cleaned.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else {
                cleaned = cleaned.replacingOccurrences(of: ",", with: "")
            }
        } else if lastComma != nil {
            // Only commas: one comma is the decimal sign ("13,99"); several separate thousands ("1,299,000").
            if cleaned.filter({ $0 == "," }).count == 1 {
                cleaned = cleaned.replacingOccurrences(of: ",", with: ".")
            } else {
                cleaned = cleaned.replacingOccurrences(of: ",", with: "")
            }
        } else if let dot = lastDot {
            // Only dots: several, or one followed by exactly three digits, separate thousands ("1.299", "1.299.000");
            // otherwise it is the decimal sign ("13.99").
            let digitsAfter = cleaned.distance(from: dot, to: cleaned.endIndex) - 1
            if cleaned.filter({ $0 == "." }).count > 1 || digitsAfter == 3 {
                cleaned = cleaned.replacingOccurrences(of: ".", with: "")
            }
        }

        guard let value = Double(cleaned), value >= 0, value.isFinite else { return nil }
        let cents = (value * 100).rounded()
        guard cents <= Double(maxCents) else { return nil }
        return Int(cents)
    }

    /// Cents turned back into editable text: "13,99".
    static func editText(cents: Int) -> String {
        String(format: "%.2f", Double(cents) / 100).replacingOccurrences(of: ".", with: ",")
    }
}
