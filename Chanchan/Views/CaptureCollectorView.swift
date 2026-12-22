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

    private var selectedTemplate: StoreTemplate {
        templateLibrary.allTemplates.first(where: { $0.id == collector.selectedTemplateID })
            ?? templateLibrary.allTemplates.first
            ?? .editorialSwissLaunch
    }

    var body: some View {
        VStack(spacing: 0) {
            step1CaptureBar
            Divider()
            step2CollectionWorkspace
            Divider()
            step3TemplateFooter
        }
        .background(Color(nsColor: NSColor(srgbRed: 0.085, green: 0.09, blue: 0.105, alpha: 1.0)))
        .task {
            await collector.refreshConnectedDevices()
        }
        .onChange(of: collector.selectedItemID) { _, newID in
            guard newID != nil, let idx = collector.selectedIndex else { return }
            let mode = collector.items[idx].entryMode
            DispatchQueue.main.async {
                focusedField = (mode == .structuredCopy) ? .headline : .quickNote
            }
        }
    }

    // MARK: - Paso 1: Barra de Captura Directa (iOS Simulator + Android ADB + Archivos)

    private var step1CaptureBar: some View {
        HStack(spacing: 12) {
            stepBadge("1", title: "Capturar")

            if collector.connectedDevices.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "iphone.slash")
                        .foregroundStyle(.secondary)
                    Text("Sin simuladores iOS ni dispositivos Android ADB detectados")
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
                .frame(maxWidth: 320)
            }

            Button {
                Task { await collector.refreshConnectedDevices() }
            } label: {
                if collector.isScanningDevices {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "arrow.clockwise")
                }
            }
            .controlSize(.small)
            .help("Buscar simuladores iOS (simctl) y dispositivos Android (adb)")

            Button {
                Task { await collector.captureFromSelectedDevice() }
            } label: {
                if collector.isCapturing {
                    ProgressView().controlSize(.small)
                } else {
                    Label("Capturar pantalla", systemImage: "camera.shutter.button.fill")
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(collector.selectedDevice == nil || collector.isCapturing)
            .help("Tomar captura directa del dispositivo seleccionado (⌘⇧C)")

            Divider()
                .frame(height: 18)

            Button {
                openMultiFilePicker()
            } label: {
                Label("Importar imágenes…", systemImage: "photo.on.rectangle.angled")
                    .font(.caption.weight(.medium))
            }
            .controlSize(.small)

            Spacer()

            if let err = collector.errorMessage {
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
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.75))
    }

    // MARK: - Paso 2: Cola Ordenada + Redacción Rápida con Tabs

    private var step2CollectionWorkspace: some View {
        ZStack {
            HStack(spacing: 0) {
                orderedQueueSidebar
                Divider()
                itemAnnotationWorkspace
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
                            Text("Suelta una o varias capturas (PNG/JPG/HEIC) para añadirlas a la cola")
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

    private var orderedQueueSidebar: some View {
        VStack(spacing: 0) {
            HStack {
                stepBadge("2", title: "Orden (\(collector.items.count))")
                Spacer()
                if !collector.items.isEmpty {
                    Button("Limpiar") {
                        collector.clearAll()
                    }
                    .font(.caption)
                    .buttonStyle(.link)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()

            if collector.items.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 32))
                        .foregroundStyle(.secondary)
                    Text("Cola vacía")
                        .font(.subheadline.weight(.semibold))
                    Text("Captura desde iOS Simulator / Android ADB o arrastra capturas PNG aquí.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 18)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                List(selection: $collector.selectedItemID) {
                    ForEach(Array(collector.items.enumerated()), id: \.element.id) { index, item in
                        queueRow(index: index, item: item)
                            .tag(item.id)
                            .listRowInsets(EdgeInsets(top: 5, leading: 8, bottom: 5, trailing: 8))
                    }
                    .onMove { source, destination in
                        collector.moveItems(from: source, to: destination)
                    }
                }
                .listStyle(.sidebar)
            }
        }
        .frame(width: 305)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.55))
    }

    private func queueRow(index: Int, item: CollectedCaptureItem) -> some View {
        HStack(spacing: 10) {
            Text("\(index + 1)")
                .font(.caption.monospacedDigit().weight(.bold))
                .foregroundStyle(.secondary)
                .frame(width: 18)

            Image(decorative: item.image, scale: 1.0)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 34, height: 60)
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(item.summaryTitle)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Image(systemName: item.platform.symbolName)
                        .font(.caption2)
                    Text(item.entryMode == .simpleNote ? "Nota" : "Título/Desc.")
                        .font(.caption2)
                }
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 2)

            VStack(spacing: 2) {
                Button {
                    collector.moveItem(id: item.id, offset: -1)
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.caption2)
                }
                .buttonStyle(.borderless)
                .disabled(index == 0)

                Button {
                    collector.moveItem(id: item.id, offset: 1)
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.caption2)
                }
                .buttonStyle(.borderless)
                .disabled(index >= collector.items.count - 1)
            }

            Button {
                collector.deleteItem(id: item.id)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 3)
    }

    private var itemAnnotationWorkspace: some View {
        Group {
            if let idx = collector.selectedIndex {
                let item = collector.items[idx]
                HStack(spacing: 28) {
                    // Left: Captured screen preview
                    VStack(spacing: 12) {
                        Image(decorative: item.image, scale: 1.0)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.20), lineWidth: 1.5)
                            )
                            .shadow(color: .black.opacity(0.45), radius: 22, y: 10)
                            .frame(maxHeight: 520)

                        HStack(spacing: 10) {
                            Image(systemName: item.platform.symbolName)
                                .foregroundStyle(Color.accentColor)
                            Text(item.sourceName)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(minWidth: 260, maxWidth: 340)

                    // Right: Fast Tab-friendly annotation card
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Captura #\(idx + 1) de \(collector.items.count)")
                                    .font(.title3.weight(.bold))
                                Text("Usa Tab para pasar entre campos sin soltar el teclado.")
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
                                .disabled(idx == 0)
                                .help("Captura anterior")

                                Button {
                                    collector.selectNextItem()
                                } label: {
                                    Image(systemName: "chevron.right")
                                }
                                .disabled(idx >= collector.items.count - 1)
                                .help("Siguiente captura")
                            }
                        }

                        // Tabs: Título y descripción vs Nota rápida
                        Picker("Modo de redacción", selection: Binding(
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
                            VStack(alignment: .leading, spacing: 12) {
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack {
                                        Text("Título del slide")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        Text("*palabra* = color acento · Tab → Descripción")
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
                                    .font(.body)
                                    .focused($focusedField, equals: .headline)
                                }

                                VStack(alignment: .leading, spacing: 5) {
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

                                VStack(alignment: .leading, spacing: 5) {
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
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Nota rápida")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                TextField(
                                    "Escribe qué muestra esta pantalla…\n(La 1ª línea se usará como título y las siguientes como descripción al aplicar la plantilla)",
                                    text: Binding(
                                        get: { item.note },
                                        set: { val in collector.updateSelectedItem { $0.note = val } }
                                    ),
                                    axis: .vertical
                                )
                                .lineLimit(6...12)
                                .textFieldStyle(.roundedBorder)
                                .focused($focusedField, equals: .quickNote)
                            }
                        }

                        Divider()

                        // Device frame target for this capture
                        HStack {
                            Text("Marco sugerido:")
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

                            if idx + 1 < collector.items.count {
                                Button {
                                    collector.selectNextItem()
                                } label: {
                                    Label("Siguiente captura", systemImage: "arrow.right")
                                }
                            } else if collector.selectedDevice != nil {
                                Button {
                                    Task { await collector.captureFromSelectedDevice() }
                                } label: {
                                    Label("Capturar siguiente", systemImage: "camera.shutter.button")
                                }
                            }
                        }

                        Spacer(minLength: 0)
                    }
                    .padding(22)
                    .frame(maxWidth: 520, maxHeight: 500)
                    .background(Color(nsColor: .windowBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
                    )
                }
                .padding(28)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                emptyOnboardingWorkspace
            }
        }
    }

    private var emptyOnboardingWorkspace: some View {
        VStack(spacing: 18) {
            Image(systemName: "camera.metering.matrix")
                .font(.system(size: 46, weight: .light))
                .foregroundStyle(Color.accentColor)

            VStack(spacing: 6) {
                Text("Modo Recolección de Capturas")
                    .font(.title2.weight(.bold))
                Text("1) Captura pantallas directo de iOS Simulator o Android ADB   ·   2) Anota título/descripción y ordena   ·   3) Aplica tu plantilla al final.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 540)
            }

            HStack(spacing: 12) {
                Button {
                    Task { await collector.captureFromSelectedDevice() }
                } label: {
                    Label(
                        collector.selectedDevice.map { "Capturar de \($0.name)" } ?? "Capturar dispositivo",
                        systemImage: "camera.shutter.button.fill"
                    )
                }
                .buttonStyle(.borderedProminent)
                .disabled(collector.selectedDevice == nil)

                Button {
                    openMultiFilePicker()
                } label: {
                    Label("Importar capturas PNG/JPG…", systemImage: "photo.on.rectangle.angled")
                }
            }

            if collector.connectedDevices.isEmpty {
                Text("Tip: abre un Simulador en Xcode o conecta tu Android con Depuración USB y pulsa el botón de recargar arriba.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Paso 3: Aplicar Plantilla al Final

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

    // MARK: - Helpers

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
                    }
                }
            }
        }
        return accepted
    }
}
