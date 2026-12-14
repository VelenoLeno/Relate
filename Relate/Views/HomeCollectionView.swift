import SwiftUI

enum HomeCollection: String, Identifiable {
    case favorites
    case reminders
    case dates

    var id: String { rawValue }

    var title: String {
        switch self {
        case .favorites: String(localized: "home.favorites")
        case .reminders: String(localized: "reminders.title")
        case .dates: String(localized: "home.upcoming_dates")
        }
    }

    var symbol: String {
        switch self {
        case .favorites: RelateTheme.Symbols.favoriteSelected
        case .reminders: RelateTheme.Symbols.reminder
        case .dates: RelateTheme.Symbols.importantDate
        }
    }
}

enum HomeReminderRange: String, CaseIterable, Identifiable {
    case today
    case sevenDays

    var id: String { rawValue }
    var dayCount: Int { self == .today ? 1 : 7 }
    var shortTitle: String { self == .today ? String(localized: "home.period.today_short") : String(localized: "home.period.week_short") }
    var title: String { self == .today ? String(localized: "reminders.today") : String(localized: "reminders.next_7_days") }
    var emptyText: String {
        self == .today ? String(localized: "reminders.empty_today") : String(localized: "reminders.empty_week")
    }
}

/// Home previews and full lists use the same filters and ordering.
struct HomeCollectionData {
    let reminders: [ContactReminderItem]
    let dates: [UpcomingRelationshipDate]

    init(contacts: [RelationshipContact], reminderRange: HomeReminderRange, now: Date = .now) {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: reminderRange.dayCount, to: start) ?? start

        reminders = contacts.flatMap { contact in
            contact.metadata.activeTodos.compactMap { todo -> ContactReminderItem? in
                guard let date = todo.reminderDate, date >= start, date < end else { return nil }
                return ContactReminderItem(contact: contact, todo: todo)
            }
        }
        .sorted {
            let lhs = $0.todo.reminderDate ?? .distantFuture
            let rhs = $1.todo.reminderDate ?? .distantFuture
            return lhs == rhs ? $0.id < $1.id : lhs < rhs
        }

        var upcoming: [UpcomingRelationshipDate] = []
        for contact in contacts {
            if let birthday = nextBirthday(from: contact.birthday, relativeTo: now) {
                upcoming.append(UpcomingRelationshipDate(
                    id: "\(contact.id)-birthday",
                    contact: contact,
                    title: String(localized: "important_dates.birthday"),
                    date: birthday,
                    symbol: RelateTheme.Symbols.birthday,
                    importantDate: nil
                ))
            }
            for item in contact.metadata.importantDates {
                if let date = item.nextOccurrence(from: now) {
                    upcoming.append(UpcomingRelationshipDate(
                        id: "\(contact.id)-\(item.id.uuidString)",
                        contact: contact,
                        title: item.title,
                        date: date,
                        symbol: RelateTheme.Symbols.importantDate,
                        importantDate: item
                    ))
                }
            }
        }
        dates = upcoming.sorted { $0.date == $1.date ? $0.id < $1.id : $0.date < $1.date }
    }
}

struct HomeCollectionView: View {
    @EnvironmentObject private var repository: ContactRepository
    @Environment(\.dismiss) private var dismiss

    let collection: HomeCollection
    @State var reminderRange: HomeReminderRange
    @AppStorage(FavoriteSortOrder.storageKey) private var favoriteSortOrder: FavoriteSortOrder = .alphabetical

    @State private var path: [String] = []
    @State private var editingReminder: ContactReminderItem?
    @State private var editingDate: UpcomingRelationshipDate?

    private var favorites: [RelationshipContact] {
        favoriteSortOrder.sorted(
            repository.contacts.filter { $0.metadata.isFavorite },
            recentContactIDs: repository.recentContactIDs
        )
    }

    var body: some View {
        let content = HomeCollectionData(contacts: repository.contacts, reminderRange: reminderRange)
        NavigationStack(path: $path) {
            List {
                switch collection {
                case .favorites:
                    if favorites.isEmpty {
                        emptyState(String(localized: "home.favorites.empty"))
                    } else {
                        ForEach(favorites) { contact in
                            Button {
                                openContact(contact)
                            } label: {
                                HStack(spacing: RelateTheme.Spacing.regular) {
                                    ContactAvatar(contact: contact, size: 44)
                                    Text(contact.displayName)
                                        .font(RelateTheme.Typography.cardTitle)
                                    Spacer()
                                    Image(systemName: RelateTheme.Symbols.disclosure)
                                        .foregroundStyle(RelateTheme.Colors.textTertiary)
                                        .accessibilityHidden(true)
                                }
                                .frame(minHeight: 52)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                case .reminders:
                    if content.reminders.isEmpty {
                        emptyState(reminderRange.emptyText)
                    } else {
                        ForEach(content.reminders) { item in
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
                        }
                    }
                case .dates:
                    if content.dates.isEmpty {
                        emptyState(String(localized: "important_dates.empty"))
                    } else {
                        ForEach(content.dates) { item in
                            Button {
                                Haptics.play(.navigation)
                                if item.importantDate != nil {
                                    editingDate = item
                                } else {
                                    openContact(item.contact)
                                }
                            } label: {
                                RelationshipDateRow(item: item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .listStyle(.plain)
            .relateListAppearance()
            .navigationTitle(collection.title)
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: String.self) { contactID in
                PersonDetailView(repository: repository, contactID: contactID)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    RelateToolbarActionButton(kind: .dismiss, accessibilityLabel: String(localized: "common.close")) {
                        Haptics.play(.dismiss)
                        dismiss()
                    }
                }
                if collection == .reminders {
                    ToolbarItem(placement: .topBarTrailing) {
                        Picker("home.period", selection: $reminderRange) {
                            ForEach(HomeReminderRange.allCases) { range in
                                Text(range.title).tag(range)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                }
            }
            .refreshable { await repository.reload() }
            .relateScreenChrome()
        }
        .sheet(item: $editingReminder) { item in
            TodoEditorView(
                contact: repository.contact(withID: item.contact.id) ?? item.contact,
                todo: item.todo
            )
        }
        .sheet(item: $editingDate) { item in
            if let importantDate = item.importantDate {
                ImportantDateEditorView(
                    contact: repository.contact(withID: item.contact.id) ?? item.contact,
                    importantDate: importantDate
                )
            }
        }
    }

    private func openContact(_ contact: RelationshipContact) {
        Haptics.play(.navigation)
        repository.markContactRecent(contact.id)
        path.append(contact.id)
    }

    private func emptyState(_ title: String) -> some View {
        ContentUnavailableView(title, systemImage: collection.symbol)
            .listRowSeparator(.hidden)
    }
}
