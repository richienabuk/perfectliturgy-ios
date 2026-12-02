import Foundation

/// A prayer, litany, or hymn the person adds after the plain rosary on this device.
nonisolated struct RosaryExtraItem: Equatable, Sendable, Codable, Identifiable, Hashable {
    enum Kind: String, Codable, Sendable {
        case prayer
        case litany
        case hymn
    }

    var id: String
    var kind: Kind
    /// Pack language for the prayer, litany, or hymn.
    var language: String
    /// Prayer or litany id. Empty for hymns.
    var itemID: String
    /// Set when `kind` is `.hymn`.
    var hymnNumber: Int?
    var titleSnapshot: String

    static func prayer(id: String, language: String, title: String) -> RosaryExtraItem {
        RosaryExtraItem(
            id: UUID().uuidString,
            kind: .prayer,
            language: language,
            itemID: id,
            hymnNumber: nil,
            titleSnapshot: title
        )
    }

    static func litany(id: String, language: String, title: String) -> RosaryExtraItem {
        RosaryExtraItem(
            id: UUID().uuidString,
            kind: .litany,
            language: language,
            itemID: id,
            hymnNumber: nil,
            titleSnapshot: title
        )
    }

    static func hymn(language: String, number: Int, title: String) -> RosaryExtraItem {
        RosaryExtraItem(
            id: UUID().uuidString,
            kind: .hymn,
            language: language,
            itemID: "",
            hymnNumber: number,
            titleSnapshot: title
        )
    }

    func matches(_ other: RosaryExtraItem) -> Bool {
        guard kind == other.kind, language == other.language else { return false }
        switch kind {
        case .prayer, .litany:
            return itemID == other.itemID
        case .hymn:
            return hymnNumber == other.hymnNumber
        }
    }
}

/// Plain-view preference and the local extras list. Survives relaunch in UserDefaults.
@Observable
final class RosaryPlainStore {
    static let shared = RosaryPlainStore()
    static let plainViewKey = "rosary.usesPlainView"
    static let extrasKey = "rosary.plainExtras"

    private let defaults: UserDefaults
    private(set) var usesPlainView: Bool
    private(set) var extras: [RosaryExtraItem]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        usesPlainView = defaults.bool(forKey: Self.plainViewKey)
        if let data = defaults.data(forKey: Self.extrasKey),
           let decoded = try? JSONDecoder().decode([RosaryExtraItem].self, from: data) {
            extras = decoded
        } else {
            extras = []
        }
    }

    func setPlainView(_ value: Bool) {
        guard usesPlainView != value else { return }
        usesPlainView = value
        defaults.set(value, forKey: Self.plainViewKey)
    }

    func togglePlainView() {
        setPlainView(!usesPlainView)
    }

    func contains(_ item: RosaryExtraItem) -> Bool {
        extras.contains { $0.matches(item) }
    }

    func add(_ item: RosaryExtraItem) {
        guard !contains(item) else { return }
        extras.append(item)
        persistExtras()
    }

    func remove(id: String) {
        let before = extras.count
        extras.removeAll { $0.id == id }
        guard extras.count != before else { return }
        persistExtras()
    }

    func remove(_ item: RosaryExtraItem) {
        let before = extras.count
        extras.removeAll { $0.matches(item) || $0.id == item.id }
        guard extras.count != before else { return }
        persistExtras()
    }

    private func persistExtras() {
        guard let data = try? JSONEncoder().encode(extras) else { return }
        defaults.set(data, forKey: Self.extrasKey)
    }
}
