import CoreData

@objc(NNBaby)
final class Baby: NSManagedObject {
    @NSManaged var id: UUID?
    @NSManaged var name: String?
    @NSManaged var birthDate: Date?
    @NSManaged var createdAt: Date?
    @NSManaged var events: NSSet?

    @nonobjc class func fetchRequest() -> NSFetchRequest<Baby> {
        NSFetchRequest<Baby>(entityName: "Baby")
    }

    var displayName: String {
        let trimmed = (name ?? "").trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? L("baby.unnamed") : trimmed
    }

    var uuid: UUID {
        if let id { return id }
        let new = UUID()
        id = new
        return new
    }
}

@objc(NNEvent)
final class Event: NSManagedObject {
    @NSManaged var id: UUID?
    @NSManaged var kind: String?
    @NSManaged var startDate: Date?
    @NSManaged var endDate: Date?
    @NSManaged var updatedAt: Date?

    @NSManaged var leftSeconds: Double
    @NSManaged var rightSeconds: Double
    @NSManaged var activeSide: String?
    @NSManaged var activeSideSince: Date?
    @NSManaged var lastSide: String?

    @NSManaged var volumeML: Double
    @NSManaged var bottleContent: String?

    @NSManaged var leftML: Double
    @NSManaged var rightML: Double

    @NSManaged var sleepType: String?
    @NSManaged var diaperType: String?

    @NSManaged var weightKg: Double
    @NSManaged var lengthCm: Double
    @NSManaged var headCm: Double

    @NSManaged var medicineName: String?
    @NSManaged var dose: String?

    @NSManaged var temperatureC: Double

    @NSManaged var note: String?

    @NSManaged var baby: Baby?

    @nonobjc class func fetchRequest() -> NSFetchRequest<Event> {
        NSFetchRequest<Event>(entityName: "Event")
    }
}

// MARK: - Typed accessors

extension Event {
    var eventKind: EventKind {
        get { EventKind(rawValue: kind ?? "") ?? .note }
        set { kind = newValue.rawValue }
    }

    var start: Date {
        get { startDate ?? Date.distantPast }
        set { startDate = newValue }
    }

    /// A timer that has not been stopped yet.
    var isRunning: Bool { eventKind.isTimed && endDate == nil }

    var breastActiveSide: BreastSide? {
        get { activeSide.flatMap(BreastSide.init(rawValue:)) }
        set { activeSide = newValue?.rawValue }
    }

    var breastLastSide: BreastSide? {
        get { lastSide.flatMap(BreastSide.init(rawValue:)) }
        set { lastSide = newValue?.rawValue }
    }

    var bottle: BottleContent? {
        get { bottleContent.flatMap(BottleContent.init(rawValue:)) }
        set { bottleContent = newValue?.rawValue }
    }

    var sleep: SleepType? {
        get { sleepType.flatMap(SleepType.init(rawValue:)) }
        set { sleepType = newValue?.rawValue }
    }

    var diaper: DiaperType? {
        get { diaperType.flatMap(DiaperType.init(rawValue:)) }
        set { diaperType = newValue?.rawValue }
    }

    /// Breastfeeding paused: running, but no side active.
    var isPaused: Bool { eventKind == .breastFeed && isRunning && breastActiveSide == nil }

    /// Seconds on one breast, including the side that is running right now.
    func seconds(on side: BreastSide, at now: Date = Date()) -> TimeInterval {
        var total = side == .left ? leftSeconds : rightSeconds
        if isRunning, breastActiveSide == side, let since = activeSideSince {
            total += max(0, now.timeIntervalSince(since))
        }
        return total
    }

    /// Duration of the event. For breastfeeding this is time on the breast, not wall-clock time.
    func duration(at now: Date = Date()) -> TimeInterval {
        switch eventKind {
        case .breastFeed:
            return seconds(on: .left, at: now) + seconds(on: .right, at: now)
        case .sleep:
            return max(0, (endDate ?? now).timeIntervalSince(start))
        default:
            return 0
        }
    }

    /// The side the feed ended on (or is on now).
    var endingSide: BreastSide? {
        breastActiveSide ?? breastLastSide
    }

    func touch() {
        updatedAt = Date()
    }
}
