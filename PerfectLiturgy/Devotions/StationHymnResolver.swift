import Foundation
import SwiftData

nonisolated struct ResolvedStationHymn: Equatable, Identifiable, Sendable {
    var id: String
    var ref: StationHymnRef
    var hymnID: String
    var title: String
    var hymnNumber: Int
    var language: String
    var blocks: [HymnLyricBlock]
    var isLocal: Bool
}

enum StationHymnResolver {
    /// Resolves pack and local hymn refs. Missing hymns and missing sections are skipped.
    static func resolve(
        packHymns: [StationHymnRef],
        localHymns: [StationHymnRef],
        in context: ModelContext
    ) -> [ResolvedStationHymn] {
        var result: [ResolvedStationHymn] = []
        for ref in packHymns {
            if let resolved = resolve(ref, isLocal: false, in: context) {
                result.append(resolved)
            }
        }
        for ref in localHymns {
            if let resolved = resolve(ref, isLocal: true, in: context) {
                result.append(resolved)
            }
        }
        return result
    }

    static func resolve(
        _ ref: StationHymnRef,
        isLocal: Bool,
        in context: ModelContext
    ) -> ResolvedStationHymn? {
        guard let hymn = HymnImporter.record(language: ref.language, number: ref.hymnNumber, in: context) else {
            return nil
        }
        let sections = hymn.orderedSections
        let chosen: [HymnSectionRecord]
        if ref.sectionIds.isEmpty {
            chosen = sections
        } else {
            let wanted = Set(ref.sectionIds)
            chosen = sections.filter { wanted.contains($0.id) }
            if chosen.isEmpty { return nil }
        }
        let texts = chosen.map {
            HymnSectionText(type: HymnSectionKind(raw: $0.typeRaw), label: $0.label, content: $0.content)
        }
        let lyrics = texts.map(\.content).joined(separator: "\n\n")
        let blocks = HymnLyrics.blocks(sections: texts, lyrics: lyrics)
        return ResolvedStationHymn(
            id: "\(isLocal ? "local" : "pack")-\(hymn.id)-\(ref.sectionIds.joined(separator: ","))",
            ref: ref,
            hymnID: hymn.id,
            title: hymn.title,
            hymnNumber: hymn.hymnNumber,
            language: hymn.language,
            blocks: blocks,
            isLocal: isLocal
        )
    }
}
