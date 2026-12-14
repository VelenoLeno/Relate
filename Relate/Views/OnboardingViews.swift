import Contacts
import SwiftUI
import UIKit

private enum OnboardingRevealStyle {
    case symbol
    case copy
    case action
    case callout
    case instruction

    var offset: CGSize {
        switch self {
        case .symbol:
            return CGSize(width: 0, height: 10)
        case .copy:
            return CGSize(width: 0, height: 8)
        case .action:
            return CGSize(width: 0, height: 6)
        case .callout:
            return CGSize(width: 0, height: 6)
        case .instruction:
            return CGSize(width: 0, height: 6)
        }
    }

    var scale: CGFloat {
        1
    }

    var blurRadius: CGFloat {
        0
    }

    var rotation: Double {
        0
    }

    var animation: Animation {
        switch self {
        case .symbol:
            return RelateTheme.Motion.onboardingSymbolEntrance
        case .copy:
            return RelateTheme.Motion.onboardingEntrance
        case .action:
            return RelateTheme.Motion.onboardingActionEntrance
        case .callout:
            return RelateTheme.Motion.onboardingCalloutEntrance
        case .instruction:
            return RelateTheme.Motion.onboardingInstructionEntrance
        }
    }
}

private struct OnboardingElementRevealModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let order: Int
    let style: OnboardingRevealStyle
    @State private var isRevealed = false

    func body(content: Content) -> some View {
        content
            .opacity(isRevealed ? 1 : 0)
            .offset(
                x: isRevealed || reduceMotion ? 0 : style.offset.width,
                y: isRevealed || reduceMotion ? 0 : style.offset.height
            )
            .scaleEffect(
                isRevealed || reduceMotion ? 1 : style.scale
            )
            .rotationEffect(
                .degrees(isRevealed || reduceMotion ? 0 : style.rotation)
            )
            .blur(
                radius:
                    isRevealed || reduceMotion
                    ? 0
                    : style.blurRadius
            )
            .task {
                guard !isRevealed else {
                    return
                }

                let delay = reduceMotion
                    ? 30
                    : 90 + order * RelateTheme.Motion.onboardingStaggerMilliseconds

                do {
                    try await Task.sleep(for: .milliseconds(delay))
                } catch {
                    return
                }

                guard !Task.isCancelled else {
                    return
                }

                withAnimation(
                    reduceMotion
                        ? .easeInOut(duration: 0.24)
                        : style.animation
                ) {
                    isRevealed = true
                }
            }
    }
}

private extension View {
    func onboardingElementReveal(
        order: Int,
        style: OnboardingRevealStyle = .copy
    ) -> some View {
        modifier(
            OnboardingElementRevealModifier(
                order: order,
                style: style
            )
        )
    }
}

private struct OnboardingRewritingText: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let text: String
    let layoutAlternatives: [String]
    let font: Font
    let foreground: Color
    let startDelayMilliseconds: Int

    @State private var displayedText: String
    @State private var hasAppeared = false

    init(
        _ text: String,
        layoutAlternatives: [String] = [],
        font: Font,
        foreground: Color,
        startDelayMilliseconds: Int = 0
    ) {
        self.text = text
        self.layoutAlternatives = layoutAlternatives
        self.font = font
        self.foreground = foreground
        self.startDelayMilliseconds = startDelayMilliseconds
        _displayedText = State(initialValue: text)
    }

    var body: some View {
        ZStack {
            ForEach(reservedLayoutTexts, id: \.self) { layoutText in
                styledText(layoutText)
                    .hidden()
                    .accessibilityHidden(true)
            }

            styledText(displayedText)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .onAppear {
            displayedText = text
            hasAppeared = true
        }
        .task(id: text) {
            await rewriteIfNeeded()
        }
    }

    private var reservedLayoutTexts: [String] {
        Array(Set(layoutAlternatives + [text]))
    }

    private func styledText(_ value: String) -> some View {
        Text(value)
            .font(font)
            .foregroundStyle(foreground)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @MainActor
    private func rewriteIfNeeded() async {
        guard hasAppeared, displayedText != text else {
            return
        }

        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.18)) {
                displayedText = text
            }
            return
        }

        do {
            if startDelayMilliseconds > 0 {
                try await Task.sleep(
                    for: .milliseconds(startDelayMilliseconds)
                )
            }

            while !displayedText.isEmpty {
                try await Task.sleep(for: .milliseconds(8))
                displayedText.removeLast(min(2, displayedText.count))
            }

            try await Task.sleep(for: .milliseconds(42))

            var remaining = text[...]

            while !remaining.isEmpty {
                try await Task.sleep(for: .milliseconds(11))
                let nextCharacters = remaining.prefix(2)
                displayedText.append(contentsOf: nextCharacters)
                remaining.removeFirst(nextCharacters.count)
            }
        } catch {
            return
        }
    }
}

