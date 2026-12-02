import SwiftData
import SwiftUI
import UIKit

struct StationsView: View {
    @Environment(InstalledPacks.self) private var packs
    @Environment(LanguageSelection.self) private var selection
    private let catalog = PackCatalogStore.shared
    @Environment(AppNavigation.self) private var navigation
    @Environment(\.palette) private var palette
    @Environment(\.splitsColumns) private var splitsColumns

    @State private var showsLanguages = false
    @State private var openDownloads = false
    @State private var selectedStep: StationsStep?

    private var choice: DevotionLanguageChoice {
        DevotionLanguageChoice(.stations, requested: selection.code(for: .stations), installed: packs.languages(for: .stations), catalog: catalog.packs)
    }

    private var pack: StationsPack? {
        guard let language = choice.active, !choice.offersDownloads else { return nil }
        guard case .stations(_, let pack) = DevotionReader.load(.stations, language: language) else { return nil }
        return pack.stations.isEmpty ? nil : pack
    }

    private var missingCopy: String {
        if choice.offersDownloads {
            return choice.unavailableMessage
        }
        if choice.active != nil, pack == nil {
            return "This Stations pack could not be opened. Try Downloads, or remove and install it again."
        }
        return choice.unavailableMessage
    }

    var body: some View {
        DevotionScreen(title: "Stations of the Cross") {
            Group {
                if splitsColumns {
                    HStack(spacing: 0) {
                        list.frame(maxWidth: 440)
                        Rectangle().fill(palette.border.color).frame(width: 1)
                        detailColumn
                    }
                } else {
                    list
                }
            }
        }
        .sheet(isPresented: $showsLanguages, onDismiss: openDownloadsIfNeeded) {
            LanguageSheet(
                title: DevotionKind.stations.languageTitle,
                languages: choice.languages,
                selected: choice.active,
                onSelect: { selection.select($0, for: .stations) },
                onDownload: { openDownloads = true }
            )
        }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                DevotionHeading(title: "Stations of the Cross", support: DevotionKind.stations.support)
                languageButton
                if let pack {
                    DevotionListRow(title: pack.opening.title, subtitle: "Opening prayer") {
                        open(.opening)
                    }
                    ForEach(pack.stations) { station in
                        DevotionListRow(
                            number: String(format: "%02d", station.order),
                            title: station.title
                        ) {
                            open(.station(order: station.order))
                        }
                    }
                    DevotionListRow(title: pack.closing.ourLadyOfSorrows.title, subtitle: pack.closing.intention.label) {
                        open(.closing)
                    }
                    PLButton(title: "Begin the stations") {
                        open(.opening)
                    }
                    .padding(.top, 8)
                } else {
                    DevotionMissingLanguage(message: missingCopy) {
                        navigation.path.append(AppRoute.downloads)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var detailColumn: some View {
        Group {
            if let step = activeStep {
                StationStepView(step: step, showsChrome: false) { selectedStep = $0 }
            } else {
                Text("Choose a station.")
                    .font(AppFont.body())
                    .foregroundStyle(palette.mutedForeground.color)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var activeStep: StationsStep? {
        guard let pack else { return nil }
        let steps = StationsGuide.steps(in: pack)
        if let selectedStep, steps.contains(selectedStep) {
            return selectedStep
        }
        return steps.first
    }

    private var languageButton: some View {
        LanguageButton(title: choice.buttonTitle, accessibilityLabel: "Stations language") {
            showsLanguages = true
        }
    }

    private func open(_ step: StationsStep) {
        if splitsColumns {
            selectedStep = step
        } else {
            navigation.path.append(AppRoute.stationStep(step))
        }
    }

    private func openDownloadsIfNeeded() {
        guard openDownloads else { return }
        openDownloads = false
        navigation.path.append(AppRoute.downloads)
    }
}

struct StationStepView: View {
    let step: StationsStep
    var showsChrome: Bool = true
    var onStep: ((StationsStep) -> Void)? = nil

    @Environment(InstalledPacks.self) private var packs
    @Environment(LanguageSelection.self) private var selection
    private let catalog = PackCatalogStore.shared
    @Environment(AppNavigation.self) private var navigation
    @Environment(\.palette) private var palette
    @Environment(\.isWideLayout) private var isWide
    @Environment(\.modelContext) private var modelContext

    private let attachments = StationHymnAttachments.shared
    @State private var showsHymnPicker = false

    private var choice: DevotionLanguageChoice {
        DevotionLanguageChoice(.stations, requested: selection.code(for: .stations), installed: packs.languages(for: .stations), catalog: catalog.packs)
    }

    private var language: String? { choice.active }

    private var pack: StationsPack? {
        guard let language, !choice.offersDownloads else { return nil }
        guard case .stations(_, let pack) = DevotionReader.load(.stations, language: language) else { return nil }
        return pack
    }

    private var steps: [StationsStep] {
        guard let pack else { return [] }
        return StationsGuide.steps(in: pack)
    }

    private var stepIndex: Int? {
        steps.firstIndex(of: step)
    }

    var body: some View {
        Group {
            if showsChrome {
                DevotionScreen(title: step.title) {
                    bodyContent
                }
            } else {
                bodyContent
            }
        }
        .accessibilityIdentifier(accessibilityID)
        .sheet(isPresented: $showsHymnPicker) {
            if let language {
                StationHymnPicker(language: language, step: step)
            }
        }
    }

    private var accessibilityID: String {
        switch step {
        case .opening: "station.opening"
        case .station(let order): "station.\(order)"
        case .closing: "station.closing"
        }
    }

    private var bodyContent: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let pack, let language {
                        stepBody(pack: pack, language: language)
                    } else {
                        DevotionMissingLanguage(message: choice.unavailableMessage) {
                            navigation.path.append(AppRoute.downloads)
                        }
                    }
                }
                .devotionColumn(isWide: isWide, maxWidth: 760)
            }
            if pack != nil {
                footer
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(palette.background.color)
    }

    @ViewBuilder
    private func stepBody(pack: StationsPack, language: String) -> some View {
        switch step {
        case .opening:
            openingBody(pack.opening, language: language)
        case .station(let order):
            if let station = pack.stations.first(where: { $0.order == order }) {
                stationBody(station, language: language, prayers: pack.prayers)
            } else {
                Text("This station is not in the pack.")
                    .font(AppFont.body())
                    .foregroundStyle(palette.mutedForeground.color)
            }
        case .closing:
            closingBody(pack.closing, language: language, prayers: pack.prayers)
        }
    }

    private func openingBody(_ opening: StationOpening, language: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            ReadingText(text: opening.title, role: DevotionText.part)
            ReadingText(text: opening.text, role: DevotionText.prayer)
            hymnSection(packHymns: opening.hymns, language: language)
        }
    }

    private func stationBody(_ station: Station, language: String, prayers: StationCommonPrayers) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if let image = StationArt.image(order: station.order) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: 235)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.md))
                    .accessibilityLabel(station.title)
            }
            ReadingText(text: station.title, role: DevotionText.part)

            spokenBlock(eyebrow: "ADORATION", line: station.adoration.leader, voice: "Leader")
            spokenBlock(eyebrow: nil, line: station.adoration.all, voice: "All")

            VStack(alignment: .leading, spacing: 8) {
                Text("MEDITATION")
                    .font(AppFont.eyebrow())
                    .tracking(AppFont.eyebrowTracking)
                    .foregroundStyle(palette.mutedForeground.color)
                Text("Leader")
                    .font(AppFont.interface(size: 13, weight: .semibold))
                    .foregroundStyle(palette.emphasis.color)
                ReadingText(text: station.meditation, role: DevotionText.prayer)
            }

            ForEach(station.prayers) { prayer in
                PLCard(fill: .refrain) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(voiceLabel(prayer.voice).uppercased())
                            .font(AppFont.eyebrow())
                            .tracking(AppFont.eyebrowTracking)
                            .foregroundStyle(palette.primary.color)
                        ReadingText(text: prayer.text, role: DevotionText.response)
                    }
                }
            }

            commonPrayers(station.commonPrayers, from: prayers)
            hymnSection(packHymns: station.hymns, language: language)
        }
    }

    private func closingBody(_ closing: StationClosing, language: String, prayers: StationCommonPrayers) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text(closing.intention.label.uppercased())
                    .font(AppFont.eyebrow())
                    .tracking(AppFont.eyebrowTracking)
                    .foregroundStyle(palette.mutedForeground.color)
                ReadingText(text: closing.intention.text, role: DevotionText.prayer)
            }
            commonPrayers(closing.intention.commonPrayers, from: prayers)

            ReadingText(text: closing.ourLadyOfSorrows.title, role: DevotionText.part)
            ReadingText(text: closing.ourLadyOfSorrows.text, role: DevotionText.prayer)

            hymnSection(packHymns: closing.hymns, language: language)
        }
    }

    private func spokenBlock(eyebrow: String?, line: StationSpokenLine, voice: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let eyebrow {
                Text(eyebrow)
                    .font(AppFont.eyebrow())
                    .tracking(AppFont.eyebrowTracking)
                    .foregroundStyle(palette.mutedForeground.color)
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(voice)
                    .font(AppFont.interface(size: 13, weight: .semibold))
                    .foregroundStyle(palette.emphasis.color)
                if let rubric = line.rubric, !rubric.isEmpty {
                    Text("(\(rubric))")
                        .font(AppFont.interface(size: 13))
                        .foregroundStyle(palette.mutedForeground.color)
                }
            }
            ReadingText(text: line.text, role: DevotionText.prayer)
        }
    }

    private func commonPrayers(_ keys: [String], from prayers: StationCommonPrayers) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(keys, id: \.self) { key in
                if let text = prayers.text(for: key) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(prayers.label(for: key).uppercased())
                            .font(AppFont.eyebrow())
                            .tracking(AppFont.eyebrowTracking)
                            .foregroundStyle(palette.mutedForeground.color)
                        ReadingText(text: text, role: DevotionText.response)
                    }
                }
            }
        }
    }

    private func hymnSection(packHymns: [StationHymnRef], language: String) -> some View {
        let local = attachments.hymns(language: language, step: step)
        let resolved = StationHymnResolver.resolve(packHymns: packHymns, localHymns: local, in: modelContext)
        return VStack(alignment: .leading, spacing: 12) {
            Text("HYMN")
                .font(AppFont.eyebrow())
                .tracking(AppFont.eyebrowTracking)
                .foregroundStyle(palette.mutedForeground.color)
            if resolved.isEmpty {
                Text("No hymn is attached yet.")
                    .font(AppFont.interface(size: 14))
                    .foregroundStyle(palette.mutedForeground.color)
            }
            ForEach(resolved) { hymn in
                hymnCard(hymn, language: language)
            }
            PLButton(title: "Attach hymns", kind: .outline) {
                showsHymnPicker = true
            }
        }
    }

    private func hymnCard(_ hymn: ResolvedStationHymn, language: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(String(hymn.hymnNumber))
                    .font(AppFont.interface(size: 14, weight: .semibold))
                    .foregroundStyle(palette.emphasis.color)
                Text(hymn.title)
                    .font(AppFont.interface(size: 16, weight: .semibold))
                    .foregroundStyle(palette.foreground.color)
                Spacer(minLength: 8)
                if hymn.isLocal {
                    Button("Remove") {
                        attachments.remove(hymn.ref, language: language, step: step)
                    }
                    .font(AppFont.interface(size: 13, weight: .semibold))
                    .foregroundStyle(palette.destructive.color)
                }
            }
            ForEach(hymn.blocks) { block in
                HymnSectionCard(block: block)
            }
            Button {
                navigation.path.append(AppRoute.hymn(id: hymn.hymnID))
            } label: {
                Text("Open hymn")
                    .font(AppFont.interface(size: 14, weight: .semibold))
                    .foregroundStyle(palette.primary.color)
            }
            .buttonStyle(PressScaleButtonStyle())
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.card.color, in: RoundedRectangle(cornerRadius: Radius.lg))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.lg)
                .strokeBorder(palette.border.color, lineWidth: 1)
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            PLButton(title: "Previous", kind: .outline, isEnabled: canGo(-1)) {
                go(delta: -1)
            }
            Text(footerLabel)
                .font(AppFont.interface(size: 12, weight: .semibold))
                .foregroundStyle(palette.mutedForeground.color)
                .frame(minWidth: 88)
                .multilineTextAlignment(.center)
            PLButton(title: "Next", trailingSystemImage: "chevron.right", isEnabled: canGo(1)) {
                go(delta: 1)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(palette.background.color)
    }

    private var footerLabel: String {
        guard let stepIndex else { return step.title }
        return "\(stepIndex + 1) of \(max(steps.count, 1))"
    }

    private func canGo(_ delta: Int) -> Bool {
        guard let pack else { return false }
        return StationsGuide.neighbor(of: step, in: pack, delta: delta) != nil
    }

    private func go(delta: Int) {
        guard let pack, let next = StationsGuide.neighbor(of: step, in: pack, delta: delta) else { return }
        if let onStep {
            onStep(next)
            return
        }
        guard showsChrome, !navigation.path.isEmpty else { return }
        navigation.path.removeLast()
        navigation.path.append(AppRoute.stationStep(next))
    }

    private func voiceLabel(_ voice: String) -> String {
        switch voice.lowercased() {
        case "leader": "Leader"
        case "all": "All"
        default: voice.capitalized
        }
    }
}

