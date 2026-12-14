import SwiftUI

enum QuickAddContentType: CaseIterable, Identifiable, Hashable {
    case reminder
    case importantDate
    case note

    var id: Self { self }

    var title: String {
        switch self {
        case .reminder:
            return String(localized: "reminders.editor.title")
        case .note:
            return String(localized: "notes.editor.title")
        case .importantDate:
            return String(localized: "important_dates.editor.title")
        }
    }

    var systemImage: String {
        switch self {
        case .reminder:
            return RelateTheme.Symbols.reminderList
        case .note:
            return RelateTheme.Symbols.noteAdd
        case .importantDate:
            return RelateTheme.Symbols.importantDateAdd
        }
    }
}

struct QuickAddControl: View {
    @EnvironmentObject private var repository: ContactRepository

    @Binding var isMenuExpanded: Bool
    let preselectedContactID: String?
    var contentTypes: [QuickAddContentType] = QuickAddContentType.allCases
    var emphasizesActions = false
    var reminderInitialTitle = ""
    var onReminderSaved: ((RelationshipContact, ContactTodo) -> Void)?
    var onFlowPresentationChanged: ((Bool) -> Void)?

    @State private var showPersonPicker = false
    @State private var showEditor = false
    @State private var contentType: QuickAddContentType?
    @State private var selectedContact: RelationshipContact?

    private var preselectedContact: RelationshipContact? {
        preselectedContactID.flatMap { repository.contact(withID: $0) }
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.clear
                .frame(width: 1, height: 1)
                .allowsHitTesting(false)

            if isMenuExpanded {
                VStack(alignment: .trailing, spacing: RelateTheme.Spacing.small) {
                    ForEach(contentTypes) { type in
                        actionButton(for: type)
                    }
                }
                .transition(.opacity)
            }
        }
        .animation(RelateTheme.Motion.quick, value: isMenuExpanded)
        .sheet(
            isPresented: $showPersonPicker,
            onDismiss: {
                guard selectedContact != nil else {
                    finish()
                    return
                }

                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(350))
                    showEditor = true
                }
            }
        ) {
            PersonPicker(title: String(localized: "people.choose")) { contact in
                selectedContact = contact
            }
        }
        .sheet(
            isPresented: $showEditor,
            onDismiss: finish
        ) {
            if let selectedContact, let contentType {
                switch contentType {
                case .reminder:
                    TodoEditorView(
                        contact: selectedContact,
                        initialTitle: reminderInitialTitle,
                        onSaved: { todo in
                            onReminderSaved?(selectedContact, todo)
                        }
                    )
                case .note:
                    ContactNoteEditorView(contact: selectedContact)
                case .importantDate:
                    ImportantDateEditorView(contact: selectedContact)
                }
            }
        }
    }

    private func actionButton(
        for type: QuickAddContentType
    ) -> some View {
        Button {
            Haptics.play(.selection)
            contentType = type
            selectedContact = preselectedContact
            onFlowPresentationChanged?(true)

            withAnimation(.easeInOut(duration: 0.22)) {
                isMenuExpanded = false
            }

            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(140))
                continueFlow()
            }
        } label: {
            HStack(spacing: RelateTheme.Spacing.regular) {
                Text(contextualTitle(for: type))
                    .font(RelateTheme.Typography.metadataStrong)
                    .foregroundStyle(RelateTheme.Colors.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                Image(systemName: type.systemImage)
                    .font(RelateTheme.Iconography.action)
                    .frame(width: 40, height: 40)
                    .foregroundStyle(RelateTheme.Colors.onAccent)
                    .background(RelateTheme.Colors.accent, in: Circle())
                    .overlay {
                        Circle()
                            .stroke(
                                RelateTheme.Colors.accent,
                                lineWidth: 0.8
                            )
                    }
            }
            .padding(.leading, 14)
            .padding(.trailing, 5)
            .padding(.vertical, 5)
            .background(
                RelateTheme.Colors.background,
                in: RoundedRectangle(
                    cornerRadius: RelateTheme.Radius.medium,
                    style: .continuous
                )
            )
            .overlay {
                RoundedRectangle(
                    cornerRadius: RelateTheme.Radius.medium,
                    style: .continuous
                )
                    .stroke(
                        emphasizesActions
                            ? RelateTheme.Colors.emphasis
                            : RelateTheme.Colors.divider,
                        lineWidth: emphasizesActions ? 1.25 : 0.75
                    )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "quick_add.add_item", defaultValue: "Add \(contextualTitle(for: type).lowercased())"))
    }

    private func contextualTitle(
        for type: QuickAddContentType
    ) -> String {
        guard let contact = preselectedContact else {
            return type.title
        }

        switch type {
        case .reminder:
            return String(localized: "quick_add.reminder_for", defaultValue: "Reminder for \(contact.shortName)")
        case .note:
            return String(localized: "quick_add.note_about", defaultValue: "Note about \(contact.shortName)")
        case .importantDate:
            return String(localized: "quick_add.date_for", defaultValue: "Date for \(contact.shortName)")
        }
    }

    private func continueFlow() {
        if selectedContact != nil {
            showEditor = true
        } else {
            showPersonPicker = true
        }
    }

    private func finish() {
        contentType = nil
        selectedContact = nil
        isMenuExpanded = false
        onFlowPresentationChanged?(false)
    }
}
