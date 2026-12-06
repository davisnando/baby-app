import UIKit

final class MainTabBarController: UITabBarController {
    private let today = TodayViewController()
    private let history = HistoryViewController()
    private let trends = TrendsViewController()
    private let settings = SettingsViewController()

    override func viewDidLoad() {
        super.viewDidLoad()
        viewControllers = [
            nav(today, title: L("tab.today"), symbol: "house.fill"),
            nav(history, title: L("tab.history"), symbol: "calendar"),
            nav(trends, title: L("tab.trends"), symbol: "chart.bar.fill"),
            nav(settings, title: L("tab.settings"), symbol: "gearshape.fill"),
        ]
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.backgroundColor = Palette.card
        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
        NotificationCenter.default.addObserver(self, selector: #selector(updateRequestBadge), name: SharingCoordinator.requestsChanged, object: nil)
        #if DEBUG
        // Screenshot runs: `-screenshotDemo -demoTab 2` opens Trends.
        if AppConfig.isScreenshotDemo {
            selectedIndex = UserDefaults.standard.integer(forKey: "demoTab")
        }
        #endif
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        showOnboardingIfNeeded()
        #if DEBUG
        // Screenshot runs: `-demoLog bottle` opens the editor for a new bottle.
        if AppConfig.isScreenshotDemo, presentedViewController == nil,
           let raw = UserDefaults.standard.string(forKey: "demoLog"), let kind = EventKind(rawValue: raw) {
            today.presentEditor(for: kind)
        }
        #endif
    }

    /// Requests to join a shared baby wait in Settings.
    @objc private func updateRequestBadge() {
        let count = SharingCoordinator.shared.totalPendingRequests
        viewControllers?.last?.tabBarItem.badgeValue = count > 0 ? "\(count)" : nil
    }

    private func nav(_ vc: UIViewController, title: String, symbol: String) -> UINavigationController {
        vc.title = title
        let nav = UINavigationController(rootViewController: vc)
        nav.tabBarItem = UITabBarItem(title: title, image: UIImage(systemName: symbol), tag: 0)
        nav.navigationBar.prefersLargeTitles = true
        let appearance = UINavigationBarAppearance()
        // Transparent, no background colour: the page behind already has it. An opaque bar
        // colour hid the large title behind it after scrolling down and back up.
        appearance.configureWithTransparentBackground()
        appearance.titleTextAttributes = [.foregroundColor: Palette.text]
        appearance.largeTitleTextAttributes = [.foregroundColor: Palette.text]
        nav.navigationBar.standardAppearance = appearance
        nav.navigationBar.scrollEdgeAppearance = appearance
        return nav
    }

    /// First launch: ask for the baby's name and birth date.
    private func showOnboardingIfNeeded() {
        guard presentedViewController == nil, Tracker.shared.babies().isEmpty else { return }
        let editor = BabyEditorViewController(baby: nil, isOnboarding: true)
        let nav = UINavigationController(rootViewController: editor)
        nav.isModalInPresentation = true
        present(nav, animated: true)
    }

    /// nursenap://log/<kind>?baby=<id>, nursenap://today
    func handle(url: URL) {
        guard url.scheme == AppConfig.urlScheme else { return }
        dismiss(animated: false)
        selectedIndex = 0
        let parts = url.pathComponents.filter { $0 != "/" }
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        if let id = query?.first(where: { $0.name == "baby" })?.value,
           let uuid = UUID(uuidString: id),
           let baby = Tracker.shared.baby(withID: uuid) {
            Tracker.shared.currentBaby = baby
        }
        if url.host == "log", let raw = parts.first, let kind = EventKind(rawValue: raw) {
            today.presentEditor(for: kind)
        }
    }
}
