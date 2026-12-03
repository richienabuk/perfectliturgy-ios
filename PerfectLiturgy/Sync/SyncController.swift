import BackgroundTasks
import Foundation
import Network
import SwiftData

@Observable
final class LinkMonitor {
    static let shared = LinkMonitor()

    private(set) var link = LinkKind.offline
    var onUpdate: (() -> Void)?

    private let monitor = NWPathMonitor()
    private var started = false

    func start() {
        guard !started else { return }
        started = true
        monitor.pathUpdateHandler = { @Sendable path in
            let next = LinkKind(
                online: path.status == .satisfied,
                metered: path.isExpensive || path.isConstrained
            )
            Task { @MainActor in
                guard LinkMonitor.shared.link != next else { return }
                LinkMonitor.shared.link = next
                LinkMonitor.shared.onUpdate?()
            }
        }
        monitor.start(queue: DispatchQueue(label: "com.perfectliturgy.link"))
    }
}

enum SyncRuntime {
    static var run: @MainActor () async -> SyncReport = {
        SyncReport(outcome: .connection, bookmarksKept: false)
    }

    static func configure(session: AppSession, packs: InstalledPacks, design: DesignPreferences) {
        run = {
            // A sync writes hymns, so it waits for the launch import to finish.
            await HymnStore.whenReady()
            let root = DevotionLibrary.applicationSupport
            let catalog = PackFiles.loadCatalog(root: root)?.packs ?? []
            return await ContentSync.run(
                installed: packs.ids,
                catalog: catalog,
                client: PackClient(
                    transport: LivePackTransport(),
                    apiBase: ServiceOrigin.apiBaseURL,
                    token: session.token
                ),
                context: HymnStore.shared.mainContext,
                packs: packs,
                supportRoot: root,
                defaults: .standard,
                mergeBookmarks: {
                    try await session.mergeBookmarks(client: .live, context: HymnStore.shared.mainContext)
                }
            )
        }
        SyncController.shared.autoSyncEnabled = { design.autoSync }
        SyncController.shared.signedIn = { session.isSignedIn }
    }
}

@Observable
final class SyncController {
    static let shared = SyncController()

    var showsSheet = false
    var phase: SyncPhase = .idle
    var link: () -> LinkKind = { LinkMonitor.shared.link }
    var autoSyncEnabled: () -> Bool = { true }
    var signedIn: () -> Bool = { true }
    var perform: () async -> SyncReport = { await SyncRuntime.run() }

    private var inFlight: Task<SyncReport, Never>?

    func requestManual() async {
        showsSheet = true
        guard signedIn() else {
            phase = .finished(SyncReport(outcome: .needsSignIn, bookmarksKept: false))
            return
        }
        if inFlight == nil { phase = .working }
        await run()
    }

    func runAutomatic() async {
        guard signedIn() else { return }
        guard SyncPolicy.allowsAutomatic(enabled: autoSyncEnabled(), link: link()) else { return }
        await run()
    }

    func cancel() {
        inFlight?.cancel()
    }

    private func run() async {
        if let inFlight {
            _ = await inFlight.value
            return
        }
        phase = .working
        let task = Task { await perform() }
        inFlight = task
        let report = await task.value
        inFlight = nil
        phase = .finished(report)
    }
}

nonisolated enum SyncPhase: Equatable, Sendable {
    case idle
    case working
    case finished(SyncReport)
}

/// Nonisolated so launch/expiration closures are not MainActor-isolated.
/// A MainActor handler registered with `using: nil` traps in
/// `_swift_task_checkIsolatedSwift` when BGTaskScheduler runs it off-main.
nonisolated enum BackgroundSync {
    static let identifier = "com.perfectliturgy.sync"

    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: nil) { task in
            handle(task)
        }
    }

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    private static func handle(_ task: BGTask) {
        guard let refresh = task as? BGAppRefreshTask else {
            task.setTaskCompleted(success: false)
            return
        }
        // BGAppRefreshTask is not Sendable; the box keeps completion on this side
        // of the MainActor hop so we never send the task into isolated work.
        let box = RefreshBox(refresh)
        let work = Task {
            let success = await performAutomatic()
            box.task.setTaskCompleted(success: success)
            schedule()
        }
        refresh.expirationHandler = {
            work.cancel()
            Task { @MainActor in SyncController.shared.cancel() }
        }
    }

    @MainActor
    private static func performAutomatic() async -> Bool {
        let allowed = SyncPolicy.allowsAutomatic(
            enabled: SyncController.shared.autoSyncEnabled(),
            link: SyncController.shared.link()
        )
        if allowed {
            await SyncController.shared.runAutomatic()
        }
        let phase = SyncController.shared.phase
        let failed = phase == .finished(SyncReport(outcome: .connection, bookmarksKept: false))
            || phase == .finished(SyncReport(outcome: .connection, bookmarksKept: true))
        return !failed
    }
}

/// Bridges a non-Sendable BG task across a Task boundary. Only `setTaskCompleted`
/// is called after MainActor work returns.
private nonisolated struct RefreshBox: @unchecked Sendable {
    let task: BGAppRefreshTask
    init(_ task: BGAppRefreshTask) { self.task = task }
}
