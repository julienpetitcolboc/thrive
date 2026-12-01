// Acceptance tests for issue #5 (unit level): the day capacity gauge and its overflow.
// Part of the ThriveTests target; run by xcodebuild test on the macOS CI runner.
//
// Contract the app must provide (module Thrive):
//   TaskItem gains isLater: Bool (default false), persisted; tasks(on:) excludes later tasks.
//   TaskStore:
//     var capacityMinutes: Int                       default 240, persisted
//     func setCapacity(minutes: Int)                positive value, persisted
//     func capacityGauge(on: Date, calendar: Calendar = .current) -> CapacityGauge
//     func overflowTask(on: Date, calendar: Calendar = .current) -> TaskItem?  last created when over
//     func postponeToTomorrow(id: UUID, calendar: Calendar = .current)  moves the task to tomorrow, keeps it
//     func moveToLater(id: UUID)                    puts the task in "Plus tard", keeps it
//     var laterTasks: [TaskItem]                    the "Plus tard" list
//   CapacityGauge:
//     usedMinutes, capacityMinutes, percent (rounded), overflowMinutes, isOver, accessibilityLabel
// The gauge counts every task of the day, done or not; only later and other days are excluded.
import XCTest
@testable import Thrive

final class ThriveCapacityTests: XCTestCase {
    private let day = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeDefaults() -> UserDefaults {
        let suite = "ThriveCapacity-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    private func add(_ store: TaskStore, _ title: String, _ minutes: Int, at offset: TimeInterval = 0) throws {
        try store.add(title: title, durationMinutes: minutes, now: day.addingTimeInterval(offset))
    }

    func testDefaultCapacityIsFourHoursAndStaysAdjustable() {
        let defaults = makeDefaults()
        let store = TaskStore(defaults: defaults)
        XCTAssertEqual(store.capacityMinutes, 240)

        store.setCapacity(minutes: 250)
        XCTAssertEqual(store.capacityMinutes, 250)
        XCTAssertEqual(TaskStore(defaults: defaults).capacityMinutes, 250)
    }

    func testGaugeShows92PercentWithoutOverflow() throws {
        let store = TaskStore(defaults: makeDefaults())
        store.setCapacity(minutes: 250)
        try add(store, "Journée", 230)

        let gauge = store.capacityGauge(on: day)
        XCTAssertEqual(gauge.usedMinutes, 230)
        XCTAssertEqual(gauge.capacityMinutes, 250)
        XCTAssertEqual(gauge.percent, 92)
        XCTAssertEqual(gauge.overflowMinutes, 0)
        XCTAssertFalse(gauge.isOver)
        XCTAssertTrue(gauge.accessibilityLabel.contains("92"))
        XCTAssertGreaterThanOrEqual(gauge.accessibilityLabel.count, 25)
    }

    func testGaugeOverflowsAndNamesTheLastTask() throws {
        let store = TaskStore(defaults: makeDefaults())
        store.setCapacity(minutes: 250)
        try add(store, "Journée", 230)
        try add(store, "Soirée", 60, at: 60)

        let gauge = store.capacityGauge(on: day)
        XCTAssertEqual(gauge.usedMinutes, 290)
        XCTAssertEqual(gauge.percent, 116)
        XCTAssertEqual(gauge.overflowMinutes, 40)
        XCTAssertTrue(gauge.isOver)
        XCTAssertEqual(store.overflowTask(on: day)?.title, "Soirée")
    }

    func testPostponeToTomorrowKeepsTheTaskOutOfToday() throws {
        let defaults = makeDefaults()
        let store = TaskStore(defaults: defaults)
        store.setCapacity(minutes: 250)
        try add(store, "Journée", 230)
        try add(store, "Soirée", 60, at: 60)
        let task = store.overflowTask(on: day)!

        store.postponeToTomorrow(id: task.id)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: day)!

        XCTAssertEqual(store.tasks.count, 2)
        XCTAssertEqual(store.tasks(on: day).map(\.title), ["Journée"])
        XCTAssertEqual(store.tasks(on: tomorrow).map(\.title), ["Soirée"])
        XCTAssertFalse(store.tasks(on: tomorrow)[0].isLater)
        XCTAssertFalse(store.laterTasks.map(\.title).contains("Soirée"))
        XCTAssertEqual(store.capacityGauge(on: day).percent, 92)
        XCTAssertFalse(TaskStore(defaults: defaults).tasks(on: tomorrow).isEmpty)
    }

    func testRemoveFromDayReturnsTheTaskToLater() throws {
        let store = TaskStore(defaults: makeDefaults())
        store.setCapacity(minutes: 250)
        try add(store, "Journée", 230)
        try add(store, "Soirée", 60, at: 60)
        let task = store.overflowTask(on: day)!

        store.moveToLater(id: task.id)

        XCTAssertEqual(store.tasks.count, 2)
        XCTAssertEqual(store.tasks(on: day).map(\.title), ["Journée"])
        XCTAssertEqual(store.laterTasks.map(\.title), ["Soirée"])
        XCTAssertTrue(store.laterTasks[0].isLater)
        XCTAssertEqual(store.capacityGauge(on: day).percent, 92)
        XCTAssertFalse(store.capacityGauge(on: day).isOver)
    }

    func testChangingCapacityRecalculatesTheGaugeAndOverflow() throws {
        let defaults = makeDefaults()
        let store = TaskStore(defaults: defaults)
        store.setCapacity(minutes: 250)
        try add(store, "Journée", 230)
        try add(store, "Soirée", 60, at: 60)
        XCTAssertEqual(store.capacityGauge(on: day).percent, 116)
        XCTAssertEqual(store.capacityGauge(on: day).overflowMinutes, 40)

        store.setCapacity(minutes: 400)
        let fits = store.capacityGauge(on: day)
        XCTAssertEqual(fits.percent, 73)
        XCTAssertEqual(fits.overflowMinutes, 0)
        XCTAssertFalse(fits.isOver)

        store.setCapacity(minutes: 200)
        let over = store.capacityGauge(on: day)
        XCTAssertEqual(over.percent, 145)
        XCTAssertEqual(over.overflowMinutes, 90)
        XCTAssertTrue(over.isOver)
        XCTAssertEqual(TaskStore(defaults: defaults).capacityMinutes, 200)
    }
}
