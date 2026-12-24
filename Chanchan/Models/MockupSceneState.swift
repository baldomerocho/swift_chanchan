import SwiftUI
import Observation
import simd

enum ViewportDragTool: String, CaseIterable, Identifiable, Sendable {
    case orbit
    case pan

    var id: String { rawValue }
}

@Observable
@MainActor
final class MockupSceneState {
    var sceneComposition: SceneCompositionPreset = .single
    var selectedDevice: DeviceSpec = .iphone16Pro
    var selectedFinish: DeviceFinish = .naturalTitanium
    var customUSDZURL: URL?

    // Secondary device for multi-device 3D compositions (Mac+iPhone, iPad+iPhone, iOS+Android)
    var secondaryDevice: DeviceSpec = .iphone16Pro
    var secondaryFinish: DeviceFinish = .naturalTitanium
    var secondaryScreenImage: CGImage?
    var secondaryScreenImageName: String = "Pantalla de ejemplo"

    var cameraPose: CameraPose = CameraPreset.heroLeft.pose
    var selectedPreset: CameraPreset? = .heroLeft
    var viewportTool: ViewportDragTool = .orbit

    var lightingPreset: StudioLightingPreset = .studioSoft
    var lightIntensity: Float = 1.0
    var environmentRotation: Float = 0.0
    var glassReflectionEnabled: Bool = true
    var glassReflectionStrength: Float = 0.72
    var showShadow: Bool = true
    var screenContentMode: ScreenContentMode = .fill
    var viewportBackground: ViewportBackgroundStyle = .stoneJadeMaya
    var stagePreset: StudioStagePreset = .none
    var stageMaterial: StudioStoneMaterial = .carraraMarble
    var stageReflectionEnabled: Bool = true
    var stageReliefEnabled: Bool = true
    var customBackground: CustomBackgroundConfig = CustomBackgroundConfig()
    var backgroundImage: CGImage? = nil
    var backgroundImageName: String = "Sin imagen"
    var exportPreset: ExportResolutionPreset = .mockupHD

    // 3D Animation & Video state
    var animation: MockupAnimationConfig = AnimationMotionPreset.heroReveal.makeConfig()
    var textOverlay: VideoTextOverlayConfig = VideoTextOverlayConfig()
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
    /// Incremented whenever the 3D stone stage preset or material changes.
    var stageRevision: Int = 0

    // UI action flags
    var showExportSheet: Bool = false
    var showVideoExportSheet: Bool = false
    var requestOpenScreenPicker: Bool = false
    var requestOpenSecondaryScreenPicker: Bool = false
    var requestOpenBackgroundImagePicker: Bool = false
    var requestOpenUSDZPicker: Bool = false
    var statusMessage: String?

    // Lightweight Undo / Redo snapshot stack
    private struct UndoSnapshot {
        let composition: SceneCompositionPreset
        let device: DeviceSpec
        let finish: DeviceFinish
        let secondaryDevice: DeviceSpec
        let secondaryFinish: DeviceFinish
        let cameraPose: CameraPose
        let selectedPreset: CameraPreset?
        let lightingPreset: StudioLightingPreset
        let lightIntensity: Float
        let environmentRotation: Float
        let viewportBackground: ViewportBackgroundStyle
        let stagePreset: StudioStagePreset
        let stageMaterial: StudioStoneMaterial
        let stageReflectionEnabled: Bool
        let stageReliefEnabled: Bool
        let customBackground: CustomBackgroundConfig
        let animation: MockupAnimationConfig
        let textOverlay: VideoTextOverlayConfig
    }
    private var undoStack: [UndoSnapshot] = []
    private var redoStack: [UndoSnapshot] = []
    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    private func makeSnapshot() -> UndoSnapshot {
        UndoSnapshot(
            composition: sceneComposition,
            device: selectedDevice,
            finish: selectedFinish,
            secondaryDevice: secondaryDevice,
            secondaryFinish: secondaryFinish,
            cameraPose: cameraPose,
            selectedPreset: selectedPreset,
            lightingPreset: lightingPreset,
            lightIntensity: lightIntensity,
            environmentRotation: environmentRotation,
            viewportBackground: viewportBackground,
            stagePreset: stagePreset,
            stageMaterial: stageMaterial,
            stageReflectionEnabled: stageReflectionEnabled,
            stageReliefEnabled: stageReliefEnabled,
            customBackground: customBackground,
            animation: animation,
            textOverlay: textOverlay
        )
    }

    func recordUndoSnapshot() {
        undoStack.append(makeSnapshot())
        if undoStack.count > 40 { undoStack.removeFirst() }
        redoStack.removeAll()
    }

