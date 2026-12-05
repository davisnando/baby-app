import AppIntents
import WidgetKit

// The intents behind widget and Live Activity buttons.
// They conform to LiveActivityIntent so the system runs them in the app's process,
// where CloudKit sync and Live Activities are available.

// MARK: - Entities and enums

struct BabyEntity: AppEntity {
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "intent.baby")
    static var defaultQuery = BabyQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

struct BabyQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [String]) async throws -> [BabyEntity] {
        Tracker.shared.babies()
            .filter { identifiers.contains($0.uuid.uuidString) }
            .map { BabyEntity(id: $0.uuid.uuidString, name: $0.displayName) }
    }

    @MainActor
    func suggestedEntities() async throws -> [BabyEntity] {
        Tracker.shared.babies().map { BabyEntity(id: $0.uuid.uuidString, name: $0.displayName) }
    }
}

enum SideOption: String, AppEnum {
    case left
    case right

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "intent.side")
    static var caseDisplayRepresentations: [SideOption: DisplayRepresentation] = [
        .left: DisplayRepresentation(title: "side.left"),
        .right: DisplayRepresentation(title: "side.right"),
    ]

    var side: BreastSide { self == .left ? .left : .right }
}

enum DiaperOption: String, AppEnum {
    case wet
    case dirty
    case both

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "kind.diaper")
    static var caseDisplayRepresentations: [DiaperOption: DisplayRepresentation] = [
        .wet: DisplayRepresentation(title: "diaper.wet"),
        .dirty: DisplayRepresentation(title: "diaper.dirty"),
        .both: DisplayRepresentation(title: "diaper.both"),
    ]

    var type: DiaperType { DiaperType(rawValue: rawValue) ?? .wet }
}

// MARK: - Widget configuration

struct SelectBabyIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "intent.selectBaby"
    static var description = IntentDescription("intent.selectBaby.description")

    @Parameter(title: "intent.baby")
    var baby: BabyEntity?

    init() {}
}

// MARK: - Actions

struct StartFeedIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "intent.startFeed"
    static var isDiscoverable = false

    @Parameter(title: "intent.side") var side: SideOption
    @Parameter(title: "intent.babyID") var babyID: String

    init() {}

    init(side: BreastSide, babyID: String) {
        self.side = side == .left ? .left : .right
        self.babyID = babyID
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        if let baby = Tracker.shared.resolveBaby(babyID) {
            Tracker.shared.startBreastFeed(baby: baby, side: side.side)
        }
        return .result()
    }
}

struct SwitchSideIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "intent.switchSide"
    static var isDiscoverable = false

    @Parameter(title: "intent.babyID") var babyID: String

    init() {}
    init(babyID: String) { self.babyID = babyID }

    @MainActor
    func perform() async throws -> some IntentResult {
        if let baby = Tracker.shared.resolveBaby(babyID),
           let running = Tracker.shared.runningEvent(for: baby, kind: .breastFeed) {
            Tracker.shared.switchSide(running)
        }
        return .result()
    }
}

struct PauseFeedIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "intent.pauseFeed"
    static var isDiscoverable = false

    @Parameter(title: "intent.babyID") var babyID: String

    init() {}
    init(babyID: String) { self.babyID = babyID }

    @MainActor
    func perform() async throws -> some IntentResult {
        if let baby = Tracker.shared.resolveBaby(babyID),
           let running = Tracker.shared.runningEvent(for: baby, kind: .breastFeed) {
            Tracker.shared.pauseOrResume(running)
        }
        return .result()
    }
}

struct StopFeedIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "intent.stopFeed"
    static var isDiscoverable = false

    @Parameter(title: "intent.babyID") var babyID: String

    init() {}
    init(babyID: String) { self.babyID = babyID }

    @MainActor
    func perform() async throws -> some IntentResult {
        if let baby = Tracker.shared.resolveBaby(babyID),
           let running = Tracker.shared.runningEvent(for: baby, kind: .breastFeed) {
            Tracker.shared.stop(running)
        }
        return .result()
    }
}

struct ToggleSleepIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "intent.toggleSleep"
    static var isDiscoverable = false

    @Parameter(title: "intent.babyID") var babyID: String

    init() {}
    init(babyID: String) { self.babyID = babyID }

    @MainActor
    func perform() async throws -> some IntentResult {
        if let baby = Tracker.shared.resolveBaby(babyID) {
            Tracker.shared.toggleSleep(baby: baby)
        }
        return .result()
    }
}

struct LogDiaperIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "intent.logDiaper"
    static var isDiscoverable = false

    @Parameter(title: "kind.diaper") var type: DiaperOption
    @Parameter(title: "intent.babyID") var babyID: String

    init() {}

    init(type: DiaperType, babyID: String) {
        self.type = DiaperOption(rawValue: type.rawValue) ?? .wet
        self.babyID = babyID
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        if let baby = Tracker.shared.resolveBaby(babyID) {
            Tracker.shared.logDiaper(baby: baby, type: type.type)
        }
        return .result()
    }
}
