// Acceptance tests for issue #4 (unit level): the pure day timeline.
// Part of the ThriveTests target; run by xcodebuild test on the macOS CI runner.
//
// Contract the app must provide (module Thrive):
//   struct TaskItem: Codable, Identifiable, Equatable {
//       let id: UUID, title: String, durationMinutes: Int, createdAt: Date
//       var isDone: Bool
//   }
//   TaskStore: func toggleDone(id: UUID), func remainingMinutes(on: Date, calendar: Calendar = .current) -> Int
//   struct TimelineBlock: Identifiable, Equatable {
//       let id: UUID, title: String, durationMinutes: Int, isDone: Bool
//       let startMinute: Int, top: CGFloat, height: CGFloat
//       var accessibilityLabel: String   // title, duration, "à faire" or "terminée"
//   }
//   struct TimelineHourMark: Equatable { let minute: Int, label: String, offset: CGFloat }
//   enum TimelineLayout {
//       static func blocks(for tasks: [TaskItem], startingAt startMinute: Int = 8 * 60) -> [TimelineBlock]
//       static func hourMarks(for blocks: [TimelineBlock]) -> [TimelineHourMark]
//   }
// Blocks are in createdAt order, heights are proportional to durationMinutes, tops are contiguous
// (no overlap), and the hour marks cover the day from the first block start to the last block end.
import XCTest
@testable import Thrive

final class ThriveTimelineTests: XCTestCase {
    private let day = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeDefaults() -> UserDefaults {
        let suite = "ThriveTimeline-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    private func makeStore(_ specs: [(String, Int)]) throws -> TaskStore {
        let store = TaskStore(defaults: makeDefaults())
        for (index, spec) in specs.enumerated() {
            try store.add(
                title: spec.0,
                durationMinutes: spec.1,
                now: day.addingTimeInterval(Double(index) * 60)
            )
        }
        return store
    }

    func testBlocksFollowTheDayAndAreProportionalToDuration() throws {
        let store = try makeStore([("Court", 30), ("Long", 120), ("Moyen", 60)])
        let blocks = TimelineLayout.blocks(for: store.tasks(on: day))

        XCTAssertEqual(blocks.map(\.title), ["Court", "Long", "Moyen"])
        XCTAssertEqual(blocks[0].startMinute, 8 * 60)
        XCTAssertEqual(blocks[1].startMinute, 8 * 60 + 30)
        XCTAssertEqual(blocks[2].startMinute, 8 * 60 + 150)

        XCTAssertEqual(blocks[1].height / blocks[0].height, 4, accuracy: 0.001)
        XCTAssertEqual(blocks[2].height / blocks[0].height, 2, accuracy: 0.001)

        for (first, second) in zip(blocks, blocks.dropFirst()) {
            XCTAssertEqual(second.top, first.top + first.height, accuracy: 0.001)
            XCTAssertGreaterThanOrEqual(second.top, first.top + first.height - 0.001)
        }
    }

    func testHourMarksCoverTheDay() throws {
        let store = try makeStore([("Long", 120)])
        let blocks = TimelineLayout.blocks(for: store.tasks(on: day))
        let marks = TimelineLayout.hourMarks(for: blocks)

        XCTAssertEqual(marks.map(\.label), ["08:00", "09:00", "10:00"])
        XCTAssertEqual(marks.map(\.minute), [8 * 60, 9 * 60, 10 * 60])
        XCTAssertLessThan(marks[0].offset, marks[1].offset)
        XCTAssertLessThan(marks[1].offset, marks[2].offset)
    }

    func testCheckingATaskReducesTheRemainingTimeAndPersists() throws {
        let defaults = makeDefaults()
        let store = TaskStore(defaults: defaults)
        try store.add(title: "Réviser", durationMinutes: 45, now: day)
        try store.add(title: "Lire", durationMinutes: 60, now: day.addingTimeInterval(60))

        XCTAssertEqual(store.remainingMinutes(on: day), 105)
        let task = store.tasks.first { $0.title == "Réviser" }!
        store.toggleDone(id: task.id)

        let checked = store.tasks.first { $0.id == task.id }!
        XCTAssertTrue(checked.isDone)
        XCTAssertEqual(store.remainingMinutes(on: day), 60)

        let blocks = TimelineLayout.blocks(for: store.tasks(on: day))
        XCTAssertTrue(blocks.first { $0.title == "Réviser" }!.isDone)

        let reopened = TaskStore(defaults: defaults)
        XCTAssertTrue(reopened.tasks.first { $0.id == task.id }!.isDone)
    }

    func testManyTasksDoNotOverlap() throws {
        let specs = (1...20).map { ("Tâche \($0)", 30) }
        let store = try makeStore(specs)
        let blocks = TimelineLayout.blocks(for: store.tasks(on: day))

        XCTAssertEqual(blocks.count, 20)
        for (first, second) in zip(blocks, blocks.dropFirst()) {
            XCTAssertGreaterThanOrEqual(second.top, first.top + first.height - 0.001)
        }
        XCTAssertGreaterThan(blocks.last!.top + blocks.last!.height, blocks.first!.height)
    }

    func testBlockLabelCarriesTitleDurationAndState() throws {
        let store = try makeStore([("Réviser", 45)])
        let task = store.tasks.first!
        var block = TimelineLayout.blocks(for: store.tasks(on: day)).first!

        XCTAssertTrue(block.accessibilityLabel.contains("Réviser"))
        XCTAssertTrue(block.accessibilityLabel.contains("45"))
        XCTAssertTrue(block.accessibilityLabel.contains("à faire"))

        store.toggleDone(id: task.id)
        block = TimelineLayout.blocks(for: store.tasks(on: day)).first!
        XCTAssertTrue(block.accessibilityLabel.contains("terminée"))
    }
}
