import SwiftUI

struct ContentView: View {
    @ObservedObject var store: TaskStore

    @State private var title = ""
    @State private var duration = ""
    @State private var validationMessage: String?
    @State private var capacityInput = ""
    @State private var overflowDismissed = false
    @State private var closeChoicesShown = false
    @FocusState private var focusedField: Field?

    private enum Field {
        case title
        case duration
        case capacity
    }

    private var gauge: CapacityGauge {
        store.capacityGauge(on: Date())
    }

    private var overflow: TaskItem? {
        store.overflowTask(on: Date())
    }

    private var showOverflow: Bool {
        gauge.isOver && !overflowDismissed
    }

    private var closed: DayClosure? {
        store.closure(on: Date())
    }

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 20) {
                Text("Aujourd'hui")
                    .font(.largeTitle.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier(closed == nil ? "today-title" : "closed-day")

                if let closure = closed {
                    closedSummary(closure)
                } else {
                VStack(alignment: .leading, spacing: 12) {
                    TextField("Titre", text: $title)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("task-title-field")
                        .accessibilityLabel("Titre de la tâche")
                        .focused($focusedField, equals: .title)

                    TextField("Durée", text: $duration)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("task-duration-field")
                        .accessibilityLabel("Durée en minutes")

                    Button("Ajouter") {
                        addTask()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .accessibilityIdentifier("add-task-button")
                    .accessibilityLabel("Ajouter la tâche")
                }

                if let validationMessage {
                    Text(validationMessage)
                        .font(.callout)
                        .foregroundStyle(Theme.accent)
                        .accessibilityIdentifier("validation-message")
                }

                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        ProgressView(value: min(Double(gauge.percent) / 100, 1))
                            .tint(Theme.accent)
                        Text("\(gauge.usedMinutes) / \(gauge.capacityMinutes) min · \(gauge.percent) %")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityHidden(true)

                    HStack(spacing: 8) {
                        TextField("Capacité", text: $capacityInput)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("capacity-field")
                            .accessibilityLabel("Capacité en minutes")
                            .focused($focusedField, equals: .capacity)

                        Button("Mettre à jour") {
                            saveCapacity()
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("capacity-save")
                    }
                }

                if closeChoicesShown {
                    HStack(spacing: 8) {
                        Button("Décaler à demain") {
                            closeDay(.tomorrow)
                        }
                        .accessibilityIdentifier("close-day-tomorrow")
                        Button("Mettre dans Plus tard") {
                            closeDay(.later)
                        }
                        .accessibilityIdentifier("close-day-later")
                    }
                    .font(.caption)
                } else {
                    Button("Fermer la journée") {
                        closeChoicesShown = true
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("close-day-button")
                }

                if showOverflow, let overflow {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Capacité dépassée de \(gauge.overflowMinutes) min")
                            .font(.caption)
                            .foregroundStyle(Theme.ink)
                        HStack(spacing: 8) {
                            Button("Décaler à demain") {
                                store.postponeToTomorrow(id: overflow.id)
                                overflowDismissed = false
                            }
                            .accessibilityIdentifier("capacity-choice-postpone")
                            Button("Retirer de la journée") {
                                store.moveToLater(id: overflow.id)
                                overflowDismissed = false
                            }
                            .accessibilityIdentifier("capacity-choice-remove")
                            Button("Annuler") {
                                overflowDismissed = true
                            }
                            .accessibilityIdentifier("capacity-choice-cancel")
                        }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.paper)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("capacity-overflow")
                }
                }

                if !store.laterTasks.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Plus tard")
                            .font(.headline)
                            .foregroundStyle(Theme.ink)
                        ForEach(store.laterTasks) { task in
                            HStack {
                                Text(task.title)
                                    .foregroundStyle(Theme.ink)
                                Spacer(minLength: 8)
                                Text("\(task.durationMinutes) min")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .accessibilityElement(children: .contain)
                            .accessibilityIdentifier("later-task-\(task.title)")
                        }
                    }
                }

                TimelineView(store: store, readOnly: closed != nil)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                // VoiceOver reaches the capacity gauge after the timeline, without moving the
                // visual gauge from its place above.
                Color.clear
                    .frame(width: 1, height: 1)
                    .accessibilityElement(children: .ignore)
                    .accessibilityIdentifier("capacity-gauge")
                    .accessibilityLabel(gauge.accessibilityLabel)
            }
            .padding(24)
        }
    }

    private func addTask() {
        focusedField = nil
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else {
            validationMessage = TaskValidationError.emptyTitle.localizedDescription
            return
        }

        let trimmedDuration = duration.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let minutes = Int(trimmedDuration), minutes > 0 else {
            validationMessage = TaskValidationError.invalidDuration.localizedDescription
            return
        }

        do {
            try store.add(title: trimmedTitle, durationMinutes: minutes)
            title = ""
            duration = ""
            validationMessage = nil
            overflowDismissed = false
        } catch {
            validationMessage = error.localizedDescription
        }
    }

    private func saveCapacity() {
        let trimmed = capacityInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let minutes = Int(trimmed), minutes > 0 else { return }
        store.setCapacity(minutes: minutes)
        capacityInput = ""
        overflowDismissed = false
        focusedField = nil
    }

    private func closeDay(_ choice: DayCloseChoice) {
        focusedField = nil
        do {
            _ = try store.closeDay(on: Date(), choice: choice)
            validationMessage = nil
            closeChoicesShown = false
            overflowDismissed = false
        } catch {
            validationMessage = error.localizedDescription
            closeChoicesShown = false
        }
    }

    private func closedSummary(_ closure: DayClosure) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Bilan de la journée")
                .font(.headline)
                .foregroundStyle(Theme.ink)
                .accessibilityIdentifier("day-summary")
                .accessibilityLabel(closure.accessibilityLabel)
            Text("\(closure.completedCount) tâche(s) terminée(s)")
                .accessibilityIdentifier("summary-completed")
            Text("\(closure.totalMinutes) minutes au total")
                .accessibilityIdentifier("summary-total")
            if !closure.postponedTitles.isEmpty {
                Text("\(closure.postponedTitles.count) tâche(s) reportée(s) : \(closure.postponedTitles.joined(separator: ", "))")
                    .accessibilityIdentifier("summary-postponed")
            }
        }
    }
}
