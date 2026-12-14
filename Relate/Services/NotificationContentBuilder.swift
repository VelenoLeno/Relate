import Foundation
import Intents
import UIKit
import UserNotifications

struct NotificationPersonSnapshot: Sendable {
    let contactID: String?
    let displayName: String
    let givenName: String
    let familyName: String
    let initials: String
    let thumbnail: Data?

    init(contact: RelationshipContact?, fallbackName: String = "") {
        if let contact {
            contactID = contact.id
            displayName = contact.displayName
            givenName = contact.givenName
            familyName = contact.familyName
            initials = contact.initials
            thumbnail = contact.thumbnail
        } else {
            let name = NotificationCopy.person(fallbackName)
            let components = PersonNameComponentsFormatter().personNameComponents(from: name)
            contactID = nil
            displayName = name
            givenName = components?.givenName ?? name
            familyName = components?.familyName ?? ""
            let letters = [givenName.first, familyName.first].compactMap { $0 }
            initials = letters.isEmpty ? String(name.prefix(1)).uppercased() : String(letters).uppercased()
            thumbnail = nil
        }
    }
}

enum NotificationCopy {
    static func reminder(_ value: String) -> String {
        singleLine(
            value,
            fallback: NSString.localizedUserNotificationString(forKey: "reminders.editor.title", arguments: nil),
            limit: 80
        )
    }

    static func person(_ value: String) -> String {
        singleLine(
            value,
            fallback: NSString.localizedUserNotificationString(forKey: "notifications.person_fallback", arguments: nil),
            limit: .max
        )
    }

    static func importantDate(title: String, isBirthday: Bool, inAdvance: Bool) -> String {
        if isBirthday {
            return NSString.localizedUserNotificationString(
                forKey: inAdvance ? "notifications.birthday.in_three_days" : "notifications.birthday.today",
                arguments: nil
            )
        }
        return NSString.localizedUserNotificationString(
            forKey: inAdvance ? "notifications.date.in_three_days" : "notifications.date.today",
            arguments: [reminder(title)]
        )
    }

    private static func singleLine(_ value: String, fallback: String, limit: Int) -> String {
        let normalized = value.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        guard !normalized.isEmpty else { return fallback }
        guard normalized.count > limit else { return normalized }
        return String(normalized.prefix(max(1, limit - 1)))
            .trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}

@MainActor
final class NotificationContentBuilder {
    // Shared by monogram, never by contact. No avatar files are written by the app.
    private static let monograms: NSCache<NSString, INImage> = {
        let cache = NSCache<NSString, INImage>()
        cache.countLimit = 64
        return cache
    }()

    // A builder lives for one scheduling pass, so contact photos refresh on the next pass.
    private var senders: [String: INPerson] = [:]

    func content(
        for person: NotificationPersonSnapshot,
        body: String,
        identifier: String
    ) async -> UNNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = NotificationCopy.person(person.displayName)
        content.subtitle = ""
        content.body = body
        content.sound = .default

        guard let sender = await sender(for: person), !Task.isCancelled else {
            return content
        }

        let intent = INSendMessageIntent(
            recipients: nil,
            outgoingMessageType: .outgoingMessageText,
            content: body,
            speakableGroupName: nil,
            conversationIdentifier: "relate.contact.\(person.contactID ?? "onboarding-preview")",
            serviceName: nil,
            sender: sender,
            attachments: nil
        )
        intent.setImage(sender.image, forParameterNamed: \.sender)

        let interaction = INInteraction(intent: intent, response: nil)
        interaction.direction = .incoming
        interaction.identifier = identifier

        do {
            try await interaction.donate()
            let updated = try content.updating(from: intent)
            guard let result = updated.mutableCopy() as? UNMutableNotificationContent else {
                return content
            }
            // Preserve the full name and deferred localization in the original body.
            result.title = content.title
            result.subtitle = ""
            result.body = content.body
            return result
        } catch {
            // An avatar failure must never prevent the reminder from being delivered.
            return content
        }
    }

    private func sender(for person: NotificationPersonSnapshot) async -> INPerson? {
        let key = person.contactID ?? person.displayName
        if let sender = senders[key] { return sender }

        var thumbnail = person.thumbnail
        if thumbnail == nil, let contactID = person.contactID {
            thumbnail = try? await ContactRepository.fetchThumbnailInBackground(for: contactID)
        }

        let image: INImage?
        if let thumbnail, UIImage(data: thumbnail) != nil {
            image = INImage(imageData: thumbnail)
        } else {
            image = Self.monogramImage(initials: person.initials)
        }
        guard let image else { return nil }

        var name = PersonNameComponents()
        name.givenName = person.givenName
        name.familyName = person.familyName

        let sender = INPerson(
            personHandle: INPersonHandle(value: key, type: .unknown),
            nameComponents: name,
            displayName: NotificationCopy.person(person.displayName),
            image: image,
            contactIdentifier: person.contactID,
            customIdentifier: key
        )
        senders[key] = sender
        return sender
    }

    static func monogramImage(initials: String) -> INImage? {
        let key = initials as NSString
        if let image = monograms.object(forKey: key) { return image }

        let size: CGFloat = 128
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        format.preferredRange = .standard
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format)
        let data = renderer.pngData { context in
            UIColor(RelateTheme.Colors.accent).setFill()
            context.fill(CGRect(x: 0, y: 0, width: size, height: size))
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: size * 0.34, weight: .semibold),
                .foregroundColor: UIColor(RelateTheme.Colors.onAccent)
            ]
            let text = initials as NSString
            let bounds = text.size(withAttributes: attributes)
            text.draw(
                at: CGPoint(x: (size - bounds.width) / 2, y: (size - bounds.height) / 2),
                withAttributes: attributes
            )
        }
        let image = INImage(imageData: data)
        monograms.setObject(image, forKey: key)
        return image
    }
}
