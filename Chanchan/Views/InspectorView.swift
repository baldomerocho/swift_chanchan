import AppKit
import SwiftUI

enum InspectorTab: String, CaseIterable, Identifiable {
    case scene
    case framing
    case studio
    case video

    var id: String { rawValue }

    var title: String {
        switch self {
        case .scene: return "Escena"
        case .framing: return "Encuadre"
        case .studio: return "Estudio"
        case .video: return "Video"
        }
    }

    var symbolName: String {
        switch self {
        case .scene: return "cube"
        case .framing: return "camera.aperture"
        case .studio: return "sun.max"
        case .video: return "film"
        }
    }
}

struct InspectorView: View {
    @Bindable var state: MockupSceneState
    let onImportScreen: () -> Void
    let onImportUSDZ: () -> Void

    @State private var activeTab: InspectorTab = .scene
    @State private var showFineCameraControls = false
    @State private var showTextOverlayControls = false
    @Namespace private var tabNamespace

    var body: some View {
        VStack(spacing: 0) {
            // Sleek flush bottom-underlined tab strip (Pixelmator Pro / Spline style)
            HStack(spacing: 0) {
                ForEach(InspectorTab.allCases) { tab in
                    let selected = activeTab == tab
                    Button {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                            activeTab = tab
                        }
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: tab.symbolName)
                                .font(.system(size: 12.5, weight: selected ? .semibold : .regular))
                            Text(tab.title)
                                .font(.system(size: 10, weight: selected ? .semibold : .medium))
                        }
                        .foregroundStyle(selected ? StudioPalette.textPrimary : StudioPalette.textMuted)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 10)
                        .padding(.bottom, 9)
                        .overlay(alignment: .bottom) {
                            if selected {
                                Rectangle()
                                    .fill(StudioPalette.jadeBright)
                                    .frame(height: 2)
                                    .matchedGeometryEffect(id: "inspector_tab_indicator", in: tabNamespace)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .focusEffectDisabled()
                }
            }
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(StudioPalette.hairline)
                    .frame(height: 1)
            }

