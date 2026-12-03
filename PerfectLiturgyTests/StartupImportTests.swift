import Foundation
import SwiftData
import Testing
@testable import PerfectLiturgy

/// The launch import runs on a background context. It must fill an empty store once and
/// leave it alone on the next launch.
@Test func `the launch import fills an empty store from a catalogue once`() async throws {
    let folder = FileManager.default.temporaryDirectory
        .appending(path: "catalogue-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let json = """
    [{"id":"catalogue-en-1","language":"en","hymnNumber":1,"title":"Test hymn one",\
    "sections":[{"type":"verse","content":"Test verse one"}]}]
    """
    try Data(json.utf8).write(to: folder.appending(path: "hymns_en_catalogue.json"))
    let bundle = try #require(Bundle(url: folder))
    #expect(HymnBundles.urls(in: bundle).count == 1)

    let suite = "launch-import-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    let container = try HymnStore.make(inMemory: true)

    await HymnImportWorker(modelContainer: container).run(bundle: bundle, suiteName: suite)
    #expect(try ModelContext(container).fetchCount(FetchDescriptor<HymnRecord>()) == 1)
    #expect(defaults.string(forKey: "hymns.importSignature") != nil)

    await HymnImportWorker(modelContainer: container).run(bundle: bundle, suiteName: suite)
    #expect(try ModelContext(container).fetchCount(FetchDescriptor<HymnRecord>()) == 1)
}
