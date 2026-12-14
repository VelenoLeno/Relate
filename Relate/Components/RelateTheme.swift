import SwiftUI

enum RelateTheme {
    enum Colors {
        // Relate is intentionally light-only. Black communicates action,
        // white creates space, and neutral greys only separate information.
        // Red is a scarce semantic signal, never the primary interaction color.
        static let background = Color(red: 1, green: 1, blue: 1)
        static let surface = background
        static let surfaceSecondary = Color(red: 0.95, green: 0.95, blue: 0.94)
        static let surfacePressed = Color(red: 0.89, green: 0.89, blue: 0.88)

        static let accent = Color.black
        static let accentPressed = Color(red: 0.12, green: 0.12, blue: 0.12)
        static let accentSoft = surfaceSecondary
        static let onAccent = Color.white

        static let emphasis = accent
        static let emphasisPressed = accentPressed
        static let emphasisSoft = accentSoft
        static let onEmphasis = onAccent

        static let textPrimary = Color.black
        static let textSecondary = Color(red: 0.38, green: 0.38, blue: 0.38)
        static let textTertiary = Color(red: 0.58, green: 0.58, blue: 0.58)
        static let divider = Color(red: 0.84, green: 0.84, blue: 0.82)
        static let success = Color(red: 0.34, green: 0.34, blue: 0.34)
        static let highlight = Color(red: 0.72, green: 0.03, blue: 0.05)
    }

    enum Spacing {
        static let hairline: CGFloat = 2
        static let xSmall: CGFloat = 4
        static let compact: CGFloat = 6
        static let small: CGFloat = 8
        static let regular: CGFloat = 12
        static let medium: CGFloat = 16
        static let large: CGFloat = 24
        static let xLarge: CGFloat = 36
        static let screen: CGFloat = 24
    }

    enum Metrics {
        static let pageTop: CGFloat = 8
        static let modalPageTop: CGFloat = 18
        static let pageHeaderBottom: CGFloat = 24
        static let sectionContentSpacing: CGFloat = 16
        static let compactCardPadding: CGFloat = 12
        static let standardRowMinHeight: CGFloat = 60
        static let compactRowMinHeight: CGFloat = 52
        static let listSectionSpacing: CGFloat = 16
    }

    enum Radius {
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let large: CGFloat = 16
    }

    enum Typography {
        // Four deliberately distant levels: display, section, content and
        // annotation. Keeping each role scarce makes the hierarchy repeatable.
        static let heroTitle = display(size: 42, weight: .black)
        static let screenTitle = display(size: 38, weight: .black)
        static let profileTitle = display(size: 28, weight: .black)
        static let sectionTitle = display(size: 23, weight: .bold)
        static let cardTitle = system(.body, weight: .bold)
        static let body = system(.body)
        static let bodyStrong = system(.body, weight: .bold)
        static let bodyMedium = system(.body, weight: .medium)
        static let metadata = system(.footnote, weight: .light)
        static let metadataStrong = system(.footnote, weight: .semibold)
        static let caption = system(.caption2, weight: .light)
        static let eyebrow = technical(.caption2, weight: .medium)
        static let micro = technical(.caption2, weight: .light)
        static let button = system(.headline, weight: .bold)
        static let dateDay = technical(.title2, weight: .black).monospacedDigit()
        static let dateMonth = technical(.caption2, weight: .medium)
        static let numeric = technical(.title2, weight: .black).monospacedDigit()

        private static func display(
            size: CGFloat,
            weight: Font.Weight
        ) -> Font {
            Font.system(size: size, weight: weight, design: .default)
        }

        private static func system(
            _ style: Font.TextStyle,
            weight: Font.Weight = .regular
        ) -> Font {
            Font.system(style, design: .default, weight: weight)
        }

        private static func technical(
            _ style: Font.TextStyle,
            weight: Font.Weight = .regular
        ) -> Font {
            Font.system(style, design: .monospaced, weight: weight)
        }
    }

    enum Iconography {
        // Symbol roles mirror the type hierarchy. Informational icons remain
        // light; actions gain weight; state changes alone may use filled forms.
        static let hero = Font.system(size: 58, weight: .ultraLight)
        static let feature = Font.system(size: 44, weight: .light)
        static let section = Font.system(size: 13, weight: .light)
        static let row = Font.system(size: 18, weight: .light)
        static let status = Font.system(size: 23, weight: .light)
        static let action = Font.system(size: 18, weight: .medium)
        static let primaryAction = Font.system(size: 21, weight: .semibold)
        static let navigation = Font.system(size: 18, weight: .regular)
        static let disclosure = Font.system(size: 12, weight: .light)
        static let compact = Font.system(size: 12, weight: .regular)
    }

