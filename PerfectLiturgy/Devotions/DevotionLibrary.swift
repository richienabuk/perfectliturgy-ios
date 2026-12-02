import Foundation

/// Bundled devotion JSON, replaced by an Application Support file for that pack when one is present.
enum DevotionLibrary {
    static let supportFolder = "packs"

    static var applicationSupport: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appending(path: supportFolder, directoryHint: .isDirectory)
    }

    static func load(
        _ kind: DevotionKind,
        language: String,
        bundle: Bundle = .main,
        supportRoot: URL? = nil
    ) -> DevotionBody? {
        let root = supportRoot ?? applicationSupport
        let downloaded = root.appending(path: "\(kind.rawValue)-\(language).json")
        if FileManager.default.fileExists(atPath: downloaded.path),
           let data = try? Data(contentsOf: downloaded),
           let body = decode(kind, data: data) {
            return body
        }
        for url in bundledURLs(kind, language: language, bundle: bundle) {
            guard let data = try? Data(contentsOf: url), let body = decode(kind, data: data) else {
                continue
            }
            return body
        }
        return nil
    }

    static func decode(_ kind: DevotionKind, data: Data) -> DevotionBody? {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        switch kind {
        case .order:
            guard let file = try? decoder.decode(Envelope<[RawPart]>.self, from: data) else { return nil }
            let parts = ordered(file.data).map { raw in
                MassPart(
                    order: raw.order,
                    title: raw.title,
                    summary: raw.summary,
                    items: ordered(raw.items).map { item in
                        MassItem(
                            order: item.order,
                            title: item.title,
                            rubric: item.rubric,
                            text: item.text,
                            response: item.response
                        )
                    }
                )
            }
            return .order(language: file.language, parts: parts)
        case .rosary:
            guard let file = try? decoder.decode(Envelope<RawRosary>.self, from: data) else { return nil }
            let prayers = RosaryPrayers(
                sign: file.data.prayers.sign,
                creed: file.data.prayers.creed,
                ourFather: file.data.prayers.ourFather,
                hailMary: file.data.prayers.hailMary,
                gloryBe: file.data.prayers.gloryBe,
                fatima: file.data.prayers.fatima,
                hailHolyQueen: file.data.prayers.hailHolyQueen,
                closing: file.data.prayers.closing
            )
            let mysteries = ordered(file.data.mysteries).map { set in
                RosaryMysterySet(
                    order: set.order,
                    id: set.id ?? DevotionID.slug(set.title),
                    title: set.title,
                    days: set.days,
                    titles: ordered(set.titles).map(\.title)
                )
            }
            return .rosary(language: file.language, pack: RosaryPack(prayers: prayers, mysteries: mysteries))
        case .stations:
            guard let file = try? decoder.decode(Envelope<RawStationsPack>.self, from: data) else { return nil }
            let opening = StationOpening(
                title: file.data.opening.title,
                text: file.data.opening.text,
                hymns: file.data.opening.hymns ?? []
            )
            let stations = ordered(file.data.stations).map { raw in
                Station(
                    order: raw.order,
                    id: raw.id ?? DevotionID.slug(raw.title),
                    title: raw.title,
                    adoration: StationAdoration(
                        leader: StationSpokenLine(rubric: raw.adoration.leader.rubric, text: raw.adoration.leader.text),
                        all: StationSpokenLine(rubric: raw.adoration.all.rubric, text: raw.adoration.all.text)
                    ),
                    meditation: raw.meditation.leader.text,
                    prayers: raw.prayers.enumerated().map { index, prayer in
                        StationPrayerLine(order: index + 1, voice: prayer.voice, text: prayer.text)
                    },
                    commonPrayers: raw.commonPrayers,
                    hymns: raw.hymns ?? []
                )
            }
            let closing = StationClosing(
                intention: StationClosingIntention(
                    label: file.data.closing.intention.label,
                    text: file.data.closing.intention.text,
                    commonPrayers: file.data.closing.intention.commonPrayers
                ),
                ourLadyOfSorrows: StationMarianPrayer(
                    title: file.data.closing.ourLadyOfSorrows.title,
                    text: file.data.closing.ourLadyOfSorrows.text
                ),
                hymns: file.data.closing.hymns ?? []
            )
            let prayers = StationCommonPrayers(
                ourFather: file.data.prayers.ourFather,
                hailMary: file.data.prayers.hailMary,
                gloryBe: file.data.prayers.gloryBe
            )
            return .stations(
                language: file.language,
                pack: StationsPack(opening: opening, stations: stations, closing: closing, prayers: prayers)
            )
        case .litanies:
            guard let file = try? decoder.decode(Envelope<[RawLitany]>.self, from: data) else { return nil }
            let litanies = ordered(file.data).map { raw in
                Litany(
                    order: raw.order,
                    id: raw.id ?? DevotionID.slug(raw.title),
                    title: raw.title,
                    summary: raw.summary,
                    category: raw.category,
                    lines: ordered(raw.lines).map { line in
                        LitanyLine(order: line.order, call: line.call, response: line.response)
                    }
                )
            }
            return .litanies(language: file.language, litanies: litanies)
        case .prayers:
            guard let file = try? decoder.decode(Envelope<[RawPrayer]>.self, from: data) else { return nil }
            let prayers = ordered(file.data).map { raw in
                SpecialPrayer(
                    order: raw.order,
                    id: raw.id ?? DevotionID.slug(raw.title),
                    title: raw.title,
                    summary: raw.summary,
                    category: raw.category,
                    text: raw.text
                )
            }
            return .prayers(language: file.language, prayers: prayers)
        }
    }

    static func bundledURL(_ kind: DevotionKind, language: String, bundle: Bundle) -> URL? {
        bundledURLs(kind, language: language, bundle: bundle).first
    }

    /// Catalogue first, then fixture copies. A stale catalogue that fails decode does not block the fixture.
    static func bundledURLs(_ kind: DevotionKind, language: String, bundle: Bundle) -> [URL] {
        let names = [
            "\(kind.rawValue)_\(language)_catalogue",
            "\(kind.rawValue)_\(language)",
        ]
        let folders: [String?] = [
            nil,
            "Catalogues",
            "Devotions/Catalogues",
            "Fixtures",
            "Devotions/Fixtures",
        ]
        var urls: [URL] = []
        var seen: Set<URL> = []
        for name in names {
            for folder in folders {
                let url = if let folder {
                    bundle.url(forResource: name, withExtension: "json", subdirectory: folder)
                } else {
                    bundle.url(forResource: name, withExtension: "json")
                }
                guard let url, seen.insert(url).inserted else { continue }
                urls.append(url)
            }
        }
        if kind == .litanies {
            let folder = "litanies_\(language)"
            if let url = bundle.url(forResource: "litanies", withExtension: "json", subdirectory: folder),
               seen.insert(url).inserted {
                urls.append(url)
            }
        }
        return urls
    }

    private static func ordered<T>(_ values: [T], order: (T) -> Int) -> [T] {
        values.enumerated()
            .sorted { lhs, rhs in
                let left = order(lhs.element)
                let right = order(rhs.element)
                if left != right { return left < right }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }

    private static func ordered<T: Orderable>(_ values: [T]) -> [T] {
        ordered(values, order: \.order)
    }
}

