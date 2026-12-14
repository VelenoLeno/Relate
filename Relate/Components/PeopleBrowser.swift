import SwiftUI
import UIKit

enum PeopleBrowserMode: Equatable {
    case browse
    case select
    case multiSelect
}

struct PeopleBrowser: View {
    @EnvironmentObject private var repository: ContactRepository

    let mode: PeopleBrowserMode
    var excludedContactIDs: Set<String> = []
    var selectedContactIDs: Set<String> = []
    let onSelect: (RelationshipContact) -> Void

    @State private var query = ""

    private var availableContacts: [RelationshipContact] {
        repository.contacts.filter { !excludedContactIDs.contains($0.id) }
    }

    private var favorites: [RelationshipContact] {
        availableContacts.filter { $0.metadata.isFavorite }
    }

    private var recentContacts: [RelationshipContact] {
        repository.recentContactIDs.compactMap { id in
            availableContacts.first { $0.id == id }
        }
    }

    private var uniqueRecentContacts: [RelationshipContact] {
        let favoriteIDs = Set(favorites.map(\.id))
        return recentContacts.filter { !favoriteIDs.contains($0.id) }
    }

    private var remainingContacts: [RelationshipContact] {
        let featuredIDs = Set(
            favorites.map(\.id) + uniqueRecentContacts.map(\.id)
        )
        return availableContacts.filter { !featuredIDs.contains($0.id) }
    }

    private var searchResults: [RelationshipContact] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !text.isEmpty else {
            return availableContacts
        }