    enum Symbols {
        static let home = "house"
        static let people = "person.2"
        static let reminderList = "checklist"
        static let reminder = "checkmark.circle"
        static let reminderPending = "circle"
        static let reminderCompleted = "checkmark.circle.fill"
        static let selection = "circle"
        static let selectionSelected = "checkmark.circle.fill"
        static let importantDate = "calendar"
        static let importantDateAdd = "calendar.badge.plus"
        static let birthday = "birthday.cake"
        static let note = "note.text"
        static let noteAdd = "note.text.badge.plus"
        static let notifications = "bell"
        static let notificationsAdd = "bell.badge"
        static let notificationsOff = "bell.slash"
        static let settings = "gearshape"
        static let add = "plus"
        static let disclosure = "chevron.right"
        static let menuDisclosure = "chevron.down"
        static let favorite = "star"
        static let favoriteSelected = "star.fill"
        static let search = "magnifyingglass"
        static let clear = "xmark.circle.fill"
        static let delete = "trash"
        static let contact = "person.crop.circle"
        static let contactAdd = "person.2.badge.plus"
        static let contactUnavailable = "person.crop.circle.badge.questionmark"
        static let contactPermission = "person.crop.circle.badge.exclamationmark"
        static let haptics = "waveform"
        static let data = "archivebox"
        static let privacy = "lock.shield"
        static let information = "info.circle"
        static let development = "hammer"
        static let dismiss = "xmark"
        static let confirm = "checkmark"
    }

    enum Motion {
        static let quick = Animation.easeOut(duration: 0.18)
        static let standard = Animation.easeInOut(duration: 0.26)
        static let expressive = Animation.easeInOut(duration: 0.42)
        static let onboardingEntrance = Animation.easeOut(duration: 0.48)
        static let onboardingSymbolEntrance = Animation.easeOut(duration: 0.54)
        static let onboardingActionEntrance = Animation.easeOut(duration: 0.38)
        static let onboardingCalloutEntrance = Animation.easeOut(duration: 0.34)
        static let onboardingInstructionEntrance = Animation.easeOut(
            duration: 0.42
        )
        static let onboardingStaggerMilliseconds = 120

        static func onboardingEntranceOffset(for order: Int) -> CGFloat {
            CGFloat(16 + (order + 1) * 5)
        }
    }
}

struct RelatePageHeader<Trailing: View>: View {
    let title: String
    var subtitle: String?
    var subtitleColor: Color
    @ViewBuilder var trailing: Trailing

    init(
        _ title: String,
        subtitle: String? = nil,
        subtitleColor: Color = RelateTheme.Colors.textSecondary,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.subtitleColor = subtitleColor
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .center, spacing: RelateTheme.Spacing.medium) {
            VStack(alignment: .leading, spacing: RelateTheme.Spacing.compact) {
                Text(title)
                    .font(RelateTheme.Typography.screenTitle)
                    .foregroundStyle(RelateTheme.Colors.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                if let subtitle {
                    Text(subtitle)
                        .font(RelateTheme.Typography.eyebrow)
                        .foregroundStyle(subtitleColor)
                        .textCase(.uppercase)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }

            Spacer(minLength: RelateTheme.Spacing.small)
            trailing
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}

extension RelatePageHeader where Trailing == EmptyView {
    init(
        _ title: String,
        subtitle: String? = nil,
        subtitleColor: Color = RelateTheme.Colors.textSecondary
    ) {
        self.init(
            title,
            subtitle: subtitle,
            subtitleColor: subtitleColor
        ) { EmptyView() }
    }
}

struct RelateScreenBackground: View {
    var body: some View {
        RelateTheme.Colors.background
            .ignoresSafeArea()
    }
}

struct RelateSectionHeader<Trailing: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder var trailing: Trailing

    init(
        _ title: String,
        systemImage: String,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.systemImage = systemImage
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .center, spacing: RelateTheme.Spacing.small) {
            RelateTechnicalLabel(title: title, systemImage: systemImage)
            Spacer(minLength: RelateTheme.Spacing.small)
            trailing
        }
        .accessibilityElement(children: .contain)
    }
}

extension RelateSectionHeader where Trailing == EmptyView {
    init(_ title: String, systemImage: String) {
        self.init(title, systemImage: systemImage) { EmptyView() }
    }
}

struct RelateCard<Content: View>: View {
    var padding: CGFloat = RelateTheme.Spacing.medium
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(.vertical, padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(RelateTheme.Colors.divider)
                    .frame(height: 1)
            }
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(RelateTheme.Colors.divider)
                    .frame(height: 1)
            }
    }
}

