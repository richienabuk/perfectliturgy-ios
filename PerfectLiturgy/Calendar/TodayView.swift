import SwiftData
import SwiftUI

struct TodayView: View {
    @Environment(AppNavigation.self) private var navigation
    @Environment(InstalledPacks.self) private var packs
    @Environment(ReadingsPreferences.self) private var readings
    @Environment(LanguageSelection.self) private var selection
    @Environment(\.palette) private var palette
    @Environment(\.isWideLayout) private var isWide
    @Query(sort: \Bookmark.createdAt, order: .reverse) private var bookmarks: [Bookmark]
    @Environment(\.modelContext) private var modelContext
    @State private var savedRows: [SavedRow] = []
    /// False until the first readings load. The readings area shows placeholders until then.
    @State private var pageLoaded = false
    /// False until the hymn store is ready and saved rows have been read.
    @State private var savedLoaded = false
    @State private var cachedCalendar = CalendarOption.latinRite
    @State private var page = TodayPage(
        dateLine: TodayPageBuilder.dateLine(for: CivilDate(Date())),
        title: "",
        weekMark: nil,
        readings: []
    )

    private var todayTaskKey: String {
        "\(packs.ids.sorted().joined(separator: ","))|\(readings.calendarID)|\(readings.bibleVersionID(for: cachedCalendar.language) ?? "")"
    }

    private var calendar: CalendarOption { cachedCalendar }

    var body: some View {
        VStack(spacing: 0) {
            PLTopBar(isTabRoot: true)
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    if !page.title.isEmpty {
                        LiturgicalBanner(title: page.title, weekMark: page.weekMark)
                    }
                    readingsSection
                    forLater
                }
                .padding(.horizontal, isWide ? 28 : 20)
                .padding(.vertical, 24)
                .frame(maxWidth: isWide ? 840 : .infinity, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .background(palette.background.color)
        .navigationTitle("Today")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .navigationBar)
        .task { await loadSaved() }
        .task(id: todayTaskKey) { await reloadPage() }
        .onChange(of: bookmarks.map(\.key)) { _, _ in reloadSaved() }
        .onChange(of: packs.ids) { _, _ in reloadSaved() }
        .onChange(of: selection.code(for: .prayers)) { _, _ in reloadSaved() }
        .onChange(of: selection.code(for: .litanies)) { _, _ in reloadSaved() }
        .onReceive(NotificationCenter.default.publisher(for: .hymnStoreDidChange)) { _ in
            reloadSaved()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            PLEyebrow(text: page.dateLine)
            PLHeading(lead: "Readings and Hymns", emphasis: "for Mass today.", size: 40)
            Text("Readings and saved Hymns in your languages.")
                .font(AppFont.body())
                .foregroundStyle(palette.mutedForeground.color)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var readingsSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionHeader("Today's readings") {
                navigation.tab = .readings
            } link: {
                "Open readings"
            }
            if pageLoaded {
                VStack(spacing: 0) {
                    ForEach(Array(page.readings.enumerated()), id: \.element.id) { index, reading in
                        readingRow(reading)
                        if index < page.readings.count - 1 {
                            Rectangle()
                                .fill(palette.border.color)
                                .frame(height: 1)
                        }
                    }
                }
                .padding(.horizontal, isWide ? 4 : 0)
            } else {
                PlaceholderList(count: 3, label: "Loading readings")
                    .padding(.horizontal, isWide ? 4 : 0)
            }
        }
    }

    @MainActor
    private func reloadPage() async {
        refreshCalendar()
        let selected = cachedCalendar
        let bundle = Bundle(for: DesignPreferences.self)
        let lectionary = await LectionarySession.lectionary(
            calendarID: selected.id,
            packs: packs,
            bundle: bundle
        )
        let seedFallback: Lectionary? = lectionary.id == CalendarOption.latinRite.id
            ? nil
            : await LectionaryStore.shared.seed(bundle: bundle)
        let versions = await LectionarySession.bibleVersions()
        let pair = LectionarySession.textSource(
            selection: readings.bibleVersionID(for: selected.language),
            versions: versions
        )
        page = await TodayPageBuilder.load(
            date: CivilDate(Date()),
            calendar: selected,
            lectionary: lectionary,
            bible: pair.bible,
            source: pair.source,
            fallback: seedFallback
        )
        pageLoaded = true
    }

    private func refreshCalendar() {
        let root = DevotionLibrary.applicationSupport
        let installed = CalendarCatalog.installed(
            ids: packs.ids,
            catalog: PackFiles.loadCatalog(root: root)?.packs ?? [],
            root: root
        )
        cachedCalendar = CalendarCatalog.selection(
            storedID: readings.calendarID,
            in: CalendarCatalog.list(installed: installed)
        )
    }

