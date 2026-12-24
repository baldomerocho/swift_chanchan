import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct CaptureCollectorView: View {
    @Bindable var collector: CaptureCollectorState
    @Bindable var storeProject: StoreProjectState
    @Bindable var templateLibrary: TemplateLibrary
    let onSlidesGenerated: () -> Void

    private enum EditorField: Hashable {
        case headline
        case subtitle
        case eyebrow
        case quickNote
    }

    @FocusState private var focusedField: EditorField?
    @State private var isDropTargeted = false

    // Capture flash + pulse animation states
    @State private var shutterFlashOpacity: Double = 0.0
    @State private var monitorSnapScale: CGFloat = 1.0
    @State private var showCapturedToast: Bool = false

    private var selectedTemplate: StoreTemplate {
        templateLibrary.allTemplates.first(where: { $0.id == collector.selectedTemplateID })
            ?? templateLibrary.allTemplates.first
            ?? .editorialSwissLaunch
    }

    var body: some View {
        VStack(spacing: 0) {
            topDeviceBar
            Divider()
            mainLeftToRightWorkspace
            Divider()
            step3TemplateFooter
        }
        .background(Color(nsColor: NSColor(srgbRed: 0.085, green: 0.09, blue: 0.105, alpha: 1.0)))
        .task {
            await collector.refreshConnectedDevices()
            await syncLivePreviewStream()
        }
        .onDisappear {
            collector.livePreview.stop()
        }
        .onChange(of: collector.selectedDeviceID) { _, _ in
            Task { await syncLivePreviewStream() }
        }
        .onChange(of: collector.isLivePreviewEnabled) { _, _ in
            Task { await syncLivePreviewStream() }
        }
        .onChange(of: collector.lastCaptureTriggerCount) { _, _ in
            triggerShutterAnimation()
        }
        .onChange(of: collector.selectedItemID) { _, newID in
            guard newID != nil, let idx = collector.selectedIndex else { return }
            let mode = collector.items[idx].entryMode
            DispatchQueue.main.async {
                focusedField = (mode == .structuredCopy) ? .headline : .quickNote
            }
        }
    }

    // MARK: - Top Device Bar

    private var topDeviceBar: some View {
        HStack(spacing: 12) {
            if collector.connectedDevices.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "iphone.slash")
                        .foregroundStyle(.secondary)
                    Text("Conecta un iPhone USB, Android ADB o abre un Simulador iOS")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
            } else {
                Picker("Dispositivo", selection: Binding(
                    get: { collector.selectedDeviceID ?? collector.connectedDevices.first?.id ?? "" },
                    set: { collector.selectedDeviceID = $0 }
                )) {
                    ForEach(collector.connectedDevices) { dev in
                        Label("\(dev.name) — \(dev.subtitle)", systemImage: dev.platform.symbolName)
                            .tag(dev.id)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 340)
            }

            Button {
                Task {
                    await collector.refreshConnectedDevices()
                    await syncLivePreviewStream()
                }
            } label: {
                if collector.isScanningDevices {
                    ProgressView().controlSize(.small)
                } else {
                    Label("Detectar", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.medium))
                }
            }
            .controlSize(.small)
            .help("Buscar iPhones USB, Simuladores iOS y dispositivos Android ADB")

            Divider().frame(height: 18)

            Toggle("Vista en vivo", isOn: $collector.isLivePreviewEnabled)
                .toggleStyle(.switch)
                .controlSize(.small)
                .font(.caption)

            Button {
                collector.isShutterSoundEnabled.toggle()
            } label: {
                Image(systemName: collector.isShutterSoundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.caption)
            }
            .controlSize(.small)
            .help(collector.isShutterSoundEnabled ? "Sonido de captura activado" : "Sonido de captura silenciado")

            Spacer()

            if let err = collector.errorMessage ?? collector.livePreview.previewError {
                Label(err, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .lineLimit(1)
            } else if let status = collector.statusMessage {
                Label(status, systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Button {
                openMultiFilePicker()
            } label: {
                Label("Importar imágenes…", systemImage: "photo.on.rectangle.angled")
                    .font(.caption.weight(.medium))
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.75))
    }

    // MARK: - Main Left-to-Right Flow: [1. Monitor en Vivo + Disparador] -> [2. Cola Ordenada + Redacción]

    private var mainLeftToRightWorkspace: some View {
        ZStack {
            HStack(spacing: 0) {
                step1LiveMonitorPane
                Divider()
                step2CollectedAndEditorPane
            }

            if isDropTargeted {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 3, dash: [10, 6]))
                    .background(Color.accentColor.opacity(0.08).clipShape(RoundedRectangle(cornerRadius: 14)))
                    .padding(14)
                    .overlay(
                        VStack(spacing: 8) {
                            Image(systemName: "photo.stack.fill")
                                .font(.system(size: 36))
                                .foregroundStyle(Color.accentColor)
                            Text("Suelta una o varias capturas (PNG/JPG/HEIC) para añadirlas")
                                .font(.headline)
                        }
                        .padding(18)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    )
                    .allowsHitTesting(false)
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleFileDrop(providers: providers)
        }
    }

    // MARK: - Paso 1 (Izquierda): Vista en Vivo + Botón Disparador con Flash y Sonido

    private var step1LiveMonitorPane: some View {
        VStack(spacing: 14) {
            HStack {
                stepBadge("1", title: "Vista en vivo")
                Spacer()
                if collector.livePreview.isStreaming && collector.selectedDevice != nil {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 7, height: 7)
                        Text("EN VIVO")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.green)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.green.opacity(0.14), in: Capsule())
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)

            // Live device screen frame
            ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(Color(nsColor: NSColor(srgbRed: 0.05, green: 0.055, blue: 0.068, alpha: 1)))
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.16), lineWidth: 2)
                    )

                Group {
                    if let liveFrame = collector.livePreview.latestFrame,
                       collector.selectedDevice != nil,
                       collector.isLivePreviewEnabled {
                        Image(decorative: liveFrame, scale: 1.0)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .padding(7)
                    } else if collector.selectedDevice != nil && collector.isLivePreviewEnabled {
                        VStack(spacing: 10) {
                            ProgressView()
                            Text("Conectando pantalla…")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("Mantén el teléfono desbloqueado")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        .padding(20)
                    } else if let dev = collector.selectedDevice {
                        VStack(spacing: 10) {
                            Image(systemName: dev.platform.symbolName)
                                .font(.system(size: 36))
                                .foregroundStyle(.secondary)
                            Text("Vista en vivo en pausa")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            Text("Aún puedes capturar directamente")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        .padding(20)
                    } else {
                        VStack(spacing: 10) {
                            Image(systemName: "iphone.gen3.radiowaves.left.and.right")
                                .font(.system(size: 36))
                                .foregroundStyle(.secondary)
                            Text("Sin dispositivo conectado")
                                .font(.subheadline.weight(.semibold))
                            Text("Conecta tu iPhone por USB, Android por ADB o abre un Simulador, o arrastra tus capturas aquí.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 16)
                        }
                    }
                }

                // Studio Camera Flash Overlay on Capture
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.white)
                    .opacity(shutterFlashOpacity)
                    .allowsHitTesting(false)

                // Animated capture confirmation pill
                if showCapturedToast {
                    Label("¡Captura #\(collector.items.count) guardada!", systemImage: "checkmark.circle.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.green.opacity(0.92), in: Capsule())
                        .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                        .transition(.scale(scale: 0.75).combined(with: .opacity))
                        .allowsHitTesting(false)
                }
            }
            .aspectRatio(9.0 / 19.5, contentMode: .fit)
            .frame(maxHeight: .infinity)
            .scaleEffect(monitorSnapScale)
            .shadow(color: .black.opacity(0.45), radius: 22, y: 10)
            .padding(.horizontal, 24)

            // Big intuitive Shutter Button right below the live monitor
            VStack(spacing: 6) {
                Button {
                    Task { await collector.captureFromSelectedDevice() }
                } label: {
                    HStack(spacing: 10) {
                        if collector.isCapturing {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            ZStack {
                                Circle()
                                    .strokeBorder(Color.white.opacity(0.9), lineWidth: 2)
                                    .frame(width: 22, height: 22)
                                Circle()
                                    .fill(Color.white)
                                    .frame(width: 14, height: 14)
                            }
                        }
                        Text("Capturar pantalla")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(collector.selectedDevice == nil || collector.isCapturing)

                Text(collector.selectedDevice.map { "\($0.name) · Atajo ⌘⇧C" } ?? "Atajo ⌘⇧C · O arrastra PNG/JPG")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .frame(width: 340)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.45))
    }

    // MARK: - Paso 2 (Derecha): Secuencia Ordenada (Arriba) + Redacción con Tabs (Abajo)

    private var step2CollectedAndEditorPane: some View {
        VStack(spacing: 0) {
            // Top header + horizontal ordered strip of captured screens
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    stepBadge("2", title: "Orden de capturas (\(collector.items.count))")
                    Text("— Selecciona una captura para redactar su título y descripción")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if !collector.items.isEmpty {
                        Button("Limpiar todo") {
                            withAnimation { collector.clearAll() }
                        }
                        .font(.caption)
                        .buttonStyle(.link)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)

                if collector.items.isEmpty {
                    HStack(spacing: 14) {
                        Image(systemName: "arrow.left.circle.fill")
                            .font(.title2)
                            .foregroundStyle(Color.accentColor)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Aún no hay capturas en tu secuencia")
                                .font(.subheadline.weight(.semibold))
                            Text("Mira tu pantalla en el monitor de la izquierda y pulsa «Capturar pantalla» (⌘⇧C), o arrastra imágenes PNG/JPG aquí.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(16)
                    .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
                    .padding(.horizontal, 18)
                    .padding(.bottom, 12)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView(.horizontal, showsIndicators: true) {
                            HStack(spacing: 12) {
                                ForEach(Array(collector.items.enumerated()), id: \.element.id) { index, item in
                                    capturedSequenceCard(index: index, item: item)
                                        .id(item.id)
                                        .transition(.asymmetric(
                                            insertion: .scale(scale: 0.72).combined(with: .opacity),
                                            removal: .scale(scale: 0.8).combined(with: .opacity)
                                        ))
                                }
                            }
                            .animation(.spring(response: 0.34, dampingFraction: 0.76), value: collector.items.map(\.id))
                            .padding(.horizontal, 18)
                            .padding(.bottom, 12)
                        }
                        .onChange(of: collector.items.count) { _, _ in
                            if let lastID = collector.items.last?.id {
                                withAnimation(.easeOut(duration: 0.25)) {
                                    proxy.scrollTo(lastID, anchor: .trailing)
                                }
                            }
                        }
                    }
                }
            }
            .background(Color(nsColor: .windowBackgroundColor).opacity(0.32))

            Divider()

            // Selected capture annotation editor
            if let idx = collector.selectedIndex {
                selectedItemAnnotationEditor(index: idx, item: collector.items[idx])
            } else {
                Spacer()
                VStack(spacing: 10) {
                    Image(systemName: "text.badge.plus")
                        .font(.system(size: 38, weight: .light))
                        .foregroundStyle(.secondary)
                    Text("Redacta el texto de cada captura aquí")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    Text("En cuanto tomes tu primera captura a la izquierda, el cursor saltará automáticamente al campo de título para escribir con Tab.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 420)
                }
                Spacer()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func capturedSequenceCard(index: Int, item: CollectedCaptureItem) -> some View {
        let isSelected = collector.selectedItemID == item.id

        return VStack(spacing: 6) {
            ZStack(alignment: .topLeading) {
                Image(decorative: item.image, scale: 1.0)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 78, height: 136)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(
                                isSelected ? Color.accentColor : Color.white.opacity(0.18),
                                lineWidth: isSelected ? 2.5 : 1
                            )
                    )
                    .shadow(color: isSelected ? Color.accentColor.opacity(0.35) : .black.opacity(0.3), radius: 8, y: 3)

                // Order badge
                Text("\(index + 1)")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(isSelected ? Color.accentColor : Color.black.opacity(0.75), in: Capsule())
                    .padding(5)
            }
            .onTapGesture {
                collector.selectedItemID = item.id
            }

            Text(item.summaryTitle)
                .font(.caption2.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .lineLimit(1)
                .frame(width: 82)

            // Reorder left / right & delete controls
            HStack(spacing: 4) {
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                        collector.moveItem(id: item.id, offset: -1)
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.caption2)
                }
                .buttonStyle(.borderless)
                .focusEffectDisabled()
                .disabled(index == 0)
                .help("Mover a la izquierda")

                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                        collector.moveItem(id: item.id, offset: 1)
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                }
                .buttonStyle(.borderless)
                .focusEffectDisabled()
                .disabled(index >= collector.items.count - 1)
                .help("Mover a la derecha")

                Spacer(minLength: 2)

                Button {
                    withAnimation(.easeOut(duration: 0.2)) {
                        collector.deleteItem(id: item.id)
                    }
                } label: {
                    Image(systemName: "trash")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .focusEffectDisabled()
                .help("Eliminar captura")
            }
            .frame(width: 78)
        }
        .padding(7)
        .background(
            isSelected ? Color.accentColor.opacity(0.10) : Color.white.opacity(0.03),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
    }

    private func selectedItemAnnotationEditor(index: Int, item: CollectedCaptureItem) -> some View {
        ScrollView {
            HStack(alignment: .top, spacing: 22) {
                // Reference miniature of the capture being edited
                VStack(spacing: 8) {
                    Image(decorative: item.image, scale: 1.0)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: 165, maxHeight: 330)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.35), radius: 12, y: 6)

                    Text(item.sourceName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: 165)
                }

                // Tab-navigable copy & note editor
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Slide #\(index + 1) — Redacción")
                                .font(.headline)
                            Text("Navega con Tab entre Título, Descripción y Antetítulo.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        HStack(spacing: 6) {
                            Button {
                                collector.selectPreviousItem()
                            } label: {
                                Image(systemName: "chevron.left")
                            }
                            .disabled(index == 0)

                            Button {
                                collector.selectNextItem()
                            } label: {
                                Image(systemName: "chevron.right")
                            }
                            .disabled(index >= collector.items.count - 1)
                        }
                    }

                    Picker("Modo", selection: Binding(
                        get: { item.entryMode },
                        set: { newMode in
                            collector.defaultEntryMode = newMode
                            collector.updateSelectedItem { $0.entryMode = newMode }
                            focusedField = (newMode == .structuredCopy) ? .headline : .quickNote
                        }
                    )) {
                        ForEach(CollectorEntryMode.allCases) { mode in
                            Label(mode.title, systemImage: mode.symbolName).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    if item.entryMode == .structuredCopy {
                        VStack(alignment: .leading, spacing: 11) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("Título")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Text("*palabra* = color acento")
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                                TextField(
                                    "Ej. Controla tus gastos en *segundos*",
                                    text: Binding(
                                        get: { item.headline },
                                        set: { val in collector.updateSelectedItem { $0.headline = val } }
                                    ),
                                    axis: .vertical
                                )
                                .lineLimit(2...4)
                                .textFieldStyle(.roundedBorder)
                                .focused($focusedField, equals: .headline)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Descripción / Subtítulo")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                TextField(
                                    "Ej. Gráficas claras y alertas automáticas para tu día a día.",
                                    text: Binding(
                                        get: { item.subtitle },
                                        set: { val in collector.updateSelectedItem { $0.subtitle = val } }
                                    ),
                                    axis: .vertical
                                )
                                .lineLimit(2...4)
                                .textFieldStyle(.roundedBorder)
                                .focused($focusedField, equals: .subtitle)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Antetítulo (opcional)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                TextField(
                                    "Dejar vacío para estilo editorial limpio",
                                    text: Binding(
                                        get: { item.eyebrow },
                                        set: { val in collector.updateSelectedItem { $0.eyebrow = val } }
                                    )
                                )
                                .textFieldStyle(.roundedBorder)
                                .focused($focusedField, equals: .eyebrow)
                            }
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Nota rápida")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            TextField(
                                "1ª línea = título del slide\nLíneas siguientes = descripción al aplicar la plantilla",
                                text: Binding(
                                    get: { item.note },
                                    set: { val in collector.updateSelectedItem { $0.note = val } }
                                ),
                                axis: .vertical
                            )
                            .lineLimit(5...10)
                            .textFieldStyle(.roundedBorder)
                            .focused($focusedField, equals: .quickNote)
                        }
                    }

                    HStack {
                        Text("Marco del slide:")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Picker("Dispositivo", selection: Binding(
                            get: { item.suggestedDevice },
                            set: { dev in collector.updateSelectedItem { $0.suggestedDevice = dev } }
                        )) {
                            ForEach(DeviceSpec.catalog) { spec in
                                Text("\(spec.name) (\(spec.platform.rawValue))").tag(spec)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 210)

                        Spacer()

                        if index + 1 < collector.items.count {
                            Button {
                                collector.selectNextItem()
                            } label: {
                                Label("Siguiente slide", systemImage: "arrow.right")
                            }
                        }
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity)
                .background(Color(nsColor: .windowBackgroundColor).opacity(0.6), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
                )
            }
            .padding(20)
        }
    }

    // MARK: - Paso 3 (Abajo): Plantilla al Final

    private var step3TemplateFooter: some View {
        HStack(spacing: 14) {
            stepBadge("3", title: "Plantilla al final")

            Picker("Plantilla", selection: $collector.selectedTemplateID) {
                ForEach(templateLibrary.allTemplates) { template in
                    Text("\(template.name) (\(template.category))").tag(template.id)
                }
            }
            .labelsHidden()
            .frame(maxWidth: 300)

            Picker("Destino", selection: $collector.replaceExistingSlides) {
                Text("Reemplazar slides").tag(true)
                Text("Añadir al final").tag(false)
            }
            .pickerStyle(.segmented)
            .frame(width: 245)

            Spacer()

            Button {
                collector.generateSlides(into: storeProject, using: selectedTemplate)
                onSlidesGenerated()
            } label: {
                Label(
                    "Generar \(collector.items.count) slide\(collector.items.count == 1 ? "" : "s") en Tiendas",
                    systemImage: "sparkles.rectangle.stack"
                )
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(collector.items.isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.85))
    }

    // MARK: - Live Stream & Shutter Feedback Helpers

    private func syncLivePreviewStream() async {
        guard collector.isLivePreviewEnabled, let device = collector.selectedDevice else {
            collector.livePreview.stop()
            return
        }
        await collector.livePreview.start(device: device)
    }

    private func triggerShutterAnimation() {
        // Instant bright camera flash + slight scale recoil + confirmation pill
        shutterFlashOpacity = 0.88
        withAnimation(.easeOut(duration: 0.08)) {
            monitorSnapScale = 0.94
        }
        withAnimation(.easeOut(duration: 0.34)) {
            shutterFlashOpacity = 0.0
        }
        withAnimation(.spring(response: 0.30, dampingFraction: 0.62).delay(0.08)) {
            monitorSnapScale = 1.0
        }
        withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
            showCapturedToast = true
        }
        Task {
            try? await Task.sleep(for: .milliseconds(1100))
            withAnimation(.easeOut(duration: 0.25)) {
                showCapturedToast = false
            }
        }
    }

    private func stepBadge(_ number: String, title: String) -> some View {
        HStack(spacing: 6) {
            Text(number)
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 18, height: 18)
                .background(Color.accentColor, in: Circle())
            Text(title)
                .font(.caption.weight(.semibold))
        }
    }

    private func openMultiFilePicker() {
        let panel = NSOpenPanel()
        panel.title = "Seleccionar capturas de pantalla"
        panel.allowedContentTypes = [.png, .jpeg, .heic, .webP, .tiff]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false

        if panel.runModal() == .OK {
            var added = 0
            for url in panel.urls {
                if let img = try? ScreenTextureProvider.loadCGImage(from: url) {
                    collector.appendCapturedImage(img, sourceName: url.lastPathComponent)
                    added += 1
                }
            }
            if added > 0 {
                if collector.isShutterSoundEnabled {
                    ShutterSoundPlayer.play()
                }
                collector.statusMessage = "\(added) captura(s) añadida(s) a la cola"
            }
        }
    }

    private func handleFileDrop(providers: [NSItemProvider]) -> Bool {
        var accepted = false
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            accepted = true
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                guard let data = item as? Data,
                      let url = URL(dataRepresentation: data, relativeTo: nil)
                else { return }
                Task { @MainActor in
                    if let cgImage = try? ScreenTextureProvider.loadCGImage(from: url) {
                        collector.appendCapturedImage(cgImage, sourceName: url.lastPathComponent)
                        if collector.isShutterSoundEnabled {
                            ShutterSoundPlayer.play()
                        }
                    }
                }
            }
        }
        return accepted
    }
}
