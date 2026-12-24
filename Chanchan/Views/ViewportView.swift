import AppKit
@preconcurrency import AVFoundation
import RealityKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class ViewportSceneController {
    let root = Entity()
    let deviceContainer = Entity()
    let stageContainer = Entity()
    let lightContainer = Entity()
    let iblContainer = Entity()
    let shadowContainer = Entity()
    let camera = PerspectiveCamera()

    var appliedGeometryRevision = -1
    var appliedMaterialRevision = -1
    var appliedLightingRevision = -1
    var appliedStageRevision = -1
    var appliedStagePreset: StudioStagePreset = .none
    var appliedStageMaterial: StudioStoneMaterial = .carraraMarble
    var appliedStageReflection = true
    var appliedStageRelief = true
    var appliedCastsShadows = false
    var appliedShadowVisible = false
    var cachedShadowTexture: TextureResource?
    var activeIBLEntity: Entity?
    var isInitialized = false

    private var screenPlayer: AVQueuePlayer?
    private var screenPlayerLooper: AVPlayerLooper?
    private var activeVideoURL: URL?

    private func stopScreenVideo() {
        screenPlayer?.pause()
        screenPlayerLooper = nil
        screenPlayer = nil
        activeVideoURL = nil
    }

    private func makeActiveScreenMaterial(state: MockupSceneState) async -> RealityKit.Material {
        if let videoURL = state.screenVideoURL {
            if activeVideoURL != videoURL || screenPlayer == nil {
                stopScreenVideo()
                let item = AVPlayerItem(url: videoURL)
                let queuePlayer = AVQueuePlayer(items: [])
                queuePlayer.isMuted = true
                let looper = AVPlayerLooper(player: queuePlayer, templateItem: item)
                queuePlayer.play()
                screenPlayer = queuePlayer
                screenPlayerLooper = looper
                activeVideoURL = videoURL
            }
            if let player = screenPlayer {
                return VideoMaterial(avPlayer: player)
            }
        } else {
            stopScreenVideo()
        }

        let screenTexture: TextureResource?
        if let cgImage = state.screenImage {
            screenTexture = try? await ScreenTextureProvider.makeTextureResource(
                from: cgImage,
                for: state.selectedDevice,
                contentMode: state.screenContentMode,
                glassSheenStrength: 0
            )
        } else {
            screenTexture = nil
        }

        return DeviceMeshBuilder.makeScreenMaterial(
            texture: screenTexture,
            glassReflection: state.glassReflectionEnabled,
            reflectionStrength: state.glassReflectionStrength
        )
    }

    func setupInitialScene() {
        guard !isInitialized else { return }
        isInitialized = true
        root.name = "chanchan_viewport_root"
        deviceContainer.name = "chanchan_device_container"
        stageContainer.name = "chanchan_stage_container"
        lightContainer.name = "chanchan_light_container"
        iblContainer.name = "chanchan_ibl_container"
        shadowContainer.name = "chanchan_shadow_container"

        root.addChild(stageContainer)
        root.addChild(deviceContainer)
        root.addChild(shadowContainer)
        root.addChild(lightContainer)
        root.addChild(iblContainer)
        root.addChild(camera)
    }

    func syncCameraAndRoll(state: MockupSceneState) {
        StudioLightingBuilder.applyCameraPose(state.cameraPose, to: camera)
        deviceContainer.orientation = state.cameraPose.deviceRollQuaternion
        StudioLightingBuilder.updateIBLRotation(state.environmentRotation, on: activeIBLEntity)
        StudioLightingBuilder.updateIBLRotation(state.environmentRotation, on: lightContainer)
    }

    func syncSceneIfNeeded(state: MockupSceneState) async {
        setupInitialScene()
        syncCameraAndRoll(state: state)
        await DeviceMeshBuilder.prepareSharedTextures()

        if cachedShadowTexture == nil {
            cachedShadowTexture = try? await ScreenTextureProvider.makeContactShadowTexture()
        }

        // 1. Lighting + Studio IBL rebuild if needed (exact same IBL as OffscreenRenderer!)
        let wantsCastShadows = state.stagePreset != .none && state.showShadow
        if appliedLightingRevision != state.lightingRevision || appliedCastsShadows != wantsCastShadows {
            appliedLightingRevision = state.lightingRevision
            appliedCastsShadows = wantsCastShadows
            lightContainer.children.removeAll()
            let rig = StudioLightingBuilder.buildLightRig(
                preset: state.lightingPreset,
                intensityMultiplier: state.lightIntensity,
                castsShadows: wantsCastShadows
            )
            lightContainer.addChild(rig)

            iblContainer.children.removeAll()
            if let studioEnv = try? await StudioLightingBuilder.studioEnvironment(for: state.lightingPreset) {
                let iblEntity = StudioLightingBuilder.buildIBLLightEntity(
                    environment: studioEnv,
                    intensityMultiplier: state.lightIntensity,
                    rotationDegrees: state.environmentRotation
                )
                iblContainer.addChild(iblEntity)
                activeIBLEntity = iblEntity
                StudioLightingBuilder.bindIBLReceiver(on: deviceContainer, lightEntity: iblEntity)
                StudioLightingBuilder.bindIBLReceiver(on: stageContainer, lightEntity: iblEntity)
            }
        }

        // 2. Geometry rebuild if device or USDZ changed
        let needsGeometry = appliedGeometryRevision != state.geometryRevision
        let needsMaterial = appliedMaterialRevision != state.materialRevision

        if needsGeometry || needsMaterial {
            let screenMat = await makeActiveScreenMaterial(state: state)
            let secondaryTex: TextureResource?
            if state.sceneComposition != .single, let secCG = state.secondaryScreenImage {
                secondaryTex = try? await ScreenTextureProvider.makeTextureResource(
                    from: secCG,
                    for: state.secondaryDevice,
                    contentMode: state.screenContentMode,
                    glassSheenStrength: 0
                )
            } else {
                secondaryTex = nil
            }
            let secondaryScreenMat = DeviceMeshBuilder.makeScreenMaterial(
                texture: secondaryTex,
                glassReflection: state.glassReflectionEnabled,
                reflectionStrength: state.glassReflectionStrength
            )

            if needsGeometry {
                appliedGeometryRevision = state.geometryRevision
                appliedMaterialRevision = state.materialRevision
                deviceContainer.children.removeAll()

                do {
                    let entity = try await DeviceMeshBuilder.buildSceneComposition(
                        composition: state.sceneComposition,
                        primarySpec: state.selectedDevice,
                        primaryFinish: state.selectedFinish,
                        primaryScreenMaterial: screenMat,
                        primaryCustomUSDZ: state.customUSDZURL,
                        secondarySpec: state.secondaryDevice,
                        secondaryFinish: state.secondaryFinish,
                        secondaryScreenMaterial: secondaryScreenMat
                    )
                    deviceContainer.addChild(entity)
                    if let iblEntity = activeIBLEntity {
                        StudioLightingBuilder.bindIBLReceiver(on: deviceContainer, lightEntity: iblEntity)
                    }
                } catch {
                    state.statusMessage = "Error cargando modelo 3D: \(error.localizedDescription)"
                }

                rebuildShadow(state: state)
            } else if needsMaterial {
                appliedMaterialRevision = state.materialRevision
                if let rootEntity = deviceContainer.children.first {
                    if let primaryNode = rootEntity.findEntity(named: DeviceMeshBuilder.primaryNodeName) {
                        DeviceMeshBuilder.updateScreenMaterial(in: primaryNode, material: screenMat)
                        if !state.isUsingCustomUSDZ {
                            DeviceMeshBuilder.updateFinishMaterials(in: primaryNode, finish: state.selectedFinish)
                        }
                    } else {
                        DeviceMeshBuilder.updateScreenMaterial(in: rootEntity, material: screenMat)
                        if !state.isUsingCustomUSDZ {
                            DeviceMeshBuilder.updateFinishMaterials(in: rootEntity, finish: state.selectedFinish)
                        }
                    }
                    if let secondaryNode = rootEntity.findEntity(named: DeviceMeshBuilder.secondaryNodeName) {
                        DeviceMeshBuilder.updateScreenMaterial(in: secondaryNode, material: secondaryScreenMat)
                        DeviceMeshBuilder.updateFinishMaterials(in: secondaryNode, finish: state.secondaryFinish)
                    }
                }
            }
        }

        // 3. Shadow toggle sync
        if appliedShadowVisible != state.showShadow {
            rebuildShadow(state: state)
        }

        // 4. 3D architectural stone stage sync
        if appliedStageRevision != state.stageRevision
            || appliedStagePreset != state.stagePreset
            || appliedStageMaterial != state.stageMaterial
            || appliedStageReflection != state.stageReflectionEnabled
            || appliedStageRelief != state.stageReliefEnabled
            || needsGeometry
            || (needsMaterial && state.stagePreset != .none && state.stageReflectionEnabled) {
            appliedStageRevision = state.stageRevision
            appliedStagePreset = state.stagePreset
            appliedStageMaterial = state.stageMaterial
            appliedStageReflection = state.stageReflectionEnabled
            appliedStageRelief = state.stageReliefEnabled
            stageContainer.children.removeAll()
            if state.stagePreset != .none {
                let stage = await StudioStageBuilder.buildStage(
                    preset: state.stagePreset,
                    material: state.stageMaterial,
                    device: state.selectedDevice,
                    composition: state.sceneComposition,
                    screenImage: state.screenImage,
                    floorReflectionEnabled: state.stageReflectionEnabled,
                    reliefEnabled: state.stageReliefEnabled
                )
                stageContainer.addChild(stage)
                if let iblEntity = activeIBLEntity {
                    StudioLightingBuilder.bindIBLReceiver(on: stageContainer, lightEntity: iblEntity)
                }
            }
        }
    }

    private func rebuildShadow(state: MockupSceneState) {
        appliedShadowVisible = state.showShadow
        shadowContainer.children.removeAll()
        guard state.showShadow else { return }
        let shadow = StudioLightingBuilder.buildContactShadow(
            for: state.selectedDevice,
            composition: state.sceneComposition,
            shadowTexture: cachedShadowTexture
        )
        shadowContainer.addChild(shadow)
    }
}

