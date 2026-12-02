import SwiftData
import SwiftUI

struct RosaryPlainAddSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Environment(\.modelContext) private var modelContext
    @Environment(InstalledPacks.self) private var packs

    private let catalog = PackCatalogStore.shared
    private let store = RosaryPlainStore.shared

    @State private var kind: RosaryExtraItem.Kind = .prayer
    @State private var query = ""
    @State private var hymns: [HymnSummary] = []

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                kindPicker
                DevotionSearchField(prompt: searchPrompt, text: $query)
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        switch kind {
                        case .prayer:
                            prayerRows
                        case .litany:
                            litanyRows
                        case .hymn:
                            hymnRows
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 28)
                }
            }
            .background(palette.background.color)
            .toolbar(.hidden, for: .navigationBar)
        }
        .resolvePalette()
        .task {
            let descriptor = FetchDescriptor<HymnRecord>(
                sortBy: [SortDescriptor(\.language), SortDescriptor(\.hymnNumber)]
            )
            hymns = (try? modelContext.fetch(descriptor))?.map(\.summary) ?? []
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("Add to plain rosary")
                .font(AppFont.heading(size: 28))
                .foregroundStyle(palette.foreground.color)
                .tracking(28 * AppFont.headingTrackingFactor)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(palette.foreground.color)
                    .frame(width: ControlMetrics.minimumHeight, height: ControlMetrics.minimumHeight)
                    .background(palette.card.color, in: Circle())
                    .overlay {
                        Circle().strokeBorder(palette.border.color, lineWidth: 1)
                    }
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Close")
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 12)
    }

    private var kindPicker: some View {
        HStack(spacing: 8) {
            kindChip(.prayer, title: "Prayer")
            kindChip(.litany, title: "Litany")
            kindChip(.hymn, title: "Hymn")
        }
        .padding(.horizontal, 20)
    }

    private func kindChip(_ value: RosaryExtraItem.Kind, title: String) -> some View {
        let selected = kind == value
        return Button {
            kind = value
            query = ""
        } label: {
            Text(title)
                .font(AppFont.interface(size: 14, weight: .semibold))
                .foregroundStyle(selected ? palette.primaryForeground.color : palette.foreground.color)
                .frame(maxWidth: .infinity)
                .frame(minHeight: ControlMetrics.minimumHeight)
                .background(selected ? palette.primary.color : palette.card.color, in: Capsule())
                .overlay {
                    Capsule().strokeBorder(selected ? palette.primary.color : palette.border.color, lineWidth: 1)
                }
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var searchPrompt: String {
        switch kind {
        case .prayer: "Search prayers"
        case .litany: "Search litanies"
        case .hymn: "Search hymns"
        }
    }

    @ViewBuilder
    private var prayerRows: some View {
        let rows = prayerCandidates
        if rows.isEmpty {
            emptyMessage(query.isEmpty ? "No prayers are on this device." : "No prayers match.")
        } else {
            ForEach(rows, id: \.item.id) { row in
                candidateRow(
                    title: row.item.title,
                    subtitle: prayerSubtitle(row.item, language: row.language),
                    added: store.contains(.prayer(id: row.item.id, language: row.language, title: row.item.title))
                ) {
                    store.add(.prayer(id: row.item.id, language: row.language, title: row.item.title))
                    dismiss()
                }
            }
        }
    }

    @ViewBuilder
    private var litanyRows: some View {
        let rows = litanyCandidates
        if rows.isEmpty {
            emptyMessage(query.isEmpty ? "No litanies are on this device." : "No litanies match.")
        } else {
            ForEach(rows, id: \.item.id) { row in
                candidateRow(
                    title: row.item.title,
                    subtitle: litanySubtitle(row.item, language: row.language),
                    added: store.contains(.litany(id: row.item.id, language: row.language, title: row.item.title))
                ) {
                    store.add(.litany(id: row.item.id, language: row.language, title: row.item.title))
                    dismiss()
                }
            }
        }
    }

    @ViewBuilder
    private var hymnRows: some View {
        let rows = hymnCandidates
        if rows.isEmpty {
            emptyMessage(query.isEmpty ? "No hymns are installed yet." : "No hymns match.")
        } else {
            ForEach(rows) { hymn in
                candidateRow(
                    title: hymn.title,
                    subtitle: "\(HymnLanguage.catalogueName(for: hymn.language, in: catalog.packs)) · \(hymn.hymnNumber)",
                    added: store.contains(.hymn(language: hymn.language, number: hymn.hymnNumber, title: hymn.title))
                ) {
                    store.add(.hymn(language: hymn.language, number: hymn.hymnNumber, title: hymn.title))
                    dismiss()
                }
            }
        }
    }

    private func emptyMessage(_ text: String) -> some View {
        Text(text)
            .font(AppFont.body())
            .foregroundStyle(palette.mutedForeground.color)
            .padding(.top, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func candidateRow(title: String, subtitle: String, added: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(AppFont.interface(size: 16, weight: .semibold))
                        .foregroundStyle(palette.foreground.color)
                        .multilineTextAlignment(.leading)
                    Text(subtitle)
                        .font(AppFont.interface(size: 13))
                        .foregroundStyle(palette.mutedForeground.color)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if added {
                    Text("Added")
                        .font(AppFont.interface(size: 13, weight: .semibold))
                        .foregroundStyle(palette.primary.color)
                }
            }
            .padding(.vertical, 14)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(palette.border.color)
                    .frame(height: 1)
            }
        }
        .buttonStyle(PressScaleButtonStyle())
        .disabled(added)
        .accessibilityLabel(added ? "\(title), already added" : "Add \(title)")
    }

    private var prayerCandidates: [(language: String, item: SpecialPrayer)] {
        var rows: [(language: String, item: SpecialPrayer)] = []
        for language in packs.languages(for: .prayers) {
            guard case .prayers(_, let prayers) = DevotionReader.load(.prayers, language: language) else { continue }
            for prayer in prayers where DevotionCopy.matches(
                query,
                haystack: "\(prayer.title) \(prayer.summary ?? "") \(prayer.category ?? "")"
            ) {
                rows.append((language, prayer))
            }
        }
        return rows
    }

    private var litanyCandidates: [(language: String, item: Litany)] {
        var rows: [(language: String, item: Litany)] = []
        for language in packs.languages(for: .litanies) {
            guard case .litanies(_, let litanies) = DevotionReader.load(.litanies, language: language) else { continue }
            for litany in litanies where DevotionCopy.matches(
                query,
                haystack: "\(litany.title) \(litany.summary ?? "") \(litany.category ?? "")"
            ) {
                rows.append((language, litany))
            }
        }
        return rows
    }

    private var hymnCandidates: [HymnSummary] {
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

    private func prayerSubtitle(_ prayer: SpecialPrayer, language: String) -> String {
        let name = PackLanguages.language(code: language, type: "prayers", in: catalog.packs).name
        let category = prayer.category.flatMap { $0.isEmpty ? nil : $0 } ?? "Prayers"
        return "\(category) · \(name)"
    }

    private func litanySubtitle(_ litany: Litany, language: String) -> String {
        let name = PackLanguages.language(code: language, type: "litanies", in: catalog.packs).name
        let category = litany.category.flatMap { $0.isEmpty ? nil : $0 } ?? "Litanies"
        return "\(category) · \(name)"
    }
}
