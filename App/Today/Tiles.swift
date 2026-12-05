import UIKit

/// What a tile can ask the Today screen to do.
@MainActor
protocol TileDelegate: AnyObject {
    func tileWantsEditor(for kind: EventKind)
    func tileDidLog(_ message: String, undo: (() -> Void)?)
}

// MARK: - Breastfeeding

@MainActor
final class BreastfeedingTile: CardView {
    weak var delegate: TileDelegate?
    private var baby: Baby?
    private var running: Event?

    private let header = TileHeader(kind: .breastFeed)
    private let timerLabel = UILabel()
    private let sideLabel = UILabel()
    private lazy var leftButton = PillButton(title: BreastSide.left.title, color: Palette.feeding) { [weak self] in self?.start(.left) }
    private lazy var rightButton = PillButton(title: BreastSide.right.title, color: Palette.feeding) { [weak self] in self?.start(.right) }
    private lazy var switchButton = PillButton(title: L("feed.switch"), color: Palette.feeding, symbol: "arrow.left.arrow.right") { [weak self] in self?.switchSide() }
    private lazy var pauseButton = PillButton(title: L("timer.pause"), color: Palette.feeding, symbol: "pause.fill") { [weak self] in self?.pause() }
    private lazy var stopButton = PillButton(title: L("timer.stop"), color: Palette.feeding, style: .filled, symbol: "stop.fill") { [weak self] in self?.stop() }
    private let idleRow = UIStackView()
    private let runningRow = UIStackView()
    private let timerStack = UIStackView()

    init() {
        super.init(spacing: 14)
        timerLabel.font = .timer(.largeTitle, weight: .bold)
        timerLabel.textColor = Palette.text
        timerLabel.adjustsFontForContentSizeCategory = true
        sideLabel.font = .rounded(.headline, weight: .medium)
        sideLabel.textColor = Palette.feeding
        sideLabel.adjustsFontForContentSizeCategory = true

        timerStack.axis = .horizontal
        timerStack.alignment = .firstBaseline
        timerStack.spacing = 12
        timerStack.addArrangedSubview(timerLabel)
        timerStack.addArrangedSubview(sideLabel)

        for row in [idleRow, runningRow] {
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 10
        }
        idleRow.addArrangedSubview(leftButton)
        idleRow.addArrangedSubview(rightButton)
        runningRow.addArrangedSubview(switchButton)
        runningRow.addArrangedSubview(pauseButton)
        runningRow.addArrangedSubview(stopButton)

        stack.addArrangedSubview(header)
        stack.addArrangedSubview(timerStack)
        stack.addArrangedSubview(idleRow)
        stack.addArrangedSubview(runningRow)

        let addButton = UIButton(type: .system)
        addButton.setImage(UIImage(systemName: "plus.circle.fill"), for: .normal)
        addButton.tintColor = Palette.feeding
        addButton.accessibilityLabel = L("feed.addPast")
        addButton.addAction(UIAction { [weak self] _ in self?.delegate?.tileWantsEditor(for: .breastFeed) }, for: .touchUpInside)
        header.addArrangedSubview(UIView())
        header.addArrangedSubview(addButton)
    }

    required init?(coder: NSCoder) { fatalError() }

