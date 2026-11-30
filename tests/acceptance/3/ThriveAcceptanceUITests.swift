// Acceptance tests for issue #3 (UI level): launch the SwiftUI app, add "Réviser les stats" 45 min,
// see it under "Aujourd'hui", relaunch and still see it; reject an empty title and a zero duration;
// check the VoiceOver labels. Run by xcodebuild test on the macOS CI runner.
//
// UI contract the app must provide:
//   - a "Aujourd'hui" heading;
//   - a title field  accessibilityIdentifier "task-title-field",    label "Titre de la tâche";
//   - a duration field accessibilityIdentifier "task-duration-field", label "Durée en minutes";
//   - an add button  accessibilityIdentifier "add-task-button",      label "Ajouter la tâche";
//   - a validation message accessibilityIdentifier "validation-message", with a clear French text;
//   - with launch argument --uitest-reset, the app starts with an empty store; without it, it keeps
//     the tasks saved by the previous launch.
import XCTest

final class ThriveAcceptanceUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch(reset: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = reset ? ["--uitest-reset"] : []
        app.launch()
        return app
    }

    private func field(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        let element = app.textFields[identifier]
        XCTAssertTrue(element.waitForExistence(timeout: 10), "missing field \(identifier)")
        return element
    }

    func testAddsATaskToTodayAndKeepsItAfterRelaunch() {
        let app = launch(reset: true)
        XCTAssertTrue(app.staticTexts["Aujourd'hui"].waitForExistence(timeout: 10))

        field(app, "task-title-field").tap()
        field(app, "task-title-field").typeText("Réviser les stats")
        field(app, "task-duration-field").tap()
        field(app, "task-duration-field").typeText("45")

        let add = app.buttons["add-task-button"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()

        XCTAssertTrue(
            app.staticTexts["Réviser les stats"].waitForExistence(timeout: 10),
            "the task does not appear under Aujourd'hui"
        )

        app.terminate()
        let relaunched = launch(reset: false)
        XCTAssertTrue(
            relaunched.staticTexts["Réviser les stats"].waitForExistence(timeout: 10),
            "the task did not survive the relaunch"
        )
    }

    func testRejectsAnEmptyTitleAndAZeroDuration() {
        let app = launch(reset: true)

        let add = app.buttons["add-task-button"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()

        let message = app.staticTexts["validation-message"]
        XCTAssertTrue(message.waitForExistence(timeout: 5), "no message for the empty title")
        XCTAssertTrue(message.label.lowercased().contains("titre"), "unclear title message: \(message.label)")

        field(app, "task-title-field").tap()
        field(app, "task-title-field").typeText("Lire")
        field(app, "task-duration-field").tap()
        field(app, "task-duration-field").typeText("0")
        add.tap()

        let durationMessage = app.staticTexts["validation-message"]
        XCTAssertTrue(durationMessage.waitForExistence(timeout: 5), "no message for the zero duration")
        XCTAssertTrue(
            durationMessage.label.lowercased().contains("durée"),
            "unclear duration message: \(durationMessage.label)"
        )
    }

    func testFieldsAndButtonHaveVoiceOverLabels() {
        let app = launch(reset: true)
        _ = field(app, "task-title-field")

        XCTAssertEqual(app.textFields["task-title-field"].label, "Titre de la tâche")
        XCTAssertEqual(app.textFields["task-duration-field"].label, "Durée en minutes")
        XCTAssertEqual(app.buttons["add-task-button"].label, "Ajouter la tâche")
    }
}