            ScrollView {
                VStack(spacing: 0) {
                    switch activeTab {
                    case .scene:
                        sceneTabContent
                    case .framing:
                        framingTabContent
                    case .studio:
                        studioTabContent
                    case .video:
                        videoTabContent
                    }
                }
                .padding(.bottom, 16)
            }
        }
        .frame(width: 304)
        .background(StudioPalette.chrome)
        .preferredColorScheme(.dark)
    }

    // MARK: - Tab 1: Escena

    private var sceneTabContent: some View {
        Group {
            StudioSection("Composición") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(SceneCompositionPreset.allCases) { preset in
                        StudioSelectTile(
                            title: preset.title,
                            symbolName: preset.symbolName,
                            isSelected: state.sceneComposition == preset,
                            action: { state.selectComposition(preset) }
                        )
                    }
                }
            }

            StudioSection(state.sceneComposition == .single ? "Dispositivo" : "Dispositivo principal") {
                Picker("Dispositivo", selection: Binding(
                    get: { state.selectedDevice.id },
                    set: { id in
                        if let spec = DeviceSpec.catalog.first(where: { $0.id == id }) {
                            state.selectDevice(spec)
                        }
                    }
                )) {
                    ForEach(DeviceSpec.catalog) { dev in
                        Text("\(dev.name) (\(dev.platform.rawValue))").tag(dev.id)
                    }
                }
                .labelsHidden()
                .focusEffectDisabled()

                if !state.isUsingCustomUSDZ {
                    finishSwatches(
                        finishes: state.selectedDevice.finishes,
                        selected: state.selectedFinish,
                        onSelect: { state.selectFinish($0) }
                    )
                }

                HStack(spacing: 6) {
                    StudioActionButton(
                        title: "Importar .USDZ…",
                        symbolName: "cube.transparent",
                        action: onImportUSDZ
                    )

                    if state.isUsingCustomUSDZ {
                        StudioIconButton(
                            symbolName: "xmark.circle.fill",
                            helpText: "Volver al modelo integrado",
                            action: { state.clearCustomUSDZ() }
                        )
                    }
                }
            }

            StudioSection(state.sceneComposition == .single ? "Pantalla" : "Pantalla principal") {
                HStack(spacing: 10) {
                    if let cgImage = state.screenImage {
                        Image(decorative: cgImage, scale: 1.0)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 42, height: 60)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(StudioPalette.hairlineStrong, lineWidth: 1)
                            )
                    }

                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 5) {
                            Text(state.screenImageName)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(StudioPalette.textPrimary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            if state.screenVideoURL != nil {
                                Text("VIDEO")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(StudioPalette.jadeBright)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(StudioPalette.jadeFill, in: Capsule())
                            }
                        }

                        HStack(spacing: 6) {
                            StudioActionButton(title: "Elegir…", action: onImportScreen)
                            StudioActionButton(title: "Ejemplo", action: { state.restoreSampleScreen() })
                        }
                    }
                }

                StudioSegmentedPicker(
                    options: ScreenContentMode.allCases,
                    selection: Binding(
                        get: { state.screenContentMode },
                        set: {
                            state.screenContentMode = $0
                            state.materialRevision += 1
                        }
                    ),
                    title: { $0.title }
                )

                StudioToggleRow(
                    label: "Reflejo de cristal",
                    isOn: Binding(
                        get: { state.glassReflectionEnabled },
                        set: {
                            state.glassReflectionEnabled = $0
                            state.materialRevision += 1
                        }
                    )
                )

                if state.glassReflectionEnabled {
                    StudioScrubberSlider(
                        label: "Intensidad de reflejo",
                        value: Binding(
                            get: { state.glassReflectionStrength * 100 },
                            set: {
                                state.glassReflectionStrength = $0 / 100
                                state.materialRevision += 1
                            }
                        ),
                        range: 5...100,
                        format: "%.0f%%",
                        defaultValue: 72
                    )
                }
            }

            if state.sceneComposition != .single {
                StudioSection("Dispositivo secundario") {
                    Picker("Secundario", selection: Binding(
                        get: { state.secondaryDevice.id },
                        set: { id in
                            if let spec = DeviceSpec.catalog.first(where: { $0.id == id }) {
                                state.selectSecondaryDevice(spec)
                            }
                        }
                    )) {
                        ForEach(DeviceSpec.catalog) { dev in
                            Text("\(dev.name) (\(dev.platform.rawValue))").tag(dev.id)
                        }
                    }
                    .labelsHidden()
                    .focusEffectDisabled()

                    finishSwatches(
                        finishes: state.secondaryDevice.finishes,
                        selected: state.secondaryFinish,
                        onSelect: { state.selectSecondaryFinish($0) }
                    )

                    HStack(spacing: 10) {
                        if let cg = state.secondaryScreenImage {
                            Image(decorative: cg, scale: 1.0)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 38, height: 54)
                                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .strokeBorder(StudioPalette.hairlineStrong, lineWidth: 1)
                                )
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            Text(state.secondaryScreenImageName)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(StudioPalette.textPrimary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            HStack(spacing: 6) {
                                StudioActionButton(title: "Elegir…") {
                                    state.requestOpenSecondaryScreenPicker = true
                                }
                                StudioActionButton(title: "Ejemplo") {
                                    state.restoreSecondarySampleScreen()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Tab 2: Encuadre

    private var framingTabContent: some View {
        Group {
            StudioSection("Ángulos rápidos") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(CameraPreset.allCases) { preset in
                        StudioSelectTile(
                            title: preset.title,
                            symbolName: preset.symbolName,
                            isSelected: state.selectedPreset == preset,
                            action: {
                                state.isPlayingAnimation = false
                                state.apply(preset: preset)
                            }
                        )
                    }
                }

                HStack(spacing: 12) {
                    inlineLinkButton("Restablecer cámara") {
                        state.isPlayingAnimation = false
                        state.resetCamera()
                    }
                    Spacer()
                    inlineLinkButton("Centrar paneo") {
                        state.resetPan()
                    }
                }
                .padding(.top, 2)
            }

            StudioSection("Control del lienzo") {
                StudioSegmentedPicker(
                    options: ViewportDragTool.allCases,
                    selection: $state.viewportTool,
                    title: { $0 == .orbit ? "Rotar" : "Mover" },
                    symbol: { $0 == .orbit ? "rotate.3d" : "arrow.up.and.down.and.arrow.left.and.right" }
                )

                StudioScrubberSlider(
                    label: "Distancia",
                    value: Binding(
                        get: { state.cameraPose.distance },
                        set: { state.selectedPreset = nil; state.cameraPose.distance = $0 }
                    ),
                    range: 0.20...0.78,
                    format: "%.2fm",
                    defaultValue: 0.44
                )

                StudioScrubberSlider(
                    label: "Lente (FOV)",
                    value: Binding(
                        get: { state.cameraPose.fov },
                        set: { state.selectedPreset = nil; state.cameraPose.fov = $0 }
                    ),
                    range: 18...60,
                    format: "%.0f°",
                    defaultValue: 32
                )
            }

            StudioSection("Ajuste fino") {
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        showFineCameraControls.toggle()
                    }
                } label: {
                    HStack {
                        Text("Rotación y paneo X / Y / Z")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(StudioPalette.valueText)
                        Spacer()
                        Image(systemName: showFineCameraControls ? "chevron.down" : "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(StudioPalette.textMuted)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()

                if showFineCameraControls {
                    VStack(spacing: 10) {
                        StudioScrubberSlider(
                            label: "Rotación (Yaw)",
                            value: Binding(get: { state.cameraPose.yaw }, set: { state.selectedPreset = nil; state.cameraPose.yaw = $0 }),
                            range: -180...180,
                            format: "%.0f°",
                            defaultValue: 0
                        )
                        StudioScrubberSlider(
                            label: "Elevación (Pitch)",
                            value: Binding(get: { state.cameraPose.pitch }, set: { state.selectedPreset = nil; state.cameraPose.pitch = $0 }),
                            range: -75...75,
                            format: "%.0f°",
                            defaultValue: 0
                        )
                        StudioScrubberSlider(
                            label: "Inclinación (Roll)",
                            value: Binding(get: { state.cameraPose.roll }, set: { state.selectedPreset = nil; state.cameraPose.roll = $0 }),
                            range: -45...45,
                            format: "%.0f°",
                            defaultValue: 0
                        )

                        Rectangle().fill(StudioPalette.hairline).frame(height: 1).padding(.vertical, 2)

                        StudioScrubberSlider(
                            label: "Paneo X",
                            value: Binding(get: { state.cameraPose.panX }, set: { state.selectedPreset = nil; state.cameraPose.panX = $0 }),
                            range: -0.30...0.30,
                            format: "%.3fm",
                            defaultValue: 0
                        )
                        StudioScrubberSlider(
                            label: "Paneo Y",
                            value: Binding(get: { state.cameraPose.panY }, set: { state.selectedPreset = nil; state.cameraPose.panY = $0 }),
                            range: -0.30...0.30,
                            format: "%.3fm",
                            defaultValue: 0
                        )
                        StudioScrubberSlider(
                            label: "Paneo Z",
                            value: Binding(get: { state.cameraPose.panZ }, set: { state.selectedPreset = nil; state.cameraPose.panZ = $0 }),
                            range: -0.30...0.30,
                            format: "%.3fm",
                            defaultValue: 0
                        )
                    }
                    .padding(.top, 4)
                }
            }
        }
    }

    // MARK: - Tab 3: Estudio

    private var studioTabContent: some View {
        Group {
            StudioSection("Lienzo de salida") {
                Picker("Lienzo", selection: $state.exportPreset) {
                    ForEach(ExportResolutionPreset.allCases) { preset in
                        Text("\(preset.title) · \(preset.width)×\(preset.height)").tag(preset)
                    }
                }
                .labelsHidden()
                .focusEffectDisabled()
            }

            StudioSection("Fondo") {
                VStack(alignment: .leading, spacing: 10) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 8) {
                        ForEach(ViewportBackgroundStyle.studioAndColorPresets) { bg in
                            let selected = state.viewportBackground == bg
                            Button {
                                state.recordUndoSnapshot()
                                state.viewportBackground = bg
                            } label: {
                                VStack(spacing: 4) {
                                    Group {
                                        switch bg {
                                        case .transparent:
                                            CheckerboardView()
                                        case .customSolid:
                                            state.customBackground.color1.swiftUIColor
                                        case .customGradient:
                                            LinearGradient(colors: [state.customBackground.color1.swiftUIColor, state.customBackground.color2.swiftUIColor], startPoint: .topLeading, endPoint: .bottomTrailing)
                                        case .customImage:
                                            if let bgImg = state.backgroundImage {
                                                Image(decorative: bgImg, scale: 1.0)
                                                    .resizable()
                                                    .aspectRatio(contentMode: .fill)
                                            } else {
                                                StudioPalette.chromeElevated
                                                    .overlay(Image(systemName: "photo").font(.system(size: 10)).foregroundStyle(StudioPalette.textMuted))
                                            }
                                        default:
                                            let (c1, c2) = bg.gradientColors
                                            LinearGradient(colors: [c1.swiftUIColor, c2.swiftUIColor], startPoint: .topLeading, endPoint: .bottomTrailing)
                                        }
                                    }
                                    .frame(height: 26)
                                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                                            .strokeBorder(selected ? StudioPalette.jadeBright : StudioPalette.hairlineStrong, lineWidth: selected ? 1.75 : 1)
                                    )
                                    Text(bg.title)
                                        .font(.system(size: 9, weight: selected ? .semibold : .regular))
                                        .foregroundStyle(selected ? StudioPalette.textPrimary : StudioPalette.textMuted)
                                        .lineLimit(1)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .focusEffectDisabled()
                        }
                    }

                    Text("Piedras y minerales")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(StudioPalette.textMuted)
                        .padding(.top, 2)

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 8) {
                        ForEach(ViewportBackgroundStyle.stonePresets) { bg in
                            stoneSwatchButton(
                                title: bg.title,
                                style: bg,
                                isSelected: state.viewportBackground == bg,
                                height: 34
                            ) {
                                state.recordUndoSnapshot()
                                state.viewportBackground = bg
                            }
                        }
                    }
                }

                if state.viewportBackground == .customSolid {
                    ColorPicker("Color sólido", selection: bgColorBinding(\.color1), supportsOpacity: false)
                        .font(.system(size: 11.5))
                } else if state.viewportBackground == .customGradient {
                    HStack(spacing: 12) {
                        ColorPicker("Inicio", selection: bgColorBinding(\.color1), supportsOpacity: false)
                            .font(.system(size: 11.5))
                        ColorPicker("Fin", selection: bgColorBinding(\.color2), supportsOpacity: false)
                            .font(.system(size: 11.5))
                    }
                    StudioScrubberSlider(
                        label: "Ángulo",
                        value: Binding(
                            get: { Float(state.customBackground.gradientAngleDegrees) },
                            set: { state.customBackground.gradientAngleDegrees = Double($0) }
                        ),
                        range: 0...360,
                        format: "%.0f°",
                        defaultValue: 135
                    )
                } else if state.viewportBackground == .customImage {
                    HStack(spacing: 8) {
                        Text(state.backgroundImageName)
                            .font(.system(size: 11))
                            .foregroundStyle(StudioPalette.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        StudioActionButton(title: "Elegir…") {
                            state.requestOpenBackgroundImagePicker = true
                        }
                        .frame(width: 78)
                    }
                    StudioScrubberSlider(
                        label: "Desenfoque",
                        value: Binding(
                            get: { Float(state.customBackground.imageBlurRadius) },
                            set: { state.customBackground.imageBlurRadius = Double($0) }
                        ),
                        range: 0...40,
                        format: "%.0f px",
                        defaultValue: 0
                    )
                } else if state.viewportBackground.isStone {
                    StudioScrubberSlider(
                        label: "Desenfoque (bokeh)",
                        value: Binding(
                            get: { Float(state.customBackground.imageBlurRadius) },
                            set: { state.customBackground.imageBlurRadius = Double($0) }
                        ),
                        range: 0...40,
                        format: "%.0f px",
                        defaultValue: 0
                    )
                }
            }

            StudioSection("Escenario 3D") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(StudioStagePreset.allCases) { stage in
                        StudioSelectTile(
                            title: stage.title,
                            symbolName: stage.symbolName,
                            isSelected: state.stagePreset == stage,
                            action: { state.selectStage(stage) }
                        )
                    }
                }

                if state.stagePreset != .none {
                    Text("Piedra del escenario")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(StudioPalette.textMuted)
                        .padding(.top, 2)

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 8) {
                        ForEach(StudioStoneMaterial.allCases) { stone in
                            stoneSwatchButton(
                                title: stone.title,
                                style: stone.backgroundStyle,
                                isSelected: state.stageMaterial == stone,
                                height: 30
                            ) {
                                state.selectStageMaterial(stone)
                            }
                        }
                    }

                    VStack(spacing: 8) {
                        StudioToggleRow(
                            label: "Reflejo en piedra",
                            isOn: Binding(
                                get: { state.stageReflectionEnabled },
                                set: { state.setStageReflectionEnabled($0) }
                            )
                        )
                        StudioToggleRow(
                            label: "Micro-relieve de piedra",
                            isOn: Binding(
                                get: { state.stageReliefEnabled },
                                set: { state.setStageReliefEnabled($0) }
                            )
                        )
                    }
                    .padding(.top, 4)
                }
            }

            StudioSection("Iluminación HDRI") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(StudioLightingPreset.allCases) { preset in
                        StudioSelectTile(
                            title: preset.title,
                            swatch: AnyView(
                                Circle()
                                    .fill(lightingMoodColor(preset))
                                    .frame(width: 8, height: 8)
                            ),
                            isSelected: state.lightingPreset == preset,
                            alignment: .leading,
                            action: { state.updateLighting(preset: preset) }
                        )
                    }
                }

                StudioScrubberSlider(
                    label: "Ángulo de reflejos",
                    value: $state.environmentRotation,
                    range: 0...360,
                    format: "%.0f°",
                    defaultValue: 0
                )

                StudioScrubberSlider(
                    label: "Intensidad de luz",
                    value: Binding(
                        get: { state.lightIntensity },
                        set: {
                            state.lightIntensity = $0
                            state.lightingRevision += 1
                        }
                    ),
                    range: 0.3...2.0,
                    format: "%.2fx",
                    defaultValue: 1.0
                )

                StudioToggleRow(label: "Sombra de contacto", isOn: $state.showShadow)
            }
        }
    }

    // MARK: - Tab 4: Video

    private var videoTabContent: some View {
        Group {
            StudioSection("Movimiento 3D") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(AnimationMotionPreset.allCases) { preset in
                        StudioSelectTile(
                            title: preset.title,
                            symbolName: preset.symbolName,
                            isSelected: state.animation.activePreset == preset,
                            action: {
                                state.isPlayingAnimation = false
                                state.applyAnimationPreset(preset)
                            }
                        )
                    }
                }

                Picker("Curva", selection: $state.animation.easing) {
                    ForEach(AnimationEasingCurve.allCases) { curve in
                        Text(curve.title).tag(curve)
                    }
                }
                .focusEffectDisabled()

                StudioScrubberSlider(
                    label: "Duración",
                    value: Binding(
                        get: { Float(state.animation.duration) },
                        set: { state.animation.duration = Double(($0 * 2).rounded() / 2) }
                    ),
                    range: 1.0...10.0,
                    format: "%.1fs",
                    defaultValue: 3.0
                )

                HStack(spacing: 10) {
                    StudioSegmentedPicker(
                        options: [30, 60].map { FPSOption(value: $0) },
                        selection: Binding(
                            get: { FPSOption(value: state.animation.fps == 60 ? 60 : 30) },
                            set: { state.animation.fps = $0.value }
                        ),
                        title: { "\($0.value) fps" }
                    )
                    .frame(width: 124)

                    Spacer()

                    StudioToggleRow(label: "Loop", isOn: $state.animation.pingPong)
                        .frame(width: 78)
                }
            }

            StudioSection("Keyframes") {
                HStack(spacing: 6) {
                    StudioActionButton(title: "Inicio") {
                        state.isPlayingAnimation = false
                        state.captureStartKeyframe()
                    }
                    StudioActionButton(title: "+ Aquí", symbolName: "diamond") {
                        state.addKeyframeAtCurrentTime()
                    }
                    StudioActionButton(title: "Fin") {
                        state.isPlayingAnimation = false
                        state.captureEndKeyframe()
                    }
                }

                let kfs = state.animation.effectiveKeyframes
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(Array(kfs.enumerated()), id: \.element.id) { idx, kf in
                            let isEndpoint = (idx == 0 || idx == kfs.count - 1)
                            let isActive = abs(state.animationProgress - kf.time) < 0.03
                            HStack(spacing: 4) {
                                Button {
                                    state.jumpToKeyframe(kf)
                                } label: {
                                    Text(kf.label.isEmpty ? String(format: "%.1fs", kf.time * state.animation.duration) : kf.label)
                                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                                        .foregroundStyle(isActive ? StudioPalette.jadeBright : StudioPalette.valueText)
                                }
                                .buttonStyle(.plain)
                                .focusEffectDisabled()

                                if !isEndpoint {
                                    Button {
                                        state.removeKeyframe(id: kf.id)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 8, weight: .bold))
                                            .foregroundStyle(StudioPalette.textMuted)
                                    }
                                    .buttonStyle(.plain)
                                    .focusEffectDisabled()
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                isActive ? StudioPalette.jadeFill : StudioPalette.chromeElevated,
                                in: Capsule()
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(isActive ? StudioPalette.jadeBright.opacity(0.5) : StudioPalette.hairline, lineWidth: 1)
                            )
                        }
                    }
                }
            }

            StudioSection(
                "Títulos en video",
                trailing: {
                    Toggle("", isOn: Binding(
                        get: { state.textOverlay.isEnabled },
                        set: { enabled in
                            state.textOverlay.isEnabled = enabled
                            if enabled { showTextOverlayControls = true }
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .tint(StudioPalette.jade)
                    .focusEffectDisabled()
                }
            ) {
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        showTextOverlayControls.toggle()
                    }
                } label: {
                    HStack {
                        Text(state.textOverlay.isEnabled ? "Editar texto y tiempos" : "Configurar títulos cinéticos")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(StudioPalette.valueText)
                        Spacer()
                        Image(systemName: showTextOverlayControls ? "chevron.down" : "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(StudioPalette.textMuted)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()

                if showTextOverlayControls {
                    VStack(alignment: .leading, spacing: 9) {
                        Picker("Posición", selection: $state.textOverlay.position) {
                            ForEach(VideoOverlayPosition.allCases) { pos in
                                Text(pos.title).tag(pos)
                            }
                        }
                        .focusEffectDisabled()

                        Picker("Animación", selection: Binding(
                            get: { state.textOverlay.animation },
                            set: { state.textOverlay.animation = $0 }
                        )) {
                            ForEach(VideoOverlayAnimation.allCases) { anim in
                                Text(anim.title).tag(anim)
                            }
                        }
                        .focusEffectDisabled()

                        Picker("Tipografía", selection: $state.textOverlay.fontFamily) {
                            ForEach(StoreFontFamily.allCases) { font in
                                Text(font.title).tag(font)
                            }
                        }
                        .focusEffectDisabled()

                        TextField("Antetítulo", text: $state.textOverlay.eyebrow)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11.5))
                        TextField("Título (*palabra* = acento)", text: $state.textOverlay.headline)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11.5))
                        TextField("Subtítulo", text: $state.textOverlay.subtitle)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11.5))

                        HStack(spacing: 12) {
                            ColorPicker("Texto", selection: rgbaBinding(\.textColor), supportsOpacity: false)
                                .font(.system(size: 11))
                            ColorPicker("Acento", selection: rgbaBinding(\.accentColor), supportsOpacity: false)
                                .font(.system(size: 11))
                        }

                        StudioScrubberSlider(
                            label: "Escala",
                            value: Binding(get: { Float(state.textOverlay.headlineScale * 100) }, set: { state.textOverlay.headlineScale = Double($0 / 100) }),
                            range: 60...150,
                            format: "%.0f%%",
                            defaultValue: 100
                        )
                        StudioScrubberSlider(
                            label: "Aparece",
                            value: Binding(get: { Float(state.textOverlay.appearAt * 100) }, set: { state.textOverlay.appearAt = Double($0 / 100) }),
                            range: 0...85,
                            format: "%.0f%%",
                            defaultValue: 0
                        )
                        StudioScrubberSlider(
                            label: "Desaparece",
                            value: Binding(get: { Float(state.textOverlay.disappearAt * 100) }, set: { state.textOverlay.disappearAt = Double($0 / 100) }),
                            range: 15...100,
                            format: "%.0f%%",
                            defaultValue: 100
                        )

                        StudioActionButton(title: "Ajustar encuadre", symbolName: "rectangle.split.2x1") {
                            switch state.textOverlay.position {
                            case .leftSplit: state.cameraPose.panX = -0.045
                            case .rightSplit: state.cameraPose.panX = 0.045
                            case .topCenter, .bottomCenter: state.cameraPose.panX = 0.0
                            }
                            state.selectedPreset = nil
                        }
                    }
                    .padding(.top, 4)
                }
            }

            HStack(spacing: 8) {
                StudioActionButton(
                    title: state.isPlayingAnimation ? "Pausar" : "Reproducir",
                    symbolName: state.isPlayingAnimation ? "pause.fill" : "play.fill"
                ) {
                    state.showAnimationTimeline = true
                    if !state.isPlayingAnimation && state.animationProgress >= 0.99 {
                        state.scrubAnimation(to: 0.0)
                    }
                    state.isPlayingAnimation.toggle()
                }

                StudioActionButton(
                    title: "Exportar…",
                    symbolName: "film.stack",
                    prominent: true
                ) {
                    state.isPlayingAnimation = false
                    state.showVideoExportSheet = true
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
        }
    }

    // MARK: - Helpers

    private struct FPSOption: Identifiable, Hashable {
        let value: Int
        var id: Int { value }
    }

    private func inlineLinkButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(StudioPalette.jadeBright)
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
    }

    private func stoneSwatchButton(
        title: String,
        style: ViewportBackgroundStyle,
        isSelected: Bool,
        height: CGFloat,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Group {
                    if let img = BackgroundRenderer.stoneImage(for: style) {
                        Image(decorative: img, scale: 1.0)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        let (c1, c2) = style.gradientColors
                        LinearGradient(colors: [c1.swiftUIColor, c2.swiftUIColor], startPoint: .topLeading, endPoint: .bottomTrailing)
                    }
                }
                .frame(height: height)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(isSelected ? StudioPalette.jadeBright : StudioPalette.hairlineStrong, lineWidth: isSelected ? 1.75 : 1)
                )
                Text(title)
                    .font(.system(size: 9, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? StudioPalette.textPrimary : StudioPalette.textMuted)
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
    }

    private func finishSwatches(
        finishes: [DeviceFinish],
        selected: DeviceFinish,
        onSelect: @escaping (DeviceFinish) -> Void
    ) -> some View {
        HStack(spacing: 8) {
            ForEach(finishes) { finish in
                let isSelected = selected.id == finish.id
                Button {
                    onSelect(finish)
                } label: {
                    VStack(spacing: 4) {
                        Circle()
                            .fill(finish.swatchColor)
                            .frame(width: 22, height: 22)
                            .overlay(
                                Circle()
                                    .strokeBorder(isSelected ? StudioPalette.jadeBright : Color.white.opacity(0.22), lineWidth: isSelected ? 2 : 1)
                            )
                            .shadow(color: isSelected ? StudioPalette.jade.opacity(0.35) : .clear, radius: 4)
                        Text(finish.name)
                            .font(.system(size: 9.5, weight: isSelected ? .semibold : .regular))
                            .lineLimit(1)
                            .foregroundStyle(isSelected ? StudioPalette.textPrimary : StudioPalette.textMuted)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
            }
        }
    }

    private func lightingMoodColor(_ preset: StudioLightingPreset) -> Color {
        switch preset {
        case .studioSoft: return Color(red: 0.78, green: 0.84, blue: 0.94)
        case .dramaticRim: return Color(red: 0.35, green: 0.62, blue: 1.0)
        case .cleanDaylight: return Color(red: 0.98, green: 0.96, blue: 0.90)
        case .architecturalLoft: return Color(red: 0.92, green: 0.82, blue: 0.68)
        case .neonCyber: return Color(red: 0.86, green: 0.25, blue: 0.82)
        case .goldenSunset: return Color(red: 0.98, green: 0.56, blue: 0.26)
        }
    }

    private func bgColorBinding(_ keyPath: WritableKeyPath<CustomBackgroundConfig, RGBAColor>) -> Binding<Color> {
        Binding(
            get: { state.customBackground[keyPath: keyPath].swiftUIColor },
            set: { newColor in
                if let ns = NSColor(newColor).usingColorSpace(.sRGB) {
                    state.customBackground[keyPath: keyPath] = RGBAColor(
                        r: Double(ns.redComponent),
                        g: Double(ns.greenComponent),
                        b: Double(ns.blueComponent),
                        a: 1.0
                    )
                }
            }
        )
    }

    private func rgbaBinding(_ keyPath: WritableKeyPath<VideoTextOverlayConfig, RGBAColor>) -> Binding<Color> {
        Binding(
            get: { state.textOverlay[keyPath: keyPath].swiftUIColor },
            set: { newColor in
                if let ns = NSColor(newColor).usingColorSpace(.sRGB) {
                    state.textOverlay[keyPath: keyPath] = RGBAColor(
                        r: Double(ns.redComponent),
                        g: Double(ns.greenComponent),
                        b: Double(ns.blueComponent),
                        a: 1.0
                    )
                }
            }
        )
    }
}
