import AppKit
import CoreEngine
import DropKit
import ImageEngine
import Observation
import PDFEngine
import PDFKit
import Storage
import SwiftUI
import UniformTypeIdentifiers

@MainActor
@Observable
final class AppState {
    var items: [FileItem] = []
    private(set) var skippedCount = 0
    private(set) var skippedNames: [String] = []
    var formatUndo: [URL: FileItem] = [:]
    var dragConversionHint: LocalizedStringResource?
    var rejectsDrag = false
    private(set) var dropCount = 0
    private(set) var batchNumber = 0
    private(set) var panel = PanelMachine()
    private(set) var dropHover = DropHover()
    var hoveredGoal: Goal? { dropHover.current }
    var phase: PanelPhase { panel.phase }
    private(set) var shownPhase: PanelPhase = .dropZone
    @ObservationIgnored private var leavingItems: Set<UUID> = []
    var swappedItems: Set<UUID> = []
    @ObservationIgnored let alternativeScheduler = JobScheduler(
        router: EngineRouter(engines: [ImageEngine(), PDFEngine(), SVGEngine()]), store: ResultStore())
    var pastedSources: Set<URL> = []
    var isPanelPresented: Bool { panel.phase.isVisible }
    private(set) var pendingURLs: [URL] = []
    private(set) var batchGoal: Goal?
    private(set) var batchTarget: Int?
    private(set) var sessionBatchCount = 0
    @ObservationIgnored var followUp: FollowUp?
    @ObservationIgnored var pendingFollowUp: FollowUp?
    var mailOffer: Bool { panel.phase == .mailOffer }
    @ObservationIgnored private let resultStore = ResultStore()
    @ObservationIgnored lazy var sharingDelegate = SharingDelegate { [weak self] in
        Log.sharing.info("share service chosen")
        self?.send(.shareCompleted)
    }
    @ObservationIgnored let mailComposer = MailComposer()
    @ObservationIgnored var closeMenuWindow: (() -> Void)?
    @ObservationIgnored weak var screenshotWatcher: ScreenshotWatcher?
    @ObservationIgnored private var screenshotBatch = false
    @ObservationIgnored var removalDelay: Duration = .seconds(60)
    #if DEBUG
    @ObservationIgnored var openPanelOverride: (() -> [URL]?)?
    @ObservationIgnored var mailOverride: ((MailRoute, [URL]) -> MailOutcome)?
    #endif
    @ObservationIgnored weak var shareAnchor: NSView?
    var notice: LocalizedStringResource?
    var history: [HistoryEntry] = []
    var mergeOrder: [UUID] = []
    var mergeFitsSize = false
    var isMerging = false
    var mergeInfos: [URL: MergeInfo] = [:]
    @ObservationIgnored var sessionPasswords: [URL: String] = [:]

    let settings: AppSettings
    let saveOptions: SaveOptions

    @ObservationIgnored weak var panelController: PanelController?
    @ObservationIgnored private let scheduler = JobScheduler(
        router: EngineRouter(engines: [ImageEngine(), PDFEngine(), SVGEngine()]), store: ResultStore())
    @ObservationIgnored var batchTasks: [UUID: Task<Void, Never>] = [:]
    @ObservationIgnored private let loupeWindows = LoupeWindowController()
    @ObservationIgnored let historyStore = HistoryStore()
    @ObservationIgnored private var saveChain: Task<Void, Never>?

