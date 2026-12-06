import CoreData
import WidgetKit

struct EventSnapshot {
    let values: [String: Any]
    let baby: Baby
}

/// Every read and write the app, widgets, intents and Live Activities do on babies and events.
/// Always used on the main thread with the view context.
@MainActor
final class Tracker {
    static let shared = Tracker()

    private let persistence = PersistenceController.shared
    private var context: NSManagedObjectContext { persistence.viewContext }

    private static let currentBabyKey = "currentBabyID"

    // MARK: - Babies

    func babies() -> [Baby] {
        let request = Baby.fetchRequest()
        request.sortDescriptors = [
            NSSortDescriptor(key: "createdAt", ascending: true),
            NSSortDescriptor(key: "name", ascending: true),
        ]
        return (try? context.fetch(request)) ?? []
    }

    func baby(withID id: UUID) -> Baby? {
        let request = Baby.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try? context.fetch(request).first
    }

    /// The selected baby, falling back to the first one.
    var currentBaby: Baby? {
        get {
            if let raw = AppConfig.sharedDefaults.string(forKey: Self.currentBabyKey),
               let id = UUID(uuidString: raw),
               let baby = baby(withID: id) {
                return baby
            }
            return babies().first
        }
        set {
            AppConfig.sharedDefaults.set(newValue?.uuid.uuidString, forKey: Self.currentBabyKey)
            didChange()
        }
    }

    /// Resolves a baby from an optional id string (widgets, intents), else the current baby.
    func resolveBaby(_ idString: String?) -> Baby? {
        if let idString, let id = UUID(uuidString: idString), let baby = baby(withID: id) {
            return baby
        }
        return currentBaby
    }

    @discardableResult
    func addBaby(name: String, birthDate: Date) -> Baby {
        let baby = Baby(context: context)
        if let store = persistence.privateStore { context.assign(baby, to: store) }
        baby.id = UUID()
        baby.name = name
        baby.birthDate = birthDate
        baby.createdAt = Date()
        save()
        if babies().count == 1 { currentBaby = baby }
        return baby
    }

    func updateBaby(_ baby: Baby, name: String, birthDate: Date) {
        baby.name = name
        baby.birthDate = birthDate
        save()
    }

    func deleteBaby(_ baby: Baby) {
        let wasCurrent = baby == currentBaby
        context.delete(baby)
        save()
        if wasCurrent { currentBaby = babies().first }
    }

    // MARK: - Queries

    func events(for baby: Baby, from start: Date, to end: Date, kinds: [EventKind]? = nil) -> [Event] {
        let request = Event.fetchRequest()
        var predicates = [
            NSPredicate(format: "baby == %@", baby),
            // Include timers that started before the range but overlap it.
            NSPredicate(format: "startDate < %@ AND (endDate == nil OR endDate >= %@ OR startDate >= %@)",
                        end as NSDate, start as NSDate, start as NSDate),
        ]
        if let kinds {
            predicates.append(NSPredicate(format: "kind IN %@", kinds.map(\.rawValue)))
        }
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        request.sortDescriptors = [NSSortDescriptor(key: "startDate", ascending: false)]
        // An entry open in the editor is inserted but unsaved; it must not show up until saved.
        request.includesPendingChanges = false
        let results = (try? context.fetch(request)) ?? []
        // Timed events that ended before the range are excluded above; point events must start inside it.
        return results.filter { event in
            event.eventKind.isTimed ? true : event.start >= start
        }
    }

