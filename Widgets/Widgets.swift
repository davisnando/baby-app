import WidgetKit
import SwiftUI
import AppIntents

@main
struct NurseNapWidgetBundle: WidgetBundle {
    var body: some Widget {
        FeedingWidget()
        SleepWidget()
        DiaperWidget()
        TodaySummaryWidget()
        TimerLiveActivity()
    }
}

// MARK: - Feeding

struct FeedingWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "FeedingWidget", intent: SelectBabyIntent.self, provider: BabyProvider()) { entry in
            FeedingWidgetView(snapshot: entry.snapshot)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName(L("widget.feeding.name"))
        .description(L("widget.feeding.description"))
        .supportedFamilies([.systemSmall])
    }
}

struct FeedingWidgetView: View {
    let snapshot: BabySnapshot

    var body: some View {
        if !snapshot.hasBaby {
            NoBabyView()
        } else if snapshot.feedRunning {
            running
        } else {
            idle
        }
    }

    private var idle: some View {
        VStack(alignment: .leading, spacing: 6) {
            WidgetHeader(kind: .breastFeed, title: L("widget.lastFeed"))
            if let last = snapshot.lastFeed {
                Text(last, style: .relative)
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            } else {
                Text(L("feed.none")).font(.system(.subheadline, design: .rounded))
            }
            if let next = snapshot.nextSide {
                Text(L("feed.next %@", next.title))
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(Color.kind(.breastFeed))
            }
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                Button(intent: StartFeedIntent(side: .left, babyID: snapshot.babyID)) {
                    WidgetButtonLabel(title: BreastSide.left.short, color: .kind(.breastFeed), filled: snapshot.nextSide == .left)
                }
                Button(intent: StartFeedIntent(side: .right, babyID: snapshot.babyID)) {
                    WidgetButtonLabel(title: BreastSide.right.short, color: .kind(.breastFeed), filled: snapshot.nextSide == .right)
                }
                Link(destination: deepLink(.bottle, babyID: snapshot.babyID)) {
                    Image(systemName: EventKind.bottle.symbol)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .foregroundStyle(Color.kind(.bottle))
                        .background(Color.kind(.bottle).opacity(0.18), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .accessibilityLabel(EventKind.bottle.title)
            }
            .buttonStyle(.plain)
        }
    }

    private var running: some View {
        VStack(alignment: .leading, spacing: 6) {
            WidgetHeader(kind: .breastFeed, title: snapshot.feedPaused ? L("timer.paused") : (snapshot.feedSide?.title ?? ""))
            if snapshot.feedPaused {
                Text(Fmt.clock(snapshot.feedElapsed))
                    .font(.system(.title, design: .rounded).weight(.bold).monospacedDigit())
            } else if let start = snapshot.feedTimerStart {
                Text(timerInterval: start...Date.distantFuture, countsDown: false)
                    .font(.system(.title, design: .rounded).weight(.bold).monospacedDigit())
            }
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                Button(intent: SwitchSideIntent(babyID: snapshot.babyID)) {
                    WidgetButtonLabel(title: L("feed.switchShort"), color: .kind(.breastFeed))
                }
                Button(intent: StopFeedIntent(babyID: snapshot.babyID)) {
                    WidgetButtonLabel(title: L("timer.stop"), color: .kind(.breastFeed), filled: true)
                }
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Sleep

struct SleepWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "SleepWidget", intent: SelectBabyIntent.self, provider: BabyProvider()) { entry in
            SleepWidgetView(snapshot: entry.snapshot)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName(L("widget.sleep.name"))
        .description(L("widget.sleep.description"))
        .supportedFamilies([.systemSmall])
    }
}

struct SleepWidgetView: View {
    let snapshot: BabySnapshot

    var body: some View {
        if !snapshot.hasBaby {
            NoBabyView()
        } else {
            VStack(alignment: .leading, spacing: 6) {
                WidgetHeader(kind: .sleep, title: snapshot.asleep ? L("widget.asleep") : L("widget.awake"))
                if let since = snapshot.sleepSince {
                    if snapshot.asleep {
                        Text(timerInterval: since...Date.distantFuture, countsDown: false)
                            .font(.system(.title, design: .rounded).weight(.bold).monospacedDigit())
                    } else {
                        Text(since, style: .relative)
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                } else {
                    Text(L("sleep.none")).font(.system(.subheadline, design: .rounded))
                }
                Spacer(minLength: 0)
                Button(intent: ToggleSleepIntent(babyID: snapshot.babyID)) {
                    WidgetButtonLabel(
                        title: snapshot.asleep ? L("sleep.wakeUp") : L("sleep.start"),
                        color: .kind(.sleep),
                        filled: snapshot.asleep
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Diapers

struct DiaperWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "DiaperWidget", intent: SelectBabyIntent.self, provider: BabyProvider()) { entry in
            DiaperWidgetView(snapshot: entry.snapshot)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName(L("widget.diaper.name"))
        .description(L("widget.diaper.description"))
        .supportedFamilies([.systemSmall])
    }
}

struct DiaperWidgetView: View {
    let snapshot: BabySnapshot

    var body: some View {
        if !snapshot.hasBaby {
            NoBabyView()
        } else {
            VStack(alignment: .leading, spacing: 6) {
                WidgetHeader(kind: .diaper, title: L("widget.lastDiaper"))
                if let last = snapshot.lastDiaper {
                    Text(last, style: .relative)
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    if let type = snapshot.lastDiaperType {
                        Text(type.title)
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text(L("diaper.none")).font(.system(.subheadline, design: .rounded))
                }
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    ForEach(DiaperType.allCases, id: \.self) { type in
                        Button(intent: LogDiaperIntent(type: type, babyID: snapshot.babyID)) {
                            Image(systemName: symbol(for: type))
                                .font(.system(.subheadline).weight(.bold))
                                .frame(maxWidth: .infinity, minHeight: 34)
                                .foregroundStyle(Color.kind(.diaper))
                                .background(Color.kind(.diaper).opacity(0.18), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .accessibilityLabel(type.title)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func symbol(for type: DiaperType) -> String {
        switch type {
        case .wet: return "drop.fill"
        case .dirty: return "circle.fill"
        case .both: return "circle.lefthalf.filled"
        }
    }
}

// MARK: - Today summary

struct TodaySummaryWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "TodaySummaryWidget", intent: SelectBabyIntent.self, provider: BabyProvider()) { entry in
            TodaySummaryView(snapshot: entry.snapshot)
                .containerBackground(.fill.tertiary, for: .widget)
                .widgetURL(URL(string: "\(AppConfig.urlScheme)://today"))
        }
        .configurationDisplayName(L("widget.today.name"))
        .description(L("widget.today.description"))
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct TodaySummaryView: View {
    @Environment(\.widgetFamily) private var family
    let snapshot: BabySnapshot

    var body: some View {
        if !snapshot.hasBaby {
            NoBabyView()
        } else {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(snapshot.babyName)
                        .font(.system(.headline, design: .rounded))
                    Spacer()
                    Text(L("day.today"))
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                HStack(alignment: .top, spacing: 8) {
                    stat(.breastFeed, value: "\(snapshot.summary.feeds)", label: L("widget.feeds"), since: snapshot.lastFeed)
                    stat(.sleep, value: Fmt.duration(snapshot.summary.sleepSeconds), label: L("widget.sleep"),
                         since: snapshot.sleepSince, sinceLabel: snapshot.asleep ? L("widget.asleep") : L("widget.awake"))
                    stat(.diaper, value: "\(snapshot.summary.diapers)", label: L("widget.diapers"), since: snapshot.lastDiaper)
                }
                if family == .systemLarge {
                    Divider()
                    if snapshot.recent.isEmpty {
                        Text(L("today.empty"))
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    ForEach(snapshot.recent) { event in
                        HStack(spacing: 8) {
                            Image(systemName: event.kind.symbol)
                                .foregroundStyle(Color.kind(event.kind))
                                .frame(width: 20)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(event.title).font(.system(.subheadline, design: .rounded).weight(.semibold))
                                if !event.detail.isEmpty {
                                    Text(event.detail).font(.system(.caption, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                            Spacer()
                            Text(event.time).font(.system(.caption, design: .rounded).monospacedDigit()).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private func stat(_ kind: EventKind, value: String, label: String, since: Date?, sinceLabel: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            WidgetHeader(kind: kind, title: label)
            Text(value)
                .font(.system(.title2, design: .rounded).weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if let since {
                (Text(sinceLabel.map { $0 + " " } ?? "") + Text(since, style: .relative))
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
