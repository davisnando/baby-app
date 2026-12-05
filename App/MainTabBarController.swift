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
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        showOnboardingIfNeeded()
    }

    private func nav(_ vc: UIViewController, title: String, symbol: String) -> UINavigationController {
        vc.title = title
        let nav = UINavigationController(rootViewController: vc)
        nav.tabBarItem = UITabBarItem(title: title, image: UIImage(systemName: symbol), tag: 0)
        nav.navigationBar.prefersLargeTitles = true
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundColor = Palette.background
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
