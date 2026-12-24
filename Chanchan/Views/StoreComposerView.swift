import AppKit
import SwiftUI
import UniformTypeIdentifiers

private enum StoreViewStyle: String, CaseIterable, Identifiable {
    case editor
    case gallery

    var id: String { rawValue }

    var title: String {
        switch self {
        case .editor: return "Editor"
        case .gallery: return "Galería"
        }
    }

    var symbolName: String {
        switch self {
        case .editor: return "rectangle.center.inset.filled"
        case .gallery: return "rectangle.split.3x1"
        }
    }
}

@MainActor
private final class SlidePreviewImageCache {
    private var entries: [String: CGImage] = [:]
    private var keysOrder: [String] = []
    private let maxEntries = 64

    func image(forKey key: String, build: () -> CGImage?) -> CGImage? {
        if let hit = entries[key] {
            return hit
        }
        guard let created = build() else { return nil }
        entries[key] = created
        keysOrder.append(key)
        if keysOrder.count > maxEntries {
            let oldest = keysOrder.removeFirst()
            entries.removeValue(forKey: oldest)
        }
        return created
    }
}

struct StoreComposerView: View {
    @Bindable var project: StoreProjectState
    let onImportScreenForSelectedSlide: () -> Void

    @State private var compositor = StoreSlideCompositor()
    @State private var previewCache = SlidePreviewImageCache()
    @State private var viewStyle: StoreViewStyle = .editor
    @State private var isDropTargeted = false
    @State private var renderingSlideIDs: Set<UUID> = []

    private var selectedSlide: StoreSlide {
        project.selectedSlide
    }

    var body: some View {
        VStack(spacing: 0) {
            topStatusBar
            Divider()
            if viewStyle == .editor {
                mainCanvasArea
                Divider()
                filmstripBar
            } else {
                galleryPreviewArea
            }
        }
        .background(Color(nsColor: NSColor(srgbRed: 0.09, green: 0.095, blue: 0.11, alpha: 1.0)))
        .task(id: renderSyncKey) {
            await refreshDirtyDeviceRenders()
        }
    }

    private var renderSyncKey: String {
        "\(project.activeLanguageCode)|" + project.slides.map {
            "\($0.id.uuidString):\($0.frameStyle.rawValue):\($0.renderRevision):\($0.hasLocalizedScreenOverride(for: project.activeLanguageCode))"
        }.joined(separator: "|")
    }

    // MARK: - Top Bar

