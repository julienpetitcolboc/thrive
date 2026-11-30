// Acceptance tests for issue #3 (unit level): the persisted task store and its validation.
// Part of the ThriveTests target; run by xcodebuild test on the macOS CI runner.
//
// Contract the app must provide (module Thrive):
//   struct TaskItem: Codable, Identifiable, Equatable { id: UUID, title: String, durationMinutes: Int, createdAt: Date }
//   enum TaskValidationError: Error, Equatable, LocalizedError { case emptyTitle, invalidDuration }
//       emptyTitle.localizedDescription contains "titre"; invalidDuration.localizedDescription contains "durée"
//   final class TaskStore: ObservableObject {
//       init(defaults: UserDefaults = .standard)
//       private(set) var tasks: [TaskItem]
//       func add(title: String, durationMinutes: Int, now: Date = Date()) throws
//       func tasks(on day: Date, calendar: Calendar = .current) -> [TaskItem]
//   }
// A store reopened with the same UserDefaults sees the tasks again.
import XCTest
@testable import Thrive

final class ThriveAcceptanceTests: XCTestCase {
    private func makeDefaults() -> UserDefaults {
        let suite = "ThriveAcceptance-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    func testAddsTaskToTodayAndReloadsItFromUserDefaults() throws {
        let defaults = makeDefaults()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let store = TaskStore(defaults: defaults)

        try store.add(title: "Réviser les stats", durationMinutes: 45, now: now)

        XCTAssertEqual(store.tasks.count, 1)
        XCTAssertEqual(store.tasks.first?.title, "Réviser les stats")
        XCTAssertEqual(store.tasks.first?.durationMinutes, 45)
        XCTAssertEqual(store.tasks(on: now).map(\.title), ["Réviser les stats"])

        let relaunched = TaskStore(defaults: defaults)
        XCTAssertEqual(relaunched.tasks(on: now).map(\.title), ["Réviser les stats"])
        XCTAssertEqual(relaunched.tasks.first?.durationMinutes, 45)
    }

    func testRejectsAnEmptyTitleWithAClearMessage() {
        let store = TaskStore(defaults: makeDefaults())

        XCTAssertThrowsError(try store.add(title: "   ", durationMinutes: 45)) { error in
            XCTAssertEqual(error as? TaskValidationError, .emptyTitle)
            XCTAssertTrue(
                error.localizedDescription.lowercased().contains("titre"),
                "the message must say the title is required, got: \(error.localizedDescription)"
            )
        }
        XCTAssertTrue(store.tasks.isEmpty)
    }

    func testRejectsAZeroOrNegativeDurationWithAClearMessage() {
        let store = TaskStore(defaults: makeDefaults())

        for duration in [0, -5] {
            XCTAssertThrowsError(try store.add(title: "Lire", durationMinutes: duration)) { error in
                XCTAssertEqual(error as? TaskValidationError, .invalidDuration)
                XCTAssertTrue(
                    error.localizedDescription.lowercased().contains("durée"),
                    "the message must mention the duration, got: \(error.localizedDescription)"
                )
            }
        }
        XCTAssertTrue(store.tasks.isEmpty)
    }

    func testKeepsOnlyTasksOfTheRequestedDay() throws {
        let defaults = makeDefaults()
        let calendar = Calendar(identifier: .gregorian)
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        let nextDay = day.addingTimeInterval(24 * 60 * 60)
        let store = TaskStore(defaults: defaults)

        try store.add(title: "Aujourd'hui", durationMinutes: 30, now: day)

        XCTAssertEqual(store.tasks(on: day, calendar: calendar).count, 1)
        XCTAssertTrue(store.tasks(on: nextDay, calendar: calendar).isEmpty)
    }
}