struct ViewportView: View {
    @Bindable var state: MockupSceneState
    @State private var controller = ViewportSceneController()
    @State private var isDropTargeted = false

    private var canvasAspectRatio: CGFloat {
        CGFloat(state.exportPreset.width) / CGFloat(state.exportPreset.height)
    }

    var body: some View {
        let _ = state.cameraPose
        let _ = state.environmentRotation
        VStack(spacing: 0) {
            ZStack {
                // Deep obsidian studio desk surrounding the exact-aspect export canvas
                StudioPalette.canvasWell

                // Exact-aspect-ratio WYSIWYG canvas (matches OffscreenRenderer 1:1!)
                ZStack {
                    ViewportBackgroundLayer(
                        style: state.viewportBackground,
                        custom: state.customBackground,
                        backgroundImage: state.backgroundImage
                    )

                RealityView { content in
                    controller.setupInitialScene()
                    content.camera = .virtual
                    content.add(controller.root)
                    await controller.syncSceneIfNeeded(state: state)
                } update: { _ in
                    controller.syncCameraAndRoll(state: state)
                }
                .task(id: syncTriggerKey) {
                    await controller.syncSceneIfNeeded(state: state)
                }

                if state.textOverlay.isEnabled {
                    VideoOverlayCanvasView(
                        overlay: state.textOverlay,
                        normalizedTime: state.showAnimationTimeline ? state.animationProgress : 1.0
                    )
                    .allowsHitTesting(false)
                }
            }
            .aspectRatio(canvasAspectRatio, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(StudioPalette.hairlineStrong, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.55), radius: 28, y: 12)
            .padding(.top, 52)
            .padding(.bottom, state.showAnimationTimeline ? 126 : 74)
            .padding(.horizontal, 28)

            // Native AppKit overlay for reliable Finder Drag & Drop, Orbit, Pan, Scroll Zoom, and Pinch
            ViewportInteractionOverlay(
                isDropTargeted: $isDropTargeted,
                isPanToolActive: state.viewportTool == .pan,
                onOrbit: { dx, dy in
                    state.isPlayingAnimation = false
                    state.orbit(deltaX: dx, deltaY: dy)
                },
                onPan: { dx, dy in
                    state.isPlayingAnimation = false
                    state.pan(deltaX: dx, deltaY: dy)
                },
                onZoom: { factor in
                    state.isPlayingAnimation = false
                    state.zoom(delta: factor)
                },
                onDoubleClick: {
                    state.isPlayingAnimation = false
                    state.resetCamera()
                },
                onDropURL: { url in
                    handleDroppedURL(url)
                },
                onDropImage: { image, name in
                    state.setScreenImage(image, name: name)
                }
            )

            // Drop target highlight
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 3, dash: [10, 6]))
                    .background(Color.accentColor.opacity(0.10).clipShape(RoundedRectangle(cornerRadius: 16)))
                    .padding(16)
                    .overlay(
                        VStack(spacing: 8) {
                            Image(systemName: "photo.badge.plus")
                                .font(.system(size: 38, weight: .semibold))
                                .foregroundStyle(Color.accentColor)
                            Text("Suelta tu captura (PNG/JPG/HEIC), video (MP4/MOV) o modelo .USDZ")
                                .font(.headline)
                        }
                        .padding(.horizontal, 22)
                        .padding(.vertical, 16)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                    )
                    .allowsHitTesting(false)
            }

