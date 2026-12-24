@preconcurrency import AVFoundation
import CoreGraphics
import CoreVideo
import Foundation
import ImageIO
import Metal
import RealityKit
import UniformTypeIdentifiers

enum VideoExportError: LocalizedError {
    case metalUnavailable
    case writerSetupFailed(String)
    case pixelBufferCreationFailed
    case frameAppendFailed(String)
    case cancelled

    var errorDescription: String? {
        switch self {
        case .metalUnavailable:
            return "No se encontró un dispositivo Metal para renderizar el video."
        case .writerSetupFailed(let detail):
            return "No se pudo inicializar el codificador de video: \(detail)"
        case .pixelBufferCreationFailed:
            return "No se pudo reservar el buffer de video para el fotograma."
        case .frameAppendFailed(let detail):
            return "Error escribiendo fotograma de video: \(detail)"
        case .cancelled:
            return "Exportación de video cancelada."
        }
    }
}

/// Deterministic frame-by-frame 3D video renderer using a single reused RealityRenderer + Metal pipeline
/// feeding AVAssetWriter (supports MP4 H.264, MP4 HEVC, and MOV ProRes 4444 with real alpha transparency).
@MainActor
final class VideoExporter {
    struct ExportRequest {
        let deviceSpec: DeviceSpec
        let finish: DeviceFinish
        let customUSDZURL: URL?
        let screenImage: CGImage?
        var screenVideoURL: URL? = nil
        let screenContentMode: ScreenContentMode
        let glassReflectionEnabled: Bool
        let glassReflectionStrength: Float
        let lightingPreset: StudioLightingPreset
        let lightIntensity: Float
        var environmentRotation: Float = 0
        let showShadow: Bool
        var composition: SceneCompositionPreset = .single
        var secondaryDeviceSpec: DeviceSpec = .iphone16Pro
        var secondaryFinish: DeviceFinish = .naturalTitanium
        var secondaryScreenImage: CGImage? = nil
        let background: ViewportBackgroundStyle
        var customBackground: CustomBackgroundConfig = CustomBackgroundConfig()
        var backgroundImage: CGImage? = nil
        var stagePreset: StudioStagePreset = .none
        var stageMaterial: StudioStoneMaterial = .carraraMarble
        var stageReflectionEnabled: Bool = true
        var stageReliefEnabled: Bool = true
        let animation: MockupAnimationConfig
        var textOverlay: VideoTextOverlayConfig? = nil
        let codec: VideoExportCodec
        let width: Int
        let height: Int
    }

    func exportVideo(
        request: ExportRequest,
        to outputURL: URL,
        onProgress: @MainActor (Int, Int) -> Void
    ) async throws -> Int {
        guard let metalDevice = MTLCreateSystemDefaultDevice() else {
            throw VideoExportError.metalUnavailable
        }

        // Video codecs require even pixel dimensions
        let width = max(64, (request.width / 2) * 2)
        let height = max(64, (request.height / 2) * 2)
        let fps = max(15, min(60, request.animation.fps))
        let totalFrames = request.animation.totalFrames

        // 1. Remove any existing output file
        let fm = FileManager.default
        if fm.fileExists(atPath: outputURL.path) {
            try fm.removeItem(at: outputURL)
        }
        try fm.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)

        // 2. Build the RealityKit 3D scene ONCE and reuse across all frames for maximum speed
        await DeviceMeshBuilder.prepareSharedTextures()
        let renderer = try RealityRenderer()
        let root = Entity()

        // Optional video-on-screen deterministic frame-synced generator
        var videoGenerator: AVAssetImageGenerator?
        var videoDuration: Double = 0
        var lastVideoFrame: CGImage? = request.screenImage
        if let videoURL = request.screenVideoURL {
            let asset = AVURLAsset(url: videoURL)
            if let dur = try? await asset.load(.duration), dur.seconds > 0.05 {
                videoDuration = dur.seconds
                let gen = AVAssetImageGenerator(asset: asset)
                gen.appliesPreferredTrackTransform = true
                gen.maximumSize = CGSize(width: 1200, height: 2400)
                gen.requestedTimeToleranceBefore = .zero
                gen.requestedTimeToleranceAfter = .zero
                videoGenerator = gen
                if let (initialCG, _) = try? await gen.image(at: .zero) {
                    lastVideoFrame = initialCG
                }
            }
        }

