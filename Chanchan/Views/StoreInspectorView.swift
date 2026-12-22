import AppKit
import SwiftUI

struct StoreInspectorView: View {
    @Bindable var project: StoreProjectState
    let onImportScreen: () -> Void

    @State private var pending3DStyle: StoreDeviceFrameStyle?
    @State private var showApply3DToAllAlert = false

    private var slide: StoreSlide {
        project.selectedSlide
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                themeSection
                Divider()
                layoutSection
                Divider()
                textSection
                Divider()
                backgroundSection
                Divider()
                deviceSection
            }
            .padding(16)
        }
        .frame(width: 330)
        .background(Color(nsColor: .windowBackgroundColor))
        .alert(
            "¿Activar renderizado 3D en este slide?",
            isPresented: Binding(
                get: { pending3DStyle != nil },
                set: { if !$0 { pending3DStyle = nil } }
            ),
            presenting: pending3DStyle
        ) { targetStyle in
            Button("Usar \(targetStyle.title)") {
                project.updateSelectedSlide(mark3DDirty: true) { $0.frameStyle = targetStyle }
                pending3DStyle = nil
            }
            Button("Mantener Marco 2D", role: .cancel) {
                pending3DStyle = nil
            }
        } message: { targetStyle in
            Text("El modo \(targetStyle.title) renderiza el móvil en 3D con Metal/RealityKit. Es más pesado que el Marco 2D al editar y al exportar en lote.")
        }
        .alert("¿Aplicar modo 3D a todos los slides?", isPresented: $showApply3DToAllAlert) {
            Button("Aplicar a los \(project.slides.count) slides") {
                project.applyDeviceToAllSlides()
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Este slide usa \(slide.frameStyle.title). Activar 3D en los \(project.slides.count) slides aumentará el tiempo de renderizado.")
        }
    }

    // MARK: - Editorial Design Themes (AppMockUp Studio Inspired)

    private var themeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Tema Editorial", systemImage: "swatchpalette")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(StoreDesignTheme.allCases) { theme in
                    let isSelected = project.activeTheme == theme
                    Button {
                        project.applyTheme(theme)
                    } label: {
                        HStack(spacing: 8) {
                            HStack(spacing: 0) {
                                theme.previewColors[0]
                                theme.previewColors[1]
                            }
                            .frame(width: 22, height: 22)
                            .clipShape(Circle())
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 1))

                            Text(theme.title)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 7)
                        .background(
                            isSelected ? Color.accentColor.opacity(0.16) : Color.secondary.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Layout Template

    private var layoutSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Distribución del Slide", systemImage: "rectangle.3.group")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(SlideLayoutTemplate.allCases) { template in
                    let isSelected = slide.layout == template
                    Button {
                        project.updateSelectedSlide { s in
                            s.layout = template
                            if template == .splitHorizontal {
                                s.textAlignment = .leading
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: template.symbolName)
                                .font(.caption)
                            Text(template.title)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 6)
                        .background(
                            isSelected ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Typography

    private var textSection: some View {
        let activeLang = project.activeLanguage
        let copy = slide.copy(for: activeLang.code)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionHeader("Tipografía y Copy", systemImage: "textformat")
                Spacer()
                Text(activeLang.badgeLabel)
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.20), in: Capsule())
            }

            Picker("Fuente", selection: Binding(
                get: { slide.fontFamily },
                set: { val in project.updateSelectedSlide { $0.fontFamily = val } }
            )) {
                ForEach(StoreFontFamily.allCases) { family in
                    Text(family.title).tag(family)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Título principal (\(activeLang.name))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("*palabra* = acento")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                TextEditor(text: Binding(
                    get: { copy.headline },
                    set: { val in project.updateSelectedCopy { $0.headline = val } }
                ))
                .font(.body)
                .frame(height: 58)
                .padding(4)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.secondary.opacity(0.25), lineWidth: 1)
                )
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Subtítulo (\(activeLang.name))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("Descripción breve…", text: Binding(
                    get: { copy.subtitle },
                    set: { val in project.updateSelectedCopy { $0.subtitle = val } }
                ))
                .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Antetítulo (opcional)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("Dejar vacío para estilo limpio", text: Binding(
                    get: { copy.eyebrow },
                    set: { val in project.updateSelectedCopy { $0.eyebrow = val } }
                ))
                .textFieldStyle(.roundedBorder)
            }

            Picker("Alineación", selection: Binding(
                get: { slide.textAlignment },
                set: { val in project.updateSelectedSlide { $0.textAlignment = val } }
            )) {
                ForEach(SlideTextAlignment.allCases) { align in
                    Text(align.title).tag(align)
                }
            }
            .pickerStyle(.segmented)

            sliderRow(
                label: "Tamaño de texto",
                value: Binding(
                    get: { slide.headlineScale * 100 },
                    set: { val in project.updateSelectedSlide { $0.headlineScale = val / 100 } }
                ),
                range: 70...135,
                format: "%.0f%%"
            )
        }
    }

    // MARK: - Background & Graphic Motif

    private var backgroundSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionHeader("Fondo y Motivo", systemImage: "paintpalette")
                Spacer()
                Button("Aplicar a todos") {
                    project.applyStyleToAllSlides()
                }
                .font(.caption)
                .buttonStyle(.link)
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(StoreColorPalette.presets) { palette in
                    Button {
                        project.updateSelectedSlide { s in
                            s.useGradient = palette.useGradient
                            s.backgroundColor1 = palette.color1
                            s.backgroundColor2 = palette.color2
                            s.textColor = palette.textColor
                            s.accentColor = palette.accentColor
                        }
                    } label: {
                        VStack(spacing: 3) {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(palette.color1.swiftUIColor)
                                .frame(height: 24)
                                .overlay(
                                    Circle()
                                        .fill(palette.accentColor.swiftUIColor)
                                        .frame(width: 9, height: 9)
                                        .padding(4),
                                    alignment: .bottomTrailing
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                                )
                            Text(palette.name)
                                .font(.caption2)
                                .lineLimit(1)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            Picker("Motivo gráfico", selection: Binding(
                get: { slide.backdropMotif },
                set: { val in project.updateSelectedSlide { $0.backdropMotif = val } }
            )) {
                ForEach(StoreBackdropMotif.allCases) { motif in
                    Text(motif.title).tag(motif)
                }
            }

            Toggle("Usar gradiente", isOn: Binding(
                get: { slide.useGradient },
                set: { val in project.updateSelectedSlide { $0.useGradient = val } }
            ))
            .font(.subheadline)

            HStack(spacing: 12) {
                colorPickerChip("Fondo", color: Binding(
                    get: { slide.backgroundColor1 },
                    set: { val in project.updateSelectedSlide { $0.backgroundColor1 = val } }
                ))

                if slide.useGradient {
                    colorPickerChip("Fondo 2", color: Binding(
                        get: { slide.backgroundColor2 },
                        set: { val in project.updateSelectedSlide { $0.backgroundColor2 = val } }
                    ))
                }
            }

            HStack(spacing: 12) {
                colorPickerChip("Texto", color: Binding(
                    get: { slide.textColor },
                    set: { val in project.updateSelectedSlide { $0.textColor = val } }
                ))

                colorPickerChip("Acento", color: Binding(
                    get: { slide.accentColor },
                    set: { val in project.updateSelectedSlide { $0.accentColor = val } }
                ))
            }
        }
    }

    // MARK: - Device Frame & Capture

    private var deviceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionHeader("Dispositivo", systemImage: "iphone")
                Spacer()
                Button("Aplicar a todos") {
                    if slide.frameStyle != .flat2D && project.slides.contains(where: { $0.frameStyle == .flat2D }) {
                        showApply3DToAllAlert = true
                    } else {
                        project.applyDeviceToAllSlides()
                    }
                }
                .font(.caption)
                .buttonStyle(.link)
            }

            Picker("Estilo", selection: Binding(
                get: { slide.frameStyle },
                set: { newStyle in
                    if newStyle != .flat2D && slide.frameStyle == .flat2D {
                        pending3DStyle = newStyle
                    } else {
                        project.updateSelectedSlide(mark3DDirty: newStyle != .flat2D) { $0.frameStyle = newStyle }
                    }
                }
            )) {
                ForEach(StoreDeviceFrameStyle.allCases) { style in
                    Text(style.title).tag(style)
                }
            }
            .pickerStyle(.segmented)

            Picker("Modelo", selection: Binding(
                get: { slide.deviceSpec },
                set: { newSpec in
                    project.updateSelectedSlide(mark3DDirty: true) { s in
                        s.deviceSpec = newSpec
                        if let first = newSpec.finishes.first {
                            s.finish = first
                        }
                        if s.screenImageName.hasPrefix("Pantalla de ejemplo") {
                            s.screenImage = ScreenTextureProvider.makeSampleScreenImage(for: newSpec)
                        }
                    }
                }
            )) {
                ForEach(DeviceSpec.catalog) { spec in
                    Text("\(spec.name) (\(spec.platform.rawValue))").tag(spec)
                }
            }

            if slide.frameStyle == .clay3D {
                colorPickerChip("Color Clay Mate", color: Binding(
                    get: { slide.clayColor },
                    set: { val in project.updateSelectedSlide(mark3DDirty: true) { $0.clayColor = val } }
                ))
            } else {
                HStack(spacing: 10) {
                    ForEach(slide.deviceSpec.finishes) { finish in
                        let isSelected = slide.finish.id == finish.id
                        Button {
                            project.updateSelectedSlide(mark3DDirty: true) { $0.finish = finish }
                        } label: {
                            Circle()
                                .fill(finish.swatchColor)
                                .frame(width: 24, height: 24)
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            isSelected ? Color.accentColor : Color.white.opacity(0.25),
                                            lineWidth: isSelected ? 2.5 : 1
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .help(finish.name)
                    }
                    Spacer()
                }
            }

            HStack(spacing: 10) {
                let activeCode = project.activeLanguageCode
                if let cgImage = slide.resolvedScreenImage(for: activeCode) {
                    Image(decorative: cgImage, scale: 1.0)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 36, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 5) {
                    Text(slide.resolvedScreenImageName(for: activeCode))
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    HStack(spacing: 6) {
                        Button("Elegir…", action: onImportScreen)
                            .controlSize(.small)
                        if slide.hasLocalizedScreenOverride(for: activeCode) && activeCode != project.defaultLanguageCode {
                            Button("Usar base") {
                                project.clearLocalizedScreenOverrideForSelectedSlide()
                            }
                            .controlSize(.small)
                        } else {
                            Button("Ejemplo") {
                                project.updateSelectedSlide(mark3DDirty: true) { s in
                                    s.screenImage = ScreenTextureProvider.makeSampleScreenImage(for: s.deviceSpec)
                                    s.screenImageName = "Pantalla de ejemplo"
                                }
                            }
                            .controlSize(.small)
                        }
                    }
                }
            }

            sliderRow(
                label: "Escala del móvil",
                value: Binding(
                    get: { slide.deviceScale * 100 },
                    set: { val in project.updateSelectedSlide { $0.deviceScale = val / 100 } }
                ),
                range: 60...150,
                format: "%.0f%%"
            )

            sliderRow(
                label: "Posición X",
                value: Binding(
                    get: { slide.deviceOffsetX * 100 },
                    set: { val in project.updateSelectedSlide { $0.deviceOffsetX = val / 100 } }
                ),
                range: -45...45,
                format: "%.0f%%"
            )

            sliderRow(
                label: "Posición Y",
                value: Binding(
                    get: { slide.deviceOffsetY * 100 },
                    set: { val in project.updateSelectedSlide { $0.deviceOffsetY = val / 100 } }
                ),
                range: -35...35,
                format: "%.0f%%"
            )

            if slide.frameStyle != .flat2D {
                sliderRow(
                    label: "Rotación 3D (Yaw)",
                    value: Binding(
                        get: { Double(slide.cameraPose.yaw) },
                        set: { val in project.updateSelectedSlide(mark3DDirty: true) { $0.cameraPose.yaw = Float(val) } }
                    ),
                    range: -55...55,
                    format: "%.0f°"
                )

                sliderRow(
                    label: "Elevación 3D (Pitch)",
                    value: Binding(
                        get: { Double(slide.cameraPose.pitch) },
                        set: { val in project.updateSelectedSlide(mark3DDirty: true) { $0.cameraPose.pitch = Float(val) } }
                    ),
                    range: -30...30,
                    format: "%.0f°"
                )
            }

            sliderRow(
                label: "Inclinación (Roll)",
                value: Binding(
                    get: { Double(slide.cameraPose.roll) },
                    set: { val in project.updateSelectedSlide(mark3DDirty: slide.frameStyle != .flat2D) { $0.cameraPose.roll = Float(val) } }
                ),
                range: -25...25,
                format: "%.0f°"
            )

            sliderRow(
                label: "Brillo sutil de cristal",
                value: Binding(
                    get: { Double(slide.glassReflectionStrength * 100) },
                    set: { val in
                        project.updateSelectedSlide(mark3DDirty: slide.frameStyle != .flat2D) { s in
                            s.glassReflection = val > 1
                            s.glassReflectionStrength = Float(val / 100)
                        }
                    }
                ),
                range: 0...100,
                format: "%.0f%%"
            )
        }
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.headline)
            .foregroundStyle(.primary)
    }

    private func colorPickerChip(_ title: String, color: Binding<RGBAColor>) -> some View {
        ColorPicker(title, selection: Binding(
            get: { color.wrappedValue.swiftUIColor },
            set: { newColor in
                if let ns = NSColor(newColor).usingColorSpace(.sRGB) {
                    color.wrappedValue = RGBAColor(
                        r: Double(ns.redComponent),
                        g: Double(ns.greenComponent),
                        b: Double(ns.blueComponent),
                        a: Double(ns.alphaComponent)
                    )
                }
            }
        ), supportsOpacity: false)
        .font(.caption)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sliderRow(
        label: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        format: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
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