    private func applySnapshot(_ s: UndoSnapshot) {
        let geoChanged = (sceneComposition != s.composition || selectedDevice.id != s.device.id || secondaryDevice.id != s.secondaryDevice.id)
        let lightChanged = (lightingPreset != s.lightingPreset || lightIntensity != s.lightIntensity)
        let stageChanged = (stagePreset != s.stagePreset || stageMaterial != s.stageMaterial || stageReflectionEnabled != s.stageReflectionEnabled || stageReliefEnabled != s.stageReliefEnabled)
        sceneComposition = s.composition
        selectedDevice = s.device
        selectedFinish = s.finish
        secondaryDevice = s.secondaryDevice
        secondaryFinish = s.secondaryFinish
        cameraPose = s.cameraPose
        selectedPreset = s.selectedPreset
        lightingPreset = s.lightingPreset
        lightIntensity = s.lightIntensity
        environmentRotation = s.environmentRotation
        viewportBackground = s.viewportBackground
        stagePreset = s.stagePreset
        stageMaterial = s.stageMaterial
        stageReflectionEnabled = s.stageReflectionEnabled
        stageReliefEnabled = s.stageReliefEnabled
        customBackground = s.customBackground
        animation = s.animation
        textOverlay = s.textOverlay
        if geoChanged { geometryRevision += 1 }
        if lightChanged { lightingRevision += 1 }
        if stageChanged { stageRevision += 1 }
        materialRevision += 1
    }

    func undo() {
        guard let prev = undoStack.popLast() else { return }
        redoStack.append(makeSnapshot())
        applySnapshot(prev)
        statusMessage = "Deshecho"
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(makeSnapshot())
        applySnapshot(next)
        statusMessage = "Rehecho"
    }

    func setBackgroundImage(_ image: CGImage, name: String) {
        recordUndoSnapshot()
        backgroundImage = image
        backgroundImageName = name
        viewportBackground = .customImage
        statusMessage = "Fondo: \(name)"
    }

    init() {
        self.screenImage = ScreenTextureProvider.makeSampleScreenImage(for: selectedDevice)
        self.secondaryScreenImage = ScreenTextureProvider.makeSampleScreenImage(for: secondaryDevice)
    }

    var isUsingCustomUSDZ: Bool {
        customUSDZURL != nil
    }

    func selectComposition(_ preset: SceneCompositionPreset) {
        recordUndoSnapshot()
        sceneComposition = preset
        switch preset {
        case .single:
            cameraPose.distance = max(0.32, min(0.42, cameraPose.distance))
        case .macAndIPhone:
            selectedDevice = .macbookPro16
            selectedFinish = .silverAluminum
            secondaryDevice = .iphone16Pro
            secondaryFinish = .naturalTitanium
            customUSDZURL = nil
            cameraPose.distance = 0.48
        case .ipadAndIPhone:
            selectedDevice = .ipadPro13
            selectedFinish = .spaceBlack
            secondaryDevice = .iphone16Pro
            secondaryFinish = .naturalTitanium
            customUSDZURL = nil
            cameraPose.distance = 0.44
        case .iosAndAndroid:
            selectedDevice = .iphone16Pro
            selectedFinish = .naturalTitanium
            secondaryDevice = .pixel9Pro
            secondaryFinish = .obsidian
            customUSDZURL = nil
            cameraPose.distance = 0.44
        }
        if screenImageName == "Pantalla de ejemplo" {
            screenImage = ScreenTextureProvider.makeSampleScreenImage(for: selectedDevice)
        }
        if secondaryScreenImageName == "Pantalla de ejemplo" {
            secondaryScreenImage = ScreenTextureProvider.makeSampleScreenImage(for: secondaryDevice)
        }
        geometryRevision += 1
        materialRevision += 1
        statusMessage = "Escena: \(preset.title)"
    }

    func selectSecondaryDevice(_ device: DeviceSpec) {
        secondaryDevice = device
        if let firstFinish = device.finishes.first {
            secondaryFinish = firstFinish
        }
        if secondaryScreenImageName == "Pantalla de ejemplo" {
            secondaryScreenImage = ScreenTextureProvider.makeSampleScreenImage(for: device)
        }
        geometryRevision += 1
        materialRevision += 1
    }

    func selectSecondaryFinish(_ finish: DeviceFinish) {
        secondaryFinish = finish
        materialRevision += 1
    }

    func setSecondaryScreenImage(_ image: CGImage, name: String) {
        secondaryScreenImage = image
        secondaryScreenImageName = name
        materialRevision += 1
        statusMessage = "Pantalla 2: \(name)"
    }

    func restoreSecondarySampleScreen() {
        secondaryScreenImageName = "Pantalla de ejemplo"
        secondaryScreenImage = ScreenTextureProvider.makeSampleScreenImage(for: secondaryDevice)
        materialRevision += 1
    }

