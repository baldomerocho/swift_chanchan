import AppKit
import SwiftUI

struct StoreBatchExportSheet: View {
    @Bindable var project: StoreProjectState
    @Environment(\.dismiss) private var dismiss

    @State private var isExporting = false
    @State private var progressCurrent = 0
    @State private var progressTotal = 1
    @State private var progressLabel = ""
    @State private var exportedFolderURL: URL?
    @State private var exportedCount = 0
    @State private var errorMessage: String?

    private let compositor = StoreSlideCompositor()

    private var selectedPresetsSorted: [StorePlatformPreset] {
        StorePlatformPreset.allCases.filter { project.selectedExportTargets.contains($0) }
    }

    private var selectedLanguagesOrdered: [StoreLanguage] {
        let filtered = project.languages.filter { project.selectedExportLanguages.contains($0.code) }
        return filtered.isEmpty ? [project.activeLanguage] : filtered
    }

    private var totalFilesCount: Int {
        project.slides.count * selectedPresetsSorted.count * selectedLanguagesOrdered.count
    }

    private var examplePathPreview: String {
        let prefix = StoreSlideCompositor.sanitizedPrefix(project.exportPrefix)
        let samplePreset = selectedPresetsSorted.first ?? .appStore69
        let multiLang = selectedLanguagesOrdered.count > 1
        let sampleLang = selectedLanguagesOrdered.first?.code ?? "es"

        if multiLang {
            let langDir = prefix.isEmpty ? sampleLang : "\(prefix)_\(sampleLang)"
            let file = project.includePrefixInFilenames
                ? (prefix.isEmpty ? "\(sampleLang)_01_slide.png" : "\(prefix)_\(sampleLang)_01_slide.png")
                : "01_slide.png"
            return "\(langDir)/\(samplePreset.folderName)/\(file)"
        } else {
            let folder = prefix.isEmpty ? samplePreset.folderName : "\(prefix)_\(samplePreset.folderName)"
            let file = (project.includePrefixInFilenames && !prefix.isEmpty)
                ? "\(prefix)_01_slide.png"
                : "01_slide.png"
            return "\(folder)/\(file)"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Exportar Capturas en Lote")
                        .font(.title3.weight(.semibold))
                    Text("App Store & Google Play · PNG RGBA alta resolución")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Cerrar") {
                    dismiss()
                }
                .disabled(isExporting)
            }
            .padding(18)

            Divider()

            VStack(alignment: .leading, spacing: 14) {
                // Prefix & naming config
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Prefijo de carpetas / proyecto")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            TextField("Ej. MiApp_ES, Chanchan_v2 (opcional)", text: $project.exportPrefix)
                                .textFieldStyle(.roundedBorder)
                        }

                        Toggle("Incluir en archivos PNG", isOn: $project.includePrefixInFilenames)
                            .font(.caption)
                            .padding(.top, 16)
                    }

                    HStack(spacing: 6) {
                        Image(systemName: "folder")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("Ejemplo: \(examplePathPreview)")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .padding(12)
                .background(Color.secondary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))

                // Languages to export (shown cleanly when project has multiple languages)
                if project.languages.count > 1 {
                    HStack(spacing: 8) {
                        Text("Idiomas:")
                            .font(.subheadline.weight(.semibold))
                        ForEach(project.languages) { lang in
                            let checked = project.selectedExportLanguages.contains(lang.code)
                            Button {
                                if checked && project.selectedExportLanguages.count > 1 {
                                    project.selectedExportLanguages.remove(lang.code)
                                } else {
                                    project.selectedExportLanguages.insert(lang.code)
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                                        .font(.caption)
                                    Text("\(lang.name) (\(lang.badgeLabel))")
                                        .font(.caption.weight(.medium))
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(
                                    checked ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.08),
                                    in: Capsule()
                                )
                            }
                            .buttonStyle(.plain)
.focusEffectDisabled()
                        }
                        Spacer()
                    }
                }

                // Quick selection filters
                HStack(spacing: 8) {
                    Text("Tamaños de tienda:")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Button("Solo App Store") {
                        project.selectedExportTargets = [.appStore69, .appStore65]
                    }
                    .controlSize(.small)
                    Button("Solo Google Play") {
                        project.selectedExportTargets = [.googlePlayPhone, .googlePlayQHD, .googlePlayFeature]
                    }
                    .controlSize(.small)
                    Button("Todos") {
                        project.selectedExportTargets = Set(StorePlatformPreset.allCases)
                    }
                    .controlSize(.small)
                }

                // Target checkboxes
                VStack(spacing: 7) {
                    ForEach(StorePlatformPreset.allCases) { preset in
                        let isChecked = project.selectedExportTargets.contains(preset)
                        Button {
                            if isChecked {
                                project.selectedExportTargets.remove(preset)
                            } else {
                                project.selectedExportTargets.insert(preset)
                            }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: isChecked ? "checkmark.square.fill" : "square")
                                    .foregroundStyle(isChecked ? Color.accentColor : .secondary)
                                Image(systemName: preset.platform.symbolName)
                                    .foregroundStyle(.secondary)
                                    .frame(width: 18)
                                Text(preset.title)
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                Text(preset.subtitle)
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                isChecked ? Color.accentColor.opacity(0.10) : Color.secondary.opacity(0.06),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
.focusEffectDisabled()
                    }
                }

                // Summary box
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(project.slides.count) slides × \(selectedPresetsSorted.count) tamaños × \(selectedLanguagesOrdered.count) idioma(s) = \(totalFilesCount) PNG")
                            .font(.subheadline.weight(.semibold))
                        Text("Subcarpetas listas para subir a App Store Connect y Google Play Console.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(11)
                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))

                if isExporting {
                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: Double(progressCurrent), total: Double(max(1, progressTotal)))
                        Text(progressLabel)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if let exportedFolderURL {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .font(.title3)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("¡\(exportedCount) capturas exportadas!")
                                .font(.subheadline.weight(.semibold))
                            Text(exportedFolderURL.path)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer()
                        Button("Abrir en Finder") {
                            NSWorkspace.shared.open(exportedFolderURL)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(11)
                    .background(Color.green.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                Spacer(minLength: 2)

                HStack {
                    Spacer()
                    Button {
                        Task { await runBatchExport() }
                    } label: {
                        Label("Elegir carpeta y exportar (\(totalFilesCount) PNG)…", systemImage: "folder.badge.plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isExporting || selectedPresetsSorted.isEmpty)
                }
            }
            .padding(20)
        }
        .frame(width: 600, height: 590)
    }

    private func runBatchExport() async {
        let panel = NSOpenPanel()
        panel.title = "Elegir carpeta destino para las capturas de tienda"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Exportar aquí"

        guard panel.runModal() == .OK, let folderURL = panel.url else { return }

        isExporting = true
        exportedFolderURL = nil
        errorMessage = nil
        progressCurrent = 0
        progressTotal = max(1, totalFilesCount)
        progressLabel = "Iniciando exportación…"
        defer { isExporting = false }

        do {
            let count = try await compositor.exportBatch(
                slides: project.slides,
                presets: selectedPresetsSorted,
                languages: selectedLanguagesOrdered.map(\.code),
                to: folderURL,
                prefix: project.exportPrefix,
                includePrefixInFilenames: project.includePrefixInFilenames
            ) { current, total, label in
                progressCurrent = current
                progressTotal = max(1, total)
                progressLabel = label
            }
            exportedCount = count
            exportedFolderURL = folderURL
            project.statusMessage = "\(count) capturas exportadas en \(folderURL.lastPathComponent)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
