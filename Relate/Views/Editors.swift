import SwiftUI

// MARK: - Reminder Editor

struct TodoEditorView: View {
    @EnvironmentObject private var repository: ContactRepository
    @Environment(\.dismiss) private var dismiss

    let contact: RelationshipContact
    private let existingTodo: ContactTodo?
    private let onSaved: ((ContactTodo) -> Void)?

    @State private var title: String
    @State private var wantsReminder: Bool
    @State private var reminderDate: Date
    @State private var showDeleteConfirmation = false
    @State private var isSaving = false

    init(
        contact: RelationshipContact,
        todo: ContactTodo? = nil,
        initialTitle: String = "",
        onSaved: ((ContactTodo) -> Void)? = nil
    ) {
        self.contact = contact
        existingTodo = todo
        self.onSaved = onSaved

        let defaultDate = Calendar.current.date(
            byAdding: .day,
            value: 1,
            to: .now
        ) ?? .now

        _title = State(initialValue: todo?.title ?? initialTitle)
        _wantsReminder = State(initialValue: todo == nil || todo?.reminderDate != nil)
        _reminderDate = State(initialValue: todo?.reminderDate ?? defaultDate)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    EditorPersonContext(contact: contact)
                        .listRowInsets(EditorLayout.rowInsets)
                }
                .listRowBackground(Color.clear)

                Section {
                    EditorTitleField(
                        label: "reminders.editor.field_label",
                        placeholder: "reminders.editor.placeholder",
                        text: $title
                    )
                    .listRowInsets(EditorLayout.rowInsets)
                }
                .listRowBackground(RelateTheme.Colors.surface)

                Section {
                    Toggle("reminders.editor.notify", isOn: $wantsReminder)
                        .listRowInsets(EditorLayout.rowInsets)
                        .onChange(of: wantsReminder) { _, _ in
                            Haptics.play(.selection)
                        }

                    if wantsReminder {
                        EditorDatePickerRow(
                            title: String(localized: "reminders.editor.when"),
                            selection: $reminderDate,
                            includesTime: true
                        )
                        .listRowInsets(EditorLayout.rowInsets)
                    }
                }
                .listRowBackground(RelateTheme.Colors.surface)

                if existingTodo != nil {
                    Section {
                        Button("reminders.editor.delete", role: .destructive) {
                            Haptics.play(.warning)
                            showDeleteConfirmation = true
                        }
                        .foregroundStyle(RelateTheme.Colors.highlight)
                        .listRowInsets(EditorLayout.rowInsets)
                    }
                    .listRowBackground(RelateTheme.Colors.surface)
                }
            }
            .compactEditorAppearance()
            .relateListAppearance()
            .navigationTitle(
                "reminders.editor.title"
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    RelateToolbarActionButton(
                        kind: .dismiss,
                        accessibilityLabel: String(localized: "common.cancel")
                    ) {
                        Haptics.play(.dismiss)
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    RelateToolbarActionButton(
                        kind: .confirm,
                        accessibilityLabel: existingTodo == nil ? String(localized: "common.add") : String(localized: "common.save")
                    ) {
                        Haptics.play(.confirm)
                        save()
                    }
                    .disabled(normalizedTitle.isEmpty || isSaving)
                }
            }
            .alert(
                "reminders.editor.delete_confirmation",
                isPresented: $showDeleteConfirmation
            ) {
                Button("common.cancel", role: .cancel) {
                    Haptics.play(.dismiss)
                }

                Button("common.delete", role: .destructive) {
                    deleteTodo()
                }
            }
            .relateScreenChrome()
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(RelateTheme.Colors.background)
        .protectsPresentationWhileKeyboardIsVisible()
    }

    private var normalizedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func save() {
        isSaving = true
        var todo = existingTodo ?? ContactTodo()
        todo.title = normalizedTitle
        todo.reminderDate = wantsReminder ? reminderDate : nil

        Task {
            let didSave: Bool

            if existingTodo == nil {
                didSave = await repository.addTodo(todo, to: contact.id)
            } else {
                didSave = await repository.updateTodo(todo, for: contact.id)
            }

            isSaving = false

            if didSave {
                onSaved?(todo)
                dismiss()
            } else {
                Haptics.play(.error)
            }
        }
    }

    private func deleteTodo() {
        guard let existingTodo else {
            return
        }

        Haptics.play(.destructive)

        Task {
            if await repository.deleteTodo(existingTodo.id, for: contact.id) {
                dismiss()
            } else {
                Haptics.play(.error)
            }
        }
    }
}

