import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ExportSheetView: View {
    @Bindable var state: MockupSceneState
    @Environment(\.dismiss) private var dismiss

    @State private var exportBackground: ViewportBackgroundStyle
    @State private var exportFormat: ExportImageFormat = .png
    @State private var previewImage: CGImage?
    @State private var isRenderingPreview = false
    @State private var isExporting = false
    @State private var errorMessage: String?

    private let renderer = OffscreenRenderer()

    init(state: MockupSceneState) {
        self.state = state
        self._exportBackground = State(initialValue: state.viewportBackground)
    }

    private var resolutionPreset: ExportResolutionPreset {
        state.exportPreset
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Exportar Mockup PNG")
                        .font(.title3.weight(.semibold))
                    Text("Renderizado offscreen con RealityRenderer + Metal (MSAA 4× + 2× SSAA)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Cerrar") {
                    dismiss()
                }
            }
            .padding(18)

            Divider()

            HStack(spacing: 20) {
                // Live offscreen render preview
                ZStack {
                    CheckerboardView()
                    if let previewImage {
                        Image(decorative: previewImage, scale: 1.0)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .padding(12)
                    } else if isRenderingPreview {
                        ProgressView("Generando vista previa…")
                            .padding(16)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                    }
                }
                .frame(width: 340, height: 340)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                )

                // Options column
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Resolución de salida")
                            .font(.subheadline.weight(.semibold))

                        Picker("Resolución", selection: $state.exportPreset) {
                            ForEach(ExportResolutionPreset.allCases) { preset in
                                Text("\(preset.title) · \(preset.subtitle)")
                                    .tag(preset)
                            }
                        }
                        .labelsHidden()
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Fondo del PNG")
                            .font(.subheadline.weight(.semibold))

                        Picker("Fondo", selection: $exportBackground) {
                            ForEach(ViewportBackgroundStyle.allCases) { bg in
                                Text(bg.isTransparent ? "Transparente (Canal Alfa)" : bg.title)
                                    .tag(bg)
                            }
                        }
                        .labelsHidden()
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Formato de salida")
                            .font(.subheadline.weight(.semibold))

                        Picker("Formato", selection: $exportFormat) {
                            ForEach(ExportImageFormat.allCases) { fmt in
                                Text(fmt.title).tag(fmt)
                            }
                        }
                        .labelsHidden()
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Label("Salida: \(resolutionPreset.width) × \(resolutionPreset.height) px", systemImage: "aspectratio")
                        Label("Formato: \(exportFormat.rawValue.uppercased()) sRGB", systemImage: "doc.richtext")
                        Label("Dispositivo: \(state.isUsingCustomUSDZ ? "Modelo USDZ" : state.selectedDevice.name)", systemImage: "iphone")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    Spacer()

                    HStack(spacing: 10) {
                        Button {
                            Task { await copyToClipboard() }
                        } label: {
                            Label("Copiar", systemImage: "doc.on.doc")
                        }
                        .disabled(isExporting)

                        Spacer()

                        Button {
                            Task { await exportToDisk() }
                        } label: {
                            if isExporting {
                                ProgressView()
                                    .controlSize(.small)
                                    .padding(.horizontal, 8)
                            } else {
                                Label("Guardar PNG…", systemImage: "square.and.arrow.down")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isExporting)
                    }
                }
                .frame(width: 280)
            }
            .padding(20)
        }
        .frame(width: 680, height: 450)
        .task(id: "\(resolutionPreset.rawValue)-\(exportBackground.rawValue)-\(state.customBackground.color1.r)-\(state.customBackground.color2.r)-\(state.customBackground.gradientAngleDegrees)-\(state.customBackground.imageBlurRadius)-\(state.backgroundImageName)") {
            await renderPreview()
        }
    }

    private func renderPreview() async {
        isRenderingPreview = true
        errorMessage = nil
        defer { isRenderingPreview = false }

        // Keep preview crisp (~760px max dimension, rendered with 2x SSAA inside OffscreenRenderer)
        let aspect = Double(resolutionPreset.width) / Double(resolutionPreset.height)
        let previewW: Int
        let previewH: Int
        if aspect >= 1.0 {
            previewW = 760
            previewH = max(180, Int(round(760.0 / aspect)))
        } else {
            previewH = 760
            previewW = max(180, Int(round(760.0 * aspect)))
        }

        do {
            let rendered = try await renderer.renderImage(
                state: state,
                width: previewW,
                height: previewH,
                background: exportBackground
            )
            if !Task.isCancelled {
                previewImage = rendered
            }
        } catch is CancellationError {
            return
        } catch {
            if !Task.isCancelled {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func exportToDisk() async {
        isExporting = true
        errorMessage = nil
        defer { isExporting = false }

        do {
            let rendered = try await renderer.renderImage(
                state: state,
                width: resolutionPreset.width,
                height: resolutionPreset.height,
                background: exportBackground
            )
            let encodedData = try ImageOutputEncoder.encode(rendered, format: exportFormat)

            let panel = NSSavePanel()
            panel.allowedContentTypes = [exportFormat.utType]
            let safeDevice = state.selectedDevice.id
            panel.nameFieldStringValue = "chanchan-\(safeDevice)-\(resolutionPreset.width)x\(resolutionPreset.height).\(exportFormat.fileExtension)"
            panel.title = "Guardar mockup (\(exportFormat.rawValue.uppercased()))"

            if panel.runModal() == .OK, let url = panel.url {
                try encodedData.write(to: url, options: .atomic)
                state.statusMessage = "Exportado: \(url.lastPathComponent)"
                dismiss()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func copyToClipboard() async {
        isExporting = true
        errorMessage = nil
        defer { isExporting = false }

        do {
            let rendered = try await renderer.renderImage(
                state: state,
                width: resolutionPreset.width,
                height: resolutionPreset.height,
                background: exportBackground
            )
            let pngData = try renderer.encodePNG(rendered)
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setData(pngData, forType: .png)
            state.statusMessage = "Mockup copiado al portapapeles (\(resolutionPreset.subtitle))"
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