struct OnboardingIntroView: View {
    @EnvironmentObject private var onboarding: OnboardingStore

    var body: some View {
        OnboardingPage(
            symbol: RelateTheme.Symbols.people,
            title: String(localized: "onboarding.intro.title"),
            message: String(localized: "onboarding.intro.subtitle"),
            buttonTitle: String(localized: "onboarding.intro.start")
        ) {
            Haptics.play(.confirm)
            onboarding.move(to: .contactsPermission)
        }
    }
}

struct OnboardingContactsView: View {
    @EnvironmentObject private var contacts: ContactRepository
    @EnvironmentObject private var onboarding: OnboardingStore

    @State private var isRequesting = false

    private var isDenied: Bool {
        contacts.authorizationStatus == .denied
            || contacts.authorizationStatus == .restricted
    }

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            RelateOnboardingMark(
                systemImage:
                    isDenied
                    ? "person.crop.circle.badge.exclamationmark"
                    : "person.crop.circle.badge.plus"
            )
            .onboardingElementReveal(order: 0, style: .symbol)
            .id("contacts-mark-\(isDenied)")

            VStack(spacing: 12) {
                Text(isDenied ? String(localized: "onboarding.contacts.denied_title") : String(localized: "onboarding.contacts.title"))
                    .font(RelateTheme.Typography.heroTitle)
                    .foregroundStyle(RelateTheme.Colors.textPrimary)
                    .multilineTextAlignment(.center)

                Text(
                    isDenied
                        ? String(localized: "onboarding.contacts.denied_subtitle")
                        : String(localized: "onboarding.contacts.subtitle")
                )
                .foregroundStyle(RelateTheme.Colors.textSecondary)
                .multilineTextAlignment(.center)
            }
            .onboardingElementReveal(order: 1)
            .id("contacts-copy-\(isDenied)")

            Spacer()

            Group {
                if isDenied {
                    VStack(spacing: 12) {
                        Button("common.open_settings") {
                            Haptics.play(.navigation)
                            openSystemSettings()
                        }
                        .buttonStyle(RelatePrimaryButtonStyle())

                        Button("onboarding.contacts.permission_updated") {
                            Task {
                                await contacts.prepare()
                                continueIfAuthorized()
                            }
                        }
                        .buttonStyle(RelateSecondaryButtonStyle())
                    }
                } else {
                    Button {
                        requestContacts()
                    } label: {
                        if isRequesting {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Text("common.continue")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(RelatePrimaryButtonStyle())
                    .disabled(isRequesting)
                }
            }
            .onboardingElementReveal(order: 2, style: .action)
            .id("contacts-actions-\(isDenied)")
        }
        .padding(28)
        .background(RelateScreenBackground())
        .task {
            continueIfAuthorized()
        }
        .onChange(of: contacts.authorizationStatus) { _, _ in
            continueIfAuthorized()
        }
    }

    private func requestContacts() {
        isRequesting = true
        Haptics.play(.confirm)

        Task {
            switch contacts.authorizationStatus {
            case .authorized, .limited:
                onboarding.move(to: .syncingContacts)
            case .notDetermined:
                await contacts.requestAccess()
                continueIfAuthorized()
            case .denied, .restricted:
                Haptics.play(.warning)
            @unknown default:
                Haptics.play(.warning)
            }

            isRequesting = false
        }
    }

    private func continueIfAuthorized() {
        guard contacts.authorizationStatus == .authorized
                || contacts.authorizationStatus == .limited
        else {
            return
        }

        onboarding.contactsAuthorizationSucceeded()
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else {
            return
        }

        UIApplication.shared.open(url)
    }
}

struct OnboardingSyncView: View {
    @EnvironmentObject private var contacts: ContactRepository
    @EnvironmentObject private var onboarding: OnboardingStore

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                RelateOnboardingMark(systemImage: RelateTheme.Symbols.people)
                    .onboardingElementReveal(order: 0, style: .symbol)

