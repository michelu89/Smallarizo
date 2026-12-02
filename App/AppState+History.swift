import Foundation

extension AppState {
    func reloadHistory() {
        let store = historyStore
        Task {
            let entries = await Background.run { store.entries() }
            self.history = entries
        }
    }

    func clearHistory() {
        historyStore.removeAll()
        history = []
    }
}
