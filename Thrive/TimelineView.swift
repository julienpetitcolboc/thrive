import SwiftUI

/// The vertical day timeline: proportional time blocks, hour marks in a narrow gutter and a done toggle.
struct TimelineView: View {
    @ObservedObject var store: TaskStore
    var readOnly: Bool = false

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
                    // The extra 20 pt keeps the final hour label inside the scrollable content.
                    .frame(width: 44, height: totalHeight + 20, alignment: .topTrailing)

                    VStack(spacing: 0) {
                        ForEach(Array(blocks.enumerated()), id: \.element.id) { index, block in
                            blockRow(block, occurrence: blocks.prefix(index).filter { $0.title == block.title }.count)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func blockRow(_ block: TimelineBlock, occurrence: Int) -> some View {
        let compact = block.height < 44
        let suffix = occurrence == 0 ? "" : "-\(occurrence + 1)"

        return HStack(alignment: .center, spacing: compact ? 4 : 8) {
            VStack(alignment: .leading, spacing: compact ? 0 : 2) {
                Text(block.title)
                    .font(compact ? .caption : .body)
                    .strikethrough(block.isDone)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(compact ? 0.8 : 1)
                if !compact {
                    Text("\(block.durationMinutes) min")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: compact ? 2 : 4)

            if !readOnly {
                Button {
                    store.toggleDone(id: block.id)
                } label: {
                    Image(systemName: block.isDone ? "checkmark.circle.fill" : "circle")
                        .font(compact ? .caption : .title3)
                        .foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("timeline-toggle-\(block.title)\(suffix)")
                .accessibilityLabel(block.isDone ? "Marquer \(block.title) comme à faire" : "Marquer \(block.title) comme terminée")
            }
        }
        .padding(.horizontal, compact ? 6 : 10)
        .padding(.vertical, compact ? 0 : 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: block.height)
        .background(Theme.paper)
        .clipped()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("timeline-block-\(block.title)\(suffix)")
        .accessibilityLabel(block.accessibilityLabel)
    }
}
