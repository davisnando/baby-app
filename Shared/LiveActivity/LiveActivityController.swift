import ActivityKit
import Foundation

/// Keeps one Live Activity per running timer (breastfeed or sleep) in step with the data.
@MainActor
final class LiveActivityController {
    static let shared = LiveActivityController()

    private var syncTask: Task<Void, Never>?

    /// Starts, updates or ends Live Activities to match the running timers.
    func sync() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let running = Tracker.shared.runningEvents()
        let wanted: [String: (TimerActivityAttributes, TimerActivityAttributes.ContentState)] =
            Dictionary(uniqueKeysWithValues: running.compactMap { event -> (String, (TimerActivityAttributes, TimerActivityAttributes.ContentState))? in
                guard let id = event.id?.uuidString, let baby = event.baby else { return nil }
                let attrs = TimerActivityAttributes(
                    eventID: id,
                    babyID: baby.uuid.uuidString,
                    babyName: baby.displayName,
                    kind: event.eventKind
                )
                return (id, (attrs, Self.state(for: event)))
            })

        syncTask?.cancel()
        syncTask = Task {
            var existing = Set<String>()
            for activity in Activity<TimerActivityAttributes>.activities {
                let id = activity.attributes.eventID
                if let state = wanted[id]?.1 {
                    existing.insert(id)
                    if activity.content.state != state {
                        await activity.update(ActivityContent(state: state, staleDate: nil))
                    }
                } else {
                    await activity.end(nil, dismissalPolicy: .immediate)
                }
            }
            for (id, entry) in wanted where !existing.contains(id) {
                // Fails quietly when the app is in the background; the next sync in the foreground retries.
                _ = try? Activity.request(attributes: entry.0, content: ActivityContent(state: entry.1, staleDate: nil))
            }
        }
    }

    static func state(for event: Event) -> TimerActivityAttributes.ContentState {
        switch event.eventKind {
        case .breastFeed:
            return .init(
                accumulatedSeconds: event.leftSeconds + event.rightSeconds,
                runningSince: event.breastActiveSide == nil ? nil : event.activeSideSince,
                activeSide: event.breastActiveSide,
                lastSide: event.breastLastSide
            )
        default:
            return .init(accumulatedSeconds: 0, runningSince: event.start, activeSide: nil, lastSide: nil)
        }
    }
}
