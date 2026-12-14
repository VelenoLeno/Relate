import SwiftUI

struct PersonDetailView: View {
    @ObservedObject var repository: ContactRepository

    let contactID: String

    @State private var editor: Editor?
    @State private var emotionalTankDraft: EmotionalTankDraft?
    @State private var isSavingEmotionalTank = false

    private enum Editor: Identifiable {
        case reminder(ContactTodo)
        case importantDate(ImportantDate)
        case note(ContactNote)

        var id: String {
            switch self {
            case .reminder(let item):
                "reminder-\(item.id)"
            case .importantDate(let item):
                "date-\(item.id)"
            case .note(let item):
                "note-\(item.id)"
            }
        }
    }

    private var contact: RelationshipContact? {
        repository.contact(withID: contactID)
    }

    private var emotionalTankLevel: Double? {
        if let emotionalTankDraft {
            return emotionalTankDraft.level
        }
        return contact?.metadata.emotionalTankLevel
    }

    var body: some View {
        Group {
            if let contact {
                List {
                    Section {
                        profile(contact)
                            .listRowInsets(
                                EdgeInsets(
                                    top: RelateTheme.Spacing.xSmall,
                                    leading: RelateTheme.Spacing.screen,
                                    bottom: RelateTheme.Spacing.xSmall,
                                    trailing: RelateTheme.Spacing.screen
                                )
                            )
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                    .listSectionSeparator(.hidden)

                    emotionalTankSection
                    loveLanguagesSection(contact)
                    remindersSection(contact)
                    importantDatesSection(contact)
                    notesSection(contact)
                }
                .listStyle(.plain)
                .listSectionSpacing(RelateTheme.Metrics.listSectionSpacing)
                .relateListAppearance()
                .navigationTitle(contact.displayName)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        favoriteButton(contact)
                    }
                }
            } else {
                ContentUnavailableView(
                    "people.unavailable",
                    systemImage: RelateTheme.Symbols.contactUnavailable
                )
            }
        }
        .relateScreenChrome()
        .toolbar(.visible, for: .navigationBar)
        .sheet(item: $editor) { value in
            Group {
                if let contact {
                    switch value {
                    case .reminder(let todo):
                        TodoEditorView(contact: contact, todo: todo)
                    case .importantDate(let date):
                        ImportantDateEditorView(contact: contact, importantDate: date)
                    case .note(let note):
                        ContactNoteEditorView(contact: contact, note: note)
                    }
                }
            }
            .environmentObject(repository)
        }
        .environmentObject(repository)
    }

    private func profile(_ contact: RelationshipContact) -> some View {
        HStack(spacing: RelateTheme.Spacing.medium) {
            ContactAvatar(
                contact: contact,
                size: 68,
                emotionalTankPreview: emotionalTankDraft
            )

            VStack(alignment: .leading, spacing: RelateTheme.Spacing.compact) {
                Text(contact.displayName)
                    .font(RelateTheme.Typography.profileTitle)
                    .foregroundStyle(RelateTheme.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(reminderSummary(for: contact))
                    .font(RelateTheme.Typography.metadata)
                    .foregroundStyle(RelateTheme.Colors.textSecondary)
            }
        }
        .padding(.vertical, RelateTheme.Spacing.small)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var emotionalTankSection: some View {
        Section {
            VStack(alignment: .leading, spacing: RelateTheme.Spacing.xSmall) {
                Text(emotionalTankLevel == nil ? String(localized: "emotional_tank.unset") : String(localized: "emotional_tank.user_selected"))
                    .font(RelateTheme.Typography.metadata)
                    .foregroundStyle(RelateTheme.Colors.textSecondary)

                EmotionalTankSlider(
                    level: emotionalTankLevel,
                    onChange: { level in
                        emotionalTankDraft = EmotionalTankDraft(level: level)
                    },
                    onCommit: {
                        if let emotionalTankDraft {
                            saveEmotionalTankLevel(emotionalTankDraft.level)
                        }
                    },
                    onCancel: {
                        emotionalTankDraft = nil
                    }
                )
                .frame(height: 44)
                .disabled(isSavingEmotionalTank)

                Button("emotional_tank.reset") {
                    saveEmotionalTankLevel(nil)
                }
                .font(RelateTheme.Typography.metadata)
                .frame(minHeight: 44, alignment: .leading)
                .disabled(emotionalTankLevel == nil || isSavingEmotionalTank)
                .accessibilityIdentifier("resetEmotionalTank")
            }
            .listRowInsets(detailRowInsets(vertical: RelateTheme.Spacing.xSmall))
            .listRowBackground(RelateTheme.Colors.surface)
            .listRowSeparator(.hidden)
        } header: {
            detailSectionHeader(String(localized: "emotional_tank.title"), systemImage: "drop")
        }
        .listSectionSeparator(.hidden)
    }

    private func loveLanguagesSection(_ contact: RelationshipContact) -> some View {
        Section {
            LoveLanguagePicker(impacts: contact.metadata.loveLanguageImpacts) { language, impact in
                await repository.setLoveLanguageImpact(impact, for: language, contactID: contactID)
            }
            .listRowInsets(detailRowInsets(vertical: RelateTheme.Spacing.small))
            .listRowBackground(RelateTheme.Colors.surface)
            .listRowSeparator(.hidden)
        } header: {
            detailSectionHeader(String(localized: "love_languages.title"), systemImage: "heart")
        }
        .listSectionSeparator(.hidden)
    }

    private func saveEmotionalTankLevel(_ level: Double?) {
        guard !isSavingEmotionalTank else { return }
        guard level != contact?.metadata.emotionalTankLevel else {
            emotionalTankDraft = nil
            return
        }

        emotionalTankDraft = EmotionalTankDraft(level: level)
        isSavingEmotionalTank = true

        Task {
            let saved = await repository.setEmotionalTankLevel(level, for: contactID)
            emotionalTankDraft = nil
            isSavingEmotionalTank = false
            Haptics.play(saved ? .success : .error)
        }
    }

    @ViewBuilder
    private func remindersSection(
        _ contact: RelationshipContact
    ) -> some View {
        Section {
            if contact.metadata.todosForContactDisplay.isEmpty {
                Text("reminders.empty")
                    .foregroundStyle(RelateTheme.Colors.textSecondary)
                    .listRowBackground(RelateTheme.Colors.surface)
                    .listRowSeparator(.hidden)
            } else {
                ForEach(contact.metadata.todosForContactDisplay) { todo in
                    ReminderRow(
                        todo: todo,
                        secondaryAccentText: todo.reminderDate?.relativeItalian,
                        minHeight: RelateTheme.Metrics.compactRowMinHeight,
                        onComplete: {
                            Task {
                                _ = await repository.toggleTodo(todo.id, for: contact.id)
                            }
                        },
                        onOpen: {
                            editor = .reminder(todo)
                        }
                    )
                    .listRowInsets(detailRowInsets(vertical: 0))
                    .listRowBackground(RelateTheme.Colors.surface)
                    .listRowSeparator(.hidden)
                    .swipeActions(edge: .trailing) {
                        Button {
                            Haptics.play(.destructive)

                            Task {
                                _ = await repository.deleteTodo(todo.id, for: contact.id)
                            }
                        } label: {
                            Label(
                                "common.delete",
                                systemImage: RelateTheme.Symbols.delete
                            )
                        }
                        .tint(RelateTheme.Colors.highlight)
                    }
                }
            }
        } header: {
            detailSectionHeader(
                String(localized: "reminders.title"),
                systemImage: RelateTheme.Symbols.reminder
            )
        }
        .listSectionSeparator(.hidden)
    }

    @ViewBuilder
    private func importantDatesSection(
        _ contact: RelationshipContact
    ) -> some View {
        Section {
            if let birthday = nextBirthday(from: contact.birthday) {
                dateRow(
                    icon: RelateTheme.Symbols.birthday,
                    title: String(localized: "important_dates.birthday"),
                    date: birthday
                )
                .listRowInsets(detailRowInsets(vertical: RelateTheme.Spacing.hairline))
                .listRowBackground(RelateTheme.Colors.surface)
                .listRowSeparator(.hidden)
            }

            ForEach(contact.metadata.importantDates) { item in
                if let date = item.nextOccurrence() {
                    Button {
                        Haptics.play(.navigation)
                        editor = .importantDate(item)
                    } label: {
                        dateRow(
                            icon: RelateTheme.Symbols.importantDate,
                            title: item.title,
                            date: date
                        )
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(detailRowInsets(vertical: RelateTheme.Spacing.hairline))
                    .listRowBackground(RelateTheme.Colors.surface)
                    .listRowSeparator(.hidden)
                    .swipeActions(edge: .trailing) {
                        Button {
                            Haptics.play(.destructive)

                            Task {
                                _ = await repository.deleteImportantDate(
                                    item.id,
                                    for: contact.id
                                )
                            }
                        } label: {
                            Label(
                                "common.delete",
                                systemImage: RelateTheme.Symbols.delete
                            )
                        }
                        .tint(RelateTheme.Colors.highlight)
                    }
                }
            }

            if contact.birthday == nil && contact.metadata.importantDates.isEmpty {
                Text("important_dates.empty")
                    .foregroundStyle(RelateTheme.Colors.textSecondary)
                    .listRowBackground(RelateTheme.Colors.surface)
                    .listRowSeparator(.hidden)
            }
        } header: {
            detailSectionHeader(
                String(localized: "important_dates.title"),
                systemImage: RelateTheme.Symbols.importantDate
            )
        }
        .listSectionSeparator(.hidden)
    }

    @ViewBuilder
    private func notesSection(
        _ contact: RelationshipContact
    ) -> some View {
        Section {
            if contact.metadata.notes.isEmpty {
                Text("notes.empty")
                    .foregroundStyle(RelateTheme.Colors.textSecondary)
                    .listRowBackground(RelateTheme.Colors.surface)
                    .listRowSeparator(.hidden)
            } else {
                ForEach(contact.metadata.notes.sorted { $0.updatedAt > $1.updatedAt }) { note in
                    Button {
                        Haptics.play(.navigation)
                        editor = .note(note)
                    } label: {
                        VStack(alignment: .leading, spacing: RelateTheme.Spacing.xSmall) {
                            Text(note.text)
                                .foregroundStyle(RelateTheme.Colors.textPrimary)
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)

                            Text(note.updatedAt, format: .dateTime.day().month().year())
                                .font(RelateTheme.Typography.caption)
                                .foregroundStyle(RelateTheme.Colors.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(detailRowInsets(vertical: RelateTheme.Spacing.xSmall))
                    .listRowBackground(RelateTheme.Colors.surface)
                    .listRowSeparator(.hidden)
                    .swipeActions(edge: .trailing) {
                        Button {
                            Haptics.play(.destructive)

                            Task {
                                _ = await repository.deleteNote(note.id, for: contact.id)
                            }
                        } label: {
                            Label(
                                "common.delete",
                                systemImage: RelateTheme.Symbols.delete
                            )
                        }
                        .tint(RelateTheme.Colors.highlight)
                    }
                }
            }
        } header: {
            detailSectionHeader(
                String(localized: "notes.title"),
                systemImage: RelateTheme.Symbols.note
            )
        }
        .listSectionSeparator(.hidden)
    }

    private func favoriteButton(
        _ contact: RelationshipContact
    ) -> some View {
        Button {
            let newValue = !contact.metadata.isFavorite
            Haptics.play(newValue ? .confirm : .tap)

            Task {
                let didSave = await repository.setFavorite(newValue, for: contact.id)

                if !didSave {
                    Haptics.play(.error)
                }
            }
        } label: {
            Label(
                contact.metadata.isFavorite ? String(localized: "people.remove_from_favorites") : String(localized: "people.add_to_favorites"),
                systemImage:
                    contact.metadata.isFavorite
                    ? RelateTheme.Symbols.favoriteSelected
                    : RelateTheme.Symbols.favorite
            )
            .font(RelateTheme.Iconography.action)
            .foregroundStyle(
                contact.metadata.isFavorite
                    ? RelateTheme.Colors.highlight
                    : RelateTheme.Colors.accent
            )
        }
        .tint(
            contact.metadata.isFavorite
                ? RelateTheme.Colors.highlight
                : RelateTheme.Colors.accent
        )
    }

    private func dateRow(
        icon: String,
        title: String,
        date: Date
    ) -> some View {
        HStack(spacing: RelateTheme.Spacing.regular) {
            RelateIconBadge(systemImage: icon, size: 36)

            Text(title)
                .font(RelateTheme.Typography.cardTitle)
                .foregroundStyle(RelateTheme.Colors.textPrimary)

            Spacer()

            Text(date, format: .dateTime.day().month(.wide))
                .font(RelateTheme.Typography.metadataStrong)
                .foregroundStyle(RelateTheme.Colors.textSecondary)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private func detailSectionHeader(
        _ title: String,
        systemImage: String
    ) -> some View {
        RelateTechnicalLabel(title: title, systemImage: systemImage)
    }

    private func detailRowInsets(vertical: CGFloat) -> EdgeInsets {
        EdgeInsets(
            top: vertical,
            leading: RelateTheme.Spacing.medium,
            bottom: vertical,
            trailing: RelateTheme.Spacing.medium
        )
    }

    private func reminderSummary(
        for contact: RelationshipContact
    ) -> String {
        let count = contact.metadata.activeTodos.count

        switch count {
        case 0:
            return String(localized: "reminders.empty_active")
        default:
            return String(localized: "reminders.active_count", defaultValue: "\(count) active reminders")
        }
    }
}
