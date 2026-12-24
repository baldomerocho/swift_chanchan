import CoreGraphics
import Foundation

enum CLIToolError: LocalizedError {
    case missingParameter(String)
    case invalidParameter(String, String)
    case unknownTool(String)
    case itemNotFound(String)

    var errorDescription: String? {
        switch self {
        case .missingParameter(let name):
            return "Falta el parámetro obligatorio '\(name)'."
        case .invalidParameter(let name, let detail):
            return "Parámetro '\(name)' inválido: \(detail)"
        case .unknownTool(let name):
            return "Herramienta desconocida: '\(name)'."
        case .itemNotFound(let detail):
            return "Elemento no encontrado: \(detail)"
        }
    }
}

/// Core automation engine shared between `chanchan-cli` subcommands and the JSON-RPC 2.0 MCP Server.
/// Operates directly on `.chan` projects, connected iOS/Android devices, 3D RealityKit rendering,
/// Collector Mode notes/ordering, and Store batch export.
@MainActor
final class ChanchanToolEngine {
    private let renderer = OffscreenRenderer()
    private let videoExporter = VideoExporter()
    private let compositor = StoreSlideCompositor()
    private let templateLibrary = TemplateLibrary()

    func execute(tool name: String, arguments args: [String: Any]) async throws -> [String: Any] {
        switch name {
        case "devices_list":
            return await handleDevicesList()
        case "device_capture":
            return try await handleDeviceCapture(args)
        case "project_create":
            return try handleProjectCreate(args)
        case "project_inspect":
            return try handleProjectInspect(args)
        case "mockup3d_configure":
            return try await handleMockup3DConfigure(args)
        case "mockup3d_render":
            return try await handleMockup3DRender(args)
        case "mockup3d_render_video":
            return try await handleMockup3DRenderVideo(args)
        case "collector_add_capture":
            return try await handleCollectorAddCapture(args)
        case "collector_update_item":
            return try handleCollectorUpdateItem(args)
        case "collector_reorder":
            return try handleCollectorReorder(args)
        case "collector_generate_slides":
            return try handleCollectorGenerateSlides(args)
        case "store_add_language":
            return try handleStoreAddLanguage(args)
        case "store_update_slide":
            return try handleStoreUpdateSlide(args)
        case "store_apply_theme":
            return try handleStoreApplyTheme(args)
        case "store_export_batch":
            return try await handleStoreExportBatch(args)
        default:
            throw CLIToolError.unknownTool(name)
        }
    }

    // MARK: - 1. Devices & Live Capture

    private func handleDevicesList() async -> [String: Any] {
        let devices = await DeviceCaptureBridge.discoverConnectedDevices()
        let list: [[String: Any]] = devices.map { d in
            [
                "id": d.id,
                "name": d.name,
                "platform": d.platform.rawValue,
                "source": d.source.rawValue,
                "subtitle": d.subtitle,
                "suggestedDeviceId": d.suggestedSpec.id
            ]
        }
        return [
            "count": list.count,
            "devices": list
        ]
    }

    private func handleDeviceCapture(_ args: [String: Any]) async throws -> [String: Any] {
        let devices = await DeviceCaptureBridge.discoverConnectedDevices()
        guard !devices.isEmpty else {
            throw CLIToolError.itemNotFound("No hay ningún iPhone USB, Simulador iOS ni dispositivo Android ADB conectado.")
        }

        let selected: ConnectedMobileDevice
        if let requestedID = stringArg(args, "deviceId"), !requestedID.isEmpty {
            guard let match = devices.first(where: { $0.id == requestedID || $0.name.localizedCaseInsensitiveContains(requestedID) }) else {
                throw CLIToolError.itemNotFound("Dispositivo '\(requestedID)' no encontrado.")
            }
            selected = match
        } else if let platformStr = stringArg(args, "platform")?.lowercased() {
            guard let match = devices.first(where: { $0.platform.rawValue.lowercased() == platformStr }) else {
                throw CLIToolError.itemNotFound("No hay dispositivos conectados para plataforma '\(platformStr)'.")
            }
            selected = match
        } else {
            selected = devices[0]
        }

        let image = try await DeviceCaptureBridge.captureScreenshot(from: selected)
        let format = parseImageFormat(stringArg(args, "format")) ?? .png
        let quality = doubleArg(args, "quality") ?? 0.92

        var savedPath: String?
        if let outPath = stringArg(args, "outputPath"), !outPath.isEmpty {
            let outURL = URL(fileURLWithPath: expandPath(outPath))
            try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try ImageOutputEncoder.encode(image, format: format, quality: quality)
            try data.write(to: outURL, options: .atomic)
            savedPath = outURL.path
        }

        var collectorItemID: String?
        if let projectPath = stringArg(args, "projectPath"), !projectPath.isEmpty {
            let ctx = try loadContext(from: projectPath)
            let target = stringArg(args, "assignTo") ?? "collector"
            let sourceName = stringArg(args, "sourceName") ?? "\(selected.name) (MCP)"

            if target == "mockup3d" {
                ctx.scene.setScreenImage(image, name: sourceName)
            } else {
                ctx.collector.appendCapturedImage(
                    image,
                    sourceName: sourceName,
                    platform: selected.platform,
                    suggestedDevice: selected.suggestedSpec
                )
                if let note = stringArg(args, "note") {
                    ctx.collector.updateSelectedItem {
                        $0.note = note
                        $0.entryMode = .simpleNote
                    }
                }
                collectorItemID = ctx.collector.selectedItemID?.uuidString
            }
            try saveContext(ctx)
        }

        var result: [String: Any] = [
            "device": selected.name,
            "platform": selected.platform.rawValue,
            "width": image.width,
            "height": image.height
        ]
        if let savedPath { result["outputPath"] = savedPath }
        if let collectorItemID { result["collectorItemId"] = collectorItemID }
        return result
    }

    // MARK: - 2. Project Lifecycle & Inspection

    private func handleProjectCreate(_ args: [String: Any]) throws -> [String: Any] {
        let projectPath = try requireString(args, "projectPath")
        var url = URL(fileURLWithPath: expandPath(projectPath))
        if url.pathExtension.lowercased() != "chan" {
            url.appendPathExtension("chan")
        }

        let scene = MockupSceneState()
        let store = StoreProjectState()
        let collector = CaptureCollectorState()

        if let prefix = stringArg(args, "prefix"), !prefix.isEmpty {
            store.exportPrefix = prefix
        }
        if let themeStr = stringArg(args, "theme"), let theme = StoreDesignTheme(rawValue: themeStr) {
            store.applyTheme(theme)
        }
        if let langCodes = args["languages"] as? [String] {
            for code in langCodes {
                let lang = StoreLanguage.catalog.first(where: { $0.code.lowercased() == code.lowercased() })
                    ?? StoreLanguage(code: code.lowercased(), name: code.uppercased())
                store.addLanguage(lang)
            }
            if let first = langCodes.first {
                store.activeLanguageCode = first.lowercased()
            }
        }

        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try ChanProjectIO.save(
            workspaceMode: .storeScreenshots,
            sceneState: scene,
            storeProject: store,
            collector: collector,
            to: url
        )

        return [
            "created": true,
            "projectPath": url.path,
            "slidesCount": store.slides.count,
            "languages": store.languages.map(\.code)
        ]
    }

