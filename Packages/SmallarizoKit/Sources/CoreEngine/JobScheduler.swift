import Darwin
import Foundation

public actor JobScheduler {
    private let router: EngineRouter
    private let store: any ResultStoring
    public let maxConcurrency: Int
    public let memoryBudget: Int
    private let footprint: @Sendable () -> Int

    public static var defaultMemoryBudget: Int {
        let eighth = ProcessInfo.processInfo.physicalMemory / 8
        return Int(min(eighth, 500_000_000))
    }

    public init(
        router: EngineRouter,
        store: any ResultStoring,
        maxConcurrency: Int = ProcessInfo.processInfo.activeProcessorCount,
        memoryBudget: Int = JobScheduler.defaultMemoryBudget,
        footprint: @escaping @Sendable () -> Int = JobScheduler.currentFootprint
    ) {
        self.router = router
        self.store = store
        self.maxConcurrency = max(1, maxConcurrency)
        self.memoryBudget = max(1, memoryBudget)
        self.footprint = footprint
    }

    public static func currentFootprint() -> Int {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int(info.phys_footprint) : 0
    }

    static func mayStart(cost: Int, estimatedInUse: Int, measuredInUse: Int, budget: Int) -> Bool {
        estimatedInUse + cost <= budget && measuredInUse + cost + cost / 2 <= budget
    }

    static let unknownPixelCount = 12_000_000

    public static func estimatedMemory(for job: Job) -> Int {
        let pixels = job.pixelCount > 0 ? min(job.pixelCount, maxDecodedPixels) : unknownPixelCount
        return pixels * 4 * 4
    }

    public static let maxDecodedPixels = 100_000_000

    public nonisolated func run(_ jobs: [Job]) -> AsyncStream<JobEvent> {
        let (stream, continuation) = AsyncStream<JobEvent>.makeStream(bufferingPolicy: .unbounded)
        let task = Task {
            await self.process(jobs, events: continuation)
            continuation.finish()
        }
        continuation.onTermination = { _ in task.cancel() }
        return stream
    }

    public func process(_ jobs: [Job], events: AsyncStream<JobEvent>.Continuation) async {
        let router = self.router
        let store = self.store
        let maxConcurrency = self.maxConcurrency
        let memoryBudget = self.memoryBudget
        let footprint = self.footprint
        let baseline = footprint()
        var startedCount = 0

        do {
            try await withThrowingTaskGroup(of: Int.self) { group in
                var running = 0
                var memoryInUse = 0
                for job in jobs {
                    let cost = Self.estimatedMemory(for: job)
                    while running > 0
                        && (running >= maxConcurrency
                            || !Self.mayStart(
                                cost: cost, estimatedInUse: memoryInUse, measuredInUse: max(0, footprint() - baseline),
                                budget: memoryBudget))
                    {
                        if let freed = try await group.next() {
                            running -= 1
                            memoryInUse -= freed
                        }
                    }
                    try Task.checkCancellation()
                    running += 1
                    memoryInUse += cost
                    startedCount += 1
                    group.addTask {
                        try await Self.execute(job, router: router, store: store, events: events)
                        return cost
                    }
                }
                try await group.waitForAll()
            }
        } catch {
            for job in jobs.dropFirst(startedCount) {
                events.yield(.cancelled(job.id))
            }
        }
        events.yield(.batchFinished)
    }

    private static func execute(
        _ job: Job,
        router: EngineRouter,
        store: any ResultStoring,
        events: AsyncStream<JobEvent>.Continuation
    ) async throws {
        var job = job
        do {
            try Task.checkCancellation()
            if job.needsDownload {
                events.yield(.downloading(job.id))
                do {
                    try await CloudFiles.ensureLocal(job.sourceURL)
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    throw CompressionError.downloadFailed
                }
                job = job.refreshed()
            }
            events.yield(.started(job.id))
            guard job.isReadable else { throw CompressionError.unreadable }
            guard let engine = router.engine(for: job.kind) else { throw CompressionError.unsupported }
            let jobID = job.id
            var output = try await engine.compress(
                job,
                progress: { fraction in
                    events.yield(.progress(jobID, min(max(fraction, 0), 1)))
                },
                pages: { current, total in
                    events.yield(.pages(jobID, current: current, total: total))
                })
            try Task.checkCancellation()

            if output.data.count >= job.originalBytes && !output.isPassThrough {
                guard let original = try? Data(contentsOf: job.sourceURL) else { throw CompressionError.unreadable }
                output = CompressionOutput(data: original, kind: job.kind, passThrough: .alreadyOptimal)
            }

            let url: URL
            var alternative: ResultAlternative?
            do {
                url = try store.store(output.data, for: job.sourceURL, kind: output.kind)
                if let better = output.alternative, better.data.count < job.originalBytes {
                    let betterURL = try store.store(better.data, for: job.sourceURL, kind: better.kind)
                    alternative = ResultAlternative(
                        outputURL: betterURL, outputKind: better.kind, outputBytes: better.data.count, level: better.level)
                }
            } catch {
                throw CompressionError.storageFailed
            }
            events.yield(
                .finished(
                    JobResult(
                        jobID: job.id,
                        sourceURL: job.sourceURL,
                        outputURL: url,
                        outputKind: output.kind,
                        originalBytes: job.originalBytes,
                        outputBytes: output.data.count,
                        passThrough: output.passThrough,
                        missedTarget: output.missedTarget,
                        notes: output.notes,
                        sourceKind: job.kind,
                        sourceLongEdge: job.kind.isImage ? ImageGeometry.longEdge(of: job.sourceURL) : nil,
                        outputLongEdge: output.kind.isImage ? ImageGeometry.longEdge(of: output.data) : nil,
                        level: output.level,
                        alternative: alternative
                    )))
        } catch is CancellationError {
            events.yield(.cancelled(job.id))
            throw CancellationError()
        } catch let error as CompressionError {
            events.yield(.failed(job.id, error))
        } catch {
            if Task.isCancelled {
                events.yield(.cancelled(job.id))
                throw CancellationError()
            }
            events.yield(.failed(job.id, .encodingFailed))
        }
    }
}
