import Foundation

/// Human-readable text for an event, used by the timeline, widgets and exports.
enum EventText {
    static func title(_ event: Event) -> String {
        switch event.eventKind {
        case .diaper:
            return event.diaper.map { L("diaper.title %@", $0.title) } ?? EventKind.diaper.title
        case .sleep:
            return event.sleep?.title ?? EventKind.sleep.title
        default:
            return event.eventKind.title
        }
    }

    static func detail(_ event: Event, now: Date = Date()) -> String {
        var parts: [String] = []
        switch event.eventKind {
        case .breastFeed:
            let left = event.seconds(on: .left, at: now)
            let right = event.seconds(on: .right, at: now)
            if left > 0 { parts.append("\(BreastSide.left.short) \(Fmt.duration(left))") }
            if right > 0 { parts.append("\(BreastSide.right.short) \(Fmt.duration(right))") }
            if event.isRunning {
                parts.append(event.isPaused ? L("timer.paused") : L("timer.running"))
            } else if left + right > 0 {
                parts.append(L("total %@", Fmt.duration(left + right)))
            }
        case .bottle:
            if event.volumeML > 0 { parts.append(Units.volume(event.volumeML)) }
            if let content = event.bottle { parts.append(content.title) }
        case .pump:
            if event.leftML > 0 { parts.append("\(BreastSide.left.short) \(Units.volume(event.leftML))") }
            if event.rightML > 0 { parts.append("\(BreastSide.right.short) \(Units.volume(event.rightML))") }
            if event.leftML + event.rightML > 0 {
                parts.append(L("total %@", Units.volume(event.leftML + event.rightML)))
            }
        case .sleep:
            parts.append(Fmt.duration(event.duration(at: now)))
            if event.isRunning { parts.append(L("timer.running")) }
        case .diaper:
            break
        case .growth:
            if event.weightKg > 0 { parts.append(Units.weight(event.weightKg)) }
            if event.lengthCm > 0 { parts.append(Units.length(event.lengthCm)) }
            if event.headCm > 0 { parts.append(L("growth.headShort %@", Units.length(event.headCm))) }
        case .medicine:
            if let name = event.medicineName, !name.isEmpty { parts.append(name) }
            if let dose = event.dose, !dose.isEmpty { parts.append(dose) }
        case .temperature:
            if event.temperatureC > 0 { parts.append(Units.temperature(event.temperatureC)) }
        case .note:
            break
        }
        if let note = event.note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            parts.append(note)
        }
        return parts.joined(separator: " · ")
    }

    /// "14:05" or "14:05 – 14:30" for timers.
    static func timeRange(_ event: Event) -> String {
        if event.eventKind.isTimed, let end = event.endDate {
            return "\(Fmt.time(event.start)) – \(Fmt.time(end))"
        }
        return Fmt.time(event.start)
    }
}

/// Totals for one day, used by the Today header, history, charts, widgets and the PDF.
struct DaySummary {
    var feeds = 0
    var breastFeeds = 0
    var bottles = 0
    var bottleML: Double = 0
    var breastSeconds: TimeInterval = 0
    var pumpML: Double = 0
    var sleepSeconds: TimeInterval = 0
    var naps = 0
    var diapers = 0
    var wet = 0
    var dirty = 0

    /// Sums events, counting only the part of each sleep that falls inside the day.
    init(events: [Event], dayStart: Date, dayEnd: Date, now: Date = Date()) {
        for event in events {
            switch event.eventKind {
            case .breastFeed:
                guard event.start >= dayStart else { continue }
                feeds += 1
                breastFeeds += 1
                breastSeconds += event.duration(at: now)
            case .bottle:
                feeds += 1
                bottles += 1
                bottleML += event.volumeML
            case .pump:
                pumpML += event.leftML + event.rightML
            case .sleep:
                let start = max(event.start, dayStart)
                let end = min(event.endDate ?? now, dayEnd)
                if end > start { sleepSeconds += end.timeIntervalSince(start) }
                if event.sleep == .nap, event.start >= dayStart { naps += 1 }
            case .diaper:
                diapers += 1
                if event.diaper?.isWet == true { wet += 1 }
                if event.diaper?.isDirty == true { dirty += 1 }
            default:
                break
            }
        }
    }

    init() {}

    @MainActor
    static func forDay(_ day: Date, baby: Baby) -> DaySummary {
        let start = Calendar.current.startOfDay(for: day)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start)!
        return DaySummary(events: Tracker.shared.events(for: baby, from: start, to: end), dayStart: start, dayEnd: end)
    }
}