            // Floating HUD overlays (quiet top strip + Screen Studio floating bottom dock)
            VStack {
                HStack(spacing: 8) {
                    Text("\(state.exportPreset.title)  ·  \(state.exportPreset.width)×\(state.exportPreset.height)")
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(StudioPalette.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(StudioPalette.chrome.opacity(0.82), in: Capsule())
                        .overlay(Capsule().strokeBorder(StudioPalette.hairline, lineWidth: 1))

                    if state.sceneComposition != .single {
                        Label(state.sceneComposition.title, systemImage: state.sceneComposition.symbolName)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(StudioPalette.valueText)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(StudioPalette.chrome.opacity(0.82), in: Capsule())
                            .overlay(Capsule().strokeBorder(StudioPalette.hairline, lineWidth: 1))
                    }

                    Spacer()

                    if let message = state.statusMessage {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(StudioPalette.jadeBright)
                                .frame(width: 6, height: 6)
                            Text(message)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(StudioPalette.textPrimary)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(StudioPalette.chrome.opacity(0.86), in: Capsule())
                        .overlay(Capsule().strokeBorder(StudioPalette.jadeBright.opacity(0.28), lineWidth: 1))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)

                Spacer()

                cameraPresetBar
                    .padding(.bottom, 16)
            }
        }

            if state.showAnimationTimeline {
                VideoTimelineDockView(state: state)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .task(id: state.isPlayingAnimation) {
            guard state.isPlayingAnimation else { return }
            let clock = ContinuousClock()
            var lastTick = clock.now
            while state.isPlayingAnimation && !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                if Task.isCancelled || !state.isPlayingAnimation { break }
                let now = clock.now
                let elapsed = lastTick.duration(to: now)
                lastTick = now
                let dt = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
                let duration = max(0.5, state.animation.duration)
                var next = state.animationProgress + dt / duration
                if next >= 1.0 {
                    next = next.truncatingRemainder(dividingBy: 1.0)
                }
                state.scrubAnimation(to: next)
            }
        }
    }

