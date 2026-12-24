import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct VideoExportSheetView: View {
    @Bindable var state: MockupSceneState
    @Environment(\.dismiss) private var dismiss

    @State private var codec: VideoExportCodec = .h264MP4
    @State private var resolution: VideoExportResolution = .hd1080p
    @State private var exportBackground: ViewportBackgroundStyle
    @State private var isExporting = false
    @State private var renderedFrames = 0
    @State private var totalFramesToRender = 0
    @State private var exportTask: Task<Void, Never>?
    @State private var exportedURL: URL?
    @State private var exportedBytes: Int64 = 0
    @State private var errorMessage: String?

    private let exporter = VideoExporter()

    init(state: MockupSceneState) {
        self.state = state
        let initialBg = state.viewportBackground.isTransparent ? .studioDark : state.viewportBackground
        self._exportBackground = State(initialValue: initialBg)
    }

    private var estimatedTotalFrames: Int {
        state.animation.totalFrames
    }

    private var progressFraction: Double {
        guard totalFramesToRender > 0 else { return 0 }
        return min(1.0, Double(renderedFrames) / Double(totalFramesToRender))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Exportar Video 3D")
                        .font(.title3.weight(.semibold))
                    Text("Renderizado determinista fotograma a fotograma con RealityRenderer + Metal (MSAA 4×)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Cerrar") {
                    exportTask?.cancel()
                    dismiss()
                }
                .disabled(isExporting)
            }
            .padding(18)

            Divider()

            VStack(alignment: .leading, spacing: 16) {
                // Format & Resolution
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Códec y contenedor")
                            .font(.subheadline.weight(.semibold))

                        Picker("Códec", selection: $codec) {
                            ForEach(VideoExportCodec.allCases) { item in
                                Text(item.title).tag(item)
                            }
                        }
                        .labelsHidden()
                        .disabled(isExporting)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Resolución")
                            .font(.subheadline.weight(.semibold))

                        Picker("Resolución", selection: $resolution) {
                            ForEach(VideoExportResolution.allCases) { res in
                                Text(res.title).tag(res)
                            }
                        }
                        .labelsHidden()
                        .disabled(isExporting)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                // FPS & Background
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Velocidad (FPS)")
                            .font(.subheadline.weight(.semibold))

                        Picker("FPS", selection: $state.animation.fps) {
                            Text("30 FPS").tag(30)
                            Text("60 FPS").tag(60)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .disabled(isExporting)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Fondo del video")
                            .font(.subheadline.weight(.semibold))

                        Picker("Fondo", selection: $exportBackground) {
                            ForEach(ViewportBackgroundStyle.allCases) { bg in
                                if bg.isTransparent {
                                    Text(codec.supportsAlpha ? "Transparente (Canal Alfa)" : "Transparente (solo ProRes 4444)")
                                        .tag(bg)
                                } else {
                                    Text(bg.title).tag(bg)
                                }
                            }
                        }
                        .labelsHidden()
                        .disabled(isExporting)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if exportBackground.isTransparent && !codec.supportsAlpha {
                    Label(
                        "MP4 no soporta canal alfa. El fondo se renderizará con Estudio Oscuro, o cambia el códec a MOV ProRes 4444.",
                        systemImage: "info.circle"
                    )
                    .font(.caption)
                    .foregroundStyle(.orange)
                } else if codec.supportsAlpha && exportBackground.isTransparent {
                    Label(
                        "Exportando con transparencia real (ProRes 4444 RGBA) listo para Final Cut, Premiere, Keynote o DaVinci.",
                        systemImage: "checkerboard.rectangle"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                } else if codec == .animatedGIF {
                    Label(
                        "GIF animado optimizado para web, READMEs de GitHub, Notion y redes (máx. 20 FPS en bucle infinito).",
                        systemImage: "sparkles.rectangle.stack"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                // Summary card
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 16) {
                        Label("\(resolution.width) × \(resolution.height) px", systemImage: "aspectratio")
                        Label(String(format: "%.1fs · %d fps (%d fotogramas)", state.animation.duration, state.animation.fps, estimatedTotalFrames), systemImage: "film")
                    }
                    HStack(spacing: 16) {
                        Label("Curva: \(state.animation.easing.title)", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                        if state.animation.pingPong {
                            Label("Ida y vuelta", systemImage: "repeat")
                        }
                        if state.textOverlay.isEnabled {
                            Label("Títulos animados: \(state.textOverlay.animation.title)", systemImage: "textformat.alt")
                        }
                        Label(state.isUsingCustomUSDZ ? "Modelo USDZ" : state.selectedDevice.name, systemImage: "iphone")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                // Progress / Result / Error area
                if isExporting {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Renderizando fotograma \(renderedFrames) de \(totalFramesToRender)…")
                                .font(.caption.weight(.medium).monospacedDigit())
                            Spacer()
                            Text("\(Int(progressFraction * 100))%")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(Color.accentColor)
                        }
                        ProgressView(value: progressFraction)
                            .progressViewStyle(.linear)
                    }
                    .padding(12)
                    .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                } else if let exportedURL {
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.green)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Video exportado: \(exportedURL.lastPathComponent)")
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Text(ByteCountFormatter.string(fromByteCount: exportedBytes, countStyle: .file))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Button("Abrir en Finder") {
                            NSWorkspace.shared.activateFileViewerSelecting([exportedURL])
                        }
                        .controlSize(.small)

                        Button("Ver en QuickTime") {
                            NSWorkspace.shared.open(exportedURL)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    .padding(12)
                    .background(Color.green.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                Spacer(minLength: 4)

                // Footer action buttons
                HStack {
                    if isExporting {
                        Button("Cancelar exportación", role: .destructive) {
                            exportTask?.cancel()
                        }
                    } else {
                        Text("Tip: puedes editar la curva y los keyframes Inicio/Fin en el inspector.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button {
                        chooseDestinationAndExport()
                    } label: {
                        if isExporting {
                            HStack(spacing: 6) {
                                ProgressView()
                                    .controlSize(.small)
                                Text("Exportando…")
                            }
                        } else {
                            Label("Exportar .\(codec.fileExtension.uppercased())…", systemImage: "film.stack")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isExporting)
                }
            }
            .padding(20)
        }
        .frame(width: 600, height: 420)
        .onChange(of: codec) { _, newCodec in
            if newCodec.supportsAlpha {
                exportBackground = .transparent
            } else if exportBackground.isTransparent {
                exportBackground = state.viewportBackground.isTransparent ? .studioDark : state.viewportBackground
            }
        }
        .onDisappear {
            exportTask?.cancel()
        }
    }

    private func chooseDestinationAndExport() {
        state.isPlayingAnimation = false
        errorMessage = nil
        exportedURL = nil

        let panel = NSSavePanel()
        panel.title = "Guardar animación 3D (\(codec.title))"
        let contentType: UTType
        switch codec {
        case .proRes4444Alpha: contentType = .quickTimeMovie
        case .animatedGIF: contentType = .gif
        case .h264MP4, .hevcMP4: contentType = .mpeg4Movie
        }
        panel.allowedContentTypes = [contentType]
        let presetSlug = state.animation.activePreset?.rawValue ?? "custom"
        panel.nameFieldStringValue = "chanchan-\(state.selectedDevice.id)-\(presetSlug)-\(resolution.width)x\(resolution.height).\(codec.fileExtension)"

        guard panel.runModal() == .OK, var targetURL = panel.url else { return }
        if targetURL.pathExtension.lowercased() != codec.fileExtension {
            targetURL.appendPathExtension(codec.fileExtension)
        }

        let request = VideoExporter.ExportRequest(
            deviceSpec: state.selectedDevice,
            finish: state.selectedFinish,
            customUSDZURL: state.customUSDZURL,
            screenImage: state.screenImage,
            screenVideoURL: state.screenVideoURL,
            screenContentMode: state.screenContentMode,
            glassReflectionEnabled: state.glassReflectionEnabled,
            glassReflectionStrength: state.glassReflectionStrength,
            lightingPreset: state.lightingPreset,
            lightIntensity: state.lightIntensity,
            environmentRotation: state.environmentRotation,
            showShadow: state.showShadow,
            composition: state.sceneComposition,
            secondaryDeviceSpec: state.secondaryDevice,
            secondaryFinish: state.secondaryFinish,
            secondaryScreenImage: state.secondaryScreenImage,
            background: exportBackground,
            customBackground: state.customBackground,
            backgroundImage: state.backgroundImage,
            stagePreset: state.stagePreset,
            stageMaterial: state.stageMaterial,
            stageReflectionEnabled: state.stageReflectionEnabled,
            stageReliefEnabled: state.stageReliefEnabled,
            animation: state.animation,
            textOverlay: state.textOverlay,
            codec: codec,
            width: resolution.width,
            height: resolution.height
        )

        isExporting = true
        renderedFrames = 0
        totalFramesToRender = request.animation.totalFrames

        exportTask = Task {
            do {
                let count = try await exporter.exportVideo(request: request, to: targetURL) { done, total in
                    renderedFrames = done
                    totalFramesToRender = total
                }
                let attrs = try? FileManager.default.attributesOfItem(atPath: targetURL.path)
                exportedBytes = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
                exportedURL = targetURL
                state.statusMessage = "Video exportado: \(targetURL.lastPathComponent) (\(count) fotogramas)"
            } catch VideoExportError.cancelled {
                errorMessage = "Exportación cancelada."
            } catch is CancellationError {
                errorMessage = "Exportación cancelada."
            } catch {
                errorMessage = error.localizedDescription
            }
            isExporting = false
        }
    }
}
