import Contacts
import SwiftUI

@main
struct RelateApp: App {
    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var contacts = ContactRepository()
    @StateObject private var notifications = NotificationScheduler.shared
    @StateObject private var onboarding = OnboardingStore.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .font(RelateTheme.Typography.body)
                .tint(RelateTheme.Colors.accent)
                .preferredColorScheme(.light)
                .environmentObject(contacts)
                .environmentObject(notifications)
                .environmentObject(onboarding)
                .task {
                    await refreshAppState()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    guard newPhase == .active else {
                        return
                    }

                    Task {
                        await refreshAppState()
                    }
                }
        }
    }

    private func refreshAppState() async {
        await notifications.refreshAuthorization()
        await contacts.prepare()

        guard !contacts.isLoading,
              contacts.authorizationStatus == .authorized
                || contacts.authorizationStatus == .limited
        else {
            return
        }

        onboarding.reconcileFavoriteSelection(
            availableContactIDs: Set(contacts.contacts.map(\.id))
        )
    }
}
