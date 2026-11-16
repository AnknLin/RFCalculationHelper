import Foundation
import Observation

@MainActor
@Observable
final class UserPreferences {
    var appearance: AppearancePreference {
        didSet {
            defaults.set(appearance.rawValue, forKey: Keys.appearance)
        }
    }

    @ObservationIgnored
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.string(forKey: Keys.appearance)
        appearance = AppearancePreference(rawValue: stored ?? "") ?? .system
    }

    private enum Keys {
        static let appearance = "appearancePreference"
    }
}