                ProgressView()
                    .controlSize(.large)
                    .tint(RelateTheme.Colors.accent)
                    .offset(y: 72)
            }

            VStack(spacing: 8) {
                Text("onboarding.sync.title")
                    .font(RelateTheme.Typography.profileTitle)
                    .foregroundStyle(RelateTheme.Colors.textPrimary)

                Text("onboarding.sync.subtitle")
                    .font(RelateTheme.Typography.metadata)
                    .foregroundStyle(RelateTheme.Colors.textSecondary)
            }
            .padding(.top, 22)
            .onboardingElementReveal(order: 1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RelateScreenBackground())
        .task {
            await contacts.prepare()

            while contacts.isLoading {
                do {
                    try await Task.sleep(for: .milliseconds(100))
                } catch {
                    return
                }
            }

            guard !Task.isCancelled else {
                return
            }

            onboarding.move(to: .addFavorites)
        }
    }
}

struct OnboardingFavoritePicker: View {
    @EnvironmentObject private var repository: ContactRepository
    @EnvironmentObject private var onboarding: OnboardingStore
    @Environment(\.dismiss) private var dismiss

    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: RelateTheme.Spacing.xSmall) {
                        Text("onboarding.favorites.title")
                            .font(RelateTheme.Typography.cardTitle)

                        Text("onboarding.favorites.subtitle")
                            .font(RelateTheme.Typography.metadata)
                            .foregroundStyle(RelateTheme.Colors.textSecondary)
                    }

                    Spacer()

                    Text(
                        onboarding.selectedFavoriteIDs.isEmpty
                            ? String(localized: "onboarding.favorites.select")
                            : String(localized: "onboarding.favorites.selected_count", defaultValue: "\(onboarding.selectedFavoriteIDs.count) SELECTED")
                    )
                    .font(RelateTheme.Typography.eyebrow)
                        .foregroundStyle(
                            onboarding.selectedFavoriteIDs.count
                                >= OnboardingStore.requiredFavoriteCount
                                ? RelateTheme.Colors.emphasis
                                : RelateTheme.Colors.textSecondary
                        )
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .onboardingElementReveal(order: 0, style: .instruction)

                Divider()
                    .overlay(RelateTheme.Colors.divider)

                PeopleBrowser(
                    mode: .multiSelect,
                    selectedContactIDs: onboarding.selectedFavoriteIDs
                ) { contact in
                    Haptics.play(.selection)
                    onboarding.toggleFavorite(contact.id)
                }
            }
            .navigationTitle("onboarding.favorites.navigation_title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    RelateToolbarActionButton(
                        kind: .confirm,
                        accessibilityLabel: String(localized: "common.continue")
                    ) {
                        saveFavorites()
                    }
                    .disabled(
                        onboarding.selectedFavoriteIDs.count
                            < OnboardingStore.requiredFavoriteCount
                            || isSaving
                    )
                }
            }
            .relateScreenChrome()
        }
        .interactiveDismissDisabled()
        .task {
            onboarding.reconcileFavoriteSelection(
                availableContactIDs: Set(repository.contacts.map(\.id))
            )
            onboarding.seedFavoritesIfNeeded(
                repository.contacts
                    .filter { $0.metadata.isFavorite }
                    .map(\.id)
            )
        }
    }

    private func saveFavorites() {
        guard onboarding.selectedFavoriteIDs.count
                >= OnboardingStore.requiredFavoriteCount
        else {
            return
        }

        isSaving = true
        let selectedIDs = onboarding.selectedFavoriteIDs

        Task {
            var allSaved = true

            for contactID in selectedIDs {
                let saved = await repository.setFavorite(true, for: contactID)
                allSaved = allSaved && saved
            }

            guard allSaved else {
                isSaving = false
                Haptics.play(.error)
                return
            }

            Haptics.play(.success)
            onboarding.completeFavoriteSelection()
            dismiss()
        }
    }
}

struct OnboardingCallout: View {
    let title: String
    var message: String?
    var arrowSystemImage = "arrow.down"
    var titleLayoutAlternatives: [String] = []
    var messageLayoutAlternatives: [String] = []