    func update(baby: Baby, now: Date) {
        self.baby = baby
        let tracker = Tracker.shared
        running = tracker.runningEvent(for: baby, kind: .breastFeed)

        if let running {
            header.subtitleLabel.text = L("feed.startedAt %@", Fmt.time(running.start))
            timerLabel.text = Fmt.clock(running.duration(at: now))
            if let side = running.breastActiveSide {
                sideLabel.text = "\(side.title) \(Fmt.clock(running.seconds(on: side, at: now)))"
                pauseButton.setTitle(L("timer.pause"))
                pauseButton.configuration?.image = UIImage(systemName: "pause.fill")
            } else {
                sideLabel.text = L("timer.paused")
                pauseButton.setTitle(L("timer.resume"))
                pauseButton.configuration?.image = UIImage(systemName: "play.fill")
            }
            timerStack.isHidden = false
            idleRow.isHidden = true
            runningRow.isHidden = false
        } else {
            let lastFeed = tracker.lastFeed(for: baby)
            let next = tracker.nextSide(for: baby)
            var subtitle = lastFeed.map { L("feed.last %@", Fmt.ago($0.endDate ?? $0.start, now: now)) } ?? L("feed.none")
            if let next { subtitle += " · " + L("feed.next %@", next.title) }
            header.subtitleLabel.text = subtitle
            leftButton.setTitle(L("feed.start %@", BreastSide.left.title))
            rightButton.setTitle(L("feed.start %@", BreastSide.right.title))
            leftButton.setEmphasized(next == .left)
            rightButton.setEmphasized(next == .right)
            timerStack.isHidden = true
            idleRow.isHidden = false
            runningRow.isHidden = true
        }
    }

    /// Updates only the counting labels; called every second.
    func tick(now: Date) {
        guard let running, running.isRunning else { return }
        timerLabel.text = Fmt.clock(running.duration(at: now))
        if let side = running.breastActiveSide {
            sideLabel.text = "\(side.title) \(Fmt.clock(running.seconds(on: side, at: now)))"
        }
    }

    private func start(_ side: BreastSide) {
        guard let baby else { return }
        Tracker.shared.startBreastFeed(baby: baby, side: side)
    }

    private func switchSide() {
        guard let running else { return }
        Tracker.shared.switchSide(running)
    }

    private func pause() {
        guard let running else { return }
        Tracker.shared.pauseOrResume(running)
    }

    private func stop() {
        guard let running else { return }
        Tracker.shared.stop(running)
        delegate?.tileDidLog(L("feed.saved %@", Fmt.duration(running.duration())), undo: nil)
    }
}

// MARK: - Sleep

@MainActor
final class SleepTile: CardView {
    weak var delegate: TileDelegate?
    private var baby: Baby?
    private var since: Date?

    private let header = TileHeader(kind: .sleep)
    private let timerLabel = UILabel()
    private lazy var toggleButton = PillButton(title: L("sleep.start"), color: Palette.sleep, symbol: "moon.fill") { [weak self] in self?.toggle() }

    init() {
        super.init(spacing: 14)
        timerLabel.font = .timer(.title1, weight: .bold)
        timerLabel.textColor = Palette.text
        timerLabel.adjustsFontForContentSizeCategory = true
        stack.addArrangedSubview(header)
        stack.addArrangedSubview(timerLabel)
        stack.addArrangedSubview(toggleButton)

        let addButton = UIButton(type: .system)
        addButton.setImage(UIImage(systemName: "plus.circle.fill"), for: .normal)
        addButton.tintColor = Palette.sleep
        addButton.accessibilityLabel = L("sleep.addPast")
        addButton.addAction(UIAction { [weak self] _ in self?.delegate?.tileWantsEditor(for: .sleep) }, for: .touchUpInside)
        header.addArrangedSubview(UIView())
        header.addArrangedSubview(addButton)
    }

    required init?(coder: NSCoder) { fatalError() }

    private var asleep = false

    func update(baby: Baby, now: Date) {
        self.baby = baby
        let state = Tracker.shared.sleepState(for: baby)
        asleep = state.asleep
        since = state.since
        if asleep {
            header.subtitleLabel.text = L("sleep.asleepSince %@", Fmt.time(state.since ?? now))
            toggleButton.setTitle(L("sleep.wakeUp"))
            toggleButton.configuration?.image = UIImage(systemName: "sun.max.fill")
        } else {
            header.subtitleLabel.text = state.since.map { L("sleep.awakeSince %@", Fmt.time($0)) } ?? L("sleep.none")
            toggleButton.setTitle(L("sleep.start"))
            toggleButton.configuration?.image = UIImage(systemName: "moon.fill")
        }
        tick(now: now)
    }