    private func handleProjectInspect(_ args: [String: Any]) throws -> [String: Any] {
        let projectPath = try requireString(args, "projectPath")
        let ctx = try loadContext(from: projectPath)
        let assetsDir = ctx.url.appendingPathComponent("assets", isDirectory: true)

        let collectorList: [[String: Any]] = ctx.collector.items.enumerated().map { idx, item in
            let assetPath = assetsDir.appendingPathComponent("collector_\(item.id.uuidString).png").path
            return [
                "index": idx,
                "id": item.id.uuidString,
                "sourceName": item.sourceName,
                "platform": item.platform.rawValue,
                "suggestedDeviceId": item.suggestedDevice.id,
                "entryMode": item.entryMode.rawValue,
                "note": item.note,
                "eyebrow": item.eyebrow,
                "headline": item.headline,
                "subtitle": item.subtitle,
                "imageWidth": item.image.width,
                "imageHeight": item.image.height,
                "imagePath": assetPath
            ]
        }

        let slidesList: [[String: Any]] = ctx.store.slides.enumerated().map { idx, slide in
            var copyByLang: [String: [String: String]] = [:]
            for lang in ctx.store.languages {
                let c = slide.copy(for: lang.code)
                copyByLang[lang.code] = [
                    "eyebrow": c.eyebrow,
                    "headline": c.headline,
                    "subtitle": c.subtitle
                ]
            }
            return [
                "index": idx,
                "id": slide.id.uuidString,
                "layout": slide.layout.rawValue,
                "fontFamily": slide.fontFamily.rawValue,
                "backdropMotif": slide.backdropMotif.rawValue,
                "frameStyle": slide.frameStyle.rawValue,
                "deviceId": slide.deviceSpec.id,
                "finishId": slide.finish.id,
                "deviceScale": slide.deviceScale,
                "deviceOffsetX": slide.deviceOffsetX,
                "deviceOffsetY": slide.deviceOffsetY,
                "cameraPose": poseDict(slide.cameraPose),
                "screenImageName": slide.screenImageName,
                "localizedCopy": copyByLang
            ]
        }

        return [
            "projectPath": ctx.url.path,
            "workspaceMode": ctx.mode.rawValue,
            "mockup3D": [
                "sceneComposition": ctx.scene.sceneComposition.rawValue,
                "deviceId": ctx.scene.selectedDevice.id,
                "finishId": ctx.scene.selectedFinish.id,
                "secondaryDeviceId": ctx.scene.secondaryDevice.id,
                "secondaryFinishId": ctx.scene.secondaryFinish.id,
                "screenImageName": ctx.scene.screenImageName,
                "secondaryScreenImageName": ctx.scene.secondaryScreenImageName,
                "screenVideoPath": ctx.scene.screenVideoURL?.path as Any? ?? NSNull(),
                "cameraPose": poseDict(ctx.scene.cameraPose),
                "lightingPreset": ctx.scene.lightingPreset.rawValue,
                "lightIntensity": ctx.scene.lightIntensity,
                "environmentRotation": ctx.scene.environmentRotation,
                "glassReflectionEnabled": ctx.scene.glassReflectionEnabled,
                "glassReflectionStrength": ctx.scene.glassReflectionStrength,
                "showShadow": ctx.scene.showShadow,
                "viewportBackground": ctx.scene.viewportBackground.rawValue,
                "exportPreset": ctx.scene.exportPreset.rawValue,
                "animation": animationDict(ctx.scene.animation),
                "textOverlay": textOverlayDict(ctx.scene.textOverlay)
            ],
            "collector": [
                "count": collectorList.count,
                "selectedTemplateId": ctx.collector.selectedTemplateID,
                "replaceExistingSlides": ctx.collector.replaceExistingSlides,
                "items": collectorList
            ],
            "storeProject": [
                "activeTheme": ctx.store.activeTheme.rawValue,
                "targetStore": ctx.store.targetStore.rawValue,
                "exportPrefix": ctx.store.exportPrefix,
                "includePrefixInFilenames": ctx.store.includePrefixInFilenames,
                "languages": ctx.store.languages.map { ["code": $0.code, "name": $0.name] },
                "activeLanguageCode": ctx.store.activeLanguageCode,
                "slidesCount": slidesList.count,
                "slides": slidesList
            ],
            "catalog": [
                "devices": DeviceSpec.catalog.map { ["id": $0.id, "name": $0.name, "platform": $0.platform.rawValue, "finishes": $0.finishes.map(\.id)] },
                "templates": templateLibrary.allTemplates.map { ["id": $0.id, "name": $0.name, "category": $0.category] },
                "themes": StoreDesignTheme.allCases.map(\.rawValue),
                "storePresets": StorePlatformPreset.allCases.map(\.rawValue),
                "exportFormats": ExportImageFormat.allCases.map(\.rawValue),
                "animationPresets": AnimationMotionPreset.allCases.map(\.rawValue),
                "animationCurves": AnimationEasingCurve.allCases.map(\.rawValue),
                "videoCodecs": VideoExportCodec.allCases.map(\.rawValue),
                "videoResolutions": VideoExportResolution.allCases.map(\.rawValue)
            ]
        ]
    }

    // MARK: - 3. 3D Mockup Configuration & Rendering (All Axes + Formats)