struct StationHymnPicker: View {
    let language: String
    let step: StationsStep

    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Environment(\.modelContext) private var modelContext
    @Environment(InstalledPacks.self) private var packs

    private let attachments = StationHymnAttachments.shared

    @State private var query = ""
    @State private var hymns: [HymnSummary] = []

    private var attached: [StationHymnRef] {
        attachments.hymns(language: language, step: step)
    }

    private var filtered: [HymnSummary] {
        let installed = Set(packs.hymnLanguages)
        let base = hymns.filter { installed.contains($0.language) }
        let q = HymnQuery(query)
        return base
            .filter { HymnSearch.textMatches($0, query: q) }
            .sorted {
                if $0.language != $1.language { return $0.language < $1.language }
                return $0.hymnNumber < $1.hymnNumber
            }
    }

    var body: some View {
        NavigationStack {
            List {
                if !attached.isEmpty {
                    Section("Attached (\(attached.count))") {
                        ForEach(Array(attached.enumerated()), id: \.offset) { _, ref in
                            attachedRow(ref)
                        }
                    }
                }
                Section(query.isEmpty ? "Installed hymns" : "Search results") {
                    if filtered.isEmpty {
                        Text(query.isEmpty ? "No hymns are installed yet." : "No hymns match.")
                            .font(AppFont.interface(size: 14))
                            .foregroundStyle(palette.mutedForeground.color)
                    }
                    ForEach(filtered) { hymn in
                        hymnRow(hymn)
                    }
                }
            }
            .searchable(text: $query, prompt: "Number, title, or text")
            .navigationTitle("Attach hymns")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .resolvePalette()
        .task {
            let descriptor = FetchDescriptor<HymnRecord>(
                sortBy: [SortDescriptor(\.language), SortDescriptor(\.hymnNumber)]
            )
            hymns = (try? modelContext.fetch(descriptor))?.map(\.summary) ?? []
        }
    }

    private func hymnRow(_ hymn: HymnSummary) -> some View {
        let ref = StationHymnRef(language: hymn.language, hymnNumber: hymn.hymnNumber, sectionIds: [])
        let isAttached = attached.contains(ref)
        return Button {
            if isAttached {
                attachments.remove(ref, language: language, step: step)
            } else {
                attachments.attach(ref, language: language, step: step)
            }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(hymn.hymnNumber). \(hymn.title)")
                        .font(AppFont.interface(size: 16, weight: .semibold))
                        .foregroundStyle(palette.foreground.color)
                        .multilineTextAlignment(.leading)
                    if !hymn.firstLine.isEmpty {
                        Text(hymn.firstLine)
                            .font(AppFont.interface(size: 13))
                            .foregroundStyle(palette.mutedForeground.color)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: isAttached ? "checkmark.circle.fill" : "plus.circle")
                    .font(.system(size: 20))
                    .foregroundStyle(isAttached ? palette.primary.color : palette.mutedForeground.color)
            }
            .padding(.vertical, 4)
        }
        .accessibilityLabel(isAttached ? "Remove \(hymn.title)" : "Add \(hymn.title)")
    }

