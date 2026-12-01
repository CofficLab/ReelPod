import Foundation

@MainActor
final class SettingsService {
    let settingsRepo: SettingsRepo

    init(userDefaults: UserDefaults = .standard) {
        self.settingsRepo = SettingsRepo(userDefaults: userDefaults)
    }
}
