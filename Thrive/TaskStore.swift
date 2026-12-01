import Combine
import Foundation

/// A task saved for a given day.
struct TaskItem: Codable, Identifiable, Equatable {
    let id: UUID
    let title: String
    let durationMinutes: Int
    let createdAt: Date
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
        "Capacité utilisée : \(usedMinutes) minutes sur \(capacityMinutes), soit \(percent) %."
    }
}

/// Validation errors with a message the screen can show directly.
enum TaskValidationError: Error, Equatable, LocalizedError {
    case emptyTitle
    case invalidDuration

    var errorDescription: String? {
        switch self {
        case .emptyTitle:
            return "Le titre de la tâche est obligatoire."
        case .invalidDuration:
            return "La durée doit être supérieure à zéro."
        }
    }
}

/// The persisted task list, stored as JSON in UserDefaults.
final class TaskStore: ObservableObject {
    static let storageKey = "thrive.tasks"
    static let capacityKey = "thrive.capacity"

    @Published private(set) var tasks: [TaskItem] = []
    @Published private(set) var capacityMinutes: Int = 240

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode([TaskItem].self, from: data) {
            tasks = saved
        }
        let savedCapacity = defaults.integer(forKey: Self.capacityKey)
        if savedCapacity > 0 {
            capacityMinutes = savedCapacity
        }
    }

    func add(title: String, durationMinutes: Int, now: Date = Date()) throws {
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

    private func persist() {
        if let data = try? JSONEncoder().encode(tasks) {
            defaults.set(data, forKey: Self.storageKey)
        }
        defaults.set(capacityMinutes, forKey: Self.capacityKey)
    }
}
