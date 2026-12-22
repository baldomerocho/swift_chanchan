import SwiftUI

struct TemplatesGalleryView: View {
    @Bindable var project: StoreProjectState
    @Bindable var library: TemplateLibrary
    let onTemplateApplied: () -> Void

    @State private var showSaveSheet = false
    @State private var newTemplateName = ""
    @State private var newTemplateCategory = "Mi App"
    @State private var saveError: String?

    private let compositor = StoreSlideCompositor()

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Plantillas de Tienda")
                        .font(.title2.weight(.bold))
                    Text("Aplica una estructura editorial completa a tus slides o guarda tu diseño actual como plantilla reutilizable.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    newTemplateName = project.exportPrefix.isEmpty ? "Mi Plantilla" : "\(project.exportPrefix) Template"
                    showSaveSheet = true
                } label: {
                    Label("Guardar proyecto actual como plantilla…", systemImage: "square.grid.2x2.fill")
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(22)
            .background(Color(nsColor: .windowBackgroundColor).opacity(0.6))

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ForEach(library.allTemplates) { template in
                        TemplateShowcaseCard(
                            template: template,
                            compositor: compositor,
                            onApplyStyleOnly: {
                                project.applyTemplate(template, replaceSlides: false)
                                onTemplateApplied()
                            },
                            onApplyFullDeck: {
                                project.applyTemplate(template, replaceSlides: true)
                                onTemplateApplied()
                            },
                            onDelete: template.isBuiltIn ? nil : {
                                library.deleteUserTemplate(template)
                            }
                        )
                    }
                }
                .padding(24)
            }
        }
        .background(Color(nsColor: NSColor(srgbRed: 0.085, green: 0.09, blue: 0.105, alpha: 1.0)))
        .sheet(isPresented: $showSaveSheet) {
            saveTemplateSheet
        }
    }

    private var saveTemplateSheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Guardar como plantilla reutilizable")
                .font(.headline)

            VStack(alignment: .leading, spacing: 4) {
                Text("Nombre de la plantilla")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("Ej. Lanzamiento Minimal", text: $newTemplateName)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Categoría")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("Ej. Finanzas, Productividad, Salud", text: $newTemplateCategory)
                    .textFieldStyle(.roundedBorder)
            }

            if let saveError {
                Text(saveError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("Cancelar") {
                    showSaveSheet = false
                }
                Button("Guardar plantilla") {
                    do {
                        try library.saveCurrentProjectAsTemplate(
                            name: newTemplateName,
                            category: newTemplateCategory,
                            from: project
                        )
                        project.statusMessage = "Plantilla guardada: \(newTemplateName)"
                        showSaveSheet = false
                    } catch {
                        saveError = error.localizedDescription
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(newTemplateName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
        .frame(width: 400)
    }
}

private struct TemplateShowcaseCard: View {
    let template: StoreTemplate
    let compositor: StoreSlideCompositor
    let onApplyStyleOnly: () -> Void
    let onApplyFullDeck: () -> Void
    let onDelete: (() -> Void)?

    @State private var previewImages: [CGImage] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(template.name)
                            .font(.headline)
                        Text(template.category)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.accentColor.opacity(0.18), in: Capsule())
                        if template.isBuiltIn {
                            Text("Oficial")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Color.white.opacity(0.08), in: Capsule())
                        }
                    }
                    Text(template.summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                HStack(spacing: 8) {
                    if let onDelete {
                        Button(role: .destructive, action: onDelete) {
                            Image(systemName: "trash")
                        }
                        .controlSize(.small)
                        .help("Eliminar plantilla personalizada")
                    }

                    Button("Aplicar estilo a mis slides", action: onApplyStyleOnly)
                        .controlSize(.small)

                    Button("Usar plantilla completa", action: onApplyFullDeck)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                }
            }

            // Visual preview strip of all slides in the template
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    if previewImages.isEmpty {
                        ForEach(Array(template.slideBlueprints.enumerated()), id: \.offset) { _, bp in
                            RoundedRectangle(cornerRadius: 10)
                                .fill(bp.backgroundColor1.swiftUIColor)
                                .frame(width: 138, height: 300)
                        }
                    } else {
                        ForEach(Array(previewImages.enumerated()), id: \.offset) { _, cg in
                            Image(decorative: cg, scale: 1.0)
                                .resizable()
                                .aspectRatio(StorePlatformPreset.appStore69.aspectRatio, contentMode: .fit)
                                .frame(height: 300)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                                )
                        }
                    }
                }
            }
        }
        .padding(18)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.55), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
        )
        .task(id: template.id) {
            await buildPreviews()
        }
    }

    private func buildPreviews() async {
        let slides = template.buildSlides(defaultLanguageCode: "es")
        var rendered: [CGImage] = []
        let targetSize = CGSize(width: 240, height: 520)

        for (idx, var slide) in slides.enumerated() {
            // Use crisp flat2D preview for instant gallery display while keeping exact theme colors, fonts & motifs
            slide.frameStyle = .flat2D
            if let img = try? compositor.composeSlide(
                slide,
                slideIndex: idx,
                totalSlides: slides.count,
                preset: .appStore69,
                deviceImage: nil,
                targetSize: targetSize
            ) {
                rendered.append(img)
            }
        }
        previewImages = rendered
    }
}
