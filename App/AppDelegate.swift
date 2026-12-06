import UIKit
import CloudKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        _ = PersistenceController.shared
        ReviewPrompter.noteLaunch()
        #if DEBUG
        DemoData.seedIfRequested()
        #endif
        // CloudKit sends silent pushes when the other parent changes data.
        application.registerForRemoteNotifications()
        return true
    }

    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var tabs: MainTabBarController?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        let tabs = MainTabBarController()
        window.rootViewController = tabs
        window.tintColor = Palette.accent
        window.makeKeyAndVisible()
        self.window = window
        self.tabs = tabs
        ThemeController.shared.attach(to: window)

        if let url = connectionOptions.urlContexts.first?.url {
            DispatchQueue.main.async { tabs.handle(url: url) }
        }
        if let metadata = connectionOptions.cloudKitShareMetadata {
            accept(metadata)
        }
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        // Pick up writes the widget extension made while the app was away.
        PersistenceController.shared.viewContext.refreshAllObjects()
        NotificationCenter.default.post(name: PersistenceController.dataChanged, object: nil)
        ThemeController.shared.apply()
        Task { @MainActor in
            LiveActivityController.shared.sync()
            SharingCoordinator.shared.refreshRequests()
        }
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let url = URLContexts.first?.url else { return }
        tabs?.handle(url: url)
    }

    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith metadata: CKShare.Metadata) {
        accept(metadata)
    }

    private func accept(_ metadata: CKShare.Metadata) {
        PersistenceController.shared.acceptShare(metadata) { [weak self] error in
            let alert: UIAlertController
            if let error {
                alert = UIAlertController(title: L("share.acceptFailed"), message: error.localizedDescription, preferredStyle: .alert)
            } else {
                alert = UIAlertController(title: L("share.accepted"), message: L("share.accepted.message"), preferredStyle: .alert)
            }
            alert.addAction(UIAlertAction(title: L("common.ok"), style: .default))
            self?.window?.rootViewController?.topMost.present(alert, animated: true)
        }
    }
}

extension UIViewController {
    var topMost: UIViewController {
        var vc: UIViewController = self
        while let presented = vc.presentedViewController { vc = presented }
        return vc
    }
}