    private var topStatusBar: some View {
        HStack(spacing: 10) {
            Picker("Tienda", selection: $project.targetStore) {
                ForEach(StorePlatformPreset.allCases) { preset in
                    Text("\(preset.title) · \(preset.subtitle)").tag(preset)
                }
            }
            .pickerStyle(.menu)
            .frame(maxWidth: 265)

            Picker("Vista", selection: $viewStyle) {
                ForEach(StoreViewStyle.allCases) { mode in
                    Label(mode.title, systemImage: mode.symbolName).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 165)

            Divider()
                .frame(height: 18)

            // Multi-language switcher
            languageSwitcherBar

            if renderingSlideIDs.contains(selectedSlide.id) {
                HStack(spacing: 5) {
                    ProgressView()
                        .controlSize(.small)
                    Text("3D…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else if let msg = project.statusMessage {
                Label(msg, systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                onImportScreenForSelectedSlide()
            } label: {
                Label("Captura", systemImage: "photo.badge.plus")
                    .font(.caption.weight(.medium))
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.6))
    }

    private var languageSwitcherBar: some View {
        HStack(spacing: 4) {
            ForEach(project.languages) { lang in
                let isActive = project.activeLanguageCode == lang.code
                Button {
                    project.activeLanguageCode = lang.code
                } label: {
                    Text(lang.badgeLabel)
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(
                            isActive ? Color.accentColor : Color.white.opacity(0.08),
                            in: Capsule()
                        )
                        .foregroundStyle(isActive ? .white : .secondary)
                }
                .buttonStyle(.plain)
.focusEffectDisabled()
                .help(lang.name)
                .contextMenu {
                    if lang.code != project.defaultLanguageCode {
                        Button("Eliminar \(lang.name)", role: .destructive) {
                            project.removeLanguage(code: lang.code)
                        }
                    }
                }
            }

            Menu {
                ForEach(StoreLanguage.catalog.filter { candidate in
                    !project.languages.contains(where: { $0.code == candidate.code })
                }) { lang in
                    Button("\(lang.name) (\(lang.badgeLabel))") {
                        project.addLanguage(lang)
                    }
                }
                if project.languages.count > 1 && project.activeLanguageCode != project.defaultLanguageCode {
                    Divider()
                    Button("Eliminar idioma activo (\(project.activeLanguage.badgeLabel))", role: .destructive) {
                        project.removeLanguage(code: project.activeLanguageCode)
                    }
                }
            } label: {
                Image(systemName: "globe.badge.chevron.backward")
                    .font(.caption)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.08), in: Capsule())
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Añadir o gestionar idiomas del proyecto")
        }
    }

    // MARK: - Main Single-Slide Editor Canvas (Zero Letterbox Bars!)

    private var mainCanvasArea: some View {
        ZStack {
            Color(nsColor: NSColor(srgbRed: 0.085, green: 0.09, blue: 0.105, alpha: 1.0))

            VStack(spacing: 14) {
                Spacer(minLength: 10)

                // Aspect ratio applied directly to the outer card ZStack so borders hug the slide 1:1
                ZStack {
                    if let composed = composePreviewImage(
                        for: selectedSlide,
                        index: project.selectedIndex,
                        targetMaxSide: 760
                    ) {
                        Image(decorative: composed, scale: 1.0)
                            .resizable()
                            .scaledToFit()
                    } else {
                        Color.black.opacity(0.3)
                            .overlay(ProgressView("Generando vista previa…"))
                    }

                    StoreSlideDropOverlay(
                        isDropTargeted: $isDropTargeted,
                        onDropURL: { url in
                            if let cgImage = try? ScreenTextureProvider.loadCGImage(from: url) {
                                project.setScreenImage(cgImage, name: url.lastPathComponent)
                            } else {
                                project.statusMessage = "Formato no soportado: \(url.lastPathComponent)"
                            }
                        },
                        onDropImage: { image, name in
                            project.setScreenImage(image, name: name)
                        }
                    )
                }
                .aspectRatio(project.targetStore.aspectRatio, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(
                            isDropTargeted ? Color.accentColor : Color.white.opacity(0.18),
                            lineWidth: isDropTargeted ? 3 : 1
                        )
                )
                .shadow(color: .black.opacity(0.45), radius: 24, y: 10)
                .padding(.horizontal, 28)

                quickAngleBar

                Spacer(minLength: 8)
            }

            if isDropTargeted {
                VStack(spacing: 8) {
                    Image(systemName: "photo.badge.plus")
                        .font(.system(size: 36, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                    Text("Suelta la captura en el Slide \(project.selectedIndex + 1)")
                        .font(.headline)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 16)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Multi-Slide App Store / Play Store Gallery Preview

    private var galleryPreviewArea: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Vista previa de galería (\(project.targetStore.title)) — Haz clic en un slide para editarlo o suelta capturas encima")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    project.addSlide()
                } label: {
                    Label("Añadir slide", systemImage: "plus")
                        .font(.caption.weight(.medium))
                }
                .controlSize(.small)
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)

            ScrollView(.horizontal, showsIndicators: true) {
                let isPanoramic = project.slides.contains(where: { $0.backdropMotif == .panoramicWave })
                HStack(spacing: isPanoramic ? 4 : 18) {
                    ForEach(Array(project.slides.enumerated()), id: \.element.id) { index, slide in
                        let isSelected = slide.id == project.selectedSlideID
                        GallerySlideCard(
                            index: index,
                            slide: slide,
                            preset: project.targetStore,
                            isSelected: isSelected,
                            previewImage: composePreviewImage(for: slide, index: index, targetMaxSide: 560),
                            onSelect: {
                                project.selectedSlideID = slide.id
                            },
                            onDoubleClick: {
                                project.selectedSlideID = slide.id
                                viewStyle = .editor
                            },
                            onDropURL: { url in
                                if let cgImage = try? ScreenTextureProvider.loadCGImage(from: url) {
                                    project.setScreenImage(cgImage, name: url.lastPathComponent, forSlideID: slide.id)
                                }
                            },
                            onDropImage: { cgImage, name in
                                project.setScreenImage(cgImage, name: name, forSlideID: slide.id)
                            }
                        )
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 24)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var quickAngleBar: some View {
        HStack(spacing: 6) {
            if selectedSlide.frameStyle != .flat2D {
                ForEach([CameraPreset.front, .heroLeft, .heroRight, .isometric, .floating]) { preset in
                    Button {
                        project.updateSelectedSlide(mark3DDirty: true) { slide in
                            var pose = preset.pose
                            pose.distance = max(pose.distance, 0.45)
                            pose.fov = 28
                            slide.cameraPose = pose
                        }
                    } label: {
                        Label(preset.title, systemImage: preset.symbolName)
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.06), in: Capsule())
                    }
                    .buttonStyle(.plain)
.focusEffectDisabled()
                }

                Divider()
                    .frame(height: 14)
                    .padding(.horizontal, 2)
            } else {
                Label("Marco 2D vectorial (nítido sin render 3D)", systemImage: "checkmark.seal")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
            }

            Text("Suelta PNG/JPG en el slide · Usa *palabra* para resaltar")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(.trailing, 4)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
    }

    // MARK: - Bottom Horizontal Filmstrip

    private var filmstripBar: some View {
        HStack(spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Array(project.slides.enumerated()), id: \.element.id) { index, slide in
                        let isSelected = slide.id == project.selectedSlideID
                        SlideThumbnailCard(
                            index: index,
                            slide: slide,
                            preset: project.targetStore,
                            isSelected: isSelected,
                            previewImage: composePreviewImage(for: slide, index: index, targetMaxSide: 220),
                            onSelect: {
                                project.selectedSlideID = slide.id
                            },
                            onDropURL: { url in
                                if let cgImage = try? ScreenTextureProvider.loadCGImage(from: url) {
                                    project.setScreenImage(cgImage, name: url.lastPathComponent, forSlideID: slide.id)
                                }
                            },
                            onDropImage: { cgImage, name in
                                project.setScreenImage(cgImage, name: name, forSlideID: slide.id)
                            }
                        )
                    }

                    Button {
                        project.addSlide()
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .foregroundStyle(Color.accentColor)
                            Text("Nuevo slide")
                                .font(.caption.weight(.medium))
                        }
                        .frame(width: 86, height: 118)
                        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.14), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                        )
                    }
                    .buttonStyle(.plain)
.focusEffectDisabled()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }

            Divider()
                .frame(height: 92)

            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Button {
                        project.moveSelectedSlide(offset: -1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .frame(width: 24, height: 22)
                    }
                    .disabled(project.selectedIndex == 0)
                    .help("Mover slide a la izquierda")

                    Button {
                        project.moveSelectedSlide(offset: 1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .frame(width: 24, height: 22)
                    }
                    .disabled(project.selectedIndex >= project.slides.count - 1)
                    .help("Mover slide a la derecha")
                }

                Button {
                    project.duplicateSelectedSlide()
                } label: {
                    Label("Duplicar", systemImage: "plus.square.on.square")
                        .font(.caption)
                        .frame(width: 86)
                }
                .controlSize(.small)

                Button(role: .destructive) {
                    project.deleteSlide(id: project.selectedSlideID)
                } label: {
                    Label("Eliminar", systemImage: "trash")
                        .font(.caption)
                        .frame(width: 86)
                }
                .controlSize(.small)
                .disabled(project.slides.count <= 1)
            }
            .padding(.trailing, 14)
        }
        .frame(height: 146)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.85))
    }

