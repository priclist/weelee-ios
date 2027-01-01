import Foundation

/// Number, money and date formatting, the South African way.
enum Format {
    /// 329500 -> "329 500", grouped with non-breaking spaces.
    static func spaced(_ value: Double) -> String {
        let digits = String(Int(value.rounded()))
        let negative = digits.hasPrefix("-")
        let plain = negative ? String(digits.dropFirst()) : digits
        var groups: [String] = []
        var rest = Substring(plain)
        while rest.count > 3 {
            groups.insert(String(rest.suffix(3)), at: 0)
            rest = rest.dropLast(3)
        }
        groups.insert(String(rest), at: 0)
        return (negative ? "-" : "") + groups.joined(separator: "\u{00A0}")
    }
    static func spaced(_ value: Int) -> String { spaced(Double(value)) }

    static func rand(_ value: Double) -> String { "R" + spaced(value) }
    static func rand(_ value: Int) -> String { rand(Double(value)) }
    static func km(_ value: Int) -> String { spaced(value) + "\u{00A0}km" }

    static func plural(_ count: Int, _ one: String, _ many: String? = nil) -> String {
        "\(spaced(count)) \(count == 1 ? one : (many ?? one + "s"))"
    }

    /// Digits only, or nil when nothing was typed.
    static func number(_ text: String) -> Int? {
        let digits = text.filter(\.isNumber)
        return digits.isEmpty ? nil : Int(digits)
    }

    /// Monthly instalment on a loan, compounding monthly.
    static func instalment(principal: Double, yearlyRate: Double, months: Int) -> Double {
        let r = yearlyRate / 100 / 12
        if r == 0 { return principal / Double(months) }
        return principal * r / (1 - pow(1 + r, -Double(months)))
    }

    // MARK: Dates in South African time (UTC+2 all year)

    static let southAfrica = TimeZone(identifier: "Africa/Johannesburg") ?? TimeZone(secondsFromGMT: 7200)!

    static var saCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = southAfrica
        calendar.locale = Locale(identifier: "en_ZA")
        return calendar
    }

    private static func formatter(_ pattern: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = southAfrica
        f.dateFormat = pattern
        return f
    }
    private static let clockFormatter = formatter("HH:mm")
    private static let shortDateFormatter = formatter("EEE d MMM")
    private static let monthYearFormatter = formatter("MMM yyyy")

    static func clock(_ date: Date) -> String { clockFormatter.string(from: date) }
    static func shortDate(_ date: Date) -> String { shortDateFormatter.string(from: date) }
    static func dateTime(_ date: Date) -> String { "\(shortDate(date)), \(clock(date))" }
    static func monthYear(_ date: Date) -> String { monthYearFormatter.string(from: date) }

    /// "Now", "5 min", "3 h", or a date for anything older than a day.
    static func ago(_ date: Date, now: Date = .now) -> String {
        let minutes = Int(now.timeIntervalSince(date) / 60)
        if minutes < 1 { return "Now" }
        if minutes < 60 { return "\(minutes) min" }
        if minutes < 24 * 60 { return "\(minutes / 60) h" }
        return shortDate(date)
    }

    /// The API sends ISO 8601 dates, with or without fractional seconds.
    static func parseDate(_ text: String) -> Date? {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = withFraction.date(from: text) { return date }
        return ISO8601DateFormatter().date(from: text)
    }

    static func isoString(_ date: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: date)
    }
}
