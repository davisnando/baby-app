import StoreKit
import UIKit

/// Asks for an App Store rating with Apple's own prompt, only after the app has proved useful:
/// at least 20 quick logs, at least 4 days after the first launch, and at most once per version.
/// Apple decides whether the prompt actually appears.
@MainActor
enum ReviewPrompter {
    private static let defaults = UserDefaults.standard
    private static let countKey = "review.logCount"
    private static let firstLaunchKey = "review.firstLaunch"
    private static let promptedVersionKey = "review.promptedVersion"

    static func noteLaunch() {
        if defaults.object(forKey: firstLaunchKey) == nil {
            defaults.set(Date(), forKey: firstLaunchKey)
        }
    }

    /// Call after the user logged something successfully.
    static func didLog(in view: UIView) {
        #if DEBUG
        if AppConfig.isScreenshotDemo { return }
        #endif
        let count = defaults.integer(forKey: countKey) + 1
        defaults.set(count, forKey: countKey)

        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        guard count >= 20,
              let first = defaults.object(forKey: firstLaunchKey) as? Date,
              Date().timeIntervalSince(first) >= 4 * 24 * 3600,
              defaults.string(forKey: promptedVersionKey) != version else { return }

        // Let the confirmation toast show first.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak view] in
            guard let scene = view?.window?.windowScene, scene.activationState == .foregroundActive else { return }
            defaults.set(version, forKey: promptedVersionKey)
            AppStore.requestReview(in: scene)
        }
    }
}
