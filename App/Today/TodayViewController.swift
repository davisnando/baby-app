import UIKit

/// Dashboard: tiles for each kind of event, then today's timeline.
final class TodayViewController: UIViewController, TileDelegate {
    private let scrollView = UIScrollView()
    private let content = UIStackView()
    private let summaryLabel = UILabel()

    private let feedingTile = BreastfeedingTile()
    private let sleepTile = SleepTile()
    private let diaperTile = DiaperTile()
    private lazy var bottleTile = QuickTile(kind: .bottle) { [weak self] kind in self?.presentEditor(for: kind) }
    private lazy var pumpTile = QuickTile(kind: .pump) { [weak self] kind in self?.presentEditor(for: kind) }
    private lazy var healthTile = QuickTile(
        kind: .growth,
        title: L("tile.health"),
        menuKinds: [.growth, .medicine, .temperature, .note]
    ) { [weak self] kind in self?.presentEditor(for: kind) }

    private let timelineHeader = UILabel()
    private let timelineCard = CardView(spacing: 0)
    private let emptyLabel = UILabel()

    private var ticker: Timer?
    private var baby: Baby?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Palette.background
        navigationItem.largeTitleDisplayMode = .always

        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        content.axis = .vertical
        content.spacing = 12
        content.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(content)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 4),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
            content.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 16),
            content.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -16),
        ])
        // Keep content readable on iPad.
        content.widthAnchor.constraint(lessThanOrEqualToConstant: 700).isActive = true

        summaryLabel.font = .rounded(.subheadline, weight: .medium)
        summaryLabel.textColor = Palette.secondaryText
        summaryLabel.numberOfLines = 0
        summaryLabel.adjustsFontForContentSizeCategory = true

        feedingTile.delegate = self
        sleepTile.delegate = self
        diaperTile.delegate = self

        let smallRow = UIStackView(arrangedSubviews: [bottleTile, pumpTile])
        smallRow.axis = .horizontal
        smallRow.distribution = .fillEqually
        smallRow.spacing = 12

        timelineHeader.text = L("today.timeline")
        timelineHeader.font = .rounded(.title3, weight: .bold)
        timelineHeader.textColor = Palette.text
        timelineHeader.adjustsFontForContentSizeCategory = true

        emptyLabel.text = L("today.empty")
        emptyLabel.font = .rounded(.body)
        emptyLabel.textColor = Palette.secondaryText
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0

        content.addArrangedSubview(summaryLabel)
        content.addArrangedSubview(feedingTile)
        content.addArrangedSubview(smallRow)
        content.addArrangedSubview(sleepTile)
        content.addArrangedSubview(diaperTile)
        content.addArrangedSubview(healthTile)
        content.setCustomSpacing(24, after: healthTile)
        content.addArrangedSubview(timelineHeader)
        content.addArrangedSubview(timelineCard)

        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: PersistenceController.dataChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: UIApplication.significantTimeChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: Units.changed, object: nil)
        reload()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        ticker?.invalidate()
        ticker = nil
    }

    @objc func reload() {
        let tracker = Tracker.shared
        let babies = tracker.babies()
        guard let baby = tracker.currentBaby else {
            self.baby = nil
            title = L("tab.today")
            navigationItem.leftBarButtonItem = nil
            navigationItem.rightBarButtonItem = nil
            content.isHidden = true
            return
        }
        self.baby = baby
        content.isHidden = false
        title = baby.displayName
        navigationItem.rightBarButtonItem = babyMenuItem(babies: babies, current: baby)

        let now = Date()
        feedingTile.update(baby: baby, now: now)
        sleepTile.update(baby: baby, now: now)
        diaperTile.update(baby: baby, now: now)
        bottleTile.update(baby: baby, now: now)
        pumpTile.update(baby: baby, now: now)
        healthTile.update(baby: baby, now: now)

        let summary = DaySummary.forDay(now, baby: baby)
        var parts: [String] = []
        if let birth = baby.birthDate { parts.append(Fmt.age(birthDate: birth, now: now)) }
        parts.append(L("summary.feeds %lld", summary.feeds))
        parts.append(L("summary.sleep %@", Fmt.duration(summary.sleepSeconds)))
        parts.append(L("summary.diapers %lld", summary.diapers))
        summaryLabel.text = parts.joined(separator: " · ")

        rebuildTimeline(baby: baby, now: now)
    }

    private func tick() {
        let now = Date()
        feedingTile.tick(now: now)
        sleepTile.tick(now: now)
    }

    private func babyMenuItem(babies: [Baby], current: Baby) -> UIBarButtonItem? {
        guard babies.count > 1 else { return nil }
        let actions = babies.map { baby in
            UIAction(title: baby.displayName, state: baby == current ? .on : .off) { _ in
                Tracker.shared.currentBaby = baby
                NotificationCenter.default.post(name: PersistenceController.dataChanged, object: nil)
            }
        }
        let item = UIBarButtonItem(image: UIImage(systemName: "person.2.circle"), menu: UIMenu(title: L("baby.switch"), children: actions))
        item.accessibilityLabel = L("baby.switch")
        return item
    }

    private func rebuildTimeline(baby: Baby, now: Date) {
        timelineCard.stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let events = Tracker.shared.events(for: baby, onDayOf: now)
        if events.isEmpty {
            timelineCard.stack.addArrangedSubview(emptyLabel)
            return
        }
        for (index, event) in events.enumerated() {
            let row = TimelineRowView()
            row.configure(with: event)
            row.addGestureRecognizer(TapGesture { [weak self] in self?.presentEditor(editing: event) })
            row.addInteraction(UIContextMenuInteraction(delegate: self))
            row.accessibilityIdentifier = event.objectID.uriRepresentation().absoluteString
            timelineCard.stack.addArrangedSubview(row)
            if index < events.count - 1 {
                let line = UIView()
                line.backgroundColor = Palette.separator
                line.heightAnchor.constraint(equalToConstant: 1 / UIScreen.main.scale).isActive = true
                timelineCard.stack.addArrangedSubview(line)
            }
        }
    }

    // MARK: - Editor

    func presentEditor(for kind: EventKind) {
        guard let baby else { return }
        let event = Tracker.shared.makeEvent(kind, baby: baby)
        presentEditor(for: event, isNew: true)
    }

    private func presentEditor(editing event: Event) {
        presentEditor(for: event, isNew: false)
    }

    private func presentEditor(for event: Event, isNew: Bool) {
        let editor = EventEditorViewController(event: event, isNew: isNew)
        editor.onDelete = { [weak self] snapshot in
            guard let self, let snapshot else { return }
            Toast.show(in: self.view, message: L("event.deleted")) { Tracker.shared.restore(snapshot) }
        }
        let nav = UINavigationController(rootViewController: editor)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    // MARK: - TileDelegate

    func tileWantsEditor(for kind: EventKind) {
        presentEditor(for: kind)
    }

    func tileDidLog(_ message: String, undo: (() -> Void)?) {
        Toast.show(in: view, message: message, undo: undo)
        ReviewPrompter.didLog(in: view)
    }

    private func event(for row: UIView) -> Event? {
        guard let id = row.accessibilityIdentifier, let url = URL(string: id),
              let objectID = PersistenceController.shared.container.persistentStoreCoordinator.managedObjectID(forURIRepresentation: url)
        else { return nil }
        return try? PersistenceController.shared.viewContext.existingObject(with: objectID) as? Event
    }
}

extension TodayViewController: UIContextMenuInteractionDelegate {
    func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
                                configurationForMenuAtLocation location: CGPoint) -> UIContextMenuConfiguration? {
        guard let row = interaction.view, let event = event(for: row) else { return nil }
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in
            UIMenu(children: [
                UIAction(title: L("common.edit"), image: UIImage(systemName: "pencil")) { [weak self] _ in
                    self?.presentEditor(editing: event)
                },
                UIAction(title: L("common.delete"), image: UIImage(systemName: "trash"), attributes: .destructive) { [weak self] _ in
                    guard let self, let snapshot = Tracker.shared.delete(event) else { return }
                    Toast.show(in: self.view, message: L("event.deleted")) { Tracker.shared.restore(snapshot) }
                },
            ])
        }
    }
}

/// Tap gesture that runs a closure.
final class TapGesture: UITapGestureRecognizer {
    private let handler: () -> Void

    init(_ handler: @escaping () -> Void) {
        self.handler = handler
        super.init(target: nil, action: nil)
        addTarget(self, action: #selector(fire))
    }

    @objc private func fire() { handler() }
}
