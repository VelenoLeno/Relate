import SwiftUI
import UIKit

struct ContactAvatar: View {
    @EnvironmentObject private var repository: ContactRepository

    let contact: RelationshipContact
    var size: CGFloat = 48
    var emotionalTankPreview: EmotionalTankDraft?

    @State private var image: UIImage?

    private var emotionalTankLevel: Double? {
        if let emotionalTankPreview {
            return emotionalTankPreview.level
        }
        return (repository.contact(withID: contact.id) ?? contact).metadata.emotionalTankLevel
    }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    RelateTheme.Colors.accent

                    Text(contact.initials)
                        .font(
                            .system(
                                size: size * 0.34,
                                weight: .semibold,
                                design: .monospaced
                            )
                        )
                        .foregroundStyle(RelateTheme.Colors.onAccent)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay {
            Circle()
                .stroke(
                    RelateTheme.Colors.surface,
                    lineWidth: 2
                )
        }
        .overlay(alignment: .bottomTrailing) {
            Circle()
                .fill(EmotionalTankAppearance.color(for: emotionalTankLevel))
                .frame(width: badgeSize, height: badgeSize)
                .overlay {
                    Circle().strokeBorder(Color.white, lineWidth: 2)
                }
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("emotional_tank.title")
        .accessibilityValue(EmotionalTankAppearance.accessibilityValue(for: emotionalTankLevel))
        .task(id: contact.id) {
            let data: Data?

            if let existing = contact.thumbnail {
                data = existing
            } else {
                data = await repository.thumbnailData(for: contact.id)
            }

            guard !Task.isCancelled else {
                return
            }

            image = data.flatMap(UIImage.init(data:))
        }
    }

    private var badgeSize: CGFloat {
        min(max(size * 0.26, 10), 18)
    }
}

extension Date {
    var relativeItalian: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.unitsStyle = .full

        return formatter.localizedString(for: self, relativeTo: .now)
    }
}

struct SettingsToolbarButton: View {
    @Binding var isPresented: Bool

    var body: some View {
        Button {
            Haptics.play(.navigation)
            isPresented = true
        } label: {
            Label("settings.title", systemImage: RelateTheme.Symbols.settings)
                .rotationEffect(.degrees(isPresented ? 90 : 0))
                .animation(
                    RelateTheme.Motion.standard,
                    value: isPresented
                )
        }
    }
}
