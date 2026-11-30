import CoreGraphics
import Foundation

/// One task's block on the day timeline, in minutes and points.
struct TimelineBlock: Identifiable, Equatable {
    let id: UUID
    let title: String
    let durationMinutes: Int
    let isDone: Bool
    let startMinute: Int
    let top: CGFloat
    let height: CGFloat

    var accessibilityLabel: String {
        "\(title), \(durationMinutes) minutes, \(isDone ? "terminée" : "à faire")"
    }
}

/// One hour label placed beside the timeline.
struct TimelineHourMark: Equatable {
    let minute: Int
    let label: String
    let offset: CGFloat
}

/// The pure geometry of the day: blocks follow creation order and never overlap.
enum TimelineLayout {
    /// A minute is 1.5 pt: a 30-minute task is readable and a 120-minute task is exactly four times it.
    static let pointsPerMinute: CGFloat = 1.5

    static func blocks(for tasks: [TaskItem], startingAt startMinute: Int = 8 * 60) -> [TimelineBlock] {
        var cursor = startMinute
        return tasks
            .sorted { $0.createdAt < $1.createdAt }
            .map { task in
                let top = CGFloat(cursor - startMinute) * pointsPerMinute
                let height = CGFloat(task.durationMinutes) * pointsPerMinute
                let block = TimelineBlock(
                    id: task.id,
                    title: task.title,
                    durationMinutes: task.durationMinutes,
                    isDone: task.isDone,
                    startMinute: cursor,
                    top: top,
                    height: height
                )
                cursor += task.durationMinutes
                return block
            }
    }

    static func hourMarks(for blocks: [TimelineBlock]) -> [TimelineHourMark] {
        guard let first = blocks.first, let last = blocks.last else { return [] }
        let start = first.startMinute
        let end = last.startMinute + last.durationMinutes
        let firstHour = Int(ceil(Double(start) / 60.0)) * 60
        let lastHour = Int(floor(Double(end) / 60.0)) * 60
        guard firstHour <= lastHour else { return [] }

        return stride(from: firstHour, through: lastHour, by: 60).map { minute in
            TimelineHourMark(
                minute: minute,
                label: String(format: "%02d:00", minute / 60),
                offset: CGFloat(minute - start) * pointsPerMinute
            )
        }
    }
}
