import Foundation

final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()
    @Published var hapticsEnabled: Bool { didSet { UserDefaults.standard.set(hapticsEnabled, forKey: "hapticsEnabled") } }
    @Published var showCompletedReminders: Bool {
        didSet {
            UserDefaults.standard.set(
                showCompletedReminders,
                forKey: "showCompletedReminders"
            )
        }
    }

    private init() {
        hapticsEnabled = UserDefaults.standard.object(forKey: "hapticsEnabled") as? Bool ?? true
        showCompletedReminders =
            UserDefaults.standard.object(forKey: "showCompletedReminders") as? Bool
            ?? true
    }
}
