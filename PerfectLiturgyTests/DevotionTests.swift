import Foundation
import Testing
@testable import PerfectLiturgy

private let samplePrayers = RosaryPrayers(
    sign: "Test sign.",
    creed: "Test creed.",
    ourFather: "Test our father.",
    hailMary: "Test hail mary.",
    gloryBe: "Test glory.",
    fatima: "Test fatima.",
    hailHolyQueen: "Test hail holy queen.",
    closing: "Test closing."
)

private let joyful = RosaryMysterySet(
    order: 1,
    id: "joyful",
    title: "Joyful",
    days: "Monday and Saturday",
    titles: [
        "The Annunciation",
        "The Visitation",
        "La Natividad",
        "El Nacimiento",
        "The Finding",
    ]
)

@Test func `plain rosary keeps each prayer once`() {
    let sections = RosaryGuide.plainSections(prayers: samplePrayers, set: joyful)
    #expect(sections.map(\.title) == ["Opening prayers", "Joyful mysteries", "Concluding prayers"])
    let openingTitles = sections[0].blocks.compactMap { block -> String? in
        if case .prayer(let title, _) = block { return title }
        return nil
    }
    #expect(openingTitles == [
        "Sign of the Cross",
        "Apostles' Creed",
        "Our Father",
        "Hail Mary",
        "Glory Be",
        "Fatima Prayer",
    ])
    let mysteryTitles = sections[1].blocks.compactMap { block -> String? in
        if case .mystery(_, let title) = block { return title }
        return nil
    }
    #expect(mysteryTitles == joyful.titles)
    #expect(sections[2].blocks.contains { block in
        if case .prayer(let title, let text) = block {
            return title == "Hail, Holy Queen" && text == "Test hail holy queen."
        }
        return false
    })
}

@Test func `plain rosary extras stay on the device`() throws {
    let suite = "rosary-plain-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defaults.removePersistentDomain(forName: suite)
    let first = RosaryPlainStore(defaults: defaults)
    #expect(!first.usesPlainView)
    first.setPlainView(true)
    let prayer = RosaryExtraItem.prayer(id: "our-father", language: "en", title: "Our Father")
    first.add(prayer)
    first.add(prayer)
    #expect(first.extras.count == 1)
    #expect(first.contains(prayer))

    let second = RosaryPlainStore(defaults: defaults)
    #expect(second.usesPlainView)
    #expect(second.extras.count == 1)
    #expect(second.extras[0].titleSnapshot == "Our Father")
    second.remove(id: second.extras[0].id)
    #expect(second.extras.isEmpty)
}

@Test func `a five mystery rosary has 81 steps`() {
    let steps = RosaryGuide.steps(prayers: samplePrayers, set: joyful)
    #expect(steps.count == 81)
    #expect(steps.count == RosaryGuide.stepCount)
    #expect(steps.map(\.index) == Array(0..<81))

    #expect(steps[0].title == "Sign of the Cross")
    #expect(steps[0].cue == "AT THE CRUCIFIX")
    #expect(steps[0].text == "Test sign.")
    #expect(steps[1].cue == "HOLDING THE CRUCIFIX")
    #expect(steps[2].cue == "FIRST LARGE BEAD")
    #expect(steps[3].cue == "FOR FAITH")
    #expect(steps[4].cue == "FOR HOPE")
    #expect(steps[5].cue == "FOR CHARITY")
    #expect(steps[7].cue == "OPTIONAL PRAYER AFTER THE GLORY BE")

    #expect(steps[8].isMeditation)
    #expect(steps[8].kindLabel == "MEDITATION")
    #expect(steps[8].text == "Consider the annunciation. Hold this moment in prayer as you begin the decade.")
    #expect(steps[8].beads == .waiting)
    #expect(steps[10].beads == .hailMary(1))
    #expect(steps[19].beads == .hailMary(10))
    #expect(steps[20].beads == .complete)
    #expect(steps[22].mysteryTitle == "The Visitation")
    #expect(steps[22].text.contains("the visitation"))

    let hailMarys = steps.filter { $0.cue == "ON THIS BEAD" || $0.cue == "FOR FAITH" || $0.cue == "FOR HOPE" || $0.cue == "FOR CHARITY" }
    #expect(hailMarys.count == 53)
    #expect(steps.filter { $0.beads == .hailMary(1) }.count == 5)

    #expect(steps[78].title == "Hail, Holy Queen")
    #expect(steps[79].title == "Concluding prayer")
    #expect(steps[80].title == "Sign of the Cross")
    #expect(steps[80].beads == nil)
}

