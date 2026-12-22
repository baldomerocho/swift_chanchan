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
            sectionHeader("Pantalla (Captura)", systemImage: "photo")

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
                    Text(state.screenImageName)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    HStack(spacing: 6) {
                        Button("Elegir…", action: onImportScreen)
                            .controlSize(.small)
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
        }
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
