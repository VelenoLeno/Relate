//
//  RelationshipStore.swift
//  Relate
//
//  Created by Simone Di Lisio on 20/08/2026.
//

import Foundation

actor RelationshipStore {
    static let shared = RelationshipStore()

    private var metadataByContactID: [String: RelationshipMetadata] = [:]
    private let storageKey = "relationshipMetadataByContactID"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: storageKey) {
            metadataByContactID =
                (try? JSONDecoder().decode(
                    [String: RelationshipMetadata].self,
                    from: data
                )) ?? [:]
        }
    }

    // MARK: - Read

    func metadata(for contactID: String) -> RelationshipMetadata {
        metadataByContactID[contactID] ?? RelationshipMetadata()
    }

    func allMetadata() -> [String: RelationshipMetadata] {
        metadataByContactID
    }

    // MARK: - Generic Save

    @discardableResult
    func saveMetadata(
        _ metadata: RelationshipMetadata,
        for contactID: String
    ) -> RelationshipMetadata {
        var updated = metadata

        updated.updatedAt = .now
        updated.version = 6

        metadataByContactID[contactID] = updated

        _ = persist(metadataByContactID)

        return updated
    }

    // MARK: - Emotional Tank

    @discardableResult
    func setEmotionalTankLevel(
        _ level: Double?,
        for contactID: String
    ) -> RelationshipMetadata? {
        if let level, !level.isFinite || !(0...1).contains(level) {
            return nil
        }

        var updated = metadataByContactID[contactID] ?? RelationshipMetadata()
        guard updated.emotionalTankLevel != level else {
            return updated
        }

        updated.emotionalTankLevel = level
        updated.updatedAt = .now
        updated.version = 6

        var snapshot = metadataByContactID
        snapshot[contactID] = updated

        // Publish only after encoding succeeds, so a failed save keeps the old state.
        guard persist(snapshot) else {
            return nil
        }

        metadataByContactID = snapshot
        return updated
    }

    // MARK: - Love Languages

    @discardableResult
    func setLoveLanguageImpact(
        _ impact: LoveLanguageImpact,
        for language: LoveLanguage,
        contactID: String
    ) -> RelationshipMetadata? {
        var updated = metadataByContactID[contactID] ?? RelationshipMetadata()
        guard updated.impact(for: language) != impact else { return updated }

        updated.loveLanguageImpacts[language.rawValue] = impact == .indifferent ? nil : impact
        updated.updatedAt = .now
        updated.version = 6

        var snapshot = metadataByContactID
        snapshot[contactID] = updated
        guard persist(snapshot) else { return nil }

        metadataByContactID = snapshot
        return updated
    }

    // MARK: - Todos

    @discardableResult
    func addTodo(
        _ todo: ContactTodo,
        to contactID: String
    ) -> Bool {
        var metadata =
            metadataByContactID[contactID]
            ?? RelationshipMetadata()

        metadata.todos.append(todo)

        _ = saveMetadata(
            metadata,
            for: contactID
        )

        return true
    }

    @discardableResult
    func updateTodo(
        _ todo: ContactTodo,
        for contactID: String
    ) -> Bool {
        guard var metadata = metadataByContactID[contactID],
              let index = metadata.todos.firstIndex(
                where: { $0.id == todo.id }
              )
        else {
            return false
        }

        metadata.todos[index] = todo

        _ = saveMetadata(
            metadata,
            for: contactID
        )

        return true
    }

    @discardableResult
    func toggleTodo(
        _ todoID: UUID,
        for contactID: String
    ) -> Bool {
        guard var metadata = metadataByContactID[contactID],
              let index = metadata.todos.firstIndex(
                where: { $0.id == todoID }
              )
        else {
            return false
        }

        metadata.todos[index].isCompleted.toggle()

        metadata.todos[index].completedAt =
            metadata.todos[index].isCompleted
            ? .now
            : nil

        _ = saveMetadata(
            metadata,
            for: contactID
        )

        return true
    }

    @discardableResult
    func deleteTodo(
        _ todoID: UUID,
        for contactID: String
    ) -> Bool {
        guard var metadata = metadataByContactID[contactID] else {
            return false
        }

        let originalCount = metadata.todos.count
        metadata.todos.removeAll { $0.id == todoID }

        guard metadata.todos.count != originalCount else {
            return false
        }

        _ = saveMetadata(metadata, for: contactID)
        return true
    }

    // MARK: - Important Dates

    @discardableResult
    func addImportantDate(
        _ item: ImportantDate,
        to contactID: String
    ) -> Bool {
        var metadata =
            metadataByContactID[contactID]
            ?? RelationshipMetadata()

        metadata.importantDates.append(item)

        _ = saveMetadata(
            metadata,
            for: contactID
        )

        return true
    }

    @discardableResult
    func updateImportantDate(
        _ item: ImportantDate,
        for contactID: String
    ) -> Bool {
        guard var metadata = metadataByContactID[contactID],
              let index = metadata.importantDates.firstIndex(
                where: { $0.id == item.id }
              )
        else {
            return false
        }

        metadata.importantDates[index] = item

        _ = saveMetadata(
            metadata,
            for: contactID
        )

        return true
    }

    @discardableResult
    func deleteImportantDate(
        _ itemID: UUID,
        for contactID: String
    ) -> Bool {
        guard var metadata = metadataByContactID[contactID] else {
            return false
        }

        let originalCount = metadata.importantDates.count
        metadata.importantDates.removeAll { $0.id == itemID }

        guard metadata.importantDates.count != originalCount else {
            return false
        }

        _ = saveMetadata(metadata, for: contactID)
        return true
    }

    // MARK: - Favorites

    @discardableResult
    func setFavorite(
        _ isFavorite: Bool,
        for contactID: String
    ) -> Bool {
        var metadata = metadataByContactID[contactID] ?? RelationshipMetadata()
        metadata.isFavorite = isFavorite
        _ = saveMetadata(metadata, for: contactID)
        return true
    }

    // MARK: - Notes

    @discardableResult
    func addNote(
        _ note: ContactNote,
        to contactID: String
    ) -> Bool {
        var metadata = metadataByContactID[contactID] ?? RelationshipMetadata()
        metadata.notes.insert(note, at: 0)
        _ = saveMetadata(metadata, for: contactID)
        return true
    }

    @discardableResult
    func updateNote(
        _ note: ContactNote,
        for contactID: String
    ) -> Bool {
        guard var metadata = metadataByContactID[contactID],
              let index = metadata.notes.firstIndex(where: { $0.id == note.id })
        else {
            return false
        }

        metadata.notes[index] = note
        _ = saveMetadata(metadata, for: contactID)
        return true
    }

    @discardableResult
    func deleteNote(
        _ noteID: UUID,
        for contactID: String
    ) -> Bool {
        guard var metadata = metadataByContactID[contactID] else {
            return false
        }

        let originalCount = metadata.notes.count
        metadata.notes.removeAll { $0.id == noteID }

        guard metadata.notes.count != originalCount else {
            return false
        }

        _ = saveMetadata(metadata, for: contactID)
        return true
    }

    // MARK: - Delete All Contact Data

    func deleteAllContactData() -> Int {
        let count = metadataByContactID.count

        metadataByContactID.removeAll()

        defaults.removeObject(
            forKey: storageKey
        )

        return count
    }

    // MARK: - Persistence

    private func persist(_ snapshot: [String: RelationshipMetadata]) -> Bool {
        guard let data = try? JSONEncoder().encode(
            snapshot
        ) else {
            return false
        }

        defaults.set(
            data,
            forKey: storageKey
        )
        return true
    }
}