    private func attachedRow(_ ref: StationHymnRef) -> some View {
        let title = hymns.first { $0.language == ref.language && $0.hymnNumber == ref.hymnNumber }?.title
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title.map { "\(ref.hymnNumber). \($0)" } ?? "Hymn \(ref.hymnNumber)")
                    .font(AppFont.interface(size: 15, weight: .semibold))
                    .foregroundStyle(palette.foreground.color)
                Text(ref.language.uppercased())
                    .font(AppFont.interface(size: 12))
                    .foregroundStyle(palette.mutedForeground.color)
            }
            Spacer()
            Button("Remove") {
                attachments.remove(ref, language: language, step: step)
            }
            .font(AppFont.interface(size: 13, weight: .semibold))
            .foregroundStyle(palette.destructive.color)
        }
    }
}

enum StationArt {
    static func image(order: Int, bundle: Bundle = .main) -> UIImage? {
        guard (1...14).contains(order) else { return nil }
        let name = String(format: "station-%02d", order)
        let folders = [nil, "Art", "Devotions/Art", "Stations"]
        for folder in folders {
            let url = if let folder {
                bundle.url(forResource: name, withExtension: "webp", subdirectory: folder)
            } else {
                bundle.url(forResource: name, withExtension: "webp")
            }
            if let url, let image = UIImage(contentsOfFile: url.path) {
                return image
            }
        }
        return nil
    }
}
