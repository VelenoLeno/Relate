import Foundation

struct ContactTodo: Codable, Identifiable, Hashable {
    var id = UUID()
    var title = ""
    var createdAt = Date()
    var reminderDate: Date?
    var isCompleted = false
    var completedAt: Date?
}

struct ContactNote: Codable, Identifiable, Hashable {
    var id = UUID()
    var text = ""
    var createdAt = Date()
    var updatedAt = Date()
}

enum ImportantDateRepeatFrequency: String, Codable, CaseIterable, Identifiable, Sendable {
    case none
    case monthly
    case yearly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: String(localized: "important_dates.repeat.none")
        case .monthly: String(localized: "important_dates.repeat.monthly")
        case .yearly: String(localized: "important_dates.repeat.yearly")
        }
    }
}

struct ImportantDate: Codable, Identifiable, Hashable {
    var id = UUID()
    var title = ""
    var month = 1
    var day = 1
    var year: Int?
    var repeatsYearly = true
    var repeatFrequency: ImportantDateRepeatFrequency?

    var effectiveRepeatFrequency: ImportantDateRepeatFrequency {
        if let repeatFrequency {
            return repeatFrequency
        }

        return repeatsYearly ? .yearly : .none
    }

    func nextOccurrence(from now: Date = .now) -> Date? {
        let calendar = Calendar.current

        switch effectiveRepeatFrequency {
        case .none:
            guard let year else {
                return nil
            }

            var parts = DateComponents()
            parts.calendar = calendar
            parts.year = year
            parts.month = month
            parts.day = day
            parts.hour = 9

            guard let fixed = parts.date else {
                return nil
            }

            return fixed >= calendar.startOfDay(for: now)
                ? fixed
                : nil

        case .monthly:
            var matching = DateComponents()
            matching.day = day
            matching.hour = 9

            return calendar.nextDate(
                after: calendar.startOfDay(for: now).addingTimeInterval(-1),
                matching: matching,
                matchingPolicy: .strict,
                direction: .forward
            )

        case .yearly:
            var matching = DateComponents()
            matching.month = month
            matching.day = day
            matching.hour = 9

            return calendar.nextDate(
                after: calendar.startOfDay(for: now).addingTimeInterval(-1),
                matching: matching,
                matchingPolicy: .strict,
                direction: .forward
            )
        }
    }
}

enum LoveLanguage: String, CaseIterable, Identifiable, Codable {
    case wordsOfAffirmation
    case qualityTime
    case receivingGifts
    case actsOfService
    case physicalTouch

    var id: Self { self }
}

enum LoveLanguageImpact: String, Codable, CaseIterable {
    case deposit
    case indifferent
    case withdrawal
    // Both neutral phases are gray; preserving the phase keeps the cycle stable after reopening.
    case indifferentAfterDeposit

    var next: Self {
        switch self {
        case .deposit: .indifferentAfterDeposit
        case .indifferentAfterDeposit: .withdrawal
        case .withdrawal: .indifferent
        case .indifferent: .deposit
        }
    }
}

struct RelationshipMetadata: Codable, Equatable {
    var version = 6
    var importantDates: [ImportantDate] = []
    var todos: [ContactTodo] = []
    var notes: [ContactNote] = []
    var updatedAt = Date()
    var isFavorite = false
    var emotionalTankLevel: Double?
    var loveLanguageImpacts: [String: LoveLanguageImpact] = [:]

    func impact(for language: LoveLanguage) -> LoveLanguageImpact {
        loveLanguageImpacts[language.rawValue] ?? .indifferent
    }

    var activeTodos: [ContactTodo] {
        todos
            .filter {
                !$0.isCompleted
            }
            .sorted {
                ($0.reminderDate ?? .distantFuture)
                <
                ($1.reminderDate ?? .distantFuture)
            }
    }

    var completedTodos: [ContactTodo] {
        todos
            .filter(\.isCompleted)
            .sorted {
                ($0.completedAt ?? $0.createdAt)
                >
                ($1.completedAt ?? $1.createdAt)
            }
    }

    var todosForContactDisplay: [ContactTodo] {
        activeTodos + completedTodos
    }

    enum CodingKeys: String, CodingKey {
        case version
        case importantDates
        case todos
        case notes
        case updatedAt
        case isFavorite
        case emotionalTankLevel
        case loveLanguageImpacts
    }

    init(
        version: Int = 6,
        importantDates: [ImportantDate] = [],
        todos: [ContactTodo] = [],
        notes: [ContactNote] = [],
        updatedAt: Date = .now,
        isFavorite: Bool = false,
        emotionalTankLevel: Double? = nil,
        loveLanguageImpacts: [String: LoveLanguageImpact] = [:]
    ) {
        self.version = version
        self.importantDates = importantDates
        self.todos = todos
        self.notes = notes
        self.updatedAt = updatedAt
        self.isFavorite = isFavorite
        self.emotionalTankLevel = emotionalTankLevel
        self.loveLanguageImpacts = loveLanguageImpacts
    }

    init(from decoder: Decoder) throws {
        let values =
            try decoder.container(
                keyedBy: CodingKeys.self
            )

        version =
            try values.decodeIfPresent(
                Int.self,
                forKey: .version
            ) ?? 1

        importantDates =
            try values.decodeIfPresent(
                [ImportantDate].self,
                forKey: .importantDates
            ) ?? []

        todos =
            try values.decodeIfPresent(
                [ContactTodo].self,
                forKey: .todos
            ) ?? []

        notes =
            try values.decodeIfPresent(
                [ContactNote].self,
                forKey: .notes
            ) ?? []

        updatedAt =
            try values.decodeIfPresent(
                Date.self,
                forKey: .updatedAt
            ) ?? .now
        
        isFavorite =
            try values.decodeIfPresent(
                Bool.self,
                forKey: .isFavorite
            ) ?? false

        if let level = try? values.decode(Double.self, forKey: .emotionalTankLevel),
           level.isFinite, (0...1).contains(level) {
            emotionalTankLevel = level
        } else {
            emotionalTankLevel = nil
        }

        let savedImpacts = (try? values.decode([String: String].self, forKey: .loveLanguageImpacts)) ?? [:]
        loveLanguageImpacts = savedImpacts.compactMapValues(LoveLanguageImpact.init(rawValue:))
    }
}

struct RelationshipContact: Identifiable, Equatable {
    let id: String
    var givenName: String
    var familyName: String
    var nickname: String
    var thumbnail: Data?
    var birthday: DateComponents?
    var metadata: RelationshipMetadata

    var displayName: String {
        let full =
            [givenName, familyName]
                .filter {
                    !$0.isEmpty
                }
                .joined(separator: " ")

        return full.isEmpty
            ? (
                nickname.isEmpty
                ? String(localized: "people.unnamed")
                : nickname
            )
            : full
    }

    var shortName: String {
        givenName.isEmpty
            ? displayName
            : givenName
    }

    var initials: String {
        let chars =
            [
                givenName.first,
                familyName.first
            ]
            .compactMap {
                $0
            }
            .map(String.init)

        return chars.isEmpty
            ? String(displayName.prefix(1)).uppercased()
            : chars.joined().uppercased()
    }

}
