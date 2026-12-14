import SwiftUI
import UIKit

struct EmotionalTankDraft {
    var level: Double?
}

enum EmotionalTankAppearance {
    private static let anchors: [(red: Double, green: Double, blue: Double)] = [
        (1, 59.0 / 255, 48.0 / 255),
        (1, 204.0 / 255, 0),
        (52.0 / 255, 199.0 / 255, 89.0 / 255)
    ]

    static func uiColor(for level: Double?) -> UIColor {
        guard let level, level.isFinite else {
            return UIColor(white: 0.58, alpha: 1)
        }

        let position = min(max(level, 0), 1) * 2
        let index = min(Int(position), 1)
        let fraction = position - Double(index)
        let start = anchors[index]
        let end = anchors[index + 1]

        return UIColor(
            red: start.red + (end.red - start.red) * fraction,
            green: start.green + (end.green - start.green) * fraction,
            blue: start.blue + (end.blue - start.blue) * fraction,
            alpha: 1
        )
    }

    static func color(for level: Double?) -> Color {
        Color(uiColor: uiColor(for: level))
    }

    static func accessibilityValue(for level: Double?) -> String {
        guard let level, level.isFinite else {
            return String(localized: "emotional_tank.unset")
        }
        return String(localized: "emotional_tank.percentage", defaultValue: "\(Int((min(max(level, 0), 1) * 100).rounded())) percent")
    }
}

/// Keeps native slider tracking, keyboard input and accessibility with a full-color track.
struct EmotionalTankSlider: UIViewRepresentable {
    @Environment(\.isEnabled) private var isEnabled

    let level: Double?
    let onChange: (Double) -> Void
    let onCommit: () -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> EmotionalTankNativeSlider {
        let slider = EmotionalTankNativeSlider()
        slider.minimumValue = 0
        slider.maximumValue = 1
        slider.isContinuous = true
        slider.accessibilityLabel = String(localized: "emotional_tank.title")
        slider.accessibilityIdentifier = "emotionalTankSlider"
        slider.accessibilityHint = String(localized: "emotional_tank.slider_hint")
        slider.semanticContentAttribute = .forceLeftToRight
        slider.addTarget(context.coordinator, action: #selector(Coordinator.started(_:)), for: .touchDown)
        slider.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
        slider.addTarget(context.coordinator, action: #selector(Coordinator.ended(_:)), for: [.touchUpInside, .touchUpOutside])
        slider.addTarget(context.coordinator, action: #selector(Coordinator.cancelled(_:)), for: .touchCancel)
        slider.onAccessibilityChange = { [weak coordinator = context.coordinator] value in
            coordinator?.parent.onChange(value)
            coordinator?.parent.onCommit()
        }
        return slider
    }

    func updateUIView(_ slider: EmotionalTankNativeSlider, context: Context) {
        context.coordinator.parent = self
        slider.isEnabled = isEnabled
        if !slider.isTracking {
            slider.setValue(Float(level ?? 0.5), animated: false)
        }
        slider.thumbTintColor = EmotionalTankAppearance.uiColor(for: level)
        slider.accessibilityValue = EmotionalTankAppearance.accessibilityValue(for: level)
    }

    final class Coordinator: NSObject {
        var parent: EmotionalTankSlider
        private var isDragging = false

        init(parent: EmotionalTankSlider) {
            self.parent = parent
        }

        @objc func started(_ slider: UISlider) {
            isDragging = true
            parent.onChange(Double(slider.value))
        }

        @objc func changed(_ slider: UISlider) {
            parent.onChange(Double(slider.value))
            if !isDragging {
                parent.onCommit()
            }
        }

        @objc func ended(_ slider: UISlider) {
            isDragging = false
            parent.onChange(Double(slider.value))
            parent.onCommit()
        }

        @objc func cancelled(_ slider: UISlider) {
            isDragging = false
            parent.onCancel()
        }
    }
}

final class EmotionalTankNativeSlider: UISlider {
    var onAccessibilityChange: ((Double) -> Void)?

    private let gradient = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        let clearTrack = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 6))
            .image { _ in }
            .resizableImage(withCapInsets: .zero)
        setMinimumTrackImage(clearTrack, for: .normal)
        setMaximumTrackImage(clearTrack, for: .normal)
        setMinimumTrackImage(clearTrack, for: .disabled)
        setMaximumTrackImage(clearTrack, for: .disabled)
        gradient.colors = [0.0, 0.5, 1.0].map {
            EmotionalTankAppearance.uiColor(for: $0).cgColor
        }
        gradient.locations = [0, 0.5, 1]
        gradient.startPoint = CGPoint(x: 0, y: 0.5)
        gradient.endPoint = CGPoint(x: 1, y: 0.5)
        gradient.cornerRadius = 3
        layer.insertSublayer(gradient, at: 0)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let track = trackRect(forBounds: bounds)
        let start = thumbRect(forBounds: bounds, trackRect: track, value: minimumValue).midX
        let end = thumbRect(forBounds: bounds, trackRect: track, value: maximumValue).midX
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.frame = CGRect(x: start, y: track.midY - 3, width: max(end - start, 0), height: 6)
        CATransaction.commit()
    }

    override func accessibilityIncrement() {
        adjustAccessibly(by: 0.05)
    }

    override func accessibilityDecrement() {
        adjustAccessibly(by: -0.05)
    }

    private func adjustAccessibly(by amount: Float) {
        guard isEnabled else { return }
        setValue(min(max(value + amount, minimumValue), maximumValue), animated: false)
        accessibilityValue = EmotionalTankAppearance.accessibilityValue(for: Double(value))
        onAccessibilityChange?(Double(value))
    }
}
