import CoreEngine
import Foundation

extension AppState {
    func applySaveMode(to result: JobResult, itemID: UUID) async {
        guard settings.saveMode != .temporaryOnly, result.passThrough == nil else { return }
        switch await saveOptions.apply(settings.saveMode, to: result) {
        case .skipped:
            break
        case .saved(let saved):
            update(itemID) { $0.savedURL = saved }
            screenshotWatcher?.noteOwnOutput(saved)
        case .failed(let message):
            notice = message
        }
    }
}
