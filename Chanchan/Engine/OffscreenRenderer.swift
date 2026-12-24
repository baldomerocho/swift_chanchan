import CoreGraphics
import ImageIO
import Metal
import RealityKit
import UniformTypeIdentifiers

enum OffscreenRenderError: LocalizedError {
    case metalUnavailable
    case textureAllocationFailed
    case cgImageCreationFailed
    case pngEncodingFailed

    var errorDescription: String? {
        switch self {
        case .metalUnavailable:
            return "No se encontró un dispositivo Metal compatible."
        case .textureAllocationFailed:
            return "No se pudo reservar la textura Metal offscreen."
        case .cgImageCreationFailed:
            return "No se pudo leer el buffer de imagen desde la GPU."
        case .pngEncodingFailed:
            return "No se pudo codificar el archivo PNG."
        }
    }
}

/// Headless RealityKit + Metal offscreen renderer for pixel-accurate, transparent or composited PNG exports.
/// Uses the exact same studio IBL, sRGB pixel format, lighting rig, and camera pose as ViewportView.
@MainActor
final class OffscreenRenderer {
    struct DeviceRenderParams {
        let deviceSpec: DeviceSpec
        let finish: DeviceFinish
        let customUSDZURL: URL?
        let cameraPose: CameraPose
        let screenImage: CGImage?
        let screenContentMode: ScreenContentMode
        let glassReflectionEnabled: Bool
        let glassReflectionStrength: Float
        let lightingPreset: StudioLightingPreset
        let lightIntensity: Float
        let showShadow: Bool
        var clayColor: RGBAColor? = nil
        var environmentRotation: Float = 0
        var composition: SceneCompositionPreset = .single
        var secondaryDeviceSpec: DeviceSpec = .iphone16Pro
        var secondaryFinish: DeviceFinish = .naturalTitanium
        var secondaryScreenImage: CGImage? = nil
        var customBackground: CustomBackgroundConfig = CustomBackgroundConfig()
        var backgroundImage: CGImage? = nil
        var stagePreset: StudioStagePreset = .none
        var stageMaterial: StudioStoneMaterial = .carraraMarble
        var stageReflectionEnabled: Bool = true
        var stageReliefEnabled: Bool = true
    }

    func renderImage(
        state: MockupSceneState,
        width: Int,
        height: Int,
        background: ViewportBackgroundStyle
    ) async throws -> CGImage {
        let effectiveStage: StudioStagePreset = (background.isTransparent && state.stagePreset == .ovalCyclorama)
            ? .none
            : state.stagePreset
        let params = DeviceRenderParams(
            deviceSpec: state.selectedDevice,
            finish: state.selectedFinish,
            customUSDZURL: state.customUSDZURL,
            cameraPose: state.cameraPose,
            screenImage: state.screenImage,
            screenContentMode: state.screenContentMode,
            glassReflectionEnabled: state.glassReflectionEnabled,
            glassReflectionStrength: state.glassReflectionStrength,
            lightingPreset: state.lightingPreset,
            lightIntensity: state.lightIntensity,
            showShadow: state.showShadow,
            environmentRotation: state.environmentRotation,
            composition: state.sceneComposition,
            secondaryDeviceSpec: state.secondaryDevice,
            secondaryFinish: state.secondaryFinish,
            secondaryScreenImage: state.secondaryScreenImage,
            customBackground: state.customBackground,
            backgroundImage: state.backgroundImage,
            stagePreset: effectiveStage,
            stageMaterial: state.stageMaterial,
            stageReflectionEnabled: state.stageReflectionEnabled,
            stageReliefEnabled: state.stageReliefEnabled
        )
        let rendered3D = try await renderTransparentDevice(params: params, width: width, height: height)
        let baseImage: CGImage
        if background.isTransparent {
            baseImage = rendered3D
        } else {
            baseImage = try composite(
                foreground: rendered3D,
                over: background,
                customBackground: state.customBackground,
                backgroundImage: state.backgroundImage,
                width: width,
                height: height
            )
        }
        if state.textOverlay.isEnabled {
            let previewT = state.showAnimationTimeline ? state.animationProgress : 1.0
            return try VideoOverlayCompositor.composite(state.textOverlay, atNormalizedTime: previewT, over: baseImage)
        }
        return baseImage
    }