struct RelateIconBadge: View {
    let systemImage: String
    var foreground = RelateTheme.Colors.accent
    var background = RelateTheme.Colors.surfaceSecondary
    var size: CGFloat = 38

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.44, weight: .light))
            .foregroundStyle(foreground)
            .frame(width: size, height: size)
            .background(
                background,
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
    }
}

struct RelateTechnicalLabel: View {
    let title: String
    let systemImage: String

    var body: some View {
        HStack(spacing: RelateTheme.Spacing.small) {
            Image(systemName: systemImage)
                .font(RelateTheme.Iconography.section)
                .foregroundStyle(RelateTheme.Colors.highlight)
                .frame(width: 14)

            Text(title.uppercased())
                .font(RelateTheme.Typography.eyebrow)
                .foregroundStyle(RelateTheme.Colors.highlight)
        }
        .accessibilityElement(children: .combine)
    }
}

struct RelateInformationLabel: View {
    let title: String
    let systemImage: String

    var body: some View {
        HStack(spacing: RelateTheme.Spacing.regular) {
            Image(systemName: systemImage)
                .font(RelateTheme.Iconography.row)
                .foregroundStyle(RelateTheme.Colors.textPrimary)
                .frame(width: 22)

            Text(title)
                .font(RelateTheme.Typography.body)
                .foregroundStyle(RelateTheme.Colors.textPrimary)
        }
        .accessibilityElement(children: .combine)
    }
}

struct RelateEmptyState: View {
    let systemImage: String
    let title: String
    var message: String?

    var body: some View {
        VStack(spacing: RelateTheme.Spacing.small) {
            RelateIconBadge(systemImage: systemImage, size: 46)

            Text(title)
                .font(RelateTheme.Typography.cardTitle)
                .foregroundStyle(RelateTheme.Colors.textPrimary)
                .multilineTextAlignment(.center)

            if let message {
                Text(message)
                    .font(RelateTheme.Typography.metadata)
                    .foregroundStyle(RelateTheme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.vertical, RelateTheme.Spacing.large)
        .frame(maxWidth: .infinity)
    }
}

struct RelatePrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(RelateTheme.Typography.button)
            .foregroundStyle(RelateTheme.Colors.onEmphasis)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 54)
            .padding(.horizontal, RelateTheme.Spacing.medium)
            .background(
                configuration.isPressed
                    ? RelateTheme.Colors.emphasisPressed
                    : RelateTheme.Colors.emphasis,
                in: RoundedRectangle(
                    cornerRadius: RelateTheme.Radius.medium,
                    style: .continuous
                )
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(RelateTheme.Motion.quick, value: configuration.isPressed)
    }
}

struct RelateSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(RelateTheme.Typography.button)
            .foregroundStyle(RelateTheme.Colors.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 52)
            .padding(.horizontal, RelateTheme.Spacing.medium)
            .background(
                configuration.isPressed
                    ? RelateTheme.Colors.surfacePressed
                    : RelateTheme.Colors.surfaceSecondary,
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
                .stroke(RelateTheme.Colors.divider, lineWidth: 0.75)
            }
            .opacity(configuration.isPressed ? 0.72 : 1)
            .animation(RelateTheme.Motion.quick, value: configuration.isPressed)
    }
}

struct RelateHeaderIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .font(RelateTheme.Iconography.navigation)
            .foregroundStyle(RelateTheme.Colors.onAccent)
            .frame(width: 44, height: 44)
            .background(RelateTheme.Colors.accent, in: Circle())
            .opacity(configuration.isPressed ? 0.68 : 1)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(RelateTheme.Motion.quick, value: configuration.isPressed)
    }
}

struct RelateToolbarActionButton: View {
    enum Kind {
        case dismiss
        case confirm

        var systemImage: String {
            switch self {
            case .dismiss:
                return RelateTheme.Symbols.dismiss
            case .confirm:
                return RelateTheme.Symbols.confirm
            }
        }

        var foreground: Color {
            switch self {
            case .dismiss:
                return RelateTheme.Colors.textPrimary
            case .confirm:
                return RelateTheme.Colors.emphasis
            }
        }
    }

    @Environment(\.isEnabled) private var isEnabled

    let kind: Kind
    let accessibilityLabel: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: kind.systemImage)
                .font(RelateTheme.Iconography.action)
                .foregroundStyle(kind.foreground)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .opacity(isEnabled ? 1 : 0.34)
        .accessibilityLabel(accessibilityLabel)
    }
}

extension View {
    func relateScreenChrome() -> some View {
        self
            .background(RelateScreenBackground())
            .tint(RelateTheme.Colors.accent)
            .toolbarBackground(RelateTheme.Colors.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
    }

    func relateListAppearance() -> some View {
        self
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(RelateScreenBackground())
    }
}
