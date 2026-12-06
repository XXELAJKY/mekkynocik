import Foundation

public enum JoinKind: Equatable, Sendable {
    case none, teams, zoom, meet, webex, other
}

public struct Meeting: Identifiable, Equatable, Sendable {
    public var id: String
    public var calendarID: String
    public var title: String
    public var start: Date
    public var end: Date
    public var allDay: Bool
    public var location: String
    public var details: String
    public var organizer: String
    public var attendees: Int
    public var joinURL: URL?
    public var joinKind: JoinKind

    /// Teams links open the Teams app through its own scheme.
    public var appURL: URL? {
        guard let joinURL else { return nil }
        if joinKind == .teams, joinURL.host?.lowercased() == "teams.microsoft.com",
           var parts = URLComponents(url: joinURL, resolvingAgainstBaseURL: false) {
            parts.scheme = "msteams"
            return parts.url ?? joinURL
        }
        return joinURL
    }
}

struct ICSDate: Sendable {
    var date: Date
    var allDay: Bool
    var zone: TimeZone
}

struct ICSLine {
    var name: String
    var params: [String: String]
    var value: String
}

/// One VEVENT of an iCalendar file, before recurring events are expanded.
public struct ICSEvent: Sendable {
    var uid = ""
    var summary = ""
    var location = ""
    var details = ""
    var organizer = ""
    var attendees = 0
    var urlProperty = ""
    var teamsProperty = ""
    var start: ICSDate?
    var end: ICSDate?
    var duration: TimeInterval?
    var rule: [String: String] = [:]
    var excluded: [Date] = []
    var recurrenceID: Date?
    var cancelled = false
}

public enum ICS {
    // MARK: Reading the file

    public static func parse(_ text: String, timeZone: TimeZone = .current) -> [ICSEvent] {
        var events: [ICSEvent] = []
        var current: ICSEvent?
        var depth = 0
        for line in lines(text) {
            switch line.name {
            case "BEGIN":
                if current == nil, line.value.uppercased() == "VEVENT" {
                    current = ICSEvent()
                    depth = 0
                } else if current != nil {
                    depth += 1
                }
            case "END":
                guard current != nil else { continue }
                if depth > 0 {
                    depth -= 1
                } else if line.value.uppercased() == "VEVENT", let done = current {
                    events.append(done)
                    current = nil
                }
            default:
                // Properties of nested components such as alarms do not belong to the event.
                if depth == 0 { current?.apply(line, zone: timeZone) }
            }
        }
        return events
    }

    static func lines(_ text: String) -> [ICSLine] {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        var unfolded: [String] = []
        for raw in normalized.split(separator: "\n", omittingEmptySubsequences: false) {
            if let first = raw.first, first == " " || first == "\t", !unfolded.isEmpty {
                unfolded[unfolded.count - 1].append(contentsOf: raw.dropFirst())
            } else {
                unfolded.append(String(raw))
            }
        }
        return unfolded.compactMap(line)
    }

    private static func line(_ text: String) -> ICSLine? {
        var inQuote = false
        var colon: String.Index?
        for index in text.indices {
            let c = text[index]
            if c == "\"" {
                inQuote.toggle()
            } else if c == ":" && !inQuote {
                colon = index
                break
            }
        }
        guard let colon else { return nil }
        let head = String(text[..<colon])
        let value = String(text[text.index(after: colon)...])
        let parts = split(head, separator: ";")
        guard let name = parts.first, !name.isEmpty else { return nil }
        var params: [String: String] = [:]
        for part in parts.dropFirst() {
            guard let equals = part.firstIndex(of: "=") else { continue }
            let key = part[..<equals].uppercased()
            var val = String(part[part.index(after: equals)...])
            if val.count >= 2, val.hasPrefix("\""), val.hasSuffix("\"") { val = String(val.dropFirst().dropLast()) }
            params[key] = val
        }
        return ICSLine(name: name.uppercased(), params: params, value: value)
    }

