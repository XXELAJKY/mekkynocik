import XCTest
@testable import NotchCore

final class ICSTests: XCTestCase {
    private let utc = TimeZone(identifier: "UTC")!

    private func date(_ text: String) -> Date {
        ISO8601DateFormatter().date(from: text)!
    }

    private func wrap(_ body: String) -> String {
        "BEGIN:VCALENDAR\r\nVERSION:2.0\r\n\(body)\r\nEND:VCALENDAR\r\n"
    }

    private func meetings(_ body: String, from: String = "2026-12-01T00:00:00Z", to: String = "2026-12-31T00:00:00Z") -> [Meeting] {
        let events = ICS.parse(wrap(body), timeZone: utc)
        return ICS.meetings(events, from: date(from), to: date(to), timeZone: utc)
    }

    func testSimpleEventWithTeamsLinkInDescription() {
        let found = meetings("""
        BEGIN:VEVENT\r
        UID:a1\r
        DTSTART:20261206T090000Z\r
        DTEND:20261206T093000Z\r
        SUMMARY:Ranný štandup\r
        DESCRIPTION:Pripoj sa\\n<https://teams.microsoft.com/l/meetup-join/19%3ameeting_abc/0?context=x>\\nĎalší text\r
        ORGANIZER;CN="Ukážka A":mailto:a@example.invalid\r
        ATTENDEE:mailto:b@example.invalid\r
        ATTENDEE:mailto:c@example.invalid\r
        END:VEVENT
        """)
        XCTAssertEqual(found.count, 1)
        let m = found[0]
        XCTAssertEqual(m.title, "Ranný štandup")
        XCTAssertEqual(m.start, date("2026-12-06T09:00:00Z"))
        XCTAssertEqual(m.end, date("2026-12-06T09:30:00Z"))
        XCTAssertEqual(m.joinKind, .teams)
        XCTAssertEqual(m.appURL?.scheme, "msteams")
        XCTAssertEqual(m.organizer, "Ukážka A")
        XCTAssertEqual(m.attendees, 2)
    }

    func testTeamsPropertyAndOtherServices() {
        let teams = meetings("BEGIN:VEVENT\r\nUID:t\r\nDTSTART:20261206T100000Z\r\nDTEND:20261206T110000Z\r\nSUMMARY:T\r\nX-MICROSOFT-SKYPETEAMSMEETINGURL:https://teams.microsoft.com/l/meetup-join/xyz\r\nEND:VEVENT")
        XCTAssertEqual(teams.first?.joinKind, .teams)
        let zoom = meetings("BEGIN:VEVENT\r\nUID:z\r\nDTSTART:20261206T100000Z\r\nDTEND:20261206T110000Z\r\nSUMMARY:Z\r\nLOCATION:https://example.zoom.us/j/123456\r\nEND:VEVENT")
        XCTAssertEqual(zoom.first?.joinKind, .zoom)
        let meet = meetings("BEGIN:VEVENT\r\nUID:m\r\nDTSTART:20261206T100000Z\r\nDTEND:20261206T110000Z\r\nSUMMARY:M\r\nDESCRIPTION:Odkaz: https://meet.google.com/abc-defg-hij.\r\nEND:VEVENT")
        XCTAssertEqual(meet.first?.joinKind, .meet)
        XCTAssertEqual(meet.first?.joinURL?.absoluteString, "https://meet.google.com/abc-defg-hij")
        let none = meetings("BEGIN:VEVENT\r\nUID:n\r\nDTSTART:20261206T100000Z\r\nDTEND:20261206T110000Z\r\nSUMMARY:N\r\nLOCATION:Zasadačka 2\r\nEND:VEVENT")
        XCTAssertEqual(none.first?.joinKind, JoinKind.none)
        XCTAssertNil(none.first?.joinURL)
    }

    func testTimeZones() {
        let found = meetings("BEGIN:VEVENT\r\nUID:z1\r\nDTSTART;TZID=Europe/Bratislava:20261206T090000\r\nDTEND;TZID=Europe/Bratislava:20261206T100000\r\nSUMMARY:A\r\nEND:VEVENT\r\nBEGIN:VEVENT\r\nUID:z2\r\nDTSTART;TZID=W. Europe Standard Time:20261206T090000\r\nDTEND;TZID=W. Europe Standard Time:20261206T100000\r\nSUMMARY:B\r\nEND:VEVENT")
        XCTAssertEqual(found.count, 2)
        // In December Bratislava is one hour ahead of UTC.
        XCTAssertEqual(found[0].start, date("2026-12-06T08:00:00Z"))
        XCTAssertEqual(found[1].start, date("2026-12-06T08:00:00Z"))
    }