        return availableContacts.filter { contact in
            contact.displayName.localizedCaseInsensitiveContains(text)
                || contact.nickname.localizedCaseInsensitiveContains(text)
        }
    }

    var body: some View {
        VStack(spacing: RelateTheme.Spacing.small) {
            searchField
                .padding(.horizontal, RelateTheme.Spacing.screen)

            Group {
                if repository.isLoading && repository.contacts.isEmpty {
                    ProgressView("people.loading")
                        .tint(RelateTheme.Colors.accent)
                } else if searchResults.isEmpty {
                    if normalizedQuery.isEmpty {
                        ContentUnavailableView(
                            "people.empty",
                            systemImage: RelateTheme.Symbols.contact,
                            description: Text("people.empty_message")
                        )
                    } else {
                        ContentUnavailableView.search(text: query)
                    }
                } else {
                    List {
                        if normalizedQuery.isEmpty {
                            if !favorites.isEmpty {
                                if mode != .browse {
                                    peopleSection(
                                        String(localized: "home.favorites"),
                                        systemImage: RelateTheme.Symbols.favoriteSelected,
                                        contacts: favorites
                                    )
                                }
                            }

                            if mode == .select && !uniqueRecentContacts.isEmpty {
                                peopleSection(
                                    String(localized: "people.recent"),
                                    systemImage: RelateTheme.Symbols.contact,
                                    contacts: uniqueRecentContacts
                                )
                            }

                            let contacts = mode == .browse
                                ? availableContacts
                                : remainingContacts

                            if !contacts.isEmpty {
                                peopleSection(
                                    mode == .browse ? nil : String(localized: "people.all_contacts"),
                                    systemImage: mode == .browse ? nil : RelateTheme.Symbols.people,
                                    contacts: contacts
                                )
                            }
                        } else {
                            peopleSection(
                                nil,
                                systemImage: nil,
                                contacts: searchResults
                            )
                        }
                    }
                    .listStyle(.plain)
                    .listSectionSpacing(RelateTheme.Metrics.listSectionSpacing)
                    .scrollContentBackground(.hidden)
                    .scrollDismissesKeyboard(.interactively)
                    .background(
                        mode == .browse
                            ? Color.clear
                            : RelateTheme.Colors.background
                    )
                    .scrollEdgeEffectHidden(true, for: .top)
                    .refreshable {
                        await repository.reload()
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .tint(RelateTheme.Colors.accent)
    }

    private var searchField: some View {
        NativeContactSearchField(text: $query)
            .frame(height: 48)
    }

    private var normalizedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @ViewBuilder
    private func peopleSection(
        _ title: String?,
        systemImage: String?,
        contacts: [RelationshipContact]
    ) -> some View {
        Section {
            ForEach(contacts) { contact in
                Button {
                    repository.markContactRecent(contact.id)
                    Haptics.play(mode == .browse ? .navigation : .selection)
                    onSelect(contact)
                } label: {
                    PeopleRow(
                        contact: contact,
                        isSelected:
                            mode == .multiSelect
                            && selectedContactIDs.contains(contact.id),
                        showsSelection: mode == .multiSelect
                    )
                }
                .buttonStyle(.plain)
                .listRowInsets(
                    EdgeInsets(
                        top: RelateTheme.Spacing.compact,
                        leading: RelateTheme.Spacing.screen,
                        bottom: RelateTheme.Spacing.compact,
                        trailing: RelateTheme.Spacing.screen
                    )
                )
                .listRowBackground(
                    mode == .browse
                        ? Color.clear
                        : RelateTheme.Colors.background
                )
                .listRowSeparatorTint(RelateTheme.Colors.divider)
                .alignmentGuide(.listRowSeparatorLeading) { dimensions in
                    dimensions[.leading] + 44 + RelateTheme.Spacing.regular
                }
            }
        } header: {
            if let title, let systemImage {
                RelateTechnicalLabel(
                    title: title,
                    systemImage: systemImage
                )
            }
        }
    }
}

private struct NativeContactSearchField: UIViewRepresentable {
    @Binding var text: String

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    func makeUIView(context: Context) -> UISearchTextField {
        let field = UISearchTextField()
        field.placeholder = String(localized: "people.search_placeholder")
        field.autocorrectionType = .no
        field.autocapitalizationType = .words
        field.returnKeyType = .search
        field.clearButtonMode = .whileEditing
        field.font = UIFont.preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.accessibilityLabel = String(localized: "people.search_placeholder")
        field.addTarget(
            context.coordinator,
            action: #selector(Coordinator.textChanged(_:)),
            for: .editingChanged
        )
        return field
    }

    func updateUIView(_ uiView: UISearchTextField, context: Context) {
        if uiView.text != text {
            uiView.text = text
        }
    }

    final class Coordinator: NSObject {
        @Binding private var text: String

        init(text: Binding<String>) {
            _text = text
        }

        @objc func textChanged(_ sender: UISearchTextField) {
            text = sender.text ?? ""
        }
    }
}

struct PersonPicker: View {
    @Environment(\.dismiss) private var dismiss

    let title: String
    var excludedContactIDs: Set<String> = []
    let onSelect: (RelationshipContact) -> Void

    var body: some View {
        NavigationStack {
            PeopleBrowser(
                mode: .select,
                excludedContactIDs: excludedContactIDs
            ) { contact in
                onSelect(contact)
                dismiss()
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .relateScreenChrome()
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
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct PeopleRow: View {
    let contact: RelationshipContact
    var isSelected = false
    var showsSelection = false

    var body: some View {
        HStack(spacing: RelateTheme.Spacing.regular) {
            ContactAvatar(contact: contact, size: 44)

            VStack(alignment: .leading, spacing: RelateTheme.Spacing.hairline) {
                Text(contact.displayName)
                    .font(RelateTheme.Typography.cardTitle)
                    .foregroundStyle(RelateTheme.Colors.textPrimary)
                    .lineLimit(1)

                if !contact.nickname.isEmpty,
                   contact.nickname != contact.displayName {
                    Text(contact.nickname)
                        .font(RelateTheme.Typography.metadata)
                        .foregroundStyle(RelateTheme.Colors.textSecondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            if showsSelection {
                Image(
                    systemName:
                        isSelected
                        ? RelateTheme.Symbols.selectionSelected
                        : RelateTheme.Symbols.selection
                )
                .font(RelateTheme.Iconography.status)
                .foregroundStyle(
                    isSelected
                    ? RelateTheme.Colors.accent
                    : RelateTheme.Colors.textSecondary
                )
                .accessibilityLabel(
                    isSelected ? String(localized: "people.selected") : String(localized: "people.not_selected")
                )
            } else if contact.metadata.isFavorite {
                Image(systemName: RelateTheme.Symbols.favoriteSelected)
                    .font(RelateTheme.Iconography.action)
                    .foregroundStyle(RelateTheme.Colors.highlight)
                    .accessibilityLabel("people.favorite")
            }
        }
        .contentShape(Rectangle())
        .frame(minHeight: 48)
    }
}
