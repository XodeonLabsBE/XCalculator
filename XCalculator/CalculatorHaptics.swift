import SwiftUI
import UIKit

@MainActor
final class CalculatorHaptics: ObservableObject {
    enum Event {
        case digit, decimal, operation, function, backspace, clear, memory
        case selection, mode, restore, copied, result, rejected, error
    }

    enum Strength: String, CaseIterable {
        case light, normal, strong

        var title: String {
            switch self {
            case .light: "Douce"
            case .normal: "Normale"
            case .strong: "Forte"
            }
        }

        var intensity: CGFloat {
            switch self {
            case .light: 0.4
            case .normal: 0.75
            case .strong: 1
            }
        }
    }

    private static let enabledKey = "xcalculator.haptics"
    private static let strengthKey = "xcalculator.hapticStrength"

    @Published var enabled: Bool {
        didSet {
            UserDefaults.standard.set(enabled, forKey: Self.enabledKey)
            if enabled { play(.digit) }
        }
    }
    @Published var strength: Strength {
        didSet {
            UserDefaults.standard.set(strength.rawValue, forKey: Self.strengthKey)
            play(.digit)
        }
    }

    // Keep the generators warm between consecutive key taps.
    private lazy var light = UIImpactFeedbackGenerator(style: .light)
    private lazy var medium = UIImpactFeedbackGenerator(style: .medium)
    private lazy var heavy = UIImpactFeedbackGenerator(style: .heavy)
    private lazy var rigid = UIImpactFeedbackGenerator(style: .rigid)
    private lazy var soft = UIImpactFeedbackGenerator(style: .soft)
    private lazy var selection = UISelectionFeedbackGenerator()
    private lazy var notification = UINotificationFeedbackGenerator()

    init() {
        let defaults = UserDefaults.standard
        enabled = defaults.object(forKey: Self.enabledKey) as? Bool ?? true
        strength = Strength(rawValue: defaults.string(forKey: Self.strengthKey) ?? "") ?? .normal
    }

    func play(_ event: Event) {
        guard enabled else { return }
        switch event {
        case .digit:
            switch strength {
            case .light: impact(soft)
            case .normal: impact(light)
            case .strong: impact(medium)
            }
        case .decimal: impact(soft, weight: 0.75)
        case .operation: impact(strength == .light ? light : rigid)
        case .function: impact(strength == .strong ? heavy : medium, weight: 0.85)
        case .backspace: impact(rigid, weight: 0.55)
        case .clear: impact(strength == .light ? medium : heavy)
        case .memory: impact(soft)
        case .selection: selection.selectionChanged()
        case .mode, .restore: impact(medium)
        case .copied, .result: notification.notificationOccurred(.success)
        case .rejected: notification.notificationOccurred(.warning)
        case .error: notification.notificationOccurred(.error)
        }
    }

    private func impact(_ generator: UIImpactFeedbackGenerator, weight: CGFloat = 1) {
        generator.impactOccurred(intensity: strength.intensity * weight)
        generator.prepare()
    }
}