    func testAllDayEvent() {
        let found = meetings("BEGIN:VEVENT\r\nUID:d\r\nDTSTART;VALUE=DATE:20261207\r\nDTEND;VALUE=DATE:20261208\r\nSUMMARY:Sviatok\r\nEND:VEVENT")
        XCTAssertEqual(found.count, 1)
        XCTAssertTrue(found[0].allDay)
        XCTAssertEqual(found[0].start, date("2026-12-07T00:00:00Z"))
        XCTAssertEqual(found[0].end, date("2026-12-08T00:00:00Z"))
    }

    func testFoldedLinesAndAlarmsAreHandled() {
        let found = meetings("BEGIN:VEVENT\r\nUID:f\r\nDTSTART:20261206T090000Z\r\nDTEND:20261206T100000Z\r\nSUMMARY:Dlhý náz\r\n ov porady\r\nBEGIN:VALARM\r\nACTION:DISPLAY\r\nSUMMARY:Pripomienka\r\nDESCRIPTION:Pripomienka\r\nEND:VALARM\r\nEND:VEVENT")
        XCTAssertEqual(found.count, 1)
        XCTAssertEqual(found[0].title, "Dlhý názov porady")
        XCTAssertEqual(found[0].details, "")
    }

    func testWeeklyRepeatWithExceptionAndMovedOccurrence() {
        let body = """
        BEGIN:VEVENT\r
        UID:w\r
        DTSTART:20261207T090000Z\r
        DTEND:20261207T100000Z\r
        RRULE:FREQ=WEEKLY;BYDAY=MO,WE;COUNT=5\r
        EXDATE:20261209T090000Z\r
        SUMMARY:Porada\r
        END:VEVENT\r
        BEGIN:VEVENT\r
        UID:w\r
        RECURRENCE-ID:20261214T090000Z\r
        DTSTART:20261215T120000Z\r
        DTEND:20261215T130000Z\r
        SUMMARY:Porada presunutá\r
        END:VEVENT
        """
        let found = meetings(body)
        // Occurrences: Mon 7, Wed 9 (skipped), Mon 14 (moved to Tue 15), Wed 16, Mon 21.
        XCTAssertEqual(found.map { $0.start }, [
            date("2026-12-07T09:00:00Z"), date("2026-12-15T12:00:00Z"),
            date("2026-12-16T09:00:00Z"), date("2026-12-21T09:00:00Z"),
        ])
        XCTAssertEqual(found[1].title, "Porada presunutá")
    }

    func testDailyUntilAndMonthlyRules() {
        let daily = meetings("BEGIN:VEVENT\r\nUID:d\r\nDTSTART:20261201T080000Z\r\nDTEND:20261201T083000Z\r\nRRULE:FREQ=DAILY;INTERVAL=2;UNTIL=20261207T235959Z\r\nSUMMARY:D\r\nEND:VEVENT")
        XCTAssertEqual(daily.count, 4)
        let monthly = meetings("BEGIN:VEVENT\r\nUID:m\r\nDTSTART:20261110T080000Z\r\nDTEND:20261110T090000Z\r\nRRULE:FREQ=MONTHLY;BYDAY=2TU\r\nSUMMARY:M\r\nEND:VEVENT")
        // The second Tuesday of December 2026 is the 8th.
        XCTAssertEqual(monthly.map { $0.start }, [date("2026-12-08T08:00:00Z")])
        let last = meetings("BEGIN:VEVENT\r\nUID:l\r\nDTSTART:20261130T080000Z\r\nDTEND:20261130T090000Z\r\nRRULE:FREQ=MONTHLY;BYMONTHDAY=-1\r\nSUMMARY:L\r\nEND:VEVENT", to: "2027-01-01T00:00:00Z")
        XCTAssertEqual(last.map { $0.start }, [date("2026-12-31T08:00:00Z")])
    }

    func testCancelledEventIsHiddenAndOutsideRangeIsLeftOut() {
        let found = meetings("BEGIN:VEVENT\r\nUID:c\r\nDTSTART:20261206T090000Z\r\nDTEND:20261206T100000Z\r\nSTATUS:CANCELLED\r\nSUMMARY:C\r\nEND:VEVENT\r\nBEGIN:VEVENT\r\nUID:o\r\nDTSTART:20270106T090000Z\r\nDTEND:20270106T100000Z\r\nSUMMARY:O\r\nEND:VEVENT")
        XCTAssertTrue(found.isEmpty)
    }

    func testDurationAndWebcalFreeParsing() {
        XCTAssertEqual(ICS.parseDuration("PT1H30M"), 5400)
        XCTAssertEqual(ICS.parseDuration("P1DT2H"), 93600)
        XCTAssertEqual(ICS.parseDuration("P1W"), 604800)
        XCTAssertNil(ICS.parseDuration("nezmysel"))
    }
}
