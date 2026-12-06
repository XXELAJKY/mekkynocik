import XCTest
@testable import NotchCore

final class PulseCurveTests: XCTestCase {
    func testStaysInRangeAndVaries() {
        let values = stride(from: 0.0, to: 120.0, by: 0.05).map { PulseCurve.level(at: $0) }
        XCTAssertTrue(values.allSatisfy { (0...1).contains($0) })
        XCTAssertLessThan(values.min() ?? 1, 0.3)
        XCTAssertGreaterThan(values.max() ?? 0, 0.7)
    }

    func testIsSmooth() {
        var last = PulseCurve.level(at: 0)
        for step in 1...2000 {
            let value = PulseCurve.level(at: Double(step) * 0.02)
            XCTAssertLessThan(abs(value - last), 0.1)
            last = value
        }
    }
}