    // MARK: - Fast Cached Native-Scale Preview Composition

    private func composePreviewImage(for slide: StoreSlide, index: Int, targetMaxSide: Int) -> CGImage? {
        let aspect = project.targetStore.aspectRatio
        let previewW: Int
        let previewH: Int
        if aspect >= 1.0 {
            previewW = targetMaxSide
            previewH = max(100, Int(round(CGFloat(targetMaxSide) / aspect)))
        } else {
            previewH = targetMaxSide
            previewW = max(100, Int(round(CGFloat(targetMaxSide) * aspect)))
        }

        let lang = project.activeLanguageCode
        let resolvedSlide = slide.resolved(for: lang)
        let cacheKey = project.renderCacheKey(for: slide.id, languageCode: lang)
        let deviceImg = slide.frameStyle == .flat2D ? nil : project.cachedDeviceRenders[cacheKey]
        let cached3DRev = slide.frameStyle == .flat2D ? -1 : (project.cachedRenderRevisions[cacheKey] ?? -2)
        let key = "\(slide.id.uuidString)-\(lang)-\(slide.visualRevision)-\(cached3DRev)-\(index)-\(project.slides.count)-\(project.targetStore.rawValue)-\(previewW)x\(previewH)"

        return previewCache.image(forKey: key) {
            try? compositor.composeSlide(
                resolvedSlide,
                slideIndex: index,
                totalSlides: project.slides.count,
                preset: project.targetStore,
                deviceImage: deviceImg,
                targetSize: CGSize(width: previewW, height: previewH)
            )
        }
    }

