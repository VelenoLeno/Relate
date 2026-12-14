import Foundation
import UserNotifications

private struct NotificationTodoSnapshot: Sendable {
    let id: String
    let title: String
    let reminderDate: Date?
}

private struct NotificationImportantDateSnapshot: Sendable {
    let id: String
    let title: String
    let date: Date
}

private struct NotificationContactSnapshot: Sendable {
    let id: String
    let person: NotificationPersonSnapshot
    let todos: [NotificationTodoSnapshot]
    let importantDates: [NotificationImportantDateSnapshot]
}

private actor NotificationSchedulingWorker {
    private var generation = UUID()
    private let center =
        UNUserNotificationCenter.current()

    func synchronize(
        with contacts:
            [NotificationContactSnapshot]
    ) async {
        let generation = UUID()
        self.generation = generation
        center.removePendingNotificationRequests(
            withIdentifiers: ["relate.daily-summary"]
        )

        center.removeDeliveredNotifications(
            withIdentifiers: ["relate.daily-summary"]
        )

        let settings =
            await center.notificationSettings()

        guard
            settings.authorizationStatus
                == .authorized
            ||
            settings.authorizationStatus
                == .provisional
        else {
            return
        }

        let builder = await NotificationContentBuilder()
        guard self.generation == generation, !Task.isCancelled else { return }

        await scheduleTodoReminders(for: contacts, builder: builder, generation: generation)
        guard self.generation == generation, !Task.isCancelled else { return }
        await scheduleImportantDates(for: contacts, builder: builder, generation: generation)
    }

    private func scheduleTodoReminders(
        for contacts: [NotificationContactSnapshot],
        builder: NotificationContentBuilder,
        generation: UUID
    ) async {
        let pending =
            await center.pendingNotificationRequests()

        let old =
            pending
                .map(\.identifier)
                .filter {
                    $0.hasPrefix(
                        "relate.todo."
                    )
                }

        guard self.generation == generation, !Task.isCancelled else { return }
        center.removePendingNotificationRequests(
            withIdentifiers: old
        )

        var scheduled = 0

        for contact in contacts {
            for todo in contact.todos {
                guard
                    scheduled < 48,
                    let date =
                        todo.reminderDate,
                    date > .now
                else {
                    continue
                }

                let id = "relate.todo.\(contact.id).\(todo.id)"
                let content = await builder.content(
                    for: contact.person,
                    body: NotificationCopy.reminder(todo.title),
                    identifier: id
                )
                guard self.generation == generation, !Task.isCancelled else { return }

                let parts =
                    Calendar.current.dateComponents(
                        [
                            .year,
                            .month,
                            .day,
                            .hour,
                            .minute
                        ],
                        from: date
                    )

                let request =
                    UNNotificationRequest(
                        identifier: id,
                        content: content,
                        trigger:
                            UNCalendarNotificationTrigger(
                                dateMatching:
                                    parts,
                                repeats:
                                    false
                            )
                    )

                try? await center.add(
                    request
                )

                guard self.generation == generation, !Task.isCancelled else { return }
                scheduled += 1
            }
        }
    }

    private func scheduleImportantDates(
        for contacts: [NotificationContactSnapshot],
        builder: NotificationContentBuilder,
        generation: UUID
    ) async {
        let pending = await center.pendingNotificationRequests()
        let old = pending
            .map(\.identifier)
            .filter { $0.hasPrefix("relate.date.") }

        guard self.generation == generation, !Task.isCancelled else { return }
        center.removePendingNotificationRequests(withIdentifiers: old)

        var scheduled = 0

        for contact in contacts {
            for item in contact.importantDates {
                guard scheduled < 16 else {
                    return
                }

                if item.date > .now {
                    let id = "relate.date.\(contact.id).\(item.id).day"
                    let dayContent = await builder.content(
                        for: contact.person,
                        body: NotificationCopy.importantDate(title: item.title, isBirthday: item.id == "birthday", inAdvance: false),
                        identifier: id
                    )
                    guard self.generation == generation, !Task.isCancelled else { return }

                    let dayComponents = Calendar.current.dateComponents(
                        [.year, .month, .day, .hour, .minute],
                        from: item.date
                    )

                    let dayRequest = UNNotificationRequest(
                        identifier: id,
                        content: dayContent,
                        trigger: UNCalendarNotificationTrigger(
                            dateMatching: dayComponents,
                            repeats: false
                        )
                    )

                    try? await center.add(dayRequest)
                    guard self.generation == generation, !Task.isCancelled else { return }
                    scheduled += 1
                }

                guard
                    scheduled < 16,
                    let advanceDate = Calendar.current.date(
                        byAdding: .day,
                        value: -3,
                        to: item.date
                    ),
                    advanceDate > .now
                else {
                    continue
                }

                let id = "relate.date.\(contact.id).\(item.id).advance"
                let advanceContent = await builder.content(
                    for: contact.person,
                    body: NotificationCopy.importantDate(title: item.title, isBirthday: item.id == "birthday", inAdvance: true),
                    identifier: id
                )
                guard self.generation == generation, !Task.isCancelled else { return }

                let advanceComponents = Calendar.current.dateComponents(
                    [.year, .month, .day, .hour, .minute],
                    from: advanceDate
                )

                let advanceRequest = UNNotificationRequest(
                    identifier: id,
                    content: advanceContent,
                    trigger: UNCalendarNotificationTrigger(
                        dateMatching: advanceComponents,
                        repeats: false
                    )
                )

                try? await center.add(advanceRequest)
                guard self.generation == generation, !Task.isCancelled else { return }
                scheduled += 1
            }
        }
    }
}

