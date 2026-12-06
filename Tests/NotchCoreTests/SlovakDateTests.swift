import XCTest
@testable import NotchCore

final class SlovakDateTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    func testFormats() {
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 12))!
        XCTAssertEqual(SlovakDate.long(date, calendar: calendar), "nedeľa 6. decembra")
        XCTAssertEqual(SlovakDate.monthTitle(date, calendar: calendar), "December 2026")
    }

    func testDayLabels() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 12))!
        let tomorrow = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 8))!
        let later = calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 8))!
        XCTAssertEqual(SlovakDate.dayLabel(now, now: now, calendar: calendar), "Dnes")
        XCTAssertEqual(SlovakDate.dayLabel(tomorrow, now: now, calendar: calendar), "Zajtra")
        XCTAssertEqual(SlovakDate.dayLabel(later, now: now, calendar: calendar), "9. decembra")
    }
}