    func selectDevice(_ device: DeviceSpec) {
        recordUndoSnapshot()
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
        recordUndoSnapshot()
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
        recordUndoSnapshot()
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

    /// Screen-space camera panning aligned to the current 3D view orientation (updates X, Y, Z seamlessly).
    func pan(deltaX: Float, deltaY: Float) {
        selectedPreset = nil
        let (right, up, _) = cameraPose.cameraBasis()
        let speed = max(0.00025, cameraPose.distance * 0.00145)
        let worldDelta = -right * (deltaX * speed) - up * (deltaY * speed)
        cameraPose.panX = max(-0.35, min(0.35, cameraPose.panX + worldDelta.x))
        cameraPose.panY = max(-0.35, min(0.35, cameraPose.panY + worldDelta.y))
        cameraPose.panZ = max(-0.35, min(0.35, cameraPose.panZ + worldDelta.z))
    }

    func resetPan() {
        recordUndoSnapshot()
        selectedPreset = nil
        cameraPose.panX = 0
        cameraPose.panY = 0
        cameraPose.panZ = 0
    }

    func updateLighting(preset: StudioLightingPreset) {
        recordUndoSnapshot()
        lightingPreset = preset
        lightingRevision += 1
    }

    func selectStage(_ preset: StudioStagePreset) {
        recordUndoSnapshot()
        stagePreset = preset
        stageRevision += 1
    }

    func selectStageMaterial(_ material: StudioStoneMaterial) {
        recordUndoSnapshot()
        stageMaterial = material
        stageRevision += 1
    }

    func setStageReflectionEnabled(_ enabled: Bool) {
        guard stageReflectionEnabled != enabled else { return }
        recordUndoSnapshot()
        stageReflectionEnabled = enabled
        stageRevision += 1
    }

    func setStageReliefEnabled(_ enabled: Bool) {
        guard stageReliefEnabled != enabled else { return }
        recordUndoSnapshot()
        stageReliefEnabled = enabled
        stageRevision += 1
    }

    // MARK: - 3D Animation Controls

    func applyAnimationPreset(_ preset: AnimationMotionPreset) {
        recordUndoSnapshot()
        animation = preset.makeConfig()
        animationProgress = 0.0
        showAnimationTimeline = true
        cameraPose = animation.pose(atNormalizedTime: 0.0)
        selectedPreset = nil
        statusMessage = "Animación: \(preset.title)"
    }

    func captureStartKeyframe() {
        animation.startPose = cameraPose
        if var wps = animation.waypoints, !wps.isEmpty {
            wps.sort { $0.time < $1.time }
            wps[0].pose = cameraPose
            animation.waypoints = wps
        }
        animation.activePreset = nil
        animationProgress = 0.0
        showAnimationTimeline = true
        statusMessage = "Keyframe de Inicio guardado"
    }

    func captureEndKeyframe() {
        animation.endPose = cameraPose
        if var wps = animation.waypoints, !wps.isEmpty {
            wps.sort { $0.time < $1.time }
            wps[wps.count - 1].pose = cameraPose
            animation.waypoints = wps
        }
        animation.activePreset = nil
        animationProgress = 1.0
        showAnimationTimeline = true
        statusMessage = "Keyframe de Fin guardado"
    }

    func addKeyframeAtCurrentTime() {
        recordUndoSnapshot()
        var wps = animation.effectiveKeyframes
        let t = max(0.0, min(1.0, animationProgress))
        let label = String(format: "%.1fs", t * animation.duration)
        if let idx = wps.firstIndex(where: { abs($0.time - t) <= 0.03 }) {
            wps[idx].pose = cameraPose
            if idx != 0 && idx != wps.count - 1 {
                wps[idx].label = label
            }
        } else {
            wps.append(AnimationKeyframe(time: t, pose: cameraPose, label: label))
        }
        wps.sort { $0.time < $1.time }
        animation.waypoints = wps
        animation.startPose = wps.first!.pose
        animation.endPose = wps.last!.pose
        animation.activePreset = nil
        showAnimationTimeline = true
        statusMessage = "Keyframe añadido en \(label)"
    }

    func removeKeyframe(id: UUID) {
        recordUndoSnapshot()
        var wps = animation.effectiveKeyframes
        guard wps.count > 2 else { return }
        wps.removeAll { $0.id == id }
        guard wps.count >= 2 else { return }
        wps.sort { $0.time < $1.time }
        animation.waypoints = wps
        animation.startPose = wps.first!.pose
        animation.endPose = wps.last!.pose
        animation.activePreset = nil
    }

    func jumpToKeyframe(_ kf: AnimationKeyframe) {
        isPlayingAnimation = false
        scrubAnimation(to: kf.time)
        showAnimationTimeline = true
    }

    func scrubAnimation(to progress: Double) {
        let clamped = max(0.0, min(1.0, progress))
        animationProgress = clamped
        cameraPose = animation.pose(atNormalizedTime: clamped)
        selectedPreset = nil
    }
}
