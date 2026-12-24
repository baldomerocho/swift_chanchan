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

    var body: some View {
        VStack(spacing: 0) {
            // Calm 4-Tab Pill Strip — eliminates the endless "spaceship cockpit" scroll column
            HStack(spacing: 4) {
                ForEach(InspectorTab.allCases) { tab in
                    let selected = activeTab == tab
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            activeTab = tab
                        }
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: tab.symbolName)
                                .font(.system(size: 13, weight: selected ? .semibold : .regular))
                            Text(tab.title)
                                .font(.system(size: 10, weight: selected ? .semibold : .medium))
                        }
                        .foregroundStyle(selected ? Color.accentColor : .secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            selected ? Color.accentColor.opacity(0.14) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(6)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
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
                .padding(.horizontal, 14)
                .padding(.bottom, 18)
                .padding(.top, 2)
            }
        }
        .frame(width: 316)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Tab 1: Escena (Composition, Devices, Finishes & Screens)

    private var sceneTabContent: some View {
        Group {
            studioCard(title: "Composición", systemImage: "square.on.square") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(SceneCompositionPreset.allCases) { preset in
                        let selected = state.sceneComposition == preset
                        Button {
                            state.selectComposition(preset)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: preset.symbolName)
                                    .font(.caption)
                                Text(preset.title)
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 6)
                            .background(
                                selected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.04),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(selected ? Color.accentColor.opacity(0.6) : .clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            studioCard(
                title: state.sceneComposition == .single ? "Dispositivo" : "Dispositivo principal",
                systemImage: state.selectedDevice.platform.symbolName
            ) {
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

                if !state.isUsingCustomUSDZ {
                    finishSwatches(
                        finishes: state.selectedDevice.finishes,
                        selected: state.selectedFinish,
                        onSelect: { state.selectFinish($0) }
                    )
                }

                HStack(spacing: 8) {
                    Button(action: onImportUSDZ) {
                        Label("Importar .USDZ…", systemImage: "cube.transparent")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)

                    if state.isUsingCustomUSDZ {
                        Button {
                            state.clearCustomUSDZ()
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                        }
                        .buttonStyle(.borderless)
                        .help("Volver al modelo integrado")
                    }
                }
            }

            studioCard(title: state.sceneComposition == .single ? "Pantalla" : "Pantalla principal", systemImage: "photo") {
                HStack(spacing: 10) {
                    if let cgImage = state.screenImage {
                        Image(decorative: cgImage, scale: 1.0)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 44, height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                            )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 5) {
                            Text(state.screenImageName)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                                .truncationMode(.middle)
                            if state.screenVideoURL != nil {
                                Text("VIDEO")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Color.accentColor.opacity(0.24), in: Capsule())
                            }
                        }

                        HStack(spacing: 6) {
                            Button("Elegir…", action: onImportScreen)
                                .controlSize(.small)
                                .help("Elegir captura (PNG/JPG/HEIC) o video (MP4/MOV)")
                            Button("Ejemplo") {
                                state.restoreSampleScreen()
                            }
                            .controlSize(.small)
                        }
                    }
                }

                Picker("Ajuste", selection: Binding(
                    get: { state.screenContentMode },
                    set: {
                        state.screenContentMode = $0
                        state.materialRevision += 1
                    }
                )) {
                    ForEach(ScreenContentMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Toggle("Reflejo de cristal", isOn: Binding(
                    get: { state.glassReflectionEnabled },
                    set: {
                        state.glassReflectionEnabled = $0
                        state.materialRevision += 1
                    }
                ))
                .font(.caption.weight(.medium))

                if state.glassReflectionEnabled {
                    sliderRow(
                        label: "Intensidad",
                        value: Binding(
                            get: { state.glassReflectionStrength * 100 },
                            set: {
                                state.glassReflectionStrength = $0 / 100
                                state.materialRevision += 1
                            }
                        ),
                        range: 5...100,
                        format: "%.0f%%"
                    )
                }
            }

            if state.sceneComposition != .single {
                studioCard(title: "Dispositivo secundario", systemImage: state.secondaryDevice.platform.symbolName) {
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
                                .frame(width: 40, height: 58)
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                        VStack(alignment: .leading, spacing: 5) {
                            Text(state.secondaryScreenImageName)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                                .truncationMode(.middle)
                            HStack(spacing: 6) {
                                Button("Elegir…") {
                                    state.requestOpenSecondaryScreenPicker = true
                                }
                                .controlSize(.small)
                                Button("Ejemplo") {
                                    state.restoreSecondarySampleScreen()
                                }
                                .controlSize(.small)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Tab 2: Encuadre (Camera Presets, Distance, FOV + Collapsible Precision Axes)

    private var framingTabContent: some View {
        Group {
            studioCard(title: "Ángulos rápidos", systemImage: "camera") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(CameraPreset.allCases) { preset in
                        let selected = state.selectedPreset == preset
                        Button {
                            state.isPlayingAnimation = false
                            state.apply(preset: preset)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: preset.symbolName)
                                    .font(.caption2)
                                Text(preset.title)
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                selected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.04),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(selected ? Color.accentColor.opacity(0.6) : .clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack {
                    Button("Restablecer cámara") {
                        state.isPlayingAnimation = false
                        state.resetCamera()
                    }
                    .font(.caption)
                    .buttonStyle(.link)
                    Spacer()
                    Button("Centrar paneo") {
                        state.resetPan()
                    }
                    .font(.caption)
                    .buttonStyle(.link)
                }
            }

            studioCard(title: "Control del lienzo", systemImage: "hand.draw") {
                Picker("Herramienta", selection: $state.viewportTool) {
                    Label("Rotar", systemImage: "rotate.3d").tag(ViewportDragTool.orbit)
                    Label("Mover", systemImage: "arrow.up.and.down.and.arrow.left.and.right").tag(ViewportDragTool.pan)
                }
                .pickerStyle(.segmented)

                sliderRow(
                    label: "Distancia",
                    value: Binding(
                        get: { state.cameraPose.distance },
                        set: { state.selectedPreset = nil; state.cameraPose.distance = $0 }
                    ),
                    range: 0.20...0.78,
                    format: "%.2fm"
                )

                sliderRow(
                    label: "Lente (FOV)",
                    value: Binding(
                        get: { state.cameraPose.fov },
                        set: { state.selectedPreset = nil; state.cameraPose.fov = $0 }
                    ),
                    range: 18...60,
                    format: "%.0f°"
                )
            }

            VStack(alignment: .leading, spacing: 8) {
                DisclosureGroup("Ajuste fino (Rotación y Paneo X/Y/Z)", isExpanded: $showFineCameraControls) {
                    VStack(spacing: 9) {
                        sliderRow(
                            label: "Rotación (Yaw)",
                            value: Binding(get: { state.cameraPose.yaw }, set: { state.selectedPreset = nil; state.cameraPose.yaw = $0 }),
                            range: -180...180,
                            format: "%.0f°"
                        )
                        sliderRow(
                            label: "Elevación (Pitch)",
                            value: Binding(get: { state.cameraPose.pitch }, set: { state.selectedPreset = nil; state.cameraPose.pitch = $0 }),
                            range: -75...75,
                            format: "%.0f°"
                        )
                        sliderRow(
                            label: "Inclinación (Roll)",
                            value: Binding(get: { state.cameraPose.roll }, set: { state.selectedPreset = nil; state.cameraPose.roll = $0 }),
                            range: -45...45,
                            format: "%.0f°"
                        )
                        Divider()
                        sliderRow(
                            label: "Paneo X",
                            value: Binding(get: { state.cameraPose.panX }, set: { state.selectedPreset = nil; state.cameraPose.panX = $0 }),
                            range: -0.30...0.30,
                            format: "%.3fm"
                        )
                        sliderRow(
                            label: "Paneo Y",
                            value: Binding(get: { state.cameraPose.panY }, set: { state.selectedPreset = nil; state.cameraPose.panY = $0 }),
                            range: -0.30...0.30,
                            format: "%.3fm"
                        )
                        sliderRow(
                            label: "Paneo Z",
                            value: Binding(get: { state.cameraPose.panZ }, set: { state.selectedPreset = nil; state.cameraPose.panZ = $0 }),
                            range: -0.30...0.30,
                            format: "%.3fm"
                        )
                    }
                    .padding(.top, 8)
                }
                .font(.caption.weight(.semibold))
            }
            .padding(12)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
            )
        }
    }

    // MARK: - Tab 3: Estudio (Canvas, Visual Background Swatches & 6 HDRI Studios)

    private var studioTabContent: some View {
        Group {
            studioCard(title: "Lienzo de salida", systemImage: "aspectratio") {
                Picker("Lienzo", selection: $state.exportPreset) {
                    ForEach(ExportResolutionPreset.allCases) { preset in
                        Text("\(preset.title) · \(preset.width)×\(preset.height)").tag(preset)
                    }
                }
                .labelsHidden()
            }

            studioCard(title: "Fondo", systemImage: "paintpalette") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Estudio y color")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 8) {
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
                                                Color.secondary.opacity(0.25)
                                                    .overlay(Image(systemName: "photo").font(.caption2))
                                            }
                                        default:
                                            let (c1, c2) = bg.gradientColors
                                            LinearGradient(colors: [c1.swiftUIColor, c2.swiftUIColor], startPoint: .topLeading, endPoint: .bottomTrailing)
                                        }
                                    }
                                    .frame(height: 28)
                                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.18), lineWidth: selected ? 2 : 1)
                                    )
                                    Text(bg.title)
                                        .font(.system(size: 9, weight: selected ? .semibold : .regular))
                                        .foregroundStyle(selected ? .primary : .secondary)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text("Piedras y minerales")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.top, 2)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 8) {
                        ForEach(ViewportBackgroundStyle.stonePresets) { bg in
                            let selected = state.viewportBackground == bg
                            Button {
                                state.recordUndoSnapshot()
                                state.viewportBackground = bg
                            } label: {
                                VStack(spacing: 4) {
                                    Group {
                                        if let stoneImg = BackgroundRenderer.stoneImage(for: bg) {
                                            Image(decorative: stoneImg, scale: 1.0)
                                                .resizable()
                                                .aspectRatio(contentMode: .fill)
                                        } else {
                                            let (c1, c2) = bg.gradientColors
                                            LinearGradient(colors: [c1.swiftUIColor, c2.swiftUIColor], startPoint: .topLeading, endPoint: .bottomTrailing)
                                        }
                                    }
                                    .frame(height: 34)
                                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.18), lineWidth: selected ? 2 : 1)
                                    )
                                    Text(bg.title)
                                        .font(.system(size: 9, weight: selected ? .semibold : .regular))
                                        .foregroundStyle(selected ? .primary : .secondary)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if state.viewportBackground == .customSolid {
                    ColorPicker("Color sólido", selection: bgColorBinding(\.color1), supportsOpacity: false)
                        .font(.caption)
                } else if state.viewportBackground == .customGradient {
                    HStack(spacing: 12) {
                        ColorPicker("Inicio", selection: bgColorBinding(\.color1), supportsOpacity: false)
                            .font(.caption)
                        ColorPicker("Fin", selection: bgColorBinding(\.color2), supportsOpacity: false)
                            .font(.caption)
                    }
                    sliderRow(
                        label: "Ángulo",
                        value: Binding(
                            get: { Float(state.customBackground.gradientAngleDegrees) },
                            set: { state.customBackground.gradientAngleDegrees = Double($0) }
                        ),
                        range: 0...360,
                        format: "%.0f°"
                    )
                } else if state.viewportBackground == .customImage {
                    HStack {
                        Text(state.backgroundImageName)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button("Elegir…") {
                            state.requestOpenBackgroundImagePicker = true
                        }
                        .controlSize(.small)
                    }
                    sliderRow(
                        label: "Desenfoque",
                        value: Binding(
                            get: { Float(state.customBackground.imageBlurRadius) },
                            set: { state.customBackground.imageBlurRadius = Double($0) }
                        ),
                        range: 0...40,
                        format: "%.0f px"
                    )
                } else if state.viewportBackground.isStone {
                    sliderRow(
                        label: "Desenfoque (bokeh)",
                        value: Binding(
                            get: { Float(state.customBackground.imageBlurRadius) },
                            set: { state.customBackground.imageBlurRadius = Double($0) }
                        ),
                        range: 0...40,
                        format: "%.0f px"
                    )
                }
            }

            studioCard(title: "Escenario 3D", systemImage: "building.columns") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(StudioStagePreset.allCases) { stage in
                        let selected = state.stagePreset == stage
                        Button {
                            state.selectStage(stage)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: stage.symbolName)
                                    .font(.caption2)
                                Text(stage.title)
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                selected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.04),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(selected ? Color.accentColor.opacity(0.6) : .clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                if state.stagePreset != .none {
                    Text("Piedra del escenario")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 8) {
                        ForEach(StudioStoneMaterial.allCases) { stone in
                            let selected = state.stageMaterial == stone
                            Button {
                                state.selectStageMaterial(stone)
                            } label: {
                                VStack(spacing: 4) {
                                    Group {
                                        if let img = BackgroundRenderer.stoneImage(for: stone.backgroundStyle) {
                                            Image(decorative: img, scale: 1.0)
                                                .resizable()
                                                .aspectRatio(contentMode: .fill)
                                        } else {
                                            let (c1, c2) = stone.backgroundStyle.gradientColors
                                            LinearGradient(colors: [c1.swiftUIColor, c2.swiftUIColor], startPoint: .topLeading, endPoint: .bottomTrailing)
                                        }
                                    }
                                    .frame(height: 30)
                                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.18), lineWidth: selected ? 2 : 1)
                                    )
                                    Text(stone.title)
                                        .font(.system(size: 9, weight: selected ? .semibold : .regular))
                                        .foregroundStyle(selected ? .primary : .secondary)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Toggle(
                        "Reflejo en piedra",
                        isOn: Binding(
                            get: { state.stageReflectionEnabled },
                            set: { state.setStageReflectionEnabled($0) }
                        )
                    )
                    .font(.caption)
                    .padding(.top, 2)

                    Toggle(
                        "Micro-relieve de piedra",
                        isOn: Binding(
                            get: { state.stageReliefEnabled },
                            set: { state.setStageReliefEnabled($0) }
                        )
                    )
                    .font(.caption)
                }
            }

            studioCard(title: "Iluminación HDRI", systemImage: "sparkles") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(StudioLightingPreset.allCases) { preset in
                        let selected = state.lightingPreset == preset
                        Button {
                            state.updateLighting(preset: preset)
                        } label: {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(lightingMoodColor(preset))
                                    .frame(width: 9, height: 9)
                                Text(preset.title)
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 7)
                            .background(
                                selected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.04),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(selected ? Color.accentColor.opacity(0.6) : .clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                sliderRow(
                    label: "Ángulo de reflejos",
                    value: $state.environmentRotation,
                    range: 0...360,
                    format: "%.0f°"
                )

                sliderRow(
                    label: "Intensidad de luz",
                    value: Binding(
                        get: { state.lightIntensity },
                        set: {
                            state.lightIntensity = $0
                            state.lightingRevision += 1
                        }
                    ),
                    range: 0.3...2.0,
                    format: "%.2fx"
                )

                Toggle("Sombra de contacto", isOn: $state.showShadow)
                    .font(.caption.weight(.medium))
            }
        }
    }

    // MARK: - Tab 4: Video (Motion Presets, Keyframes, Collapsible Titles & Export)

    private var videoTabContent: some View {
        Group {
            studioCard(title: "Movimiento 3D", systemImage: "wand.and.stars") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(AnimationMotionPreset.allCases) { preset in
                        let selected = state.animation.activePreset == preset
                        Button {
                            state.isPlayingAnimation = false
                            state.applyAnimationPreset(preset)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: preset.symbolName)
                                    .font(.caption2)
                                Text(preset.title)
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 6)
                            .background(
                                selected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.04),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(selected ? Color.accentColor.opacity(0.6) : .clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Picker("Curva", selection: $state.animation.easing) {
                    ForEach(AnimationEasingCurve.allCases) { curve in
                        Text(curve.title).tag(curve)
                    }
                }

                sliderRow(
                    label: "Duración",
                    value: Binding(
                        get: { Float(state.animation.duration) },
                        set: { state.animation.duration = Double(($0 * 2).rounded() / 2) }
                    ),
                    range: 1.0...10.0,
                    format: "%.1fs"
                )

                HStack {
                    Picker("FPS", selection: $state.animation.fps) {
                        Text("30 fps").tag(30)
                        Text("60 fps").tag(60)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 120)
                    Spacer()
                    Toggle("Loop", isOn: $state.animation.pingPong)
                        .font(.caption.weight(.medium))
                }
            }

            studioCard(title: "Keyframes", systemImage: "diamond") {
                HStack(spacing: 6) {
                    Button("Fijar Inicio") {
                        state.isPlayingAnimation = false
                        state.captureStartKeyframe()
                    }
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)

                    Button("+ Aquí") {
                        state.addKeyframeAtCurrentTime()
                    }
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)

                    Button("Fijar Fin") {
                        state.isPlayingAnimation = false
                        state.captureEndKeyframe()
                    }
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)
                }

                let kfs = state.animation.effectiveKeyframes
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(Array(kfs.enumerated()), id: \.element.id) { idx, kf in
                            let isEndpoint = (idx == 0 || idx == kfs.count - 1)
                            let isActive = abs(state.animationProgress - kf.time) < 0.03
                            HStack(spacing: 3) {
                                Button {
                                    state.jumpToKeyframe(kf)
                                } label: {
                                    Text(kf.label.isEmpty ? String(format: "%.1fs", kf.time * state.animation.duration) : kf.label)
                                        .font(.caption2.weight(.medium))
                                }
                                .buttonStyle(.plain)

                                if !isEndpoint {
                                    Button {
                                        state.removeKeyframe(id: kf.id)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 8, weight: .bold))
                                    }
                                    .buttonStyle(.plain)
                                    .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                isActive ? Color.accentColor.opacity(0.22) : Color.primary.opacity(0.06),
                                in: Capsule()
                            )
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    DisclosureGroup("Títulos en Video", isExpanded: $showTextOverlayControls) {
                        VStack(alignment: .leading, spacing: 8) {
                            Picker("Posición", selection: $state.textOverlay.position) {
                                ForEach(VideoOverlayPosition.allCases) { pos in
                                    Text(pos.title).tag(pos)
                                }
                            }
                            Picker("Animación", selection: Binding(
                                get: { state.textOverlay.animation },
                                set: { state.textOverlay.animation = $0 }
                            )) {
                                ForEach(VideoOverlayAnimation.allCases) { anim in
                                    Text(anim.title).tag(anim)
                                }
                            }
                            Picker("Tipografía", selection: $state.textOverlay.fontFamily) {
                                ForEach(StoreFontFamily.allCases) { font in
                                    Text(font.title).tag(font)
                                }
                            }
                            TextField("Antetítulo", text: $state.textOverlay.eyebrow)
                                .textFieldStyle(.roundedBorder)
                                .font(.caption)
                            TextField("Título (*palabra* = acento)", text: $state.textOverlay.headline)
                                .textFieldStyle(.roundedBorder)
                                .font(.caption)
                            TextField("Subtítulo", text: $state.textOverlay.subtitle)
                                .textFieldStyle(.roundedBorder)
                                .font(.caption)
                            HStack(spacing: 12) {
                                ColorPicker("Texto", selection: rgbaBinding(\.textColor), supportsOpacity: false)
                                    .font(.caption)
                                ColorPicker("Acento", selection: rgbaBinding(\.accentColor), supportsOpacity: false)
                                    .font(.caption)
                            }
                            sliderRow(
                                label: "Escala",
                                value: Binding(get: { Float(state.textOverlay.headlineScale * 100) }, set: { state.textOverlay.headlineScale = Double($0 / 100) }),
                                range: 60...150,
                                format: "%.0f%%"
                            )
                            sliderRow(
                                label: "Aparece",
                                value: Binding(get: { Float(state.textOverlay.appearAt * 100) }, set: { state.textOverlay.appearAt = Double($0 / 100) }),
                                range: 0...85,
                                format: "%.0f%%"
                            )
                            sliderRow(
                                label: "Desaparece",
                                value: Binding(get: { Float(state.textOverlay.disappearAt * 100) }, set: { state.textOverlay.disappearAt = Double($0 / 100) }),
                                range: 15...100,
                                format: "%.0f%%"
                            )
                            Button {
                                switch state.textOverlay.position {
                                case .leftSplit: state.cameraPose.panX = -0.045
                                case .rightSplit: state.cameraPose.panX = 0.045
                                case .topCenter, .bottomCenter: state.cameraPose.panX = 0.0
                                }
                                state.selectedPreset = nil
                            } label: {
                                Label("Ajustar encuadre", systemImage: "rectangle.split.2x1")
                                    .frame(maxWidth: .infinity)
                            }
                            .controlSize(.small)
                        }
                        .padding(.top, 8)
                    }
                    .font(.caption.weight(.semibold))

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
                }
            }
            .padding(12)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
            )

            HStack(spacing: 8) {
                Button {
                    state.showAnimationTimeline = true
                    if !state.isPlayingAnimation && state.animationProgress >= 0.99 {
                        state.scrubAnimation(to: 0.0)
                    }
                    state.isPlayingAnimation.toggle()
                } label: {
                    Label(state.isPlayingAnimation ? "Pausar" : "Reproducir", systemImage: state.isPlayingAnimation ? "pause.fill" : "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.regular)

                Button {
                    state.isPlayingAnimation = false
                    state.showVideoExportSheet = true
                } label: {
                    Label("Exportar…", systemImage: "film.stack")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
            }
            .padding(.top, 4)
        }
    }

    // MARK: - Helpers

    private func studioCard<Content: View>(
        title: String,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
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
                    VStack(spacing: 3) {
                        Circle()
                            .fill(finish.swatchColor)
                            .frame(width: 24, height: 24)
                            .overlay(
                                Circle()
                                    .strokeBorder(isSelected ? Color.accentColor : Color.white.opacity(0.25), lineWidth: isSelected ? 2.5 : 1)
                            )
                        Text(finish.name)
                            .font(.system(size: 9.5))
                            .lineLimit(1)
                            .foregroundStyle(isSelected ? .primary : .secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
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

    private func sliderRow(
        label: String,
        value: Binding<Float>,
        range: ClosedRange<Float>,
        format: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(String(format: format, value.wrappedValue))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range)
                .controlSize(.small)
        }
    }
}
