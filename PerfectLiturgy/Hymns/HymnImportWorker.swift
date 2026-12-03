import Foundation
import SwiftData

/// Runs the launch import on its own context, so the work never blocks the main thread.
/// `HymnStore.startImport()` creates one of these and waits for it.
@ModelActor
actor HymnImportWorker {
    /// `suiteName` is nil for the app's standard defaults. Tests pass a throwaway suite.
    /// It is a string and not a `UserDefaults`, so nothing non-Sendable crosses into the actor.
    func run(bundle: Bundle = .main, suiteName: String? = nil) {
        let defaults = suiteName.flatMap { UserDefaults(suiteName: $0) } ?? .standard
        HymnImporter.startupImport(into: modelContext, bundle: bundle, defaults: defaults)
    }
}