    private var syncTriggerKey: String {
        "\(state.geometryRevision)-\(state.materialRevision)-\(state.lightingRevision)-\(state.stageRevision)-\(state.stagePreset.rawValue)-\(state.stageMaterial.rawValue)-\(state.stageReflectionEnabled)-\(state.stageReliefEnabled)-\(state.showShadow)-\(state.lightIntensity)-\(state.glassReflectionEnabled)-\(state.glassReflectionStrength)-\(state.screenContentMode.rawValue)"
    }

    private func handleDroppedURL(_ url: URL) {
        let ext = url.pathExtension.lowercased()
        if ext == "usdz" || ext == "usd" || ext == "usdc" || ext == "reality" {
            state.setCustomUSDZ(url)
        } else if ext == "mp4" || ext == "mov" || ext == "m4v" {
            Task {
                let thumb = try? await ScreenTextureProvider.extractVideoFrame(from: url, atSeconds: 0.0)
                state.setScreenVideo(url, thumbnail: thumb)
            }
        } else if let cgImage = try? ScreenTextureProvider.loadCGImage(from: url) {
            state.setScreenImage(cgImage, name: url.lastPathComponent)
        } else {
            state.statusMessage = "Formato no soportado: .\(ext)"
        }
    }

    private var animationTimelineBar: some View {
        HStack(spacing: 10) {
            Button {
                if !state.isPlayingAnimation && state.animationProgress >= 0.99 {
                    state.scrubAnimation(to: 0.0)
                }
                state.isPlayingAnimation.toggle()
            } label: {
                Image(systemName: state.isPlayingAnimation ? "pause.fill" : "play.fill")
                    .font(.caption.weight(.bold))
                    .frame(width: 24, height: 24)
                    .background(Color.accentColor.opacity(0.24), in: Circle())
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .help(state.isPlayingAnimation ? "Pausar animación" : "Reproducir animación")

            Button("A") {
                state.isPlayingAnimation = false
                state.scrubAnimation(to: 0.0)
            }
            .font(.caption2.weight(.bold))
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 5))
            .help("Ir al keyframe de Inicio")

            Slider(
                value: Binding(
                    get: { state.animationProgress },
                    set: { newVal in
                        state.isPlayingAnimation = false
                        state.scrubAnimation(to: newVal)
                    }
                ),
                in: 0...1
            )
            .controlSize(.small)
            .frame(width: 210)

            Button("B") {
                state.isPlayingAnimation = false
                state.scrubAnimation(to: 1.0)
            }
            .font(.caption2.weight(.bold))
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 5))
            .help("Ir al keyframe de Fin")

            Button {
                state.addKeyframeAtCurrentTime()
            } label: {
                let count = state.animation.effectiveKeyframes.count
                HStack(spacing: 3) {
                    Image(systemName: "plus.diamond.fill")
                        .font(.caption2)
                    Text(count > 2 ? "\(count)" : "KF")
                        .font(.caption2.weight(.bold).monospacedDigit())
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 5))
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .help("Añadir keyframe intermedio en el tiempo actual")

            Text(String(format: "%.1fs / %.1fs", state.animationProgress * state.animation.duration, state.animation.duration))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 72, alignment: .trailing)

            Divider()
                .frame(height: 16)

            Button {
                state.isPlayingAnimation = false
                state.showVideoExportSheet = true
            } label: {
                Label("Video…", systemImage: "film.stack")
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.accentColor.opacity(0.24), in: Capsule())
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .help("Exportar animación 3D como MP4 o MOV transparente (⌘⇧E)")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.28), radius: 12, y: 4)
    }

    private var cameraPresetBar: some View {
        HStack(spacing: 3) {
            ForEach(CameraPreset.allCases) { preset in
                let isSelected = state.selectedPreset == preset
                Button {
                    state.isPlayingAnimation = false
                    state.apply(preset: preset)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: preset.symbolName)
                            .font(.system(size: 10.5, weight: isSelected ? .semibold : .regular))
                        Text(preset.title)
                            .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                    }
                    .foregroundStyle(isSelected ? StudioPalette.textPrimary : StudioPalette.textSecondary)
                    .padding(.horizontal, 9.5)
                    .padding(.vertical, 6)
                    .background(
                        isSelected ? StudioPalette.jadeFill : Color.clear,
                        in: Capsule()
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(isSelected ? StudioPalette.jadeBright.opacity(0.45) : .clear, lineWidth: 1)
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
            }

            Rectangle()
                .fill(StudioPalette.hairlineStrong)
                .frame(width: 1, height: 16)
                .padding(.horizontal, 4)

            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    state.showAnimationTimeline.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "film")
                        .font(.system(size: 10.5, weight: state.showAnimationTimeline ? .semibold : .regular))
                    Text("Animar")
                        .font(.system(size: 11, weight: state.showAnimationTimeline ? .semibold : .medium))
                }
                .foregroundStyle(state.showAnimationTimeline ? StudioPalette.gold : StudioPalette.textSecondary)
                .padding(.horizontal, 9.5)
                .padding(.vertical, 6)
                .background(
                    state.showAnimationTimeline ? StudioPalette.gold.opacity(0.14) : Color.clear,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(state.showAnimationTimeline ? StudioPalette.gold.opacity(0.38) : .clear, lineWidth: 1)
                )
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .help("Mostrar u ocultar línea de tiempo de animación 3D")

            Rectangle()
                .fill(StudioPalette.hairlineStrong)
                .frame(width: 1, height: 16)
                .padding(.horizontal, 4)

            StudioIconButton(symbolName: "plus.magnifyingglass", size: 26, iconSize: 11, helpText: "Acercar") {
                state.zoom(delta: 0.90)
            }
            StudioIconButton(symbolName: "minus.magnifyingglass", size: 26, iconSize: 11, helpText: "Alejar") {
                state.zoom(delta: 1.12)
            }

            Rectangle()
                .fill(StudioPalette.hairlineStrong)
                .frame(width: 1, height: 16)
                .padding(.horizontal, 4)

            StudioIconButton(symbolName: "rotate.3d", isActive: state.viewportTool == .orbit, size: 26, iconSize: 11.5, helpText: "Modo Rotar (arrastrar para orbitar)") {
                state.viewportTool = .orbit
            }
            StudioIconButton(symbolName: "arrow.up.and.down.and.arrow.left.and.right", isActive: state.viewportTool == .pan, size: 26, iconSize: 11, helpText: "Modo Mover / Paneo (o mantén ⇧ / clic derecho)") {
                state.viewportTool = .pan
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(StudioPalette.chrome.opacity(0.90), in: Capsule())
        .overlay(
            Capsule().strokeBorder(StudioPalette.hairlineStrong, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.42), radius: 18, y: 6)
    }
}

