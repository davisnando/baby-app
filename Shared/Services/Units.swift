import Foundation

/// Display units. Data is always stored in metric (ml, kg, cm, °C).
enum UnitSystem: String, CaseIterable {
    case automatic
    case metric
    case imperial

    var title: String {
        switch self {
        case .automatic: return L("units.automatic")
        case .metric: return L("units.metric")
        case .imperial: return L("units.imperial")
        }
    }
}

enum Units {
    private static let key = "unitSystem"
    static let changed = Notification.Name("NurseNapUnitsChanged")

    static var setting: UnitSystem {
        get { UnitSystem(rawValue: AppConfig.sharedDefaults.string(forKey: key) ?? "") ?? .automatic }
        set {
            AppConfig.sharedDefaults.set(newValue.rawValue, forKey: key)
            NotificationCenter.default.post(name: changed, object: nil)
        }
    }

    static var isMetric: Bool {
        switch setting {
        case .metric: return true
        case .imperial: return false
        case .automatic: return Locale.current.measurementSystem == .metric
        }
    }

    // Volume
    static var volumeUnit: UnitVolume { isMetric ? .milliliters : .fluidOunces }
    static var volumeSymbol: String { isMetric ? L("unit.ml") : L("unit.oz") }

    static func volume(_ ml: Double) -> String {
        let m = Measurement(value: ml, unit: UnitVolume.milliliters).converted(to: volumeUnit)
        return format(m, digits: isMetric ? 0 : 1)
    }

    /// Converts a value typed in display units to ml.
    static func ml(fromDisplay value: Double) -> Double {
        Measurement(value: value, unit: volumeUnit).converted(to: .milliliters).value
    }

    static func displayVolume(_ ml: Double) -> Double {
        Measurement(value: ml, unit: UnitVolume.milliliters).converted(to: volumeUnit).value
    }

    // Weight
    static var weightUnit: UnitMass { isMetric ? .kilograms : .pounds }
    static var weightSymbol: String { isMetric ? L("unit.kg") : L("unit.lb") }

    static func weight(_ kg: Double) -> String {
        format(Measurement(value: kg, unit: UnitMass.kilograms).converted(to: weightUnit), digits: 2, style: .medium)
    }

    static func kg(fromDisplay value: Double) -> Double {
        Measurement(value: value, unit: weightUnit).converted(to: .kilograms).value
    }

    static func displayWeight(_ kg: Double) -> Double {
        Measurement(value: kg, unit: UnitMass.kilograms).converted(to: weightUnit).value
    }

    // Length
    static var lengthUnit: UnitLength { isMetric ? .centimeters : .inches }
    static var lengthSymbol: String { isMetric ? L("unit.cm") : L("unit.in") }

    static func length(_ cm: Double) -> String {
        format(Measurement(value: cm, unit: UnitLength.centimeters).converted(to: lengthUnit), digits: 1, style: .medium)
    }

    static func cm(fromDisplay value: Double) -> Double {
        Measurement(value: value, unit: lengthUnit).converted(to: .centimeters).value
    }

    static func displayLength(_ cm: Double) -> Double {
        Measurement(value: cm, unit: UnitLength.centimeters).converted(to: lengthUnit).value
    }

    // Temperature
    static var temperatureUnit: UnitTemperature { isMetric ? .celsius : .fahrenheit }
    static var temperatureSymbol: String { isMetric ? "°C" : "°F" }

    static func temperature(_ c: Double) -> String {
        format(Measurement(value: c, unit: UnitTemperature.celsius).converted(to: temperatureUnit), digits: 1)
    }

    static func celsius(fromDisplay value: Double) -> Double {
        Measurement(value: value, unit: temperatureUnit).converted(to: .celsius).value
    }

    static func displayTemperature(_ c: Double) -> Double {
        Measurement(value: c, unit: UnitTemperature.celsius).converted(to: temperatureUnit).value
    }

    /// `.medium` for weight and length: the short style writes pounds as "#" and inches as a quote mark.
    private static func format<U: Dimension>(_ m: Measurement<U>, digits: Int,
                                             style: Formatter.UnitStyle = .short) -> String {
        let formatter = MeasurementFormatter()
        formatter.unitOptions = .providedUnit
        formatter.unitStyle = style
        formatter.numberFormatter.maximumFractionDigits = digits
        formatter.numberFormatter.minimumFractionDigits = 0
        return formatter.string(from: m)
    }

    /// Number shown in an editable text field, in display units.
    static func fieldText(_ value: Double, digits: Int = 1) -> String {
        guard value > 0 else { return "" }
        let f = NumberFormatter()
        f.maximumFractionDigits = digits
        f.minimumFractionDigits = 0
        return f.string(from: NSNumber(value: value)) ?? ""
    }

    /// Parses a number the user typed, accepting both "," and "." as the decimal separator.
    static func parse(_ text: String?) -> Double? {
        guard var t = text?.trimmingCharacters(in: .whitespaces), !t.isEmpty else { return nil }
        t = t.replacingOccurrences(of: ",", with: ".")
        return Double(t)
    }
}
