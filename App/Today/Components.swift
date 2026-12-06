import UIKit

/// Rounded card used for every tile.
class CardView: UIView {
    let stack = UIStackView()

    init(spacing: CGFloat = 10) {
        super.init(frame: .zero)
        backgroundColor = Palette.card
        layer.cornerRadius = 20
        layer.cornerCurve = .continuous
        stack.axis = .vertical
        stack.spacing = spacing
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }
}

/// Icon + title + optional trailing accessory, at the top of a tile.
final class TileHeader: UIStackView {
    let titleLabel = UILabel()
    let subtitleLabel = UILabel()
    private let icon = UIImageView()

    init(kind: EventKind, title: String? = nil) {
        super.init(frame: .zero)
        axis = .horizontal
        spacing = 10
        alignment = .center

        let color = Palette.color(for: kind)
        icon.image = UIImage(systemName: kind.symbol, withConfiguration: UIImage.SymbolConfiguration(textStyle: .headline))
        icon.tintColor = color
        icon.contentMode = .center
        let iconBackground = UIView()
        iconBackground.backgroundColor = Palette.tint(color)
        iconBackground.layer.cornerRadius = 10
        iconBackground.translatesAutoresizingMaskIntoConstraints = false
        icon.translatesAutoresizingMaskIntoConstraints = false
        iconBackground.addSubview(icon)
        NSLayoutConstraint.activate([
            iconBackground.widthAnchor.constraint(equalToConstant: 34),
            iconBackground.heightAnchor.constraint(equalToConstant: 34),
            icon.centerXAnchor.constraint(equalTo: iconBackground.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: iconBackground.centerYAnchor),
        ])
        icon.isAccessibilityElement = false

        titleLabel.text = title ?? kind.title
        titleLabel.font = .rounded(.headline, weight: .semibold)
        titleLabel.textColor = Palette.text
        titleLabel.adjustsFontForContentSizeCategory = true

        subtitleLabel.font = .rounded(.subheadline)
        subtitleLabel.textColor = Palette.secondaryText
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.numberOfLines = 2

        let texts = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        texts.axis = .vertical
        texts.spacing = 2

        addArrangedSubview(iconBackground)
        addArrangedSubview(texts)
    }

    required init(coder: NSCoder) { fatalError() }
}

/// Big, easy-to-hit rounded button.
final class PillButton: UIButton {
    enum Style { case filled, tinted }

    private let color: UIColor
    private let style: Style

    init(title: String, color: UIColor, style: Style = .tinted, symbol: String? = nil, action: @escaping () -> Void) {
        self.color = color
        self.style = style
        super.init(frame: .zero)
        var config: UIButton.Configuration = style == .filled ? .filled() : .tinted()
        config.cornerStyle = .large
        config.baseBackgroundColor = color
        config.baseForegroundColor = style == .filled ? Palette.onAccent : color
        config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 10, bottom: 12, trailing: 10)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var a = attrs
            a.font = UIFont.rounded(.headline, weight: .semibold)
            return a
        }
        if let symbol {
            config.image = UIImage(systemName: symbol)
            config.imagePadding = 6
            config.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(textStyle: .subheadline)
        }
        config.title = title
        config.titleLineBreakMode = .byTruncatingTail
        configuration = config
        // Long translations ("Wechseln") shrink a little instead of wrapping mid-word.
        titleLabel?.numberOfLines = 1
        titleLabel?.adjustsFontSizeToFitWidth = true
        titleLabel?.minimumScaleFactor = 0.7
        heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
        addAction(UIAction { _ in
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            action()
        }, for: .touchUpInside)
    }

    required init?(coder: NSCoder) { fatalError() }

    func setTitle(_ title: String) {
        configuration?.title = title
    }

    func setEmphasized(_ emphasized: Bool) {
        guard var config = configuration else { return }
        config.background.strokeColor = emphasized ? color : .clear
        config.background.strokeWidth = emphasized ? 2 : 0
        configuration = config
    }
}

/// Row in a timeline: colored icon, title, detail, time.
final class TimelineRowView: UIView {
    private let icon = UIImageView()
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let timeLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        icon.contentMode = .scaleAspectFit
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(textStyle: .body)
        icon.setContentHuggingPriority(.required, for: .horizontal)
        icon.widthAnchor.constraint(equalToConstant: 28).isActive = true

        titleLabel.font = .rounded(.body, weight: .semibold)
        titleLabel.textColor = Palette.text
        titleLabel.adjustsFontForContentSizeCategory = true
        detailLabel.font = .rounded(.subheadline)
        detailLabel.textColor = Palette.secondaryText
        detailLabel.numberOfLines = 0
        detailLabel.adjustsFontForContentSizeCategory = true
        timeLabel.font = .timer(.subheadline, weight: .regular)
        timeLabel.textColor = Palette.secondaryText
        timeLabel.textAlignment = .right
        timeLabel.setContentHuggingPriority(.required, for: .horizontal)
        timeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        timeLabel.adjustsFontForContentSizeCategory = true

        let texts = UIStackView(arrangedSubviews: [titleLabel, detailLabel])
        texts.axis = .vertical
        texts.spacing = 2
        let row = UIStackView(arrangedSubviews: [icon, texts, timeLabel])
        row.spacing = 12
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) { fatalError() }

    func configure(with event: Event) {
        let kind = event.eventKind
        icon.image = UIImage(systemName: kind.symbol)
        icon.tintColor = Palette.color(for: kind)
        titleLabel.text = EventText.title(event)
        let detail = EventText.detail(event)
        detailLabel.text = detail
        detailLabel.isHidden = detail.isEmpty
        timeLabel.text = EventText.timeRange(event)
        accessibilityLabel = [EventText.title(event), detail, EventText.timeRange(event)]
            .filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

final class TimelineCell: UITableViewCell {
    static let reuseID = "TimelineCell"
    let row = TimelineRowView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = Palette.card
        row.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: contentView.topAnchor),
            row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }
}

/// Short message at the bottom of the screen with an optional Undo button.
final class Toast {
    static func show(in view: UIView, message: String, undo: (() -> Void)? = nil) {
        view.subviews.filter { $0.tag == 0x70A57 }.forEach { $0.removeFromSuperview() }

        let container = UIView()
        container.tag = 0x70A57
        container.backgroundColor = Palette.text
        container.layer.cornerRadius = 16
        container.layer.cornerCurve = .continuous
        container.translatesAutoresizingMaskIntoConstraints = false

        let label = UILabel()
        label.text = message
        label.textColor = Palette.background
        label.font = .rounded(.subheadline, weight: .medium)
        label.numberOfLines = 2

        let stack = UIStackView(arrangedSubviews: [label])
        stack.spacing = 12
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false

        if let undo {
            var config = UIButton.Configuration.plain()
            config.title = L("common.undo")
            config.baseForegroundColor = Palette.accent
            let button = UIButton(configuration: config, primaryAction: UIAction { [weak container] _ in
                undo()
                container?.removeFromSuperview()
            })
            button.setContentHuggingPriority(.required, for: .horizontal)
            stack.addArrangedSubview(button)
        }

        container.addSubview(stack)
        view.addSubview(container)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -10),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -8),
            container.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            container.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            container.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
        ])

        UIAccessibility.post(notification: .announcement, argument: message)
        container.alpha = 0
        UIView.animate(withDuration: 0.2) { container.alpha = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak container] in
            UIView.animate(withDuration: 0.3, animations: { container?.alpha = 0 }) { _ in
                container?.removeFromSuperview()
            }
        }
    }
}
