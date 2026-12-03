import Foundation

extension Date {
    var startOfDay: Date { Calendar.current.startOfDay(for: self) }

    var startOfMonth: Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: self)) ?? self
    }

    func adding(days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: days, to: self) ?? self
    }

    func adding(months: Int) -> Date {
        Calendar.current.date(byAdding: .month, value: months, to: self) ?? self
    }

    /// Lunes = 0 … Domingo = 6
    var mondayIndex: Int { (Calendar.current.component(.weekday, from: self) + 5) % 7 }

    /// Días de calendario entre esta fecha y otra (ignora la hora).
    func days(to other: Date) -> Int {
        Calendar.current.dateComponents([.day], from: startOfDay, to: other.startOfDay).day ?? 0
    }

    var isToday: Bool { Calendar.current.isDateInToday(self) }
}

enum Fmt {
    static let locale = Locale(identifier: "es")
    static let weekdayLetters = ["L", "M", "X", "J", "V", "S", "D"]

    private static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = locale
        f.dateFormat = format
        return f
    }

    private static let dayF = formatter("d MMM")
    private static let dayYearF = formatter("d MMM yyyy")
    private static let dayLongF = formatter("EEEE d 'de' MMMM")
    private static let monthYearF = formatter("LLLL yyyy")
    private static let monthShortF = formatter("LLL")
    private static let weekdayShortF = formatter("EEE")
    private static let timeF: DateFormatter = {
        let f = DateFormatter()
        f.locale = locale
        f.dateStyle = .none
        f.timeStyle = .short
        return f
    }()

    static func clean(_ s: String) -> String { s.replacingOccurrences(of: ".", with: "") }
    static func capitalized(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }

    static func day(_ d: Date) -> String { clean(dayF.string(from: d)) }
    static func dayYear(_ d: Date) -> String { clean(dayYearF.string(from: d)) }
    static func dayLong(_ d: Date) -> String { dayLongF.string(from: d) }
    static func monthYear(_ d: Date) -> String { capitalized(monthYearF.string(from: d)) }
    static func monthShort(_ d: Date) -> String { clean(monthShortF.string(from: d)) }
    static func weekdayShort(_ d: Date) -> String { capitalized(clean(weekdayShortF.string(from: d))) }
    static func time(_ d: Date) -> String { timeF.string(from: d) }
    static func weekdayLetter(_ d: Date) -> String { weekdayLetters[d.mondayIndex] }

    static func duration(_ t: TimeInterval) -> String {
        let mins = max(0, Int(t / 60))
        let h = mins / 60, m = mins % 60
        if h >= 48 { return "\(h / 24) d \(h % 24) h" }
        if h == 0 { return "\(m) min" }
        return m == 0 ? "\(h) h" : "\(h) h \(m) min"
    }

    static func hours(_ t: TimeInterval) -> String {
        let h = t / 3600
        if h < 1 { return "\(Int((t / 60).rounded())) min" }
        return "\(Int(h.rounded())) h"
    }
}

func percent(_ part: Int, _ total: Int) -> Int {
    total == 0 ? 0 : Int((Double(part) / Double(total) * 100).rounded())
}
