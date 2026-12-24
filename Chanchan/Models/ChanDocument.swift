import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

extension UTType {
    static let chanProject = UTType(exportedAs: "com.chanchan.project", conformingTo: .package)
}

enum ChanDocumentError: LocalizedError {
    case invalidPackage
    case missingManifest
    case encodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidPackage:
            return "El archivo .chan no tiene una estructura válida."
        case .missingManifest:
            return "Falta project.json dentro del paquete .chan."
        case .encodingFailed:
            return "No se pudo codificar el proyecto .chan."
        }
    }
}

/// Serializable `.chan` package format (macOS bundle folder: `project.json` + `assets/*.png`).
/// Stores Mockup 3D, Store Slides (with multi-language copy), AND Collector Queue (captured screens + notes + order),
/// allowing both Chanchan.app and the CLI / MCP Server to collaborate seamlessly on the same project.
struct ChanProjectManifest: Codable, Sendable {
    static let currentFormatVersion = 2

    var formatVersion: Int = currentFormatVersion
    var savedAt: Date = Date()
    var workspaceMode: AppWorkspaceMode
    var mockup3D: Mockup3DDTO
    var storeProject: StoreProjectDTO
    var collector: CollectorDTO?

    struct Mockup3DDTO: Codable, Sendable {
        var deviceID: String
        var finishID: String
        var customUSDZPath: String?
        var cameraPose: CameraPose
        var lightingPreset: StudioLightingPreset
        var lightIntensity: Float
        var environmentRotation: Float?
        var glassReflectionEnabled: Bool
        var glassReflectionStrength: Float
        var showShadow: Bool
        var screenContentMode: ScreenContentMode
        var viewportBackground: ViewportBackgroundStyle
        var stagePreset: StudioStagePreset?
        var stageMaterial: StudioStoneMaterial?
        var stageReflectionEnabled: Bool?
        var stageReliefEnabled: Bool?
        var exportPreset: ExportResolutionPreset
        var screenAssetFilename: String?
        var screenImageName: String
        var screenVideoPath: String?
        var animation: MockupAnimationConfig?
        var textOverlay: VideoTextOverlayConfig?
        var sceneComposition: SceneCompositionPreset?
        var secondaryDeviceID: String?
        var secondaryFinishID: String?
        var secondaryScreenAssetFilename: String?
        var secondaryScreenImageName: String?
        var customBackground: CustomBackgroundConfig?
        var backgroundAssetFilename: String?
        var backgroundImageName: String?
    }

    struct StoreProjectDTO: Codable, Sendable {
        var activeTheme: StoreDesignTheme
        var targetStore: StorePlatformPreset
        var selectedExportTargets: [StorePlatformPreset]
        var exportPrefix: String
        var includePrefixInFilenames: Bool
        var languages: [StoreLanguage]
        var activeLanguageCode: String
        var selectedExportLanguages: [String]
        var selectedSlideID: UUID
        var slides: [SlideDTO]
    }

    struct SlideDTO: Codable, Sendable {
        var id: UUID
        var eyebrow: String
        var headline: String
        var subtitle: String
        var localizedCopy: [String: LocalizedSlideCopy]
        var layout: SlideLayoutTemplate
        var textAlignment: SlideTextAlignment
        var fontFamily: StoreFontFamily
        var headlineScale: Double
        var useGradient: Bool
        var backgroundColor1: RGBAColor
        var backgroundColor2: RGBAColor
        var textColor: RGBAColor
        var accentColor: RGBAColor
        var backdropMotif: StoreBackdropMotif
        var frameStyle: StoreDeviceFrameStyle
        var clayColor: RGBAColor
        var deviceID: String
        var finishID: String
        var cameraPose: CameraPose
        var deviceScale: Double
        var deviceOffsetX: Double
        var deviceOffsetY: Double
        var showShadow: Bool
        var glassReflection: Bool
        var glassReflectionStrength: Float
        var lightingPreset: StudioLightingPreset
        var lightIntensity: Float
        var screenContentMode: ScreenContentMode
        var screenAssetFilename: String?
        var screenImageName: String
        var localizedScreenAssetFilenames: [String: String]
        var localizedScreenImageNames: [String: String]
    }

    struct CollectorDTO: Codable, Sendable {
        var selectedTemplateID: String
        var replaceExistingSlides: Bool
        var defaultEntryMode: CollectorEntryMode
        var items: [CollectorItemDTO]
    }

