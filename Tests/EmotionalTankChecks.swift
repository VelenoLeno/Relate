import Foundation

// Run with Scripts/check-emotional-tank.sh. Uses an isolated preferences suite.
@main
enum EmotionalTankChecks {
    static func require(_ condition: Bool, _ message: String) {
        precondition(condition, message)
    }

    static func main() async throws {
        let suiteName = "Relate.EmotionalTankChecks.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let storageKey = "relationshipMetadataByContactID"
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        let legacy = RelationshipMetadata(
            version: 4,
            importantDates: [ImportantDate(title: "Anniversario", month: 6, day: 12)],
            todos: [ContactTodo(title: "Telefonare")],
            notes: [ContactNote(text: "Una nota da conservare")],
            updatedAt: Date(timeIntervalSince1970: 1_700_000_000),
            isFavorite: true
        )
        var legacyJSON = try JSONSerialization.jsonObject(with: encoder.encode(legacy)) as! [String: Any]
        legacyJSON.removeValue(forKey: "emotionalTankLevel")
        legacyJSON.removeValue(forKey: "loveLanguageImpacts")
        let legacyData = try JSONSerialization.data(withJSONObject: legacyJSON)
        let decodedLegacy = try decoder.decode(RelationshipMetadata.self, from: legacyData)
        require(decodedLegacy == legacy, "Legacy content must survive decoding unchanged")
        require(decodedLegacy.emotionalTankLevel == nil, "Existing contacts must start gray")
        require(RelationshipMetadata().emotionalTankLevel == nil, "New contacts must start gray")
        require(LoveLanguage.allCases.allSatisfy { decodedLegacy.impact(for: $0) == .indifferent }, "Existing contacts must have neutral love languages")
        require(LoveLanguage.allCases.allSatisfy { RelationshipMetadata().impact(for: $0) == .indifferent }, "New contacts must have neutral love languages")
        var cycle = LoveLanguageImpact.indifferent
        for expected in [LoveLanguageImpact.deposit, .indifferentAfterDeposit, .withdrawal, .indifferent, .deposit, .indifferentAfterDeposit, .withdrawal, .indifferent] {
            cycle = cycle.next
            require(cycle == expected, "Love languages must cycle green, gray, red, gray repeatedly")
        }

        for invalid: Any in [-1.0, 1.1, "unexpected", NSNull()] {
            var json = legacyJSON
            json["emotionalTankLevel"] = invalid
            let decoded = try decoder.decode(
                RelationshipMetadata.self,
                from: JSONSerialization.data(withJSONObject: json)
            )
            require(decoded == legacy, "An invalid level must not discard existing contact data")
        }

        defaults.set(try encoder.encode(["alice": legacy, "bob": legacy]), forKey: storageKey)
        let store = RelationshipStore(defaults: defaults)
        let initialData = defaults.data(forKey: storageKey)
        _ = await store.metadata(for: "alice")
        _ = await store.metadata(for: "new-contact")
        require(defaults.data(forKey: storageKey) == initialData, "Reading a contact must not write a level")

        for level in [0.0, 0.25, 0.5, 0.735, 1.0] {
            let saved = await store.setEmotionalTankLevel(level, for: "alice")
            require(saved?.emotionalTankLevel == level, "The continuous value must be saved exactly")
            require(saved?.version == 6, "Updated metadata must use version 6")
            require(saved?.notes == legacy.notes, "Setting a level must preserve notes")
            require(saved?.todos == legacy.todos, "Setting a level must preserve reminders")
            require(saved?.importantDates == legacy.importantDates, "Setting a level must preserve dates")
            require(saved?.isFavorite == true, "Setting a level must preserve favorite status")
            let other = await store.metadata(for: "bob")
            require(other == legacy, "Other contacts must remain unchanged")

            let reloaded = RelationshipStore(defaults: defaults)
            let restored = await reloaded.metadata(for: "alice")
            require(restored == saved, "A new store must restore the saved state")
        }

        for invalid in [-0.1, 1.1, Double.nan, Double.infinity] {
            let before = await store.metadata(for: "alice")
            let beforeData = defaults.data(forKey: storageKey)
            let result = await store.setEmotionalTankLevel(invalid, for: "alice")
            let after = await store.metadata(for: "alice")
            require(result == nil && after == before, "Invalid input must fail without changing state")
            require(defaults.data(forKey: storageKey) == beforeData, "Invalid input must not write preferences")
        }

        let reset = await store.setEmotionalTankLevel(nil, for: "alice")
        require(reset != nil && reset?.emotionalTankLevel == nil, "Reset must restore gray")
        let resetStore = RelationshipStore(defaults: defaults)
        let resetRestored = await resetStore.metadata(for: "alice")
        require(resetRestored == reset, "Reset must survive reload")
        let resetData = defaults.data(forKey: storageKey)
        _ = await store.setEmotionalTankLevel(nil, for: "alice")
        require(defaults.data(forKey: storageKey) == resetData, "Repeated reset must be a no-op")

        _ = await store.setEmotionalTankLevel(0.4, for: "alice")
        _ = await store.addNote(ContactNote(text: "Nota aggiunta dopo lo stato"), to: "alice")
        _ = await store.setFavorite(false, for: "alice")
        _ = await store.addTodo(ContactTodo(title: "Nuovo promemoria"), to: "alice")
        let afterOtherChanges = await store.metadata(for: "alice")
        require(afterOtherChanges.emotionalTankLevel == 0.4, "Other metadata operations must preserve the level")

        // Each language is independent, survives reload and leaves other metadata untouched.
        for language in LoveLanguage.allCases {
            for impact in [LoveLanguageImpact.withdrawal, .deposit, .indifferentAfterDeposit, .indifferent, .deposit] {
                let before = await store.metadata(for: "alice")
                let saved = await store.setLoveLanguageImpact(impact, for: language, contactID: "alice")
                require(saved?.impact(for: language) == impact, "The selected language state must be saved")
                require(saved?.version == 6, "Love languages must use metadata version 6")
                require(saved?.notes == before.notes && saved?.todos == before.todos && saved?.importantDates == before.importantDates, "Love languages must preserve notes, reminders and dates")
                require(saved?.emotionalTankLevel == before.emotionalTankLevel && saved?.isFavorite == before.isFavorite, "Love languages must not change the tank or favorites")
                for other in LoveLanguage.allCases where other != language {
                    require(saved?.impact(for: other) == before.impact(for: other), "Other languages must remain unchanged")
                }
                let bob = await store.metadata(for: "bob")
                require(bob == legacy, "Changing love languages must not affect another contact")
                let restored = await RelationshipStore(defaults: defaults).metadata(for: "alice")
                require(restored == saved, "Love languages and gray reset must survive reload")
                require(restored.impact(for: language).next == impact.next, "The next cycle step must survive reload, including both gray phases")
            }
        }
        let savedLanguages = await store.metadata(for: "alice")
        let beforeNoOp = defaults.data(forKey: storageKey)
        _ = await store.setLoveLanguageImpact(.deposit, for: .physicalTouch, contactID: "alice")
        require(defaults.data(forKey: storageKey) == beforeNoOp, "An unchanged language must not write preferences")
        _ = await store.addNote(ContactNote(text: "After love languages"), to: "alice")
        _ = await store.setEmotionalTankLevel(0.6, for: "alice")
        let afterLanguageEdits = await store.metadata(for: "alice")
        require(afterLanguageEdits.loveLanguageImpacts == savedLanguages.loveLanguageImpacts, "Other edits must preserve love languages")

        var unknownImpactJSON = legacyJSON
        unknownImpactJSON["loveLanguageImpacts"] = ["physicalTouch": "future-value", "qualityTime": "deposit"]
        let recovered = try decoder.decode(RelationshipMetadata.self, from: JSONSerialization.data(withJSONObject: unknownImpactJSON))
        require(recovered.impact(for: .physicalTouch) == .indifferent && recovered.impact(for: .qualityTime) == .deposit, "Unknown states must fall back to gray without losing known states")
        require(recovered.notes == legacy.notes && recovered.todos == legacy.todos, "Unknown language states must not discard existing metadata")

        // Force an encoding failure through unrelated invalid data, without touching real preferences.
        let savedData = defaults.data(forKey: storageKey)
        var unencodable = legacy
        unencodable.notes[0].createdAt = Date(timeIntervalSinceReferenceDate: .infinity)
        _ = await store.saveMetadata(unencodable, for: "broken-contact")
        let beforeFailure = await store.metadata(for: "alice")
        let failedSave = await store.setEmotionalTankLevel(0.8, for: "alice")
        let afterFailure = await store.metadata(for: "alice")
        require(failedSave == nil, "An encoding failure must be reported")
        require(afterFailure == beforeFailure, "A failed save must preserve the previous in-memory level")
        require(defaults.data(forKey: storageKey) == savedData, "A failed save must preserve persisted data")
        let failedLanguageSave = await store.setLoveLanguageImpact(.withdrawal, for: .physicalTouch, contactID: "alice")
        let afterLanguageFailure = await store.metadata(for: "alice")
        require(failedLanguageSave == nil && afterLanguageFailure == beforeFailure, "A failed language save must preserve the previous state")
        require(defaults.data(forKey: storageKey) == savedData, "A failed language save must preserve persisted data")

        _ = await store.deleteAllContactData()
        require(defaults.data(forKey: storageKey) == nil, "Deleting app data must remove the level too")
        print("PASS: tank and love-language migration, defaults, cycles, persistence, reset, isolation, invalid input and failed-save rollback")
    }
}