// MARK: - Important Date Editor

struct ImportantDateEditorView: View {
    @EnvironmentObject private var repository: ContactRepository
    @Environment(\.dismiss) private var dismiss

    let contact: RelationshipContact
    private let existingDate: ImportantDate?

    @State private var title: String
    @State private var month: Int
    @State private var day: Int
    @State private var repeatFrequency: ImportantDateRepeatFrequency
    @State private var showDeleteConfirmation = false
    @State private var isSaving = false

    init(
        contact: RelationshipContact,
        importantDate: ImportantDate? = nil
    ) {
        self.contact = contact
        existingDate = importantDate

        let today = Calendar.current.dateComponents([.month, .day], from: .now)
        _month = State(initialValue: importantDate?.month ?? today.month ?? 1)
        _day = State(initialValue: importantDate?.day ?? today.day ?? 1)

        _title = State(initialValue: importantDate?.title ?? "")
        _repeatFrequency = State(
            initialValue: importantDate?.effectiveRepeatFrequency ?? .yearly
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    EditorPersonContext(contact: contact)
                        .listRowInsets(EditorLayout.rowInsets)
                }
                .listRowBackground(Color.clear)

                Section {
                    EditorTitleField(
                        label: "important_dates.editor.field_label",
                        placeholder: "important_dates.editor.placeholder",
                        text: $title
                    )
                    .listRowInsets(EditorLayout.rowInsets)

                    EditorMonthDayPickerRow(month: $month, day: $day)
                    .listRowInsets(EditorLayout.rowInsets)

                    Picker("important_dates.repeat", selection: $repeatFrequency) {
                        ForEach(ImportantDateRepeatFrequency.allCases) { frequency in
                            Text(frequency.title)
                                .tag(frequency)
                        }
                    }
                    .listRowInsets(EditorLayout.rowInsets)
                    .onChange(of: repeatFrequency) { _, _ in
                        Haptics.play(.selection)
                    }
                }
                .listRowBackground(RelateTheme.Colors.surface)

                if existingDate != nil {
                    Section {
                        Button("important_dates.editor.delete", role: .destructive) {
                            Haptics.play(.warning)
                            showDeleteConfirmation = true
                        }
                        .foregroundStyle(RelateTheme.Colors.highlight)
                        .listRowInsets(EditorLayout.rowInsets)
                    }
                    .listRowBackground(RelateTheme.Colors.surface)
                }
            }
            .compactEditorAppearance()
            .relateListAppearance()
            .navigationTitle("important_dates.editor.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    RelateToolbarActionButton(
                        kind: .dismiss,
                        accessibilityLabel: String(localized: "common.cancel")
                    ) {
                        Haptics.play(.dismiss)
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    RelateToolbarActionButton(
                        kind: .confirm,
                        accessibilityLabel: existingDate == nil ? String(localized: "common.add") : String(localized: "common.save")
                    ) {
                        Haptics.play(.confirm)
                        save()
                    }
                    .disabled(normalizedTitle.isEmpty || isSaving)
                }
            }
            .alert("important_dates.editor.delete_confirmation", isPresented: $showDeleteConfirmation) {
                Button("common.cancel", role: .cancel) {
                    Haptics.play(.dismiss)
                }

                Button("common.delete", role: .destructive) {
                    deleteDate()
                }
            }
            .relateScreenChrome()
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(RelateTheme.Colors.background)
        .protectsPresentationWhileKeyboardIsVisible()
    }

    private var normalizedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func save() {
        isSaving = true
        var item = existingDate ?? ImportantDate()
        item.title = normalizedTitle
        item.month = month
        item.day = day
        item.repeatFrequency = repeatFrequency
        item.repeatsYearly = repeatFrequency == .yearly
        if repeatFrequency == .none {
            if let existingDate,
               existingDate.effectiveRepeatFrequency == .none,
               existingDate.month == month, existingDate.day == day,
               let year = existingDate.year {
                item.year = year
            } else {
                // With no year wheel, a one-off date refers to the next occurrence.
                var nextAnnualDate = item
                nextAnnualDate.repeatFrequency = .yearly
                item.year = nextAnnualDate.nextOccurrence().map {
                    Calendar.current.component(.year, from: $0)
                }
            }
        } else {
            item.year = nil
        }

        Task {
            let didSave: Bool

            if existingDate == nil {
                didSave = await repository.addImportantDate(item, to: contact.id)
            } else {
                didSave = await repository.updateImportantDate(item, for: contact.id)
            }

            isSaving = false

            if didSave {
                dismiss()
            } else {
                Haptics.play(.error)
            }
        }
    }

    private func deleteDate() {
        guard let existingDate else {
            return
        }

        Haptics.play(.destructive)

        Task {
            if await repository.deleteImportantDate(existingDate.id, for: contact.id) {
                dismiss()
            } else {
                Haptics.play(.error)
            }
        }
    }
}