    var body: some View {
        VStack(alignment: .leading, spacing: RelateTheme.Spacing.small) {
            HStack(alignment: .firstTextBaseline, spacing: RelateTheme.Spacing.small) {
                OnboardingRewritingText(
                    title,
                    layoutAlternatives: titleLayoutAlternatives,
                    font: RelateTheme.Typography.bodyStrong,
                    foreground: RelateTheme.Colors.textPrimary
                )

                Image(systemName: arrowSystemImage)
                    .font(.system(size: 14, weight: .light))
                    .foregroundStyle(RelateTheme.Colors.highlight)
                    .frame(width: 20, height: 20)
                    .accessibilityHidden(true)
            }

            if let message {
                OnboardingRewritingText(
                    message,
                    layoutAlternatives: messageLayoutAlternatives,
                    font: RelateTheme.Typography.body,
                    foreground: RelateTheme.Colors.textSecondary,
                    startDelayMilliseconds: 36
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(RelateTheme.Spacing.medium)
        .background(
            RelateTheme.Colors.surface,
            in: RoundedRectangle(cornerRadius: RelateTheme.Radius.large, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .stroke(
                    RelateTheme.Colors.divider,
                    lineWidth: 0.8
                )
        }
        .accessibilityElement(children: .combine)
        .onboardingElementReveal(order: 0, style: .callout)
    }
}

struct OnboardingNotificationPermissionOverlay: View {
    @EnvironmentObject private var notifications: NotificationScheduler
    @EnvironmentObject private var onboarding: OnboardingStore

    @State private var isRequesting = false
    @State private var permissionDenied = false

    var body: some View {
        OnboardingBlockingOverlay {
            VStack(spacing: 18) {
                Image(
                    systemName:
                        permissionDenied
                        ? RelateTheme.Symbols.notificationsOff
                        : RelateTheme.Symbols.notificationsAdd
                )
                    .font(RelateTheme.Iconography.feature)
                    .foregroundStyle(RelateTheme.Colors.emphasis)
                    .frame(width: 76, height: 76)
                    .background(RelateTheme.Colors.emphasisSoft, in: Circle())
                    .onboardingElementReveal(order: 0, style: .symbol)
                    .id("notification-symbol-\(permissionDenied)")

                VStack(spacing: 8) {
                    Text(permissionDenied ? String(localized: "onboarding.notifications.denied_title") : String(localized: "onboarding.notifications.title"))
                        .font(RelateTheme.Typography.profileTitle)
                        .foregroundStyle(RelateTheme.Colors.textPrimary)
                        .multilineTextAlignment(.center)

                    Text(
                        permissionDenied
                            ? String(localized: "onboarding.notifications.denied_subtitle")
                            : String(localized: "onboarding.notifications.subtitle")
                    )
                    .foregroundStyle(RelateTheme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                }
                .onboardingElementReveal(order: 1)
                .id("notification-copy-\(permissionDenied)")

                Group {
                    if permissionDenied {
                        VStack(spacing: 12) {
                            Button("common.open_settings") {
                                Haptics.play(.navigation)
                                openSystemSettings()
                            }
                            .buttonStyle(RelateSecondaryButtonStyle())

                            Button("onboarding.notifications.continue_without") {
                                Haptics.play(.confirm)
                                onboarding.move(to: .finalMessage)
                            }
                            .buttonStyle(RelatePrimaryButtonStyle())
                        }
                    } else {
                        VStack(spacing: RelateTheme.Spacing.regular) {
                            Button {
                                activateNotifications()
                            } label: {
                                if isRequesting {
                                    ProgressView()
                                } else {
                                    Text(
                                        notifications.isAuthorized
                                        ? String(localized: "common.continue")
                                        : String(localized: "onboarding.notifications.enable")
                                    )
                                    .frame(maxWidth: .infinity)
                                }
                            }
                            .buttonStyle(RelatePrimaryButtonStyle())
                            .disabled(isRequesting)

                            if !notifications.isAuthorized {
                                Button("common.not_now") {
                                    Haptics.play(.dismiss)
                                    onboarding.move(to: .finalMessage)
                                }
                                .buttonStyle(RelateSecondaryButtonStyle())
                            }
                        }
                    }
                }
                .onboardingElementReveal(order: 2, style: .action)
                .id("notification-actions-\(permissionDenied)")
            }
        }
        .task {
            await notifications.refreshAuthorization()
            permissionDenied = notifications.authorizationStatus == .denied
        }
    }

    private func activateNotifications() {
        isRequesting = true
        Haptics.play(.confirm)

        Task {
            await notifications.refreshAuthorization()

            if !notifications.isAuthorized,
               notifications.authorizationStatus == .notDetermined {
                await notifications.requestAndSchedule()
            }

            isRequesting = false

            if notifications.isAuthorized {
                Haptics.play(.success)
                onboarding.move(to: .notificationPreview)
            } else {
                Haptics.play(.warning)
                permissionDenied = true
            }
        }
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else {
            return
        }

        UIApplication.shared.open(url)
    }
}

struct OnboardingNotificationPreviewOverlay: View {
    @EnvironmentObject private var contacts: ContactRepository
    @EnvironmentObject private var notifications: NotificationScheduler
    @EnvironmentObject private var onboarding: OnboardingStore

    @State private var hasStarted = false

    var body: some View {
        ZStack(alignment: .top) {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(RelateTheme.Colors.textPrimary.opacity(0.16))
                .contentShape(Rectangle())
                .ignoresSafeArea()

            OnboardingCallout(
                title: String(localized: "onboarding.notifications.preview_title"),
                message: String(localized: "onboarding.notifications.preview_message"),
                arrowSystemImage: "arrow.up"
            )
            .padding(.horizontal, 24)
            .padding(.top, 12)
        }
        .task {
            guard !hasStarted else {
                return
            }

            hasStarted = true
            let scheduled = await notifications.scheduleOnboardingPreview(
                contact: onboarding.previewContactID.flatMap { contacts.contact(withID: $0) },
                contactName: onboarding.previewContactName,
                reminderTitle: onboarding.previewReminderTitle,
                delay: 3
            )

            if scheduled {
                do {
                    try await Task.sleep(for: .seconds(4.2))
                } catch {
                    return
                }
            }

            guard !Task.isCancelled else {
                return
            }

            onboarding.move(to: .finalMessage)
        }
    }
}

struct OnboardingFinalOverlay: View {
    @EnvironmentObject private var onboarding: OnboardingStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isLeaving = false

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            RelateTheme.Colors.textPrimary
                .opacity(0.10)
                .ignoresSafeArea()

            VStack(spacing: 24) {
                Spacer()

                RelateOnboardingMark(systemImage: RelateTheme.Symbols.confirm)
                    .onboardingElementReveal(order: 0, style: .symbol)

                VStack(spacing: 12) {
                    Text("onboarding.finish.title")
                        .font(RelateTheme.Typography.heroTitle)
                        .foregroundStyle(RelateTheme.Colors.textPrimary)

                    Text("onboarding.finish.subtitle")
                        .foregroundStyle(RelateTheme.Colors.textSecondary)

                    Text("onboarding.finish.no_account")
                        .foregroundStyle(RelateTheme.Colors.textSecondary)
                }
                .multilineTextAlignment(.center)
                .onboardingElementReveal(order: 1)

                Spacer()

                Button("onboarding.finish.enter") {
                    finish()
                }
                .buttonStyle(RelatePrimaryButtonStyle())
                .frame(maxWidth: .infinity)
                .onboardingElementReveal(order: 2, style: .action)
            }
            .padding(28)
        }
        .opacity(isLeaving ? 0 : 1)
        .allowsHitTesting(!isLeaving)
    }

    private func finish() {
        Haptics.play(.celebration)
        onboarding.beginCompletion()

        withAnimation(.easeInOut(duration: reduceMotion ? 0.18 : 0.62)) {
            isLeaving = true
        }

        Task { @MainActor in
            do {
                try await Task.sleep(
                    for: .milliseconds(reduceMotion ? 200 : 650)
                )
            } catch {
                return
            }

            onboarding.completeOnboarding()
        }
    }
}

struct OnboardingBlockingOverlay<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            RelateTheme.Colors.textPrimary
                .opacity(0.20)
                .ignoresSafeArea()

            content
                .padding(24)
                .frame(maxWidth: 360)
                .background(
                    RelateTheme.Colors.surface,
                    in: RoundedRectangle(cornerRadius: 26, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(RelateTheme.Colors.divider, lineWidth: 0.8)
                }
                .padding(24)
        }
    }
}

private struct RelateOnboardingMark: View {
    let systemImage: String

