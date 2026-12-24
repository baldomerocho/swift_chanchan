import AppKit
import SwiftUI

struct InspectorView: View {
    @Bindable var state: MockupSceneState
    let onImportScreen: () -> Void
    let onImportUSDZ: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                deviceSection
                Divider()
                if !state.isUsingCustomUSDZ {
                    finishSection
                    Divider()
                }
                screenSection
                Divider()
                cameraSection
                Divider()
                animationSection
                Divider()
                textOverlaySection
                Divider()
                sceneSection
            }
            .padding(16)
        }
        .frame(width: 310)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Device

    private var deviceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Dispositivo", systemImage: "iphone.gen3")

            VStack(spacing: 6) {
                ForEach(DeviceSpec.catalog) { device in
                    let selected = !state.isUsingCustomUSDZ && state.selectedDevice.id == device.id
                    Button {
                        state.selectDevice(device)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: device.platform.symbolName)
                                .font(.title3)
                                .foregroundStyle(selected ? Color.accentColor : .secondary)
                                .frame(width: 24)

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(device.name)
                                        .font(.subheadline.weight(.semibold))
                                    Text(device.platform.rawValue)
                                        .font(.caption2.weight(.medium))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(Color.secondary.opacity(0.18), in: Capsule())
                                }
                                Text(device.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if selected {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                        .padding(10)
                        .background(
                            selected ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(selected ? Color.accentColor.opacity(0.6) : .clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 8) {
                Button {
                    onImportUSDZ()
                } label: {
                    Label("Cargar .USDZ propio…", systemImage: "cube.transparent")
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

            if let url = state.customUSDZURL {
                Text("USDZ activo: \(url.lastPathComponent)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }

    // MARK: - Finish

    private var finishSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Acabado del chasis", systemImage: "paintpalette")

            HStack(spacing: 10) {
                ForEach(state.selectedDevice.finishes) { finish in
                    let isSelected = state.selectedFinish.id == finish.id
                    Button {
                        state.selectFinish(finish)
                    } label: {
                        VStack(spacing: 4) {
                            Circle()
                                .fill(finish.swatchColor)
                                .frame(width: 26, height: 26)
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            isSelected ? Color.accentColor : Color.white.opacity(0.25),
                                            lineWidth: isSelected ? 2.5 : 1
                                        )
                                )
                            Text(finish.name)
                                .font(.caption2)
                                .lineLimit(1)
                                .foregroundStyle(isSelected ? .primary : .secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Screen

    private var screenSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Pantalla (Captura / Video)", systemImage: "photo")

            HStack(spacing: 10) {
                if let cgImage = state.screenImage {
                    Image(decorative: cgImage, scale: 1.0)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 44, height: 78)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.2), lineWidth: 1)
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
                                .font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Color.accentColor.opacity(0.24), in: Capsule())
                        }
                    }

                    HStack(spacing: 6) {
                        Button("Elegir…", action: onImportScreen)
                            .controlSize(.small)
                            .help("Elegir captura (PNG/JPG/HEIC) o grabación de pantalla (MP4/MOV)")
                        Button("Ejemplo") {
                            state.restoreSampleScreen()
                        }
                        .controlSize(.small)
                    }
                }
            }

            Picker("Ajuste", selection: Binding(
                get: { state.screenContentMode },
                set: { newMode in
                    state.screenContentMode = newMode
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
                set: { newValue in
                    state.glassReflectionEnabled = newValue
                    state.materialRevision += 1
                }
            ))
            .font(.subheadline)

            if state.glassReflectionEnabled {
                sliderRow(
                    label: "Intensidad de reflejo",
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
    }

    // MARK: - Camera

    private var cameraSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionHeader("Cámara 3D", systemImage: "camera")
                Spacer()
                Button("Restablecer") {
                    state.resetCamera()
                }
                .font(.caption)
                .buttonStyle(.link)
            }

            sliderRow(
                label: "Rotación (Yaw)",
                value: Binding(
                    get: { state.cameraPose.yaw },
                    set: { state.selectedPreset = nil; state.cameraPose.yaw = $0 }
                ),
                range: -180...180,
                format: "%.0f°"
            )

            sliderRow(
                label: "Elevación (Pitch)",
                value: Binding(
                    get: { state.cameraPose.pitch },
                    set: { state.selectedPreset = nil; state.cameraPose.pitch = $0 }
                ),
                range: -75...75,
                format: "%.0f°"
            )

            sliderRow(
                label: "Inclinación (Roll)",
                value: Binding(
                    get: { state.cameraPose.roll },
                    set: { state.selectedPreset = nil; state.cameraPose.roll = $0 }
                ),
                range: -45...45,
                format: "%.0f°"
            )

            sliderRow(
                label: "Distancia",
                value: Binding(
                    get: { state.cameraPose.distance },
                    set: { state.selectedPreset = nil; state.cameraPose.distance = $0 }
                ),
                range: 0.20...0.75,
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

            Divider()
                .padding(.vertical, 2)

            HStack {
                Text("Paneo (Posición X / Y / Z)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Centrar") {
                    state.resetPan()
                }
                .font(.caption2)
                .buttonStyle(.link)
            }

            sliderRow(
                label: "Paneo X",
                value: Binding(
                    get: { state.cameraPose.panX },
                    set: { state.selectedPreset = nil; state.cameraPose.panX = $0 }
                ),
                range: -0.30...0.30,
                format: "%.3fm"
            )

            sliderRow(
                label: "Paneo Y",
                value: Binding(
                    get: { state.cameraPose.panY },
                    set: { state.selectedPreset = nil; state.cameraPose.panY = $0 }
                ),
                range: -0.30...0.30,
                format: "%.3fm"
            )

            sliderRow(
                label: "Paneo Z",
                value: Binding(
                    get: { state.cameraPose.panZ },
                    set: { state.selectedPreset = nil; state.cameraPose.panZ = $0 }
                ),
                range: -0.30...0.30,
                format: "%.3fm"
            )
        }
    }

    // MARK: - 3D Animation & Video

    private var animationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionHeader("Animación 3D", systemImage: "film")
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        state.showAnimationTimeline.toggle()
                    }
                } label: {
                    Text(state.showAnimationTimeline ? "Ocultar barra" : "Línea de tiempo")
                        .font(.caption)
                }
                .buttonStyle(.link)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                ForEach(AnimationMotionPreset.allCases) { preset in
                    let isSelected = state.animation.activePreset == preset
                    Button {
                        state.isPlayingAnimation = false
                        state.applyAnimationPreset(preset)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: preset.symbolName)
                                .font(.caption)
                            Text(preset.title)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 6)
                        .background(
                            isSelected ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(isSelected ? Color.accentColor.opacity(0.65) : .clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Keyframes A -> B + multi-waypoint storyboard
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Button {
                        state.isPlayingAnimation = false
                        state.captureStartKeyframe()
                    } label: {
                        Label("Fijar Inicio", systemImage: "flag")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)

                    Button {
                        state.isPlayingAnimation = false
                        state.scrubAnimation(to: 0.0)
                        state.showAnimationTimeline = true
                    } label: {
                        Image(systemName: "backward.end.fill")
                    }
                    .controlSize(.small)
                    .help("Ir a la pose de Inicio")
                }

                HStack(spacing: 6) {
                    Button {
                        state.isPlayingAnimation = false
                        state.captureEndKeyframe()
                    } label: {
                        Label("Fijar Fin", systemImage: "flag.checkered")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)

                    Button {
                        state.isPlayingAnimation = false
                        state.scrubAnimation(to: 1.0)
                        state.showAnimationTimeline = true
                    } label: {
                        Image(systemName: "forward.end.fill")
                    }
                    .controlSize(.small)
                    .help("Ir a la pose de Fin")
                }

                Button {
                    state.addKeyframeAtCurrentTime()
                } label: {
                    Label("Añadir Keyframe aquí", systemImage: "plus.diamond")
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.small)

                let kfs = state.animation.effectiveKeyframes
                if kfs.count >= 2 {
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
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(
                                    isActive ? Color.accentColor.opacity(0.24) : Color.secondary.opacity(0.12),
                                    in: Capsule()
                                )
                            }
                        }
                    }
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
                Text("FPS")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Picker("FPS", selection: $state.animation.fps) {
                    Text("30").tag(30)
                    Text("60").tag(60)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 110)
            }

            Toggle("Ida y vuelta (Loop)", isOn: $state.animation.pingPong)
                .font(.subheadline)

            HStack(spacing: 8) {
                Button {
                    state.showAnimationTimeline = true
                    if !state.isPlayingAnimation && state.animationProgress >= 0.99 {
                        state.scrubAnimation(to: 0.0)
                    }
                    state.isPlayingAnimation.toggle()
                } label: {
                    Label(state.isPlayingAnimation ? "Pausar" : "Previsualizar", systemImage: state.isPlayingAnimation ? "pause.fill" : "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.small)

                Button {
                    state.isPlayingAnimation = false
                    state.showVideoExportSheet = true
                } label: {
                    Label("Exportar Video…", systemImage: "film.stack")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
    }

    // MARK: - Animated Video Text Overlays

    private var textOverlaySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Títulos en Video", systemImage: "textformat.alt")

            Toggle("Mostrar texto animado", isOn: $state.textOverlay.isEnabled)
                .font(.subheadline)

            if state.textOverlay.isEnabled {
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
                    label: "Escala de título",
                    value: Binding(
                        get: { Float(state.textOverlay.headlineScale * 100) },
                        set: { state.textOverlay.headlineScale = Double($0 / 100) }
                    ),
                    range: 60...150,
                    format: "%.0f%%"
                )

                sliderRow(
                    label: "Aparece en",
                    value: Binding(
                        get: { Float(state.textOverlay.appearAt * 100) },
                        set: { state.textOverlay.appearAt = Double($0 / 100) }
                    ),
                    range: 0...85,
                    format: "%.0f%%"
                )

                sliderRow(
                    label: "Desaparece en",
                    value: Binding(
                        get: { Float(state.textOverlay.disappearAt * 100) },
                        set: { state.textOverlay.disappearAt = Double($0 / 100) }
                    ),
                    range: 15...100,
                    format: "%.0f%%"
                )

                Button {
                    switch state.textOverlay.position {
                    case .leftSplit:
                        state.cameraPose.panX = -0.045
                    case .rightSplit:
                        state.cameraPose.panX = 0.045
                    case .topCenter, .bottomCenter:
                        state.cameraPose.panX = 0.0
                    }
                    state.selectedPreset = nil
                } label: {
                    Label("Ajustar encuadre al texto", systemImage: "rectangle.split.2x1")
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.small)
            }
        }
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

    // MARK: - Lighting & Background

    private var sceneSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Lienzo, Estudio y Fondo", systemImage: "sun.max")

            Picker("Lienzo", selection: $state.exportPreset) {
                ForEach(ExportResolutionPreset.allCases) { preset in
                    Text("\(preset.title) (\(preset.width)×\(preset.height))").tag(preset)
                }
            }

            Picker("Fondo", selection: $state.viewportBackground) {
                ForEach(ViewportBackgroundStyle.allCases) { bg in
                    Text(bg.title).tag(bg)
                }
            }

            Picker("Iluminación", selection: Binding(
                get: { state.lightingPreset },
                set: { state.updateLighting(preset: $0) }
            )) {
                ForEach(StudioLightingPreset.allCases) { preset in
                    Text(preset.title).tag(preset)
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
                .font(.subheadline)
        }
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.headline)
            .foregroundStyle(.primary)
    }

    private func sliderRow(
        label: String,
        value: Binding<Float>,
        range: ClosedRange<Float>,
        format: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(String(format: format, value.wrappedValue))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range)
                .controlSize(.small)
        }
    }
}
