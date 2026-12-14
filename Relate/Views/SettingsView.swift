import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var repository: ContactRepository
    @EnvironmentObject private var notifications: NotificationScheduler
    @EnvironmentObject private var onboarding: OnboardingStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var settings = SettingsStore.shared

    @State private var showDeleteAllDataConfirmation = false
    @State private var showResetOnboardingConfirmation = false
    @State private var isDeletingAllData = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button(role: .destructive) {
                        showDeleteAllDataConfirmation = true
                    } label: {
                        Label(
                            "settings.delete_data",
                            systemImage: RelateTheme.Symbols.delete
                        )
                        .font(RelateTheme.Typography.bodyMedium)
                    }
                    .foregroundStyle(RelateTheme.Colors.accent)
                    .hapticResponse(.warning)
                    .disabled(isDeletingAllData)
                } header: {
                    settingsHeader(
                        String(localized: "settings.data"),
                        systemImage: RelateTheme.Symbols.data
                    )
                } footer: {
                    Text(
                        "settings.delete_data_description"
                    )
                }
                .listRowBackground(RelateTheme.Colors.surface)

                #if DEBUG
                Section {
                    Button(role: .destructive) {
                        Haptics.play(.warning)
                        showResetOnboardingConfirmation = true
                    } label: {
                        Label(
                            "settings.reset_onboarding",
                            systemImage: RelateTheme.Symbols.clear
                        )
                    }
                    .foregroundStyle(RelateTheme.Colors.accent)
                } header: {
                    settingsHeader(
                        String(localized: "settings.development"),
                        systemImage: RelateTheme.Symbols.development
                    )
                }
                .listRowBackground(RelateTheme.Colors.surface)
                #endif
            }
            .relateListAppearance()
            .safeAreaInset(edge: .top, spacing: 0) {
                RelatePageHeader(String(localized: "settings.title")) {
                    RelateToolbarActionButton(
                        kind: .dismiss,
                        accessibilityLabel: String(localized: "settings.close")
                    ) {
                        Haptics.play(.dismiss)
                        dismiss()
                    }
                }
                .padding(.horizontal, RelateTheme.Spacing.screen)
                .padding(.top, RelateTheme.Metrics.modalPageTop)
                .padding(.bottom, RelateTheme.Metrics.pageHeaderBottom)
                .background(RelateTheme.Colors.background)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Text(String(localized: "settings.version", defaultValue: "Relate v\("4.1")"))
                    .font(RelateTheme.Typography.micro)
                    .foregroundStyle(RelateTheme.Colors.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, RelateTheme.Spacing.medium)
                    .background(RelateTheme.Colors.background)
                    .accessibilityLabel(String(localized: "settings.version_accessibility", defaultValue: "Relate version \("4.2")"))
            }
            .toolbar(.hidden, for: .navigationBar)
            .relateScreenChrome()
            .alert(
                "settings.delete_data_confirmation",
                isPresented: $showDeleteAllDataConfirmation
            ) {
                Button("common.cancel", role: .cancel) {
                    Haptics.play(.dismiss)
                }

                Button("settings.delete_all", role: .destructive) {
                    Haptics.play(.destructive)
                    isDeletingAllData = true

                    Task {
                        _ = await repository.deleteAllContactData()
                        isDeletingAllData = false
                        Haptics.play(.success)
                    }
                }
            } message: {
                Text(
                    "settings.delete_data_warning"
                )
            }
            #if DEBUG
            .confirmationDialog(
                "settings.reset_onboarding_confirmation",
                isPresented: $showResetOnboardingConfirmation,
                titleVisibility: .visible
            ) {
                Button("common.reset", role: .destructive) {
                    notifications.cancelOnboardingPreview()
                    Haptics.play(.destructive)
                    onboarding.reset()
                    dismiss()
                }

                Button("common.cancel", role: .cancel) {
                    Haptics.play(.dismiss)
                }
            } message: {
                Text(
                    "settings.reset_onboarding_description"
                )
            }
            #endif
        }
        .presentationBackground(RelateTheme.Colors.background)
    }

    private func settingsHeader(
        _ title: String,
        systemImage: String
    ) -> some View {
        RelateTechnicalLabel(title: title, systemImage: systemImage)
    }
}
