import Foundation

/// Hymns the person attaches on this device to the opening, a station, or the closing.
/// Pack hymns stay in the pack file. These are local additions for the devotion.
@Observable
final class StationHymnAttachments {
    static let shared = StationHymnAttachments()
    static let storageKey = "stations.hymnAttachments"

    private let defaults: UserDefaults
    private var values: [String: [StationHymnRef]]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode([String: [StationHymnRef]].self, from: data) {
            values = decoded
        } else {
            values = [:]
        }
    }

    func hymns(language: String, step: StationsStep) -> [StationHymnRef] {
        values[key(language: language, step: step)] ?? []
    }

    func attach(_ hymn: StationHymnRef, language: String, step: StationsStep) {
        var list = hymns(language: language, step: step)
        if list.contains(hymn) { return }
        list.append(hymn)
        values[key(language: language, step: step)] = list
        persist()
    }

    func remove(_ hymn: StationHymnRef, language: String, step: StationsStep) {
        var list = hymns(language: language, step: step)
        list.removeAll { $0 == hymn }
        if list.isEmpty {
            values[key(language: language, step: step)] = nil
        } else {
            values[key(language: language, step: step)] = list
        }
        persist()
    }

    private func key(language: String, step: StationsStep) -> String {
        switch step {
        case .opening:
            return "\(language)|opening"
        case .station(let order):
            return "\(language)|station-\(order)"
        case .closing:
            return "\(language)|closing"
        }
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(values) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}
