import SwiftUI

/// Deterministic, Apple-native Canvas confetti burst displayed briefly on Today when a streak milestone is reached.
/// Automatically skips particle motion when `accessibilityReduceMotion` is enabled.
struct StreakConfettiView: View {
    let trigger: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startDate: Date?

    private static let duration: TimeInterval = 1.95

    private struct Particle {
        let angle: Double
        let speed: Double
        let spinSpeed: Double
        let width: CGFloat
        let height: CGFloat
        let isCircle: Bool
        let color: Color
        let driftX: Double
        let delay: Double
    }

    private static let palette: [Color] = [
        Color(red: 22 / 255, green: 120 / 255, blue: 84 / 255),   // Daily emerald
        Color(red: 34 / 255, green: 160 / 255, blue: 107 / 255),  // Bright mint
        Color(red: 217 / 255, green: 119 / 255, blue: 6 / 255),   // Warm amber
        Color(red: 245 / 255, green: 158 / 255, blue: 11 / 255),  // Soft gold
        Color(red: 110 / 255, green: 231 / 255, blue: 183 / 255), // Sage mint
        Color(red: 224 / 255, green: 109 / 255, blue: 83 / 255)   // Subtle coral
    ]

    private static let particles: [Particle] = (0..<28).map { index in
        // Deterministic spread radiating gently from the upper-right streak badge area
        let fraction = Double(index) / 28.0
        let spreadAngle = (-Double.pi * 0.92) + fraction * (Double.pi * 0.84)
        let speed = 135.0 + Double((index * 37) % 140)
        let spin = (index.isMultiple(of: 2) ? 1.0 : -1.0) * (3.2 + Double((index * 19) % 5))
        let isCircle = index % 4 == 0
        let width: CGFloat = isCircle ? 6.0 : CGFloat(5 + (index % 4))
        let height: CGFloat = isCircle ? 6.0 : CGFloat(9 + ((index * 3) % 5))
        let driftX = Double(((index * 23) % 41) - 20)
        let delay = Double(index % 5) * 0.028

        return Particle(
            angle: spreadAngle,
            speed: speed,
            spinSpeed: spin,
            width: width,
            height: height,
            isCircle: isCircle,
            color: palette[index % palette.count],
            driftX: driftX,
            delay: delay
        )
    }

    var body: some View {
        Group {
            if !reduceMotion, let startDate {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { context in
                    let elapsed = context.date.timeIntervalSince(startDate)
                    Canvas { graphicsContext, size in
                        guard elapsed >= 0, elapsed <= Self.duration else { return }

                        // Emit from the upper-right streak counter region
                        let origin = CGPoint(x: size.width * 0.78, y: 76)

                        for particle in Self.particles {
                            let t = elapsed - particle.delay
                            guard t > 0 else { continue }
                            let normalized = min(t / (Self.duration - particle.delay), 1.0)
                            let drag = 1.0 - 0.35 * normalized
                            let vx = cos(particle.angle) * particle.speed * drag + particle.driftX
                            let vy = sin(particle.angle) * particle.speed * drag
                            let gravity = 320.0

                            let x = origin.x + vx * t
                            let y = origin.y + vy * t + 0.5 * gravity * t * t
                            let opacity = normalized < 0.72
                                ? 1.0
                                : max(0.0, 1.0 - (normalized - 0.72) / 0.28)

                            var particleContext = graphicsContext
                            particleContext.opacity = opacity
                            particleContext.translateBy(x: x, y: y)
                            particleContext.rotate(by: .radians(particle.spinSpeed * t))

                            let rect = CGRect(
                                x: -particle.width / 2,
                                y: -particle.height / 2,
                                width: particle.width,
                                height: particle.height
                            )
                            let path = particle.isCircle
                                ? Path(ellipseIn: rect)
                                : Path(roundedRect: rect, cornerRadius: 2)
                            particleContext.fill(path, with: .color(particle.color))
                        }
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .onChange(of: trigger) { _, newValue in
            guard newValue > 0, !reduceMotion else { return }
            let emissionStart = Date()
            startDate = emissionStart

            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64((Self.duration + 0.1) * 1_000_000_000))
                if startDate == emissionStart {
                    startDate = nil
                }
            }
        }
    }
}