    struct CollectorItemDTO: Codable, Sendable {
        var id: UUID
        var assetFilename: String
        var sourceName: String
        var platform: DevicePlatform
        var suggestedDeviceID: String
        var capturedAt: Date
        var entryMode: CollectorEntryMode
        var note: String
        var eyebrow: String
        var headline: String
        var subtitle: String
    }
}

@MainActor
enum ChanProjectIO {
    static func save(
        workspaceMode: AppWorkspaceMode,
        sceneState: MockupSceneState,
        storeProject: StoreProjectState,
        collector: CaptureCollectorState? = nil,
        to packageURL: URL
    ) throws {
        let fm = FileManager.default

        // Stage into a temporary directory first, then atomically replace packageURL
        let tempDir = fm.temporaryDirectory.appendingPathComponent("chanchan_save_\(UUID().uuidString)", isDirectory: true)
        let tempAssets = tempDir.appendingPathComponent("assets", isDirectory: true)
        try fm.createDirectory(at: tempAssets, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempDir) }

        func writeAsset(_ image: CGImage?, filename: String) throws -> String? {
            guard let image else { return nil }
            let data = try ImageOutputEncoder.encode(image, format: .png)
            try data.write(to: tempAssets.appendingPathComponent(filename), options: .atomic)
            return filename
        }

        // 1. Mockup 3D screen image
        let mockupScreenFile: String?
        if sceneState.screenImageName != "Pantalla de ejemplo" {
            mockupScreenFile = try writeAsset(sceneState.screenImage, filename: "mockup3d_screen.png")
        } else {
            mockupScreenFile = nil
        }

        let secondaryScreenFile: String?
        if sceneState.secondaryScreenImageName != "Pantalla de ejemplo" {
            secondaryScreenFile = try writeAsset(sceneState.secondaryScreenImage, filename: "mockup3d_secondary_screen.png")
        } else {
            secondaryScreenFile = nil
        }

        let backgroundFile: String?
        if let bgImg = sceneState.backgroundImage {
            backgroundFile = try writeAsset(bgImg, filename: "mockup3d_background.png")
        } else {
            backgroundFile = nil
        }

        let mockupDTO = ChanProjectManifest.Mockup3DDTO(
            deviceID: sceneState.selectedDevice.id,
            finishID: sceneState.selectedFinish.id,
            customUSDZPath: sceneState.customUSDZURL?.path,
            cameraPose: sceneState.cameraPose,
            lightingPreset: sceneState.lightingPreset,
            lightIntensity: sceneState.lightIntensity,
            environmentRotation: sceneState.environmentRotation,
            glassReflectionEnabled: sceneState.glassReflectionEnabled,
            glassReflectionStrength: sceneState.glassReflectionStrength,
            showShadow: sceneState.showShadow,
            screenContentMode: sceneState.screenContentMode,
            viewportBackground: sceneState.viewportBackground,
            stagePreset: sceneState.stagePreset,
            stageMaterial: sceneState.stageMaterial,
            stageReflectionEnabled: sceneState.stageReflectionEnabled,
            stageReliefEnabled: sceneState.stageReliefEnabled,
            exportPreset: sceneState.exportPreset,
            screenAssetFilename: mockupScreenFile,
            screenImageName: sceneState.screenImageName,
            screenVideoPath: sceneState.screenVideoURL?.path,
            animation: sceneState.animation,
            textOverlay: sceneState.textOverlay,
            sceneComposition: sceneState.sceneComposition,
            secondaryDeviceID: sceneState.secondaryDevice.id,
            secondaryFinishID: sceneState.secondaryFinish.id,
            secondaryScreenAssetFilename: secondaryScreenFile,
            secondaryScreenImageName: sceneState.secondaryScreenImageName,
            customBackground: sceneState.customBackground,
            backgroundAssetFilename: backgroundFile,
            backgroundImageName: sceneState.backgroundImageName
        )

