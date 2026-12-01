// Acceptance test for issue #12: every accessibility identifier the app declares must stay
// reachable from the root of the accessibility tree on the main screens.
// An ancestor that collapses its children (.accessibilityElement(children: .ignore) or .combine)
// removes the descendants from the tree; this guard then fails and names every identifier it can no
// longer find. Run by xcodebuild test on the macOS CI runner.
//
// UI contract the app must provide: every identifier declared in Thrive/ContentView.swift and
// Thrive/TimelineView.swift is reachable from the root in the states listed in Stage.identifiers.
// check.sh fails when an identifier declared in Thrive/ is missing from this test.
import XCTest

final class ThriveAccessibilityGuardUITests: XCTestCase {
    private enum Stage: String {
        case open
        case validation
        case tasks
        case overflow
        case choices
        case closed
        case later

        var identifiers: [String] {
            switch self {
            case .open:
                return [
                    "today-title",
                    "task-title-field",
                    "task-duration-field",
                    "add-task-button",
                    "capacity-gauge",
                    "capacity-field",
                    "capacity-save",
                    "close-day-button",
                    "timeline-remaining",
                ]
            case .validation:
                return ["validation-message"]
            case .tasks:
                return ["timeline-hour-", "timeline-block-", "timeline-toggle-"]
            case .overflow:
                return [
                    "capacity-overflow",
                    "capacity-choice-postpone",
                    "capacity-choice-remove",
                    "capacity-choice-cancel",
                ]
            case .choices:
                return ["close-day-tomorrow", "close-day-later"]
            case .closed:
                return [
                    "closed-day",
                    "day-summary",
                    "summary-completed",
                    "summary-total",
                    "summary-postponed",
                ]
            case .later:
                return ["later-task-"]
            }
        }
    }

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

    private func reveal(_ app: XCUIApplication, _ element: XCUIElement) {
        var attempts = 0
        while !element.isHittable && attempts < 6 {
            app.swipeUp()
            attempts += 1
        }
    }

    // Every identifier is looked up from the application root. An identifier ending in "-" is the
    // fixed prefix of a row built from a task title or an hour mark, so at least one match proves it
    // is reachable.
    private func missingIdentifiers(_ identifiers: [String], in app: XCUIApplication) -> [String] {
        identifiers.filter { identifier in
            if identifier.hasSuffix("-") {
                let matches = app
                    .descendants(matching: .any)
                    .matching(NSPredicate(format: "identifier BEGINSWITH %@", identifier))
                return matches.count == 0
            }
            return !app.descendants(matching: .any)[identifier].exists
        }
    }

    private func assertReachable(_ stage: Stage, in app: XCUIApplication) {
        let missing = missingIdentifiers(stage.identifiers, in: app)
        XCTAssertTrue(
            missing.isEmpty,
            "\(stage.rawValue): identifiers hidden from the accessibility root: \(missing.joined(separator: ", "))"
        )
    }

    func testEveryDeclaredIdentifierIsReachableFromTheRoot() {
        let app = launch()
        XCTAssertTrue(
            app.descendants(matching: .any)["today-title"].waitForExistence(timeout: 10),
            "the open day did not appear"
        )
        assertReachable(.open, in: app)

        app.buttons["add-task-button"].tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["validation-message"].waitForExistence(timeout: 5),
            "the validation message did not appear"
        )
        assertReachable(.validation, in: app)

        addTask(app, title: "Fait", minutes: "45")
        addTask(app, title: "Lire", minutes: "30")
        XCTAssertTrue(
            app.descendants(matching: .any)["timeline-block-Fait"].waitForExistence(timeout: 10),
            "the timeline block did not appear"
        )
        assertReachable(.tasks, in: app)

        setCapacity(app, "30")
        XCTAssertTrue(
            app.descendants(matching: .any)["capacity-overflow"].waitForExistence(timeout: 10),
            "the overflow prompt did not appear"
        )
        assertReachable(.overflow, in: app)

        let close = app.buttons["close-day-button"]
        reveal(app, close)
        XCTAssertTrue(close.waitForExistence(timeout: 5), "missing close-day button")
        close.tap()
        XCTAssertTrue(
            app.buttons["close-day-later"].waitForExistence(timeout: 5),
            "the close-day choices did not appear"
        )
        assertReachable(.choices, in: app)

        app.buttons["close-day-later"].tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["day-summary"].waitForExistence(timeout: 10),
            "the closed-day summary did not appear"
        )
        assertReachable(.closed, in: app)
        assertReachable(.later, in: app)
    }

    func testUnreachableIdentifiersAreReportedByName() {
        let app = launch()
        XCTAssertTrue(
            app.descendants(matching: .any)["today-title"].waitForExistence(timeout: 10),
            "the open day did not appear"
        )

        // The summary is absent before the day is closed. An ancestor that masks its children
        // produces the same absence in the tree; the guard must name every lost identifier.
        let missing = missingIdentifiers(["day-summary", "summary-total"], in: app)
        XCTAssertEqual(
            missing,
            ["day-summary", "summary-total"],
            "an unreachable identifier must be reported by name"
        )
    }
}
