import XCTest
@testable import NotchCore

final class AgentStateTests: XCTestCase {
    func testDetect() {
        XCTAssertEqual(AgentState.detect(buttonLabels: ["New chat", "Stop response"]), .working)
        XCTAssertEqual(AgentState.detect(buttonLabels: ["Zastaviť odpoveď"]), .working)
        XCTAssertEqual(AgentState.detect(buttonLabels: ["Stop", "Allow once"]), .waiting)
        XCTAssertEqual(AgentState.detect(buttonLabels: ["Send", "Stop sharing screen"]), .idle)
    }

    func testDoneAfterWork() {
        XCTAssertEqual(AgentState.idle.next(detected: .idle), .idle)
        XCTAssertEqual(AgentState.working.next(detected: .idle), .done)
        XCTAssertEqual(AgentState.done.next(detected: .idle), .done)
        XCTAssertEqual(AgentState.done.next(detected: .working), .working)
    }
}
