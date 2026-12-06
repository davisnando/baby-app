import Foundation

/// Identifiers shared by the app and the widget extension.
/// The values come from build settings (see project.yml) through Info.plist.
enum AppConfig {
    static var appGroupID: String {
        Bundle.main.object(forInfoDictionaryKey: "NNAppGroupID") as? String ?? "group.com.nandodavis.nursenap"
    }

    static var cloudKitContainerID: String {
        Bundle.main.object(forInfoDictionaryKey: "NNCloudKitContainerID") as? String ?? "iCloud.com.nandodavis.nursenap"
    }

    static let urlScheme = "nursenap"

    /// Debug builds launched with `-screenshotDemo` use a separate local store with sample data.
    static var isScreenshotDemo: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-screenshotDemo")
        #else
        return false
        #endif
    }

    /// True when running inside the widget extension.
    static var isExtension: Bool {
        Bundle.main.bundlePath.hasSuffix(".appex")
    }

    static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    static var sharedContainerURL: URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }
}

/// Looks up a localized string in Localizable.xcstrings.
func L(_ key: String) -> String {
    NSLocalizedString(key, bundle: .main, comment: "")
}

/// Looks up a localized format string and fills in its arguments.
func L(_ key: String, _ args: CVarArg...) -> String {
    String(format: NSLocalizedString(key, bundle: .main, comment: ""), locale: .current, arguments: args)
}