    func tick(now: Date) {
        guard let since else {
            timerLabel.isHidden = true
            return
        }
        timerLabel.isHidden = false
        let elapsed = now.timeIntervalSince(since)
        timerLabel.text = asleep ? Fmt.clock(elapsed) : L("sleep.awakeFor %@", Fmt.duration(elapsed))
    }

    private func toggle() {
        guard let baby else { return }
        let event = Tracker.shared.toggleSleep(baby: baby)
        if !event.isRunning {
            delegate?.tileDidLog(L("sleep.saved %@", Fmt.duration(event.duration())), undo: nil)
        }
    }
}

// MARK: - Diapers

@MainActor
final class DiaperTile: CardView {
    weak var delegate: TileDelegate?
    private var baby: Baby?
    private let header = TileHeader(kind: .diaper)

    init() {
        super.init(spacing: 14)
        stack.addArrangedSubview(header)
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.spacing = 10
        for type in DiaperType.allCases {
            row.addArrangedSubview(PillButton(title: type.title, color: Palette.diaper) { [weak self] in self?.log(type) })
        }
        stack.addArrangedSubview(row)

        let addButton = UIButton(type: .system)
        addButton.setImage(UIImage(systemName: "plus.circle.fill"), for: .normal)
        addButton.tintColor = Palette.diaper
        addButton.accessibilityLabel = L("diaper.addPast")
        addButton.addAction(UIAction { [weak self] _ in self?.delegate?.tileWantsEditor(for: .diaper) }, for: .touchUpInside)
        header.addArrangedSubview(UIView())
        header.addArrangedSubview(addButton)
    }

    required init?(coder: NSCoder) { fatalError() }

    func update(baby: Baby, now: Date) {
        self.baby = baby
        if let last = Tracker.shared.lastEvent(for: baby, kinds: [.diaper]) {
            header.subtitleLabel.text = L("diaper.last %@ %@", (last.diaper ?? .wet).title, Fmt.ago(last.start, now: now))
        } else {
            header.subtitleLabel.text = L("diaper.none")
        }
    }

    private func log(_ type: DiaperType) {
        guard let baby else { return }
        let event = Tracker.shared.logDiaper(baby: baby, type: type)
        delegate?.tileDidLog(L("diaper.saved %@", type.title)) { [weak event] in
            if let event, !event.isDeleted { Tracker.shared.delete(event) }
        }
    }
}

// MARK: - Small quick tiles (bottle, pump, health)

@MainActor
final class QuickTile: CardView {
    private let header: TileHeader
    private let kinds: [EventKind]

    init(kind: EventKind, title: String? = nil, menuKinds: [EventKind] = [], onTap: @escaping (EventKind) -> Void) {
        header = TileHeader(kind: kind, title: title)
        kinds = menuKinds.isEmpty ? [kind] : menuKinds
        super.init(spacing: 12)
        stack.addArrangedSubview(header)

        let color = Palette.color(for: kind)
        let button = PillButton(title: L("common.add"), color: color, symbol: "plus") {
            if menuKinds.isEmpty { onTap(kind) }
        }
        if !menuKinds.isEmpty {
            button.menu = UIMenu(children: menuKinds.map { k in
                UIAction(title: k.title, image: UIImage(systemName: k.symbol)) { _ in onTap(k) }
            })
            button.showsMenuAsPrimaryAction = true
        }
        stack.addArrangedSubview(button)
    }

    required init?(coder: NSCoder) { fatalError() }

    func update(baby: Baby, now: Date) {
        if let last = Tracker.shared.lastEvent(for: baby, kinds: kinds) {
            let detail = EventText.detail(last)
            let ago = Fmt.ago(last.start, now: now)
            header.subtitleLabel.text = kinds.count > 1
                ? "\(EventText.title(last)) · \(ago)"
                : (detail.isEmpty ? ago : "\(detail) · \(ago)")
        } else {
            header.subtitleLabel.text = L("common.nothingYet")
        }
    }
}
