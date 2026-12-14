import SwiftUI

struct RemindersView: View {
    @EnvironmentObject private var repository: ContactRepository
    @StateObject private var settings = SettingsStore.shared

    let isQuickAddMenuExpanded: Bool

    @State private var editingReminder: ContactReminderItem?

    private var sortedReminders: [ContactReminderItem] {
        repository.contacts
            .flatMap { contact in
                contact.metadata.todos.map {
                    ContactReminderItem(contact: contact, todo: $0)
                }
            }
            .sorted {
                let lhs = $0.todo.reminderDate ?? .distantFuture
                let rhs = $1.todo.reminderDate ?? .distantFuture

                if lhs == rhs {
                    return $0.todo.createdAt < $1.todo.createdAt
                }

                return lhs < rhs
            }
    }

    private var activeReminders: [ContactReminderItem] {
        sortedReminders.filter { !$0.todo.isCompleted }
    }

    private var completedReminders: [ContactReminderItem] {
        sortedReminders.filter { $0.todo.isCompleted }
    }

    private var visibleReminders: [ContactReminderItem] {
        settings.showCompletedReminders
            ? sortedReminders
            : activeReminders
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                RelatePageHeader(String(localized: "reminders.title"))
                .padding(.horizontal, RelateTheme.Spacing.screen)
                .padding(.top, RelateTheme.Metrics.pageTop)
                .padding(.bottom, RelateTheme.Metrics.pageHeaderBottom)

                Picker(
                    "reminders.filter",
                    selection: $settings.showCompletedReminders
                ) {
                    Text("reminders.filter.pending").tag(false)
                    Text("reminders.filter.all").tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, RelateTheme.Spacing.screen)
                .padding(.bottom, RelateTheme.Spacing.medium)
                .onChange(of: settings.showCompletedReminders) { _, _ in
                    Haptics.play(.selection)
                }

                Group {
                    if visibleReminders.isEmpty {
                        VStack {
                            Spacer()
                            RelateEmptyState(
                                systemImage: RelateTheme.Symbols.confirm,
                                title:
                                    settings.showCompletedReminders
                                    ? String(localized: "reminders.empty")
                                    : String(localized: "reminders.all_done"),
                                message:
                                    settings.showCompletedReminders
                                    ? String(localized: "reminders.empty_message")
                                    : String(localized: "reminders.all_done_message")
                            )
                            .padding(.horizontal, RelateTheme.Spacing.screen)
                            Spacer()
                        }
                    } else {
                        List {
                            if !activeReminders.isEmpty {
                                Section {
                                    reminderRows(activeReminders)
                                } header: {
                                    RelateTechnicalLabel(
                                        title: reminderCountText,
                                        systemImage: RelateTheme.Symbols.reminder
                                    )
                                }
                            }

                            if settings.showCompletedReminders,
                               !completedReminders.isEmpty {
                                Section {
                                    reminderRows(completedReminders)
                                } header: {
                                    RelateTechnicalLabel(
                                        title: String(localized: "reminders.completed"),
                                        systemImage: RelateTheme.Symbols.reminderCompleted
                                    )
                                }
                            }
                        }
                        .listStyle(.plain)
                        .relateListAppearance()
                    }
                }
            }
            .blur(radius: isQuickAddMenuExpanded ? 2.4 : 0)
            .allowsHitTesting(!isQuickAddMenuExpanded)
            .animation(
                .easeOut(duration: 0.2),
                value: isQuickAddMenuExpanded
            )
            .toolbar(.hidden, for: .navigationBar)
            .relateScreenChrome()
        }
        .sheet(item: $editingReminder) { item in
            TodoEditorView(
                contact: currentContact(for: item),
                todo: item.todo
            )
        }
    }

    private var reminderCountText: String {
        let activeCount = activeReminders.count
        switch activeCount {
        case 0:
            return String(localized: "reminders.all_done")
        default:
            return String(localized: "reminders.pending_count", defaultValue: "\(activeCount) to complete")
        }
    }

    private func currentContact(
        for item: ContactReminderItem
    ) -> RelationshipContact {
        repository.contact(withID: item.contact.id) ?? item.contact
    }

    @ViewBuilder
    private func reminderRows(
        _ items: [ContactReminderItem]
    ) -> some View {
        ForEach(items) { item in
            ReminderRow(
                todo: item.todo,
                secondaryText: item.contact.shortName,
                secondaryAccentText: item.todo.reminderDate?.relativeItalian,
                onComplete: {
                    Task {
                        _ = await repository.toggleTodo(
                            item.todo.id,
                            for: item.contact.id
                        )
                    }
                },
                onOpen: {
                    editingReminder = item
                }
            )
            .listRowInsets(
                EdgeInsets(
                    top: RelateTheme.Spacing.hairline,
                    leading: RelateTheme.Spacing.medium,
                    bottom: RelateTheme.Spacing.hairline,
                    trailing: RelateTheme.Spacing.medium
                )
            )
            .listRowBackground(RelateTheme.Colors.background)
            .listRowSeparatorTint(RelateTheme.Colors.divider)
            .swipeActions(edge: .trailing) {
                Button {
                    Haptics.play(.destructive)

                    Task {
                        _ = await repository.deleteTodo(
                            item.todo.id,
                            for: item.contact.id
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

}
