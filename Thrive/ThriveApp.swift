import Foundation
import SwiftUI

@main
struct ThriveApp: App {
    @StateObject private var store: TaskStore

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--uitest-reset") {
            UserDefaults.standard.removeObject(forKey: TaskStore.storageKey)
            UserDefaults.standard.removeObject(forKey: TaskStore.capacityKey)
            UserDefaults.standard.removeObject(forKey: TaskStore.closuresKey)
        }
        let store = TaskStore()
        if arguments.contains("--uitest-seed") {
            let start = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: Date()) ?? Date()
            for index in 1...20 {
                try? store.add(
                    title: String(format: "Tâche %02d", index),
                    durationMinutes: 30,
                    now: start.addingTimeInterval(Double(index - 1) * 30 * 60)
                )
            }
        }
        _store = StateObject(wrappedValue: store)
    }

    var body: some Scene {
        WindowGroup {
            ContentView(store: store)
        }
    }
}