@Test func `the meditation drops a leading article`() {
    #expect(RosaryGuide.meditationLine(for: "The Annunciation") == "Consider the annunciation. Hold this moment in prayer as you begin the decade.")
    #expect(RosaryGuide.meditationLine(for: "La Anunciación") == "Consider the anunciación. Hold this moment in prayer as you begin the decade.")
    #expect(RosaryGuide.meditationLine(for: "El Nacimiento") == "Consider the nacimiento. Hold this moment in prayer as you begin the decade.")
}

@Test func `today's mysteries follow the weekday`() {
    #expect(RosaryGuide.suggestedID(weekday: 1) == "glorious")
    #expect(RosaryGuide.suggestedID(weekday: 2) == "joyful")
    #expect(RosaryGuide.suggestedID(weekday: 3) == "sorrowful")
    #expect(RosaryGuide.suggestedID(weekday: 4) == "glorious")
    #expect(RosaryGuide.suggestedID(weekday: 5) == "luminous")
    #expect(RosaryGuide.suggestedID(weekday: 6) == "sorrowful")
    #expect(RosaryGuide.suggestedID(weekday: 7) == "joyful")
}

@Test func `a language that is not installed offers downloads`() {
    let catalog = PackSeed.rows
    let missing = DevotionLanguageChoice(.rosary, requested: "la", installed: ["en"], catalog: catalog)
    #expect(missing.offersDownloads)
    #expect(missing.message == "Latin is not on this device.")
    #expect(missing.active == "en")

    let unknown = DevotionLanguageChoice(.rosary, requested: "efi", installed: ["en", "la"], catalog: catalog)
    #expect(unknown.offersDownloads)
    #expect(unknown.message == "This language is not on this device.")

    let ready = DevotionLanguageChoice(.rosary, requested: nil, installed: ["la", "en"], catalog: catalog)
    #expect(!ready.offersDownloads)
    #expect(ready.active == "en")
    #expect(ready.buttonTitle == "English")
    #expect(ready.languages.map(\.name) == ["English", "Latin"])

    let none = DevotionLanguageChoice(.rosary, requested: nil, installed: [], catalog: catalog)
    #expect(none.offersDownloads)
    #expect(none.buttonTitle == "Language")
}

private func catalogRow(_ id: String, type: String, language: String, name: String, languageName: String? = nil) -> PackRecord {
    PackRecord(packId: id, type: type, language: language, languageName: languageName, displayName: name, mode: "download")
}

@Test func `a pack type lists only the languages its packs have, named by the pack list`() {
    let catalog = [
        catalogRow("hymns-en", type: "hymns", language: "en", name: "English Hymns", languageName: "English"),
        catalogRow("hymns-efik", type: "hymns", language: "efik", name: "Efik Hymns", languageName: "Efik"),
        catalogRow("hymns-ha", type: "hymns", language: "ha", name: "Hausa Hymns", languageName: "Hausa"),
        catalogRow("stations-efik", type: "stations", language: "efik", name: "Stations of the Cross", languageName: "Efik"),
        catalogRow("litanies-pt", type: "litanies", language: "pt", name: "Litanies · Portuguese", languageName: "Portuguese"),
    ]
    let hymns = PackLanguages.list(codes: ["ha", "efik", "en"], type: "hymns", in: catalog)
    #expect(hymns.map(\.name) == ["English", "Efik", "Hausa"])

    // Stations has Efik only, so that is the whole list and the one in use.
    let stations = DevotionLanguageChoice(.stations, requested: nil, installed: ["efik"], catalog: catalog)
    #expect(stations.languages.map(\.name) == ["Efik"])
    #expect(stations.active == "efik")
    #expect(stations.buttonTitle == "Efik")
    #expect(!stations.offersDownloads)

    // A language the app has never heard of shows with no new release.
    let litanies = DevotionLanguageChoice(.litanies, requested: "pt", installed: ["pt"], catalog: catalog)
    #expect(litanies.buttonTitle == "Portuguese")
    #expect(litanies.active == "pt")
}

