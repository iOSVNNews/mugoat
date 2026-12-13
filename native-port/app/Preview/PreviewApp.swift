import UIKit

enum GameSettings { static let sandboxMapTitles = ["Los Santos"] }
enum GameMode: Int { case story = 1, sandbox = 2 }
// Preview-only linker substitutes. The release uses the real native bridge.
func MugoatOnlineConfigure(_ server: UnsafePointer<CChar>, _ name: UnsafePointer<CChar>, _ room: UnsafePointer<CChar>, _ mode: Int32) -> Bool { false }
func MugoatOnlineStatus(_ output: UnsafeMutablePointer<CChar>?, _ capacity: Int) -> Int {
    if capacity > 0 { output?[0] = 0 }; return 0
}

@main
final class PreviewApp: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let controller = PreviewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}
final class PreviewController: UIViewController {
    private var presentedOnline = false
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !presentedOnline, ProcessInfo.processInfo.arguments.contains("--preview-online") else { return }
        presentedOnline = true
        let controller = OnlineSettingsViewController(running: false)
        let navigation = UINavigationController(rootViewController: controller)
        Theme.styleNavigation(navigation); navigation.modalPresentationStyle = .fullScreen
        present(navigation, animated: false) {
            if ProcessInfo.processInfo.arguments.contains("--preview-online-bottom"), let scroll = controller.view.subviews.first(where: { $0 is UIScrollView }) as? UIScrollView {
                controller.view.layoutIfNeeded()
                scroll.setContentOffset(CGPoint(x: 0, y: max(0, scroll.contentSize.height - scroll.bounds.height)), animated: false)
            }
        }
    }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
    override var prefersStatusBarHidden: Bool { true }
    override func viewDidLoad() {
        super.viewDidLoad()
        if let i = ProcessInfo.processInfo.arguments.firstIndex(of: "--language"), i + 1 < ProcessInfo.processInfo.arguments.count { L10n.language = ProcessInfo.processInfo.arguments[i + 1] }
        let args = ProcessInfo.processInfo.arguments
        let log = UITextView()
        log.isHidden = !args.contains("--preview-log")
        log.isEditable = false
        log.backgroundColor = Theme.night
        log.textColor = Theme.secondaryText
        let home = HomeView(modes: [("Cốt truyện", "book.closed.fill"), ("Tự do", "map.fill")], log: log)
        home.frame = view.bounds
        home.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        var choice = 1
        let refresh: () -> Void = { [weak home, weak log] in
            guard let home else { return }
            home.refreshLanguage()
            home.setOnline(args.contains("--preview-connected"))
            if args.contains("--preview-busy") {
                home.setFiles(.busy, title: L10n.text("Đang kiểm tra tệp…"), detail: "")
            } else if args.contains("--preview-error") {
                home.setFiles(.problem, title: L10n.text("Không thể mở thư mục đã chọn"),
                              detail: L10n.text("Chọn lại thư mục trong Tệp rồi kiểm tra lại."))
            } else if args.contains("--preview-missing") {
                home.setFiles(.attention, title: L10n.text("Add your game files"),
                              detail: L10n.text("Tap to find them on this iPhone, or get them from a link or an archive."))
            } else {
                home.setFiles(.ready, title: L10n.text("Dữ liệu đã sẵn sàng"), detail: L10n.text("In the Mugoat folder"))
            }
            let detail = choice == 0 ? "Tiếp tục bản lưu gần nhất hoặc bắt đầu cốt truyện mới." : "Khám phá bản đồ theo cách của bạn."
            home.setMode(choice, detail: L10n.text(detail), enabled: true)
            home.setMap(0, visible: choice == 1)
            home.controllerLabel.text = L10n.text("Điều khiển: cảm ứng")
            log?.text = L10n.text("Bản kiểm tra giao diện; không chạy engine game.")
        }
        refresh()
        home.languageButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            LocalizedUI.chooseLanguage(from: self) { refresh() }
        }, for: .touchUpInside)
        home.onFiles = { [weak self] in self?.message(L10n.text("Dữ liệu game")) }
        home.onMode = { choice = $0; refresh() }
        for button in [home.settingsButton, home.layoutButton, home.saveButton, home.cheatButton,
                       home.onlineButton, home.modButton, home.playButton] {
            button.addAction(UIAction { [weak self, weak button] _ in
                self?.message(button?.currentTitle ?? "Mugoat")
            }, for: .touchUpInside)
        }
        view.addSubview(home)
    }
    private func message(_ title: String) {
        let alert = UIAlertController(title: title, message: L10n.text("Bản kiểm tra giao diện; không chạy engine game."), preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L10n.text("Đóng"), style: .cancel))
        present(alert, animated: true)
    }
}