    func renderTransparentDevice(
        params: DeviceRenderParams,
        width: Int,
        height: Int
    ) async throws -> CGImage {
        guard let metalDevice = MTLCreateSystemDefaultDevice() else {
            throw OffscreenRenderError.metalUnavailable
        }

        // 1. Build independent scene entities matching live ViewportView 1:1
        await DeviceMeshBuilder.prepareSharedTextures()
        let renderer = try RealityRenderer()
        let root = Entity()

        let screenTexture: TextureResource?
        if let cgImage = params.screenImage {
            screenTexture = try await ScreenTextureProvider.makeTextureResource(
                from: cgImage,
                for: params.deviceSpec,
                contentMode: params.screenContentMode,
                glassSheenStrength: 0
            )
        } else {
            screenTexture = nil
        }

        let screenMaterial = DeviceMeshBuilder.makeScreenMaterial(
            texture: screenTexture,
            glassReflection: params.glassReflectionEnabled,
            reflectionStrength: params.glassReflectionStrength
        )

        let secondaryTex: TextureResource?
        if params.composition != .single, let secCG = params.secondaryScreenImage {
            secondaryTex = try await ScreenTextureProvider.makeTextureResource(
                from: secCG,
                for: params.secondaryDeviceSpec,
                contentMode: params.screenContentMode,
                glassSheenStrength: 0
            )
        } else {
            secondaryTex = nil
        }
        let secondaryScreenMaterial = DeviceMeshBuilder.makeScreenMaterial(
            texture: secondaryTex,
            glassReflection: params.glassReflectionEnabled,
            reflectionStrength: params.glassReflectionStrength
        )

        let deviceContainer = Entity()
        let deviceEntity = try await DeviceMeshBuilder.buildSceneComposition(
            composition: params.composition,
            primarySpec: params.deviceSpec,
            primaryFinish: params.finish,
            primaryScreenMaterial: screenMaterial,
            primaryCustomUSDZ: params.customUSDZURL,
            secondarySpec: params.secondaryDeviceSpec,
            secondaryFinish: params.secondaryFinish,
            secondaryScreenMaterial: secondaryScreenMaterial,
            clayColor: params.clayColor
        )
        deviceContainer.addChild(deviceEntity)
        deviceContainer.orientation = params.cameraPose.deviceRollQuaternion
        root.addChild(deviceContainer)

        let stageContainer = Entity()
        if params.stagePreset != .none {
            let stage = await StudioStageBuilder.buildStage(
                preset: params.stagePreset,
                material: params.stageMaterial,
                device: params.deviceSpec,
                composition: params.composition,
                screenImage: params.screenImage,
                floorReflectionEnabled: params.stageReflectionEnabled,
                reliefEnabled: params.stageReliefEnabled
            )
            stageContainer.addChild(stage)
            root.addChild(stageContainer)
        }

        if params.showShadow {
            let shadowTex = try? await ScreenTextureProvider.makeContactShadowTexture()
            let shadow = StudioLightingBuilder.buildContactShadow(
                for: params.deviceSpec,
                composition: params.composition,
                shadowTexture: shadowTex
            )
            root.addChild(shadow)
        }

        // Shared procedural studio IBL (matches ViewportView 1:1, including rotation angle)
        if let studioEnv = try? await StudioLightingBuilder.studioEnvironment(for: params.lightingPreset) {
            let iblEntity = StudioLightingBuilder.buildIBLLightEntity(
                environment: studioEnv,
                intensityMultiplier: params.lightIntensity,
                rotationDegrees: params.environmentRotation
            )
            root.addChild(iblEntity)
            StudioLightingBuilder.bindIBLReceiver(on: deviceContainer, lightEntity: iblEntity)
            if params.stagePreset != .none {
                StudioLightingBuilder.bindIBLReceiver(on: stageContainer, lightEntity: iblEntity)
            }
        }

        let lights = StudioLightingBuilder.buildLightRig(
            preset: params.lightingPreset,
            intensityMultiplier: params.lightIntensity,
            castsShadows: params.stagePreset != .none && params.showShadow
        )
        StudioLightingBuilder.updateIBLRotation(params.environmentRotation, on: lights)
        root.addChild(lights)

        let camera = PerspectiveCamera()
        StudioLightingBuilder.applyCameraPose(params.cameraPose, to: camera)
        root.addChild(camera)

        renderer.entities.append(root)
        renderer.activeCamera = camera
        renderer.cameraSettings.colorBackground = .color(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0))
        renderer.cameraSettings.antialiasing = .multisample4X
        renderer.cameraSettings.isToneMappingEnabled = true