    /// Splits at a separator that is not inside quotes.
    private static func split(_ text: String, separator: Character) -> [String] {
        var parts: [String] = []
        var piece = ""
        var inQuote = false
        for c in text {
            if c == "\"" { inQuote.toggle() }
            if c == separator && !inQuote {
                parts.append(piece)
                piece = ""
            } else {
                piece.append(c)
            }
        }
        parts.append(piece)
        return parts
    }

    static func unescape(_ text: String) -> String {
        var out = ""
        var iterator = text.makeIterator()
        while let c = iterator.next() {
            if c == "\\", let next = iterator.next() {
                switch next {
                case "n", "N": out.append("\n")
                default: out.append(next)
                }
            } else {
                out.append(c)
            }
        }
        return out
    }

    // MARK: Dates

    private static let windowsZones: [String: String] = [
        "W. Europe Standard Time": "Europe/Berlin",
        "Central Europe Standard Time": "Europe/Budapest",
        "Central European Standard Time": "Europe/Warsaw",
        "Romance Standard Time": "Europe/Paris",
        "GMT Standard Time": "Europe/London",
        "GTB Standard Time": "Europe/Bucharest",
        "FLE Standard Time": "Europe/Kiev",
        "Russian Standard Time": "Europe/Moscow",
        "Turkey Standard Time": "Europe/Istanbul",
        "UTC": "UTC",
        "Eastern Standard Time": "America/New_York",
        "Central Standard Time": "America/Chicago",
        "Mountain Standard Time": "America/Denver",
        "Pacific Standard Time": "America/Los_Angeles",
        "India Standard Time": "Asia/Kolkata",
        "China Standard Time": "Asia/Shanghai",
        "Tokyo Standard Time": "Asia/Tokyo",
        "AUS Eastern Standard Time": "Australia/Sydney",
    ]

    static func zone(named name: String?, fallback: TimeZone) -> TimeZone {
        guard let name, !name.isEmpty else { return fallback }
        if let zone = TimeZone(identifier: name) { return zone }
        if let mapped = windowsZones[name], let zone = TimeZone(identifier: mapped) { return zone }
        return fallback
    }

    private static func number(_ chars: [Character], _ from: Int, _ length: Int) -> Int? {
        guard from + length <= chars.count else { return nil }
        return Int(String(chars[from..<(from + length)]))
    }

