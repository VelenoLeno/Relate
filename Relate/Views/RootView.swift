import Contacts
import SwiftUI
import UIKit

struct RootView: View {
    @EnvironmentObject private var contacts: ContactRepository
    @EnvironmentObject private var onboarding: OnboardingStore

    var body: some View {
        ZStack {
            RelateScreenBackground()

            if shouldUseMainAppShell {
                MainTabView()
                    .transition(onboardingPageTransition)
            } else if onboarding.hasCompletedOnboarding {
                regularApp
                    .transition(onboardingPageTransition)
            } else {
                onboardingFlow
                    .transition(.opacity)
            }
        }
        .tint(RelateTheme.Colors.accent)
        .animation(
            .easeInOut(duration: 0.32),
            value: onboarding.step
        )
        .animation(
            .easeInOut(duration: 0.32),
            value: onboarding.hasCompletedOnboarding
        )
        .alert(
            "errors.title",
            isPresented: Binding(
                get: { contacts.errorMessage != nil },
                set: {
                    if !$0 {
                        contacts.errorMessage = nil
                    }
                }
            )
        ) {
            Button("common.ok", role: .cancel) {
                Haptics.play(.dismiss)
                contacts.errorMessage = nil
            }
        } message: {
            Text(contacts.errorMessage ?? "")
        }
        .background {
            KeyboardDismissalInstaller()
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var onboardingPageTransition: AnyTransition {
        .opacity
    }

    private var shouldUseMainAppShell: Bool {
        let canShowContacts = contacts.authorizationStatus == .authorized
            || contacts.authorizationStatus == .limited

        guard canShowContacts else {
            return false
        }

        if onboarding.hasCompletedOnboarding {
            return true
        }

        switch onboarding.step {
        case .addFavorites,
             .createReminder,
             .notifications,
             .notificationPreview,
             .finalMessage,
             .completed:
            return true
        case .intro, .contactsPermission, .syncingContacts:
            return false
        }
    }

    @ViewBuilder
    private var regularApp: some View {
        switch contacts.authorizationStatus {
        case .authorized, .limited:
            MainTabView()
        case .notDetermined:
            WelcomeView()
        case .denied, .restricted:
            PermissionDeniedView()
        @unknown default:
            WelcomeView()
        }
    }

    @ViewBuilder
    private var onboardingFlow: some View {
        switch onboarding.step {
        case .intro:
            OnboardingIntroView()
        case .contactsPermission:
            OnboardingContactsView()
        case .syncingContacts:
            if contacts.authorizationStatus == .authorized
                || contacts.authorizationStatus == .limited {
                OnboardingSyncView()
            } else {
                OnboardingContactsView()
            }
        case .addFavorites,
             .createReminder,
             .notifications,
             .notificationPreview,
             .finalMessage:
            if contacts.authorizationStatus == .authorized
                || contacts.authorizationStatus == .limited {
                MainTabView()
            } else {
                OnboardingContactsView()
            }
        case .completed:
            regularApp
        }
    }
}

enum AppTab: Hashable {
    case home
    case people
    case reminders
    case quickAdd
}

private struct MainTabView: View {
    @EnvironmentObject private var onboarding: OnboardingStore

    @State private var selection: AppTab = .home
    @State private var lastContentTab: AppTab = .home
    @State private var homePath: [String] = []
    @State private var peoplePath: [String] = []
    @State private var showSettings = false
    @State private var isQuickAddMenuExpanded = false
    @State private var addFavoriteTargetFrame = CGRect.zero
    @State private var isOnboardingReminderFlowPresented = false

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            TabView(selection: $selection) {
                Tab(value: .home) {
                    HomeView(
                        isSettingsPresented: $showSettings,
                        path: $homePath,
                        isQuickAddMenuExpanded: isQuickAddMenuExpanded
                    )
                } label: {
                    tabLabel(String(localized: "home.title"), systemImage: RelateTheme.Symbols.home)
                }

                Tab(value: .people) {
                    PeopleView(
                        path: $peoplePath,
                        isQuickAddMenuExpanded: isQuickAddMenuExpanded
                    )
                } label: {
                    tabLabel(String(localized: "people.title"), systemImage: RelateTheme.Symbols.people)
                }

                Tab(value: .reminders) {
                    RemindersView(
                        isQuickAddMenuExpanded: isQuickAddMenuExpanded
                    )
                } label: {
                    tabLabel(String(localized: "reminders.title"), systemImage: RelateTheme.Symbols.reminderList)
                }

                Tab(value: .quickAdd, role: .search) {
                    Color.clear
                } label: {
                    Label {
                        Text("common.add")
                    } icon: {
                        Image(systemName: RelateTheme.Symbols.add)
                            .font(RelateTheme.Iconography.primaryAction)
                            .foregroundStyle(
                                isQuickAddMenuExpanded
                                    ? RelateTheme.Colors.emphasis
                                    : RelateTheme.Colors.textPrimary
                            )
                            .rotationEffect(
                                .degrees(isQuickAddMenuExpanded ? 45 : 0)
                            )
                            .animation(
                                RelateTheme.Motion.standard,
                                value: isQuickAddMenuExpanded
                            )
                    }
                }
            }
            .tint(RelateTheme.Colors.accent)
            .toolbarBackground(RelateTheme.Colors.background, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
            .tabBarMinimizeBehavior(selection == .home ? .never : .onScrollDown)
            .allowsHitTesting(!isBlockingOnboardingOverlayVisible)
            .accessibilityHidden(isBlockingOnboardingOverlayVisible)
            .onChange(of: selection) { oldValue, newValue in
                KeyboardDismissal.dismiss()

                if newValue == .quickAdd {
                    selection = lastContentTab

                    guard !onboarding.isActive
                            || onboarding.step == .createReminder
                    else {
                        Haptics.play(.warning)
                        return
                    }

                    Haptics.play(.navigation)

                    withAnimation(.easeInOut(duration: 0.24)) {
                        isQuickAddMenuExpanded.toggle()
                    }

                    return
                }

                if onboarding.isActive,
                   newValue != .home {
                    selection = .home
                    Haptics.play(.warning)
                    return
                }

                guard oldValue != .quickAdd else {
                    return
                }

                lastContentTab = newValue
                Haptics.play(.selection)
            }

            if shouldShowOnboardingSpotlight {
                OnboardingSpotlightLayer(
                    step: onboarding.step,
                    addFavoriteTargetFrame: addFavoriteTargetFrame
                )
                .zIndex(10)
                .transition(.opacity)
            }

            if isQuickAddMenuExpanded {
                RelateTheme.Colors.textPrimary
                    .opacity(0.045)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        dismissQuickAddMenu()
                    }
                    .gesture(
                        DragGesture(minimumDistance: 6)
                            .onChanged { _ in
                                dismissQuickAddMenu(feedback: false)
                            }
                    )
            }

            QuickAddControl(
                isMenuExpanded: $isQuickAddMenuExpanded,
                preselectedContactID: preselectedContactID,
                contentTypes:
                    onboarding.step == .createReminder
                    ? [.reminder]
                    : QuickAddContentType.allCases,
                emphasizesActions:
                    onboarding.step == .createReminder,
                reminderInitialTitle:
                    onboarding.step == .createReminder
                    ? String(localized: "onboarding.reminders.example_title")
                    : "",
                onReminderSaved: { contact, todo in
                    guard onboarding.step == .createReminder else {
                        return
                    }

                    onboarding.recordFirstReminder(
                        contactID: contact.id,
                        contactName: contact.displayName,
                        title: todo.title
                    )
                },
                onFlowPresentationChanged: { isPresented in
                    guard onboarding.step == .createReminder else {
                        return
                    }

                    withAnimation(.easeOut(duration: 0.18)) {
                        isOnboardingReminderFlowPresented = isPresented
                    }
                }
            )
            .padding(.trailing, 28)
            .padding(.bottom, 72)
            .zIndex(20)

            if onboarding.step == .addFavorites,
               !addFavoriteTargetFrame.isEmpty {
                OnboardingFavoriteCallout(
                    targetFrame: addFavoriteTargetFrame
                )
                .zIndex(30)
                .allowsHitTesting(false)
                .transition(.opacity)
            }

            if shouldShowReminderOnboardingGuidance {
                VStack {
                    Spacer()

                    HStack {
                        Spacer()

                        OnboardingCallout(
                            title:
                                isQuickAddMenuExpanded
                                ? String(localized: "onboarding.reminders.choose_action")
                                : String(localized: "onboarding.reminders.open_menu"),
                            message:
                                isQuickAddMenuExpanded
                                ? String(localized: "onboarding.reminders.choose_action_message")
                                : String(localized: "onboarding.reminders.open_menu_message"),
                            arrowSystemImage: "arrow.down",
                            titleLayoutAlternatives: [
                                String(localized: "onboarding.reminders.open_menu"),
                                String(localized: "onboarding.reminders.choose_action")
                            ],
                            messageLayoutAlternatives: [
                                String(localized: "onboarding.reminders.open_menu_message"),
                                String(localized: "onboarding.reminders.choose_action_message")
                            ]
                        )
                        .frame(maxWidth: 270)
                        .transition(.opacity)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 190)
                .allowsHitTesting(false)
                .zIndex(30)
            }

            switch onboarding.step {
            case .notifications:
                OnboardingNotificationPermissionOverlay()
                    .transition(.opacity)
            case .notificationPreview:
                OnboardingNotificationPreviewOverlay()
                    .transition(.opacity)
            case .finalMessage:
                OnboardingFinalOverlay()
                    .transition(.opacity)
            default:
                EmptyView()
            }
        }
        .coordinateSpace(name: onboardingCoordinateSpaceName)
        .onPreferenceChange(OnboardingTargetFramePreferenceKey.self) {
            addFavoriteTargetFrame = $0
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .animation(
            .easeInOut(duration: 0.28),
            value: onboarding.step
        )
    }

    private func tabLabel(
        _ title: String,
        systemImage: String
    ) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: systemImage)
                .font(RelateTheme.Iconography.navigation)
        }
    }

    private func dismissQuickAddMenu(feedback: Bool = true) {
        KeyboardDismissal.dismiss()

        guard isQuickAddMenuExpanded else {
            return
        }

        if feedback {
            Haptics.play(.dismiss)
        }

        withAnimation(.easeInOut(duration: 0.22)) {
            isQuickAddMenuExpanded = false
        }
    }

    private var preselectedContactID: String? {
        if onboarding.step == .createReminder {
            return onboarding.selectedFavoriteIDs.sorted().first
        }

        switch lastContentTab {
        case .home:
            return homePath.last
        case .people:
            return peoplePath.last
        case .reminders, .quickAdd:
            return nil
        }
    }

    private var isBlockingOnboardingOverlayVisible: Bool {
        switch onboarding.step {
        case .notifications, .notificationPreview, .finalMessage:
            return true
        default:
            return false
        }
    }

    private var shouldShowReminderOnboardingGuidance: Bool {
        onboarding.step == .createReminder
            && !isOnboardingReminderFlowPresented
    }

    private var shouldShowOnboardingSpotlight: Bool {
        onboarding.step == .addFavorites
            ? !addFavoriteTargetFrame.isEmpty
            : shouldShowReminderOnboardingGuidance
    }
}