    func events(for baby: Baby, onDayOf day: Date) -> [Event] {
        let start = Calendar.current.startOfDay(for: day)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start)!
        return events(for: baby, from: start, to: end)
    }

    func allEvents(for baby: Baby) -> [Event] {
        let request = Event.fetchRequest()
        request.predicate = NSPredicate(format: "baby == %@", baby)
        request.sortDescriptors = [NSSortDescriptor(key: "startDate", ascending: true)]
        request.includesPendingChanges = false
        return (try? context.fetch(request)) ?? []
    }

    func lastEvent(for baby: Baby, kinds: [EventKind]) -> Event? {
        let request = Event.fetchRequest()
        request.predicate = NSPredicate(format: "baby == %@ AND kind IN %@", baby, kinds.map(\.rawValue))
        request.sortDescriptors = [NSSortDescriptor(key: "startDate", ascending: false)]
        request.fetchLimit = 1
        request.includesPendingChanges = false
        return try? context.fetch(request).first
    }

    func runningEvent(for baby: Baby, kind: EventKind) -> Event? {
        let request = Event.fetchRequest()
        request.predicate = NSPredicate(format: "baby == %@ AND kind == %@ AND endDate == nil", baby, kind.rawValue)
        request.sortDescriptors = [NSSortDescriptor(key: "startDate", ascending: false)]
        request.fetchLimit = 1
        return try? context.fetch(request).first
    }

    func runningEvents() -> [Event] {
        let request = Event.fetchRequest()
        request.predicate = NSPredicate(format: "kind IN %@ AND endDate == nil",
                                        EventKind.allCases.filter(\.isTimed).map(\.rawValue))
        return (try? context.fetch(request)) ?? []
    }

    /// The last feed of any kind (breast or bottle).
    func lastFeed(for baby: Baby) -> Event? {
        lastEvent(for: baby, kinds: [.breastFeed, .bottle])
    }

    /// Suggested breast for the next feed: the opposite of the side the last feed ended on.
    func nextSide(for baby: Baby) -> BreastSide? {
        guard let last = lastEvent(for: baby, kinds: [.breastFeed]) else { return nil }
        if last.isRunning { return nil }
        return last.endingSide?.opposite
    }

    /// When the current awake or asleep period started, and whether the baby is asleep.
    func sleepState(for baby: Baby) -> (asleep: Bool, since: Date?) {
        if let running = runningEvent(for: baby, kind: .sleep) {
            return (true, running.start)
        }
        let last = lastEvent(for: baby, kinds: [.sleep])
        return (false, last?.endDate)
    }

    // MARK: - Breastfeeding

    @discardableResult
    func startBreastFeed(baby: Baby, side: BreastSide, at date: Date = Date()) -> Event {
        if let running = runningEvent(for: baby, kind: .breastFeed) {
            switchSide(running, to: side, at: date)
            return running
        }
        let event = newEvent(.breastFeed, baby: baby, at: date)
        event.breastActiveSide = side
        event.activeSideSince = date
        event.breastLastSide = side
        save()
        return event
    }

    /// Stops the clock on the current side and starts it on `side`.
    func switchSide(_ event: Event, to side: BreastSide? = nil, at date: Date = Date()) {
        guard event.isRunning else { return }
        let target = side ?? (event.endingSide?.opposite ?? .left)
        closeActiveSide(event, at: date)
        event.breastActiveSide = target
        event.activeSideSince = date
        event.breastLastSide = target
        event.touch()
        save()
    }

    func pauseOrResume(_ event: Event, at date: Date = Date()) {
        guard event.isRunning else { return }
        if event.breastActiveSide != nil {
            closeActiveSide(event, at: date)
            event.breastActiveSide = nil
            event.activeSideSince = nil
        } else {
            event.breastActiveSide = event.breastLastSide ?? .left
            event.activeSideSince = date
        }
        event.touch()
        save()
    }

    func stop(_ event: Event, at date: Date = Date()) {
        guard event.isRunning else { return }
        if event.eventKind == .breastFeed {
            closeActiveSide(event, at: date)
            event.breastActiveSide = nil
            event.activeSideSince = nil
        }
        event.endDate = max(date, event.start)
        event.touch()
        save()
    }

    private func closeActiveSide(_ event: Event, at date: Date) {
        guard let side = event.breastActiveSide, let since = event.activeSideSince else { return }
        let elapsed = max(0, date.timeIntervalSince(since))
        if side == .left { event.leftSeconds += elapsed } else { event.rightSeconds += elapsed }
        event.breastLastSide = side
    }

    // MARK: - Sleep

    @discardableResult
    func toggleSleep(baby: Baby, at date: Date = Date()) -> Event {
        if let running = runningEvent(for: baby, kind: .sleep) {
            stop(running, at: date)
            return running
        }
        let event = newEvent(.sleep, baby: baby, at: date)
        event.sleep = SleepType.suggested(for: date)
        save()
        return event
    }

    // MARK: - One-off logs

    @discardableResult
    func logDiaper(baby: Baby, type: DiaperType, at date: Date = Date()) -> Event {
        let event = newEvent(.diaper, baby: baby, at: date)
        event.diaper = type
        save()
        return event
    }

    @discardableResult
    func logBottle(baby: Baby, ml: Double, content: BottleContent, at date: Date = Date()) -> Event {
        let event = newEvent(.bottle, baby: baby, at: date)
        event.volumeML = ml
        event.bottle = content
        save()
        return event
    }

    /// Creates an unsaved event; the editor fills it in and saves.
    func makeEvent(_ kind: EventKind, baby: Baby, at date: Date = Date()) -> Event {
        let event = newEvent(kind, baby: baby, at: date)
        // Entries made in the editor are finished events, never running timers.
        event.endDate = date
        switch kind {
        case .bottle: event.bottle = .breastMilk
        case .sleep: event.sleep = SleepType.suggested(for: date)
        case .diaper: event.diaper = .wet
        case .breastFeed: event.breastLastSide = nextSide(for: baby) ?? .left
        default: break
        }
        return event
    }

    /// Deletes an event and returns what is needed to undo it.
    @discardableResult
    func delete(_ event: Event) -> EventSnapshot? {
        let snapshot = event.baby.map { baby in
            EventSnapshot(
                values: event.dictionaryWithValues(forKeys: Array(event.entity.attributesByName.keys)),
                baby: baby
            )
        }
        context.delete(event)
        save()
        return snapshot
    }

    func restore(_ snapshot: EventSnapshot) {
        guard !snapshot.baby.isDeleted else { return }
        let event = Event(context: context)
        persistence.assign(event, toStoreOf: snapshot.baby)
        for (key, value) in snapshot.values where !(value is NSNull) {
            event.setValue(value, forKey: key)
        }
        event.baby = snapshot.baby
        event.touch()
        save()
    }

    private func newEvent(_ kind: EventKind, baby: Baby, at date: Date) -> Event {
        let event = Event(context: context)
        persistence.assign(event, toStoreOf: baby)
        event.id = UUID()
        event.eventKind = kind
        event.start = date
        event.baby = baby
        if !kind.isTimed { event.endDate = date }
        event.touch()
        return event
    }

    // MARK: - Saving

    func save() {
        persistence.save()
        didChange()
    }

    /// Refreshes everything that mirrors the data outside the app's views.
    func didChange() {
        WidgetCenter.shared.reloadAllTimelines()
        LiveActivityController.shared.sync()
    }
}