// MARK: - Contact Note Editor

struct ContactNoteEditorView: View {
    @EnvironmentObject private var repository: ContactRepository
    @Environment(\.dismiss) private var dismiss

    let contact: RelationshipContact
    private let existingNote: ContactNote?

    @State private var text: String
    @State private var showDeleteConfirmation = false
    @State private var isSaving = false
    @FocusState private var isTextFocused: Bool

    init(
        contact: RelationshipContact,
        note: ContactNote? = nil
    ) {
        self.contact = contact
        existingNote = note
        _text = State(initialValue: note?.text ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    EditorPersonContext(contact: contact)
                        .listRowInsets(EditorLayout.rowInsets)
                }
                .listRowBackground(Color.clear)

                Section {
                    EditorInputContainer(
                        label: "notes.editor.field_label",
                        isFocused: isTextFocused
                    ) {
                        ZStack(alignment: .topLeading) {
                            if text.isEmpty {
                                Text("notes.editor.placeholder")
                                    .foregroundStyle(RelateTheme.Colors.textSecondary)
                                    .padding(.top, 8)
                                    .padding(.leading, 5)
                                    .allowsHitTesting(false)
                                    .accessibilityHidden(true)
                            }

                            TextEditor(text: $text)
                                .scrollContentBackground(.hidden)
                                .background(.clear)
                                .frame(minHeight: 96, maxHeight: 120)
                                .focused($isTextFocused)
                                .accessibilityLabel(String(localized: "notes.editor.accessibility_label", defaultValue: "Note for \(contact.shortName)"))
                        }
                    }
                    .listRowInsets(EditorLayout.rowInsets)
                }
                .listRowBackground(RelateTheme.Colors.surface)

                if existingNote != nil {
                    Section {
                        Button("notes.editor.delete", role: .destructive) {
                            Haptics.play(.warning)
                            showDeleteConfirmation = true
                        }
                        .foregroundStyle(RelateTheme.Colors.highlight)
                        .listRowInsets(EditorLayout.rowInsets)
                    }
                    .listRowBackground(RelateTheme.Colors.surface)
                }
            }
            .compactEditorAppearance()
            .relateListAppearance()
            .navigationTitle("notes.editor.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    RelateToolbarActionButton(
                        kind: .dismiss,
                        accessibilityLabel: String(localized: "common.cancel")
                    ) {
                        Haptics.play(.dismiss)
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    RelateToolbarActionButton(
                        kind: .confirm,
                        accessibilityLabel: String(localized: "common.save")
                    ) {
                        Haptics.play(.confirm)
                        save()
                    }
                    .disabled(normalizedText.isEmpty || isSaving)
                }
            }
            .alert("notes.editor.delete_confirmation", isPresented: $showDeleteConfirmation) {
                Button("common.cancel", role: .cancel) {
                    Haptics.play(.dismiss)
                }

                Button("common.delete", role: .destructive) {
                    deleteNote()
                }
            }
            .relateScreenChrome()
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(RelateTheme.Colors.background)
        .protectsPresentationWhileKeyboardIsVisible()
    }

    private var normalizedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func save() {
        isSaving = true
        var note = existingNote ?? ContactNote()
        note.text = normalizedText
        note.updatedAt = .now

        Task {
            let didSave: Bool

            if existingNote == nil {
                didSave = await repository.addNote(note, to: contact.id)
            } else {
                didSave = await repository.updateNote(note, for: contact.id)
            }

            isSaving = false

            if didSave {
                dismiss()
            } else {
                Haptics.play(.error)
            }
        }
    }

    private func deleteNote() {
        guard let existingNote else {
            return
        }

        Haptics.play(.destructive)

        Task {
            if await repository.deleteNote(existingNote.id, for: contact.id) {
                dismiss()
            } else {
                Haptics.play(.error)
            }
        }
    }
}

