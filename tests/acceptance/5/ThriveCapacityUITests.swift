// Acceptance tests for issue #5 (UI level): the capacity gauge, its overflow choices and "Plus tard".
// Run by xcodebuild test on the macOS CI runner.
//
// UI contract the app must provide:
//   - a gauge element with identifier "capacity-gauge" whose accessibility label carries the used
//     minutes, the capacity and the rounded percentage; the default capacity is 240 minutes;
//   - a capacity field "capacity-field" (empty, new value typed) and a save button "capacity-save";
//   - when over capacity, an element "capacity-overflow" with the three buttons:
//       "capacity-choice-postpone"  label "Décaler à demain"
//       "capacity-choice-remove"    label "Retirer de la journée"
//       "capacity-choice-cancel"    label "Annuler"
//   - postpone removes the task from today; remove puts it in the "Plus tard" section, with rows
//     identified "later-task-<title>" under a "Plus tard" title; cancel hides the overflow prompt and
//     keeps the tasks and the gauge unchanged.
import XCTest

final class ThriveCapacityUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--uitest-reset"]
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

    private func setCapacity(_ app: XCUIApplication, _ minutes: String) {
        let field = app.textFields["capacity-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10), "missing capacity field")
        field.tap()
        field.typeText(minutes)
        let save = app.buttons["capacity-save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5), "missing capacity save button")
        save.tap()
    }

    private func gauge(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["capacity-gauge"]
    }

    private func overflow(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["capacity-overflow"]
    }

    func testGaugeShows92PercentWith250CapacityAnd230Minutes() {
        let app = launch()
        setCapacity(app, "250")
        addTask(app, title: "Journée", minutes: "230")

        let gauge = gauge(app)
        XCTAssertTrue(gauge.waitForExistence(timeout: 10), "no capacity gauge")
        XCTAssertTrue(gauge.label.contains("92"), "gauge label: \(gauge.label)")
        XCTAssertFalse(overflow(app).exists, "a fitting day is shown as overflowing")
        XCTAssertTrue(app.staticTexts["Aujourd'hui"].exists)
    }

    func testOverflowOffersTheThreeChoicesAndPostpone() {
        let app = launch()
        setCapacity(app, "250")
        addTask(app, title: "Journée", minutes: "230")
        addTask(app, title: "Soirée", minutes: "60")

        XCTAssertTrue(overflow(app).waitForExistence(timeout: 10), "no overflow prompt")
        let postpone = app.buttons["capacity-choice-postpone"]
        let remove = app.buttons["capacity-choice-remove"]
        let cancel = app.buttons["capacity-choice-cancel"]
        XCTAssertTrue(postpone.waitForExistence(timeout: 5))
        XCTAssertTrue(remove.exists)
        XCTAssertTrue(cancel.exists)
        XCTAssertEqual(postpone.label, "Décaler à demain")
        XCTAssertEqual(remove.label, "Retirer de la journée")
        XCTAssertEqual(cancel.label, "Annuler")

        postpone.tap()
        XCTAssertTrue(gauge(app).label.contains("92"), "gauge after postpone: \(gauge(app).label)")
        XCTAssertFalse(overflow(app).exists, "the overflow prompt remains after postpone")
        XCTAssertFalse(app.descendants(matching: .any)["timeline-block-Soirée"].exists, "the task is still in today")
    }

    func testRemoveFromDayMovesTheTaskToLater() {
        let app = launch()
        setCapacity(app, "250")
        addTask(app, title: "Journée", minutes: "230")
        addTask(app, title: "Soirée", minutes: "60")

        let remove = app.buttons["capacity-choice-remove"]
        XCTAssertTrue(remove.waitForExistence(timeout: 10), "no remove choice")
        remove.tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["later-task-Soirée"].waitForExistence(timeout: 10),
            "the removed task is not in Plus tard"
        )
        XCTAssertTrue(app.staticTexts["Plus tard"].exists, "no Plus tard heading")
        XCTAssertTrue(gauge(app).label.contains("92"), "gauge after remove: \(gauge(app).label)")
        XCTAssertFalse(app.descendants(matching: .any)["timeline-block-Soirée"].exists, "the task is still in today")
    }

    func testChangingCapacityRecalculatesAndCancelKeepsTheDay() {
        let app = launch()
        setCapacity(app, "250")
        addTask(app, title: "Journée", minutes: "230")
        addTask(app, title: "Soirée", minutes: "60")
        XCTAssertTrue(overflow(app).waitForExistence(timeout: 10), "no overflow prompt")

        setCapacity(app, "400")
        XCTAssertTrue(gauge(app).label.contains("73"), "gauge after raising capacity: \(gauge(app).label)")
        XCTAssertFalse(overflow(app).exists, "the overflow prompt remains at 400 minutes")

        setCapacity(app, "200")
        XCTAssertTrue(gauge(app).label.contains("145"), "gauge after lowering capacity: \(gauge(app).label)")
        XCTAssertTrue(overflow(app).waitForExistence(timeout: 5), "no overflow prompt at 200 minutes")

        let cancel = app.buttons["capacity-choice-cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        cancel.tap()
        XCTAssertFalse(overflow(app).exists, "cancel does not hide the overflow prompt")
        XCTAssertTrue(gauge(app).label.contains("145"), "cancel changed the gauge")
        XCTAssertTrue(
            app.descendants(matching: .any)["timeline-block-Soirée"].exists,
            "cancel removed the task from today"
        )
    }
}