@Test func `a language name is the catalog name, then the display name, then the code`() {
    let named = catalogRow("rosary-pt", type: "rosary", language: "pt", name: "Rosary · Portuguese", languageName: "Portuguese")
    let unnamed = catalogRow("rosary-sw", type: "rosary", language: "sw", name: "Rosary · Swahili")
    #expect(PackLanguages.language(code: "pt", type: "rosary", in: [named]).name == "Portuguese")
    #expect(PackLanguages.language(code: "sw", type: "rosary", in: [unnamed]).name == "Rosary · Swahili")
    #expect(PackLanguages.language(code: "xx", type: "rosary", in: [named, unnamed]).name == "xx")
}

@Test func `the language chosen for a pack type is kept, and one type never moves another`() throws {
    let suite = "language-selection-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }

    let selection = LanguageSelection(defaults: defaults)
    #expect(selection.code(for: .litanies) == nil)
    selection.select("la", for: PackLanguages.hymnsType)
    selection.select("pt", for: .litanies)
    #expect(selection.code(for: .prayers) == nil)

    // A new instance stands in for a relaunch.
    let again = LanguageSelection(defaults: defaults)
    #expect(again.code(for: PackLanguages.hymnsType) == "la")
    #expect(again.code(for: .litanies) == "pt")
    #expect(again.code(for: .prayers) == nil)

    again.select(nil, for: PackLanguages.hymnsType)
    #expect(LanguageSelection(defaults: defaults).code(for: PackLanguages.hymnsType) == nil)
    #expect(LanguageSelection(defaults: defaults).code(for: .litanies) == "pt")
}

@Test func `english and latin devotion packs open offline`() throws {
    for kind in DevotionKind.allCases {
        for language in ["en", "la"] {
            let body = try #require(DevotionLibrary.load(kind, language: language, supportRoot: emptySupport()))
            #expect(body.language == language)
            #expect(!body.isEmpty)
        }
    }
    guard case .rosary(_, let pack) = DevotionLibrary.load(.rosary, language: "en", supportRoot: emptySupport()) else {
        Issue.record("English rosary did not load")
        return
    }
    let set = try #require(pack.mysteries.first { $0.titles.count == 5 })
    #expect(RosaryGuide.steps(prayers: pack.prayers, set: set).count == 81)
}

@Test func `parts and lines sort by order`() throws {
    let json = """
    {"language":"en","data":[{"order":2,"title":"Second","items":[{"order":2,"title":"Later","text":"Line one\\nLine two"},{"order":1,"title":"Earlier"}]},{"order":1,"title":"First","summary":"Gather.","items":[]}]}
    """
    let body = try #require(DevotionLibrary.decode(.order, data: Data(json.utf8)))
    guard case .order(_, let parts) = body else {
        Issue.record("Expected an order pack")
        return
    }
    #expect(parts.map(\.title) == ["First", "Second"])
    #expect(parts[1].items.map(\.title) == ["Earlier", "Later"])
    #expect(parts[1].items[1].text == "Line one\nLine two")
}

