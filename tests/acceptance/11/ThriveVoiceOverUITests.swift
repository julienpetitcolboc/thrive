// Acceptance tests for issue #11 (UI level): every task and the capacity gauge must announce a
// complete VoiceOver label, without repetition, and the reading order must start with the timeline.
// Run by xcodebuild test on the macOS CI runner; screenshots are attached to the test result.
//
// UI contract the app must provide:
//   - timeline-block-<title>: the label carries the title, the duration in minutes and the state
//     ("à faire" or "terminée"), each exactly once;
//   - capacity-gauge: the label carries the planned/used minutes, the capacity and the overflow
//     state ("dépassement de N minutes" when over, an explicit no-overflow phrase otherwise);
//   - the accessibility tree reads the timeline before the capacity gauge;
//   - every assertion names the element when a label is empty, truncated or duplicated.
import XCTest

final class ThriveVoiceOverUITests: XCTestCase {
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
        XCTAssertTrue(titleField.waitForExistence(timeout: 10), "task-title-field: missing field")
        titleField.tap()
        titleField.typeText(title)

        let durationField = app.textFields["task-duration-field"]
        durationField.tap()
        durationField.typeText(minutes)

        let add = app.buttons["add-task-button"]
        XCTAssertTrue(add.waitForExistence(timeout: 5), "add-task-button: missing button")
        add.tap()
    }

    private func setCapacity(_ app: XCUIApplication, _ minutes: String) {
        let field = app.textFields["capacity-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10), "capacity-field: missing field")
        field.tap()
        field.typeText(minutes)

        let save = app.buttons["capacity-save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5), "capacity-save: missing button")
        save.tap()
    }

    private func block(_ app: XCUIApplication, _ title: String) -> XCUIElement {
        app.descendants(matching: .any)["timeline-block-\(title)"]
    }

    private func gauge(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["capacity-gauge"]
    }

    private func reveal(_ app: XCUIApplication, _ element: XCUIElement) {
        var attempts = 0
        while !element.isHittable && attempts < 6 {
            app.swipeUp()
            attempts += 1
        }
    }

    private func attachScreenshot(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func occurrences(of needle: String, in text: String) -> Int {
        text.components(separatedBy: needle).count - 1
    }

    // `allElementsBoundByIndex` is a flattened enumeration: a gauge sibling placed after the
    // TimelineView can appear before the blocks that live inside its ScrollView. VoiceOver follows
    // the accessibility tree depth-first, so the test walks the same tree.
    private func depthFirstElements(_ root: XCUIElement) -> [XCUIElement] {
        var ordered: [XCUIElement] = []
        func visit(_ element: XCUIElement) {
            for child in element.children(matching: .any).allElementsBoundByIndex {
                ordered.append(child)
                visit(child)
            }
        }
        visit(root)
        return ordered
    }

    private func labelMentionsOverflow(_ label: String, minutes: Int) -> Bool {
        let digits = "\(minutes)"
        if label.components(separatedBy: CharacterSet.decimalDigits.inverted).contains(digits) {
            return true
        }

        let formatter = NumberFormatter()
        formatter.numberStyle = .spellOut
        formatter.locale = Locale(identifier: "fr_FR")
        if let words = formatter.string(from: NSNumber(value: minutes)),
           label.range(of: words, options: .caseInsensitive) != nil {
            return true
        }
        return false
    }

    private func assertTaskLabel(
        _ label: String,
        title: String,
        minutes: Int,
        done: Bool,
        element: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let state = done ? "terminée" : "à faire"
        let normalized = label.lowercased()
        XCTAssertFalse(
            label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            "\(element): VoiceOver label is empty",
            file: file,
            line: line
        )
        XCTAssertTrue(
            label.contains(title),
            "\(element): VoiceOver label does not contain the title '\(title)': '\(label)'",
            file: file,
            line: line
        )
        XCTAssertTrue(
            label.contains("\(minutes)"),
            "\(element): VoiceOver label does not contain the duration \(minutes): '\(label)'",
            file: file,
            line: line
        )
        XCTAssertTrue(
            normalized.contains(state.lowercased()),
            "\(element): VoiceOver label does not contain the state '\(state)': '\(label)'",
            file: file,
            line: line
        )
        XCTAssertEqual(
            occurrences(of: title, in: label),
            1,
            "\(element): title '\(title)' is repeated in the VoiceOver label: '\(label)'",
            file: file,
            line: line
        )
        XCTAssertEqual(
            occurrences(of: "\(minutes)", in: label),
            1,
            "\(element): duration \(minutes) is repeated in the VoiceOver label: '\(label)'",
            file: file,
            line: line
        )
        XCTAssertEqual(
            occurrences(of: state.lowercased(), in: normalized),
            1,
            "\(element): state '\(state)' is repeated in the VoiceOver label: '\(label)'",
            file: file,
            line: line
        )
    }

    private func assertGaugeLabel(
        _ label: String,
        usedMinutes: Int,
        capacityMinutes: Int,
        overflowMinutes: Int,
        element: String = "capacity-gauge",
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let normalized = label.lowercased()
        XCTAssertFalse(
            label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            "\(element): VoiceOver label is empty",
            file: file,
            line: line
        )
        XCTAssertTrue(
            label.contains("\(usedMinutes)"),
            "\(element): VoiceOver label does not contain the planned/used minutes \(usedMinutes): '\(label)'",
            file: file,
            line: line
        )
        XCTAssertTrue(
            label.contains("\(capacityMinutes)"),
            "\(element): VoiceOver label does not contain the capacity \(capacityMinutes): '\(label)'",
            file: file,
            line: line
        )
        XCTAssertEqual(
            occurrences(of: "\(usedMinutes)", in: label),
            1,
            "\(element): planned/used minutes \(usedMinutes) are repeated in the VoiceOver label: '\(label)'",
            file: file,
            line: line
        )
        XCTAssertEqual(
            occurrences(of: "\(capacityMinutes)", in: label),
            1,
            "\(element): capacity \(capacityMinutes) is repeated in the VoiceOver label: '\(label)'",
            file: file,
            line: line
        )
        if overflowMinutes > 0 {
            XCTAssertTrue(
                normalized.contains("dépass"),
                "\(element): VoiceOver label does not state the overflow: '\(label)'",
                file: file,
                line: line
            )
            XCTAssertTrue(
                labelMentionsOverflow(label, minutes: overflowMinutes),
                "\(element): VoiceOver label does not contain the overflow \(overflowMinutes) minutes: '\(label)'",
                file: file,
                line: line
            )
        } else {
            let statesNoOverflow =
                normalized.contains("pas de dépassement")
                || normalized.contains("aucun dépassement")
                || normalized.contains("non dépass")
                || normalized.contains("pas dépass")
                || normalized.contains("capacité respectée")
                || normalized.contains("dans la capacité")
                || normalized.contains("sous la capacité")
            XCTAssertTrue(
                statesNoOverflow,
                "\(element): VoiceOver label does not state that there is no overflow: '\(label)'",
                file: file,
                line: line
            )
        }
    }

    func testTaskLabelsCarryTitleDurationAndStateWithoutRepetition() {
        let app = launch()
        attachScreenshot(app, name: "11-task-open")
        addTask(app, title: "Réviser", minutes: "45")

        let task = block(app, "Réviser")
        XCTAssertTrue(task.waitForExistence(timeout: 10), "timeline-block-Réviser: no task block")
        assertTaskLabel(task.label, title: "Réviser", minutes: 45, done: false, element: "timeline-block-Réviser")
        attachScreenshot(app, name: "11-task-a-faire")

        let toggle = app.buttons["timeline-toggle-Réviser"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5), "timeline-toggle-Réviser: missing done toggle")
        reveal(app, toggle)
        toggle.tap()

        let done = block(app, "Réviser")
        XCTAssertTrue(done.waitForExistence(timeout: 5), "timeline-block-Réviser: missing after toggle")
        assertTaskLabel(done.label, title: "Réviser", minutes: 45, done: true, element: "timeline-block-Réviser")
        attachScreenshot(app, name: "11-task-terminee")
    }

    func testGaugeLabelCarriesPlannedTimeCapacityAndOverflowState() {
        let app = launch()
        attachScreenshot(app, name: "11-gauge-default")
        setCapacity(app, "250")
        addTask(app, title: "Journée", minutes: "230")

        let fitting = gauge(app)
        XCTAssertTrue(fitting.waitForExistence(timeout: 10), "capacity-gauge: no gauge")
        assertGaugeLabel(fitting.label, usedMinutes: 230, capacityMinutes: 250, overflowMinutes: 0)
        attachScreenshot(app, name: "11-gauge-under-capacity")

        setCapacity(app, "200")
        let over = gauge(app)
        XCTAssertTrue(over.waitForExistence(timeout: 5), "capacity-gauge: missing after capacity change")
        assertGaugeLabel(over.label, usedMinutes: 230, capacityMinutes: 200, overflowMinutes: 30)
        attachScreenshot(app, name: "11-gauge-over-capacity")
    }

    func testReadingOrderPlacesTimelineBeforeGauge() {
        let app = launch()
        attachScreenshot(app, name: "11-reading-order-open")
        addTask(app, title: "Ordre", minutes: "30")

        XCTAssertTrue(block(app, "Ordre").waitForExistence(timeout: 10), "timeline-block-Ordre: no task block")
        let elements = depthFirstElements(app)
        guard let timelineIndex = elements.firstIndex(where: { $0.identifier == "timeline-block-Ordre" }) else {
            XCTFail("timeline-block-Ordre: missing from the accessibility tree")
            return
        }
        guard let gaugeIndex = elements.firstIndex(where: { $0.identifier == "capacity-gauge" }) else {
            XCTFail("capacity-gauge: missing from the accessibility tree")
            return
        }
        let relevantOrder = elements
            .map(\.identifier)
            .filter { $0 == "capacity-gauge" || $0.hasPrefix("timeline-block-") }
        XCTAssertLessThan(
            timelineIndex,
            gaugeIndex,
            "reading order: timeline-block-Ordre (index \(timelineIndex)) must be read before capacity-gauge (index \(gaugeIndex)); depth-first order: \(relevantOrder)"
        )
        attachScreenshot(app, name: "11-reading-order")
    }
}
