import UIKit

/// Add or edit a baby: name and birth date.
final class BabyEditorViewController: UITableViewController {
    private let baby: Baby?
    private let isOnboarding: Bool
    private let nameField = UITextField()
    private let datePicker = UIDatePicker()

    init(baby: Baby?, isOnboarding: Bool = false) {
        self.baby = baby
        self.isOnboarding = isOnboarding
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = isOnboarding ? L("onboarding.title") : (baby == nil ? L("baby.add") : L("baby.edit"))
        tableView.backgroundColor = Palette.background

        nameField.placeholder = L("baby.namePlaceholder")
        nameField.text = baby?.name
        nameField.font = .rounded(.body)
        nameField.autocapitalizationType = .words
        nameField.returnKeyType = .done
        nameField.addAction(UIAction { [weak self] _ in self?.nameField.resignFirstResponder() }, for: .editingDidEndOnExit)
        nameField.addAction(UIAction { [weak self] _ in self?.updateSaveButton() }, for: .editingChanged)

        datePicker.datePickerMode = .date
        datePicker.preferredDatePickerStyle = .inline
        datePicker.maximumDate = Date()
        datePicker.date = baby?.birthDate ?? Date()

        if !isOnboarding {
            navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .cancel, primaryAction: UIAction { [weak self] _ in
                self?.dismiss(animated: true)
            })
        }
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .save, primaryAction: UIAction { [weak self] _ in self?.save() })
        updateSaveButton()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if baby == nil { nameField.becomeFirstResponder() }
    }

    private func updateSaveButton() {
        let name = nameField.text?.trimmingCharacters(in: .whitespaces) ?? ""
        navigationItem.rightBarButtonItem?.isEnabled = !name.isEmpty
    }

    private func save() {
        let name = nameField.text?.trimmingCharacters(in: .whitespaces) ?? ""
        guard !name.isEmpty else { return }
        if let baby {
            Tracker.shared.updateBaby(baby, name: name, birthDate: datePicker.date)
        } else {
            let new = Tracker.shared.addBaby(name: name, birthDate: datePicker.date)
            Tracker.shared.currentBaby = new
        }
        dismiss(animated: true)
    }

    private func confirmDelete() {
        guard let baby else { return }
        let alert = UIAlertController(title: L("baby.deleteTitle %@", baby.displayName),
                                      message: L("baby.deleteMessage"), preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L("common.cancel"), style: .cancel))
        alert.addAction(UIAlertAction(title: L("common.delete"), style: .destructive) { [weak self] _ in
            Tracker.shared.deleteBaby(baby)
            self?.dismiss(animated: true)
        })
        present(alert, animated: true)
    }

    // MARK: - Table

    override func numberOfSections(in tableView: UITableView) -> Int { baby == nil ? 2 : 3 }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { 1 }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch section {
        case 0: return L("baby.name")
        case 1: return L("baby.birthDate")
        default: return nil
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        if isOnboarding && section == 1 { return L("onboarding.footer") }
        return nil
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.backgroundColor = Palette.card
        cell.selectionStyle = .none
        let view: UIView
        switch indexPath.section {
        case 0: view = nameField
        case 1: view = datePicker
        default:
            var config = UIButton.Configuration.plain()
            config.title = L("baby.delete")
            config.baseForegroundColor = .systemRed
            view = UIButton(configuration: config, primaryAction: UIAction { [weak self] _ in self?.confirmDelete() })
        }
        view.removeFromSuperview()
        view.translatesAutoresizingMaskIntoConstraints = false
        cell.contentView.addSubview(view)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.topAnchor),
            view.bottomAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.bottomAnchor),
            view.leadingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.trailingAnchor),
            view.heightAnchor.constraint(greaterThanOrEqualToConstant: 32),
        ])
        return cell
    }
}
