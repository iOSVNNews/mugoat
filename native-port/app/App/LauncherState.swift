import Foundation

/// Pure state for the launcher's asynchronous hand-off. No engine or UIKit dependency.
struct LauncherTransition {
    private enum Phase { case home, fading, hidden, failed }
    private var phase = Phase.home

    mutating func beginFade() -> Bool {
        guard phase == .home else { return false }
        phase = .fading
        return true
    }
    mutating func completeFade() -> Bool {
        guard phase == .fading else { return false }
        phase = .hidden
        return true
    }
    mutating func fail() -> Bool {
        guard phase != .failed else { return false }
        phase = .failed
        return true
    }
}

/// A delayed result for a previously selected source must not turn the new card green.
struct LauncherSourceCheck {
    enum Status { case unknown, checking, ready, unavailable }
    private var source = ""
    private var request = 0
    private var status = Status.unknown

    mutating func start(_ source: String) -> Int {
        request &+= 1
        self.source = source
        status = .checking
        return request
    }
    @discardableResult
    mutating func finish(_ id: Int, success: Bool) -> Bool {
        guard request == id, status == .checking else { return false }
        status = success ? .ready : .unavailable
        return true
    }
    func status(for current: String) -> Status {
        source == current ? status : .unknown
    }
}

/// Only the safe-area width matters, not a specific phone or orientation.
enum LauncherLayout {
    static let inset: CGFloat = 14
    static let gap: CGFloat = 14
    static let fraction: CGFloat = 0.56
    static let maxWidth: CGFloat = 1040
    static func stacked(safeWidth: CGFloat, largeText: Bool) -> Bool {
        let available = min(maxWidth, safeWidth - 2 * inset)
        return largeText || available * (1 - fraction) - gap < 224
    }
}
