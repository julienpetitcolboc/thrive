import Combine
import Foundation

/// A task saved for a given day.
struct TaskItem: Codable, Identifiable, Equatable {
    let id: UUID
    let title: String
    let durationMinutes: Int
    var createdAt: Date
    var isDone: Bool
    var isLater: Bool

    init(
        id: UUID,
        title: String,
        durationMinutes: Int,
        createdAt: Date,
        isDone: Bool = false,
        isLater: Bool = false
    ) {
        self.id = id
        self.title = title
        self.durationMinutes = durationMinutes
        self.createdAt = createdAt
        self.isDone = isDone
        self.isLater = isLater
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, durationMinutes, createdAt, isDone, isLater
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        durationMinutes = try container.decode(Int.self, forKey: .durationMinutes)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        // Tasks saved before #4/#5 do not carry these keys.
        isDone = try container.decodeIfPresent(Bool.self, forKey: .isDone) ?? false
        isLater = try container.decodeIfPresent(Bool.self, forKey: .isLater) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(durationMinutes, forKey: .durationMinutes)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(isDone, forKey: .isDone)
        try container.encode(isLater, forKey: .isLater)
    }
}

/// The day's capacity and its overflow, as shown by the gauge.
struct CapacityGauge: Equatable {
    let usedMinutes: Int
    let capacityMinutes: Int
    let percent: Int
    let overflowMinutes: Int
    let isOver: Bool

    var accessibilityLabel: String {
        let summary = "Capacité utilisée : \(usedMinutes) minutes sur \(capacityMinutes), soit \(percent) %."
        guard isOver else {
            return summary + " Pas de dépassement."
        }
        // Spell the overflow out: repeating its digits would make VoiceOver say the duration twice.
        let overflow = Self.spellOut.string(from: NSNumber(value: overflowMinutes)) ?? "\(overflowMinutes)"
        return summary + " Dépassement de \(overflow) minutes."
    }

    private static let spellOut: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .spellOut
        formatter.locale = Locale(identifier: "fr_FR")
        return formatter
    }()
}

/// Validation errors with a message the screen can show directly.
enum TaskValidationError: Error, Equatable, LocalizedError {
    case emptyTitle
    case invalidDuration
    case dayClosed

    var errorDescription: String? {
        switch self {
        case .emptyTitle:
            return "Le titre de la tâche est obligatoire."
        case .invalidDuration:
            return "La durée doit être supérieure à zéro."
        case .dayClosed:
            return "Cette journée est fermée : elle ne peut plus être modifiée."
        }
    }
}

/// Where the unfinished tasks of a closed day go.
enum DayCloseChoice: String, Codable {
    case tomorrow
    case later
}

/// The persisted summary of a closed day.
struct DayClosure: Codable, Equatable {
    let date: Date
    let completedCount: Int
    let totalMinutes: Int
    let postponedTitles: [String]
    let choice: DayCloseChoice
    let closedAt: Date
    let accessibilityLabel: String
}

/// The persisted task list, stored as JSON in UserDefaults.
final class TaskStore: ObservableObject {
    static let storageKey = "thrive.tasks"
    static let capacityKey = "thrive.capacity"
    static let closuresKey = "thrive.closures"

    @Published private(set) var tasks: [TaskItem] = []
    @Published private(set) var capacityMinutes: Int = 240

