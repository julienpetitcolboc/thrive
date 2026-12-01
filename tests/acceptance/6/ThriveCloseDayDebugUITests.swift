import XCTest

final class ThriveCloseDayDebugUITests: XCTestCase {
    func testDebugHierarchyAfterClose() {
        let app = XCUIApplication()
        app.launchArguments = ["--uitest-reset"]
        app.launch()

        let title = app.textFields["task-title-field"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        title.tap()
        title.typeText("Fait")
        let duration = app.textFields["task-duration-field"]
        duration.tap()
        duration.typeText("45")
        app.buttons["add-task-button"].tap()

        let close = app.buttons["close-day-button"]
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        close.tap()
        let choice = app.buttons["Décaler à demain"]
        XCTAssertTrue(choice.waitForExistence(timeout: 5))
        choice.tap()
        Thread.sleep(forTimeInterval: 1)

        print("DEBUG-HIERARCHY-START")
        print(app.debugDescription)
        print("DEBUG-HIERARCHY-END")
        print("DEBUG-STATIC-TEXTS \(app.staticTexts.allElementsBoundByIndex.map { $0.label })")
        print("DEBUG-OTHER-IDS \(app.otherElements.allElementsBoundByIndex.map { $0.identifier })")
        XCTAssertTrue(true)
    }
}
