import Foundation

enum EventKind: String, CaseIterable, Codable {
    case breastFeed
    case bottle
    case pump
    case sleep
    case diaper
    case growth
    case medicine
    case temperature
    case note

    /// Kinds that run as a timer (have a start and, once stopped, an end).
    var isTimed: Bool {
        self == .breastFeed || self == .sleep
    }

    var isFeeding: Bool {
        self == .breastFeed || self == .bottle
    }

    var title: String {
        switch self {
        case .breastFeed: return L("kind.breastFeed")
        case .bottle: return L("kind.bottle")
        case .pump: return L("kind.pump")
        case .sleep: return L("kind.sleep")
        case .diaper: return L("kind.diaper")
        case .growth: return L("kind.growth")
        case .medicine: return L("kind.medicine")
        case .temperature: return L("kind.temperature")
        case .note: return L("kind.note")
        }
    }

    /// SF Symbol name.
    var symbol: String {
        switch self {
        case .breastFeed: return "heart.fill"
        case .bottle: return "waterbottle.fill"
        case .pump: return "drop.fill"
        case .sleep: return "moon.zzz.fill"
        case .diaper: return "sparkles"
        case .growth: return "ruler.fill"
        case .medicine: return "pills.fill"
        case .temperature: return "thermometer.medium"
        case .note: return "note.text"
        }
    }
}

enum BreastSide: String, CaseIterable, Codable {
    case left
    case right

    var opposite: BreastSide { self == .left ? .right : .left }

    var title: String { self == .left ? L("side.left") : L("side.right") }

    /// One-letter label, e.g. "L" / "R" (localized).
    var short: String { self == .left ? L("side.left.short") : L("side.right.short") }
}

enum BottleContent: String, CaseIterable, Codable {
    case breastMilk
    case formula

    var title: String { self == .breastMilk ? L("bottle.breastMilk") : L("bottle.formula") }
}

enum SleepType: String, CaseIterable, Codable {
    case nap
    case night

    var title: String { self == .nap ? L("sleep.nap") : L("sleep.night") }

    /// Night sleep when it starts between 19:00 and 05:59.
    static func suggested(for date: Date) -> SleepType {
        let hour = Calendar.current.component(.hour, from: date)
        return (hour >= 19 || hour < 6) ? .night : .nap
    }
}

enum DiaperType: String, CaseIterable, Codable {
    case wet
    case dirty
    case both

    var title: String {
        switch self {
        case .wet: return L("diaper.wet")
        case .dirty: return L("diaper.dirty")
        case .both: return L("diaper.both")
        }
    }

    var isWet: Bool { self != .dirty }
    var isDirty: Bool { self != .wet }
}
