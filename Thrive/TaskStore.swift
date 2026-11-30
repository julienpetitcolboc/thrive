import Combine
import Foundation

/// A task saved for a given day.
struct TaskItem: Codable, Identifiable, Equatable {
    let id: UUID
    let title: String
    let durationMinutes: Int
    let createdAt: Date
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

    private func persist() {
        guard let data = try? JSONEncoder().encode(tasks) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}
