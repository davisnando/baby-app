import WidgetKit
import SwiftUI
import AppIntents

/// Plain values read from Core Data, so views never touch managed objects.
struct BabySnapshot {
    struct RecentEvent: Identifiable {
        let id = UUID()
        let kind: EventKind
        let title: String
        let detail: String
        let time: String
    }

    var babyID: String = ""
    var babyName: String = ""
    var hasBaby = false

    var lastFeed: Date?
    var nextSide: BreastSide?
    var feedRunning = false
    var feedPaused = false
    var feedTimerStart: Date?
    var feedElapsed: TimeInterval = 0
    var feedSide: BreastSide?

    var asleep = false
    var sleepSince: Date?

    var lastDiaper: Date?
    var lastDiaperType: DiaperType?

    var summary = DaySummary()
    var recent: [RecentEvent] = []

    static let placeholder: BabySnapshot = {
        var s = BabySnapshot()
        s.hasBaby = true
        s.babyName = "Baby"
        s.lastFeed = Date().addingTimeInterval(-2 * 3600)
        s.nextSide = .right
        s.sleepSince = Date().addingTimeInterval(-40 * 60)
        s.lastDiaper = Date().addingTimeInterval(-50 * 60)
        s.lastDiaperType = .wet
        s.summary.feeds = 6
        s.summary.sleepSeconds = 9 * 3600
        s.summary.diapers = 5
        s.summary.wet = 4
        s.summary.dirty = 2
        return s
    }()

    @MainActor
    static func load(babyID: String?) -> BabySnapshot {
        let tracker = Tracker.shared
        PersistenceController.shared.viewContext.refreshAllObjects()
        guard let baby = tracker.resolveBaby(babyID) else { return BabySnapshot() }

        var s = BabySnapshot()
        s.hasBaby = true
        s.babyID = baby.uuid.uuidString
        s.babyName = baby.displayName

        let now = Date()
        if let running = tracker.runningEvent(for: baby, kind: .breastFeed) {
            s.feedRunning = true
            s.feedPaused = running.isPaused
            s.feedSide = running.breastActiveSide ?? running.breastLastSide
            s.feedElapsed = running.duration(at: now)
            s.feedTimerStart = now.addingTimeInterval(-s.feedElapsed)
        }
        if let last = tracker.lastFeed(for: baby) {
            s.lastFeed = last.endDate ?? last.start
        }
        s.nextSide = tracker.nextSide(for: baby)

        let sleep = tracker.sleepState(for: baby)
        s.asleep = sleep.asleep
        s.sleepSince = sleep.since

        if let diaper = tracker.lastEvent(for: baby, kinds: [.diaper]) {
            s.lastDiaper = diaper.start
            s.lastDiaperType = diaper.diaper
        }

        s.summary = DaySummary.forDay(now, baby: baby)
        s.recent = tracker.events(for: baby, onDayOf: now).prefix(6).map {
            RecentEvent(kind: $0.eventKind, title: EventText.title($0), detail: EventText.detail($0), time: Fmt.time($0.start))
        }
        return s
    }
}

struct BabyEntry: TimelineEntry {
    let date: Date
    let snapshot: BabySnapshot
}

struct BabyProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> BabyEntry {
        BabyEntry(date: Date(), snapshot: .placeholder)
    }

    func snapshot(for configuration: SelectBabyIntent, in context: Context) async -> BabyEntry {
        if context.isPreview { return placeholder(in: context) }
        let snap = await MainActor.run { BabySnapshot.load(babyID: configuration.baby?.id) }
        return BabyEntry(date: Date(), snapshot: snap.hasBaby ? snap : .placeholder)
    }

    func timeline(for configuration: SelectBabyIntent, in context: Context) async -> Timeline<BabyEntry> {
        let snap = await MainActor.run { BabySnapshot.load(babyID: configuration.baby?.id) }
        // Relative times update by themselves; refresh now and then to roll over day totals.
        let next = Date().addingTimeInterval(15 * 60)
        return Timeline(entries: [BabyEntry(date: Date(), snapshot: snap)], policy: .after(next))
    }
}

// MARK: - Shared widget pieces

extension Color {
    static func kind(_ kind: EventKind) -> Color { Color(Palette.color(for: kind)) }
}

struct WidgetHeader: View {
    let kind: EventKind
    let title: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: kind.symbol)
                .foregroundStyle(Color.kind(kind))
            Text(title)
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

struct NoBabyView: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "figure.and.child.holdinghands")
                .font(.title2)
            Text(L("widget.noBaby"))
                .font(.system(.caption, design: .rounded))
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(.secondary)
    }
}

/// Compact button used in small widgets.
struct WidgetButtonLabel: View {
    let title: String
    let color: Color
    var filled = false

    var body: some View {
        Text(title)
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, minHeight: 34)
            .foregroundStyle(filled ? Color.white : color)
            .background(filled ? color : color.opacity(0.18), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

func deepLink(_ kind: EventKind, babyID: String) -> URL {
    URL(string: "\(AppConfig.urlScheme)://log/\(kind.rawValue)?baby=\(babyID)")!
}
