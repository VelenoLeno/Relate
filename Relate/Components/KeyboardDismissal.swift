import SwiftUI
import UIKit

@MainActor
enum KeyboardDismissal {
    static func dismiss() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}

/// While the keyboard is visible, the first tap outside a presented editor
/// only resigns the current input. Once the keyboard is gone, the sheet keeps
/// its normal interactive dismissal behavior.
private struct KeyboardProtectedPresentationModifier: ViewModifier {
    @State private var isKeyboardVisible = false

    func body(content: Content) -> some View {
        content
            .interactiveDismissDisabled(isKeyboardVisible)
            .onReceive(
                NotificationCenter.default.publisher(
                    for: UIResponder.keyboardWillShowNotification
                )
            ) { _ in
                isKeyboardVisible = true
            }
            .onReceive(
                NotificationCenter.default.publisher(
                    for: UIResponder.keyboardWillHideNotification
                )
            ) { _ in
                isKeyboardVisible = false
            }
    }
}

extension View {
    func protectsPresentationWhileKeyboardIsVisible() -> some View {
        modifier(KeyboardProtectedPresentationModifier())
    }
}

/// Installs one non-blocking tap recognizer on the active app window.
/// Taps inside a text input keep normal focus behavior; every other tap
/// dismisses the current keyboard without swallowing the tapped control.
struct KeyboardDismissalInstaller: UIViewRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> InstallerView {
        let view = InstallerView()
        view.coordinator = context.coordinator
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: InstallerView, context: Context) {
        context.coordinator.attach(to: uiView.window)
    }

    static func dismantleUIView(
        _ uiView: InstallerView,
        coordinator: Coordinator
    ) {
        coordinator.detach()
    }

    final class InstallerView: UIView {
        weak var coordinator: Coordinator?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            coordinator?.attach(to: window)
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private weak var attachedWindow: UIWindow?

        private lazy var tapRecognizer: UITapGestureRecognizer = {
            let recognizer = UITapGestureRecognizer(
                target: self,
                action: #selector(handleTap)
            )
            recognizer.cancelsTouchesInView = false
            recognizer.delegate = self
            return recognizer
        }()

        func attach(to window: UIWindow?) {
            guard attachedWindow !== window else {
                return
            }

            detach()

            guard let window else {
                return
            }

            window.addGestureRecognizer(tapRecognizer)
            attachedWindow = window
        }

        func detach() {
            attachedWindow?.removeGestureRecognizer(tapRecognizer)
            attachedWindow = nil
        }

        @objc private func handleTap() {
            attachedWindow?.endEditing(true)
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldReceive touch: UITouch
        ) -> Bool {
            !isInsideTextInput(touch.view)
        }

        private func isInsideTextInput(_ touchedView: UIView?) -> Bool {
            var currentView = touchedView

            while let view = currentView {
                if view is UITextField || view is UITextView {
                    return true
                }

                currentView = view.superview
            }

            return false
        }
    }
}
