import XCTest
@testable import NotchCore

final class NameDaysTests: XCTestCase {
    func testKnownDays() {
        XCTAssertEqual(NameDays.names(month: 12, day: 6), ["Mikuláš", "Nikolas"])
        XCTAssertEqual(NameDays.names(month: 12, day: 24), ["Adam", "Eva"])
        XCTAssertEqual(NameDays.names(month: 2, day: 29), ["Radomír"])
        XCTAssertTrue(NameDays.names(month: 12, day: 25).isEmpty)
        XCTAssertTrue(NameDays.names(month: 1, day: 1).isEmpty)
    }

    func testWholeYearIsPresent() {
        XCTAssertEqual(NameDays.count, 366)
        var empty = 0
        for month in 1...12 {
            let days = [1: 31, 2: 29, 3: 31, 4: 30, 5: 31, 6: 30, 7: 31, 8: 31, 9: 30, 10: 31, 11: 30, 12: 31][month]!
            for day in 1...days where NameDays.names(month: month, day: day).isEmpty { empty += 1 }
        }
        // 1 January, 1 May, 2 November and 25 December have no names.
        XCTAssertEqual(empty, 4)
    }

    func testTextForDate() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 12))!
        XCTAssertEqual(NameDays.text(for: date, calendar: calendar), "Mikuláš, Nikolas")
    }
}
