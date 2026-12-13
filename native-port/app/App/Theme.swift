import UIKit

/// Shared ink surfaces, warm action color and cool status accents. No image or
/// game files are required to present the launcher or identify setup problems.
enum Theme {
    /// The app's version as players should quote it in reports, e.g. "v1.3 (6)".
    static let appVersion: String = {
        let info = Bundle.main.infoDictionary
        return "v\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }()
    static let accent = UIColor(red: 0.45, green: 0.91, blue: 0.83, alpha: 1)
    static let sunrise = UIColor(red: 1, green: 0.69, blue: 0.41, alpha: 1)
    static let surface = UIColor(red: 0.071, green: 0.106, blue: 0.157, alpha: 1)
    static let inset = UIColor(red: 0.105, green: 0.15, blue: 0.207, alpha: 1)
    static let accentDeep = UIColor(red: 0.18, green: 0.76, blue: 0.66, alpha: 1)
    static let ok = UIColor(red: 0.30, green: 0.85, blue: 0.47, alpha: 1)
    static let warning = UIColor(red: 1.0, green: 0.78, blue: 0.26, alpha: 1)
    static let problem = UIColor(red: 1.0, green: 0.42, blue: 0.38, alpha: 1)
    static let text = UIColor.white
    static let secondaryText = UIColor(white: 1, alpha: 0.83)
    static let tertiaryText = UIColor(white: 1, alpha: 0.68)
    static let night = UIColor(red: 0.035, green: 0.055, blue: 0.095, alpha: 1)
    static let panelStroke = UIColor(white: 1, alpha: 0.12)

    static func display(_ size: CGFloat, _ weight: UIFont.Weight = .heavy) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        let descriptor = base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor
        return UIFont(descriptor: descriptor, size: size)
    }
    static func body(_ size: CGFloat = 15, _ weight: UIFont.Weight = .regular) -> UIFont { .systemFont(ofSize: size, weight: weight) }

    /// A blurred glass panel with a hairline edge. Put content in `contentView`.
    static func panel(cornerRadius: CGFloat = 18) -> UIVisualEffectView {
        let panel = UIVisualEffectView(effect: UIAccessibility.isReduceTransparencyEnabled ? nil : UIBlurEffect(style: .systemUltraThinMaterialDark))
        if UIAccessibility.isReduceTransparencyEnabled { panel.backgroundColor = surface }
        panel.layer.cornerRadius = cornerRadius
        panel.layer.cornerCurve = .continuous
        panel.clipsToBounds = true
        panel.layer.borderWidth = 1
        panel.layer.borderColor = panelStroke.cgColor
        return panel
    }

    /// A single static gradient behind the launcher, not stacked translucent full-screen layers.
    static func backdrop() -> UIView {
        GradientView(colors: [UIColor(red: 0.08, green: 0.21, blue: 0.24, alpha: 1), night,
                              UIColor(red: 0.19, green: 0.12, blue: 0.16, alpha: 1)],
                     locations: [0, 0.53, 1], horizontal: true)
    }

    static func dimmedBackdrop(image _: String) -> UIView {
        GradientView(colors: [night, UIColor(red: 0.07, green: 0.13, blue: 0.17, alpha: 1)],
                     locations: [0, 1], horizontal: true)
    }
    /// A table row on the dark art.
    static let rowBackground = UIColor(white: 1, alpha: 0.07)
    static let rowSelected = UIColor(white: 1, alpha: 0.14)

    /// Main action, kept distinct from the cool file and navigation accents.
    static func primaryButton(_ title: String, symbol: String? = nil) -> UIButton {
        var config = UIButton.Configuration.filled()
        config.title = title
        config.image = symbol.map { UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(weight: .heavy)) } ?? nil
        config.imagePadding = 10
        config.cornerStyle = .fixed
        config.background.cornerRadius = 15
        config.titleLineBreakMode = .byWordWrapping
        config.baseForegroundColor = night
        config.background.backgroundColor = sunrise
        config.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 30, bottom: 14, trailing: 30)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes; attributes.font = display(20, .heavy); return attributes
        }
        let button = UIButton(configuration: config)
        button.configurationUpdateHandler = { button in
            button.configuration?.background.backgroundColor = button.isEnabled ? (button.isHighlighted ? sunrise.withAlphaComponent(0.8) : sunrise) : UIColor(white: 1, alpha: 0.16)
            button.configuration?.baseForegroundColor = button.isEnabled ? UIColor(red: 0.02, green: 0.13, blue: 0.15, alpha: 1) : UIColor(white: 1, alpha: 0.6)
        }
        button.layer.cornerCurve = .continuous
        return button
    }

    /// A quieter glass button (Settings, Controls layout, secondary actions).
    static func glassButton(_ title: String, symbol: String) -> UIButton {
        var config = UIButton.Configuration.gray()
        config.title = title
        config.image = UIImage(systemName: symbol)
        config.imagePadding = 8
        config.cornerStyle = .capsule
        config.baseForegroundColor = text
        config.background.backgroundColor = UIColor(white: 1, alpha: 0.12)
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes; attributes.font = body(15, .semibold); return attributes
        }
        return UIButton(configuration: config)
    }

    /// Navigation bars and tables in Settings and the game files screens.
    static func styleNavigation(_ navigation: UINavigationController) {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundColor = surface
        appearance.shadowColor = panelStroke
        appearance.titleTextAttributes = [.foregroundColor: text, .font: display(18, .bold)]
        appearance.largeTitleTextAttributes = [.foregroundColor: text, .font: display(32, .heavy)]
        navigation.navigationBar.standardAppearance = appearance
        navigation.navigationBar.scrollEdgeAppearance = appearance
        navigation.navigationBar.compactAppearance = appearance
        navigation.navigationBar.tintColor = accent
        navigation.overrideUserInterfaceStyle = .dark
        navigation.view.tintColor = accent
    }
}

/// A view that draws a linear gradient (backdrop shading).
final class GradientView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }
    init(colors: [UIColor], locations: [NSNumber], horizontal: Bool) {
        super.init(frame: .zero)
        let gradient = layer as! CAGradientLayer
        gradient.colors = colors.map(\.cgColor)
        gradient.locations = locations
        gradient.startPoint = horizontal ? CGPoint(x: 0, y: 0.5) : CGPoint(x: 0.5, y: 0)
        gradient.endPoint = horizontal ? CGPoint(x: 1, y: 0.5) : CGPoint(x: 0.5, y: 1)
        isUserInteractionEnabled = false
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}