        // 2. Store slides + localized screen overrides
        var slideDTOs: [ChanProjectManifest.SlideDTO] = []
        for slide in storeProject.slides {
            let baseFile: String?
            if !slide.screenImageName.hasPrefix("Pantalla de ejemplo") {
                baseFile = try writeAsset(slide.screenImage, filename: "slide_\(slide.id.uuidString)_base.png")
            } else {
                baseFile = nil
            }

            var locFiles: [String: String] = [:]
            for (langCode, locImg) in slide.localizedScreenImages {
                if let saved = try writeAsset(locImg, filename: "slide_\(slide.id.uuidString)_\(langCode).png") {
                    locFiles[langCode] = saved
                }
            }

            slideDTOs.append(ChanProjectManifest.SlideDTO(
                id: slide.id,
                eyebrow: slide.eyebrow,
                headline: slide.headline,
                subtitle: slide.subtitle,
                localizedCopy: slide.localizedCopy,
                layout: slide.layout,
                textAlignment: slide.textAlignment,
                fontFamily: slide.fontFamily,
                headlineScale: slide.headlineScale,
                useGradient: slide.useGradient,
                backgroundColor1: slide.backgroundColor1,
                backgroundColor2: slide.backgroundColor2,
                textColor: slide.textColor,
                accentColor: slide.accentColor,
                backdropMotif: slide.backdropMotif,
                frameStyle: slide.frameStyle,
                clayColor: slide.clayColor,
                deviceID: slide.deviceSpec.id,
                finishID: slide.finish.id,
                cameraPose: slide.cameraPose,
                deviceScale: slide.deviceScale,
                deviceOffsetX: slide.deviceOffsetX,
                deviceOffsetY: slide.deviceOffsetY,
                showShadow: slide.showShadow,
                glassReflection: slide.glassReflection,
                glassReflectionStrength: slide.glassReflectionStrength,
                lightingPreset: slide.lightingPreset,
                lightIntensity: slide.lightIntensity,
                screenContentMode: slide.screenContentMode,
                screenAssetFilename: baseFile,
                screenImageName: slide.screenImageName,
                localizedScreenAssetFilenames: locFiles,
                localizedScreenImageNames: slide.localizedScreenImageNames
            ))
        }

        let storeDTO = ChanProjectManifest.StoreProjectDTO(
            activeTheme: storeProject.activeTheme,
            targetStore: storeProject.targetStore,
            selectedExportTargets: Array(storeProject.selectedExportTargets),
            exportPrefix: storeProject.exportPrefix,
            includePrefixInFilenames: storeProject.includePrefixInFilenames,
            languages: storeProject.languages,
            activeLanguageCode: storeProject.activeLanguageCode,
            selectedExportLanguages: Array(storeProject.selectedExportLanguages),
            selectedSlideID: storeProject.selectedSlideID,
            slides: slideDTOs
        )

        // 3. Collector queue (captured screens + user notes + order)
        var collectorDTO: ChanProjectManifest.CollectorDTO?
        if let collector {
            var itemDTOs: [ChanProjectManifest.CollectorItemDTO] = []
            for item in collector.items {
                let filename = "collector_\(item.id.uuidString).png"
                if let saved = try writeAsset(item.image, filename: filename) {
                    itemDTOs.append(ChanProjectManifest.CollectorItemDTO(
                        id: item.id,
                        assetFilename: saved,
                        sourceName: item.sourceName,
                        platform: item.platform,
                        suggestedDeviceID: item.suggestedDevice.id,
                        capturedAt: item.capturedAt,
                        entryMode: item.entryMode,
                        note: item.note,
                        eyebrow: item.eyebrow,
                        headline: item.headline,
                        subtitle: item.subtitle
                    ))
                }
            }
            collectorDTO = ChanProjectManifest.CollectorDTO(
                selectedTemplateID: collector.selectedTemplateID,
                replaceExistingSlides: collector.replaceExistingSlides,
                defaultEntryMode: collector.defaultEntryMode,
                items: itemDTOs
            )
        }

        let manifest = ChanProjectManifest(
            workspaceMode: workspaceMode,
            mockup3D: mockupDTO,
            storeProject: storeDTO,
            collector: collectorDTO
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let jsonData = try encoder.encode(manifest)
        try jsonData.write(to: tempDir.appendingPathComponent("project.json"), options: .atomic)

        if fm.fileExists(atPath: packageURL.path) {
            try fm.removeItem(at: packageURL)
        }
        try fm.moveItem(at: tempDir, to: packageURL)
    }

