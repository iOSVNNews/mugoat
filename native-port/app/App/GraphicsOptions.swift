import Foundation
import Metal
import UIKit
import os

/// Graphics presets. The engine reads quality settings once at boot; only the
/// resolution can change while it runs.
enum GraphicsPreset: Int, CaseIterable {
    case battery, performance, balanced, quality, ultra, max

    var title: String { [L10n.text("Tiết kiệm pin"), L10n.text("Ưu tiên mượt"), L10n.text("Cân bằng"), L10n.text("Rõ nét"), L10n.text("Cao"), L10n.text("Tối đa (4K)")][rawValue] }
    /// Render height in pixels; width follows the screen's shape.
    var height: Int { [432, 540, 720, 900, 1080, 2160][rawValue] }
    var detail: String {
        [L10n.text("432p · ít tốn RAM và pin"), L10n.text("540p · giảm hiệu ứng nặng"), L10n.text("720p · cân bằng hình ảnh và tốc độ"),
         L10n.text("900p · tăng chi tiết và khoảng nhìn"), L10n.text("1080p · bóng và phản chiếu cao"),
         L10n.text("2160p (4K) · chi tiết đồ họa tối đa (Native 4K)")][rawValue]
    }

    /// Engine command-line options. Shader quality never goes below 1 (the
    /// low shader set is mostly missing), and must not exceed 1 (Quality 2 shaders
    /// are not compiled for Metal). Tessellation, MSAA and depth of field stay off.
    var engineOptions: [String] {
        switch self {
        case .battery, .performance:
            return ["-shaderQuality=1", "-textureQuality=0", "-shadowQuality=-1", "-reflectionQuality=0", "-particleQuality=0",
                    "-grassQuality=0", "-cityDensity=0", "-lodScale=0", "-pedLodBias=0", "-vehicleLodBias=0", "-pedVariety=0", "-vehicleVariety=0"]
        case .balanced:
            return ["-shaderQuality=1", "-textureQuality=0", "-shadowQuality=0", "-reflectionQuality=0", "-particleQuality=0",
                    "-grassQuality=0", "-cityDensity=0.2", "-lodScale=0.2", "-pedLodBias=0", "-vehicleLodBias=0", "-pedVariety=0.2", "-vehicleVariety=0.2"]
        case .quality:
            return ["-shaderQuality=1", "-textureQuality=1", "-shadowQuality=0", "-reflectionQuality=1", "-particleQuality=1",
                    "-grassQuality=1", "-cityDensity=0.4", "-lodScale=0.4", "-pedLodBias=0.2", "-vehicleLodBias=0.2", "-pedVariety=0.4", "-vehicleVariety=0.4"]
        case .ultra:
            return ["-shaderQuality=1", "-textureQuality=1", "-shadowQuality=1", "-reflectionQuality=1", "-particleQuality=1",
                    "-grassQuality=1", "-cityDensity=0.6", "-lodScale=0.6", "-pedLodBias=0.4", "-vehicleLodBias=0.4", "-pedVariety=0.6", "-vehicleVariety=0.6"]
        case .max:
            return ["-shaderQuality=1", "-textureQuality=1", "-shadowQuality=1", "-reflectionQuality=2", "-particleQuality=1",
                    "-grassQuality=1", "-cityDensity=0.8", "-lodScale=0.8", "-pedLodBias=0.5", "-vehicleLodBias=0.5", "-pedVariety=0.8", "-vehicleVariety=0.8"]
        }
    }
}

/// One detail the player can set apart from the preset (ported from Regeneration R007, GTA-84).
/// Only values Mugoat's Metal build runs: shader quality stays 1, textures/grass stop at High.
struct GraphicsDetail {
    let option: String
    let title: String
    let values: [String]
    let names: [String]

    static let all: [GraphicsDetail] = {
        let percent = ["0", "0.2", "0.4", "0.6", "0.8", "1"]
        let percentNames = percent.map { "\(Int((Double($0) ?? 0) * 100))%" }
        return [
            GraphicsDetail(option: "shadowQuality", title: L10n.text("Bóng đổ"), values: ["-1", "0", "1"],
                           names: [L10n.text("Tắt"), L10n.text("Thấp"), L10n.text("Cao")]),
            GraphicsDetail(option: "reflectionQuality", title: L10n.text("Phản chiếu"), values: ["0", "1", "2"],
                           names: [L10n.text("Thấp"), L10n.text("Cao"), L10n.text("Rất cao")]),
            GraphicsDetail(option: "textureQuality", title: L10n.text("Texture"), values: ["0", "1"],
                           names: [L10n.text("Thấp"), L10n.text("Cao")]),
            GraphicsDetail(option: "grassQuality", title: L10n.text("Cỏ cây"), values: ["0", "1"],
                           names: [L10n.text("Thấp"), L10n.text("Cao")]),
            GraphicsDetail(option: "particleQuality", title: L10n.text("Hiệu ứng hạt (khói, lửa)"), values: ["0", "1"],
                           names: [L10n.text("Thấp"), L10n.text("Cao")]),
            GraphicsDetail(option: "lodScale", title: L10n.text("Tầm nhìn chi tiết"), values: percent, names: percentNames),
            GraphicsDetail(option: "cityDensity", title: L10n.text("Mật độ xe và người"), values: percent, names: percentNames),
        ]
    }()

