import UIKit

/// Adds or edits one event. New events can be backdated.
/// Values are kept in local state and written to the event only on Save.
final class EventEditorViewController: UITableViewController, UIAdaptivePresentationControllerDelegate {
    var onDelete: ((EventSnapshot?) -> Void)?

    private let event: Event
    private let isNew: Bool
    private let kind: EventKind

    // Draft values (stored units: seconds, ml, kg, cm, °C).
    private var start: Date
    private var end: Date
    private var leftMinutes: Double
    private var rightMinutes: Double
    private var endedOn: BreastSide
    private var volume: Double
    private var bottleContent: BottleContent
    private var leftML: Double
    private var rightML: Double
    private var sleepType: SleepType
    private var diaperType: DiaperType
    private var weight: Double
    private var length: Double
    private var head: Double
    private var medicineName: String
    private var dose: String
    private var temperature: Double
    private var note: String

    private enum Row {
        case start, end, running
        case leftMinutes, rightMinutes, endedOn
        case volume, bottleContent
        case leftML, rightML
        case sleepType, diaperType
        case weight, length, head
        case medicineName, dose, temperature
        case note
        case delete
    }

    private var sections: [[Row]] = []

    init(event: Event, isNew: Bool) {
        self.event = event
        self.isNew = isNew
        self.kind = event.eventKind
        let now = Date()

        switch event.eventKind {
        case .breastFeed where isNew:
            start = now.addingTimeInterval(-15 * 60)
        case .sleep where isNew:
            start = now.addingTimeInterval(-60 * 60)
        default:
            start = event.start
        }
        end = event.endDate ?? now
        leftMinutes = (event.leftSeconds / 60).rounded()
        rightMinutes = (event.rightSeconds / 60).rounded()
        endedOn = event.endingSide ?? .left
        volume = event.volumeML
        bottleContent = event.bottle ?? .breastMilk
        leftML = event.leftML
        rightML = event.rightML
        sleepType = event.sleep ?? SleepType.suggested(for: start)
        diaperType = event.diaper ?? .wet
        weight = event.weightKg
        length = event.lengthCm
        head = event.headCm
        medicineName = event.medicineName ?? ""
        dose = event.dose ?? ""
        temperature = event.temperatureC
        note = event.note ?? ""

        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = kind.title
        tableView.backgroundColor = Palette.background
        tableView.keyboardDismissMode = .interactive
        navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .cancel, primaryAction: UIAction { [weak self] _ in self?.cancel() })
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .save, primaryAction: UIAction { [weak self] _ in self?.save() })
        navigationController?.presentationController?.delegate = self
        buildSections()
    }

    private func buildSections() {
        var main: [Row] = [.start]
        switch kind {
        case .breastFeed:
            if event.isRunning {
                main.append(.running)
            } else {
                main += [.leftMinutes, .rightMinutes, .endedOn]
            }
        case .sleep:
            main.append(event.isRunning ? .running : .end)
            main.append(.sleepType)
        case .bottle:
            main += [.volume, .bottleContent]
        case .pump:
            main += [.leftML, .rightML]
        case .diaper:
            main.append(.diaperType)
        case .growth:
            main += [.weight, .length, .head]
        case .medicine:
            main += [.medicineName, .dose]
        case .temperature:
            main.append(.temperature)
        case .note:
            break
        }
        sections = [main, [.note]]
        if !isNew { sections.append([.delete]) }
    }

    // MARK: - Actions

    private func cancel() {
        discardIfNew()
        dismiss(animated: true)
    }

    private func discardIfNew() {
        if isNew, event.isInserted {
            event.managedObjectContext?.delete(event)
        }
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        discardIfNew()
    }

    private func save() {
        view.endEditing(true)
        if kind == .sleep, !event.isRunning, end < start {
            showError(L("editor.endBeforeStart"))
            return
        }

        event.start = start
        switch kind {
        case .breastFeed:
            if !event.isRunning {
                var leftSec = leftMinutes * 60
                var rightSec = rightMinutes * 60
                if leftSec + rightSec == 0 {
                    // No minutes typed: count the time since start on the side it ended on.
                    let elapsed = max(60, Date().timeIntervalSince(start))
                    if endedOn == .left { leftSec = elapsed } else { rightSec = elapsed }
                }
                event.leftSeconds = leftSec
                event.rightSeconds = rightSec
                event.breastLastSide = endedOn
                event.breastActiveSide = nil
                event.activeSideSince = nil
                event.endDate = start.addingTimeInterval(leftSec + rightSec)
            }
        case .sleep:
            if !event.isRunning { event.endDate = end }
            event.sleep = sleepType
        case .bottle:
            event.volumeML = volume
            event.bottle = bottleContent
        case .pump:
            event.leftML = leftML
            event.rightML = rightML
        case .diaper:
            event.diaper = diaperType
        case .growth:
            event.weightKg = weight
            event.lengthCm = length
            event.headCm = head
        case .medicine:
            event.medicineName = medicineName
            event.dose = dose
        case .temperature:
            event.temperatureC = temperature
        case .note:
            break
        }
        if !kind.isTimed { event.endDate = start }
        event.note = note.isEmpty ? nil : note
        event.touch()
        Tracker.shared.save()
        dismiss(animated: true)
    }

    private func deleteEvent() {
        let snapshot = Tracker.shared.delete(event)
        let onDelete = self.onDelete
        dismiss(animated: true) { onDelete?(snapshot) }
    }

    private func stopRunning() {
        Tracker.shared.stop(event)
        end = event.endDate ?? Date()
        buildSections()
        tableView.reloadData()
    }

    private func showError(_ message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L("common.ok"), style: .default))
        present(alert, animated: true)
    }

    // MARK: - Table

    override func numberOfSections(in tableView: UITableView) -> Int { sections.count }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections[section].count
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        guard section == 0 else { return nil }
        if kind == .breastFeed && !event.isRunning { return L("editor.breastFooter") }
        return nil
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let row = sections[indexPath.section][indexPath.row]
        let cell: UITableViewCell
        switch row {
        case .start:
            cell = dateCell(L(kind.isTimed ? "editor.start" : "editor.time"), date: start) { [weak self] in self?.start = $0 }
        case .end:
            cell = dateCell(L("editor.end"), date: end) { [weak self] in self?.end = $0 }
        case .running:
            cell = buttonCell(L("editor.stopRunning"), color: Palette.accent) { [weak self] in self?.stopRunning() }
        case .leftMinutes:
            cell = numberCell(L("editor.leftMinutes"), unit: L("unit.min"), value: leftMinutes, digits: 0) { [weak self] in self?.leftMinutes = $0 }
        case .rightMinutes:
            cell = numberCell(L("editor.rightMinutes"), unit: L("unit.min"), value: rightMinutes, digits: 0) { [weak self] in self?.rightMinutes = $0 }
        case .endedOn:
            cell = segmentCell(L("editor.endedOn"), items: BreastSide.allCases.map(\.title),
                               selected: BreastSide.allCases.firstIndex(of: endedOn) ?? 0) { [weak self] in
                self?.endedOn = BreastSide.allCases[$0]
            }
        case .volume:
            cell = numberCell(L("editor.amount"), unit: Units.volumeSymbol, value: Units.displayVolume(volume), digits: Units.isMetric ? 0 : 1) { [weak self] in
                self?.volume = Units.ml(fromDisplay: $0)
            }
        case .bottleContent:
            cell = segmentCell(nil, items: BottleContent.allCases.map(\.title),
                               selected: BottleContent.allCases.firstIndex(of: bottleContent) ?? 0) { [weak self] in
                self?.bottleContent = BottleContent.allCases[$0]
            }
        case .leftML:
            cell = numberCell(BreastSide.left.title, unit: Units.volumeSymbol, value: Units.displayVolume(leftML), digits: Units.isMetric ? 0 : 1) { [weak self] in
                self?.leftML = Units.ml(fromDisplay: $0)
            }
        case .rightML:
            cell = numberCell(BreastSide.right.title, unit: Units.volumeSymbol, value: Units.displayVolume(rightML), digits: Units.isMetric ? 0 : 1) { [weak self] in
                self?.rightML = Units.ml(fromDisplay: $0)
            }
        case .sleepType:
            cell = segmentCell(nil, items: SleepType.allCases.map(\.title),
                               selected: SleepType.allCases.firstIndex(of: sleepType) ?? 0) { [weak self] in
                self?.sleepType = SleepType.allCases[$0]
            }
        case .diaperType:
            cell = segmentCell(nil, items: DiaperType.allCases.map(\.title),
                               selected: DiaperType.allCases.firstIndex(of: diaperType) ?? 0) { [weak self] in
                self?.diaperType = DiaperType.allCases[$0]
            }
        case .weight:
            cell = numberCell(L("growth.weight"), unit: Units.weightSymbol, value: Units.displayWeight(weight), digits: 3) { [weak self] in
                self?.weight = Units.kg(fromDisplay: $0)
            }
        case .length:
            cell = numberCell(L("growth.length"), unit: Units.lengthSymbol, value: Units.displayLength(length), digits: 1) { [weak self] in
                self?.length = Units.cm(fromDisplay: $0)
            }
        case .head:
            cell = numberCell(L("growth.head"), unit: Units.lengthSymbol, value: Units.displayLength(head), digits: 1) { [weak self] in
                self?.head = Units.cm(fromDisplay: $0)
            }
        case .medicineName:
            cell = textCell(L("medicine.name"), text: medicineName, placeholder: L("medicine.namePlaceholder")) { [weak self] in self?.medicineName = $0 }
        case .dose:
            cell = textCell(L("medicine.dose"), text: dose, placeholder: L("medicine.dosePlaceholder")) { [weak self] in self?.dose = $0 }
        case .temperature:
            cell = numberCell(L("kind.temperature"), unit: Units.temperatureSymbol, value: Units.displayTemperature(temperature), digits: 1) { [weak self] in
                self?.temperature = Units.celsius(fromDisplay: $0)
            }
        case .note:
            cell = textCell(L("kind.note"), text: note, placeholder: L("editor.notePlaceholder")) { [weak self] in self?.note = $0 }
        case .delete:
            cell = buttonCell(L("common.delete"), color: .systemRed) { [weak self] in self?.deleteEvent() }
        }
        cell.backgroundColor = Palette.card
        cell.selectionStyle = .none
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        tableView.cellForRow(at: indexPath)?.contentView.subviews
            .compactMap { $0 as? UIStackView }.first?.arrangedSubviews
            .compactMap { $0 as? UITextField }.first?.becomeFirstResponder()
    }

    // MARK: - Cells

    private func titleLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .rounded(.body)
        label.textColor = Palette.text
        label.adjustsFontForContentSizeCategory = true
        label.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        return label
    }

    private func rowCell(_ views: [UIView]) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        let stack = UIStackView(arrangedSubviews: views)
        stack.spacing = 12
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        cell.contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.trailingAnchor),
            stack.heightAnchor.constraint(greaterThanOrEqualToConstant: 36),
        ])
        return cell
    }

    private func dateCell(_ title: String, date: Date, onChange: @escaping (Date) -> Void) -> UITableViewCell {
        let picker = UIDatePicker()
        picker.datePickerMode = .dateAndTime
        picker.preferredDatePickerStyle = .compact
        picker.maximumDate = Date().addingTimeInterval(60)
        picker.date = date
        picker.addAction(UIAction { [weak picker] _ in if let picker { onChange(picker.date) } }, for: .valueChanged)
        return rowCell([titleLabel(title), UIView(), picker])
    }

    private func numberCell(_ title: String, unit: String, value: Double, digits: Int, onChange: @escaping (Double) -> Void) -> UITableViewCell {
        let field = UITextField()
        field.text = Units.fieldText(value, digits: digits)
        field.placeholder = "0"
        field.keyboardType = digits == 0 ? .numberPad : .decimalPad
        field.textAlignment = .right
        field.font = .timer(.body, weight: .medium)
        field.textColor = Palette.text
        field.accessibilityLabel = title
        field.addAction(UIAction { [weak field] _ in onChange(Units.parse(field?.text) ?? 0) }, for: .editingChanged)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let unitLabel = UILabel()
        unitLabel.text = unit
        unitLabel.textColor = Palette.secondaryText
        unitLabel.font = .rounded(.body)
        unitLabel.setContentHuggingPriority(.required, for: .horizontal)
        return rowCell([titleLabel(title), field, unitLabel])
    }

    private func textCell(_ title: String, text: String, placeholder: String, onChange: @escaping (String) -> Void) -> UITableViewCell {
        let field = UITextField()
        field.text = text
        field.placeholder = placeholder
        field.textAlignment = .right
        field.font = .rounded(.body)
        field.textColor = Palette.text
        field.accessibilityLabel = title
        field.returnKeyType = .done
        field.addAction(UIAction { [weak field] _ in onChange(field?.text ?? "") }, for: .editingChanged)
        field.addAction(UIAction { [weak field] _ in field?.resignFirstResponder() }, for: .editingDidEndOnExit)
        return rowCell([titleLabel(title), field])
    }

    private func segmentCell(_ title: String?, items: [String], selected: Int, onChange: @escaping (Int) -> Void) -> UITableViewCell {
        let control = UISegmentedControl(items: items)
        control.selectedSegmentIndex = selected
        control.addAction(UIAction { [weak control] _ in onChange(control?.selectedSegmentIndex ?? 0) }, for: .valueChanged)
        var views: [UIView] = []
        if let title { views += [titleLabel(title), UIView()] }
        views.append(control)
        return rowCell(views)
    }

    private func buttonCell(_ title: String, color: UIColor, action: @escaping () -> Void) -> UITableViewCell {
        var config = UIButton.Configuration.plain()
        config.title = title
        config.baseForegroundColor = color
        let button = UIButton(configuration: config, primaryAction: UIAction { _ in action() })
        return rowCell([UIView(), button, UIView()])
    }
}
