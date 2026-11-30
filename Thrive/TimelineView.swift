import SwiftUI

/// The vertical day timeline: proportional time blocks, hour marks in a narrow gutter and a done toggle.
struct TimelineView: View {
    @ObservedObject var store: TaskStore

    private var tasks: [TaskItem] {
        store.tasks(on: Date())
    }

    private var blocks: [TimelineBlock] {
        TimelineLayout.blocks(for: tasks)
    }

    private var marks: [TimelineHourMark] {
        TimelineLayout.hourMarks(for: blocks)
    }

    private var totalHeight: CGFloat {
        blocks.last.map { $0.top + $0.height } ?? 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(store.remainingMinutes(on: Date())) min restantes")
                .font(.callout.monospacedDigit())
                .foregroundStyle(Theme.ink)
                .accessibilityIdentifier("timeline-remaining")

            ScrollView(.vertical) {
                HStack(alignment: .top, spacing: 8) {
                    ZStack(alignment: .topTrailing) {
                        Color.clear
                        ForEach(marks, id: \.minute) { mark in
                            Text(mark.label)
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .offset(y: mark.offset)
                                .accessibilityIdentifier("timeline-hour-\(mark.minute)")
                        }
                    }
                    .frame(width: 44, height: totalHeight, alignment: .topTrailing)

                    VStack(spacing: 0) {
                        ForEach(blocks) { block in
                            blockRow(block)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func blockRow(_ block: TimelineBlock) -> some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(block.title)
                    .strikethrough(block.isDone)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text("\(block.durationMinutes) min")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 4)

            Button {
                store.toggleDone(id: block.id)
            } label: {
                Image(systemName: block.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(Theme.accent)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("timeline-toggle-\(block.title)")
            .accessibilityLabel(block.isDone ? "Marquer \(block.title) comme à faire" : "Marquer \(block.title) comme terminée")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: block.height)
        .background(Theme.paper)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("timeline-block-\(block.title)")
        .accessibilityLabel(block.accessibilityLabel)
    }
}