    /// The preset's own value for this detail.
    func presetValue(_ preset: GraphicsPreset) -> String {
        preset.engineOptions.first { $0.hasPrefix("-\(option)=") }.map { String($0.dropFirst(option.count + 2)) } ?? values[0]
    }
    func name(of value: String) -> String { values.firstIndex(of: value).map { names[$0] } ?? value }
}

/// What this device can afford, measured before the engine starts.
struct DeviceTier {
    /// Measured OS process allowance for diagnostics; never an allocation cap.
    let processAllowanceMB: Int
    let physicalMemoryMB: Int
    let model: String
    let supportsBCTextures: Bool

    static func probe() -> DeviceTier {
        var info = utsname(); uname(&info)
        let model = withUnsafeBytes(of: &info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        let device = MTLCreateSystemDefaultDevice()
        let supportsBC: Bool
        if #available(iOS 16.4, *) { supportsBC = device?.supportsBCTextureCompression ?? false }
        else { supportsBC = false }
        return DeviceTier(processAllowanceMB: Self.measureProcessAllowanceMB(),
                          physicalMemoryMB: Int(ProcessInfo.processInfo.physicalMemory / 1_048_576),
                          model: model,
                          supportsBCTextures: supportsBC)
    }

    /// Jetsam limit = memory still available + what the app already uses.
    private static func measureProcessAllowanceMB() -> Int {
        var vm = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &vm) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        let footprint = result == KERN_SUCCESS ? Int(vm.phys_footprint) : 0
        return (Int(os_proc_available_memory()) + footprint) / 1_048_576
    }

    /// Recommend from the device's actual RAM; all presets remain selectable.
    var recommended: GraphicsPreset {
        physicalMemoryMB < 3400 ? .battery : physicalMemoryMB < 4600 ? .performance : physicalMemoryMB < 6000 ? .balanced : physicalMemoryMB < 8000 ? .quality : physicalMemoryMB < 12000 ? .ultra : .max
    }
    /// Every preset can be chosen; those above the recommended one show a warning.
    var allowed: [GraphicsPreset] { GraphicsPreset.allCases }
    /// Presets shown with a warning because they may run out of memory or heat up.
    func risky(_ preset: GraphicsPreset) -> Bool { preset.rawValue > recommended.rawValue }
    var summary: String { "\(model) · \(String(format: "%.1f", Double(physicalMemoryMB) / 1024)) GB RAM\(supportsBCTextures ? " · BC textures" : "")" }
}

enum GraphicsConfiguration {
    /// The screen's height in pixels (the "Native" resolution).
    static var nativeHeight: Int {
        let screen = UIScreen.main
        let raw = Int(min(screen.nativeBounds.width, screen.nativeBounds.height))
        return raw > 0 ? raw : 720
    }
    /// Resolutions offered in Settings, besides "Auto" (the detail preset's own).
    static var resolutionChoices: [Int] {
        let standard = [540, 720, 900, 1080, 1290, 1440, 1620, 2160]
        var list = standard
        if !list.contains(nativeHeight) && nativeHeight >= 540 {
            list.append(nativeHeight)
        }
        list.sort()
        return list
    }
    /// Width/height to render at: the chosen height (or the preset's), shaped like the screen so the
    /// picture is not stretched.
    static func size(for preset: GraphicsPreset, renderHeight: Int, screen: CGSize, matchScreenShape: Bool) -> (Int, Int) {
        let aspect = matchScreenShape && screen.height > 0 ? max(screen.width, screen.height) / min(screen.width, screen.height) : 16.0 / 9.0
        var height = Double(renderHeight > 0 ? renderHeight : preset.height)
        height = min(max(height, 360), 2160.0)
        let width = min(height * aspect, 3840.0)
        func even(_ value: Double) -> Int { Int(value.rounded()) & ~1 }
        return (max(even(width), 320), max(even(height), 240))
    }