@Test func `an application support file replaces the bundle`() throws {
    let root = emptySupport()
    let url = root.appending(path: "rosary-en.json")
    let json = """
    {"language":"en","data":{"prayers":{"sign":"Support sign.","creed":"C","our_father":"F","hail_mary":"H","glory_be":"G","fatima":"P","hail_holy_queen":"Q","closing":"K"},"mysteries":[{"order":1,"id":"joyful","title":"Joyful","days":"Monday and Saturday","titles":[{"order":1,"title":"The Annunciation"},{"order":2,"title":"The Visitation"},{"order":3,"title":"The Nativity"},{"order":4,"title":"The Presentation"},{"order":5,"title":"The Finding"}]}]}}
    """
    try json.write(to: url, atomically: true, encoding: .utf8)
    guard case .rosary(_, let pack) = DevotionLibrary.load(.rosary, language: "en", supportRoot: root) else {
        Issue.record("Support rosary did not load")
        return
    }
    #expect(pack.prayers.sign == "Support sign.")
    #expect(RosaryGuide.steps(prayers: pack.prayers, set: pack.mysteries[0]).count == 81)
}

@Test func `stations pack walks opening stations and closing`() throws {
    let json = """
    {"language":"en","data":{"opening":{"title":"Test opening","text":"Open.","hymns":[{"language":"en","hymn_number":1,"section_ids":["v1"]}]},"stations":[{"order":2,"id":"later","title":"Later","adoration":{"leader":{"rubric":"kneel","text":"L2"},"all":{"text":"A2"}},"meditation":{"leader":{"text":"M2"}},"prayers":[{"voice":"all","text":"P2"}],"common_prayers":["our_father"],"hymns":[]},{"order":1,"id":"first","title":"First","adoration":{"leader":{"text":"L1"},"all":{"text":"A1"}},"meditation":{"leader":{"text":"M1"}},"prayers":[{"voice":"all","text":"P1"},{"voice":"leader","text":"P1b"}],"common_prayers":["our_father","hail_mary","glory_be"],"hymns":[]}],"closing":{"intention":{"label":"In conclusion","text":"For the Holy Father.","common_prayers":["our_father","hail_mary","glory_be"]},"our_lady_of_sorrows":{"title":"Our Lady","text":"Marian."},"hymns":[]},"prayers":{"our_father":"Father.","hail_mary":"Mary.","glory_be":"Glory."}}}
    """
    let body = try #require(DevotionLibrary.decode(.stations, data: Data(json.utf8)))
    guard case .stations(_, let pack) = body else {
        Issue.record("Expected a stations pack")
        return
    }
    #expect(pack.opening.title == "Test opening")
    #expect(pack.stations.map(\.title) == ["First", "Later"])
    #expect(pack.stations[0].adoration.leader.text == "L1")
    #expect(pack.stations[0].prayers.map(\.text) == ["P1", "P1b"])
    #expect(pack.stations[0].commonPrayers == ["our_father", "hail_mary", "glory_be"])
    #expect(pack.prayers.text(for: "hail_mary") == "Mary.")
    #expect(pack.closing.ourLadyOfSorrows.title == "Our Lady")
    #expect(pack.opening.hymns == [StationHymnRef(language: "en", hymnNumber: 1, sectionIds: ["v1"])])

    let steps = StationsGuide.steps(in: pack)
    #expect(steps.count == 4)
    #expect(steps == [.opening, .station(order: 1), .station(order: 2), .closing])
    #expect(StationsGuide.neighbor(of: .opening, in: pack, delta: 1) == .station(order: 1))
    #expect(StationsGuide.neighbor(of: .closing, in: pack, delta: -1) == .station(order: 2))
    #expect(StationsGuide.neighbor(of: .closing, in: pack, delta: 1) == nil)
}

