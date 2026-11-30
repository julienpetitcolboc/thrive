import SwiftUI

struct ContentView: View {
    @ObservedObject var store: TaskStore

    @State private var title = ""
    @State private var duration = ""
    @State private var validationMessage: String?

    private var today: [TaskItem] {
        store.tasks(on: Date())
    }

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Aujourd'hui")
                        .font(.largeTitle.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)

                    VStack(alignment: .leading, spacing: 12) {
                        TextField("Titre", text: $title)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("task-title-field")
                            .accessibilityLabel("Titre de la tâche")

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

                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(today) { task in
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Text(task.title)
                                    .foregroundStyle(Theme.ink)
                                Spacer(minLength: 12)
                                Text("\(task.durationMinutes) min")
                                    .font(.callout.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 10)

                            Divider()
                        }
                    }
                }
                .padding(24)
            }
        }
    }

    private func addTask() {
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
        } catch {
            validationMessage = error.localizedDescription
        }
    }
}
