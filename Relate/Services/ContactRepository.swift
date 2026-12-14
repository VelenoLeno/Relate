import Contacts
import Foundation

// MARK: - Background Contacts Snapshots

private struct ContactFetchSnapshot: Sendable {
    let id: String
    let givenName: String
    let familyName: String
    let nickname: String
    let birthday: DateComponents?
}

// MARK: - Contact Repository

@MainActor
final class ContactRepository: ObservableObject {

    @Published private(set) var contacts: [RelationshipContact] = []
    @Published private(set) var authorizationStatus =
        CNContactStore.authorizationStatus(for: .contacts)

    @Published private(set) var isLoading = false
    @Published private(set) var recentContactIDs: [String] = []

    @Published var errorMessage: String?

    private let store = CNContactStore()
    private let relationshipStore = RelationshipStore.shared

    private var contactIndexByID: [String: Int] = [:]
    private var thumbnailLoadedIDs: Set<String> = []
    private var reloadGeneration = UUID()

    private var observer: NSObjectProtocol?
    private let recentContactsKey = "relate.recentContactIDs"

    init() {
        recentContactIDs =
            UserDefaults.standard.stringArray(forKey: recentContactsKey)
            ?? []

        observer = NotificationCenter.default.addObserver(
            forName: .CNContactStoreDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                await self?.reload()
            }
        }
    }

    deinit {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    // MARK: - Preparation

    func prepare() async {
        authorizationStatus =
            CNContactStore.authorizationStatus(for: .contacts)

        if authorizationStatus == .authorized ||
            authorizationStatus == .limited {
            await reload()
        }
    }

    func requestAccess() async {
        do {
            _ = try await store.requestAccess(for: .contacts)

            authorizationStatus =
                CNContactStore.authorizationStatus(for: .contacts)

            if authorizationStatus == .authorized ||
                authorizationStatus == .limited {
                await reload()
            }

        } catch {
            errorMessage =
                String(localized: "people.open_error", defaultValue: "We couldn’t open your contacts. \(error.localizedDescription)")
        }
    }

    // MARK: - Reload

    func reload() async {
        guard !isLoading else {
            return
        }

        isLoading = true

        let generation = UUID()
        reloadGeneration = generation
        thumbnailLoadedIDs.removeAll()

        do {
            async let fetchedContactsTask =
                Self.fetchBasicContactsInBackground()

            let metadataByContactID =
                await relationshipStore.allMetadata()

            let fetchedContacts =
                try await fetchedContactsTask

            guard reloadGeneration == generation else {
                isLoading = false
                return
            }

            contacts = fetchedContacts.map { value in
                RelationshipContact(
                    id: value.id,
                    givenName: value.givenName,
                    familyName: value.familyName,
                    nickname: value.nickname,
                    thumbnail: nil,
                    birthday: value.birthday,
                    metadata:
                        metadataByContactID[value.id]
                        ?? RelationshipMetadata()
                )
            }

            rebuildContactIndex()

            errorMessage = nil
            isLoading = false

            NotificationScheduler.shared
                .scheduleSynchronization(
                    with: contacts
                )

        } catch {
            isLoading = false

            errorMessage =
                String(localized: "people.read_error", defaultValue: "We couldn’t access your contacts. \(error.localizedDescription)") 
        }
    }

    // MARK: - Fast Access

    func contact(
        withID id: String
    ) -> RelationshipContact? {
        guard let index =
            contactIndexByID[id],
            contacts.indices.contains(index)
        else {
            return nil
        }

        return contacts[index]
    }

    private func rebuildContactIndex() {
        contactIndexByID =
            Dictionary(
                uniqueKeysWithValues:
                    contacts.indices.map {
                        (
                            contacts[$0].id,
                            $0
                        )
                    }
            )
    }

    // MARK: - Search

    func searchContacts(
        matching query: String
    ) async -> [RelationshipContact] {
        let text =
            query.trimmingCharacters(
                in: .whitespacesAndNewlines
            )

        guard !text.isEmpty else {
            return []
        }

        do {
            let fetched =
                try await Self.searchContactsInBackground(
                    matching: text
                )

            return fetched
                .map { value in
                    let existing =
                        contact(withID: value.id)

                    return RelationshipContact(
                        id: value.id,
                        givenName: value.givenName,
                        familyName: value.familyName,
                        nickname: value.nickname,
                        thumbnail:
                            existing?.thumbnail,
                        birthday:
                            value.birthday,
                        metadata:
                            existing?.metadata
                            ?? RelationshipMetadata()
                    )
                }
                .sorted {
                    $0.displayName
                        .localizedCaseInsensitiveCompare(
                            $1.displayName
                        )
                        == .orderedAscending
                }

        } catch {
            return []
        }
    }

    // MARK: - Thumbnails

    func thumbnailData(
        for contactID: String
    ) async -> Data? {
        if let index =
            contactIndexByID[contactID],
           contacts.indices.contains(index),
           let data =
            contacts[index].thumbnail {

            return data
        }

        guard !thumbnailLoadedIDs.contains(
            contactID
        ) else {
            return nil
        }

        thumbnailLoadedIDs.insert(
            contactID
        )

        guard let data =
            try? await Self.fetchThumbnailInBackground(
                for: contactID
            )
        else {
            return nil
        }

        if let index =
            contactIndexByID[contactID],
           contacts.indices.contains(index) {

            contacts[index].thumbnail =
                data
        }

        return data
    }

    // MARK: - Background Contacts Fetch

    private nonisolated static func fetchBasicContactsInBackground()
        async throws -> [ContactFetchSnapshot] {

        try await Task.detached(
            priority: .userInitiated
        ) {
            let store =
                CNContactStore()

            let keys: [CNKeyDescriptor] = [
                CNContactIdentifierKey
                    as CNKeyDescriptor,
                CNContactGivenNameKey
                    as CNKeyDescriptor,
                CNContactFamilyNameKey
                    as CNKeyDescriptor,
                CNContactNicknameKey
                    as CNKeyDescriptor,
                CNContactBirthdayKey
                    as CNKeyDescriptor
            ]

            let request =
                CNContactFetchRequest(
                    keysToFetch: keys
                )

            request.sortOrder =
                .userDefault

            var result:
                [ContactFetchSnapshot] = []

            try store.enumerateContacts(
                with: request
            ) { contact, _ in

                result.append(
                    ContactFetchSnapshot(
                        id:
                            contact.identifier,
                        givenName:
                            contact.givenName,
                        familyName:
                            contact.familyName,
                        nickname:
                            contact.nickname,
                        birthday:
                            contact.birthday
                    )
                )
            }

            return result
        }
        .value
    }

    private nonisolated static func searchContactsInBackground(
        matching text: String
    ) async throws -> [ContactFetchSnapshot] {

        try await Task.detached(
            priority: .userInitiated
        ) {
            let store =
                CNContactStore()

            let keys: [CNKeyDescriptor] = [
                CNContactIdentifierKey
                    as CNKeyDescriptor,
                CNContactGivenNameKey
                    as CNKeyDescriptor,
                CNContactFamilyNameKey
                    as CNKeyDescriptor,
                CNContactNicknameKey
                    as CNKeyDescriptor,
                CNContactBirthdayKey
                    as CNKeyDescriptor
            ]

            let predicate =
                CNContact.predicateForContacts(
                    matchingName: text
                )

            let values =
                try store.unifiedContacts(
                    matching: predicate,
                    keysToFetch: keys
                )

            return values.map { contact in
                ContactFetchSnapshot(
                    id:
                        contact.identifier,
                    givenName:
                        contact.givenName,
                    familyName:
                        contact.familyName,
                    nickname:
                        contact.nickname,
                    birthday:
                        contact.birthday
                )
            }
        }
        .value
    }

    nonisolated static func fetchThumbnailInBackground(
        for contactID: String
    ) async throws -> Data? {

        try await Task.detached(
            priority: .utility
        ) {
            let store =
                CNContactStore()

            let contact =
                try store.unifiedContact(
                    withIdentifier:
                        contactID,
                    keysToFetch: [
                        CNContactThumbnailImageDataKey
                            as CNKeyDescriptor
                    ]
                )

            return contact.thumbnailImageData
        }
        .value
    }
    // MARK: - Metadata

    func saveMetadata(
        _ metadata: RelationshipMetadata,
        for contactID: String,
        haptic: Bool = true
    ) async -> Bool {

        guard contactIndexByID[contactID] != nil else {
            return false
        }

        let updated =
            await relationshipStore.saveMetadata(
                metadata,
                for: contactID
            )

        if let index =
            contactIndexByID[contactID],
           contacts.indices.contains(index) {

            contacts[index].metadata =
                updated
        }

        NotificationScheduler.shared
            .scheduleSynchronization(
                with: contacts
            )

        if haptic {
            Haptics.play(.success)
        }

        return true
    }

    // MARK: - Todos

    func addTodo(
        _ todo: ContactTodo,
        to id: String
    ) async -> Bool {

        guard contactIndexByID[id] != nil else {
            return false
        }

        let success =
            await relationshipStore.addTodo(
                todo,
                to: id
            )

        if success {
            markContactRecent(id)
            await finishMetadataChange(
                for: Set([id]),
                haptic: true
            )
        }

        return success
    }

    func updateTodo(
        _ todo: ContactTodo,
        for contactID: String
    ) async -> Bool {
        let success = await relationshipStore.updateTodo(
            todo,
            for: contactID
        )

        if success {
            markContactRecent(contactID)
            await finishMetadataChange(
                for: Set([contactID]),
                haptic: true
            )
        }

        return success
    }

    func toggleTodo(
        _ todoID: UUID,
        for contactID: String
    ) async -> Bool {

        let success =
            await relationshipStore.toggleTodo(
                todoID,
                for: contactID
            )

        if success {
            await finishMetadataChange(
                for: Set([contactID]),
                haptic: false
            )
        }

        return success
    }

    func deleteTodo(
        _ todoID: UUID,
        for contactID: String
    ) async -> Bool {
        let success = await relationshipStore.deleteTodo(
            todoID,
            for: contactID
        )

        if success {
            await finishMetadataChange(
                for: Set([contactID]),
                haptic: false
            )
        }

        return success
    }

    // MARK: - Important Dates

    func addImportantDate(
        _ item: ImportantDate,
        to id: String
    ) async -> Bool {

        guard contactIndexByID[id] != nil else {
            return false
        }

        let success =
            await relationshipStore.addImportantDate(
                item,
                to: id
            )

        if success {
            markContactRecent(id)
            await finishMetadataChange(
                for: Set([id]),
                haptic: true
            )
        }

        return success
    }

    func updateImportantDate(
        _ item: ImportantDate,
        for contactID: String
    ) async -> Bool {
        let success = await relationshipStore.updateImportantDate(
            item,
            for: contactID
        )

        if success {
            markContactRecent(contactID)
            await finishMetadataChange(
                for: Set([contactID]),
                haptic: true
            )
        }

        return success
    }

    func deleteImportantDate(
        _ itemID: UUID,
        for contactID: String
    ) async -> Bool {
        let success = await relationshipStore.deleteImportantDate(
            itemID,
            for: contactID
        )

        if success {
            markContactRecent(contactID)
            await finishMetadataChange(
                for: Set([contactID]),
                haptic: false
            )
        }

        return success
    }

    // MARK: - Emotional Tank

    func setEmotionalTankLevel(
        _ level: Double?,
        for contactID: String
    ) async -> Bool {
        guard contactIndexByID[contactID] != nil,
              let updated = await relationshipStore.setEmotionalTankLevel(
                level,
                for: contactID
              ) else {
            errorMessage = String(localized: "emotional_tank.save_error")
            return false
        }

        if let index = contactIndexByID[contactID], contacts.indices.contains(index) {
            contacts[index].metadata = updated
        }

        return true
    }

    // MARK: - Love Languages

    func setLoveLanguageImpact(
        _ impact: LoveLanguageImpact,
        for language: LoveLanguage,
        contactID: String
    ) async -> Bool {
        guard contactIndexByID[contactID] != nil,
              let updated = await relationshipStore.setLoveLanguageImpact(
                impact,
                for: language,
                contactID: contactID
              ) else {
            errorMessage = String(localized: "love_languages.save_error")
            return false
        }

        if let index = contactIndexByID[contactID], contacts.indices.contains(index) {
            contacts[index].metadata = updated
        }
        return true
    }

    // MARK: - Favorites

    func setFavorite(
        _ isFavorite: Bool,
        for contactID: String
    ) async -> Bool {
        guard contactIndexByID[contactID] != nil else {
            return false
        }

        let success = await relationshipStore.setFavorite(
            isFavorite,
            for: contactID
        )

        if success {
            await finishMetadataChange(
                for: Set([contactID]),
                haptic: false
            )
        }

        return success
    }

    // MARK: - Notes

    func addNote(
        _ note: ContactNote,
        to contactID: String
    ) async -> Bool {
        guard contactIndexByID[contactID] != nil else {
            return false
        }

        let success = await relationshipStore.addNote(note, to: contactID)

        if success {
            markContactRecent(contactID)
            await finishMetadataChange(
                for: Set([contactID]),
                haptic: true
            )
        }

        return success
    }

    func updateNote(
        _ note: ContactNote,
        for contactID: String
    ) async -> Bool {
        let success = await relationshipStore.updateNote(note, for: contactID)

        if success {
            markContactRecent(contactID)
            await finishMetadataChange(
                for: Set([contactID]),
                haptic: true
            )
        }

        return success
    }

    func deleteNote(
        _ noteID: UUID,
        for contactID: String
    ) async -> Bool {
        let success = await relationshipStore.deleteNote(noteID, for: contactID)

        if success {
            await finishMetadataChange(
                for: Set([contactID]),
                haptic: false
            )
        }

        return success
    }

    // MARK: - Recent Contacts

    func markContactRecent(_ contactID: String) {
        let updatedIDs = Array(([contactID] + recentContactIDs.filter { $0 != contactID }).prefix(8))
        guard updatedIDs != recentContactIDs else { return }

        recentContactIDs = updatedIDs
        UserDefaults.standard.set(updatedIDs, forKey: recentContactsKey)
    }

    func deleteAllContactData() async -> Int {
        let count =
            await relationshipStore.deleteAllContactData()

        await finishMetadataChange(
            for: Set(contacts.map(\.id)),
            haptic: false
        )

        recentContactIDs.removeAll()
        UserDefaults.standard.removeObject(forKey: recentContactsKey)

        return count
    }

    // MARK: - Metadata UI Synchronization

    private func finishMetadataChange(
        for contactIDs: Set<String>,
        haptic: Bool
    ) async {

        let snapshot =
            await relationshipStore.allMetadata()

        var updatedContacts =
            contacts

        for contactID in contactIDs {
            guard
                let index =
                    contactIndexByID[contactID],
                updatedContacts.indices.contains(
                    index
                )
            else {
                continue
            }

            updatedContacts[index].metadata =
                snapshot[contactID]
                ?? RelationshipMetadata()
        }

        contacts =
            updatedContacts

        rebuildContactIndex()

        NotificationScheduler.shared
            .scheduleSynchronization(
                with: contacts
            )

        if haptic {
            Haptics.play(.success)
        }
    }

    // MARK: - Demo Contacts

    func createDemoContacts() async {
        let demos = [
            ("Giulia", "Bianchi"),
            ("Luca", "Romano"),
            ("Marta", "Ferrari"),
            ("Andrea", "Costa")
        ]

        do {
            let request = CNSaveRequest()

            for (index, demo) in demos.enumerated() {
                let contact =
                    CNMutableContact()

                contact.givenName =
                    demo.0

                contact.familyName =
                    demo.1

                if index == 1 {
                    contact.birthday =
                        DateComponents(
                            calendar: .current,
                            month: 8,
                            day: 24
                        )
                }

                request.add(
                    contact,
                    toContainerWithIdentifier: nil
                )
            }

            try store.execute(request)

            await reload()

            for (index, demo) in demos.enumerated() {

                guard let contact =
                    contacts.first(
                        where: {
                            $0.givenName == demo.0 &&
                            $0.familyName == demo.1
                        }
                    )
                else {
                    continue
                }

                var data =
                    RelationshipMetadata()

                if index == 0 {
                    data.todos = [
                        ContactTodo(
                            title: String(localized: "demo.reminder.send_photos"),
                            reminderDate:
                                Calendar.current.date(
                                    byAdding: .day,
                                    value: 2,
                                    to: .now
                                )
                        )
                    ]
                }

                _ = await saveMetadata(
                    data,
                    for: contact.id,
                    haptic: false
                )
            }

            Haptics.play(.success)

        } catch {
            errorMessage =
                error.localizedDescription
        }
    }
}
