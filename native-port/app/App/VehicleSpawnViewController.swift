import UIKit

/// One vehicle in the spawn list, copied from the engine's catalogue (PGVehicleEntry).
/// Ported from Regeneration R007 (App/VehicleSpawnViewController.swift) for Mugoat.
struct SpawnVehicle {
    let model: UInt32
    /// The model name ("adder"): what MugoatSpawnVehicleNamed takes.
    let name: String
    /// The name the game shows for it ("Adder"), or the model name when the game has no text for it.
    let title: String
    /// The game's vehicle class.
    let category: String
    /// An add-on vehicle from an installed mod (ModVehicleSupport).
    let isMod: Bool

    /// GET_VEHICLE_CLASS_FROM_NAME order; trains (21) are not listed by the engine.
    private static let classes = ["Xe nhỏ", "Sedan", "SUV", "Coupe", "Muscle", "Thể thao cổ điển", "Thể thao", "Siêu xe",
                                  "Mô tô", "Địa hình", "Công nghiệp", "Tiện ích", "Xe van", "Xe đạp", "Tàu thuyền",
                                  "Trực thăng", "Máy bay", "Dịch vụ", "Khẩn cấp", "Quân sự", "Thương mại"]

    init(_ entry: PGVehicleEntry, mods: Set<String>) {
        model = entry.model
        var entry = entry
        name = withUnsafeBytes(of: &entry.name) { String(cString: $0.baseAddress!.assumingMemoryBound(to: CChar.self)) }
        let label = withUnsafeBytes(of: &entry.label) { String(cString: $0.baseAddress!.assumingMemoryBound(to: CChar.self)) }
        title = label.isEmpty ? name.prefix(1).uppercased() + name.dropFirst() : label
        let index = Int(entry.vehicleClass)
        category = index < Self.classes.count ? Self.classes[index] : "Khác"
        isMod = mods.contains(name.lowercased())
    }

    func matches(_ query: String) -> Bool {
        query.split(whereSeparator: { $0.isWhitespace }).allSatisfy { word in
            "\(title) \(name) \(category) \(isMod ? "mod" : "")".localizedCaseInsensitiveContains(String(word))
        }
    }
}

/// Every vehicle the running game has (DLC and installed mods included), searchable; tap to spawn.
/// No more typos in model names: the list is read from the engine (NativeVehicleSpawn.inc).
final class VehicleSpawnViewController: UITableViewController, UISearchResultsUpdating {
    /// Receives the model name; the game screen shows loading progress and the exact failure reason.
    var vehicleSelected: ((String) -> Void)?
    private var vehicles: [SpawnVehicle] = []
    private var filtered: [SpawnVehicle] = []
    private var timer: Timer?
    private var loadingSince = Date()
    private let search = UISearchController(searchResultsController: nil)
    private let message = UILabel()

    init() {
        super.init(style: .insetGrouped)
        title = L10n.text("Danh sách xe trong game")
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    deinit { timer?.invalidate() }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.backgroundView = Theme.dimmedBackdrop(image: "SettingsBackground")
        tableView.separatorColor = UIColor(white: 1, alpha: 0.1)
        tableView.keyboardDismissMode = .onDrag
        search.searchResultsUpdater = self
        search.obscuresBackgroundDuringPresentation = false
        search.searchBar.placeholder = L10n.text("Tìm theo tên, model, loại xe hoặc \"mod\"")
        navigationItem.searchController = search
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: L10n.text("Xong"), primaryAction: UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        })
        message.textColor = Theme.secondaryText
        message.numberOfLines = 0
        message.textAlignment = .center
        message.font = Theme.body(16)
        message.isHidden = true
        message.translatesAutoresizingMaskIntoConstraints = false
        if let background = tableView.backgroundView {
            background.addSubview(message)
            NSLayoutConstraint.activate([
                message.centerYAnchor.constraint(equalTo: background.centerYAnchor),
                message.leadingAnchor.constraint(equalTo: background.leadingAnchor, constant: 24),
                message.trailingAnchor.constraint(equalTo: background.trailingAnchor, constant: -24),
            ])
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        guard vehicles.isEmpty else { return }
        PGRequestVehicleCatalog()
        loadingSince = Date()
        readCatalog()
        if vehicles.isEmpty {
            timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.readCatalog() }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        timer?.invalidate(); timer = nil
    }

    private func readCatalog() {
        let count = PGVehicleCatalogCount()
        if count < 0 {
            // The engine reads the list during play; it can't while a menu has the game paused.
            let waiting = count == -1 && Date().timeIntervalSince(loadingSince) < 15
            message.text = waiting ? L10n.text("Đang đọc danh sách xe từ game…")
                                   : L10n.text("Chưa đọc được danh sách xe. Quay lại chơi vài giây rồi mở lại menu này.")
            message.isHidden = false
            if !waiting { timer?.invalidate(); timer = nil }
            return
        }
        timer?.invalidate(); timer = nil
        let mods = Set(ModVehicleSupport.vehicles().map { $0.lowercased() })
        vehicles = (0..<count).compactMap { index in
            var entry = PGVehicleEntry()
            return PGVehicleCatalogEntryAt(UInt32(index), &entry) ? SpawnVehicle(entry, mods: mods) : nil
        }.sorted { a, b in
            a.isMod != b.isMod ? a.isMod : (a.title, a.name) < (b.title, b.name)
        }
        updateSearchResults(for: search)
    }

    func updateSearchResults(for searchController: UISearchController) {
        filtered = vehicles.filter { $0.matches(searchController.searchBar.text ?? "") }
        if vehicles.isEmpty || filtered.isEmpty {
            message.text = vehicles.isEmpty ? L10n.text("Game chưa có xe nào trong danh sách. Quay lại chơi rồi mở lại menu này.")
                                            : L10n.text("Không có xe nào khớp")
            message.isHidden = false
        } else {
            message.isHidden = true
        }
        tableView.reloadData()
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 1 }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { filtered.count }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        vehicles.isEmpty ? nil : String(format: L10n.text("%ld / %ld xe (xe mod ở đầu danh sách)"), filtered.count, vehicles.count)
    }
    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        vehicles.isEmpty ? nil : L10n.text("Xe xuất hiện trước mặt khi game chạy tiếp. Menu giữ tối đa 2 xe đã gọi: gọi thêm sẽ xoá 1 xe không có người ngồi. Máy bay cần chỗ trống, tàu thuyền cần có nước.")
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        var content = cell.defaultContentConfiguration()
        content.textProperties.color = Theme.text
        content.secondaryTextProperties.color = Theme.secondaryText
        let vehicle = filtered[indexPath.row]
        content.text = (vehicle.isMod ? "★ " : "") + vehicle.title
        content.secondaryText = "\(vehicle.name) · \(vehicle.category)" + (vehicle.isMod ? " · Mod" : "")
        cell.accessoryType = .disclosureIndicator
        cell.contentConfiguration = content
        return cell
    }

    override func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        cell.backgroundColor = Theme.rowBackground
        let selected = UIView()
        selected.backgroundColor = Theme.rowSelected
        cell.selectedBackgroundView = selected
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let name = filtered[indexPath.row].name
        let selected = vehicleSelected
        (navigationController as UIViewController? ?? self).dismiss(animated: true) { selected?(name) }
    }
}