    private func handleMockup3DConfigure(_ args: [String: Any]) async throws -> [String: Any] {
        let projectPath = try requireString(args, "projectPath")
        let ctx = try loadContext(from: projectPath)
        try await applyMockup3DArgs(args, to: ctx.scene)
        try saveContext(ctx)

        var res: [String: Any] = [
            "updated": true,
            "projectPath": ctx.url.path,
            "sceneComposition": ctx.scene.sceneComposition.rawValue,
            "deviceId": ctx.scene.selectedDevice.id,
            "finishId": ctx.scene.selectedFinish.id,
            "secondaryDeviceId": ctx.scene.secondaryDevice.id,
            "secondaryFinishId": ctx.scene.secondaryFinish.id,
            "cameraPose": poseDict(ctx.scene.cameraPose),
            "lightingPreset": ctx.scene.lightingPreset.rawValue,
            "environmentRotation": ctx.scene.environmentRotation,
            "viewportBackground": ctx.scene.viewportBackground.rawValue,
            "stagePreset": ctx.scene.stagePreset.rawValue,
            "stageMaterial": ctx.scene.stageMaterial.rawValue,
            "stageReflectionEnabled": ctx.scene.stageReflectionEnabled,
            "stageReliefEnabled": ctx.scene.stageReliefEnabled,
            "exportPreset": ctx.scene.exportPreset.rawValue,
            "screenImageName": ctx.scene.screenImageName,
            "animation": animationDict(ctx.scene.animation),
            "textOverlay": textOverlayDict(ctx.scene.textOverlay)
        ]
        if let vp = ctx.scene.screenVideoURL?.path {
            res["screenVideoPath"] = vp
        }
        return res
    }

    private func handleMockup3DRender(_ args: [String: Any]) async throws -> [String: Any] {
        let outputPath = try requireString(args, "outputPath")
        let scene: MockupSceneState

        if let projectPath = stringArg(args, "projectPath"), !projectPath.isEmpty {
            let ctx = try loadContext(from: projectPath)
            scene = ctx.scene
        } else {
            scene = MockupSceneState()
        }

        // Apply any per-render overrides (all camera/object rotation axes, screen image/video, device, lighting, etc.)
        try await applyMockup3DArgs(args, to: scene)

        let width = intArg(args, "width") ?? scene.exportPreset.width
        let height = intArg(args, "height") ?? scene.exportPreset.height
        let background = parseBackground(stringArg(args, "background")) ?? scene.viewportBackground
        let format = parseImageFormat(stringArg(args, "format")) ?? .png
        let quality = doubleArg(args, "quality") ?? 0.92

        let image = try await renderer.renderImage(
            state: scene,
            width: max(64, min(width, 4096)),
            height: max(64, min(height, 4096)),
            background: background
        )
        let data = try ImageOutputEncoder.encode(image, format: format, quality: quality)

        let outURL = URL(fileURLWithPath: expandPath(outputPath))
        try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: outURL, options: .atomic)

