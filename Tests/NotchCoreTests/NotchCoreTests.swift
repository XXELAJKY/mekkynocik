import XCTest
@testable import NotchCore

final class NotchCoreTests: XCTestCase {
    func testNewestFirstWithoutDuplicates() {
        var history = ClipboardHistory()
        history.add("prvy")
        history.add("druhy")
        history.add("prvy")
        XCTAssertEqual(history.items.map(\.text), ["prvy", "druhy"])
    }

    func testIgnoresBlankAndTooLongText() {
        var history = ClipboardHistory()
        history.add("  \n ")
        history.add(String(repeating: "a", count: ClipboardHistory.maxLength + 1))
        XCTAssertTrue(history.items.isEmpty)
    }

    func testLimitAndClear() {
        var history = ClipboardHistory()
        for i in 0..<(ClipboardHistory.limit + 5) { history.add("polozka \(i)") }
        XCTAssertEqual(history.items.count, ClipboardHistory.limit)
        history.clear()
        XCTAssertTrue(history.items.isEmpty)
    }

    func testSearchIgnoresCaseAndDiacritics() {
        var history = ClipboardHistory()
        history.add("Žltý kôň")
        XCTAssertEqual(history.search("zlty").count, 1)
        XCTAssertEqual(history.search("xyz").count, 0)
    }

    func testPrivateTypes() {
        XCTAssertTrue(ClipboardHistory.isPrivate(types: ["public.utf8-plain-text", "org.nspasteboard.ConcealedType"]))
        XCTAssertFalse(ClipboardHistory.isPrivate(types: ["public.utf8-plain-text"]))
    }

    func testImageOnlyPasteboard() {
        XCTAssertTrue(ClipboardHistory.isImageOnly(types: ["public.png"]))
        XCTAssertTrue(ClipboardHistory.isImageOnly(types: ["public.tiff", "public.png"]))
        XCTAssertFalse(ClipboardHistory.isImageOnly(types: ["public.png", "public.html"]))
        XCTAssertFalse(ClipboardHistory.isImageOnly(types: ["public.utf8-plain-text"]))
    }

    func testScreenshotNames() {
        XCTAssertTrue(ScreenshotFilter.isScreenshot(fileName: "Snímka obrazovky 1.png", marked: false))
        XCTAssertTrue(ScreenshotFilter.isScreenshot(fileName: "Screenshot 1.png", marked: false))
        XCTAssertTrue(ScreenshotFilter.isScreenshot(fileName: "lubovolne.png", marked: true))
        XCTAssertFalse(ScreenshotFilter.isScreenshot(fileName: "foto.png", marked: false))
        XCTAssertFalse(ScreenshotFilter.isScreenshot(fileName: "Screenshot.txt", marked: true))
        XCTAssertFalse(ScreenshotFilter.isScreenshot(fileName: ".Screenshot 1.png", marked: true))
    }
}
