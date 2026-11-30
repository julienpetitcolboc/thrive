import SwiftUI

@main
struct ThriveApp: App {
    @StateObject private var store: TaskStore

    init() {
        if ProcessInfo.processInfo.arguments.contains("--uitest-reset") {
            UserDefaults.standard.removeObject(forKey: TaskStore.storageKey)
        }
        _store = StateObject(wrappedValue: TaskStore())
    }

    var body: some Scene {
        WindowGroup {
            ContentView(store: store)
        }
    }
}