    static func load(
        from packageURL: URL,
        into sceneState: MockupSceneState,
        storeProject: StoreProjectState,
        collector: CaptureCollectorState? = nil
    ) throws -> AppWorkspaceMode {
        let accessed = packageURL.startAccessingSecurityScopedResource()
        defer { if accessed { packageURL.stopAccessingSecurityScopedResource() } }

        let manifestURL = packageURL.appendingPathComponent("project.json")
        guard FileManager.default.fileExists(atPath: manifestURL.path) else {
            throw ChanDocumentError.missingManifest
        }

        let data = try Data(contentsOf: manifestURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let manifest = try decoder.decode(ChanProjectManifest.self, from: data)
        let assetsDir = packageURL.appendingPathComponent("assets", isDirectory: true)

        func loadAsset(_ filename: String?) -> CGImage? {
            guard let filename else { return nil }
            let url = assetsDir.appendingPathComponent(filename)
            return try? ScreenTextureProvider.loadCGImage(from: url)
        }

        // 1. Restore Mockup 3D state
        let m = manifest.mockup3D
        let mDevice = DeviceSpec.catalog.first(where: { $0.id == m.deviceID }) ?? .iphone16Pro
        let mFinish = mDevice.finishes.first(where: { $0.id == m.finishID }) ?? mDevice.finishes[0]
        sceneState.selectedDevice = mDevice
        sceneState.selectedFinish = mFinish
        sceneState.customUSDZURL = m.customUSDZPath.map { URL(fileURLWithPath: $0) }
        sceneState.cameraPose = m.cameraPose
        sceneState.selectedPreset = nil
        sceneState.lightingPreset = m.lightingPreset
        sceneState.lightIntensity = m.lightIntensity
        sceneState.environmentRotation = m.environmentRotation ?? 0.0
        sceneState.glassReflectionEnabled = m.glassReflectionEnabled
        sceneState.glassReflectionStrength = m.glassReflectionStrength
        sceneState.showShadow = m.showShadow
        sceneState.screenContentMode = m.screenContentMode
        sceneState.viewportBackground = m.viewportBackground
        sceneState.stagePreset = m.stagePreset ?? .none
        sceneState.stageMaterial = m.stageMaterial ?? .carraraMarble
        sceneState.stageReflectionEnabled = m.stageReflectionEnabled ?? true
        sceneState.stageReliefEnabled = m.stageReliefEnabled ?? true
        sceneState.exportPreset = m.exportPreset
        sceneState.screenImageName = m.screenImageName
        sceneState.screenImage = loadAsset(m.screenAssetFilename) ?? ScreenTextureProvider.makeSampleScreenImage(for: mDevice)
        if let videoPath = m.screenVideoPath, FileManager.default.fileExists(atPath: videoPath) {
            sceneState.screenVideoURL = URL(fileURLWithPath: videoPath)
        } else {
            sceneState.screenVideoURL = nil
        }
        sceneState.animation = m.animation ?? AnimationMotionPreset.heroReveal.makeConfig()
        sceneState.textOverlay = m.textOverlay ?? VideoTextOverlayConfig()
        sceneState.sceneComposition = m.sceneComposition ?? .single
        let secDevice = m.secondaryDeviceID.flatMap { id in DeviceSpec.catalog.first(where: { $0.id == id }) } ?? .iphone16Pro
        let secFinish = m.secondaryFinishID.flatMap { id in secDevice.finishes.first(where: { $0.id == id }) } ?? secDevice.finishes[0]
        sceneState.secondaryDevice = secDevice
        sceneState.secondaryFinish = secFinish
        sceneState.secondaryScreenImageName = m.secondaryScreenImageName ?? "Pantalla de ejemplo"
        sceneState.secondaryScreenImage = loadAsset(m.secondaryScreenAssetFilename) ?? ScreenTextureProvider.makeSampleScreenImage(for: secDevice)
        sceneState.customBackground = m.customBackground ?? CustomBackgroundConfig()
        sceneState.backgroundImage = loadAsset(m.backgroundAssetFilename)
        sceneState.backgroundImageName = m.backgroundImageName ?? "Sin imagen"
        sceneState.isPlayingAnimation = false
        sceneState.animationProgress = 0.0
        sceneState.geometryRevision += 1
        sceneState.materialRevision += 1
        sceneState.lightingRevision += 1
        sceneState.stageRevision += 1

        // 2. Restore Store Project state
        let sp = manifest.storeProject
        storeProject.activeTheme = sp.activeTheme
        storeProject.targetStore = sp.targetStore
        storeProject.selectedExportTargets = Set(sp.selectedExportTargets)
        storeProject.exportPrefix = sp.exportPrefix
        storeProject.includePrefixInFilenames = sp.includePrefixInFilenames
        storeProject.languages = sp.languages.isEmpty ? [.spanish] : sp.languages
        storeProject.activeLanguageCode = sp.activeLanguageCode
        storeProject.selectedExportLanguages = Set(sp.selectedExportLanguages.isEmpty ? [storeProject.defaultLanguageCode] : sp.selectedExportLanguages)

        let loadedSlides: [StoreSlide] = sp.slides.map { dto in
            let dev = DeviceSpec.catalog.first(where: { $0.id == dto.deviceID }) ?? .iphone16Pro
            let fin = dev.finishes.first(where: { $0.id == dto.finishID }) ?? dev.finishes[0]
            var locImgs: [String: CGImage] = [:]
            for (lang, fname) in dto.localizedScreenAssetFilenames {
                if let img = loadAsset(fname) {
                    locImgs[lang] = img
                }
            }
            return StoreSlide(
                id: dto.id,
                eyebrow: dto.eyebrow,
                headline: dto.headline,
                subtitle: dto.subtitle,
                localizedCopy: dto.localizedCopy,
                layout: dto.layout,
                textAlignment: dto.textAlignment,
                fontFamily: dto.fontFamily,
                headlineScale: dto.headlineScale,
                useGradient: dto.useGradient,
                backgroundColor1: dto.backgroundColor1,
                backgroundColor2: dto.backgroundColor2,
                textColor: dto.textColor,
                accentColor: dto.accentColor,
                backdropMotif: dto.backdropMotif,
                frameStyle: dto.frameStyle,
                clayColor: dto.clayColor,
                deviceSpec: dev,
                finish: fin,
                cameraPose: dto.cameraPose,
                deviceScale: dto.deviceScale,
                deviceOffsetX: dto.deviceOffsetX,
                deviceOffsetY: dto.deviceOffsetY,
                showShadow: dto.showShadow,
                glassReflection: dto.glassReflection,
                glassReflectionStrength: dto.glassReflectionStrength,
                lightingPreset: dto.lightingPreset,
                lightIntensity: dto.lightIntensity,
                screenContentMode: dto.screenContentMode,
                screenImage: loadAsset(dto.screenAssetFilename) ?? ScreenTextureProvider.makeSampleScreenImage(for: dev),
                screenImageName: dto.screenImageName,
                localizedScreenImages: locImgs,
                localizedScreenImageNames: dto.localizedScreenImageNames,
                renderRevision: 1,
                visualRevision: 1
            )
        }

        if !loadedSlides.isEmpty {
            storeProject.slides = loadedSlides
            storeProject.selectedSlideID = loadedSlides.contains(where: { $0.id == sp.selectedSlideID })
                ? sp.selectedSlideID
                : loadedSlides[0].id
        }
        storeProject.cachedDeviceRenders.removeAll()
        storeProject.cachedRenderRevisions.removeAll()

        // 3. Restore Collector queue if present
        if let collector {
            if let cDTO = manifest.collector {
                collector.selectedTemplateID = cDTO.selectedTemplateID
                collector.replaceExistingSlides = cDTO.replaceExistingSlides
                collector.defaultEntryMode = cDTO.defaultEntryMode
                let restoredItems: [CollectedCaptureItem] = cDTO.items.compactMap { itemDTO in
                    guard let img = loadAsset(itemDTO.assetFilename) else { return nil }
                    let spec = DeviceSpec.catalog.first(where: { $0.id == itemDTO.suggestedDeviceID }) ?? .iphone16Pro
                    return CollectedCaptureItem(
                        id: itemDTO.id,
                        image: img,
                        sourceName: itemDTO.sourceName,
                        platform: itemDTO.platform,
                        suggestedDevice: spec,
                        capturedAt: itemDTO.capturedAt,
                        entryMode: itemDTO.entryMode,
                        note: itemDTO.note,
                        eyebrow: itemDTO.eyebrow,
                        headline: itemDTO.headline,
                        subtitle: itemDTO.subtitle
                    )
                }
                collector.items = restoredItems
                collector.selectedItemID = restoredItems.first?.id
            } else {
                collector.items = []
                collector.selectedItemID = nil
            }
        }

        let name = packageURL.lastPathComponent
        sceneState.statusMessage = "Proyecto abierto: \(name)"
        storeProject.statusMessage = "Proyecto abierto: \(name)"
        collector?.statusMessage = "Proyecto abierto: \(name)"

        return manifest.workspaceMode
    }
}
