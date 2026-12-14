import Foundation

enum OnboardingStep: String, Codable, CaseIterable {
    case intro
    case contactsPermission
    case syncingContacts
    case addFavorites
    case createReminder
    case notifications
    case notificationPreview
    case finalMessage
    case completed
}

@MainActor
final class OnboardingStore: ObservableObject {
    static let shared = OnboardingStore()
    static let requiredFavoriteCount = 1

    private struct Checkpoint: Codable {
        static let currentVersion = 3

        var version = currentVersion
        var step: OnboardingStep
        var hasCompletedOnboarding: Bool
        var selectedFavoriteIDs: [String]
        var previewContactName: String
        var previewContactID: String?
        var previewReminderTitle: String
        var completionPending: Bool
    }

    @Published private(set) var step: OnboardingStep
    @Published private(set) var hasCompletedOnboarding: Bool
    @Published private(set) var selectedFavoriteIDs: Set<String>
    @Published private(set) var previewContactName: String
    @Published private(set) var previewContactID: String?
    @Published private(set) var previewReminderTitle: String
    @Published private(set) var isPresentingFirstAppReveal: Bool

    private enum Key {
        static let checkpoint = "relate.onboarding.checkpoint"
        static let step = "relate.onboarding.step"
        static let completed = "relate.onboarding.completed"
        static let favoriteIDs = "relate.onboarding.favoriteIDs"
        static let previewContactName = "relate.onboarding.previewContactName"
        static let previewReminderTitle = "relate.onboarding.previewReminderTitle"
    }

    private let defaults = UserDefaults.standard
    private var completionPending = false

    private init() {
        let defaults = UserDefaults.standard

        if let data = defaults.data(forKey: Key.checkpoint),
           let checkpoint = try? JSONDecoder().decode(Checkpoint.self, from: data),
           checkpoint.version == Checkpoint.currentVersion {
            let isCompleted = checkpoint.hasCompletedOnboarding
                || checkpoint.step == .completed
                || checkpoint.completionPending

            hasCompletedOnboarding = isCompleted
            step = isCompleted ? .completed : checkpoint.step
            selectedFavoriteIDs = Set(checkpoint.selectedFavoriteIDs)
            previewContactID = checkpoint.previewContactID
            previewContactName = checkpoint.previewContactName
            previewReminderTitle = checkpoint.previewReminderTitle
            isPresentingFirstAppReveal = checkpoint.completionPending
            completionPending = checkpoint.completionPending
        } else {
            let completed = defaults.bool(forKey: Key.completed)
            let savedStep = defaults.string(forKey: Key.step)
                .flatMap(OnboardingStep.init(rawValue:))
                ?? .intro
            let resolvedCompleted = completed || savedStep == .completed

            hasCompletedOnboarding = resolvedCompleted
            step = resolvedCompleted ? .completed : savedStep
            selectedFavoriteIDs = Set(
                defaults.stringArray(forKey: Key.favoriteIDs) ?? []
            )
            previewContactID = nil
            previewContactName = defaults.string(forKey: Key.previewContactName) ?? ""
            previewReminderTitle = defaults.string(forKey: Key.previewReminderTitle) ?? ""
            isPresentingFirstAppReveal = false
        }

        if hasCompletedOnboarding {
            completionPending = false
            selectedFavoriteIDs.removeAll()
            previewContactID = nil
            previewContactName = ""
            previewReminderTitle = ""
        }

        persistCheckpoint()
    }

    var isActive: Bool {
        !hasCompletedOnboarding && step != .completed
    }

    func move(to newStep: OnboardingStep) {
        guard !hasCompletedOnboarding else {
            return
        }

        step = newStep
        persistCheckpoint()
    }

    func contactsAuthorizationSucceeded() {
        switch step {
        case .intro, .contactsPermission:
            move(to: .syncingContacts)
        default:
            persistCheckpoint()
        }
    }

    func toggleFavorite(_ contactID: String) {
        if selectedFavoriteIDs.contains(contactID) {
            selectedFavoriteIDs.remove(contactID)
        } else {
            selectedFavoriteIDs.insert(contactID)
        }

        persistCheckpoint()
    }

    func seedFavoritesIfNeeded(_ contactIDs: [String]) {
        guard selectedFavoriteIDs.isEmpty else {
            return
        }

        selectedFavoriteIDs = Set(contactIDs)
        persistCheckpoint()
    }

    func reconcileFavoriteSelection(
        availableContactIDs: Set<String>
    ) {
        let validIDs = selectedFavoriteIDs.intersection(availableContactIDs)

        if validIDs != selectedFavoriteIDs {
            selectedFavoriteIDs = validIDs

            if step == .createReminder,
               selectedFavoriteIDs.count < Self.requiredFavoriteCount {
                step = .addFavorites
            }

            persistCheckpoint()
        }
    }

    func completeFavoriteSelection() {
        guard selectedFavoriteIDs.count >= Self.requiredFavoriteCount else {
            return
        }

        move(to: .createReminder)
    }

    func recordFirstReminder(
        contactID: String,
        contactName: String,
        title: String
    ) {
        previewContactID = contactID
        previewContactName = contactName
        previewReminderTitle = title

        move(to: .notifications)
    }

    func beginCompletion() {
        guard !hasCompletedOnboarding else {
            return
        }

        completionPending = true
        isPresentingFirstAppReveal = true
        persistCheckpoint()
    }

    func completeOnboarding() {
        hasCompletedOnboarding = true
        step = .completed
        completionPending = false
        clearTemporaryState()
        persistCheckpoint()
    }

    func completeFirstAppReveal() {
        isPresentingFirstAppReveal = false
    }

    func reset() {
        hasCompletedOnboarding = false
        step = .intro
        completionPending = false
        isPresentingFirstAppReveal = false
        clearTemporaryState()
        persistCheckpoint()
    }

    private func clearTemporaryState() {
        selectedFavoriteIDs.removeAll()
        previewContactID = nil
        previewContactName = ""
        previewReminderTitle = ""

        defaults.removeObject(forKey: Key.favoriteIDs)
        defaults.removeObject(forKey: Key.previewContactName)
        defaults.removeObject(forKey: Key.previewReminderTitle)
    }

    private func persistCheckpoint() {
        let checkpoint = Checkpoint(
            step: step,
            hasCompletedOnboarding: hasCompletedOnboarding,
            selectedFavoriteIDs: selectedFavoriteIDs.sorted(),
            previewContactName: previewContactName,
            previewContactID: previewContactID,
            previewReminderTitle: previewReminderTitle,
            completionPending: completionPending
        )

        guard let data = try? JSONEncoder().encode(checkpoint) else {
            return
        }

        defaults.set(data, forKey: Key.checkpoint)

        // Keep the original keys during migration from earlier builds.
        defaults.set(step.rawValue, forKey: Key.step)
        defaults.set(hasCompletedOnboarding, forKey: Key.completed)
        defaults.set(selectedFavoriteIDs.sorted(), forKey: Key.favoriteIDs)
        defaults.set(previewContactName, forKey: Key.previewContactName)
        defaults.set(previewReminderTitle, forKey: Key.previewReminderTitle)
    }
}
