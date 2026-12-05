import ActivityKit
import WidgetKit
import SwiftUI
import AppIntents

/// Lock screen and Dynamic Island view of a running feed or sleep timer.
struct TimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            LockScreenTimerView(attributes: context.attributes, state: context.state)
                .padding(16)
                .activityBackgroundTint(Color.black.opacity(0.75))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let color = Color.kind(context.attributes.kind)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(title(context.attributes, context.state), systemImage: context.attributes.kind.symbol)
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(color)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    TimerText(state: context.state)
                        .font(.system(.title3, design: .rounded).weight(.bold).monospacedDigit())
                        .multilineTextAlignment(.trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    TimerButtons(attributes: context.attributes, state: context.state)
                }
            } compactLeading: {
                Image(systemName: context.attributes.kind.symbol).foregroundStyle(color)
            } compactTrailing: {
                TimerText(state: context.state)
                    .font(.system(.caption, design: .rounded).weight(.semibold).monospacedDigit())
                    .frame(maxWidth: 52)
            } minimal: {
                Image(systemName: context.attributes.kind.symbol).foregroundStyle(color)
            }
        }
    }
}

private func title(_ attributes: TimerActivityAttributes, _ state: TimerActivityAttributes.ContentState) -> String {
    switch attributes.kind {
    case .breastFeed:
        if state.isPaused { return L("timer.paused") }
        return state.activeSide?.title ?? EventKind.breastFeed.title
    default:
        return attributes.kind.title
    }
}

struct TimerText: View {
    let state: TimerActivityAttributes.ContentState

    var body: some View {
        if state.isPaused {
            Text(Fmt.clock(state.accumulatedSeconds))
        } else {
            Text(timerInterval: state.timerStart...Date.distantFuture, countsDown: false)
        }
    }
}

struct LockScreenTimerView: View {
    let attributes: TimerActivityAttributes
    let state: TimerActivityAttributes.ContentState

    var body: some View {
        let color = Color.kind(attributes.kind)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: attributes.kind.symbol).foregroundStyle(color)
                Text("\(attributes.babyName) · \(title(attributes, state))")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
                TimerText(state: state)
                    .font(.system(.title2, design: .rounded).weight(.bold).monospacedDigit())
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 120, alignment: .trailing)
            }
            TimerButtons(attributes: attributes, state: state)
        }
    }
}

struct TimerButtons: View {
    let attributes: TimerActivityAttributes
    let state: TimerActivityAttributes.ContentState

    var body: some View {
        let color = Color.kind(attributes.kind)
        HStack(spacing: 8) {
            switch attributes.kind {
            case .breastFeed:
                Button(intent: SwitchSideIntent(babyID: attributes.babyID)) {
                    WidgetButtonLabel(title: L("feed.switchShort"), color: color)
                }
                Button(intent: PauseFeedIntent(babyID: attributes.babyID)) {
                    WidgetButtonLabel(title: state.isPaused ? L("timer.resume") : L("timer.pause"), color: color)
                }
                Button(intent: StopFeedIntent(babyID: attributes.babyID)) {
                    WidgetButtonLabel(title: L("timer.stop"), color: color, filled: true)
                }
            default:
                Button(intent: ToggleSleepIntent(babyID: attributes.babyID)) {
                    WidgetButtonLabel(title: L("sleep.wakeUp"), color: color, filled: true)
                }
            }
        }
        .buttonStyle(.plain)
    }
}