        // 2. Allocate supersampled (2× SSAA, capped at 4096px) sRGB shared Metal color texture.
        // Combining MSAA 4× with 2× SSAA downsampling eliminates jagged lines on thin metallic bevels & dark bezels.
        let maxRenderDim = 4096
        let ssScale: Double = max(width, height) * 2 <= maxRenderDim
            ? 2.0
            : min(2.0, Double(maxRenderDim) / Double(max(width, height)))
        let renderWidth = max(width, Int(round(Double(width) * ssScale)))
        let renderHeight = max(height, Int(round(Double(height) * ssScale)))

        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm_srgb,
            width: renderWidth,
            height: renderHeight,
            mipmapped: false
        )
        desc.usage = [.renderTarget, .shaderRead]
        desc.storageMode = .shared

        guard let colorTexture = metalDevice.makeTexture(descriptor: desc) else {
            throw OffscreenRenderError.textureAllocationFailed
        }

        let outputDesc = RealityRenderer.CameraOutput.Descriptor.singleProjection(colorTexture: colorTexture)
        let cameraOutput = try RealityRenderer.CameraOutput(outputDesc)

        // 3. Render offscreen and wait for GPU completion before CPU readback
        try renderer.update(1.0 / 60.0)

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            do {
                try renderer.updateAndRender(
                    deltaTime: 1.0 / 60.0,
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

        // 4. Read texture bytes into a transparent sRGB CGImage and downsample smoothly to exact target size
        let rawRendered3D = try makeCGImage(from: colorTexture)
        if renderWidth != width || renderHeight != height {
            return try downsample(rawRendered3D, toWidth: width, height: height)
        }
        return rawRendered3D
    }

    private func downsample(_ image: CGImage, toWidth width: Int, height: Int) throws -> CGImage {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw OffscreenRenderError.cgImageCreationFailed
        }
        ctx.interpolationQuality = .high
        ctx.setShouldAntialias(true)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let result = ctx.makeImage() else {
            throw OffscreenRenderError.cgImageCreationFailed
        }
        return result
    }

    func encodePNG(_ image: CGImage) throws -> Data {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data as CFMutableData,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            throw OffscreenRenderError.pngEncodingFailed
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw OffscreenRenderError.pngEncodingFailed
        }
        return data as Data
    }

    private func makeCGImage(from texture: MTLTexture) throws -> CGImage {
        let width = texture.width
        let height = texture.height
        let bytesPerRow = width * 4
        var buffer = Data(count: bytesPerRow * height)

        buffer.withUnsafeMutableBytes { ptr in
            guard let baseAddress = ptr.baseAddress else { return }
            texture.getBytes(
                baseAddress,
                bytesPerRow: bytesPerRow,
                from: MTLRegion(
                    origin: MTLOrigin(x: 0, y: 0, z: 0),
                    size: MTLSize(width: width, height: height, depth: 1)
                ),
                mipmapLevel: 0
            )
        }

        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue

        guard let provider = CGDataProvider(data: buffer as CFData),
              let cgImage = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: bytesPerRow,
                space: colorSpace,
                bitmapInfo: CGBitmapInfo(rawValue: bitmapInfo),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
              )
        else {
            throw OffscreenRenderError.cgImageCreationFailed
        }

        return cgImage
    }

    private func composite(
        foreground: CGImage,
        over background: ViewportBackgroundStyle,
        customBackground: CustomBackgroundConfig,
        backgroundImage: CGImage?,
        width: Int,
        height: Int
    ) throws -> CGImage {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw OffscreenRenderError.cgImageCreationFailed
        }

        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        if let bg = BackgroundRenderer.makeCGImage(
            style: background,
            custom: customBackground,
            backgroundImage: backgroundImage,
            width: width,
            height: height
        ) {
            ctx.draw(bg, in: rect)
        }

        ctx.draw(foreground, in: rect)

        guard let result = ctx.makeImage() else {
            throw OffscreenRenderError.cgImageCreationFailed
        }
        return result
    }
}