    private func refreshDirtyDeviceRenders() async {
        try? await Task.sleep(for: .milliseconds(90))
        guard !Task.isCancelled else { return }

        let lang = project.activeLanguageCode
        let orderedSlides = [project.selectedSlide] + project.slides.filter { $0.id != project.selectedSlideID }

        for slide in orderedSlides where slide.frameStyle != .flat2D {
            guard !Task.isCancelled else { return }
            let cacheKey = project.renderCacheKey(for: slide.id, languageCode: lang)
            let cachedRev = project.cachedRenderRevisions[cacheKey]
            if cachedRev == slide.renderRevision, project.cachedDeviceRenders[cacheKey] != nil {
                continue
            }
            renderingSlideIDs.insert(slide.id)
            defer { renderingSlideIDs.remove(slide.id) }

            do {
                let resolved = slide.resolved(for: lang)
                let deviceImage = try await compositor.renderDeviceLayer(for: resolved, size: 820)
                if !Task.isCancelled {
                    project.cachedDeviceRenders[cacheKey] = deviceImage
                    project.cachedRenderRevisions[cacheKey] = slide.renderRevision
                }
            } catch is CancellationError {
                return
            } catch {
                // Retain previous render if transient error occurs
            }
        }
    }
}

private struct GallerySlideCard: View {
    let index: Int
    let slide: StoreSlide
    let preset: StorePlatformPreset
    let isSelected: Bool
    let previewImage: CGImage?
    let onSelect: () -> Void
    let onDoubleClick: () -> Void
    let onDropURL: (URL) -> Void
    let onDropImage: (CGImage, String) -> Void

    @State private var isDropTargeted = false

    private var cardHeight: CGFloat {
        preset.isLandscape ? 260 : 500
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                if let previewImage {
                    Image(decorative: previewImage, scale: 1.0)
                        .resizable()
                        .scaledToFit()
                } else {
                    slide.backgroundColor1.swiftUIColor
                }

                StoreSlideDropOverlay(
                    isDropTargeted: $isDropTargeted,
                    onDropURL: onDropURL,
                    onDropImage: onDropImage,
                    onClick: onSelect,
                    onDoubleClick: onDoubleClick
                )
            }
            .aspectRatio(preset.aspectRatio, contentMode: .fit)
            .frame(height: cardHeight)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        isDropTargeted
                            ? Color.green
                            : (isSelected ? Color.accentColor : Color.white.opacity(0.16)),
                        lineWidth: (isSelected || isDropTargeted) ? 2.5 : 1
                    )
            )
            .shadow(color: .black.opacity(0.35), radius: 14, y: 6)

            Text("Slide \(index + 1) · \(slide.frameStyle.title)")
                .font(.caption.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? .primary : .secondary)
        }
    }
}

private struct SlideThumbnailCard: View {
    let index: Int
    let slide: StoreSlide
    let preset: StorePlatformPreset
    let isSelected: Bool
    let previewImage: CGImage?
    let onSelect: () -> Void
    let onDropURL: (URL) -> Void
    let onDropImage: (CGImage, String) -> Void

    @State private var isDropTargeted = false

