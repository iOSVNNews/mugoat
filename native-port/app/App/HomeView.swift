import UIKit

/// The main action stays clear of the two scroll areas. Very narrow windows and
/// accessibility text sizes use a single scrolling column in reading order.
final class HomeView: UIView {
    enum FilesState { case ready, attention, problem, busy }

    let playButton = Theme.primaryButton(L10n.text("Vào game"), symbol: "play.fill")
    let modButton = Theme.glassButton("", symbol: "cube.box")
    let cheatButton = Theme.glassButton("", symbol: "sparkles")
    let settingsButton = Theme.glassButton("", symbol: "slider.horizontal.3")
    let layoutButton = Theme.glassButton("", symbol: "hand.tap")
    let saveButton = Theme.glassButton("", symbol: "externaldrive")
    let languageButton = Theme.glassButton("", symbol: "globe")
    let onlineButton = Theme.glassButton("", symbol: "network")
    let preloadLabel = UILabel()
    let controllerLabel = UILabel()
    var onFiles: (() -> Void)?
    var onMode: ((Int) -> Void)?

    private let viewport = UIScrollView()
    private let panels = UIStackView()
    private let session = UIStackView()
    private let tools = UIStackView()
    private let bodyScroll = UIScrollView()
    private let toolScroll = UIScrollView()
    private let content = UIStackView()
    private let shortcuts = UIStackView()
    private var splitConstraints: [NSLayoutConstraint] = []
    private var stackedConstraints: [NSLayoutConstraint] = []
    private var stacked: Bool?

    private let filesCard = UIButton(type: .custom)
    private let filesIcon = UIImageView()
    private let filesTitle = UILabel()
    private let filesDetail = UILabel()
    private let filesSpinner = UIActivityIndicatorView(style: .medium)
    private let modes = UIStackView()
    private var modeButtons: [UIButton] = []
    private var modeNames: [String] = []
    private let modeDetail = UILabel()
    private let mapLabel = UILabel()
    private let toolsTitle = UILabel()
    private let connectionLabel = UILabel()
    private var online = false
    private var actions: [(UIButton, String)] {
        [(settingsButton, "Cài đặt & Đồ họa"), (layoutButton, "Bố trí điều khiển"),
         (onlineButton, "Máy chủ online"), (saveButton, "Save game"),
         (modButton, "Quản lý Mod"), (cheatButton, "Menu Cheat (Trainer)")]
    }

    init(modes choices: [(title: String, symbol: String)], log: UIView) {
        super.init(frame: .zero)
        backgroundColor = Theme.night
        let backdrop = Theme.backdrop()
        backdrop.frame = bounds
        backdrop.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(backdrop)
        for panel in [session, tools] {
            panel.axis = .vertical
            panel.spacing = 10
            panel.backgroundColor = Theme.surface
            panel.layer.cornerCurve = .continuous
            panel.layer.cornerRadius = 22
            panel.layer.borderWidth = 1
            panel.layer.borderColor = Theme.panelStroke.cgColor
            panel.isLayoutMarginsRelativeArrangement = true
            panel.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)
            panels.addArrangedSubview(panel)
        }

        session.addArrangedSubview(header())
        session.addArrangedSubview(bodyScroll)
        session.addArrangedSubview(playButton)
        playButton.accessibilityIdentifier = "home.play"
        minimumTapSize(playButton, 50)
        scroll(bodyScroll, contains: content)
        content.spacing = 9
        buildFilesCard()
        content.addArrangedSubview(filesCard)
        modes.spacing = 8
        modes.distribution = .fillEqually
        for (index, choice) in choices.enumerated() {
            let item = Theme.glassButton("", symbol: choice.symbol)
            style(item)
            item.configuration?.contentInsets = NSDirectionalEdgeInsets(top: 9, leading: 6, bottom: 9, trailing: 6)
            item.accessibilityIdentifier = "home.mode.\(index)"
            item.addAction(UIAction { [weak self] _ in self?.onMode?(index) }, for: .touchUpInside)
            modeButtons.append(item)
            modeNames.append(choice.title)
            modes.addArrangedSubview(item)
        }
        content.addArrangedSubview(modes)
        format(modeDetail, size: 14)
        format(mapLabel, size: 13, weight: .semibold, color: Theme.accent)
        mapLabel.isHidden = true
        content.addArrangedSubview(modeDetail)
        content.addArrangedSubview(mapLabel)
        for label in [preloadLabel, controllerLabel] {
            format(label, size: 13, color: Theme.tertiaryText)
            content.addArrangedSubview(label)
        }
        preloadLabel.isHidden = true