    static func parseDate(_ value: String, params: [String: String], fallback: TimeZone) -> ICSDate? {
        let text = value.trimmingCharacters(in: .whitespaces)
        let chars = Array(text)
        guard let year = number(chars, 0, 4), let month = number(chars, 4, 2), let day = number(chars, 6, 2) else { return nil }
        var tz = zone(named: params["TZID"], fallback: fallback)
        var comps = DateComponents(year: year, month: month, day: day)
        var allDay = true
        if chars.count >= 15, chars[8] == "T" || chars[8] == "t" {
            allDay = false
            comps.hour = number(chars, 9, 2)
            comps.minute = number(chars, 11, 2)
            comps.second = number(chars, 13, 2)
            if text.hasSuffix("Z") || text.hasSuffix("z") { tz = TimeZone(identifier: "UTC") ?? tz }
        } else {
            tz = fallback
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = tz
        guard let date = calendar.date(from: comps) else { return nil }
        return ICSDate(date: date, allDay: allDay, zone: tz)
    }

    static func parseDuration(_ text: String) -> TimeInterval? {
        var total = 0.0
        var digits = ""
        var inTime = false
        var any = false
        for c in text {
            switch c {
            case "P", "+": break
            case "T": inTime = true
            case "0"..."9": digits.append(c)
            case "W", "D", "H", "M", "S":
                guard let n = Double(digits) else { return nil }
                digits = ""
                any = true
                switch c {
                case "W": total += n * 7 * 86400
                case "D": total += n * 86400
                case "H": total += n * 3600
                case "M": total += inTime ? n * 60 : 0
                default: total += n
                }
            default: return nil
            }
        }
        return any ? total : nil
    }

    // MARK: Joining a call

    private static let linkPattern = try? NSRegularExpression(pattern: #"https?://[^\s<>"'\\\)\]]+"#)

    static func joinLink(teams: String, url: String, location: String, details: String) -> (URL, JoinKind)? {
        func kind(of url: URL) -> JoinKind? {
            let host = url.host?.lowercased() ?? ""
            if host == "teams.microsoft.com" || host == "teams.live.com" { return .teams }
            if host == "zoom.us" || host.hasSuffix(".zoom.us") || host.hasSuffix(".zoomgov.com") { return .zoom }
            if host == "meet.google.com" { return .meet }
            if host.hasSuffix(".webex.com") || host == "webex.com" { return .webex }
            return nil
        }
        if let url = URL(string: teams.trimmingCharacters(in: .whitespacesAndNewlines)), url.scheme?.hasPrefix("http") == true {
            return (url, .teams)
        }
        for text in [url, location, details] {
            guard let regex = linkPattern else { break }
            let range = NSRange(text.startIndex..., in: text)
            for match in regex.matches(in: text, range: range) {
                guard let r = Range(match.range, in: text) else { continue }
                var raw = String(text[r])
                while let last = raw.last, ".,;".contains(last) { raw.removeLast() }
                if let found = URL(string: raw), let k = kind(of: found) { return (found, k) }
            }
        }
        // A location that is only an address is a link too.
        if let found = URL(string: location.trimmingCharacters(in: .whitespaces)),
           found.scheme?.hasPrefix("http") == true, found.host != nil {
            return (found, .other)
        }
        return nil
    }

    // MARK: Occurrences

    /// Meetings that overlap the range, with recurring events expanded.
    public static func meetings(_ events: [ICSEvent], from: Date, to: Date, calendarID: String = "",
                                timeZone: TimeZone = .current) -> [Meeting] {
        var moved: Set<String> = []
        for event in events {
            if let original = event.recurrenceID { moved.insert(key(event.uid, original)) }
        }
        var result: [Meeting] = []
        for event in events {
            guard let start = event.start else { continue }
            let length = lengthOf(event)
            if event.recurrenceID != nil {
                if !event.cancelled, start.date < to, start.date.addingTimeInterval(length) > from {
                    result.append(make(event, start: start.date, length: length, allDay: start.allDay, calendarID: calendarID))
                }
                continue
            }
            if event.cancelled { continue }
            let starts: [Date]
            if event.rule.isEmpty {
                starts = [start.date]
            } else {
                starts = Recurrence.starts(of: start, rule: event.rule, from: from.addingTimeInterval(-length), to: to, fallback: timeZone)
            }
            let skipped = Set(event.excluded.map { $0.timeIntervalSince1970 })
            for s in starts {
                if skipped.contains(s.timeIntervalSince1970) || moved.contains(key(event.uid, s)) { continue }
                guard s < to, s.addingTimeInterval(length) > from else { continue }
                result.append(make(event, start: s, length: length, allDay: start.allDay, calendarID: calendarID))
            }
        }
        return result.sorted { ($0.start, $0.title) < ($1.start, $1.title) }
    }

    private static func key(_ uid: String, _ date: Date) -> String {
        "\(uid)|\(Int(date.timeIntervalSince1970))"
    }

    private static func lengthOf(_ event: ICSEvent) -> TimeInterval {
        if let start = event.start, let end = event.end { return max(0, end.date.timeIntervalSince(start.date)) }
        if let duration = event.duration { return duration }
        return event.start?.allDay == true ? 86400 : 0
    }

    private static func make(_ e: ICSEvent, start: Date, length: TimeInterval, allDay: Bool, calendarID: String) -> Meeting {
        let link = joinLink(teams: e.teamsProperty, url: e.urlProperty, location: e.location, details: e.details)
        return Meeting(
            id: key(e.uid, start),
            calendarID: calendarID,
            title: e.summary.isEmpty ? "(bez názvu)" : e.summary,
            start: start,
            end: start.addingTimeInterval(length),
            allDay: allDay,
            location: e.location,
            details: cleaned(e.details),
            organizer: e.organizer,
            attendees: e.attendees,
            joinURL: link?.0,
            joinKind: link?.1 ?? .none)
    }

    /// Description without empty and separator lines, shortened.
    static func cleaned(_ text: String) -> String {
        let kept = text.split(separator: "\n", omittingEmptySubsequences: true)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { line in !line.isEmpty && !line.allSatisfy { $0 == "_" || $0 == "-" || $0 == "=" } }
        let joined = kept.joined(separator: "\n")
        return joined.count > 400 ? String(joined.prefix(400)) + "…" : joined
    }
}

extension ICSEvent {
    mutating func apply(_ line: ICSLine, zone: TimeZone) {
        switch line.name {
        case "UID": uid = line.value
        case "SUMMARY": summary = ICS.unescape(line.value)
        case "LOCATION": location = ICS.unescape(line.value)
        case "DESCRIPTION": details = ICS.unescape(line.value)
        case "URL": urlProperty = line.value
        case "X-MICROSOFT-SKYPETEAMSMEETINGURL": teamsProperty = line.value
        case "ORGANIZER":
            if let name = line.params["CN"], !name.isEmpty {
                organizer = name
            } else {
                organizer = line.value.replacingOccurrences(of: "mailto:", with: "", options: .caseInsensitive)
            }
        case "ATTENDEE": attendees += 1
        case "STATUS": cancelled = line.value.uppercased() == "CANCELLED"
        case "DTSTART": start = ICS.parseDate(line.value, params: line.params, fallback: zone)
        case "DTEND": end = ICS.parseDate(line.value, params: line.params, fallback: zone)
        case "DURATION": duration = ICS.parseDuration(line.value)
        case "RECURRENCE-ID": recurrenceID = ICS.parseDate(line.value, params: line.params, fallback: zone)?.date
        case "RRULE":
            for part in line.value.split(separator: ";") {
                let pair = part.split(separator: "=", maxSplits: 1)
                if pair.count == 2 { rule[pair[0].uppercased()] = String(pair[1]) }
            }
        case "EXDATE":
            for piece in line.value.split(separator: ",") {
                if let date = ICS.parseDate(String(piece), params: line.params, fallback: zone) { excluded.append(date.date) }
            }
        default: break
        }
    }
}

/// Expands the repeat rule of an event: daily, weekly, monthly and yearly.
enum Recurrence {
    private static let weekdayNumbers = ["SU": 1, "MO": 2, "TU": 3, "WE": 4, "TH": 5, "FR": 6, "SA": 7]

    static func starts(of first: ICSDate, rule: [String: String], from: Date, to: Date, fallback: TimeZone) -> [Date] {
        guard let freq = rule["FREQ"]?.uppercased(), ["DAILY", "WEEKLY", "MONTHLY", "YEARLY"].contains(freq) else {
            return [first.date]
        }
        let interval = max(1, Int(rule["INTERVAL"] ?? "") ?? 1)
        let count = Int(rule["COUNT"] ?? "")
        var until: Date?
        if let value = rule["UNTIL"], let parsed = ICS.parseDate(value, params: [:], fallback: first.zone) {
            until = parsed.allDay ? parsed.date.addingTimeInterval(86399) : parsed.date
        }
        var byDay: [(ordinal: Int?, weekday: Int)] = []
        for item in (rule["BYDAY"] ?? "").split(separator: ",") {
            let text = item.uppercased()
            guard text.count >= 2, let weekday = weekdayNumbers[String(text.suffix(2))] else { continue }
            byDay.append((Int(text.dropLast(2)), weekday))
        }
        let byMonthDay = (rule["BYMONTHDAY"] ?? "").split(separator: ",").compactMap { Int($0) }
        let byMonth = (rule["BYMONTH"] ?? "").split(separator: ",").compactMap { Int($0) }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = first.zone
        calendar.firstWeekday = 2
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second, .weekday], from: first.date)
        guard let year = parts.year, let month = parts.month, let day = parts.day else { return [first.date] }
        let startWeekday = parts.weekday ?? 2

        var result: [Date] = []
        var emitted = 0
        var finished = false

        // Returns false when no later candidate can matter.
        func consider(_ date: Date) {
            if finished || date < first.date { return }
            if let until, date > until { finished = true; return }
            emitted += 1
            if let count, emitted > count { finished = true; return }
            if date >= to { finished = true; return }
            if date >= from { result.append(date) }
        }

        func at(_ y: Int, _ m: Int, _ d: Int) -> Date? {
            var c = DateComponents(year: y, month: m, day: d, hour: parts.hour, minute: parts.minute, second: parts.second)
            c.calendar = calendar
            guard let date = calendar.date(from: c) else { return nil }
            // A day that does not exist, such as 31 June, would roll into the next month.
            let check = calendar.dateComponents([.month, .day], from: date)
            return check.month == m && check.day == d ? date : nil
        }

        func monthDays(_ y: Int, _ m: Int) -> [Int] {
            guard let firstOfMonth = calendar.date(from: DateComponents(year: y, month: m, day: 1)),
                  let length = calendar.range(of: .day, in: .month, for: firstOfMonth)?.count else { return [] }
            var days: Set<Int> = []
            if !byMonthDay.isEmpty {
                for d in byMonthDay { days.insert(d > 0 ? d : length + d + 1) }
            } else if !byDay.isEmpty {
                for entry in byDay {
                    let matching = (1...length).filter { d in
                        guard let date = calendar.date(from: DateComponents(year: y, month: m, day: d)) else { return false }
                        return calendar.component(.weekday, from: date) == entry.weekday
                    }
                    if let ordinal = entry.ordinal {
                        let index = ordinal > 0 ? ordinal - 1 : matching.count + ordinal
                        if matching.indices.contains(index) { days.insert(matching[index]) }
                    } else {
                        days.formUnion(matching)
                    }
                }
            } else {
                days.insert(day)
            }
            return days.filter { $0 >= 1 && $0 <= length }.sorted()
        }

        func mondayIndex(_ weekday: Int) -> Int { (weekday - 2 + 7) % 7 }

        let limit = 20000
        switch freq {
        case "DAILY":
            for k in 0..<limit where !finished {
                guard let date = calendar.date(byAdding: .day, value: k * interval, to: first.date) else { break }
                if byDay.isEmpty || byDay.contains(where: { $0.weekday == calendar.component(.weekday, from: date) }) {
                    consider(date)
                }
            }
        case "WEEKLY":
            let weekdays = byDay.isEmpty ? [startWeekday] : Array(Set(byDay.map { $0.weekday })).sorted { mondayIndex($0) < mondayIndex($1) }
            guard let monday = calendar.date(byAdding: .day, value: -mondayIndex(startWeekday), to: first.date) else { return [first.date] }
            for k in 0..<limit where !finished {
                guard let base = calendar.date(byAdding: .day, value: 7 * k * interval, to: monday) else { break }
                for weekday in weekdays {
                    if let date = calendar.date(byAdding: .day, value: mondayIndex(weekday), to: base) { consider(date) }
                }
            }
        case "MONTHLY":
            for k in 0..<limit where !finished {
                let index = month - 1 + k * interval
                let y = year + index / 12
                let m = index % 12 + 1
                for d in monthDays(y, m) { if let date = at(y, m, d) { consider(date) } }
            }
        default:
            let months = byMonth.isEmpty ? [month] : byMonth.sorted()
            for k in 0..<limit where !finished {
                let y = year + k * interval
                for m in months {
                    for d in monthDays(y, m) { if let date = at(y, m, d) { consider(date) } }
                }
            }
        }
        return result
    }
}
