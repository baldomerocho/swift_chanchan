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
    var environmentRotation: Float = 0.0
    var glassReflectionEnabled: Bool = true
    var glassReflectionStrength: Float = 0.72
    var showShadow: Bool = true
    var screenContentMode: ScreenContentMode = .fill
    var viewportBackground: ViewportBackgroundStyle = .studioDark
    var exportPreset: ExportResolutionPreset = .mockupHD

    // 3D Animation & Video state
    var animation: MockupAnimationConfig = AnimationMotionPreset.heroReveal.makeConfig()
    var isPlayingAnimation: Bool = false
    var animationProgress: Double = 0.0
    var showAnimationTimeline: Bool = false

    var screenImage: CGImage?
    var screenImageName: String = "Pantalla de ejemplo"
    var screenVideoURL: URL? = nil

    /// Incremented whenever the 3D geometry needs a full rebuild (device change or custom USDZ).
    var geometryRevision: Int = 0
    /// Incremented whenever only materials/textures change.
    var materialRevision: Int = 0
    /// Incremented whenever lighting changes.
    var lightingRevision: Int = 0

    // UI action flags
    var showExportSheet: Bool = false
    var showVideoExportSheet: Bool = false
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
        screenVideoURL = nil
        screenImage = image
        screenImageName = name
        materialRevision += 1
        statusMessage = "Captura aplicada: \(name)"
    }

    func setScreenVideo(_ url: URL, thumbnail: CGImage?) {
        screenVideoURL = url
        screenImageName = url.lastPathComponent
        if let thumbnail {
            screenImage = thumbnail
        }
        materialRevision += 1
        statusMessage = "Video aplicado: \(url.lastPathComponent)"
    }

    func restoreSampleScreen() {
        screenVideoURL = nil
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

    // MARK: - 3D Animation Controls

    func applyAnimationPreset(_ preset: AnimationMotionPreset) {
        animation = preset.makeConfig()
        animationProgress = 0.0
        showAnimationTimeline = true
        cameraPose = animation.pose(atNormalizedTime: 0.0)
        selectedPreset = nil
        statusMessage = "Animación: \(preset.title)"
    }

    func captureStartKeyframe() {
        animation.startPose = cameraPose
        animation.activePreset = nil
        animationProgress = 0.0
        showAnimationTimeline = true
        statusMessage = "Keyframe de Inicio guardado"
    }

    func captureEndKeyframe() {
        animation.endPose = cameraPose
        animation.activePreset = nil
        animationProgress = 1.0
        showAnimationTimeline = true
        statusMessage = "Keyframe de Fin guardado"
    }

    func scrubAnimation(to progress: Double) {
        let clamped = max(0.0, min(1.0, progress))
        animationProgress = clamped
        cameraPose = animation.pose(atNormalizedTime: clamped)
        selectedPreset = nil
    }
}
