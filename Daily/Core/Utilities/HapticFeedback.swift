import CoreHaptics
import SwiftUI
import UIKit

/// Semantic tactile feedback events triggered by SwiftUI views on successful commits.
enum DailyHapticEvent: Equatable {
    case checkInSuccess
    case milestoneAchieved
    case noteSaved
}

/// Manages CoreHaptics (`CHHapticEngine`) with automatic `UIImpactFeedbackGenerator` fallback
/// so devices without CoreHaptics hardware (or Simulator) still behave safely without crashes.
@MainActor
private final class CoreHapticsManager {
    static let shared = CoreHapticsManager()

    private var engine: CHHapticEngine?
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let notificationGenerator = UINotificationFeedbackGenerator()
    private let selectionGenerator = UISelectionFeedbackGenerator()

    private init() {}

    /// Warms up `UIImpactFeedbackGenerator` and lazily prepares `CHHapticEngine` for low-latency haptics.
    func prepare() {
        mediumImpact.prepare()
        lightImpact.prepare()

        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        ensureEngineRunning()
    }

    /// Plays a celebratory two-beat CoreHaptics confirmation pattern for a successful check-in,
    /// falling back to `UIImpactFeedbackGenerator(style: .medium)` when CoreHaptics is unavailable.
    func playCheckInSuccess() {
        mediumImpact.prepare()

        let events = [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.78),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.65)
                ],
                relativeTime: 0.0
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.9)
                ],
                relativeTime: 0.085
            )
        ]

        if !playCoreHapticsPattern(events) {
            mediumImpact.impactOccurred(intensity: 0.95)
        }
    }

    /// Plays an uplifting three-beat CoreHaptics sparkle pattern for streak milestones (3, 7, 14, 30+ days),
    /// falling back to `UIImpactFeedbackGenerator(style: .heavy)` when CoreHaptics is unavailable.
    func playMilestoneAchieved() {
        let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
        heavyImpact.prepare()

        let events = [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.72),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.6)
                ],
                relativeTime: 0.0
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.9),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.8)
                ],
                relativeTime: 0.09
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0)
                ],
                relativeTime: 0.19
            )
        ]

        if !playCoreHapticsPattern(events) {
            heavyImpact.impactOccurred(intensity: 1.0)
        }
    }

    /// Plays a gentle single-tap CoreHaptics pulse for a committed note save,
    /// falling back to `UIImpactFeedbackGenerator(style: .light)` when CoreHaptics is unavailable.
    func playNoteSaved() {
        lightImpact.prepare()

        let events = [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.58),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.45)
                ],
                relativeTime: 0.0
            )
        ]

        if !playCoreHapticsPattern(events) {
            lightImpact.impactOccurred(intensity: 0.75)
        }
    }

    func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle, intensity: CGFloat = 1.0) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred(intensity: intensity)
    }

    func notification(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(type)
    }

    func selection() {
        selectionGenerator.prepare()
        selectionGenerator.selectionChanged()
    }

    @discardableResult
    private func ensureEngineRunning() -> CHHapticEngine? {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            return nil
        }

        if let existing = engine {
            do {
                try existing.start()
                return existing
            } catch {
                engine = nil
            }
        }

        do {
            let created = try CHHapticEngine()
            created.isAutoShutdownEnabled = true
            created.stoppedHandler = { [weak self] _ in
                Task { @MainActor in
                    self?.engine = nil
                }
            }
            created.resetHandler = { [weak self] in
                Task { @MainActor in
                    try? self?.engine?.start()
                }
            }
            try created.start()
            engine = created
            return created
        } catch {
            engine = nil
            return nil
        }
    }

    private func playCoreHapticsPattern(_ events: [CHHapticEvent]) -> Bool {
        guard let activeEngine = ensureEngineRunning() else {
            return false
        }
        do {
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try activeEngine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
            return true
        } catch {
            return false
        }
    }
}

@MainActor
enum HapticFeedback {
    static func prepare() {
        CoreHapticsManager.shared.prepare()
    }

    static func play(_ event: DailyHapticEvent) {
        switch event {
        case .checkInSuccess:
            checkInSuccess()
        case .milestoneAchieved:
            milestoneAchieved()
        case .noteSaved:
            noteSaved()
        }
    }

    static func checkInSuccess() {
        CoreHapticsManager.shared.playCheckInSuccess()
    }

    static func milestoneAchieved() {
        CoreHapticsManager.shared.playMilestoneAchieved()
    }

    static func noteSaved() {
        CoreHapticsManager.shared.playNoteSaved()
    }

    static func impact(
        _ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium,
        intensity: CGFloat = 1.0
    ) {
        CoreHapticsManager.shared.impact(style, intensity: intensity)
    }

    static func success() {
        CoreHapticsManager.shared.notification(.success)
    }

    static func warning() {
        CoreHapticsManager.shared.notification(.warning)
    }

    static func error() {
        CoreHapticsManager.shared.notification(.error)
    }

    static func selection() {
        CoreHapticsManager.shared.selection()
    }
}

/// SwiftUI view modifier preparing CoreHaptics / UIImpactFeedbackGenerator on appear and foreground,
/// and firing tactile feedback whenever `trigger` changes while active.
private struct DailyHapticFeedbackModifier<Trigger: Equatable>: ViewModifier {
    let event: DailyHapticEvent
    let trigger: Trigger

    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onAppear {
                HapticFeedback.prepare()
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    HapticFeedback.prepare()
                }
            }
            .onChange(of: trigger) { _, _ in
                guard scenePhase == .active else { return }
                HapticFeedback.play(event)
            }
    }
}

extension View {
    func dailyHapticFeedback<Trigger: Equatable>(
        _ event: DailyHapticEvent,
        trigger: Trigger
    ) -> some View {
        modifier(DailyHapticFeedbackModifier(event: event, trigger: trigger))
    }
}