    @Published private var closures: [DayClosure] = []
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode([TaskItem].self, from: data) {
            tasks = saved
        }
        if let data = defaults.data(forKey: Self.closuresKey),
           let saved = try? JSONDecoder().decode([DayClosure].self, from: data) {
            closures = saved
        }
        let savedCapacity = defaults.integer(forKey: Self.capacityKey)
        if savedCapacity > 0 {
            capacityMinutes = savedCapacity
        }
    }

    func add(title: String, durationMinutes: Int, now: Date = Date()) throws {
        guard !isClosed(on: now) else { throw TaskValidationError.dayClosed }
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { throw TaskValidationError.emptyTitle }
        guard durationMinutes > 0 else { throw TaskValidationError.invalidDuration }

        tasks.append(
            TaskItem(
                id: UUID(),
                title: trimmedTitle,
                durationMinutes: durationMinutes,
                createdAt: now
            )
        )
        persist()
    }

    func tasks(on day: Date, calendar: Calendar = .current) -> [TaskItem] {
        tasks
            .filter { !$0.isLater && calendar.isDate($0.createdAt, inSameDayAs: day) }
            .sorted { $0.createdAt > $1.createdAt }
    }

    func toggleDone(id: UUID) {
        var next = tasks
        guard let index = next.firstIndex(where: { $0.id == id }) else { return }
        guard !isClosed(on: next[index].createdAt) else { return }
        next[index].isDone.toggle()
        tasks = next
        persist()
    }

    func remainingMinutes(on day: Date, calendar: Calendar = .current) -> Int {
        tasks(on: day, calendar: calendar)
            .reduce(0) { $0 + ($1.isDone ? 0 : $1.durationMinutes) }
    }

    func setCapacity(minutes: Int) {
        guard minutes > 0 else { return }
        capacityMinutes = minutes
        persist()
    }

    func capacityGauge(on day: Date, calendar: Calendar = .current) -> CapacityGauge {
        let used = tasks(on: day, calendar: calendar).reduce(0) { $0 + $1.durationMinutes }
        let capacity = capacityMinutes
        return CapacityGauge(
            usedMinutes: used,
            capacityMinutes: capacity,
            percent: Int((Double(used) / Double(capacity) * 100).rounded()),
            overflowMinutes: max(0, used - capacity),
            isOver: used > capacity
        )
    }

    func overflowTask(on day: Date, calendar: Calendar = .current) -> TaskItem? {
        guard capacityGauge(on: day, calendar: calendar).isOver else { return nil }
        return tasks(on: day, calendar: calendar).max { $0.createdAt < $1.createdAt }
    }

    func postponeToTomorrow(id: UUID, calendar: Calendar = .current) {
        var next = tasks
        guard let index = next.firstIndex(where: { $0.id == id }) else { return }
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: next[index].createdAt) else { return }
        next[index].createdAt = tomorrow
        next[index].isLater = false
        tasks = next
        persist()
    }

    func moveToLater(id: UUID) {
        var next = tasks
        guard let index = next.firstIndex(where: { $0.id == id }) else { return }
        next[index].isLater = true
        tasks = next
        persist()
    }

    var laterTasks: [TaskItem] {
        tasks
            .filter { $0.isLater }
            .sorted { $0.createdAt > $1.createdAt }
    }

    func closure(on day: Date, calendar: Calendar = .current) -> DayClosure? {
        closures.first { calendar.isDate($0.date, inSameDayAs: day) }
    }

    func isClosed(on day: Date, calendar: Calendar = .current) -> Bool {
        closure(on: day, calendar: calendar) != nil
    }

    @discardableResult
    func closeDay(
        on day: Date,
        choice: DayCloseChoice,
        now: Date = Date(),
        calendar: Calendar = .current
    ) throws -> DayClosure {
        if let existing = closure(on: day, calendar: calendar) {
            return existing
        }

        let dayTasks = tasks(on: day, calendar: calendar)
        let completed = dayTasks.filter { $0.isDone }
        let unfinished = dayTasks.filter { !$0.isDone }
        let closure = DayClosure(
            date: calendar.startOfDay(for: day),
            completedCount: completed.count,
            totalMinutes: dayTasks.reduce(0) { $0 + $1.durationMinutes },
            postponedTitles: unfinished.map { $0.title },
            choice: choice,
            closedAt: now,
            accessibilityLabel: ""
        )
        let summary = DayClosure(
            date: closure.date,
            completedCount: closure.completedCount,
            totalMinutes: closure.totalMinutes,
            postponedTitles: closure.postponedTitles,
            choice: closure.choice,
            closedAt: closure.closedAt,
            accessibilityLabel: "Bilan de la journée : \(closure.completedCount) tâche(s) terminée(s), \(closure.totalMinutes) minutes au total, reportées : \(closure.postponedTitles.joined(separator: ", "))."
        )

        var next = tasks
        for task in unfinished {
            guard let index = next.firstIndex(where: { $0.id == task.id }) else { continue }
            switch choice {
            case .tomorrow:
                if let tomorrow = calendar.date(byAdding: .day, value: 1, to: next[index].createdAt) {
                    next[index].createdAt = tomorrow
                }
                next[index].isLater = false
            case .later:
                next[index].isLater = true
            }
        }
        tasks = next
        closures.append(summary)
        persist()
        return summary
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(tasks) {
            defaults.set(data, forKey: Self.storageKey)
        }
        defaults.set(capacityMinutes, forKey: Self.capacityKey)
        if let data = try? JSONEncoder().encode(closures) {
            defaults.set(data, forKey: Self.closuresKey)
        }
    }
}
