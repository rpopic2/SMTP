import Foundation
import Observation

/// The saved commute. Kept on the device only.
@Observable
final class CommuteStore {
    private static let key = "commute"

    @ObservationIgnored private let defaults: UserDefaults

    var commute: Commute {
        didSet { save() }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Data that cannot be read stays in place until the next edit.
        commute = defaults.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(Commute.self, from: $0) } ?? Commute()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(commute) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