private struct EditorTitleField: View {
    let label: LocalizedStringKey
    let placeholder: LocalizedStringKey
    @Binding var text: String
    @FocusState private var isFocused: Bool

    var body: some View {
        EditorInputContainer(label: label, isFocused: isFocused) {
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .frame(minHeight: 28)
                .focused($isFocused)
                .accessibilityLabel(Text(label))
        }
    }
}

private struct EditorInputContainer<Content: View>: View {
    let label: LocalizedStringKey
    let isFocused: Bool
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: RelateTheme.Spacing.small) {
            Text(label)
                .font(RelateTheme.Typography.metadataStrong)
                .foregroundStyle(RelateTheme.Colors.textSecondary)
                .accessibilityHidden(true)

            content
                .font(RelateTheme.Typography.body)
                .foregroundStyle(RelateTheme.Colors.textPrimary)
                .padding(.horizontal, RelateTheme.Spacing.regular)
                .padding(.vertical, RelateTheme.Spacing.small)
                .background(
                    RelateTheme.Colors.surfaceSecondary,
                    in: RoundedRectangle(cornerRadius: RelateTheme.Radius.small)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: RelateTheme.Radius.small)
                        .strokeBorder(
                            isFocused ? RelateTheme.Colors.textSecondary : RelateTheme.Colors.divider,
                            lineWidth: isFocused ? 1.5 : 1
                        )
                        .allowsHitTesting(false)
                }
        }
    }
}

private struct EditorDatePickerRow: View {
    let title: String
    @Binding var selection: Date
    let includesTime: Bool

    @State private var isPickerPresented = false

    var body: some View {
        Button {
            KeyboardDismissal.dismiss()
            Haptics.play(.selection)
            isPickerPresented = true
        } label: {
            HStack(spacing: RelateTheme.Spacing.regular) {
                Text(title)
                    .foregroundStyle(RelateTheme.Colors.textPrimary)

                Spacer()

                valueLabel

                Image(systemName: RelateTheme.Symbols.disclosure)
                    .font(RelateTheme.Iconography.disclosure)
                    .foregroundStyle(RelateTheme.Colors.textTertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $isPickerPresented) {
            EditorWheelPickerSheet(title: title) {
                DatePicker(
                    title,
                    selection: $selection,
                    displayedComponents: includesTime ? [.date, .hourAndMinute] : [.date]
                )
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity)
                .onChange(of: selection) { _, _ in
                    Haptics.play(.selection)
                }
            }
        }
        .accessibilityValue(accessibilityValue)
    }

    @ViewBuilder
    private var valueLabel: some View {
        if includesTime {
            Text(
                selection,
                format: .dateTime
                    .day()
                    .month(.abbreviated)
                    .hour()
                    .minute()
            )
            .font(RelateTheme.Typography.metadataStrong)
            .foregroundStyle(RelateTheme.Colors.highlight)
        } else {
            Text(
                selection,
                format: .dateTime.day().month(.abbreviated).year()
            )
            .font(RelateTheme.Typography.metadataStrong)
            .foregroundStyle(RelateTheme.Colors.highlight)
        }
    }

    private var accessibilityValue: String {
        if includesTime {
            return selection.formatted(
                .dateTime.day().month(.wide).year().hour().minute()
            )
        }

        return selection.formatted(
            .dateTime.day().month(.wide).year()
        )
    }
}

private struct EditorMonthDayPickerRow: View {
    @Binding var month: Int
    @Binding var day: Int
    @State private var isPickerPresented = false

