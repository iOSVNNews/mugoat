// Run: sh Tests/check-launcher.sh from native-port/app. No network, engine or game data.
import Foundation

// Platform inputs only. The model, settings, parser and file checks under test are the app's.
enum EnginePaths { static var manifest: String? }
enum GyroAimMode: Int { case off }
enum TiltSteerMode: Int { case off }
enum GraphicsPreset: Int { case performance; var height: Int { 720 } }
struct DeviceTier {
    static func probe() -> DeviceTier { DeviceTier() }
    let recommended = GraphicsPreset.performance
    let physicalMemoryMB = 8192
    let processAllowanceMB = 4096
}

@main
enum LauncherChecks {
    static func main() throws {
        var handoff = LauncherTransition()
        precondition(!handoff.completeFade())
        precondition(handoff.beginFade())
        precondition(!handoff.beginFade()) // two valid frame notices
        precondition(handoff.fail())
        precondition(!handoff.completeFade()) // stale completion cannot hide the error
        precondition(!handoff.fail() && !handoff.beginFade())
        var late = LauncherTransition()
        precondition(late.beginFade() && late.completeFade())
        precondition(!late.beginFade() && late.fail() && !late.beginFade())
        var early = LauncherTransition()
        precondition(early.fail() && !early.beginFade())
        print("PASS  boot: single handoff, failures before/during/after transition")

        var check = LauncherSourceCheck()
        precondition(check.status(for: "A") == .unknown)
        let a = check.start("A")
        let b = check.start("B")
        precondition(!check.finish(a, success: true))
        precondition(check.status(for: "B") == .checking)
        precondition(check.finish(b, success: false))
        precondition(check.status(for: "B") == .unavailable)
        precondition(!check.finish(b, success: true))
        precondition(check.status(for: "B") == .unavailable && check.status(for: "A") == .unknown)
        let retry = check.start("B")
        precondition(check.finish(retry, success: true) && check.status(for: "B") == .ready)
        print("PASS  source: stale and duplicate responses, error retention and retry")

        for width: CGFloat in [320, 430, 568, 667, 698, 750, 814, 1024, 1366] {
            precondition(LauncherLayout.stacked(safeWidth: width, largeText: true))
            let stacked = LauncherLayout.stacked(safeWidth: width, largeText: false)
            precondition(stacked == (width <= 568))
            let available = min(LauncherLayout.maxWidth, width - LauncherLayout.inset * 2)
            if !stacked { precondition(available * (1 - LauncherLayout.fraction) - LauncherLayout.gap >= 224) }
        }
        print("PASS  layout decisions: nine safe widths, standard and accessibility text")

        let defaults = UserDefaults.standard
        let language = defaults.object(forKey: "MugoatLanguage"), oldIndex = defaults.object(forKey: "targetingMode")
        defer {
            defaults.set(language, forKey: "MugoatLanguage")
            defaults.set(oldIndex, forKey: "targetingMode")
        }
        for index in [-1, 99, Int.max] {
            defaults.set(index, forKey: "targetingMode")
            precondition(GameSettings.shared.targetingMode == 1)
        }
        for index in GameSettings.targetingTitles.indices {
            GameSettings.shared.targetingMode = index
            precondition(GameSettings.shared.targetingMode == index)
        }
        L10n.language = "vi"
        let vi = GameSettings.targetingTitles
        precondition(L10n.text("Language") == "Ngôn ngữ" && L10n.text("Save game") == "Bản lưu")
        precondition(L10n.text("Online") == "Trực tuyến")
        L10n.language = "en"
        precondition(L10n.text("Ngôn ngữ") == "Language" && L10n.text("Tiện ích") == "Tools")
        precondition(vi != GameSettings.targetingTitles)
        precondition(GameSettings.targetingTitles[1] == "Assisted aim")
        print("PASS  settings: invalid saved indices, all valid indices, immediate VI/EN change")

        let manager = FileManager.default
        let root = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: root) }
        let none = GameFiles.Report(data: root, fileCount: 0, totalBytes: 0, problems: [])
        precondition(!none.isComplete && !none.canReviewProblems)
        for invalid in ["", "{}", #"{"files":[]}"#, #"{"files":[["",0]]}"#,
                        #"{"files":[["common/non_final/www/skip",9]]}"#,
                        #"{"files":[["a",2],["b"]]}"#, #"{"files":[["a",2],["b",-2]]}"#,
                        #"{"files":[["a",false]]}"#, #"{"files":[["a",1.5]]}"#,
                        #"{"files":[["a",9223372036854775807],["b",1]]}"#] {
            precondition(GameFiles.parseManifest(Data(invalid.utf8)).isEmpty)
        }
        let manifest = root.appendingPathComponent("test.json")
        let valid = #"{"files":[["common/a",1,"info"],["x64/b",2],["common/non_final/www/skip",9]]}"#
        try Data(valid.utf8).write(to: manifest)
        EnginePaths.manifest = manifest.path
        precondition(GameFiles.manifest.count == 2)
        for directory in ["common", "x64"] {
            try manager.createDirectory(at: root.appendingPathComponent(directory), withIntermediateDirectories: true)
        }
        let file = root.appendingPathComponent("common/a")
        try Data([1]).write(to: file)
        let missing = GameFiles.check(root)
        precondition(missing.missing.count == 1 && missing.canReviewProblems && !missing.isComplete)
        let cloud = root.appendingPathComponent("x64/.b.icloud")
        try Data().write(to: cloud)
        let remote = GameFiles.check(root)
        precondition(remote.inICloud.count == 1 && !remote.canReviewProblems && !remote.isComplete)
        let next = root.appendingPathComponent("x64/b")
        try Data([1]).write(to: next)
        precondition(GameFiles.check(root).wrongSize.count == 1)
        try Data([1, 2]).write(to: next)
        let validFiles = GameFiles.check(root)
        precondition(validFiles.isComplete && validFiles.totalBytes == 3 && !validFiles.canReviewProblems)
        precondition(GameFiles.scan(root).best?.isComplete == true)
        print("PASS  synthetic files: bad list, missing, cloud, mismatched, exact, discovery")
    }
}
