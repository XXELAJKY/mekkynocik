import Foundation

/// Slovak names of days and months, written out so that they do not depend on the system language.
public enum SlovakDate {
    static let weekdays = ["nedeľa", "pondelok", "utorok", "streda", "štvrtok", "piatok", "sobota"]
    static let monthsNominative = ["január", "február", "marec", "apríl", "máj", "jún",
                                   "júl", "august", "september", "október", "november", "december"]
    static let monthsGenitive = ["januára", "februára", "marca", "apríla", "mája", "júna",
                                 "júla", "augusta", "septembra", "októbra", "novembra", "decembra"]

    /// Weekday name in lower case; 1 is Sunday, like `Calendar.component(.weekday)`.
    public static func weekday(_ number: Int) -> String {
        weekdays[((number - 1) % 7 + 7) % 7]
    }

    public static func month(_ number: Int) -> String {
        monthsNominative[((number - 1) % 12 + 12) % 12]
    }

    /// "nedeľa 6. decembra"
    public static func long(_ date: Date, calendar: Calendar = .current) -> String {
        let p = calendar.dateComponents([.weekday, .day, .month], from: date)
        guard let w = p.weekday, let d = p.day, let m = p.month else { return "" }
        return "\(weekday(w)) \(d). \(monthsGenitive[m - 1])"
    }

    /// "Dnes", "Zajtra", "Včera" or "6. decembra".
    public static func dayLabel(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let start = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: now)
        switch calendar.dateComponents([.day], from: today, to: start).day {
        case 0: return "Dnes"
        case 1: return "Zajtra"
        case -1: return "Včera"
        default:
            let p = calendar.dateComponents([.day, .month], from: date)
            return "\(p.day ?? 1). \(monthsGenitive[((p.month ?? 1) - 1) % 12])"
        }
    }

    /// "Január 2026"
    public static func monthTitle(_ date: Date, calendar: Calendar = .current) -> String {
        let p = calendar.dateComponents([.year, .month], from: date)
        let name = month(p.month ?? 1)
        return "\(name.prefix(1).uppercased())\(name.dropFirst()) \(p.year ?? 0)"
    }
}