    private var monthNames: [String] { Calendar.current.monthSymbols }

    private var numberOfDays: Int {
        // A leap-year reference keeps February 29 available without displaying a year.
        let calendar = Calendar(identifier: .gregorian)
        let reference = calendar.date(from: DateComponents(year: 2000, month: month, day: 1))!
        return calendar.range(of: .day, in: .month, for: reference)!.count
    }

    private var selectedDateLabel: String {
        let calendar = Calendar(identifier: .gregorian)
        let date = calendar.date(from: DateComponents(year: 2000, month: month, day: day))!
        return date.formatted(Date.FormatStyle(calendar: calendar).day().month(.wide))
    }

    var body: some View {
        Button {
            KeyboardDismissal.dismiss()
            Haptics.play(.selection)
            isPickerPresented = true
        } label: {
            HStack(spacing: RelateTheme.Spacing.regular) {
                Text("dates.date")
                    .foregroundStyle(RelateTheme.Colors.textPrimary)
                Spacer()
                Text(selectedDateLabel)
                    .font(RelateTheme.Typography.metadataStrong)
                    .foregroundStyle(RelateTheme.Colors.highlight)
                Image(systemName: RelateTheme.Symbols.disclosure)
                    .font(RelateTheme.Iconography.disclosure)
                    .foregroundStyle(RelateTheme.Colors.textTertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(selectedDateLabel)
        .sheet(isPresented: $isPickerPresented) {
            EditorWheelPickerSheet(title: String(localized: "important_dates.editor.title")) {
                HStack(spacing: 0) {
                    Picker("dates.day", selection: $day) {
                        ForEach(1...numberOfDays, id: \.self) { value in
                            Text(value, format: .number.grouping(.never))
                                .font(.system(size: 22))
                                .tag(value)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("dates.day")

                    Picker("dates.month", selection: $month) {
                        ForEach(1...12, id: \.self) { value in
                            Text(monthNames[value - 1].capitalized)
                                .font(.system(size: 22))
                                .tag(value)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("dates.month")
                }
                .labelsHidden()
                .onChange(of: month) { _, _ in
                    day = min(day, numberOfDays)
                    Haptics.play(.selection)
                }
                .onChange(of: day) { _, _ in
                    Haptics.play(.selection)
                }
            }
        }
    }
}

private struct EditorWheelPickerSheet<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, RelateTheme.Spacing.small)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        RelateToolbarActionButton(kind: .confirm, accessibilityLabel: String(localized: "common.done")) {
                            Haptics.play(.confirm)
                            dismiss()
                        }
                    }
                }
                .relateScreenChrome()
        }
        .presentationDetents([.height(320)])
        .presentationDragIndicator(.visible)
        .presentationBackground(RelateTheme.Colors.background)
    }
}

private struct EditorPersonContext: View {
    let contact: RelationshipContact

    var body: some View {
        HStack(spacing: RelateTheme.Spacing.small) {
            ContactAvatar(contact: contact, size: 32)

            VStack(alignment: .leading, spacing: RelateTheme.Spacing.hairline) {
                Text(contact.displayName)
                    .font(RelateTheme.Typography.bodyStrong)
                    .foregroundStyle(RelateTheme.Colors.textPrimary)
            }

            Spacer()
        }
        .accessibilityElement(children: .combine)
    }
}

private enum EditorLayout {
    static let rowInsets = EdgeInsets(
        top: RelateTheme.Spacing.xSmall,
        leading: RelateTheme.Spacing.regular,
        bottom: RelateTheme.Spacing.xSmall,
        trailing: RelateTheme.Spacing.regular
    )

}

private extension View {
    func compactEditorAppearance() -> some View {
        self
            .listSectionSpacing(RelateTheme.Spacing.small)
            .contentMargins(.top, RelateTheme.Spacing.small, for: .scrollContent)
            .environment(\.defaultMinListRowHeight, 44)
    }
}
