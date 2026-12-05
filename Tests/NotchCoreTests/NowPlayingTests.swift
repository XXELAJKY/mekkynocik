import XCTest
@testable import NotchCore

final class NowPlayingTests: XCTestCase {
    private func parse(_ json: String) -> NowPlaying?? {
        NowPlaying.parse(line: Data(json.utf8))
    }

    func testParsesPodcast() throws {
        let item = try XCTUnwrap(parse(#"{"type":"data","diff":false,"payload":{"title":"Epizoda","bundleIdentifier":"com.apple.podcasts","playing":true,"duration":100,"elapsedTime":10,"timestamp":"2026-01-01T00:00:00Z"}}"#) ?? nil)
        XCTAssertTrue(item.isSpeech)
        XCTAssertEqual(item.sourceName, "Podcasts")
        let start = try XCTUnwrap(item.timestamp)
        XCTAssertEqual(item.position(at: start.addingTimeInterval(5)), 15, accuracy: 0.01)
        XCTAssertEqual(item.position(at: start.addingTimeInterval(500)), 100, accuracy: 0.01)
    }

    func testBrowserUsesParentApp() throws {
        let item = try XCTUnwrap(parse(#"{"type":"data","payload":{"title":"Video","bundleIdentifier":"com.apple.WebKit.GPU","parentApplicationBundleIdentifier":"com.apple.Safari","playing":false}}"#) ?? nil)
        XCTAssertEqual(item.sourceName, "Safari")
        XCTAssertFalse(item.isSpeech)
    }

    func testRecognisesWebApps() throws {
        let item = try XCTUnwrap(parse(#"{"type":"data","payload":{"title":"Video","bundleIdentifier":"com.google.Chrome.app.example","playing":true}}"#) ?? nil)
        XCTAssertTrue(item.isWebApp)
        let browser = try XCTUnwrap(parse(#"{"type":"data","payload":{"title":"Video","bundleIdentifier":"com.google.Chrome","playing":true}}"#) ?? nil)
        XCTAssertFalse(browser.isWebApp)
    }

    func testNothingPlayingAndGarbage() {
        let empty = parse(#"{"type":"data","payload":{}}"#)
        XCTAssertNotNil(empty)
        XCTAssertNil(empty ?? nil)
        XCTAssertNil(parse("nezmysel"))
    }
}
