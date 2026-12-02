import XCTest

final class DownloadFlowTests: XCTestCase {
    func testLaunchAndRejectInvalidLink() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.navigationBars["KareemTube"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["No downloads yet"].exists)
        let download = app.buttons["Download"]
        XCTAssertFalse(download.isEnabled)
        let link = app.textFields["Direct video or audio link"]
        link.tap()
        link.typeText("bad-link")
        download.tap()
        XCTAssertTrue(app.staticTexts["Enter a direct HTTPS media link."].waitForExistence(timeout: 5))
    }
}