    var body: some View {
        ZStack {
            RoundedRectangle(
                cornerRadius: RelateTheme.Radius.large,
                style: .continuous
            )
                .fill(RelateTheme.Colors.accentSoft)
                .frame(width: 154, height: 154)

            RoundedRectangle(
                cornerRadius: RelateTheme.Radius.large,
                style: .continuous
            )
                .stroke(
                    RelateTheme.Colors.accent,
                    lineWidth: 1
                )
                .frame(width: 154, height: 154)

            Circle()
                .fill(RelateTheme.Colors.highlight)
                .frame(width: 8, height: 8)
                .offset(x: 61, y: -61)

            Image(systemName: systemImage)
                .font(RelateTheme.Iconography.feature)
                .foregroundStyle(RelateTheme.Colors.accent)

            Text(verbatim: "RELATE")
                .font(RelateTheme.Typography.micro)
                .foregroundStyle(RelateTheme.Colors.highlight)
                .offset(x: -43, y: 62)
        }
        .frame(width: 166, height: 166)
        .accessibilityHidden(true)
    }
}

private struct OnboardingPage: View {
    let symbol: String
    let title: String
    let message: String
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            RelateOnboardingMark(systemImage: symbol)
                .onboardingElementReveal(order: 0, style: .symbol)

            VStack(spacing: 12) {
                Text(title)
                    .font(RelateTheme.Typography.heroTitle)
                    .foregroundStyle(RelateTheme.Colors.textPrimary)

                Text(message)
                    .foregroundStyle(RelateTheme.Colors.textSecondary)
            }
            .multilineTextAlignment(.center)
            .onboardingElementReveal(order: 1)

