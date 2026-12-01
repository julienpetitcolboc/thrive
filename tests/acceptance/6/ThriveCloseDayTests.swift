// Acceptance tests for issue #6 (unit level): closing the day, its summary and the two ways to
// carry unfinished tasks over. Part of the ThriveTests target; run on the macOS CI runner.
//
// Contract the app must provide (module Thrive):
//   enum DayCloseChoice: String, Codable { case tomorrow, later }
//   struct DayClosure: Codable, Equatable {
//       date: Date, completedCount: Int, totalMinutes: Int, postponedTitles: [String],
//       choice: DayCloseChoice, closedAt: Date, accessibilityLabel: String
//   }
//   TaskStore:
//     func closeDay(on:choice:now:calendar:) throws -> DayClosure   idempotent for a closed day
//     func closure(on:calendar:) -> DayClosure?
//     func isClosed(on:calendar:) -> Bool
//   TaskValidationError.dayClosed, message containing "fermée"
//   add() refuses a closed day; toggleDone() on a closed day changes nothing.
// "Tomorrow" moves unfinished tasks to the next day; "later" puts them in the Plus tard list.
// Every task stays exactly once; the closed day keeps only its completed tasks.
import XCTest
@testable import Thrive

final class ThriveCloseDayTests: XCTestCase {
    private let day = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeDefaults() -> UserDefaults {
        let suite = "ThriveCloseDay-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    private func makeStoreWithThreeTasks() throws -> (TaskStore, UserDefaults) {
        let defaults = makeDefaults()
        let store = TaskStore(defaults: defaults)
        try store.add(title: "Fait", durationMinutes: 45, now: day)
        try store.add(title: "Lire", durationMinutes: 30, now: day.addingTimeInterval(60))
        try store.add(title: "Sport", durationMinutes: 60, now: day.addingTimeInterval(120))
        let done = store.tasks.first { $0.title == "Fait" }!
        store.toggleDone(id: done.id)
        return (store, defaults)
    }

    func testSummaryCountsDoneTasksTotalTimeAndPostponed() throws {
        let (store, _) = try makeStoreWithThreeTasks()
        let closure = try store.closeDay(on: day, choice: .tomorrow, now: day)

        XCTAssertEqual(closure.completedCount, 1)
        XCTAssertEqual(closure.totalMinutes, 135)
        XCTAssertEqual(Set(closure.postponedTitles), Set(["Lire", "Sport"]))
        XCTAssertEqual(closure.choice, .tomorrow)
        XCTAssertTrue(Calendar.current.isDate(closure.date, inSameDayAs: day))
        XCTAssertTrue(store.isClosed(on: day))
        XCTAssertEqual(store.closure(on: day)?.totalMinutes, 135)
    }

    func testCloseDayTomorrowMovesUnfinishedWithoutDuplicates() throws {
        let (store, _) = try makeStoreWithThreeTasks()
        _ = try store.closeDay(on: day, choice: .tomorrow, now: day)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: day)!

        XCTAssertEqual(store.tasks.count, 3)
        XCTAssertEqual(Set(store.tasks.map(\.id)).count, 3)
        XCTAssertEqual(store.tasks(on: day).map(\.title), ["Fait"])
        XCTAssertEqual(Set(store.tasks(on: tomorrow).map(\.title)), Set(["Lire", "Sport"]))
        XCTAssertTrue(store.tasks(on: tomorrow).allSatisfy { !$0.isLater })
        XCTAssertTrue(store.laterTasks.isEmpty)

        // closing the same day again is idempotent: nothing is moved or duplicated
        _ = try store.closeDay(on: day, choice: .later, now: day)
        XCTAssertEqual(store.tasks.count, 3)
        XCTAssertEqual(Set(store.tasks(on: tomorrow).map(\.title)), Set(["Lire", "Sport"]))
        XCTAssertTrue(store.laterTasks.isEmpty)
    }

    func testCloseDayLaterMovesUnfinishedAndLeavesTomorrowEmpty() throws {
        let (store, _) = try makeStoreWithThreeTasks()
        let closure = try store.closeDay(on: day, choice: .later, now: day)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: day)!

        XCTAssertEqual(closure.choice, .later)
        XCTAssertEqual(store.tasks(on: day).map(\.title), ["Fait"])
        XCTAssertEqual(Set(store.laterTasks.map(\.title)), Set(["Lire", "Sport"]))
        XCTAssertTrue(store.tasks(on: tomorrow).isEmpty)
        XCTAssertEqual(store.tasks.count, 3)
        XCTAssertEqual(Set(store.tasks.map(\.id)).count, 3)

        _ = try store.closeDay(on: day, choice: .tomorrow, now: day)
        XCTAssertEqual(store.tasks.count, 3)
        XCTAssertEqual(Set(store.laterTasks.map(\.title)), Set(["Lire", "Sport"]))
        XCTAssertTrue(store.tasks(on: tomorrow).isEmpty)
    }

    func testClosedDayIsReadOnlyAndPersists() throws {
        let (store, defaults) = try makeStoreWithThreeTasks()
        _ = try store.closeDay(on: day, choice: .later, now: day)

        XCTAssertThrowsError(try store.add(title: "Nouveau", durationMinutes: 10, now: day)) { error in
            XCTAssertEqual(error as? TaskValidationError, .dayClosed)
            XCTAssertTrue(error.localizedDescription.lowercased().contains("fermée"))
        }
        let done = store.tasks(on: day).first { $0.title == "Fait" }!
        store.toggleDone(id: done.id)
        XCTAssertTrue(store.tasks(on: day).first { $0.id == done.id }!.isDone)

        let reopened = TaskStore(defaults: defaults)
        XCTAssertTrue(reopened.isClosed(on: day))
        XCTAssertEqual(reopened.closure(on: day)?.completedCount, 1)
        XCTAssertEqual(reopened.closure(on: day)?.totalMinutes, 135)
        XCTAssertEqual(Set(reopened.laterTasks.map(\.title)), Set(["Lire", "Sport"]))
    }

    func testClosureAccessibilityLabelDescribesTheSummary() throws {
        let (store, _) = try makeStoreWithThreeTasks()
        let closure = try store.closeDay(on: day, choice: .tomorrow, now: day)
        let label = closure.accessibilityLabel

        XCTAssertTrue(label.contains("1"))
        XCTAssertTrue(label.contains("135"))
        XCTAssertTrue(label.contains("Lire"))
        XCTAssertTrue(label.contains("Sport"))
        XCTAssertTrue(label.lowercased().contains("bilan"))
    }
}