    /// Pass the chosen settings to the engine. Call before PGStartEngine.
    static func apply(_ settings: GameSettings, screen: CGSize) -> String {
        // Settings › RAM for the game: since the R007 engine, a cap on what the game may use (0 automatic).
        PGSetMemoryCap(Int32(settings.engineMemoryMB))
        PerformanceSettings.applyBeforeBoot()
        let preset = settings.graphicsPreset
        let (width, height) = size(for: preset, renderHeight: settings.renderHeight, screen: screen, matchScreenShape: settings.matchScreenShape)
        let options = effectiveOptions(settings) + PerformanceSettings.engineOptions
        PGSetSharperUpscaling(settings.sharperUpscaling ? 1 : 0)
        var pointers = options.map { strdup($0) }
        defer { pointers.forEach { free($0) } }
        pointers.withUnsafeMutableBufferPointer { buffer in
            buffer.baseAddress!.withMemoryRebound(to: UnsafePointer<CChar>?.self, capacity: buffer.count) {
                PGConfigureEngine($0, UInt32(buffer.count), Int32(width), Int32(height), settings.frameRateCap == 0 ? 0 : settings.frameRateCap == 60 ? 1 : 2)
            }
        }
        // Even frame pacing when the cap is below the screen's refresh rate (30 on 60 Hz, 30/60 on 120 Hz).
        let cap = settings.frameRateCap
        PGSetPresentPacing(cap > 0 && cap < UIScreen.main.maximumFramesPerSecond ? 1.0 / Double(cap) : 0)
        let own = GraphicsDetail.all.compactMap { detail in settings.graphicsOverrides[detail.option].map { "\(detail.option) \($0)" } }
        return "\(preset.title) \(width)×\(height) at \(GameSettings.frameRateTitle(settings.frameRateCap))"
            + (settings.sharperUpscaling ? ", MetalFX sharper upscaling" : "")
            + (own.isEmpty ? "" : ", own settings: " + own.joined(separator: ", "))
    }

    /// The preset's engine options with the player's own details (GraphicsDetail) in place.
    static func effectiveOptions(_ settings: GameSettings) -> [String] {
        let overrides = settings.graphicsOverrides
        let allowed = Dictionary(uniqueKeysWithValues: GraphicsDetail.all.map { ($0.option, Set($0.values)) })
        return settings.graphicsPreset.engineOptions.map { option in
            let name = String(option.dropFirst().prefix { $0 != "=" })
            guard let value = overrides[name], allowed[name]?.contains(value) == true else { return option }
            return "-\(name)=\(value)"
        }
    }

    /// One engine option's value ("-shadowQuality=-1" -> "-1").
    static func value(_ name: String, in options: [String], default fallback: String) -> String {
        options.first { $0.hasPrefix("-\(name)=") }.map { String($0.dropFirst(name.count + 2)) } ?? fallback
    }

    /// The game's settings.xml, written before each launch. It keeps the Metal-safe switches fixed (MSAA,
    /// TXAA, SSAO, DirectX version, tessellation off) but takes every quality value from the same options
    /// the engine gets, so "Tiết kiệm pin"/"Ưu tiên mượt" really run without shadows and reflections
    /// (earlier builds forced ShadowQuality/ReflectionQuality 1 here: 10-15% of the render thread).
    static func settingsXML(_ settings: GameSettings) -> String {
        let options = effectiveOptions(settings)
        func v(_ name: String, _ fallback: String) -> String { value(name, in: options, default: fallback) }
        func f(_ name: String) -> String { String(format: "%.6f", Double(v(name, "0")) ?? 0) }
        let shadow = Int(v("shadowQuality", "0")) ?? 0
        let reflection = v("reflectionQuality", "0")
        let light = settings.graphicsPreset.rawValue <= GraphicsPreset.performance.rawValue
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <Settings>
          <version value="27" />
          <configSource>SMC_AUTO</configSource>
          <graphics>
            <TextureQuality value="\(v("textureQuality", "0"))" />
            <ShaderQuality value="1" />
            <ShadowQuality value="\(max(0, shadow))" />
            <ReflectionQuality value="\(reflection)" />
            <ReflectionMSAA value="0" />
            <SSAO value="0" />
            <AnisotropicFiltering value="0" />
            <MSAA value="0" />
            <MSAAFragments value="0" />
            <MSAAPostProcess value="0" />
            <WaterQuality value="0" />
            <ParticleQuality value="\(v("particleQuality", "0"))" />
            <GrassQuality value="\(v("grassQuality", "0"))" />
            <DeepSurfaceQuality value="0" />
            <PedLodBias value="\(f("pedLodBias"))" />
            <VehicleLodBias value="\(f("vehicleLodBias"))" />
            <Shadow_Distance value="\(shadow > 0 ? "1.000000" : "0.500000")" />
            <Shadow_SoftShadows value="0" />
            <Shadow_ParticleShadows value="false" />
            <Shadow_SplitZStart value="0.930000" />
            <Shadow_SplitZEnd value="0.890000" />
            <Shadow_aircraftExpBloom value="0.300000" />
            <Shadow_DisableScreenSizeCheck value="false" />
            <Reflection_MipBlur value="true" />
            <FXAA value="\(light ? "false" : "true")" />
            <TXAA value="false" />
            <Lighting_FogVolumes value="false" />
            <Shader_SSA value="false" />
            <DX_Version value="2" />
            <CityDensity value="\(f("cityDensity"))" />
            <PedVarietyMultiplier value="\(f("pedVariety"))" />
            <VehicleVarietyMultiplier value="\(f("vehicleVariety"))" />
            <PostFX value="0" />
            <DoF value="false" />
            <HdStreamingInFlight value="false" />
            <MaxLodScale value="0.000000" />
            <MotionBlurStrength value="0.000000" />
          </graphics>
          <system>
            <Windowed value="2" />
          </system>
          <video>
            <Windowed value="2" />
            <VSync value="1" />
          </video>
        </Settings>
        """
    }
}