            Spacer()

            Button(buttonTitle, action: action)
                .buttonStyle(RelatePrimaryButtonStyle())
                .frame(maxWidth: .infinity)
                .onboardingElementReveal(order: 2, style: .action)
        }
        .padding(28)
        .background(RelateScreenBackground())
    }
}

extension View {
    func onboardingLocked(_ locked: Bool) -> some View {
        allowsHitTesting(!locked)
            .accessibilityHidden(locked)
    }

    func onboardingObscured(_ obscured: Bool) -> some View {
        allowsHitTesting(!obscured)
            .accessibilityHidden(obscured)
    }

    func reportsOnboardingTargetFrame(_ isActive: Bool) -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: OnboardingTargetFramePreferenceKey.self,
                    value:
                        isActive
                        ? proxy.frame(
                            in: .named(onboardingCoordinateSpaceName)
                        )
                        : .zero
                )
            }
        }
    }
}

let onboardingCoordinateSpaceName = "relate.onboarding.coordinateSpace"

struct OnboardingTargetFramePreferenceKey: PreferenceKey {
    static var defaultValue = CGRect.zero

    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()

        if !next.isEmpty {
            value = next
        }
    }
}

enum OnboardingSpotlightShape {
    case circle
    case roundedRectangle(cornerRadius: CGFloat)
}

struct OnboardingSpotlightOverlay: View {
    let targetFrame: CGRect
    var shape: OnboardingSpotlightShape = .roundedRectangle(
        cornerRadius: 24
    )
    var cutoutPadding: CGFloat = 8

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .opacity(0.38)

            Color.black.opacity(0.10)
        }
        .mask {
            Rectangle()
                .fill(.white)
                .overlay {
                    cutoutShape
                        .frame(
                            width: targetFrame.width + cutoutPadding * 2,
                            height: targetFrame.height + cutoutPadding * 2
                        )
                        .position(
                            x: targetFrame.midX,
                            y: targetFrame.midY
                        )
                        .blendMode(.destinationOut)
                }
                .compositingGroup()
        }
        .overlay {
            cutoutShape
                .stroke(
                    RelateTheme.Colors.highlight,
                    lineWidth: 2.5
                )
                .frame(
                    width: targetFrame.width + cutoutPadding * 2,
                    height: targetFrame.height + cutoutPadding * 2
                )
                .position(
                    x: targetFrame.midX,
                    y: targetFrame.midY
                )
        }
        .ignoresSafeArea()
    }

    private var cutoutShape: AnyShape {
        switch shape {
        case .circle:
            return AnyShape(Circle())
        case .roundedRectangle(let cornerRadius):
            return AnyShape(
                RoundedRectangle(
                    cornerRadius: cornerRadius,
                    style: .continuous
                )
            )
        }
    }
}
