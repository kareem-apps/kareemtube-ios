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

    func testSaveDirectVideo() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let link = app.textFields["Direct video or audio link"]
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        link.tap()
        link.typeText("https://raw.githubusercontent.com/kareem-apps/kareemtube-ios/main/ios/KareemTubeUITests/fixture.mp4")
        app.buttons["Download"].tap()
        guard app.staticTexts["File saved."].waitForExistence(timeout: 45) else {
            XCTFail("Download did not save. Visible labels: " + app.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " | "))
            return
        }
        let file = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "fixture-")).firstMatch
        XCTAssertTrue(file.exists)
        app.terminate()
        app.launch()
        XCTAssertTrue(file.waitForExistence(timeout: 10))
    }
}