private protocol Orderable {
    var order: Int { get }
}

private struct Envelope<Payload: Decodable>: Decodable {
    var language: String
    var data: Payload
}

private struct RawPart: Decodable, Orderable {
    var order: Int
    var title: String
    var summary: String?
    var items: [RawItem]
}

private struct RawItem: Decodable, Orderable {
    var order: Int
    var title: String
    var rubric: String?
    var text: String?
    var response: String?
}

private struct RawRosary: Decodable {
    var prayers: RawPrayers
    var mysteries: [RawMystery]
}

private struct RawPrayers: Decodable {
    var sign: String
    var creed: String
    var ourFather: String
    var hailMary: String
    var gloryBe: String
    var fatima: String
    var hailHolyQueen: String
    var closing: String
}

private struct RawMystery: Decodable, Orderable {
    var order: Int
    var id: String?
    var title: String
    var days: String?
    var titles: [RawMysteryTitle]
}

private struct RawMysteryTitle: Decodable, Orderable {
    var order: Int
    var title: String
}

private struct RawStationsPack: Decodable {
    var opening: RawStationOpening
    var stations: [RawStation]
    var closing: RawStationClosing
    var prayers: RawStationPrayers
}

private struct RawStationOpening: Decodable {
    var title: String
    var text: String
    var hymns: [StationHymnRef]?
}

private struct RawStation: Decodable, Orderable {
    var order: Int
    var id: String?
    var title: String
    var adoration: RawStationAdoration
    var meditation: RawStationMeditation
    var prayers: [RawStationPrayer]
    var commonPrayers: [String]
    var hymns: [StationHymnRef]?
}

private struct RawStationAdoration: Decodable {
    var leader: RawStationSpoken
    var all: RawStationSpoken
}

private struct RawStationSpoken: Decodable {
    var rubric: String?
    var text: String
}

private struct RawStationMeditation: Decodable {
    var leader: RawStationSpoken
}

private struct RawStationPrayer: Decodable {
    var voice: String
    var text: String
}

private struct RawStationClosing: Decodable {
    var intention: RawStationIntention
    var ourLadyOfSorrows: RawStationMarian
    var hymns: [StationHymnRef]?
}

private struct RawStationIntention: Decodable {
    var label: String
    var text: String
    var commonPrayers: [String]
}

private struct RawStationMarian: Decodable {
    var title: String
    var text: String
}

private struct RawStationPrayers: Decodable {
    var ourFather: String
    var hailMary: String
    var gloryBe: String
}

private struct RawLitany: Decodable, Orderable {
    var order: Int
    var id: String?
    var title: String
    var summary: String?
    var category: String?
    var lines: [RawLine]
}

private struct RawLine: Decodable, Orderable {
    var order: Int
    var call: String
    var response: String?
}

private struct RawPrayer: Decodable, Orderable {
    var order: Int
    var id: String?
    var title: String
    var summary: String?
    var category: String?
    var text: String
}

@MainActor
enum DevotionReader {
    private static var cache: [String: DevotionBody] = [:]

    static func load(_ kind: DevotionKind, language: String) -> DevotionBody? {
        let key = "\(kind.rawValue)-\(language)"
        if let cached = cache[key] {
            return cached
        }
        guard let body = DevotionLibrary.load(kind, language: language), !body.isEmpty else {
            return nil
        }
        cache[key] = body
        return body
    }

    static func forget(_ kind: DevotionKind, language: String) {
        cache["\(kind.rawValue)-\(language)"] = nil
    }
}

