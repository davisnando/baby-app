import UIKit

final class SettingsViewController: UITableViewController {
    private enum Section: Int, CaseIterable {
        case babies, sharing, display, export, about
    }

    private var babies: [Baby] = []

    init() { super.init(style: .insetGrouped) }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.backgroundColor = Palette.background
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: PersistenceController.dataChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: ThemeController.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: SharingCoordinator.requestsChanged, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
        SharingCoordinator.shared.refreshRequests()
    }

    @objc private func reload() {
        babies = Tracker.shared.babies()
        tableView.reloadData()
    }

    override func numberOfSections(in tableView: UITableView) -> Int { Section.allCases.count }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section)! {
        case .babies: return babies.count + 1
        case .sharing: return babies.count
        case .display: return 2
        case .export: return 2
        case .about: return 1
        }
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section)! {
        case .babies: return L("settings.babies")
        case .sharing: return babies.isEmpty ? nil : L("settings.sharing")
        case .display: return L("settings.display")
        case .export: return L("settings.export")
        case .about: return nil
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch Section(rawValue: section)! {
        case .sharing: return babies.isEmpty ? nil : L("settings.sharingFooter")
        case .export: return L("settings.exportFooter")
        default: return nil
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)
        cell.backgroundColor = Palette.card
        var content = UIListContentConfiguration.valueCell()
        content.textProperties.color = Palette.text
        content.secondaryTextProperties.color = Palette.secondaryText

        switch Section(rawValue: indexPath.section)! {
        case .babies:
            if indexPath.row < babies.count {
                let baby = babies[indexPath.row]
                content.text = baby.displayName
                content.secondaryText = baby.birthDate.map { Fmt.age(birthDate: $0) }
                content.image = UIImage(systemName: baby == Tracker.shared.currentBaby ? "checkmark.circle.fill" : "circle")
                content.imageProperties.tintColor = Palette.accent
                cell.accessoryType = .detailButton
            } else {
                content.text = L("baby.add")
                content.textProperties.color = Palette.accent
                content.image = UIImage(systemName: "plus.circle.fill")
                content.imageProperties.tintColor = Palette.accent
            }
        case .sharing:
            let baby = babies[indexPath.row]
            let persistence = PersistenceController.shared
            content.text = L("share.with %@", baby.displayName)
            let requests = SharingCoordinator.shared.pendingRequests[baby.objectID] ?? 0
            if requests > 0 {
                content.secondaryText = L("share.requests %lld", requests)
                content.secondaryTextProperties.color = Palette.accent
            } else if persistence.isParticipantObject(baby) {
                content.secondaryText = L("share.sharedWithYou")
            } else if persistence.isShared(baby) {
                content.secondaryText = L("share.shared")
            } else {
                content.secondaryText = L("share.notShared")
            }
            content.image = UIImage(systemName: "person.2.fill")
            content.imageProperties.tintColor = Palette.accent
            cell.accessoryType = .disclosureIndicator
        case .display:
            if indexPath.row == 0 {
                content.text = L("settings.units")
                content.secondaryText = Units.setting.title
                content.image = UIImage(systemName: "ruler")
                cell.accessoryView = menuButton(options: UnitSystem.allCases.map { option in
                    UIAction(title: option.title, state: option == Units.setting ? .on : .off) { [weak self] _ in
                        Units.setting = option
                        self?.reload()
                    }
                }, title: Units.setting.title)
            } else {
                content.text = L("settings.nightMode")
                content.image = UIImage(systemName: "moon.stars")
                cell.accessoryView = menuButton(options: NightModeSetting.allCases.map { option in
                    UIAction(title: option.title, state: option == ThemeController.shared.setting ? .on : .off) { [weak self] _ in
                        ThemeController.shared.setting = option
                        self?.reload()
                    }
                }, title: ThemeController.shared.setting.title)
            }
            content.secondaryText = nil
            content.imageProperties.tintColor = Palette.accent
            cell.selectionStyle = .none
        case .export:
            content.text = indexPath.row == 0 ? L("export.csv") : L("export.pdf")
            content.image = UIImage(systemName: indexPath.row == 0 ? "tablecells" : "doc.richtext")
            content.imageProperties.tintColor = Palette.accent
        case .about:
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
            content.text = L("settings.version")
            content.secondaryText = version
            cell.selectionStyle = .none
        }
        cell.contentConfiguration = content
        return cell
    }

    private func menuButton(options: [UIAction], title: String) -> UIButton {
        var config = UIButton.Configuration.plain()
        config.title = title
        config.image = UIImage(systemName: "chevron.up.chevron.down")
        config.imagePlacement = .trailing
        config.imagePadding = 4
        config.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(scale: .small)
        let button = UIButton(configuration: config)
        button.menu = UIMenu(children: options)
        button.showsMenuAsPrimaryAction = true
        button.sizeToFit()
        return button
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch Section(rawValue: indexPath.section)! {
        case .babies:
            if indexPath.row < babies.count {
                Tracker.shared.currentBaby = babies[indexPath.row]
                NotificationCenter.default.post(name: PersistenceController.dataChanged, object: nil)
            } else {
                presentBabyEditor(nil)
            }
        case .sharing:
            let cell = tableView.cellForRow(at: indexPath)
            SharingCoordinator.shared.presentSharing(for: babies[indexPath.row], from: self, sourceView: cell)
        case .export:
            export(pdf: indexPath.row == 1, sourceView: tableView.cellForRow(at: indexPath))
        default:
            break
        }
    }

    override func tableView(_ tableView: UITableView, accessoryButtonTappedForRowWith indexPath: IndexPath) {
        guard indexPath.section == Section.babies.rawValue, indexPath.row < babies.count else { return }
        presentBabyEditor(babies[indexPath.row])
    }

    private func presentBabyEditor(_ baby: Baby?) {
        present(UINavigationController(rootViewController: BabyEditorViewController(baby: baby)), animated: true)
    }

    private func export(pdf: Bool, sourceView: UIView?) {
        guard let baby = Tracker.shared.currentBaby else { return }
        do {
            let url = pdf ? try PDFReportGenerator.export(baby: baby) : try CSVExporter.export(baby: baby)
            let share = UIActivityViewController(activityItems: [url], applicationActivities: nil)
            share.popoverPresentationController?.sourceView = sourceView ?? view
            present(share, animated: true)
        } catch {
            let alert = UIAlertController(title: L("export.failed"), message: error.localizedDescription, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: L("common.ok"), style: .default))
            present(alert, animated: true)
        }
    }
}
