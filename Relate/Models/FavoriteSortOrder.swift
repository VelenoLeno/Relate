import Foundation

enum FavoriteSortOrder: String {
    case alphabetical
    case emotionalTank
    case recent

    static let storageKey = "relate.favorites.sortOrder"

    var next: Self {
        switch self {
        case .alphabetical: .emotionalTank
        case .emotionalTank: .recent
        case .recent: .alphabetical
        }
    }

    var title: String {
        switch self {
        case .alphabetical: String(localized: "home.favorites.sort.alphabetical")
        case .emotionalTank: String(localized: "home.favorites.sort.tank")
        case .recent: String(localized: "home.favorites.sort.recent")
        }
    }

    var accessibilityValue: String {
        switch self {
        case .alphabetical: String(localized: "home.favorites.sort.alphabetical_description")
        case .emotionalTank: String(localized: "home.favorites.sort.tank_description")
        case .recent: String(localized: "home.favorites.sort.recent_description")
        }
    }

    func sorted(_ contacts: [RelationshipContact], recentContactIDs: [String]) -> [RelationshipContact] {
        let recentPositions = Dictionary(
            recentContactIDs.enumerated().map { ($0.element, $0.offset) },
            uniquingKeysWith: min
        )

        return contacts.sorted { lhs, rhs in
            switch self {
            case .alphabetical:
                break
            case .emotionalTank:
                let left = lhs.metadata.emotionalTankLevel ?? .infinity
                let right = rhs.metadata.emotionalTankLevel ?? .infinity
                if left != right { return left < right }
            case .recent:
                let left = recentPositions[lhs.id] ?? .max
                let right = recentPositions[rhs.id] ?? .max
                if left != right { return left < right }
            }

            let comparison = lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName)
            return comparison == .orderedSame ? lhs.id < rhs.id : comparison == .orderedAscending
        }
    }
}
