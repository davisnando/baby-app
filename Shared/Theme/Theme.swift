import UIKit

/// Custom trait: true while the dim night theme is on. Colors below read it.
struct NightModeTrait: UITraitDefinition {
    static let defaultValue = false
    static let affectsColorAppearance = true
    static let name = "NightMode"
}

extension UITraitCollection {
    var isNightMode: Bool { self[NightModeTrait.self] }
}

enum NightModeSetting: String, CaseIterable {
    case automatic
    case on
    case off

    var title: String {
        switch self {
        case .automatic: return L("night.automatic")
        case .on: return L("night.on")
        case .off: return L("night.off")
        }
    }
}

/// Turns night mode on and off for the app window.
final class ThemeController {
    static let shared = ThemeController()
    static let changed = Notification.Name("NurseNapThemeChanged")

    private let key = "nightMode"
    private weak var window: UIWindow?
    private var timer: Timer?

    var setting: NightModeSetting {
        get { NightModeSetting(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .automatic }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: key)
            apply()
        }
    }

    /// Night is 21:00 to 06:59.
    var isNightNow: Bool {
        switch setting {
        case .on: return true
        case .off: return false
        case .automatic:
            let hour = Calendar.current.component(.hour, from: Date())
            return hour >= 21 || hour < 7
        }
    }

    func attach(to window: UIWindow) {
        self.window = window
        apply()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            self?.apply()
        }
    }

    func apply() {
        guard let window else { return }
        let night = isNightNow
        // Reading an override that was never set trips a UIKit assertion, so check first.
        let current = window.traitOverrides.contains(NightModeTrait.self) && window.traitOverrides[NightModeTrait.self]
        guard current != night || !window.traitOverrides.contains(NightModeTrait.self) else { return }
        window.traitOverrides[NightModeTrait.self] = night
        window.overrideUserInterfaceStyle = night ? .dark : .unspecified
        window.tintColor = Palette.accent
        NotificationCenter.default.post(name: Self.changed, object: nil)
    }
}

/// App colors. Each adapts to light, dark and the warm, dim night theme.
enum Palette {
    private static func color(light: UIColor, dark: UIColor, night: UIColor) -> UIColor {
        UIColor { traits in
            if traits.isNightMode { return night }
            return traits.userInterfaceStyle == .dark ? dark : light
        }
    }

    private static func hex(_ value: UInt32, alpha: CGFloat = 1) -> UIColor {
        UIColor(
            red: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: alpha
        )
    }

    static let background = color(light: hex(0xF6F3EF), dark: hex(0x0F1115), night: hex(0x0A0605))
    static let card = color(light: .white, dark: hex(0x1B1E24), night: hex(0x1A100C))
    static let text = color(light: hex(0x1C1B1F), dark: hex(0xF2F2F4), night: hex(0xC98A63))
    static let secondaryText = color(light: hex(0x6B6870), dark: hex(0x9EA1A8), night: hex(0x8A5A3E))
    static let separator = color(light: hex(0xE6E1DA), dark: hex(0x2A2E36), night: hex(0x2A1A12))
    static let accent = color(light: hex(0xE0665B), dark: hex(0xFF8A7E), night: hex(0xB4532F))

    static let feeding = color(light: hex(0xE0665B), dark: hex(0xFF8A7E), night: hex(0xA2452A))
    static let bottle = color(light: hex(0xE59A3C), dark: hex(0xF4B25E), night: hex(0x9C6427))
    static let pump = color(light: hex(0xC0679D), dark: hex(0xE38DC0), night: hex(0x8C4B5E))
    static let sleep = color(light: hex(0x5B6CD9), dark: hex(0x8D9BFF), night: hex(0x6B4A4A))
    static let diaper = color(light: hex(0x3DA58A), dark: hex(0x5CCDAE), night: hex(0x6E6A3A))
    static let health = color(light: hex(0x8A6FD1), dark: hex(0xB29CFF), night: hex(0x7A5244))

    static func color(for kind: EventKind) -> UIColor {
        switch kind {
        case .breastFeed: return feeding
        case .bottle: return bottle
        case .pump: return pump
        case .sleep: return sleep
        case .diaper: return diaper
        case .growth, .medicine, .temperature, .note: return health
        }
    }

    /// Light fill behind a colored element.
    static func tint(_ color: UIColor) -> UIColor {
        UIColor { traits in
            color.resolvedColor(with: traits).withAlphaComponent(traits.isNightMode ? 0.22 : 0.15)
        }
    }

    /// Text on a filled button.
    static let onAccent = color(light: .white, dark: hex(0x111111), night: hex(0x0A0605))
}

extension UIFont {
    static func rounded(_ style: UIFont.TextStyle, weight: UIFont.Weight = .regular) -> UIFont {
        let base = UIFont.preferredFont(forTextStyle: style)
        let font = UIFont.systemFont(ofSize: base.pointSize, weight: weight)
        let descriptor = font.fontDescriptor.withDesign(.rounded) ?? font.fontDescriptor
        return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: descriptor, size: base.pointSize))
    }

    /// Monospaced digits so running timers don't jitter.
    static func timer(_ style: UIFont.TextStyle, weight: UIFont.Weight = .semibold) -> UIFont {
        let base = UIFont.preferredFont(forTextStyle: style)
        let font = UIFont.monospacedDigitSystemFont(ofSize: base.pointSize, weight: weight)
        let descriptor = font.fontDescriptor.withDesign(.rounded) ?? font.fontDescriptor
        return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: descriptor, size: base.pointSize))
    }
}
