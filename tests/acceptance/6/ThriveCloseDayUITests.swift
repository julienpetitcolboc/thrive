// Acceptance tests for issue #6 (UI level): closing the day, its summary, both carry-over choices,
// the read-only closed day, persistence after relaunch and the VoiceOver summary.
// Run by xcodebuild test on the macOS CI runner.
//
// UI contract the app must provide:
//   - an open day shows a "Fermer la journée" button with identifier "close-day-button";
//   - closing with unfinished tasks offers "Décaler à demain" ("close-day-tomorrow") and
//     "Mettre dans Plus tard" ("close-day-later");
//   - after closing, "day-summary" (label for VoiceOver) shows "summary-completed",
//     "summary-total" and "summary-postponed"; the add form, the timeline toggles and the close
//     button are gone (read-only);
//   - the summary survives a relaunch;
//   - the "later" choice puts the unfinished tasks in the Plus tard rows "later-task-<title>".
import XCTest

final class ThriveCloseDayUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch(reset: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = reset ? ["--uitest-reset"] : []
        app.launch()
        return app
    }

    private func addTask(_ app: XCUIApplication, title: String, minutes: String) {
        let titleField = app.textFields["task-title-field"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 10), "missing title field")
        titleField.tap()
        titleField.typeText(title)

        let durationField = app.textFields["task-duration-field"]
        durationField.tap()
        durationField.typeText(minutes)

        let add = app.buttons["add-task-button"]
        XCTAssertTrue(add.waitForExistence(timeout: 5), "missing add button")
        add.tap()
    }

    private func reveal(_ app: XCUIApplication, _ element: XCUIElement) {
        var attempts = 0
        while !element.isHittable && attempts < 6 {
            app.swipeUp()
            attempts += 1
        }
    }

    private func closeDay(_ app: XCUIApplication, choice: String) {
        let close = app.buttons["close-day-button"]
        XCTAssertTrue(close.waitForExistence(timeout: 10), "missing close-day button")
        close.tap()
        let choiceButton = app.buttons[choice]
        XCTAssertTrue(choiceButton.waitForExistence(timeout: 5), "missing choice \(choice)")
        choiceButton.tap()
    }

    private func summary(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["day-summary"]
    }

    func testCloseDayTomorrowShowsSummaryReadOnlyAndPersists() {
        let app = launch()
        addTask(app, title: "Fait", minutes: "45")
        addTask(app, title: "Lire", minutes: "30")
        addTask(app, title: "Sport", minutes: "60")

        let done = app.buttons["timeline-toggle-Fait"]
        XCTAssertTrue(done.waitForExistence(timeout: 10), "missing done toggle")
        reveal(app, done)
        done.tap()

        closeDay(app, choice: "Décaler à demain")

        let summaryElement = summary(app)
        XCTAssertTrue(summaryElement.waitForExistence(timeout: 10), "no day summary")
        XCTAssertTrue(app.descendants(matching: .any)["summary-completed"].label.contains("1"))
        XCTAssertTrue(app.descendants(matching: .any)["summary-total"].label.contains("135"))
        XCTAssertTrue(app.descendants(matching: .any)["summary-postponed"].label.contains("2"))
        XCTAssertTrue(summaryElement.label.contains("1"))
        XCTAssertTrue(summaryElement.label.contains("135"))
        XCTAssertTrue(summaryElement.label.contains("Lire"))
        XCTAssertTrue(summaryElement.label.contains("Sport"))

        XCTAssertFalse(app.textFields["task-title-field"].exists, "the closed day still has the add form")
        XCTAssertFalse(app.buttons["add-task-button"].exists, "the closed day still has the add button")
        XCTAssertFalse(app.buttons["close-day-button"].exists, "the closed day can be closed again")

        app.terminate()
        let relaunched = launch(reset: false)
        XCTAssertTrue(summary(relaunched).waitForExistence(timeout: 10), "the closed state did not persist")
        XCTAssertFalse(relaunched.textFields["task-title-field"].exists, "the relaunched closed day is editable")
    }

    func testCloseDayLaterMovesUnfinishedToPlusTard() {
        let app = launch()
        addTask(app, title: "Fait", minutes: "45")
        addTask(app, title: "Lire", minutes: "30")
        addTask(app, title: "Sport", minutes: "60")

        let done = app.buttons["timeline-toggle-Fait"]
        XCTAssertTrue(done.waitForExistence(timeout: 10), "missing done toggle")
        reveal(app, done)
        done.tap()

        closeDay(app, choice: "Mettre dans Plus tard")

        XCTAssertTrue(summary(app).waitForExistence(timeout: 10), "no day summary")
        XCTAssertTrue(app.staticTexts["Plus tard"].waitForExistence(timeout: 5), "no Plus tard heading")
        XCTAssertTrue(
            app.descendants(matching: .any)["later-task-Lire"].waitForExistence(timeout: 5),
            "Lire is not in Plus tard"
        )
        XCTAssertTrue(
            app.descendants(matching: .any)["later-task-Sport"].waitForExistence(timeout: 5),
            "Sport is not in Plus tard"
        )
        XCTAssertFalse(app.textFields["task-title-field"].exists, "the closed day still has the add form")
    }
}
