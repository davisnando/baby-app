import UIKit

/// Browse past days: summary for the day plus every event, with swipe to delete.
final class HistoryViewController: UITableViewController {
    private var day = Calendar.current.startOfDay(for: Date())
    private var events: [Event] = []
    private let summaryLabel = UILabel()
    private let datePicker = UIDatePicker()

    init() { super.init(style: .insetGrouped) }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.backgroundColor = Palette.background
        tableView.register(TimelineCell.self, forCellReuseIdentifier: TimelineCell.reuseID)

        datePicker.datePickerMode = .date
        datePicker.preferredDatePickerStyle = .compact
        datePicker.maximumDate = Date()
        datePicker.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.day = Calendar.current.startOfDay(for: self.datePicker.date)
            self.reload()
        }, for: .valueChanged)

        let previous = UIBarButtonItem(image: UIImage(systemName: "chevron.left"), primaryAction: UIAction { [weak self] _ in self?.move(by: -1) })
        previous.accessibilityLabel = L("history.previousDay")
        let next = UIBarButtonItem(image: UIImage(systemName: "chevron.right"), primaryAction: UIAction { [weak self] _ in self?.move(by: 1) })
        next.accessibilityLabel = L("history.nextDay")
        navigationItem.rightBarButtonItems = [next, UIBarButtonItem(customView: datePicker), previous]

        summaryLabel.numberOfLines = 0
        summaryLabel.font = .rounded(.subheadline, weight: .medium)
        summaryLabel.textColor = Palette.secondaryText
        summaryLabel.adjustsFontForContentSizeCategory = true

        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: PersistenceController.dataChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: Units.changed, object: nil)
        reload()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    private func move(by days: Int) {
        guard let newDay = Calendar.current.date(byAdding: .day, value: days, to: day),
              newDay <= Date() else { return }
        day = newDay
        reload()
    }

    @objc private func reload() {
        datePicker.date = day
        guard let baby = Tracker.shared.currentBaby else {
            events = []
            tableView.reloadData()
            return
        }
        events = Tracker.shared.events(for: baby, onDayOf: day)
        let s = DaySummary.forDay(day, baby: baby)
        var lines = [
            L("summary.feeds %lld", s.feeds) + " · " + L("summary.breast %@", Fmt.duration(s.breastSeconds))
                + (s.bottleML > 0 ? " · " + L("summary.bottle %@", Units.volume(s.bottleML)) : ""),
            L("summary.sleep %@", Fmt.duration(s.sleepSeconds)) + " · " + L("summary.naps %lld", s.naps),
            L("summary.diapers %lld", s.diapers) + " · " + L("summary.wetDirty %lld %lld", s.wet, s.dirty),
        ]
        if s.pumpML > 0 { lines.append(L("summary.pumped %@", Units.volume(s.pumpML))) }
        summaryLabel.text = lines.joined(separator: "\n")
        tableView.reloadData()
    }

    // MARK: - Table

    override func numberOfSections(in tableView: UITableView) -> Int { 2 }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? 1 : max(events.count, 1)
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? Fmt.day(day) : L("history.events")
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if indexPath.section == 0 {
            let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
            cell.backgroundColor = Palette.card
            cell.selectionStyle = .none
            summaryLabel.removeFromSuperview()
            summaryLabel.translatesAutoresizingMaskIntoConstraints = false
            cell.contentView.addSubview(summaryLabel)
            NSLayoutConstraint.activate([
                summaryLabel.topAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.topAnchor),
                summaryLabel.bottomAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.bottomAnchor),
                summaryLabel.leadingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.leadingAnchor),
                summaryLabel.trailingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.trailingAnchor),
            ])
            return cell
        }
        if events.isEmpty {
            let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
            var content = cell.defaultContentConfiguration()
            content.text = L("history.empty")
            content.textProperties.color = Palette.secondaryText
            cell.contentConfiguration = content
            cell.backgroundColor = Palette.card
            cell.selectionStyle = .none
            return cell
        }
        let cell = tableView.dequeueReusableCell(withIdentifier: TimelineCell.reuseID, for: indexPath) as! TimelineCell
        cell.row.configure(with: events[indexPath.row])
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.section == 1, !events.isEmpty else { return }
        let editor = EventEditorViewController(event: events[indexPath.row], isNew: false)
        editor.onDelete = { [weak self] snapshot in self?.showUndo(snapshot) }
        let nav = UINavigationController(rootViewController: editor)
        nav.sheetPresentationController?.detents = [.medium(), .large()]
        present(nav, animated: true)
    }

    override func tableView(_ tableView: UITableView,
                            trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard indexPath.section == 1, !events.isEmpty else { return nil }
        let event = events[indexPath.row]
        let delete = UIContextualAction(style: .destructive, title: L("common.delete")) { [weak self] _, _, done in
            let snapshot = Tracker.shared.delete(event)
            self?.showUndo(snapshot)
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [delete])
    }

    private func showUndo(_ snapshot: EventSnapshot?) {
        guard let snapshot, let host = navigationController?.view ?? view else { return }
        Toast.show(in: host, message: L("event.deleted")) { Tracker.shared.restore(snapshot) }
    }
}
