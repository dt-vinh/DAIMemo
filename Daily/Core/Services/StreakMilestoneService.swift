import Foundation

/// Milestone achievement payload emitted when an active check-in reaches a milestone streak day.
struct StreakMilestoneEvent: Equatable, Sendable {
    let milestone: Int
    let previousStreak: Int
    let newStreak: Int
}

/// Pure, deterministic streak milestone rules shared by TodayViewModel and unit tests.
enum StreakMilestoneService {
    /// Core habit milestones celebrated with subtle pulse + confetti (plus every 100-day mark beyond 100).
    static let standardMilestones: [Int] = [3, 7, 14, 21, 30, 50, 100, 180, 365]

    static func isMilestone(_ streak: Int) -> Bool {
        guard streak >= 3 else { return false }
        if standardMilestones.contains(streak) {
            return true
        }
        return streak > 100 && streak.isMultiple(of: 100)
    }

    static func nextMilestone(after streak: Int) -> Int {
        if let upcoming = standardMilestones.first(where: { $0 > streak }) {
            return upcoming
        }
        return ((streak / 100) + 1) * 100
    }

    /// Emits a milestone event only when a real check-in strictly advances the streak onto a milestone day.
    static func detectMilestone(
        previousStreak: Int,
        newStreak: Int,
        didJustCheckIn: Bool
    ) -> StreakMilestoneEvent? {
        guard didJustCheckIn, newStreak > previousStreak, isMilestone(newStreak) else {
            return nil
        }
        return StreakMilestoneEvent(
            milestone: newStreak,
            previousStreak: previousStreak,
            newStreak: newStreak
        )
    }
}
