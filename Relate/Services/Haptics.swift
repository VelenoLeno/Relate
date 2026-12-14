import SwiftUI
import UIKit

enum HapticFeedback {
    case tap
    case softTap
    case selection
    case navigation
    case dismiss
    case confirm
    case success
    case completion
    case warning
    case destructive
    case error
    case celebration
}

@MainActor
enum Haptics {
    static func play(_ feedback: HapticFeedback) {
        guard SettingsStore.shared.hapticsEnabled else {
            return
        }

        switch feedback {
        case .tap:
            impact(.light, intensity: 0.30)

        case .softTap:
            impact(.soft, intensity: 0.24)

        case .selection:
            selection()

        case .navigation:
            impact(.light, intensity: 0.38)

        case .dismiss:
            impact(.soft, intensity: 0.22)

        case .confirm:
            impact(.medium, intensity: 0.58)

        case .success:
            notification(.success)

        case .completion:
            impact(.rigid, intensity: 0.68)
            after(0.10) {
                notification(.success)
            }

        case .warning:
            impact(.rigid, intensity: 0.56)
            after(0.12) {
                notification(.warning)
            }

        case .destructive:
            impact(.heavy, intensity: 1)
            after(0.14) {
                notification(.warning)
            }

        case .error:
            notification(.error)

        case .celebration:
            selection()
            after(0.12) {
                impact(.light, intensity: 0.46)
            }
            after(0.28) {
                impact(.medium, intensity: 0.68)
            }
            after(0.42) {
                notification(.success)
            }
        }
    }

    private static func impact(
        _ style: UIImpactFeedbackGenerator.FeedbackStyle,
        intensity: CGFloat
    ) {
        guard SettingsStore.shared.hapticsEnabled else {
            return
        }

        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred(intensity: intensity)
    }

    private static func selection() {
        guard SettingsStore.shared.hapticsEnabled else {
            return
        }

        let generator = UISelectionFeedbackGenerator()
        generator.prepare()
        generator.selectionChanged()
    }

    private static func notification(
        _ type: UINotificationFeedbackGenerator.FeedbackType
    ) {
        guard SettingsStore.shared.hapticsEnabled else {
            return
        }

        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(type)
    }

    private static func after(
        _ delay: TimeInterval,
        perform action: @escaping @MainActor () -> Void
    ) {
        DispatchQueue.main.asyncAfter(
            deadline: .now() + delay
        ) {
            guard SettingsStore.shared.hapticsEnabled else {
                return
            }

            action()
        }
    }
}

private struct HapticResponseModifier: ViewModifier {
    let feedback: HapticFeedback

    func body(content: Content) -> some View {
        content.simultaneousGesture(
            TapGesture().onEnded {
                Haptics.play(feedback)
            }
        )
    }
}

extension View {
    func hapticResponse(
        _ feedback: HapticFeedback = .tap
    ) -> some View {
        modifier(
            HapticResponseModifier(
                feedback: feedback
            )
        )
    }
}