@MainActor
final class NotificationScheduler:
    NSObject,
    ObservableObject,
    UNUserNotificationCenterDelegate {

    static let shared =
        NotificationScheduler()

    @Published private(set)
    var isAuthorized = false

    @Published private(set)
    var authorizationStatus: UNAuthorizationStatus = .notDetermined

    @Published private(set)
    var statusText =
        String(localized: "notifications.status.not_enabled")

    private let center =
        UNUserNotificationCenter.current()

    private let notificationIconRevision = 2

    private let notificationIconRevisionKey =
        "relate.notifications.iconRevision"

    private let onboardingPreviewIdentifier =
        "relate.onboarding.preview"

    private let worker =
        NotificationSchedulingWorker()

    private var latestSnapshot:
        [NotificationContactSnapshot] = []

    private var synchronizationTask:
        Task<Void, Never>?

    private override init() {
        super.init()
        center.delegate = self
        migrateDeliveredNotificationIconIfNeeded()
    }

    private func migrateDeliveredNotificationIconIfNeeded() {
        let defaults = UserDefaults.standard

        guard defaults.integer(forKey: notificationIconRevisionKey)
                < notificationIconRevision
        else {
            return
        }

        // A delivered notification keeps the icon snapshot it received from
        // iOS. Remove only those stale banners once so every new delivery uses
        // the current app icon; pending reminders remain scheduled.
        center.removeAllDeliveredNotifications()
        defaults.set(notificationIconRevision, forKey: notificationIconRevisionKey)
    }

    func refreshAuthorization() async {
        let settings =
            await center.notificationSettings()

        authorizationStatus = settings.authorizationStatus

        isAuthorized =
            settings.authorizationStatus
                == .authorized
            ||
            settings.authorizationStatus
                == .provisional
            ||
            settings.authorizationStatus
                == .ephemeral

        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            statusText = String(localized: "notifications.status.enabled")
        case .denied:
            statusText = String(localized: "notifications.status.disabled")
        case .notDetermined:
            statusText = String(localized: "notifications.status.not_enabled")
        @unknown default:
            statusText = String(localized: "notifications.status.unknown")
        }
    }

    func requestAndSchedule() async {
        do {
            isAuthorized =
                try await center.requestAuthorization(
                    options: [
                        .alert,
                        .sound,
                        .badge
                    ]
                )

            if isAuthorized {
                let snapshot =
                    latestSnapshot

                Task {
                    await worker.synchronize(
                        with: snapshot
                    )
                }
            }

        } catch {
            isAuthorized = false
        }

        await refreshAuthorization()
    }

    func scheduleOnboardingPreview(
        contact: RelationshipContact?,
        contactName: String,
        reminderTitle: String,
        delay: TimeInterval = 3
    ) async -> Bool {
        await refreshAuthorization()

        guard isAuthorized else {
            return false
        }

        cancelOnboardingPreview()

        let content = await NotificationContentBuilder().content(
            for: NotificationPersonSnapshot(contact: contact, fallbackName: contactName),
            body: NotificationCopy.reminder(reminderTitle),
            identifier: onboardingPreviewIdentifier
        )
        guard !Task.isCancelled else { return false }

        let request = UNNotificationRequest(
            identifier: onboardingPreviewIdentifier,
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(
                timeInterval: max(1, delay),
                repeats: false
            )
        )

        do {
            try await center.add(request)
            return true
        } catch {
            return false
        }
    }

    func cancelOnboardingPreview() {
        center.removePendingNotificationRequests(
            withIdentifiers: [onboardingPreviewIdentifier]
        )
        center.removeDeliveredNotifications(
            withIdentifiers: [onboardingPreviewIdentifier]
        )
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func scheduleSynchronization(
        with contacts:
            [RelationshipContact]
    ) {
        latestSnapshot =
            contacts.map { contact in
                NotificationContactSnapshot(
                    id:
                        contact.id,
                    person:
                        NotificationPersonSnapshot(contact: contact),
                    todos:
                        contact.metadata
                            .activeTodos
                            .map { todo in
                                NotificationTodoSnapshot(
                                    id:
                                        todo.id.uuidString,
                                    title:
                                        todo.title,
                                    reminderDate:
                                        todo.reminderDate
                                )
                            },
                    importantDates:
                        importantDateSnapshots(for: contact)
                )
            }

        synchronizationTask?
            .cancel()

        let snapshot =
            latestSnapshot

        synchronizationTask =
            Task {
                do {
                    try await Task.sleep(
                        for: .milliseconds(300)
                    )

                    guard !Task.isCancelled else {
                        return
                    }

                    await worker.synchronize(
                        with: snapshot
                    )

                } catch {
                    return
                }
            }
    }

    private func importantDateSnapshots(
        for contact: RelationshipContact
    ) -> [NotificationImportantDateSnapshot] {
        let savedDates: [NotificationImportantDateSnapshot] =
            contact.metadata.importantDates.compactMap { item -> NotificationImportantDateSnapshot? in
            guard let date = item.nextOccurrence() else {
                return nil
            }

            return NotificationImportantDateSnapshot(
                id: item.id.uuidString,
                title: item.title,
                date: date
            )
        }

        var result = savedDates

        if let birthday = nextBirthday(from: contact.birthday) {
            result.append(
                NotificationImportantDateSnapshot(
                    id: "birthday",
                    title: String(localized: "important_dates.birthday"),
                    date: birthday
                )
            )
        }

        return result.sorted { $0.date < $1.date }
    }
}
