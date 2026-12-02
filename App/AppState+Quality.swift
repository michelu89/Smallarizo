import CoreEngine
import ImageEngine
import SwiftUI

extension AppState {
    func canKeepOriginalFormat(_ result: JobResult) -> Bool {
        result.passThrough == nil && result.outputKind != result.sourceKind && result.sourceKind.isRaster
            && ImageEngine.canWrite(result.sourceKind) && result.sourceKind != .bmp && result.sourceKind != .gif
    }

    func keepOriginalFormat(_ itemID: UUID) {
        guard let item = items.first(where: { $0.id == itemID }) else { return }
        formatUndo[item.sourceURL] = item
        items.removeAll { $0.id == itemID }
        let batchID = UUID()
        batchTasks[batchID] = Task { [weak self] in
            await self?.process([item.sourceURL], goal: item.goal, preference: .keepOriginal)
            self?.batchTasks[batchID] = nil
        }
    }

    func undoKeepOriginal(_ itemID: UUID) {
        guard let current = items.first(where: { $0.id == itemID }), let previous = formatUndo[current.sourceURL],
            let index = items.firstIndex(where: { $0.id == itemID })
        else { return }
        withAnimation(Design.Motion.standard) {
            items[index] = previous
        }
        formatUndo[current.sourceURL] = nil
    }

    func swapQuality(_ itemID: UUID) {
        guard let index = items.firstIndex(where: { $0.id == itemID }), let swapped = items[index].result?.swapped() else { return }
        withAnimation(Design.Motion.standard) {
            items[index].state = .finished(swapped)
            if swappedItems.contains(itemID) { swappedItems.remove(itemID) } else { swappedItems.insert(itemID) }
        }
        Log.jobs.info("quality swapped")
    }

    func totalAfterSwap(_ result: JobResult) -> Int? {
        guard let alternative = result.alternative else { return nil }
        return totalOutputBytes - result.outputBytes + alternative.outputBytes
    }

    func targetLimit(for item: FileItem) -> Int? {
        if let merge = mergeInfos[item.sourceURL] { return merge.target }
        guard item.goal == .customSize || item.goal.targetBytes != nil else { return nil }
        return batchTarget
    }

    func prepareBetterQuality(for result: JobResult, goal: Goal) {
        guard goal == .smallest, result.alternative == nil, result.level?.sacrificesQuality == true else { return }
        let source = result.sourceURL
        let resultID = result.jobID
        let scheduler = alternativeScheduler
        Task(priority: .utility) { [weak self] in
            let intake = await Background.run { FileIntake().resolve([source]) }
            let jobs = Job.batch(from: intake.items, goal: .auto)
            for await event in scheduler.run(jobs) {
                guard case .finished(let better) = event, better.passThrough == nil, better.outputBytes > result.outputBytes,
                    let level = better.level
                else { continue }
                self?.attach(
                    ResultAlternative(
                        outputURL: better.outputURL, outputKind: better.outputKind, outputBytes: better.outputBytes, level: level),
                    to: resultID)
            }
        }
    }

    private func attach(_ alternative: ResultAlternative, to resultID: UUID) {
        guard let index = items.firstIndex(where: { $0.result?.jobID == resultID }), let current = items[index].result else { return }
        let updated = JobResult(
            jobID: current.jobID, sourceURL: current.sourceURL, outputURL: current.outputURL, outputKind: current.outputKind,
            originalBytes: current.originalBytes, outputBytes: current.outputBytes, passThrough: current.passThrough,
            missedTarget: current.missedTarget, notes: current.notes, sourceKind: current.sourceKind,
            sourceLongEdge: current.sourceLongEdge, outputLongEdge: current.outputLongEdge, level: current.level, alternative: alternative)
        withAnimation(Design.Motion.standard) { items[index].state = .finished(updated) }
    }
}