        let screenTexture: TextureResource?
        if let cgImage = lastVideoFrame {
            screenTexture = try await ScreenTextureProvider.makeTextureResource(
                from: cgImage,
                for: request.deviceSpec,
                contentMode: request.screenContentMode,
                glassSheenStrength: 0
            )
        } else {
            screenTexture = nil
        }

        let screenMaterial = DeviceMeshBuilder.makeScreenMaterial(
            texture: screenTexture,
            glassReflection: request.glassReflectionEnabled,
            reflectionStrength: request.glassReflectionStrength
        )

        let secondaryTex: TextureResource?
        if request.composition != .single, let secCG = request.secondaryScreenImage {
            secondaryTex = try await ScreenTextureProvider.makeTextureResource(
                from: secCG,
                for: request.secondaryDeviceSpec,
                contentMode: request.screenContentMode,
                glassSheenStrength: 0
            )
        } else {
            secondaryTex = nil
        }
        let secondaryScreenMaterial = DeviceMeshBuilder.makeScreenMaterial(
            texture: secondaryTex,
            glassReflection: request.glassReflectionEnabled,
            reflectionStrength: request.glassReflectionStrength
        )

        let deviceContainer = Entity()
        let deviceEntity = try await DeviceMeshBuilder.buildSceneComposition(
            composition: request.composition,
            primarySpec: request.deviceSpec,
            primaryFinish: request.finish,
            primaryScreenMaterial: screenMaterial,
            primaryCustomUSDZ: request.customUSDZURL,
            secondarySpec: request.secondaryDeviceSpec,
            secondaryFinish: request.secondaryFinish,
            secondaryScreenMaterial: secondaryScreenMaterial
        )
        deviceContainer.addChild(deviceEntity)
        root.addChild(deviceContainer)

        let useAlphaBackground = request.codec.supportsAlpha && request.background.isTransparent
        let stageContainer = Entity()
        let shouldBuildStage = request.stagePreset != .none && !(useAlphaBackground && request.stagePreset == .ovalCyclorama)
        if shouldBuildStage {
            let stage = await StudioStageBuilder.buildStage(
                preset: request.stagePreset,
                material: request.stageMaterial,
                device: request.deviceSpec,
                composition: request.composition,
                screenImage: request.screenImage,
                floorReflectionEnabled: request.stageReflectionEnabled,
                reliefEnabled: request.stageReliefEnabled
            )
            stageContainer.addChild(stage)
            root.addChild(stageContainer)
        }

        if request.showShadow {
            let shadowTex = try? await ScreenTextureProvider.makeContactShadowTexture()
            let shadow = StudioLightingBuilder.buildContactShadow(
                for: request.deviceSpec,
                composition: request.composition,
                shadowTexture: shadowTex
            )
            root.addChild(shadow)
        }

        if let studioEnv = try? await StudioLightingBuilder.studioEnvironment(for: request.lightingPreset) {
            let iblEntity = StudioLightingBuilder.buildIBLLightEntity(
                environment: studioEnv,
                intensityMultiplier: request.lightIntensity,
                rotationDegrees: request.environmentRotation
            )
            root.addChild(iblEntity)
            StudioLightingBuilder.bindIBLReceiver(on: deviceContainer, lightEntity: iblEntity)
            if shouldBuildStage {
                StudioLightingBuilder.bindIBLReceiver(on: stageContainer, lightEntity: iblEntity)
            }
        }

        let lights = StudioLightingBuilder.buildLightRig(
            preset: request.lightingPreset,
            intensityMultiplier: request.lightIntensity,
            castsShadows: shouldBuildStage && request.showShadow
        )
        StudioLightingBuilder.updateIBLRotation(request.environmentRotation, on: lights)
        root.addChild(lights)

