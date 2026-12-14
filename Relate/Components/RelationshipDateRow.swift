import SwiftUI

struct UpcomingRelationshipDate: Identifiable {
    let id: String
    let contact: RelationshipContact
    let title: String
    let date: Date
    let symbol: String
    let importantDate: ImportantDate?
}

struct RelationshipDateRow: View {
    let item: UpcomingRelationshipDate

    var body: some View {
        HStack(spacing: RelateTheme.Spacing.regular) {
            VStack(spacing: 0) {
                Text(item.date, format: .dateTime.day())
                    .font(RelateTheme.Typography.dateDay)
                    .foregroundStyle(RelateTheme.Colors.textPrimary)

                Text(item.date, format: .dateTime.month(.abbreviated))
                    .font(RelateTheme.Typography.dateMonth)
                    .textCase(.uppercase)
                    .foregroundStyle(RelateTheme.Colors.highlight)
            }
            .frame(width: 40, height: 44)
            .background(
                RelateTheme.Colors.surfaceSecondary,
                in: RoundedRectangle(
                    cornerRadius: RelateTheme.Radius.small,
                    style: .continuous
                )
            )
            .overlay {
                RoundedRectangle(
                    cornerRadius: RelateTheme.Radius.small,
                    style: .continuous
                )
                .stroke(RelateTheme.Colors.divider, lineWidth: 0.75)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: RelateTheme.Spacing.xSmall) {
                Text(item.contact.displayName)
                    .font(RelateTheme.Typography.cardTitle)
                    .foregroundStyle(RelateTheme.Colors.textPrimary)
                    .lineLimit(1)

                Text(item.title)
                    .font(RelateTheme.Typography.metadata)
                    .foregroundStyle(RelateTheme.Colors.textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            Image(systemName: RelateTheme.Symbols.disclosure)
                .font(RelateTheme.Iconography.disclosure)
                .foregroundStyle(RelateTheme.Colors.textTertiary)
        }
        .frame(minHeight: RelateTheme.Metrics.standardRowMinHeight)
        .contentShape(Rectangle())
    }
}

func nextBirthday(
    from birthday: DateComponents?,
    relativeTo now: Date = .now
) -> Date? {
    guard let birthday,
          let month = birthday.month,
          let day = birthday.day
    else {
        return nil
    }

    let calendar = Calendar.current
    let today = calendar.startOfDay(for: now)
    var components = DateComponents()
    components.calendar = calendar
    components.year = calendar.component(.year, from: now)
    components.month = month
    components.day = day
    components.hour = 9

    guard let thisYear = calendar.date(from: components) else {
        return nil
    }

    if thisYear >= today {
        return thisYear
    }

    components.year = (components.year ?? 0) + 1
    return calendar.date(from: components)
}