    static var inboxRoot: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Inbox", isDirectory: true)
    }

    static var legacyInboxRoot: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Incoming", isDirectory: true)
    }

    static func newInboxFolder() -> URL {
        inboxRoot.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    init(
        settings: AppSettings = AppSettings(),
        saveOptions: SaveOptions = SaveOptions()
    ) {
        self.settings = settings
        self.saveOptions = saveOptions
    }

    var autoShowPanel: Bool {
        get { settings.autoShowPanel }
        set {
            settings.autoShowPanel = newValue
            panelController?.setMonitoring(enabled: newValue)
        }
    }

    var panelPosition: PanelPosition {
        get { settings.panelPosition }
        set {
            settings.panelPosition = newValue
            panelController?.layoutChanged()
        }
    }

    var screenMode: PanelScreenMode {
        get { settings.screenMode }
        set {
            settings.screenMode = newValue
            panelController?.screenModeChanged()
        }
    }

    var showsEdgeHandle: Bool {
        get { settings.showsEdgeHandle }
        set {
            settings.showsEdgeHandle = newValue
            panelController?.layoutChanged()
        }
    }

    func send(_ event: PanelEvent) {
        let wasVisible = panel.phase.isVisible
        var preview = panel
        if !wasVisible && preview.handle(event).isVisible { panelController?.prepareForShow() }
        withAnimation(Self.transition) {
            let next = panel.handle(event)
            if next != .hidden { shownPhase = next }
            if event == .dropped || event == .dragEndedWithoutDrop || event == .goalChosen { dropHover.reset() }
        }
        panelController?.sync(visible: panel.phase.isVisible, wasVisible: wasVisible)
    }

    static let transition: Animation = Design.Motion.standard

    func dropHoverChanged(_ goal: Goal, entered: Bool) {
        if entered {
            withAnimation(Design.Motion.quick) { _ = dropHover.enter(goal) }
            return
        }
        Task { [weak self] in
            try? await Task.sleep(for: DropHover.exitDelay)
            guard let self else { return }
            withAnimation(Design.Motion.quick) { _ = self.dropHover.clearIfStill(goal) }
        }
    }

    var isProcessing: Bool { items.contains { !$0.state.isTerminal } }
    var results: [JobResult] { items.compactMap(\.result) }
    var resultURLs: [URL] { results.map(\.outputURL) }
    var finishedCount: Int { items.count { $0.state.isTerminal } }
    var totalOriginalBytes: Int { results.reduce(0) { $0 + $1.originalBytes } }
    var totalOutputBytes: Int { results.reduce(0) { $0 + $1.outputBytes } }
    var savedFraction: Double {
        guard totalOriginalBytes > 0 else { return 0 }
        return max(0, 1 - Double(totalOutputBytes) / Double(totalOriginalBytes))
    }

    func dropAccepted() {
        dropCount += 1
        panelController?.dropReceived()
    }

    func receiveDrop(_ urls: [URL], goal: Goal) {
        dragFinished()
        dropAccepted()
        Log.jobs.info("drop: \(urls.count) items, goal \(goal.rawValue, privacy: .public)")
        send(.dropped)
        start(urls, goal: goal)
    }

    func start(_ urls: [URL], goal: Goal) {
        dropLeavingItems()
        notice = nil
        pendingURLs = []
        if items.isEmpty {
            skippedCount = 0
            skippedNames = []
            batchNumber += 1
            sessionBatchCount = 0
        }
        sessionBatchCount += 1
        batchGoal = goal
        batchTarget = Self.target(for: goal, settings: settings)
        if let pending = pendingFollowUp {
            followUp = pending
            pendingFollowUp = nil
        }
        let batchID = UUID()
        batchTasks[batchID] = Task { [weak self] in
            await self?.process(urls, goal: goal)
            self?.batchTasks[batchID] = nil
        }
    }

    func cancel() {
        for task in batchTasks.values { task.cancel() }
    }

    func clear() {
        cancel()
        items = []
        skippedCount = 0
    }

    private func presentOpenPanel(completion: @escaping @MainActor ([URL]) -> Void) {
        #if DEBUG
        if let override = openPanelOverride {
            if let urls = override() { completion(urls) }
            return
        }
        #endif
        FilePanels.chooseFiles(completion: completion)
    }

    func chooseFiles(for goal: Goal) {
        presentOpenPanel { [weak self] urls in
            self?.send(.goalChosen)
            self?.start(urls, goal: goal)
        }
    }

    static func target(for goal: Goal, settings: AppSettings) -> Int? {
        goal == .customSize ? settings.targetBytes : goal.targetBytes
    }

    var resultDescription: ResultDescription? {
        ResultDescription.describe(results, target: sessionBatchCount == 1 ? batchTarget : nil)
    }

    var lastGoal: Goal { batchGoal ?? .auto }

    func chooseFilesThenGoal() {
        presentOpenPanel { [weak self] urls in self?.askForGoal(urls) }
    }

    func askForGoal(_ urls: [URL]) {
        pendingURLs = urls
        send(.filesChosen)
    }

    func receiveExternal(_ urls: [URL]) {
        let fileURLs = urls.filter(\.isFileURL)
        guard !fileURLs.isEmpty else { return }
        askForGoal(fileURLs)
    }

    func handleScreenshots(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        Log.jobs.info("screenshots: \(urls.count)")
        screenshotBatch = true
        send(.dropped)
        start(urls, goal: .auto)
    }

    func choose(_ goal: Goal) {
        let urls = pendingURLs
        guard !urls.isEmpty else { return }
        send(.goalChosen)
        start(urls, goal: goal)
    }

    func cancelGoalChoice() {
        pendingURLs = []
        send(.goalCancelled)
    }

    #if DEBUG
    func showForPreview(_ previewItems: [FileItem], target: Int? = nil) {
        items = previewItems
        batchTarget = target
    }
    #endif

    func remove(_ itemID: UUID) {
        guard let item = items.first(where: { $0.id == itemID }) else { return }
        if let result = item.result { deleteLater(result.outputURL) }
        withAnimation(Design.Motion.standard) {
            items.removeAll { $0.id == itemID }
        }
        Log.panel.info("removed one result, \(self.items.count) left")
        if items.isEmpty { send(.allItemsRemoved) }
    }

    func removeAll() {
        for item in items { if let result = item.result { deleteLater(result.outputURL) } }
        cancel()
        withAnimation(Design.Motion.standard) { items = [] }
        send(.allItemsRemoved)
    }

    private func deleteLater(_ url: URL) {
        let store = resultStore
        let delay = removalDelay
        Task.detached(priority: .utility) {
            if delay > .zero { try? await Task.sleep(for: delay) }
            store.remove(url)
        }
    }

    func openPreview(for result: JobResult) {
        Log.sharing.info("preview opened")
        loupeWindows.showPreview(original: result.sourceURL, result: result.outputURL)
    }

    func openComparison(for result: JobResult? = nil) {
        guard let result = result ?? results.first(where: { $0.passThrough == nil }) ?? results.first else { return }
        if result.outputKind == .pdf {
            loupeWindows.showPDF(original: result.sourceURL, result: result.outputURL)
        } else {
            loupeWindows.show(original: result.sourceURL, result: result.outputURL)
        }
    }

    func unlock(_ itemID: UUID, password: String) {
        guard let item = items.first(where: { $0.id == itemID }) else { return }
        items.removeAll { $0.id == itemID }
        sessionPasswords[item.sourceURL] = password
        let batchID = UUID()
        batchTasks[batchID] = Task { [weak self] in
            await self?.process([item.sourceURL], goal: item.goal, password: password)
            self?.batchTasks[batchID] = nil
        }
    }

    func hidePanel() {
        pendingURLs = []
        send(.closePressed)
    }

    func finishSession() {
        cancel()
        let finished = Set(items.map(\.id))
        skippedCount = 0
        sessionBatchCount = 0
        notice = nil
        sessionPasswords = [:]
        mergeInfos = [:]
        mergeOrder = []
        pastedSources = []
        swappedItems = []
        formatUndo = [:]
        skippedNames = []
        send(.closePressed)
        guard panelController != nil else {
            items = []
            return
        }
        leavingItems.formUnion(finished)
        Task { [weak self] in
            try? await Task.sleep(for: Self.slideOutDuration)
            self?.dropLeavingItems()
        }
    }

    static let slideOutDuration: Duration = .milliseconds(500)
    static let screenshotOfferDuration: Duration = .seconds(12)

    private func dropLeavingItems() {
        guard !leavingItems.isEmpty else { return }
        let leaving = leavingItems
        leavingItems = []
        items.removeAll { leaving.contains($0.id) }
    }

    func process(_ urls: [URL], goal: Goal, password: String? = nil, preference: OutputPreference? = nil) async {
        let intake = await Background.run {
            FileIntake().resolve(urls)
        }
        let knownSources = Set(items.map(\.sourceURL))
        let newItems = intake.items.filter { !knownSources.contains($0.url) }
        skippedCount += intake.skippedUnsupported
        skippedNames += intake.skippedNames

        let batchBytes = newItems.reduce(0) { $0 + $1.byteCount }
        let hasRoom = await Background.run { DiskSpace.hasRoom(forBatchOf: batchBytes) }
        guard hasRoom else {
            notice = "Not enough free disk space for these files."
            finishBatchIfIdle()
            return
        }

        var jobs = Job.batch(
            from: newItems, goal: goal, customTargetBytes: settings.targetBytes, preference: preference ?? settings.outputPreference)
        if let password { jobs = jobs.map { $0.with(password: password) } }
        guard !jobs.isEmpty else {
            if intake.skippedUnsupported > 0 {
                notice = "Not supported: \(Self.nameList(intake.skippedNames))"
            }
            finishBatchIfIdle()
            return
        }
        Log.jobs.info("batch: \(jobs.count) jobs, goal \(goal.rawValue, privacy: .public)")

        items.insert(contentsOf: jobs.map { FileItem(id: $0.id, sourceURL: $0.sourceURL, goal: goal, state: .queued) }, at: 0)
        loadThumbnails(for: jobs)

        var finished: [JobResult] = []
        for await event in scheduler.run(jobs) {
            apply(event)
            if case .finished(let result) = event {
                finished.append(result)
                prepareBetterQuality(for: result, goal: goal)
                let previous = saveChain
                saveChain = Task {
                    await previous?.value
                    await self.applySaveMode(to: result, itemID: result.jobID)
                }
            }
        }
        for index in items.indices where !items[index].state.isTerminal && jobs.contains(where: { $0.id == items[index].id }) {
            items[index].state = .cancelled
        }

        settings.addSavings(finished.reduce(0) { $0 + max(0, $1.originalBytes - $1.outputBytes) })
        historyStore.add(finished.map { HistoryEntry(result: $0, goal: goal) })
        reloadHistory()
        Task.detached(priority: .utility) { Cleanup.enforceSizeCap() }
        Log.jobs.info("batch finished: \(finished.count) results")
        finishBatchIfIdle()
        runFollowUp()
    }

    private func finishBatchIfIdle() {
        guard !isProcessing else { return }
        send(.jobsFinished(hasItems: !items.isEmpty))
        if !items.isEmpty {
            panelController?.resultShown(timeout: screenshotBatch ? Self.screenshotOfferDuration : PanelController.idleTimeout)
        }
        screenshotBatch = false
    }

    private func apply(_ event: JobEvent) {
        switch event {
        case .downloading(let id):
            update(id) { $0.state = .downloading }
        case .started(let id):
            update(id) { $0.state = .running(progress: 0) }
        case .pages(let id, let current, let total):
            update(id) { $0.pages = (current, total) }
        case .progress(let id, let fraction):
            update(id) { item in
                if case .running(let shown) = item.state, fraction - shown >= 0.02 || fraction >= 1 {
                    item.state = .running(progress: fraction)
                }
            }
        case .finished(let result):
            withAnimation(Design.Motion.standard) {
                update(result.jobID) { $0.state = .finished(result) }
            }
        case .failed(let id, let error):
            update(id) { $0.state = .failed(error) }
        case .cancelled(let id):
            update(id) { $0.state = .cancelled }
        case .batchFinished:
            break
        }
    }

    func update(_ id: UUID, _ change: (inout FileItem) -> Void) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        change(&items[index])
    }

    private func loadThumbnails(for jobs: [Job]) {
        for job in jobs where job.isReadable {
            let id = job.id
            let url = job.sourceURL
            if job.kind == .pdf {
                Task { [weak self] in
                    let box = await Background.run {
                        ImageBox(PDFDocument(url: url)?.page(at: 0)?.thumbnail(of: NSSize(width: 160, height: 160), for: .mediaBox))
                    }
                    guard let image = box.image else { return }
                    self?.update(id) { $0.thumbnail = image }
                }
                continue
            }
            if job.kind == .svg {
                Task { [weak self] in
                    let box = await Background.run {
                        ImageBox((try? Data(contentsOf: url)).flatMap(SVGEngine.render).map { NSImage(cgImage: $0, size: .zero) })
                    }
                    guard let image = box.image else { return }
                    self?.update(id) { $0.thumbnail = image }
                }
                continue
            }
            Task { [weak self] in
                let image = await Background.run {
                    Thumbnailer.thumbnail(for: url, maxPixelSize: 160)
                }
                guard let image else { return }
                self?.update(id) { $0.thumbnail = NSImage(image) }
            }
        }
    }
}
