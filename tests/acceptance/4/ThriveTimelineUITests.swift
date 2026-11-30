// Acceptance tests for issue #4 (UI level): the vertical day timeline, its proportional blocks and
// hour marks, checking a task, scrolling many tasks, VoiceOver labels, and horizontal overflow.
// Run by xcodebuild test on the macOS CI runner.
//
// UI contract the app must provide:
//   - "Aujourd'hui" and the existing add form (task-title-field, task-duration-field, add-task-button)
//     stay available; the task title remains a static text (the #3 acceptance tests rely on it);
//   - each timeline block is an element with identifier "timeline-block-<title>", its frame height is
//     the block height (proportional to the duration), and its accessibility label carries the title,
//     the duration and the state;
//   - a button "timeline-toggle-<title>" toggles done; the remaining time is a static text with
//     identifier "timeline-remaining";
//   - hour labels are static texts "08:00", "09:00", ...;
//   - "--uitest-reset" empties the store; "--uitest-seed" adds 20 tasks "Tâche 01".."Tâche 20",
//     30 minutes each, starting at 08:00, for the scrolling test.
import XCTest

final class ThriveTimelineUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch(seed: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--uitest-reset"] + (seed ? ["--uitest-seed"] : [])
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

    private func block(_ app: XCUIApplication, _ title: String) -> XCUIElement {
        app.descendants(matching: .any)["timeline-block-\(title)"]
    }

    private func reveal(_ app: XCUIApplication, _ element: XCUIElement) {
        var attempts = 0
        while !element.isHittable && attempts < 8 {
            app.swipeUp()
            attempts += 1
        }
    }

    func testBlocksAreProportionalAndHourMarksAppear() {
        let app = launch()
        addTask(app, title: "Court", minutes: "30")
        addTask(app, title: "Long", minutes: "120")

        let court = block(app, "Court")
        let long = block(app, "Long")
        XCTAssertTrue(court.waitForExistence(timeout: 10), "no block for Court")
        XCTAssertTrue(long.waitForExistence(timeout: 10), "no block for Long")
        reveal(app, long)

        XCTAssertGreaterThan(court.frame.height, 0)
        XCTAssertGreaterThan(long.frame.height, 0)
        XCTAssertEqual(long.frame.height / court.frame.height, 4, accuracy: 0.2)
        XCTAssertLessThan(court.frame.minY, long.frame.minY)

        XCTAssertTrue(app.staticTexts["08:00"].exists, "no 08:00 hour mark")
        XCTAssertTrue(app.staticTexts["09:00"].exists, "no 09:00 hour mark")
        XCTAssertTrue(app.staticTexts["10:00"].exists, "no 10:00 hour mark")
    }

    func testCheckingATaskShowsDoneAndReducesRemainingTime() {
        let app = launch()
        addTask(app, title: "Réviser", minutes: "45")

        let task = block(app, "Réviser")
        XCTAssertTrue(task.waitForExistence(timeout: 10), "no block for Réviser")
        XCTAssertTrue(task.label.contains("Réviser"))
        XCTAssertTrue(task.label.contains("45"))
        XCTAssertTrue(task.label.contains("à faire"))

        let remaining = app.staticTexts["timeline-remaining"]
        XCTAssertTrue(remaining.waitForExistence(timeout: 5), "no remaining time")
        XCTAssertTrue(remaining.label.contains("45"), "remaining time: \(remaining.label)")

        let toggle = app.buttons["timeline-toggle-Réviser"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5), "no toggle for Réviser")
        reveal(app, toggle)
        toggle.tap()

        let checked = block(app, "Réviser")
        XCTAssertTrue(checked.label.contains("terminée"), "block label: \(checked.label)")
        XCTAssertTrue(remaining.label.contains("0"), "remaining time after check: \(remaining.label)")
    }

    func testManyTasksScrollWithoutOverlap() {
        let app = launch(seed: true)
        let last = block(app, "Tâche 20")
        XCTAssertTrue(last.waitForExistence(timeout: 10), "the seeded tasks are not shown")
        reveal(app, last)
        XCTAssertTrue(last.isHittable, "the last block is not reachable by scrolling")

        let blocks = app
            .descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline-block-"))
            .allElementsBoundByIndex
        let frames = blocks.map(\.frame).filter { $0.height > 0 && $0.width > 0 }.sorted { $0.minY < $1.minY }
        for (first, second) in zip(frames, frames.dropFirst()) {
            XCTAssertGreaterThanOrEqual(second.minY, first.maxY - 0.5, "two timeline blocks overlap")
        }
    }

    func testVoiceOverLabelsAndNoHorizontalOverflow() {
        let app = launch()
        addTask(app, title: "Réviser", minutes: "45")
        addTask(app, title: "Lire", minutes: "60")

        let reviser = block(app, "Réviser")
        XCTAssertTrue(reviser.waitForExistence(timeout: 10), "no block for Réviser")
        XCTAssertTrue(reviser.label.contains("Réviser"))
        XCTAssertTrue(reviser.label.contains("45"))
        XCTAssertTrue(reviser.label.contains("à faire"))

        let blocks = app
            .descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline-block-"))
            .allElementsBoundByIndex
        XCTAssertGreaterThanOrEqual(blocks.count, 2, "the timeline blocks are missing")

        let window = app.windows.firstMatch.frame
        for element in blocks where element.frame.height > 0 {
            XCTAssertTrue(element.label.contains("minutes"), "block label: \(element.label)")
            XCTAssertLessThanOrEqual(element.frame.maxX, window.maxX + 0.5, "block overflows on the right")
            XCTAssertGreaterThanOrEqual(element.frame.minX, window.minX - 0.5, "block overflows on the left")
        }
    }
}
