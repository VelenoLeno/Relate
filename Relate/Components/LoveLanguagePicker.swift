import SwiftUI

struct LoveLanguagePicker: View {
    let impacts: [String: LoveLanguageImpact]
    let onChange: (LoveLanguage, LoveLanguageImpact) async -> Bool

    @State private var pendingLanguage: LoveLanguage?
    @State private var pendingImpact: LoveLanguageImpact?

    var body: some View {
        HStack(alignment: .top, spacing: RelateTheme.Spacing.small) {
            ForEach(LoveLanguage.allCases) { language in
                languageButton(language)
            }
        }
    }

    private func languageButton(_ language: LoveLanguage) -> some View {
        let impact = (pendingLanguage == language ? pendingImpact : nil)
            ?? impacts[language.rawValue] ?? .indifferent

        return Button {
            guard pendingLanguage == nil else { return }
            let next = impact.next
            pendingLanguage = language
            pendingImpact = next
            Haptics.play(.selection)

            Task {
                let saved = await onChange(language, next)
                pendingLanguage = nil
                pendingImpact = nil
                if !saved { Haptics.play(.error) }
            }
        } label: {
            VStack(spacing: RelateTheme.Spacing.small) {
                Image(systemName: language.symbol)
                    .font(RelateTheme.Iconography.row)
                    .foregroundStyle(impact.color)
                    .frame(width: 44, height: 44)
                    .background(impact.color.opacity(0.12), in: Circle())
                    .overlay {
                        Circle().strokeBorder(impact.color.opacity(0.6), lineWidth: 1)
                    }

                Text(language.title)
                    .font(RelateTheme.Typography.caption)
                    .foregroundStyle(RelateTheme.Colors.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(pendingLanguage != nil)
        .accessibilityLabel(language.title)
        .accessibilityValue(impact.title)
        .accessibilityHint(String(localized: "love_languages.next_hint", defaultValue: "Next: \(impact.next.title)"))
        .accessibilityIdentifier("loveLanguage-\(language.rawValue)")
    }
}

private extension LoveLanguage {
    var title: String {
        switch self {
        case .wordsOfAffirmation: String(localized: "love_languages.words")
        case .qualityTime: String(localized: "love_languages.time")
        case .receivingGifts: String(localized: "love_languages.gifts")
        case .actsOfService: String(localized: "love_languages.service")
        case .physicalTouch: String(localized: "love_languages.touch")
        }
    }

    var symbol: String {
        switch self {
        case .wordsOfAffirmation: "text.bubble"
        case .qualityTime: "person.2"
        case .receivingGifts: "gift"
        case .actsOfService: "hands.sparkles"
        case .physicalTouch: "hand.draw"
        }
    }
}

private extension LoveLanguageImpact {
    var title: String {
        switch self {
        case .deposit: String(localized: "love_languages.deposit")
        case .indifferent, .indifferentAfterDeposit: String(localized: "love_languages.indifferent")
        case .withdrawal: String(localized: "love_languages.withdrawal")
        }
    }

    var color: Color {
        switch self {
        case .deposit: EmotionalTankAppearance.color(for: 1)
        case .indifferent, .indifferentAfterDeposit: RelateTheme.Colors.textSecondary
        case .withdrawal: EmotionalTankAppearance.color(for: 0)
        }
    }
}