        format(toolsTitle, size: 18, weight: .bold, color: Theme.text)
        toolsTitle.accessibilityTraits = .header
        format(connectionLabel, size: 12, weight: .semibold, color: Theme.accent)
        connectionLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        let bar = UIStackView(arrangedSubviews: [toolsTitle, connectionLabel])
        bar.alignment = .center
        bar.spacing = 8
        tools.addArrangedSubview(bar)
        tools.addArrangedSubview(toolScroll)
        scroll(toolScroll, contains: shortcuts)
        shortcuts.spacing = 5
        for (index, action) in actions.enumerated() {
            let button = action.0
            style(button)
            button.accessibilityIdentifier = "home.tool.\(index)"
            button.contentHorizontalAlignment = .leading
            button.configuration?.imagePadding = 12
            shortcuts.addArrangedSubview(button)
        }
        // --show-log gets a separate row; it never overlaps tools or steals taps.
        tools.addArrangedSubview(log)
        let logHeight = log.heightAnchor.constraint(equalToConstant: 112)
        logHeight.priority = .defaultHigh
        logHeight.isActive = true
        installLayout()
        refreshLanguage()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func header() -> UIView {
        let title = UILabel()
        title.text = "Mugoat"
        title.font = Theme.display(30)
        title.textColor = Theme.text
        title.accessibilityTraits = .header
        title.adjustsFontSizeToFitWidth = true
        title.minimumScaleFactor = 0.7
        let credit = UILabel()
        credit.text = "iOSVN  ·  \(Theme.appVersion)"
        credit.font = Theme.body(12, .medium)
        credit.textColor = Theme.tertiaryText
        credit.numberOfLines = 0
        let wordmark = UIStackView(arrangedSubviews: [title, credit])
        wordmark.axis = .vertical
        let stripe = UIView()
        stripe.backgroundColor = Theme.sunrise
        stripe.layer.cornerRadius = 3
        stripe.widthAnchor.constraint(equalToConstant: 6).isActive = true
        stripe.heightAnchor.constraint(equalToConstant: 38).isActive = true
        let row = UIStackView(arrangedSubviews: [stripe, wordmark, languageButton])
        row.alignment = .center
        row.spacing = 10
        languageButton.accessibilityIdentifier = "home.language"
        languageButton.setContentHuggingPriority(.required, for: .horizontal)
        languageButton.configuration?.contentInsets = NSDirectionalEdgeInsets(top: 9, leading: 12, bottom: 9, trailing: 12)
        minimumTapSize(languageButton)
        return row
    }

    private func minimumTapSize(_ button: UIButton, _ height: CGFloat = 44) {
        // A hidden arranged subview must still be able to collapse to zero.
        let minimum = button.heightAnchor.constraint(greaterThanOrEqualToConstant: height)
        minimum.priority = UILayoutPriority(999)
        minimum.isActive = true
        button.setContentCompressionResistancePriority(UILayoutPriority(999), for: .vertical)
    }

    private func format(_ label: UILabel, size: CGFloat, weight: UIFont.Weight = .regular,
                        color: UIColor = Theme.secondaryText) {
        label.font = UIFontMetrics(forTextStyle: .body).scaledFont(for: Theme.body(size, weight))
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        label.textColor = color
    }