    private var thumbHeight: CGFloat { 104 }
    private var thumbWidth: CGFloat {
        let ratio = preset.aspectRatio
        return min(160, max(54, thumbHeight * ratio))
    }

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                if let previewImage {
                    Image(decorative: previewImage, scale: 1.0)
                        .resizable()
                        .scaledToFill()
                } else {
                    slide.backgroundColor1.swiftUIColor
                }

                StoreSlideDropOverlay(
                    isDropTargeted: $isDropTargeted,
                    onDropURL: onDropURL,
                    onDropImage: onDropImage,
                    onClick: onSelect
                )
            }
            .frame(width: thumbWidth, height: thumbHeight)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(
                        isDropTargeted
                            ? Color.green
                            : (isSelected ? Color.accentColor : Color.white.opacity(0.16)),
                        lineWidth: (isSelected || isDropTargeted) ? 2.5 : 1
                    )
            )
            .shadow(color: isSelected ? Color.accentColor.opacity(0.35) : .clear, radius: 6)

            Text("Slide \(index + 1)")
                .font(.caption2.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? .primary : .secondary)
        }
    }
}

/// Native AppKit NSDraggingDestination overlay for reliable Finder/Desktop/Browser drops onto slides.
private struct StoreSlideDropOverlay: NSViewRepresentable {
    @Binding var isDropTargeted: Bool
    let onDropURL: (URL) -> Void
    let onDropImage: (CGImage, String) -> Void
    var onClick: (() -> Void)? = nil
    var onDoubleClick: (() -> Void)? = nil

    func makeNSView(context: Context) -> DropNSView {
        let view = DropNSView()
        updateCallbacks(view)
        return view
    }

    func updateNSView(_ nsView: DropNSView, context: Context) {
        updateCallbacks(nsView)
    }

    private func updateCallbacks(_ view: DropNSView) {
        view.onDropTargetedChanged = { targeted in
            if isDropTargeted != targeted {
                isDropTargeted = targeted
            }
        }
        view.onDropURL = onDropURL
        view.onDropImage = onDropImage
        view.onClick = onClick
        view.onDoubleClick = onDoubleClick
    }

    final class DropNSView: NSView {
        var onDropTargetedChanged: ((Bool) -> Void)?
        var onDropURL: ((URL) -> Void)?
        var onDropImage: ((CGImage, String) -> Void)?
        var onClick: (() -> Void)?
        var onDoubleClick: (() -> Void)?

        override init(frame frameRect: NSRect) {
            super.init(frame: frameRect)
            registerForDraggedTypes([
                .fileURL,
                .png,
                .tiff,
                NSPasteboard.PasteboardType(UTType.image.identifier),
                NSPasteboard.PasteboardType(UTType.jpeg.identifier),
                NSPasteboard.PasteboardType("public.heic")
            ])
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override var isOpaque: Bool { false }

        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2, let onDoubleClick {
                onDoubleClick()
            } else if let onClick {
                onClick()
            } else {
                super.mouseDown(with: event)
            }
        }

        override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
            let valid = canAccept(sender.draggingPasteboard)
            onDropTargetedChanged?(valid)
            return valid ? .copy : []
        }

        override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
            canAccept(sender.draggingPasteboard) ? .copy : []
        }

        override func draggingExited(_ sender: NSDraggingInfo?) {
            onDropTargetedChanged?(false)
        }

        override func concludeDragOperation(_ sender: NSDraggingInfo?) {
            onDropTargetedChanged?(false)
        }

        override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
            onDropTargetedChanged?(false)
            let pb = sender.draggingPasteboard

            if let urls = pb.readObjects(
                forClasses: [NSURL.self],
                options: [.urlReadingFileURLsOnly: true]
            ) as? [URL], let first = urls.first {
                onDropURL?(first)
                return true
            }

            if let nsImage = NSImage(pasteboard: pb),
               let cgImage = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                onDropImage?(cgImage, "Imagen arrastrada")
                return true
            }
            return false
        }

        private func canAccept(_ pb: NSPasteboard) -> Bool {
            if let urls = pb.readObjects(
                forClasses: [NSURL.self],
                options: [.urlReadingFileURLsOnly: true]
            ) as? [URL], !urls.isEmpty {
                return true
            }
            return NSImage.canInit(with: pb)
        }
    }
}
