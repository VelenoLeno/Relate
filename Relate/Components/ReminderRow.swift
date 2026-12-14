import SwiftUI

struct ContactReminderItem: Identifiable {
    let contact: RelationshipContact
    let todo: ContactTodo

    var id: String {
        "\(contact.id)-\(todo.id.uuidString)"
    }
}

struct ReminderRow: View {
    let todo: ContactTodo
    var secondaryText: String?
    var secondaryAccentText: String?
    var minHeight = RelateTheme.Metrics.standardRowMinHeight
    let onComplete: () -> Void
    let onOpen: () -> Void

    @State private var optimisticCompletion: Bool?

    private var isDisplayedCompleted: Bool {
        optimisticCompletion ?? todo.isCompleted
    }

    var body: some View {
        HStack(
            alignment: .center,
            spacing: RelateTheme.Spacing.xSmall
        ) {
            Button {
                let newValue = !isDisplayedCompleted

                Haptics.play(
                    newValue ? .completion : .selection
                )

                withAnimation(RelateTheme.Motion.standard) {
                    optimisticCompletion = newValue
                }

                Task { @MainActor in
                    if newValue {
                        try? await Task.sleep(
                            for: .milliseconds(180)
                        )
                    }

                    onComplete()
                }
            } label: {
                Image(
                    systemName:
                        isDisplayedCompleted
                        ? RelateTheme.Symbols.reminderCompleted
                        : RelateTheme.Symbols.reminderPending
                )
                .font(RelateTheme.Iconography.status)
                .foregroundStyle(
                    isDisplayedCompleted
                    ? RelateTheme.Colors.textTertiary
                    : RelateTheme.Colors.textSecondary
                )
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                isDisplayedCompleted
                ? String(localized: "reminders.mark_incomplete", defaultValue: "Mark \(todo.title) as incomplete")
                : String(localized: "reminders.complete", defaultValue: "Complete \(todo.title)")
            )

            Button {
                Haptics.play(.navigation)
                onOpen()
            } label: {
                HStack(
                    alignment: .center,
                    spacing: RelateTheme.Spacing.small
                ) {
                    VStack(
                        alignment: .leading,
                        spacing: RelateTheme.Spacing.hairline
                    ) {
                        Text(todo.title)
                            .font(RelateTheme.Typography.cardTitle)
                            .foregroundStyle(
                                isDisplayedCompleted
                                ? RelateTheme.Colors.textSecondary
                                : RelateTheme.Colors.textPrimary
                            )
                            .strikethrough(isDisplayedCompleted)
                            .lineLimit(1)
                            .multilineTextAlignment(.leading)

                        if hasSecondaryContent {
                            HStack(
                                spacing: RelateTheme.Spacing.xSmall
                            ) {
                                if let secondaryText,
                                   !secondaryText.isEmpty {
                                    Text(secondaryText)
                                        .foregroundStyle(
                                            RelateTheme.Colors.textSecondary
                                        )
                                }

                                if let secondaryText,
                                   !secondaryText.isEmpty,
                                   let secondaryAccentText,
                                   !secondaryAccentText.isEmpty {
                                    Text(verbatim: "·")
                                        .foregroundStyle(
                                            RelateTheme.Colors.textTertiary
                                        )
                                }

                                if let secondaryAccentText,
                                   !secondaryAccentText.isEmpty {
                                    Text(secondaryAccentText)
                                        .foregroundStyle(
                                            isDisplayedCompleted
                                            ? RelateTheme.Colors.textTertiary
                                            : RelateTheme.Colors.textSecondary
                                        )
                                }
                            }
                            .font(RelateTheme.Typography.metadata)
                            .strikethrough(isDisplayedCompleted)
                            .lineLimit(1)
                        }

                    }

                    Spacer(
                        minLength: RelateTheme.Spacing.small
                    )

                    Image(
                        systemName: RelateTheme.Symbols.disclosure
                    )
                    .font(RelateTheme.Iconography.disclosure)
                    .foregroundStyle(
                        RelateTheme.Colors.textTertiary
                    )
                    .accessibilityHidden(true)
                }
                .frame(minHeight: minHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(
                "reminders.edit_hint"
            )
        }
        .opacity(
            isDisplayedCompleted ? 0.62 : 1
        )
        .scaleEffect(
            optimisticCompletion == true ? 0.98 : 1
        )
        .onChange(of: todo.isCompleted) { _, _ in
            optimisticCompletion = nil
        }
    }

    private var hasSecondaryContent: Bool {
        !(secondaryText ?? "").isEmpty
            || !(secondaryAccentText ?? "").isEmpty
    }
}