    private func style(_ button: UIButton) {
        minimumTapSize(button)
        button.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        var config = button.configuration ?? .plain()
        config.cornerStyle = .fixed
        config.background.cornerRadius = 12
        config.background.backgroundColor = Theme.inset
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12)
        config.titleLineBreakMode = .byWordWrapping
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var result = attributes
            result.font = UIFontMetrics(forTextStyle: .body).scaledFont(for: Theme.body(15, .semibold))
            return result
        }
        button.configuration = config
        button.titleLabel?.adjustsFontForContentSizeCategory = true
    }

    private func scroll(_ scroll: UIScrollView, contains stack: UIStackView) {
        scroll.showsHorizontalScrollIndicator = false
        scroll.indicatorStyle = .white
        scroll.contentInsetAdjustmentBehavior = .never
        stack.axis = .vertical
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            stack.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor)
        ])
    }

    private func installLayout() {
        let guide = safeAreaLayoutGuide
        viewport.translatesAutoresizingMaskIntoConstraints = false
        viewport.contentInsetAdjustmentBehavior = .never
        addSubview(viewport)
        panels.spacing = LauncherLayout.gap
        panels.translatesAutoresizingMaskIntoConstraints = false
        viewport.addSubview(panels)
        let width = viewport.widthAnchor.constraint(equalTo: guide.widthAnchor, constant: -2 * LauncherLayout.inset)
        let height = viewport.heightAnchor.constraint(equalTo: guide.heightAnchor, constant: -20)
        width.priority = UILayoutPriority(999)
        height.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([
            viewport.centerXAnchor.constraint(equalTo: guide.centerXAnchor),
            viewport.centerYAnchor.constraint(equalTo: guide.centerYAnchor),
            width, height,
            viewport.widthAnchor.constraint(lessThanOrEqualToConstant: LauncherLayout.maxWidth),
            viewport.heightAnchor.constraint(lessThanOrEqualToConstant: 490),
            panels.topAnchor.constraint(equalTo: viewport.contentLayoutGuide.topAnchor),
            panels.bottomAnchor.constraint(equalTo: viewport.contentLayoutGuide.bottomAnchor),
            panels.leadingAnchor.constraint(equalTo: viewport.contentLayoutGuide.leadingAnchor),
            panels.trailingAnchor.constraint(equalTo: viewport.contentLayoutGuide.trailingAnchor),
            panels.widthAnchor.constraint(equalTo: viewport.frameLayoutGuide.widthAnchor)
        ])
        splitConstraints = [
            panels.heightAnchor.constraint(equalTo: viewport.frameLayoutGuide.heightAnchor),
            session.widthAnchor.constraint(equalTo: panels.widthAnchor, multiplier: LauncherLayout.fraction)
        ]
        stackedConstraints = [
            bodyScroll.heightAnchor.constraint(equalTo: content.heightAnchor),
            toolScroll.heightAnchor.constraint(equalTo: shortcuts.heightAnchor)
        ]
        updateLayout()
    }

    private func updateLayout() {
        let large = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        let safeWidth = bounds.width - safeAreaInsets.left - safeAreaInsets.right
        let single = LauncherLayout.stacked(safeWidth: safeWidth, largeText: large)
        let axis: NSLayoutConstraint.Axis = large || safeWidth < 380 ? .vertical : .horizontal
        if modes.axis != axis { modes.axis = axis }
        guard single != stacked else { return }
        NSLayoutConstraint.deactivate(splitConstraints + stackedConstraints)
        stacked = single
        panels.axis = single ? .vertical : .horizontal
        viewport.isScrollEnabled = single
        bodyScroll.isScrollEnabled = !single
        toolScroll.isScrollEnabled = !single
        NSLayoutConstraint.activate(single ? stackedConstraints : splitConstraints)
    }

    override func layoutSubviews() {
        updateLayout()
        super.layoutSubviews()
    }

    private func buildFilesCard() {
        filesCard.accessibilityIdentifier = "home.files"
        filesCard.backgroundColor = Theme.inset
        filesCard.layer.cornerRadius = 14
        filesCard.layer.cornerCurve = .continuous
        minimumTapSize(filesCard, 56)
        format(filesTitle, size: 16, weight: .semibold, color: Theme.text)
        format(filesDetail, size: 13)
        filesIcon.contentMode = .scaleAspectFit
        filesIcon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        let status = UIView()
        for view in [filesIcon, filesSpinner] as [UIView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            status.addSubview(view)
            NSLayoutConstraint.activate([
                view.centerXAnchor.constraint(equalTo: status.centerXAnchor),
                view.centerYAnchor.constraint(equalTo: status.centerYAnchor)
            ])
        }
        status.widthAnchor.constraint(equalToConstant: 24).isActive = true
        status.heightAnchor.constraint(equalToConstant: 24).isActive = true
        let texts = UIStackView(arrangedSubviews: [filesTitle, filesDetail])
        texts.axis = .vertical
        texts.spacing = 3
        let next = UIImageView(image: UIImage(systemName: "chevron.right"))
        next.tintColor = Theme.secondaryText
        next.setContentHuggingPriority(.required, for: .horizontal)
        let row = UIStackView(arrangedSubviews: [status, texts, next])
        row.isUserInteractionEnabled = false
        row.accessibilityElementsHidden = true
        row.alignment = .center
        row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false
        filesCard.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: filesCard.leadingAnchor, constant: 12),
            row.trailingAnchor.constraint(equalTo: filesCard.trailingAnchor, constant: -12),
            row.topAnchor.constraint(equalTo: filesCard.topAnchor, constant: 10),
            row.bottomAnchor.constraint(equalTo: filesCard.bottomAnchor, constant: -10)
        ])
        filesCard.isAccessibilityElement = true
        filesCard.addAction(UIAction { [weak self] _ in self?.onFiles?() }, for: .touchUpInside)
    }

    func refreshLanguage() {
        toolsTitle.text = L10n.text("Tiện ích")
        languageButton.configuration?.title = L10n.language.uppercased()
        languageButton.accessibilityLabel = L10n.text("Ngôn ngữ")
        languageButton.accessibilityValue = L10n.language == "en" ? "English" : "Tiếng Việt"
        playButton.configuration?.title = L10n.text("Vào game")
        for (button, key) in actions { button.configuration?.title = L10n.text(key) }
        for (index, button) in modeButtons.enumerated() {
            button.configuration?.title = L10n.text(modeNames[index])
        }
        setOnline(online)
    }

    func setOnline(_ enabled: Bool) {
        online = enabled
        connectionLabel.text = L10n.text(enabled ? "Online" : "Offline")
        connectionLabel.textColor = enabled ? Theme.accent : Theme.secondaryText
        onlineButton.accessibilityValue = connectionLabel.text
        cheatButton.isHidden = enabled
    }

    func setFiles(_ state: FilesState, title: String, detail: String) {
        filesTitle.text = title
        filesDetail.text = detail
        filesDetail.isHidden = detail.isEmpty
        filesIcon.isHidden = state == .busy
        if state == .busy { filesSpinner.startAnimating() } else { filesSpinner.stopAnimating() }
        let (symbol, color, status): (String, UIColor, String) = switch state {
        case .ready: ("checkmark.circle.fill", Theme.ok, "Sẵn sàng")
        case .attention: ("folder.badge.plus", Theme.warning, "Cần kiểm tra")
        case .problem: ("exclamationmark.triangle.fill", Theme.problem, "Cần xử lý")
        case .busy: ("", Theme.text, "Đang kiểm tra tệp…")
        }
        filesIcon.image = symbol.isEmpty ? nil : UIImage(systemName: symbol)
        filesIcon.tintColor = color
        filesCard.accessibilityLabel = L10n.text("Dữ liệu game") + ": " + title
        filesCard.accessibilityValue = [L10n.text(status), detail].filter { !$0.isEmpty }.joined(separator: ". ")
    }

    func setMode(_ index: Int?, detail: String, enabled: Bool) {
        for (i, button) in modeButtons.enumerated() {
            let chosen = i == index
            button.isEnabled = enabled
            button.isSelected = chosen
            var config = button.configuration ?? .plain()
            config.baseForegroundColor = chosen ? Theme.accent : Theme.text
            config.background.backgroundColor = chosen ? Theme.accent.withAlphaComponent(0.13) : Theme.inset
            config.background.strokeColor = chosen ? Theme.accent : .clear
            config.background.strokeWidth = chosen ? 1.5 : 0
            button.configuration = config
            var traits: UIAccessibilityTraits = .button
            if chosen { traits.insert(.selected) }
            if !enabled { traits.insert(.notEnabled) }
            button.accessibilityTraits = traits
        }
        modeDetail.text = detail
    }

    // The shipped app has one map. Show its name, not a fake selector for unavailable maps.
    func setMap(_ index: Int, visible: Bool) {
        let names = GameSettings.sandboxMapTitles
        mapLabel.isHidden = !visible || !names.indices.contains(index)
        if !mapLabel.isHidden { mapLabel.text = L10n.text("Bản đồ") + "  ·  " + names[index] }
    }
}