        return [
            "rendered": true,
            "outputPath": outURL.path,
            "width": image.width,
            "height": image.height,
            "format": format.rawValue,
            "bytes": data.count,
            "deviceId": scene.selectedDevice.id,
            "cameraPose": poseDict(scene.cameraPose)
        ]
    }

    private func handleMockup3DRenderVideo(_ args: [String: Any]) async throws -> [String: Any] {
        let outputPath = try requireString(args, "outputPath")
        let scene: MockupSceneState

        if let projectPath = stringArg(args, "projectPath"), !projectPath.isEmpty {
            let ctx = try loadContext(from: projectPath)
            scene = ctx.scene
        } else {
            scene = MockupSceneState()
        }

        try await applyMockup3DArgs(args, to: scene)

        let codec: VideoExportCodec
        if let codecStr = stringArg(args, "codec") {
            guard let parsed = VideoExportCodec(rawValue: codecStr) else {
                throw CLIToolError.invalidParameter("codec", "Opciones: \(VideoExportCodec.allCases.map(\.rawValue).joined(separator: ", "))")
            }
            codec = parsed
        } else if outputPath.lowercased().hasSuffix(".mov") {
            codec = .proRes4444Alpha
        } else if outputPath.lowercased().hasSuffix(".gif") {
            codec = .animatedGIF
        } else {
            codec = .h264MP4
        }

        let resolution: VideoExportResolution
        if let resStr = stringArg(args, "resolution"), let parsed = VideoExportResolution(rawValue: resStr) {
            resolution = parsed
        } else {
            resolution = .hd1080p
        }

        let width = max(64, min(intArg(args, "width") ?? resolution.width, 3840))
        let height = max(64, min(intArg(args, "height") ?? resolution.height, 3840))

        let defaultBg: ViewportBackgroundStyle = codec.supportsAlpha ? .transparent : scene.viewportBackground
        let background = parseBackground(stringArg(args, "background")) ?? defaultBg

        let outURL = URL(fileURLWithPath: expandPath(outputPath))
        let request = VideoExporter.ExportRequest(
            deviceSpec: scene.selectedDevice,
            finish: scene.selectedFinish,
            customUSDZURL: scene.customUSDZURL,
            screenImage: scene.screenImage,
            screenVideoURL: scene.screenVideoURL,
            screenContentMode: scene.screenContentMode,
            glassReflectionEnabled: scene.glassReflectionEnabled,
            glassReflectionStrength: scene.glassReflectionStrength,
            lightingPreset: scene.lightingPreset,
            lightIntensity: scene.lightIntensity,
            environmentRotation: scene.environmentRotation,
            showShadow: scene.showShadow,
            composition: scene.sceneComposition,
            secondaryDeviceSpec: scene.secondaryDevice,
            secondaryFinish: scene.secondaryFinish,
            secondaryScreenImage: scene.secondaryScreenImage,
            background: background,
            customBackground: scene.customBackground,
            backgroundImage: scene.backgroundImage,
            stagePreset: scene.stagePreset,
            stageMaterial: scene.stageMaterial,
            stageReflectionEnabled: scene.stageReflectionEnabled,
            stageReliefEnabled: scene.stageReliefEnabled,
            animation: scene.animation,
            textOverlay: scene.textOverlay,
            codec: codec,
            width: width,
            height: height
        )

        let renderedFrames = try await videoExporter.exportVideo(request: request, to: outURL) { _, _ in }
        let attrs = try? FileManager.default.attributesOfItem(atPath: outURL.path)
        let bytes = (attrs?[.size] as? NSNumber)?.int64Value ?? 0

        return [
            "rendered": true,
            "outputPath": outURL.path,
            "width": (width / 2) * 2,
            "height": (height / 2) * 2,
            "codec": codec.rawValue,
            "supportsAlpha": codec.supportsAlpha && background.isTransparent,
            "frames": renderedFrames,
            "fps": scene.animation.fps,
            "duration": scene.animation.duration,
            "bytes": bytes,
            "deviceId": scene.selectedDevice.id,
            "animation": animationDict(scene.animation)
        ]
    }

    private func applyMockup3DArgs(_ args: [String: Any], to scene: MockupSceneState) async throws {
        if let compStr = stringArg(args, "sceneComposition") {
            guard let comp = SceneCompositionPreset(rawValue: compStr) else {
                throw CLIToolError.invalidParameter("sceneComposition", "Opciones: \(SceneCompositionPreset.allCases.map(\.rawValue).joined(separator: ", "))")
            }
            scene.selectComposition(comp)
        }

        if let deviceId = stringArg(args, "deviceId") {
            guard let spec = DeviceSpec.catalog.first(where: { $0.id == deviceId }) else {
                throw CLIToolError.invalidParameter("deviceId", "Opciones: \(DeviceSpec.catalog.map(\.id).joined(separator: ", "))")
            }
            scene.selectDevice(spec)
        }

        if let finishId = stringArg(args, "finishId") {
            if let finish = scene.selectedDevice.finishes.first(where: { $0.id == finishId }) {
                scene.selectFinish(finish)
            }
        }

        if let secDeviceId = stringArg(args, "secondaryDeviceId") {
            guard let spec = DeviceSpec.catalog.first(where: { $0.id == secDeviceId }) else {
                throw CLIToolError.invalidParameter("secondaryDeviceId", "Opciones: \(DeviceSpec.catalog.map(\.id).joined(separator: ", "))")
            }
            scene.selectSecondaryDevice(spec)
        }

        if let secFinishId = stringArg(args, "secondaryFinishId") {
            if let finish = scene.secondaryDevice.finishes.first(where: { $0.id == secFinishId }) {
                scene.selectSecondaryFinish(finish)
            }
        }

        if let secScreenPath = stringArg(args, "secondaryScreenImagePath"), !secScreenPath.isEmpty {
            let url = URL(fileURLWithPath: expandPath(secScreenPath))
            let cg = try ScreenTextureProvider.loadCGImage(from: url)
            scene.setSecondaryScreenImage(cg, name: url.lastPathComponent)
        }

        if let usdzPath = stringArg(args, "customUSDZPath"), !usdzPath.isEmpty {
            scene.setCustomUSDZ(URL(fileURLWithPath: expandPath(usdzPath)))
        }

        if let screenPath = stringArg(args, "screenImagePath"), !screenPath.isEmpty {
            let url = URL(fileURLWithPath: expandPath(screenPath))
            let cg = try ScreenTextureProvider.loadCGImage(from: url)
            scene.setScreenImage(cg, name: url.lastPathComponent)
        }

        if let videoPath = stringArg(args, "screenVideoPath"), !videoPath.isEmpty {
            let url = URL(fileURLWithPath: expandPath(videoPath))
            guard FileManager.default.fileExists(atPath: url.path) else {
                throw CLIToolError.itemNotFound("No se encontró el video: \(url.path)")
            }
            let sampleTime = doubleArg(args, "videoTime") ?? 0.0
            let thumb = try? await ScreenTextureProvider.extractVideoFrame(from: url, atSeconds: sampleTime)
            scene.setScreenVideo(url, thumbnail: thumb)
        }

        if let presetStr = stringArg(args, "cameraPreset"), let preset = CameraPreset(rawValue: presetStr) {
            scene.apply(preset: preset)
        }

        // Full 3D axis rotation & framing controls (yaw / pitch / roll / distance / fov / panX / panY)
        if let yaw = floatArg(args, "yaw") { scene.cameraPose.yaw = yaw }
        if let pitch = floatArg(args, "pitch") { scene.cameraPose.pitch = max(-85, min(85, pitch)) }
        if let roll = floatArg(args, "roll") { scene.cameraPose.roll = roll }
        if let distance = floatArg(args, "distance") { scene.cameraPose.distance = max(0.18, min(1.2, distance)) }
        if let fov = floatArg(args, "fov") { scene.cameraPose.fov = max(14, min(75, fov)) }
        if let panX = floatArg(args, "panX") { scene.cameraPose.panX = max(-0.35, min(0.35, panX)) }
        if let panY = floatArg(args, "panY") { scene.cameraPose.panY = max(-0.35, min(0.35, panY)) }
        if let panZ = floatArg(args, "panZ") { scene.cameraPose.panZ = max(-0.35, min(0.35, panZ)) }

        if let lightingStr = stringArg(args, "lightingPreset"), let lp = StudioLightingPreset(rawValue: lightingStr) {
            scene.updateLighting(preset: lp)
        }
        if let intensity = floatArg(args, "lightIntensity") {
            scene.lightIntensity = max(0.2, min(2.5, intensity))
        }
        if let envRot = floatArg(args, "environmentRotation") {
            var norm = envRot.truncatingRemainder(dividingBy: 360)
            if norm < 0 { norm += 360 }
            scene.environmentRotation = norm
        }
        if let reflectOn = boolArg(args, "glassReflectionEnabled") {
            scene.glassReflectionEnabled = reflectOn
        }
        if let reflectStrength = floatArg(args, "glassReflectionStrength") {
            scene.glassReflectionStrength = max(0, min(1, reflectStrength))
        }
        if let shadow = boolArg(args, "showShadow") {
            scene.showShadow = shadow
        }
        if let modeStr = stringArg(args, "screenContentMode"), let cm = ScreenContentMode(rawValue: modeStr) {
            scene.screenContentMode = cm
        }
        if let bg = parseBackground(stringArg(args, "background")) {
            scene.viewportBackground = bg
        }
        if let stageStr = stringArg(args, "stagePreset") {
            guard let sp = StudioStagePreset(rawValue: stageStr) else {
                throw CLIToolError.invalidParameter("stagePreset", "Opciones: \(StudioStagePreset.allCases.map(\.rawValue).joined(separator: ", "))")
            }
            scene.selectStage(sp)
        }
        if let matStr = stringArg(args, "stageMaterial") {
            guard let sm = StudioStoneMaterial(rawValue: matStr) else {
                throw CLIToolError.invalidParameter("stageMaterial", "Opciones: \(StudioStoneMaterial.allCases.map(\.rawValue).joined(separator: ", "))")
            }
            scene.selectStageMaterial(sm)
        }
        if let stageRef = boolArg(args, "stageReflectionEnabled") {
            scene.setStageReflectionEnabled(stageRef)
        }
        if let stageRel = boolArg(args, "stageReliefEnabled") {
            scene.setStageReliefEnabled(stageRel)
        }
        if let hex1 = stringArg(args, "customBgColor1"), let c1 = parseHexColor(hex1) {
            scene.customBackground.color1 = c1
        }
        if let hex2 = stringArg(args, "customBgColor2"), let c2 = parseHexColor(hex2) {
            scene.customBackground.color2 = c2
        }
        if let ang = doubleArg(args, "customBgAngle") {
            scene.customBackground.gradientAngleDegrees = ang
        }
        if let blur = doubleArg(args, "backgroundBlur") {
            scene.customBackground.imageBlurRadius = max(0, min(60, blur))
        }
        if let bgImgPath = stringArg(args, "backgroundImagePath"), !bgImgPath.isEmpty {
            let url = URL(fileURLWithPath: expandPath(bgImgPath))
            let cg = try ScreenTextureProvider.loadCGImage(from: url)
            scene.setBackgroundImage(cg, name: url.lastPathComponent)
        }
        if let epStr = stringArg(args, "exportPreset"), let ep = ExportResolutionPreset(rawValue: epStr) {
            scene.exportPreset = ep
        }

        // 3D Animation configuration (presets, keyframes, curves, duration, fps, loop)
        if let animPresetStr = stringArg(args, "animationPreset") {
            guard let preset = AnimationMotionPreset(rawValue: animPresetStr) else {
                throw CLIToolError.invalidParameter("animationPreset", "Opciones: \(AnimationMotionPreset.allCases.map(\.rawValue).joined(separator: ", "))")
            }
            scene.applyAnimationPreset(preset)
        }
        if let startDict = args["startPose"] as? [String: Any] {
            scene.animation.startPose = applyPoseDict(startDict, base: scene.animation.startPose)
            scene.animation.activePreset = nil
        }
        if let endDict = args["endPose"] as? [String: Any] {
            scene.animation.endPose = applyPoseDict(endDict, base: scene.animation.endPose)
            scene.animation.activePreset = nil
        }
        if let easingStr = stringArg(args, "easing") {
            guard let easing = AnimationEasingCurve(rawValue: easingStr) else {
                throw CLIToolError.invalidParameter("easing", "Opciones: \(AnimationEasingCurve.allCases.map(\.rawValue).joined(separator: ", "))")
            }
            scene.animation.easing = easing
        }
        if let dur = doubleArg(args, "duration") {
            scene.animation.duration = max(0.5, min(20.0, dur))
        }
        if let fps = intArg(args, "fps") {
            scene.animation.fps = max(15, min(60, fps))
        }
        if let pp = boolArg(args, "pingPong") {
            scene.animation.pingPong = pp
        }
        if let kfArray = args["keyframes"] as? [[String: Any]], kfArray.count >= 2 {
            var parsed: [AnimationKeyframe] = []
            for (idx, item) in kfArray.enumerated() {
                let defaultT = kfArray.count > 1 ? Double(idx) / Double(kfArray.count - 1) : 0.0
                let t = max(0.0, min(1.0, doubleArg(item, "time") ?? defaultT))
                let pose = applyPoseDict(item, base: scene.cameraPose)
                let label = stringArg(item, "label") ?? String(format: "%.1fs", t * scene.animation.duration)
                parsed.append(AnimationKeyframe(time: t, pose: pose, label: label))
            }
            parsed.sort { $0.time < $1.time }
            scene.animation.waypoints = parsed
            scene.animation.startPose = parsed.first!.pose
            scene.animation.endPose = parsed.last!.pose
            scene.animation.activePreset = nil
        }

        // Animated Video Text Overlay configuration
        if let ovDict = args["textOverlay"] as? [String: Any] {
            var ov = scene.textOverlay
            if let e = stringArg(ovDict, "eyebrow") { ov.eyebrow = e }
            if let h = stringArg(ovDict, "headline") { ov.headline = h }
            if let s = stringArg(ovDict, "subtitle") { ov.subtitle = s }
            if let posStr = stringArg(ovDict, "position"), let pos = VideoOverlayPosition(rawValue: posStr) {
                ov.position = pos
            }
            if let animStr = stringArg(ovDict, "animation"), let anim = VideoOverlayAnimation(rawValue: animStr) {
                ov.animation = anim
            }
            if let fontStr = stringArg(ovDict, "fontFamily"), let font = StoreFontFamily(rawValue: fontStr) {
                ov.fontFamily = font
            }
            if let scale = doubleArg(ovDict, "headlineScale") {
                ov.headlineScale = max(0.6, min(1.5, scale))
            }
            if let appear = doubleArg(ovDict, "appearAt") {
                ov.appearAt = max(0.0, min(0.90, appear))
            }
            if let disappear = doubleArg(ovDict, "disappearAt") {
                ov.disappearAt = max(0.15, min(1.0, disappear))
            }
            if let hex = stringArg(ovDict, "textColor"), let c = parseHexColor(hex) {
                ov.textColor = c
            }
            if let hex = stringArg(ovDict, "accentColor"), let c = parseHexColor(hex) {
                ov.accentColor = c
            }
            if let enabled = boolArg(ovDict, "isEnabled") {
                ov.isEnabled = enabled
            } else if stringArg(ovDict, "headline") != nil || stringArg(ovDict, "subtitle") != nil {
                ov.isEnabled = true
            }
            scene.textOverlay = ov
        }
    }

    // MARK: - 4. Collector Mode (Agent reads user notes -> writes titles/descriptions -> defines order -> generates slides)

    private func handleCollectorAddCapture(_ args: [String: Any]) async throws -> [String: Any] {
        let projectPath = try requireString(args, "projectPath")
        let imagePath = try requireString(args, "imagePath")
        let ctx = try loadContext(from: projectPath)

        let url = URL(fileURLWithPath: expandPath(imagePath))
        let cg = try ScreenTextureProvider.loadCGImage(from: url)

        let spec = stringArg(args, "suggestedDeviceId").flatMap { id in DeviceSpec.catalog.first(where: { $0.id == id }) } ?? .iphone16Pro
        let platform: DevicePlatform
        switch stringArg(args, "platform")?.lowercased() {
        case "android": platform = .android
        case "ipados", "ipad": platform = .ipad
        case "macos", "mac": platform = .macos
        case "ios": platform = .ios
        default: platform = spec.platform
        }

        ctx.collector.appendCapturedImage(
            cg,
            sourceName: stringArg(args, "sourceName") ?? url.lastPathComponent,
            platform: platform,
            suggestedDevice: spec
        )

        ctx.collector.updateSelectedItem { item in
            if let note = stringArg(args, "note") { item.note = note }
            if let headline = stringArg(args, "headline") { item.headline = headline }
            if let subtitle = stringArg(args, "subtitle") { item.subtitle = subtitle }
            if let eyebrow = stringArg(args, "eyebrow") { item.eyebrow = eyebrow }
            if let modeStr = stringArg(args, "entryMode"), let mode = CollectorEntryMode(rawValue: modeStr) {
                item.entryMode = mode
            } else if !item.headline.isEmpty || !item.subtitle.isEmpty {
                item.entryMode = .structuredCopy
            } else if !item.note.isEmpty {
                item.entryMode = .simpleNote
            }
        }

        try saveContext(ctx)
        let added = ctx.collector.items.last!
        return [
            "added": true,
            "id": added.id.uuidString,
            "index": ctx.collector.items.count - 1,
            "totalItems": ctx.collector.items.count
        ]
    }

    private func handleCollectorUpdateItem(_ args: [String: Any]) throws -> [String: Any] {
        let projectPath = try requireString(args, "projectPath")
        let ctx = try loadContext(from: projectPath)

        let idx = try resolveCollectorIndex(args, in: ctx.collector)

        if let headline = stringArg(args, "headline") { ctx.collector.items[idx].headline = headline }
        if let subtitle = stringArg(args, "subtitle") { ctx.collector.items[idx].subtitle = subtitle }
        if let eyebrow = stringArg(args, "eyebrow") { ctx.collector.items[idx].eyebrow = eyebrow }
        if let note = stringArg(args, "note") { ctx.collector.items[idx].note = note }
        if let modeStr = stringArg(args, "entryMode"), let mode = CollectorEntryMode(rawValue: modeStr) {
            ctx.collector.items[idx].entryMode = mode
        } else if stringArg(args, "headline") != nil || stringArg(args, "subtitle") != nil {
            // Automatically switch to structuredCopy when an agent authors title/description from a user note
            ctx.collector.items[idx].entryMode = .structuredCopy
        }
        if let devId = stringArg(args, "suggestedDeviceId"),
           let spec = DeviceSpec.catalog.first(where: { $0.id == devId }) {
            ctx.collector.items[idx].suggestedDevice = spec
            ctx.collector.items[idx].platform = spec.platform
        }
        if let newImgPath = stringArg(args, "imagePath"), !newImgPath.isEmpty {
            let url = URL(fileURLWithPath: expandPath(newImgPath))
            ctx.collector.items[idx].image = try ScreenTextureProvider.loadCGImage(from: url)
            ctx.collector.items[idx].sourceName = url.lastPathComponent
        }

        try saveContext(ctx)
        let updated = ctx.collector.items[idx]
        return [
            "updated": true,
            "index": idx,
            "id": updated.id.uuidString,
            "entryMode": updated.entryMode.rawValue,
            "headline": updated.headline,
            "subtitle": updated.subtitle,
            "eyebrow": updated.eyebrow,
            "note": updated.note
        ]
    }

    private func handleCollectorReorder(_ args: [String: Any]) throws -> [String: Any] {
        let projectPath = try requireString(args, "projectPath")
        let ctx = try loadContext(from: projectPath)

        var newOrder: [CollectedCaptureItem] = []

        if let orderedIds = args["orderedIds"] as? [String], !orderedIds.isEmpty {
            var remaining = ctx.collector.items
            for idStr in orderedIds {
                if let pos = remaining.firstIndex(where: { $0.id.uuidString.caseInsensitiveCompare(idStr) == .orderedSame }) {
                    newOrder.append(remaining.remove(at: pos))
                }
            }
            newOrder.append(contentsOf: remaining)
        } else if let orderedIndices = args["orderedIndices"] as? [Int], !orderedIndices.isEmpty {
            var used: Set<Int> = []
            for i in orderedIndices where i >= 0 && i < ctx.collector.items.count && !used.contains(i) {
                newOrder.append(ctx.collector.items[i])
                used.insert(i)
            }
            for (i, item) in ctx.collector.items.enumerated() where !used.contains(i) {
                newOrder.append(item)
            }
        } else {
            throw CLIToolError.missingParameter("orderedIds o orderedIndices")
        }

        ctx.collector.items = newOrder
        ctx.collector.selectedItemID = newOrder.first?.id
        try saveContext(ctx)

        return [
            "reordered": true,
            "order": newOrder.enumerated().map { idx, item in
                ["index": idx, "id": item.id.uuidString, "summary": item.summaryTitle]
            }
        ]
    }

    private func handleCollectorGenerateSlides(_ args: [String: Any]) throws -> [String: Any] {
        let projectPath = try requireString(args, "projectPath")
        var ctx = try loadContext(from: projectPath)
        guard !ctx.collector.items.isEmpty else {
            throw CLIToolError.itemNotFound("La cola de recolección está vacía.")
        }

        let templateID = stringArg(args, "templateId") ?? ctx.collector.selectedTemplateID
        let template = templateLibrary.allTemplates.first(where: { $0.id == templateID })
            ?? .editorialSwissLaunch

        if let replace = boolArg(args, "replaceExistingSlides") {
            ctx.collector.replaceExistingSlides = replace
        }
        ctx.collector.selectedTemplateID = template.id
        ctx.collector.generateSlides(into: ctx.store, using: template)

        if let themeStr = stringArg(args, "theme"), let theme = StoreDesignTheme(rawValue: themeStr) {
            ctx.store.applyTheme(theme)
        }

        ctx.mode = .storeScreenshots
        try saveContext(ctx)

        return [
            "generated": true,
            "templateUsed": template.name,
            "slidesCount": ctx.store.slides.count,
            "slides": ctx.store.slides.enumerated().map { idx, s in
                ["index": idx, "id": s.id.uuidString, "headline": s.headline, "subtitle": s.subtitle]
            }
        ]
    }

    // MARK: - 5. Store Multi-Language, Slide Editing & Batch Export

    private func handleStoreAddLanguage(_ args: [String: Any]) throws -> [String: Any] {
        let projectPath = try requireString(args, "projectPath")
        let code = try requireString(args, "languageCode").lowercased()
        let ctx = try loadContext(from: projectPath)

        let lang = StoreLanguage.catalog.first(where: { $0.code == code })
            ?? StoreLanguage(code: code, name: stringArg(args, "languageName") ?? code.uppercased())
        ctx.store.addLanguage(lang)
        try saveContext(ctx)

        return [
            "added": true,
            "languages": ctx.store.languages.map { ["code": $0.code, "name": $0.name] }
        ]
    }

    private func handleStoreUpdateSlide(_ args: [String: Any]) throws -> [String: Any] {
        let projectPath = try requireString(args, "projectPath")
        let ctx = try loadContext(from: projectPath)

        let idx = try resolveSlideIndex(args, in: ctx.store)
        let langCode = (stringArg(args, "language") ?? ctx.store.activeLanguageCode).lowercased()

        // Ensure language exists if provided
        if !ctx.store.languages.contains(where: { $0.code == langCode }) {
            let lang = StoreLanguage.catalog.first(where: { $0.code == langCode })
                ?? StoreLanguage(code: langCode, name: langCode.uppercased())
            ctx.store.addLanguage(lang)
        }

        let isDefault = (langCode == ctx.store.defaultLanguageCode)
        var copy = ctx.store.slides[idx].copy(for: langCode)
        var copyChanged = false
        if let h = stringArg(args, "headline") { copy.headline = h; copyChanged = true }
        if let s = stringArg(args, "subtitle") { copy.subtitle = s; copyChanged = true }
        if let e = stringArg(args, "eyebrow") { copy.eyebrow = e; copyChanged = true }
        if copyChanged {
            ctx.store.slides[idx].setCopy(copy, for: langCode, isDefaultLanguage: isDefault)
        }

        if let layoutStr = stringArg(args, "layout"), let layout = SlideLayoutTemplate(rawValue: layoutStr) {
            ctx.store.slides[idx].layout = layout
        }
        if let alignStr = stringArg(args, "textAlignment"), let align = SlideTextAlignment(rawValue: alignStr) {
            ctx.store.slides[idx].textAlignment = align
        }
        if let fontStr = stringArg(args, "fontFamily"), let font = StoreFontFamily(rawValue: fontStr) {
            ctx.store.slides[idx].fontFamily = font
        }
        if let motifStr = stringArg(args, "backdropMotif"), let motif = StoreBackdropMotif(rawValue: motifStr) {
            ctx.store.slides[idx].backdropMotif = motif
        }
        if let frameStr = stringArg(args, "frameStyle"), let frame = StoreDeviceFrameStyle(rawValue: frameStr) {
            ctx.store.slides[idx].frameStyle = frame
        }
        if let devId = stringArg(args, "deviceId"), let spec = DeviceSpec.catalog.first(where: { $0.id == devId }) {
            ctx.store.slides[idx].deviceSpec = spec
            if let firstFinish = spec.finishes.first {
                ctx.store.slides[idx].finish = firstFinish
            }
        }
        if let finId = stringArg(args, "finishId"),
           let finish = ctx.store.slides[idx].deviceSpec.finishes.first(where: { $0.id == finId }) {
            ctx.store.slides[idx].finish = finish
        }

        if let scale = doubleArg(args, "deviceScale") { ctx.store.slides[idx].deviceScale = max(0.5, min(1.8, scale)) }
        if let ox = doubleArg(args, "deviceOffsetX") { ctx.store.slides[idx].deviceOffsetX = ox }
        if let oy = doubleArg(args, "deviceOffsetY") { ctx.store.slides[idx].deviceOffsetY = oy }
        if let hs = doubleArg(args, "headlineScale") { ctx.store.slides[idx].headlineScale = max(0.6, min(1.6, hs)) }

        // 3D rotation axes per slide
        if let yaw = floatArg(args, "yaw") { ctx.store.slides[idx].cameraPose.yaw = yaw }
        if let pitch = floatArg(args, "pitch") { ctx.store.slides[idx].cameraPose.pitch = pitch }
        if let roll = floatArg(args, "roll") { ctx.store.slides[idx].cameraPose.roll = roll }
        if let dist = floatArg(args, "distance") { ctx.store.slides[idx].cameraPose.distance = dist }

        if let screenPath = stringArg(args, "screenImagePath"), !screenPath.isEmpty {
            let url = URL(fileURLWithPath: expandPath(screenPath))
            let img = try ScreenTextureProvider.loadCGImage(from: url)
            if isDefault {
                ctx.store.slides[idx].screenImage = img
                ctx.store.slides[idx].screenImageName = url.lastPathComponent
            } else {
                ctx.store.slides[idx].localizedScreenImages[langCode] = img
                ctx.store.slides[idx].localizedScreenImageNames[langCode] = url.lastPathComponent
            }
        }

        ctx.store.slides[idx].visualRevision += 1
        ctx.store.slides[idx].renderRevision += 1
        try saveContext(ctx)

        let finalCopy = ctx.store.slides[idx].copy(for: langCode)
        return [
            "updated": true,
            "index": idx,
            "id": ctx.store.slides[idx].id.uuidString,
            "language": langCode,
            "headline": finalCopy.headline,
            "subtitle": finalCopy.subtitle,
            "frameStyle": ctx.store.slides[idx].frameStyle.rawValue
        ]
    }

    private func handleStoreApplyTheme(_ args: [String: Any]) throws -> [String: Any] {
        let projectPath = try requireString(args, "projectPath")
        let themeStr = try requireString(args, "theme")
        guard let theme = StoreDesignTheme(rawValue: themeStr) else {
            throw CLIToolError.invalidParameter("theme", "Opciones: \(StoreDesignTheme.allCases.map(\.rawValue).joined(separator: ", "))")
        }
        let ctx = try loadContext(from: projectPath)
        ctx.store.applyTheme(theme)
        try saveContext(ctx)
        return [
            "applied": true,
            "theme": theme.rawValue,
            "slidesCount": ctx.store.slides.count
        ]
    }

    private func handleStoreExportBatch(_ args: [String: Any]) async throws -> [String: Any] {
        let projectPath = try requireString(args, "projectPath")
        let outputDir = try requireString(args, "outputDir")
        let ctx = try loadContext(from: projectPath)

        let presets: [StorePlatformPreset]
        if let presetNames = args["presets"] as? [String], !presetNames.isEmpty {
            presets = presetNames.compactMap { StorePlatformPreset(rawValue: $0) }
            guard !presets.isEmpty else {
                throw CLIToolError.invalidParameter("presets", "Ningún preset válido encontrado.")
            }
        } else {
            let selected = StorePlatformPreset.allCases.filter { ctx.store.selectedExportTargets.contains($0) }
            presets = selected.isEmpty ? [.appStore69, .googlePlayPhone] : selected
        }

        let languages: [String]
        if let langs = args["languages"] as? [String], !langs.isEmpty {
            languages = langs.map { $0.lowercased() }
        } else {
            let selected = ctx.store.languages.map(\.code).filter { ctx.store.selectedExportLanguages.contains($0) }
            languages = selected.isEmpty ? [ctx.store.defaultLanguageCode] : selected
        }

        let prefix = stringArg(args, "prefix") ?? ctx.store.exportPrefix
        let includePrefixInFilenames = boolArg(args, "includePrefixInFilenames") ?? ctx.store.includePrefixInFilenames
        let format = parseImageFormat(stringArg(args, "format")) ?? .png
        let quality = doubleArg(args, "quality") ?? 0.92

        let folderURL = URL(fileURLWithPath: expandPath(outputDir), isDirectory: true)
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)

        let count = try await compositor.exportBatch(
            slides: ctx.store.slides,
            presets: presets,
            languages: languages,
            to: folderURL,
            prefix: prefix,
            includePrefixInFilenames: includePrefixInFilenames,
            format: format,
            quality: quality
        ) { _, _, _ in }

        return [
            "exported": true,
            "filesCount": count,
            "outputDir": folderURL.path,
            "presets": presets.map(\.rawValue),
            "languages": languages,
            "format": format.rawValue,
            "prefix": prefix
        ]
    }

    // MARK: - Helpers

    private struct LoadedContext {
        let url: URL
        var mode: AppWorkspaceMode
        let scene: MockupSceneState
        let store: StoreProjectState
        let collector: CaptureCollectorState
    }

    private func loadContext(from path: String) throws -> LoadedContext {
        let url = URL(fileURLWithPath: expandPath(path))
        let scene = MockupSceneState()
        let store = StoreProjectState()
        let collector = CaptureCollectorState()
        let mode = try ChanProjectIO.load(from: url, into: scene, storeProject: store, collector: collector)
        return LoadedContext(url: url, mode: mode, scene: scene, store: store, collector: collector)
    }

    private func saveContext(_ ctx: LoadedContext) throws {
        try ChanProjectIO.save(
            workspaceMode: ctx.mode,
            sceneState: ctx.scene,
            storeProject: ctx.store,
            collector: ctx.collector,
            to: ctx.url
        )
    }

    private func resolveCollectorIndex(_ args: [String: Any], in collector: CaptureCollectorState) throws -> Int {
        if let idStr = stringArg(args, "id"),
           let idx = collector.items.firstIndex(where: { $0.id.uuidString.caseInsensitiveCompare(idStr) == .orderedSame }) {
            return idx
        }
        if let idx = intArg(args, "index"), idx >= 0, idx < collector.items.count {
            return idx
        }
        throw CLIToolError.itemNotFound("No se encontró el elemento en la cola de recolección (especifica 'id' o 'index' válido).")
    }

    private func resolveSlideIndex(_ args: [String: Any], in store: StoreProjectState) throws -> Int {
        if let idStr = stringArg(args, "slideId"),
           let idx = store.slides.firstIndex(where: { $0.id.uuidString.caseInsensitiveCompare(idStr) == .orderedSame }) {
            return idx
        }
        if let idx = intArg(args, "index"), idx >= 0, idx < store.slides.count {
            return idx
        }
        throw CLIToolError.itemNotFound("No se encontró el slide (especifica 'slideId' o 'index' válido).")
    }

    private func poseDict(_ p: CameraPose) -> [String: Any] {
        [
            "yaw": p.yaw,
            "pitch": p.pitch,
            "roll": p.roll,
            "distance": p.distance,
            "fov": p.fov,
            "panX": p.panX,
            "panY": p.panY,
            "panZ": p.panZ
        ]
    }

    private func applyPoseDict(_ dict: [String: Any], base: CameraPose) -> CameraPose {
        var pose = base
        if let v = floatArg(dict, "yaw") { pose.yaw = v }
        if let v = floatArg(dict, "pitch") { pose.pitch = max(-85, min(85, v)) }
        if let v = floatArg(dict, "roll") { pose.roll = v }
        if let v = floatArg(dict, "distance") { pose.distance = max(0.18, min(1.2, v)) }
        if let v = floatArg(dict, "fov") { pose.fov = max(14, min(75, v)) }
        if let v = floatArg(dict, "panX") { pose.panX = max(-0.35, min(0.35, v)) }
        if let v = floatArg(dict, "panY") { pose.panY = max(-0.35, min(0.35, v)) }
        if let v = floatArg(dict, "panZ") { pose.panZ = max(-0.35, min(0.35, v)) }
        return pose
    }

    private func animationDict(_ a: MockupAnimationConfig) -> [String: Any] {
        var dict: [String: Any] = [
            "startPose": poseDict(a.startPose),
            "endPose": poseDict(a.endPose),
            "duration": a.duration,
            "fps": a.fps,
            "totalFrames": a.totalFrames,
            "easing": a.easing.rawValue,
            "pingPong": a.pingPong,
            "keyframes": a.effectiveKeyframes.map { kf in
                var k = poseDict(kf.pose)
                k["id"] = kf.id.uuidString
                k["time"] = kf.time
                k["label"] = kf.label
                return k
            }
        ]
        if let preset = a.activePreset {
            dict["activePreset"] = preset.rawValue
        }
        return dict
    }

    private func textOverlayDict(_ ov: VideoTextOverlayConfig) -> [String: Any] {
        [
            "isEnabled": ov.isEnabled,
            "eyebrow": ov.eyebrow,
            "headline": ov.headline,
            "subtitle": ov.subtitle,
            "position": ov.position.rawValue,
            "animation": ov.animation.rawValue,
            "fontFamily": ov.fontFamily.rawValue,
            "headlineScale": ov.headlineScale,
            "appearAt": ov.appearAt,
            "disappearAt": ov.disappearAt
        ]
    }

    private func parseHexColor(_ raw: String) -> RGBAColor? {
        let hex = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        guard hex.count == 6, let val = UInt32(hex, radix: 16) else { return nil }
        return RGBAColor(
            r: Double((val >> 16) & 0xFF) / 255.0,
            g: Double((val >> 8) & 0xFF) / 255.0,
            b: Double(val & 0xFF) / 255.0,
            a: 1.0
        )
    }

    private func parseImageFormat(_ raw: String?) -> ExportImageFormat? {
        guard let raw = raw?.lowercased() else { return nil }
        if raw == "jpg" { return .jpeg }
        return ExportImageFormat(rawValue: raw)
    }

    private func parseBackground(_ raw: String?) -> ViewportBackgroundStyle? {
        guard let raw else { return nil }
        return ViewportBackgroundStyle(rawValue: raw)
    }

    private func expandPath(_ path: String) -> String {
        (path as NSString).expandingTildeInPath
    }

    private func requireString(_ args: [String: Any], _ key: String) throws -> String {
        guard let val = stringArg(args, key), !val.isEmpty else {
            throw CLIToolError.missingParameter(key)
        }
        return val
    }

    private func stringArg(_ args: [String: Any], _ key: String) -> String? {
        args[key] as? String
    }

    private func intArg(_ args: [String: Any], _ key: String) -> Int? {
        if let i = args[key] as? Int { return i }
        if let d = args[key] as? Double { return Int(d) }
        return nil
    }

    private func doubleArg(_ args: [String: Any], _ key: String) -> Double? {
        if let d = args[key] as? Double { return d }
        if let i = args[key] as? Int { return Double(i) }
        return nil
    }

    private func floatArg(_ args: [String: Any], _ key: String) -> Float? {
        doubleArg(args, key).map { Float($0) }
    }

    private func boolArg(_ args: [String: Any], _ key: String) -> Bool? {
        args[key] as? Bool
    }
}