        let camera = PerspectiveCamera()
        StudioLightingBuilder.applyCameraPose(request.animation.startPose, to: camera)
        root.addChild(camera)

        renderer.entities.append(root)
        renderer.activeCamera = camera
        renderer.cameraSettings.colorBackground = .color(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0))
        renderer.cameraSettings.antialiasing = .multisample4X
        renderer.cameraSettings.isToneMappingEnabled = true

        // 3. Allocate reusable sRGB Metal render texture (MSAA 4× already active)
        let texDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm_srgb,
            width: width,
            height: height,
            mipmapped: false
        )
        texDesc.usage = [.renderTarget, .shaderRead]
        texDesc.storageMode = .shared

        guard let colorTexture = metalDevice.makeTexture(descriptor: texDesc) else {
            throw OffscreenRenderError.textureAllocationFailed
        }
        let outputDesc = RealityRenderer.CameraOutput.Descriptor.singleProjection(colorTexture: colorTexture)
        let cameraOutput = try RealityRenderer.CameraOutput(outputDesc)

        // 4. Pre-render background CGImage once if opaque/non-transparent
        let effectiveBg: ViewportBackgroundStyle = (request.background.isTransparent && !request.codec.supportsAlpha)
            ? .studioDark
            : request.background
        let preRenderedBg: CGImage? = useAlphaBackground
            ? nil
            : BackgroundRenderer.makeCGImage(
                style: effectiveBg,
                custom: request.customBackground,
                backgroundImage: request.backgroundImage,
                width: width,
                height: height
            )

        // 4b. Animated GIF branch (compact, web-ready loop via CGImageDestination)
        if request.codec == .animatedGIF {
            let gifFPS = max(6, min(20, request.animation.fps))
            let gifFrames = max(2, Int(round(max(0.5, request.animation.duration) * Double(gifFPS))))
            let delayTime = 1.0 / Double(gifFPS)

            guard let dest = CGImageDestinationCreateWithURL(
                outputURL as CFURL,
                UTType.gif.identifier as CFString,
                gifFrames,
                nil
            ) else {
                throw VideoExportError.writerSetupFailed("No se pudo crear el archivo GIF.")
            }
            let fileProps: [CFString: Any] = [
                kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]
            ]
            CGImageDestinationSetProperties(dest, fileProps as CFDictionary)

            try renderer.update(delayTime)
            let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
            let bytesPerRow = width * 4
            var readback = Data(count: bytesPerRow * height)

            for frameIdx in 0..<gifFrames {
                if Task.isCancelled {
                    try? fm.removeItem(at: outputURL)
                    throw VideoExportError.cancelled
                }
                let t = gifFrames > 1 ? Double(frameIdx) / Double(gifFrames - 1) : 0.0
                let pose = request.animation.pose(atNormalizedTime: t)
                StudioLightingBuilder.applyCameraPose(pose, to: camera)
                deviceContainer.orientation = pose.deviceRollQuaternion

                if let videoGenerator, videoDuration > 0.05 {
                    let vt = (Double(frameIdx) / Double(gifFPS)).truncatingRemainder(dividingBy: videoDuration)
                    if let (decoded, _) = try? await videoGenerator.image(at: CMTime(seconds: vt, preferredTimescale: 600)) {
                        lastVideoFrame = decoded
                    }
                    if let currentCG = lastVideoFrame,
                       let frameTex = try? await ScreenTextureProvider.makeTextureResource(
                           from: currentCG,
                           for: request.deviceSpec,
                           contentMode: request.screenContentMode,
                           glassSheenStrength: 0
                       ) {
                        let mat = DeviceMeshBuilder.makeScreenMaterial(
                            texture: frameTex,
                            glassReflection: request.glassReflectionEnabled,
                            reflectionStrength: request.glassReflectionStrength
                        )
                        let primaryTarget = deviceContainer.findEntity(named: DeviceMeshBuilder.primaryNodeName) ?? deviceContainer
                        DeviceMeshBuilder.updateScreenMaterial(in: primaryTarget, material: mat)
                    }
                }

                try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
                    do {
                        try renderer.updateAndRender(deltaTime: delayTime, cameraOutput: cameraOutput, whenScheduled: nil) { _ in
                            cont.resume()
                        }
                    } catch {
                        cont.resume(throwing: error)
                    }
                }

                readback.withUnsafeMutableBytes { ptr in
                    guard let base = ptr.baseAddress else { return }
                    colorTexture.getBytes(base, bytesPerRow: bytesPerRow, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
                }

                let bgraInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
                guard let provider = CGDataProvider(data: readback as CFData),
                      let fg = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: bytesPerRow, space: cs, bitmapInfo: CGBitmapInfo(rawValue: bgraInfo), provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent),
                      let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                else {
                    throw VideoExportError.pixelBufferCreationFailed
                }

                let rect = CGRect(x: 0, y: 0, width: width, height: height)
                if let bg = preRenderedBg {
                    ctx.draw(bg, in: rect)
                } else {
                    ctx.setFillColor(CGColor(srgbRed: 0.08, green: 0.09, blue: 0.12, alpha: 1))
                    ctx.fill(rect)
                }
                ctx.draw(fg, in: rect)
                if let overlay = request.textOverlay, overlay.isEnabled {
                    ctx.saveGState()
                    ctx.translateBy(x: 0, y: CGFloat(height))
                    ctx.scaleBy(x: 1, y: -1)
                    VideoOverlayCompositor.draw(overlay, atNormalizedTime: t, in: ctx, size: rect.size)
                    ctx.restoreGState()
                }
                if let frameCG = ctx.makeImage() {
                    let frameProps: [CFString: Any] = [
                        kCGImagePropertyGIFDictionary: [
                            kCGImagePropertyGIFUnclampedDelayTime: delayTime,
                            kCGImagePropertyGIFDelayTime: delayTime
                        ]
                    ]
                    CGImageDestinationAddImage(dest, frameCG, frameProps as CFDictionary)
                }
                onProgress(frameIdx + 1, gifFrames)
            }

            guard CGImageDestinationFinalize(dest) else {
                throw VideoExportError.writerSetupFailed("No se pudo finalizar el archivo GIF.")
            }
            return gifFrames
        }

        // 5. Setup AVAssetWriter (MP4 H.264 / HEVC or MOV ProRes 4444 with Alpha)
        let fileType: AVFileType = (request.codec == .proRes4444Alpha) ? .mov : .mp4
        let writer: AVAssetWriter
        do {
            writer = try AVAssetWriter(outputURL: outputURL, fileType: fileType)
        } catch {
            throw VideoExportError.writerSetupFailed(error.localizedDescription)
        }

        let videoSettings = buildVideoSettings(codec: request.codec, width: width, height: height, fps: fps)
        let writerInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        writerInput.expectsMediaDataInRealTime = false

        let pixelBufferAttrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
        ]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: writerInput,
            sourcePixelBufferAttributes: pixelBufferAttrs
        )

        guard writer.canAdd(writerInput) else {
            throw VideoExportError.writerSetupFailed("No se pudo añadir la pista de video al writer.")
        }
        writer.add(writerInput)

        guard writer.startWriting() else {
            throw VideoExportError.writerSetupFailed(writer.error?.localizedDescription ?? "startWriting falló")
        }
        writer.startSession(atSourceTime: .zero)

        // Warm-up tick
        try renderer.update(1.0 / Double(fps))

        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bytesPerRow = width * 4
        var readbackBuffer = Data(count: bytesPerRow * height)
        let deltaTime = 1.0 / Double(fps)

        // 6. Deterministic frame-by-frame render & encode loop
        for frameIdx in 0..<totalFrames {
            if Task.isCancelled {
                writer.cancelWriting()
                try? fm.removeItem(at: outputURL)
                throw VideoExportError.cancelled
            }

            let t = totalFrames > 1 ? Double(frameIdx) / Double(totalFrames - 1) : 0.0
            let pose = request.animation.pose(atNormalizedTime: t)
            StudioLightingBuilder.applyCameraPose(pose, to: camera)
            deviceContainer.orientation = pose.deviceRollQuaternion

            // Update screen texture deterministically if a screen video is assigned
            if let videoGenerator, videoDuration > 0.05 {
                let videoTime = (Double(frameIdx) / Double(fps)).truncatingRemainder(dividingBy: videoDuration)
                let frameCMTime = CMTime(seconds: videoTime, preferredTimescale: 600)
                if let (decodedCG, _) = try? await videoGenerator.image(at: frameCMTime) {
                    lastVideoFrame = decodedCG
                }
                if let currentCG = lastVideoFrame,
                   let frameTex = try? await ScreenTextureProvider.makeTextureResource(
                       from: currentCG,
                       for: request.deviceSpec,
                       contentMode: request.screenContentMode,
                       glassSheenStrength: 0
                   ) {
                    let frameScreenMat = DeviceMeshBuilder.makeScreenMaterial(
                        texture: frameTex,
                        glassReflection: request.glassReflectionEnabled,
                        reflectionStrength: request.glassReflectionStrength
                    )
                    let primaryTarget = deviceContainer.findEntity(named: DeviceMeshBuilder.primaryNodeName) ?? deviceContainer
                    DeviceMeshBuilder.updateScreenMaterial(in: primaryTarget, material: frameScreenMat)
                }
            }

            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                do {
                    try renderer.updateAndRender(
                        deltaTime: deltaTime,
                        cameraOutput: cameraOutput,
                        whenScheduled: nil,
                        onComplete: { _ in
                            continuation.resume()
                        }
                    )
                } catch {
                    continuation.resume(throwing: error)
                }
            }

            // Readback GPU texture into reusable buffer
            readbackBuffer.withUnsafeMutableBytes { ptr in
                guard let base = ptr.baseAddress else { return }
                colorTexture.getBytes(
                    base,
                    bytesPerRow: bytesPerRow,
                    from: MTLRegionMake2D(0, 0, width, height),
                    mipmapLevel: 0
                )
            }

            let pixelBuffer = try makeFramePixelBuffer(
                pool: adaptor.pixelBufferPool,
                width: width,
                height: height,
                foregroundData: readbackBuffer,
                bytesPerRow: bytesPerRow,
                backgroundImage: preRenderedBg,
                textOverlay: request.textOverlay,
                normalizedTime: t,
                colorSpace: colorSpace
            )

            while !writerInput.isReadyForMoreMediaData {
                if Task.isCancelled {
                    writer.cancelWriting()
                    try? fm.removeItem(at: outputURL)
                    throw VideoExportError.cancelled
                }
                try? await Task.sleep(for: .milliseconds(5))
            }

            let pts = CMTime(value: CMTimeValue(frameIdx), timescale: CMTimeScale(fps))
            guard adaptor.append(pixelBuffer, withPresentationTime: pts) else {
                let errText = writer.error?.localizedDescription ?? "error desconocido en append"
                writer.cancelWriting()
                throw VideoExportError.frameAppendFailed(errText)
            }

            onProgress(frameIdx + 1, totalFrames)
        }

        writerInput.markAsFinished()
        await writer.finishWriting()

        if writer.status == .failed {
            throw VideoExportError.writerSetupFailed(writer.error?.localizedDescription ?? "finishWriting falló")
        }

        return totalFrames
    }

    // MARK: - Helpers

    private func buildVideoSettings(codec: VideoExportCodec, width: Int, height: Int, fps: Int) -> [String: Any] {
        let pixels = Double(width * height)
        switch codec {
        case .h264MP4:
            let bitRate = Int(max(8_000_000, pixels * Double(fps) * 0.16))
            return [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: width,
                AVVideoHeightKey: height,
                AVVideoCompressionPropertiesKey: [
                    AVVideoAverageBitRateKey: bitRate,
                    AVVideoExpectedSourceFrameRateKey: fps,
                    AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
                ]
            ]

        case .hevcMP4:
            let bitRate = Int(max(6_000_000, pixels * Double(fps) * 0.11))
            return [
                AVVideoCodecKey: AVVideoCodecType.hevc,
                AVVideoWidthKey: width,
                AVVideoHeightKey: height,
                AVVideoCompressionPropertiesKey: [
                    AVVideoAverageBitRateKey: bitRate,
                    AVVideoExpectedSourceFrameRateKey: fps
                ]
            ]

        case .proRes4444Alpha, .animatedGIF:
            return [
                AVVideoCodecKey: AVVideoCodecType.proRes4444,
                AVVideoWidthKey: width,
                AVVideoHeightKey: height
            ]
        }
    }

    private func makeBackgroundCGImage(style: ViewportBackgroundStyle, width: Int, height: Int) -> CGImage? {
        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else { return nil }

        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        let (topColor, bottomColor) = style.gradientColors
        if let gradient = CGGradient(
            colorsSpace: cs,
            colors: [topColor.cgColor, bottomColor.cgColor] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawLinearGradient(
                gradient,
                start: CGPoint(x: 0, y: rect.height),
                end: CGPoint(x: rect.width, y: 0),
                options: []
            )
        }
        return ctx.makeImage()
    }

    private func makeFramePixelBuffer(
        pool: CVPixelBufferPool?,
        width: Int,
        height: Int,
        foregroundData: Data,
        bytesPerRow: Int,
        backgroundImage: CGImage?,
        textOverlay: VideoTextOverlayConfig?,
        normalizedTime: Double,
        colorSpace: CGColorSpace
    ) throws -> CVPixelBuffer {
        var pixelBuffer: CVPixelBuffer?
        if let pool {
            CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBuffer)
        }
        if pixelBuffer == nil {
            let attrs: [String: Any] = [
                kCVPixelBufferCGImageCompatibilityKey as String: true,
                kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
            ]
            CVPixelBufferCreate(
                kCFAllocatorDefault,
                width,
                height,
                kCVPixelFormatType_32BGRA,
                attrs as CFDictionary,
                &pixelBuffer
            )
        }

        guard let buffer = pixelBuffer else {
            throw VideoExportError.pixelBufferCreationFailed
        }

        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

        guard let dstBase = CVPixelBufferGetBaseAddress(buffer) else {
            throw VideoExportError.pixelBufferCreationFailed
        }
        let dstBytesPerRow = CVPixelBufferGetBytesPerRow(buffer)

        let hasOverlay = (textOverlay?.isEnabled ?? false)

        // Fast zero-copy path when exporting transparent ProRes 4444 with no background & no overlay
        if backgroundImage == nil && !hasOverlay {
            foregroundData.withUnsafeBytes { srcPtr in
                guard let srcBase = srcPtr.baseAddress else { return }
                if dstBytesPerRow == bytesPerRow {
                    memcpy(dstBase, srcBase, bytesPerRow * height)
                } else {
                    for row in 0..<height {
                        memcpy(dstBase + row * dstBytesPerRow, srcBase + row * bytesPerRow, bytesPerRow)
                    }
                }
            }
            return buffer
        }

        // Composite transparent 3D frame over pre-rendered studio/gradient background (+ optional animated text overlay)
        let bgraInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let provider = CGDataProvider(data: foregroundData as CFData),
              let fgImage = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: bytesPerRow,
                space: colorSpace,
                bitmapInfo: CGBitmapInfo(rawValue: bgraInfo),
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
              ),
              let ctx = CGContext(
                data: dstBase,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: dstBytesPerRow,
                space: colorSpace,
                bitmapInfo: bgraInfo
              )
        else {
            throw VideoExportError.pixelBufferCreationFailed
        }

        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        if let bg = backgroundImage {
            ctx.draw(bg, in: rect)
        } else {
            ctx.clear(rect)
        }
        ctx.draw(fgImage, in: rect)

        if let overlay = textOverlay, overlay.isEnabled {
            ctx.saveGState()
            ctx.translateBy(x: 0, y: CGFloat(height))
            ctx.scaleBy(x: 1, y: -1)
            VideoOverlayCompositor.draw(overlay, atNormalizedTime: normalizedTime, in: ctx, size: rect.size)
            ctx.restoreGState()
        }

        return buffer
    }
}
