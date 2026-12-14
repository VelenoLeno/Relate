import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var repository: ContactRepository
    @EnvironmentObject private var onboarding: OnboardingStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Binding var isSettingsPresented: Bool
    @Binding var path: [String]
    let isQuickAddMenuExpanded: Bool

    @State private var showFavoritePicker = false
    @State private var editingReminder: ContactReminderItem?
    @State private var editingDate: UpcomingRelationshipDate?
    @State private var reminderRange: HomeReminderRange = .sevenDays
    @State private var firstAppRevealPhase = 0
    @State private var presentedCollection: HomeCollection?
    @AppStorage(FavoriteSortOrder.storageKey) private var favoriteSortOrder: FavoriteSortOrder = .alphabetical
    @ScaledMetric(relativeTo: .caption2) private var favoriteLabelHeight = 16

    private var favoriteContacts: [RelationshipContact] {
        favoriteSortOrder.sorted(
            repository.contacts.filter { $0.metadata.isFavorite },
            recentContactIDs: repository.recentContactIDs
        )
    }

    private var favoritesTitle: String {
        String(localized: "home.favorites.count", defaultValue: "Favorites (\(favoriteContacts.count))")
    }

    var body: some View {
        NavigationStack(path: $path) {
            GeometryReader { geometry in
                let content = HomeCollectionData(contacts: repository.contacts, reminderRange: reminderRange)
                let width = max(geometry.size.width - 2 * RelateTheme.Spacing.screen, 0)

                ViewThatFits(in: .vertical) {
                    dashboard(content: content, previewLimit: 3, width: width)
                    dashboard(content: content, previewLimit: 2, width: width)
                    dashboard(content: content, previewLimit: 1, width: width)
                    compactDashboard(content: content, horizontal: false)
                    compactDashboard(content: content, horizontal: true)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.horizontal, RelateTheme.Spacing.screen)
                .padding(.top, RelateTheme.Metrics.pageTop)
                .padding(.bottom, RelateTheme.Spacing.medium)
            }
            .onboardingObscured(
                onboarding.step == .createReminder
            )
            .background(RelateScreenBackground())
            .blur(
                radius:
                    isQuickAddMenuExpanded && !onboarding.isActive
                    ? 2.4
                    : 0
            )
            .allowsHitTesting(!isQuickAddMenuExpanded)
            .animation(
                .easeOut(duration: 0.2),
                value: isQuickAddMenuExpanded
            )
            .navigationTitle(Text(verbatim: ""))
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: String.self) { contactID in
                PersonDetailView(repository: repository, contactID: contactID)
            }
            .toolbar(.hidden, for: .navigationBar)
            .relateScreenChrome()
        }
        .sheet(item: $presentedCollection) { collection in
            HomeCollectionView(collection: collection, reminderRange: reminderRange)
                .environmentObject(repository)
        }
        .sheet(isPresented: $showFavoritePicker) {
            if onboarding.step == .addFavorites {
                OnboardingFavoritePicker()
            } else {
                PersonPicker(
                    title: String(localized: "people.add_to_favorites"),
                    excludedContactIDs: Set(favoriteContacts.map(\.id))
                ) { contact in
                    Task {
                        let saved = await repository.setFavorite(true, for: contact.id)
                        Haptics.play(saved ? .success : .error)
                    }
                }
            }
        }
        .sheet(item: $editingReminder) { item in
            TodoEditorView(
                contact: repository.contact(withID: item.contact.id) ?? item.contact,
                todo: item.todo
            )
            .environmentObject(repository)
        }
        .sheet(item: $editingDate) { item in
            if let importantDate = item.importantDate {
                ImportantDateEditorView(
                    contact: repository.contact(withID: item.contact.id) ?? item.contact,
                    importantDate: importantDate
                )
                .environmentObject(repository)
            }
        }
        .task(id: onboarding.isPresentingFirstAppReveal) {
            await revealFirstAppIfNeeded()
        }
    }

    @MainActor
    private func revealFirstAppIfNeeded() async {
        guard onboarding.isPresentingFirstAppReveal else {
            return
        }

        firstAppRevealPhase = 0

        do {
            try await Task.sleep(
                for: .milliseconds(
                    reduceMotion
                    ? 40
                    : (onboarding.hasCompletedOnboarding ? 100 : 260)
                )
            )

            if reduceMotion {
                withAnimation(.easeInOut(duration: 0.32)) {
                    firstAppRevealPhase = 4
                }

                try await Task.sleep(for: .milliseconds(340))
            } else {
                for phase in 1...4 {
                    withAnimation(RelateTheme.Motion.onboardingEntrance) {
                        firstAppRevealPhase = phase
                    }

                    if phase < 4 {
                        try await Task.sleep(
                            for: .milliseconds(
                                RelateTheme.Motion.onboardingStaggerMilliseconds
                            )
                        )
                    }
                }

                try await Task.sleep(for: .milliseconds(720))
            }
        } catch {
            return
        }

        guard !Task.isCancelled else {
            return
        }

        onboarding.completeFirstAppReveal()
    }

    private var homeIntroduction: some View {
        RelatePageHeader(
            String(localized: "home.title"),
            subtitle: Date.now.formatted(
                .dateTime
                    .weekday(.wide)
                    .month(.wide)
                    .day()
                    .locale(.autoupdatingCurrent)
            ),
            subtitleColor: RelateTheme.Colors.textSecondary
        ) {
            SettingsToolbarButton(isPresented: $isSettingsPresented)
            .buttonStyle(RelateHeaderIconButtonStyle())
            .disabled(onboarding.isActive)
        }
    }

    private func dashboard(
        content: HomeCollectionData,
        previewLimit: Int,
        width: CGFloat
    ) -> some View {
        VStack(alignment: .leading, spacing: RelateTheme.Spacing.large) {
            homeIntroduction
                .firstAppSectionReveal(
                    isActive: onboarding.isPresentingFirstAppReveal,
                    phase: firstAppRevealPhase,
                    requiredPhase: 1,
                    reduceMotion: reduceMotion
                )
            favoritesSection(width: width)
                .firstAppSectionReveal(
                    isActive: onboarding.isPresentingFirstAppReveal,
                    phase: firstAppRevealPhase,
                    requiredPhase: 2,
                    reduceMotion: reduceMotion
                )
            remindersSection(Array(content.reminders.prefix(previewLimit)))
                .onboardingLocked(onboarding.step == .addFavorites)
                .firstAppSectionReveal(
                    isActive: onboarding.isPresentingFirstAppReveal,
                    phase: firstAppRevealPhase,
                    requiredPhase: 3,
                    reduceMotion: reduceMotion
                )
            importantDatesSection(Array(content.dates.prefix(previewLimit)))
                .onboardingLocked(onboarding.step == .addFavorites)
                .firstAppSectionReveal(
                    isActive: onboarding.isPresentingFirstAppReveal,
                    phase: firstAppRevealPhase,
                    requiredPhase: 4,
                    reduceMotion: reduceMotion
                )
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("homeDashboard-\(previewLimit)")
    }

    private func favoritesSection(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: RelateTheme.Spacing.small) {
            RelateSectionHeader(
                favoritesTitle,
                systemImage: RelateTheme.Symbols.favoriteSelected
            ) {
                favoriteSortButton
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: RelateTheme.Spacing.regular) {
                    if !favoriteContacts.isEmpty {
                        ZStack(alignment: .topLeading) {
                            HStack(alignment: .top, spacing: RelateTheme.Spacing.regular) {
                                ForEach(favoriteContacts) { contact in
                                    Button {
                                        repository.markContactRecent(contact.id)
                                        Haptics.play(.navigation)
                                        path.append(contact.id)
                                    } label: {
                                        FavoriteContactCell(contact: contact)
                                            .frame(width: max(72, (width - 36) / 4))
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(onboarding.step == .addFavorites)
                                    .onboardingLocked(onboarding.step == .addFavorites)
                                }
                            }
                            .id(favoriteSortOrder)
                            .transition(.opacity)
                        }
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: favoriteSortOrder)
                    }

                    addFavoriteButton
                        .frame(width: max(72, (width - 36) / 4))
                }
                .padding(.horizontal, RelateTheme.Spacing.screen)
                .padding(.vertical, RelateTheme.Spacing.xSmall)
            }
            .padding(.horizontal, -RelateTheme.Spacing.screen)
            .frame(height: favoriteRowHeight)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .accessibilityIdentifier("homeFavoritesRow")
        }
    }

    private var favoriteRowHeight: CGFloat {
        64 + RelateTheme.Spacing.small + favoriteLabelHeight + 2 * RelateTheme.Spacing.xSmall
    }

    private var addFavoriteButton: some View {
        let isOnboardingTarget = onboarding.step == .addFavorites

        return Button {
            Haptics.play(.navigation)
            showFavoritePicker = true
        } label: {
            FavoriteTile(label: String(localized: "common.add")) {
                ZStack {
                    Circle()
                        .fill(
                            isOnboardingTarget
                            ? RelateTheme.Colors.accent
                            : RelateTheme.Colors.surfaceSecondary
                        )

                    Image(systemName: RelateTheme.Symbols.add)
                        .font(RelateTheme.Iconography.action)
                        .foregroundStyle(
                            isOnboardingTarget
                            ? RelateTheme.Colors.onAccent
                            : RelateTheme.Colors.accent
                        )
                }
                .overlay {
                    if isOnboardingTarget {
                        Circle()
                            .stroke(
                                RelateTheme.Colors.highlight,
                                lineWidth: 2
                            )
                            .padding(3)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("home.favorites.add")
        .accessibilityIdentifier("homeAddFavorite")
        .accessibilityHint(
            isOnboardingTarget
            ? String(localized: "onboarding.favorites.next_step_hint")
            : ""
        )
        .reportsOnboardingTargetFrame(isOnboardingTarget)
    }

    private func showAllButton(_ collection: HomeCollection) -> some View {
        Button {
            Haptics.play(.navigation)
            presentedCollection = collection
        } label: {
            Text("home.show_all")
                .font(RelateTheme.Typography.metadataStrong)
                .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "home.show_all.accessibility_label", defaultValue: "Show all: \(collection.title)"))
        .accessibilityIdentifier("homeShowAll-\(collection.rawValue)")
    }

    private var favoriteSortButton: some View {
        HomeCycleButton(title: favoriteSortOrder.title, value: favoriteSortOrder) {
            favoriteSortOrder = favoriteSortOrder.next
        }
        .accessibilityLabel("home.favorites.sort")
        .accessibilityValue(favoriteSortOrder.accessibilityValue)
        .accessibilityHint(String(localized: "home.favorites.sort.next_hint", defaultValue: "Next order: \(favoriteSortOrder.next.title)"))
        .accessibilityIdentifier("homeFavoritesSort")
        .onboardingLocked(onboarding.step == .addFavorites)
    }

    private var reminderRangeMenu: some View {
        HomeCycleButton(title: reminderRange.shortTitle, value: reminderRange) {
            reminderRange = reminderRange == .today ? .sevenDays : .today
        }
        .accessibilityLabel("home.reminders.period")
        .accessibilityValue(reminderRange.title)
        .accessibilityHint(
            reminderRange == .today
                ? String(localized: "home.reminders.show_week")
                : String(localized: "home.reminders.show_today")
        )
    }

    private func remindersSection(_ items: [ContactReminderItem]) -> some View {
        VStack(alignment: .leading, spacing: RelateTheme.Spacing.small) {
            RelateSectionHeader(String(localized: "reminders.title"), systemImage: RelateTheme.Symbols.reminder) {
                reminderRangeMenu
            }

            if items.isEmpty {
                HomeInlineEmptyState(
                    systemImage: RelateTheme.Symbols.confirm,
                    title: reminderRange.emptyText
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(items) { item in
                        ReminderRow(
                            todo: item.todo,
                            secondaryText: item.contact.shortName,
                            secondaryAccentText: item.todo.reminderDate?.relativeItalian,
                            onComplete: {
                                Task {
                                    _ = await repository.toggleTodo(item.todo.id, for: item.contact.id)
                                }
                            },
                            onOpen: { editingReminder = item }
                        )
                        if item.id != items.last?.id {
                            Divider()
                                .overlay(RelateTheme.Colors.divider)
                                .padding(.leading, 48)
                        }
                    }
                }
            }
        }
    }

    private func importantDatesSection(_ items: [UpcomingRelationshipDate]) -> some View {
        VStack(alignment: .leading, spacing: RelateTheme.Spacing.small) {
            RelateSectionHeader(
                String(localized: "home.upcoming_dates"),
                systemImage: RelateTheme.Symbols.importantDate
            )

            if items.isEmpty {
                HomeInlineEmptyState(
                    systemImage: RelateTheme.Symbols.importantDate,
                    title: String(localized: "important_dates.empty")
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(items) { item in
                        Button {
                            Haptics.play(.navigation)
                            if item.importantDate != nil {
                                editingDate = item
                            } else {
                                repository.markContactRecent(item.contact.id)
                                path.append(item.contact.id)
                            }
                        } label: {
                            RelationshipDateRow(item: item)
                        }
                        .buttonStyle(.plain)
                        if item.id != items.last?.id {
                            Divider()
                                .overlay(RelateTheme.Colors.divider)
                                .padding(.leading, 50)
                        }
                    }
                }
            }
        }
    }

    // When even one preview per section cannot fit, keep every section reachable.
    private func compactDashboard(content: HomeCollectionData, horizontal: Bool) -> some View {
        VStack(alignment: .leading, spacing: RelateTheme.Spacing.medium) {
            if horizontal {
                RelatePageHeader(String(localized: "home.title")) {
                    SettingsToolbarButton(isPresented: $isSettingsPresented)
                        .buttonStyle(RelateHeaderIconButtonStyle())
                        .disabled(onboarding.isActive)
                }
            } else {
                homeIntroduction
            }

            let layout = horizontal
                ? AnyLayout(HStackLayout(alignment: .top, spacing: RelateTheme.Spacing.regular))
                : AnyLayout(VStackLayout(spacing: RelateTheme.Spacing.regular))
            layout {
                compactCollection(.favorites, count: favoriteContacts.count)
                compactCollection(.reminders, count: content.reminders.count)
                    .onboardingLocked(onboarding.step == .addFavorites)
                compactCollection(.dates, count: content.dates.count)
                    .onboardingLocked(onboarding.step == .addFavorites)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("homeCompactDashboard")
    }

    private var compactAddFavoriteButton: some View {
        Button {
            Haptics.play(.navigation)
            showFavoritePicker = true
        } label: {
            Image(systemName: RelateTheme.Symbols.add)
                .font(RelateTheme.Iconography.action)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("home.favorites.add")
        .reportsOnboardingTargetFrame(onboarding.step == .addFavorites)
    }

    private func compactCollection(_ collection: HomeCollection, count: Int) -> some View {
        HStack(spacing: RelateTheme.Spacing.small) {
            Button {
                Haptics.play(.navigation)
                presentedCollection = collection
            } label: {
                VStack(alignment: .leading, spacing: RelateTheme.Spacing.xSmall) {
                    Text(collection == .favorites ? favoritesTitle : collection.title)
                        .font(RelateTheme.Typography.bodyStrong)
                    if collection != .favorites {
                        Text(count, format: .number)
                            .font(RelateTheme.Typography.metadata)
                            .foregroundStyle(RelateTheme.Colors.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(onboarding.step == .addFavorites)
            .accessibilityHint("home.show_all.hint")

            if collection == .favorites {
                favoriteSortButton
                compactAddFavoriteButton
            }
        }
        .padding(RelateTheme.Spacing.regular)
        .background(RelateTheme.Colors.surfaceSecondary, in: RoundedRectangle(cornerRadius: 12))
    }

}

private struct HomeCycleButton<Value: Equatable>: View {
    let title: String
    let value: Value
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.play(.selection)
            withAnimation(.snappy(duration: 0.22), action)
        } label: {
            HStack(spacing: RelateTheme.Spacing.compact) {
                Text(title)
                    .contentTransition(.numericText())

                Image(systemName: RelateTheme.Symbols.menuDisclosure)
                    .font(RelateTheme.Iconography.compact)
                    .symbolEffect(.bounce, value: value)
            }
            .font(RelateTheme.Typography.metadataStrong)
            .foregroundStyle(RelateTheme.Colors.textPrimary)
            .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct HomeInlineEmptyState: View {
    let systemImage: String
    let title: String

    var body: some View {
        HStack(spacing: RelateTheme.Spacing.regular) {
            RelateIconBadge(systemImage: systemImage, size: 34)

            Text(title)
                .font(RelateTheme.Typography.bodyMedium)
                .foregroundStyle(RelateTheme.Colors.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
    }
}

private struct FirstAppSectionRevealModifier: ViewModifier {
    let isActive: Bool
    let phase: Int
    let requiredPhase: Int
    let reduceMotion: Bool

    private var isHidden: Bool {
        isActive && phase < requiredPhase
    }

    func body(content: Content) -> some View {
        content
            .opacity(isHidden ? 0 : 1)
            .offset(
                y:
                    isHidden && !reduceMotion
                    ? -RelateTheme.Motion.onboardingEntranceOffset(
                        for: requiredPhase - 1
                    )
                    : 0
            )
            .scaleEffect(
                1,
                anchor: .top
            )
    }
}

private extension View {
    func firstAppSectionReveal(
        isActive: Bool,
        phase: Int,
        requiredPhase: Int,
        reduceMotion: Bool
    ) -> some View {
        modifier(
            FirstAppSectionRevealModifier(
                isActive: isActive,
                phase: phase,
                requiredPhase: requiredPhase,
                reduceMotion: reduceMotion
            )
        )
    }
}

private struct FavoriteTile<Content: View>: View {
    let label: String
    let content: Content

    init(
        label: String,
        @ViewBuilder content: () -> Content
    ) {
        self.label = label
        self.content = content()
    }

    var body: some View {
        VStack(spacing: RelateTheme.Spacing.small) {
            content
                .frame(width: 64, height: 64)

            Text(label)
                .font(RelateTheme.Typography.caption)
                .foregroundStyle(RelateTheme.Colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct FavoriteContactCell: View {
    let contact: RelationshipContact

    var body: some View {
        FavoriteTile(label: contact.shortName) {
            ContactAvatar(contact: contact, size: 64)
        }
    }
}