struct ViewportBackgroundLayer: View {
    let style: ViewportBackgroundStyle
    var custom: CustomBackgroundConfig = CustomBackgroundConfig()
    var backgroundImage: CGImage? = nil

    var body: some View {
        switch style {
        case .transparent:
            CheckerboardView()
        case .customSolid:
            custom.color1.swiftUIColor
        case .customGradient:
            let rad = custom.gradientAngleDegrees * .pi / 180.0
            let dx = cos(rad) * 0.5
            let dy = sin(rad) * 0.5
            LinearGradient(
                colors: [custom.color1.swiftUIColor, custom.color2.swiftUIColor],
                startPoint: UnitPoint(x: 0.5 - dx, y: 0.5 - dy),
                endPoint: UnitPoint(x: 0.5 + dx, y: 0.5 + dy)
            )
        case .customImage:
            if let img = backgroundImage {
                GeometryReader { geo in
                    Image(decorative: img, scale: 1.0)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .blur(radius: CGFloat(custom.imageBlurRadius))
                        .clipped()
                }
            } else {
                LinearGradient(
                    colors: [custom.color1.swiftUIColor, custom.color2.swiftUIColor],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        case .stoneJadeMaya, .stoneChineseJade, .stoneOnyxGold,
             .stoneCarraraMarble, .stoneNeroMarquina, .stoneTravertine:
            if let img = BackgroundRenderer.stoneImage(for: style) {
                GeometryReader { geo in
                    Image(decorative: img, scale: 1.0)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .blur(radius: CGFloat(custom.imageBlurRadius))
                        .clipped()
                }
            } else {
                let (top, bottom) = style.gradientColors
                LinearGradient(
                    colors: [top.swiftUIColor, bottom.swiftUIColor],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        case .studioDark, .studioLight, .gradientIndigo, .gradientSunset:
            let (top, bottom) = style.gradientColors
            LinearGradient(
                colors: [top.swiftUIColor, bottom.swiftUIColor],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

struct CheckerboardView: View {
    let squareSize: CGFloat = 16

    var body: some View {
        Canvas { context, size in
            let cols = Int(ceil(size.width / squareSize))
            let rows = Int(ceil(size.height / squareSize))
            let light = Color(white: 0.22)
            let dark = Color(white: 0.16)

            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(dark))
            for row in 0..<rows {
                for col in 0..<cols where (row + col).isMultiple(of: 2) {
                    let rect = CGRect(
                        x: CGFloat(col) * squareSize,
                        y: CGFloat(row) * squareSize,
                        width: squareSize,
                        height: squareSize
                    )
                    context.fill(Path(rect), with: .color(light))
                }
            }
        }
    }
}

/// Live 1:1 kinetic typography overlay rendered with the exact same VideoOverlayCompositor used during export.
private struct VideoOverlayCanvasView: NSViewRepresentable {
    let overlay: VideoTextOverlayConfig
    let normalizedTime: Double

    func makeNSView(context: Context) -> OverlayNSView {
        let view = OverlayNSView()
        view.overlay = overlay
        view.normalizedTime = normalizedTime
        return view
    }

    func updateNSView(_ nsView: OverlayNSView, context: Context) {
        nsView.overlay = overlay
        nsView.normalizedTime = normalizedTime
        nsView.needsDisplay = true
    }

    final class OverlayNSView: NSView {
        var overlay: VideoTextOverlayConfig = VideoTextOverlayConfig()
        var normalizedTime: Double = 1.0

        override var isFlipped: Bool { true }
        override var isOpaque: Bool { false }

        override func draw(_ dirtyRect: NSRect) {
            guard let ctx = NSGraphicsContext.current?.cgContext else { return }
            VideoOverlayCompositor.draw(overlay, atNormalizedTime: normalizedTime, in: ctx, size: bounds.size)
        }
    }
}

/// Native AppKit interaction + NSDraggingDestination layer sitting above RealityView.
/// Eliminates RealityView swallowing Finder file drops and provides silky orbit/zoom/pinch controls.
private struct ViewportInteractionOverlay: NSViewRepresentable {
    @Binding var isDropTargeted: Bool
    let isPanToolActive: Bool
    let onOrbit: (Float, Float) -> Void
    let onPan: (Float, Float) -> Void
    let onZoom: (Float) -> Void
    let onDoubleClick: () -> Void
    let onDropURL: (URL) -> Void
    let onDropImage: (CGImage, String) -> Void

    func makeNSView(context: Context) -> InteractionNSView {
        let view = InteractionNSView()
        updateCallbacks(on: view)
        return view
    }

    func updateNSView(_ nsView: InteractionNSView, context: Context) {
        updateCallbacks(on: nsView)
    }

    private func updateCallbacks(on view: InteractionNSView) {
        view.onDropTargetedChanged = { targeted in
            if isDropTargeted != targeted {
                isDropTargeted = targeted
            }
        }
        view.isPanToolActive = isPanToolActive
        view.onOrbit = onOrbit
        view.onPan = onPan
        view.onZoom = onZoom
        view.onDoubleClick = onDoubleClick
        view.onDropURL = onDropURL
        view.onDropImage = onDropImage
    }

    final class InteractionNSView: NSView {
        var onDropTargetedChanged: ((Bool) -> Void)?
        var isPanToolActive: Bool = false
        var onOrbit: ((Float, Float) -> Void)?
        var onPan: ((Float, Float) -> Void)?
        var onZoom: ((Float) -> Void)?
        var onDoubleClick: (() -> Void)?
        var onDropURL: ((URL) -> Void)?
        var onDropImage: ((CGImage, String) -> Void)?

        private var lastDragPoint: NSPoint?

        override init(frame frameRect: NSRect) {
            super.init(frame: frameRect)
            registerForDraggedTypes([
                .fileURL,
                .png,
                .tiff,
                NSPasteboard.PasteboardType(UTType.image.identifier),
                NSPasteboard.PasteboardType(UTType.jpeg.identifier),
                NSPasteboard.PasteboardType("public.heic")
            ])
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override var isOpaque: Bool { false }
        override func menu(for event: NSEvent) -> NSMenu? { nil }

        // MARK: - Mouse / Trackpad Camera Controls

        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 {
                onDoubleClick?()
                lastDragPoint = nil
                return
            }
            lastDragPoint = convert(event.locationInWindow, from: nil)
        }

        override func mouseDragged(with event: NSEvent) {
            let current = convert(event.locationInWindow, from: nil)
            if let last = lastDragPoint {
                let dx = Float(current.x - last.x)
                let dyAppKit = Float(current.y - last.y)
                if isPanToolActive || event.modifierFlags.contains(.shift) || event.modifierFlags.contains(.option) {
                    onPan?(dx, dyAppKit)
                } else {
                    // Flip dy because AppKit Y grows upward while intuitive drag-down tilts up
                    onOrbit?(dx, -dyAppKit)
                }
            }
            lastDragPoint = current
        }

        override func mouseUp(with event: NSEvent) {
            lastDragPoint = nil
        }

        override func rightMouseDown(with event: NSEvent) {
            lastDragPoint = convert(event.locationInWindow, from: nil)
        }

        override func rightMouseDragged(with event: NSEvent) {
            let current = convert(event.locationInWindow, from: nil)
            if let last = lastDragPoint {
                onPan?(Float(current.x - last.x), Float(current.y - last.y))
            }
            lastDragPoint = current
        }

        override func rightMouseUp(with event: NSEvent) {
            lastDragPoint = nil
        }

        override func otherMouseDown(with event: NSEvent) {
            lastDragPoint = convert(event.locationInWindow, from: nil)
        }

        override func otherMouseDragged(with event: NSEvent) {
            let current = convert(event.locationInWindow, from: nil)
            if let last = lastDragPoint {
                onPan?(Float(current.x - last.x), Float(current.y - last.y))
            }
            lastDragPoint = current
        }

        override func otherMouseUp(with event: NSEvent) {
            lastDragPoint = nil
        }

        override func scrollWheel(with event: NSEvent) {
            let dy = event.scrollingDeltaY
            guard abs(dy) > 0.05 else { return }
            let sensitivity: CGFloat = event.hasPreciseScrollingDeltas ? 0.004 : 0.04
            let factor = Float(max(0.85, min(1.18, 1.0 - dy * sensitivity)))
            onZoom?(factor)
        }

        override func magnify(with event: NSEvent) {
            let factor = Float(max(0.82, min(1.20, 1.0 - event.magnification)))
            onZoom?(factor)
        }

        // MARK: - NSDraggingDestination (Finder, Desktop, Preview, Safari)

        override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
            let valid = canAccept(pasteboard: sender.draggingPasteboard)
            onDropTargetedChanged?(valid)
            return valid ? .copy : []
        }

        override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
            return canAccept(pasteboard: sender.draggingPasteboard) ? .copy : []
        }

        override func draggingExited(_ sender: NSDraggingInfo?) {
            onDropTargetedChanged?(false)
        }

        override func concludeDragOperation(_ sender: NSDraggingInfo?) {
            onDropTargetedChanged?(false)
        }

        override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
            onDropTargetedChanged?(false)
            let pb = sender.draggingPasteboard

            // 1. Prefer real file URLs dragged from Finder / Desktop / Xcode
            if let urls = pb.readObjects(
                forClasses: [NSURL.self],
                options: [.urlReadingFileURLsOnly: true]
            ) as? [URL], let firstURL = urls.first {
                onDropURL?(firstURL)
                return true
            }

            // 2. Fallback for raw image data dragged from Safari, Preview, or Screenshots
            if let nsImage = NSImage(pasteboard: pb),
               let cgImage = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                onDropImage?(cgImage, "Imagen arrastrada")
                return true
            }

            return false
        }

        private func canAccept(pasteboard: NSPasteboard) -> Bool {
            if let urls = pasteboard.readObjects(
                forClasses: [NSURL.self],
                options: [.urlReadingFileURLsOnly: true]
            ) as? [URL], !urls.isEmpty {
                return true
            }
            return NSImage.canInit(with: pasteboard)
        }
    }
}
