import ActivityKit
import Foundation

/// A running feed or sleep timer, shown on the lock screen and in the Dynamic Island.
struct TimerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Seconds counted so far, excluding the segment running now.
        var accumulatedSeconds: Double
        /// When the running segment started; nil while paused.
        var runningSince: Date?
        /// Breastfeeding only.
        var activeSide: BreastSide?
        var lastSide: BreastSide?

        var isPaused: Bool { runningSince == nil }

        /// A start date that makes `Text(timerInterval:)` show the total elapsed time.
        var timerStart: Date {
            (runningSince ?? Date()).addingTimeInterval(-accumulatedSeconds)
        }
    }

    var eventID: String
    var babyID: String
    var babyName: String
    var kind: EventKind
}