    private var forLater: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionHeader("For later") {
                navigation.tab = .saved
            } link: {
                "See saved"
            }
            if !savedLoaded {
                PlaceholderList(count: 2, label: "Loading saved items")
            } else if savedRows.isEmpty {
                emptySavedCard
            } else {
                VStack(spacing: 8) {
                    ForEach(savedRows) { row in
                        savedCard(row)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func readingRow(_ reading: TodayReading) -> some View {
        if reading.opensReadings {
            Button {
                navigation.tab = .readings
            } label: {
                HStack {
                    Text(reading.label)
                        .font(AppFont.interface(size: 15, weight: .semibold))
                        .foregroundStyle(palette.primary.color)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.primary.color)
                }
                .padding(.vertical, 12)
                .frame(minHeight: ControlMetrics.minimumHeight, alignment: .center)
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel(reading.label)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                Text(reading.label)
                    .font(AppFont.interface(size: 15))
                    .foregroundStyle(palette.mutedForeground.color)
                    .layoutPriority(1)
                if !reading.reference.isEmpty {
                    Text(reading.reference)
                        .font(AppFont.interface(size: 15, weight: .semibold))
                        .foregroundStyle(palette.foreground.color)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 12)
            .frame(minHeight: ControlMetrics.minimumHeight, alignment: .center)
            .accessibilityElement(children: .combine)
        }
    }

    private func sectionHeader(_ title: String, action: @escaping () -> Void, link: () -> String) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(title)
                .font(AppFont.title(size: 26))
                .foregroundStyle(palette.foreground.color)
            Spacer(minLength: 8)
            Button(action: action) {
                HStack(spacing: 4) {
                    Text(link())
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                }
                .font(AppFont.interface(size: 15, weight: .semibold))
                .foregroundStyle(palette.foreground.color)
                .frame(minHeight: ControlMetrics.minimumHeight)
            }
            .buttonStyle(PressScaleButtonStyle())
        }
    }

    private func savedCard(_ row: SavedRow) -> some View {
        Group {
            if row.opens, let route = row.route {
                Button {
                    if let language = row.language, let kind = DevotionKind(rawValue: row.type) {
                        selection.select(language, for: kind)
                    }
                    navigation.path.append(route)
                } label: {
                    savedLabel(row)
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Open \(row.title)")
            } else {
                savedLabel(row)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(row.title). \(row.detail)")
            }
        }
    }

    private func savedLabel(_ row: SavedRow) -> some View {
        HStack(spacing: 12) {
            markTile(systemName: "bookmark")
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title)
                    .font(AppFont.interface(size: 16, weight: .semibold))
                    .foregroundStyle(row.opens ? palette.foreground.color : palette.mutedForeground.color)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(row.detail)
                    .font(AppFont.interface(size: 13))
                    .foregroundStyle(palette.mutedForeground.color)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if row.opens {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.mutedForeground.color)
                    .accessibilityHidden(true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: ControlMetrics.minimumHeight, alignment: .leading)
        .background(palette.secondary.color, in: RoundedRectangle(cornerRadius: Radius.lg))
    }

    /// Waits for the launch import, so a saved hymn is not reported as missing while it runs.
    private func loadSaved() async {
        await HymnStore.whenReady()
        reloadSaved()
    }

    private func reloadSaved() {
        guard HymnStore.isReady else { return }
        savedRows = SavedRows.rows(
            bookmarks,
            hymnLookup: { HymnImporter.record(id: $0, in: modelContext) },
            located: { bookmark in
                DevotionBookmarks.locate(
                    type: bookmark.type,
                    id: bookmark.itemId,
                    language: bookmark.language,
                    packId: bookmark.packId,
                    installed: packs.ids
                )
            },
            installed: packs.ids,
            catalogues: PackCatalogStore.shared.packs,
            limit: 5
        )
        savedLoaded = true
    }

    private var emptySavedCard: some View {
        Text("Save a hymn, a prayer, or a litany from its page.")
            .font(AppFont.body())
            .foregroundStyle(palette.mutedForeground.color)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func markTile(systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(palette.emphasis.color)
            .frame(width: 36, height: 36)
            .background(palette.card.color, in: RoundedRectangle(cornerRadius: Radius.md))
    }
}

#Preview {
    TodayView()
        .modelContainer(try! HymnStore.make(inMemory: true))
        .environment(ReadingsPreferences(defaults: UserDefaults(suiteName: "today-preview") ?? .standard))
        .environment(DesignPreferences())
        .environment(AppNavigation())
        .environment(InstalledPacks(defaults: UserDefaults(suiteName: "today-preview") ?? .standard))
        .environment(LanguageSelection(defaults: UserDefaults(suiteName: "today-preview") ?? .standard))
        .resolvePalette()
}