private struct OnboardingSpotlightLayer: View {
    let step: OnboardingStep
    let addFavoriteTargetFrame: CGRect

    var body: some View {
        GeometryReader { proxy in
            OnboardingSpotlightOverlay(
                targetFrame:
                    step == .addFavorites
                    ? addFavoriteTargetFrame
                    : quickAddFrame(in: proxy),
                shape:
                    step == .addFavorites
                    ? .roundedRectangle(cornerRadius: 24)
                    : .circle,
                cutoutPadding: step == .addFavorites ? 8 : 6
            )
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func quickAddFrame(
        in proxy: GeometryProxy
    ) -> CGRect {
        return CGRect(
            x: proxy.size.width - 83,
            y: proxy.size.height - 2,
            width: 64,
            height: 64
        )
    }
}

private struct OnboardingFavoriteCallout: View {
    let targetFrame: CGRect

    var body: some View {
        GeometryReader { proxy in
            let calloutWidth = min(300, proxy.size.width - 40)

            OnboardingCallout(
                title: String(localized: "onboarding.favorites.callout_title"),
                message: String(localized: "onboarding.favorites.callout_message"),
                arrowSystemImage: "arrow.up"
            )
            .frame(width: calloutWidth)
            .position(
                x: proxy.size.width / 2,
                y: min(
                    targetFrame.maxY + 132,
                    proxy.size.height - 190
                )
            )
        }
    }
}

private struct WelcomeView: View {
    @EnvironmentObject private var contacts: ContactRepository
    @State private var requesting = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: RelateTheme.Symbols.contactAdd)
                .font(RelateTheme.Iconography.hero)
                .foregroundStyle(RelateTheme.Colors.accent)
                .frame(width: 112, height: 112)
                .background(RelateTheme.Colors.accentSoft, in: Circle())
                .accessibilityHidden(true)

            VStack(spacing: 10) {
                Text("onboarding.welcome.title")
                    .font(RelateTheme.Typography.heroTitle)
                    .foregroundStyle(RelateTheme.Colors.textPrimary)
                    .multilineTextAlignment(.center)

                Text(
                    "onboarding.welcome.subtitle"
                )
                .foregroundStyle(RelateTheme.Colors.textSecondary)
                .multilineTextAlignment(.center)
            }

            Spacer()

            Button {
                requesting = true

                Task {
                    await contacts.requestAccess()
                    requesting = false
                }
            } label: {
                if requesting {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Text("common.continue")
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(RelatePrimaryButtonStyle())
            .hapticResponse(.confirm)
            .disabled(requesting)

            Text("onboarding.welcome.privacy")
                .font(RelateTheme.Typography.caption)
                .foregroundStyle(RelateTheme.Colors.textSecondary)
        }
        .padding(28)
        .background(RelateScreenBackground())
    }
}

private struct PermissionDeniedView: View {
    var body: some View {
        VStack(spacing: 20) {
            ContentUnavailableView {
                Label(
                    "contacts.permission_required",
                    systemImage: RelateTheme.Symbols.contactPermission
                )
            } description: {
                Text(
                    "contacts.permission_required_message"
                )
            }

            Button("common.open_settings") {
                Haptics.play(.navigation)

                guard let url = URL(
                    string: UIApplication.openSettingsURLString
                ) else {
                    return
                }

                UIApplication.shared.open(url)
            }
            .buttonStyle(RelatePrimaryButtonStyle())
            .padding(.horizontal, 28)
        }
        .background(RelateScreenBackground())
    }
}