@Test func `bundled stations include opening fourteen stations and closing`() throws {
    guard case .stations(_, let pack) = DevotionLibrary.load(.stations, language: "en") else {
        Issue.record("Bundled English stations did not load")
        return
    }
    #expect(pack.stations.count == 14)
    #expect(StationsGuide.steps(in: pack).count == 16)
    #expect(!pack.opening.text.isEmpty)
    #expect(!pack.stations[0].meditation.isEmpty)
    #expect(!pack.stations[0].adoration.leader.text.isEmpty)
    #expect(pack.stations[0].commonPrayers == ["our_father", "hail_mary", "glory_be"])
    #expect(!pack.prayers.ourFather.isEmpty)
    #expect(!pack.closing.ourLadyOfSorrows.text.isEmpty)
}

@Test func `fixture stations stay as test lines`() throws {
    let url = try #require(
        Bundle.main.url(forResource: "stations_en", withExtension: "json", subdirectory: "Fixtures")
            ?? Bundle.main.url(forResource: "stations_en", withExtension: "json")
            ?? Bundle(for: DesignPreferences.self).url(forResource: "stations_en", withExtension: "json", subdirectory: "Devotions/Fixtures")
            ?? Bundle(for: DesignPreferences.self).url(forResource: "stations_en", withExtension: "json")
    )
    // Prefer the repo fixture file when the test host does not flatten resource folders.
    let fixtureURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appending(path: "PerfectLiturgy/Devotions/Fixtures/stations_en.json")
    let data = try Data(contentsOf: FileManager.default.fileExists(atPath: fixtureURL.path) ? fixtureURL : url)
    guard case .stations(_, let pack) = DevotionLibrary.decode(.stations, data: data) else {
        Issue.record("Fixture stations did not decode")
        return
    }
    #expect(pack.opening.title == "Test opening")
    #expect(pack.stations[0].meditation == "Test reflection.")
}

@Test func `station hymn attachments survive a relaunch of the store`() throws {
    let suite = "stations-hymns-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defaults.removePersistentDomain(forName: suite)
    let first = StationHymnAttachments(defaults: defaults)
    let ref = StationHymnRef(language: "en", hymnNumber: 12, sectionIds: ["v1"])
    first.attach(ref, language: "en", step: .station(order: 3))
    first.attach(ref, language: "en", step: .station(order: 3))
    #expect(first.hymns(language: "en", step: .station(order: 3)) == [ref])

    let second = StationHymnAttachments(defaults: defaults)
    #expect(second.hymns(language: "en", step: .station(order: 3)) == [ref])
    second.remove(ref, language: "en", step: .station(order: 3))
    #expect(second.hymns(language: "en", step: .station(order: 3)).isEmpty)
}

@Test func `reader text follows the heading and body scales`() {
    let small = ReadingScale(headings: 0.8, body: 0.8)
    let large = ReadingScale(headings: 1.4, body: 1.4)
    #expect(large.size(for: DevotionText.part) > small.size(for: DevotionText.part))
    #expect(large.size(for: DevotionText.item) > small.size(for: DevotionText.item))
    #expect(large.size(for: DevotionText.prayer) > small.size(for: DevotionText.prayer))
    #expect(large.size(for: DevotionText.response) > small.size(for: DevotionText.response))
    #expect(DevotionText.part == .partTitle)
    #expect(DevotionText.prayer == .prayer)
}

@Test func `litanies start installed with english and latin`() throws {
    let suite = "devotion-packs-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defaults.removePersistentDomain(forName: suite)
    let packs = InstalledPacks(defaults: defaults)
    #expect(packs.languages(for: .litanies) == ["en", "la"])
    #expect(packs.languages(for: .stations) == ["en", "la"])
    packs.remove("rosary-la")
    #expect(packs.languages(for: .rosary) == ["en"])
    let choice = DevotionLanguageChoice(.rosary, requested: "la", installed: packs.languages(for: .rosary), catalog: PackSeed.rows)
    #expect(choice.offersDownloads)
}

private func emptySupport() -> URL {
    let root = FileManager.default.temporaryDirectory
        .appending(path: "pl-devotions-\(UUID().uuidString)", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    return root
}
