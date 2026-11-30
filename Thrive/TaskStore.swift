import Combine
import Foundation

/// A task saved for a given day.
struct TaskItem: Codable, Identifiable, Equatable {
    let id: UUID
    let title: String
    let durationMinutes: Int
    let createdAt: Date
    var isDone: Bool

    init(id: UUID, title: String, durationMinutes: Int, createdAt: Date, isDone: Bool = false) {
        self.id = id
        self.title = title
        self.durationMinutes = durationMinutes
        self.createdAt = createdAt
        self.isDone = isDone
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, durationMinutes, createdAt, isDone
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        durationMinutes = try container.decode(Int.self, forKey: .durationMinutes)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        // Tasks saved before #4 do not carry this key.
        isDone = try container.decodeIfPresent(Bool.self, forKey: .isDone) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(durationMinutes, forKey: .durationMinutes)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(isDone, forKey: .isDone)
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

    @Published private(set) var tasks: [TaskItem] = []

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode([TaskItem].self, from: data) {
            tasks = saved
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
            .filter { calendar.isDate($0.createdAt, inSameDayAs: day) }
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

    private func persist() {
        guard let data = try? JSONEncoder().encode(tasks) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}
