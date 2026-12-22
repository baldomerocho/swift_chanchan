import SwiftUI
import Observation

@Observable
@MainActor
final class MockupSceneState {
    var selectedDevice: DeviceSpec = .iphone16Pro
    var selectedFinish: DeviceFinish = .naturalTitanium
    var customUSDZURL: URL?

    var cameraPose: CameraPose = CameraPreset.heroLeft.pose
    var selectedPreset: CameraPreset? = .heroLeft

    var lightingPreset: StudioLightingPreset = .studioSoft
    var lightIntensity: Float = 1.0
    var glassReflectionEnabled: Bool = true
    var glassReflectionStrength: Float = 0.72
    var showShadow: Bool = true
    var screenContentMode: ScreenContentMode = .fill
    var viewportBackground: ViewportBackgroundStyle = .studioDark
    var exportPreset: ExportResolutionPreset = .mockupHD

    var screenImage: CGImage?
    var screenImageName: String = "Pantalla de ejemplo"

    /// Incremented whenever the 3D geometry needs a full rebuild (device change or custom USDZ).
    var geometryRevision: Int = 0
    /// Incremented whenever only materials/textures change.
    var materialRevision: Int = 0
    /// Incremented whenever lighting changes.
    var lightingRevision: Int = 0

    // UI action flags
    var showExportSheet: Bool = false
    var requestOpenScreenPicker: Bool = false
    var requestOpenUSDZPicker: Bool = false
    var statusMessage: String?

    init() {
        self.screenImage = ScreenTextureProvider.makeSampleScreenImage(for: selectedDevice)
    }

    var isUsingCustomUSDZ: Bool {
        customUSDZURL != nil
    }

    func selectDevice(_ device: DeviceSpec) {
        selectedDevice = device
        customUSDZURL = nil
        if let firstFinish = device.finishes.first {
            selectedFinish = firstFinish
        }
        if screenImageName == "Pantalla de ejemplo" {
            screenImage = ScreenTextureProvider.makeSampleScreenImage(for: device)
        }
        geometryRevision += 1
        materialRevision += 1
    }

    func selectFinish(_ finish: DeviceFinish) {
        selectedFinish = finish
        materialRevision += 1
    }

    func setCustomUSDZ(_ url: URL) {
        customUSDZURL = url
        geometryRevision += 1
        statusMessage = "Modelo cargado: \(url.lastPathComponent)"
    }

    func clearCustomUSDZ() {
        customUSDZURL = nil
        geometryRevision += 1
    }

    func setScreenImage(_ image: CGImage, name: String) {
        screenImage = image
        screenImageName = name
        materialRevision += 1
        statusMessage = "Captura aplicada: \(name)"
    }

    func restoreSampleScreen() {
        screenImageName = "Pantalla de ejemplo"
        screenImage = ScreenTextureProvider.makeSampleScreenImage(for: selectedDevice)
        materialRevision += 1
    }

    func apply(preset: CameraPreset) {
        selectedPreset = preset
        cameraPose = preset.pose
    }

    func resetCamera() {
        apply(preset: .heroLeft)
    }

    func orbit(deltaX: Float, deltaY: Float) {
        selectedPreset = nil
        cameraPose.yaw = (cameraPose.yaw - deltaX * 0.45).truncatingRemainder(dividingBy: 360)
        cameraPose.pitch = max(-80, min(80, cameraPose.pitch + deltaY * 0.35))
    }

    func zoom(delta: Float) {
        selectedPreset = nil
        cameraPose.distance = max(0.18, min(0.85, cameraPose.distance * delta))
    }

    func updateLighting(preset: StudioLightingPreset) {
        lightingPreset = preset
        lightingRevision += 1
    }
}
