import XCTest
@testable import NotchCore

final class DictationTextTests: XCTestCase {
    func testClean() {
        XCTAssertEqual(DictationText.clean("<|sk|> Dobrý   deň. [BLANK_AUDIO]"), "Dobrý deň.")
        XCTAssertEqual(DictationText.clean("[BLANK_AUDIO]"), "")
    }

    func testChunksKeepText() {
        let text = String(repeating: "ľščťž 👍 ", count: 10)
        let pieces = DictationText.chunks(text)
        XCTAssertEqual(pieces.joined(), text)
        XCTAssertTrue(pieces.allSatisfy { $0.utf16.count <= 20 })
    }
}
