import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import RealityKit
import simd

@MainActor
enum StudioStageBuilder {
    static let stageEntityName = "chanchan_studio_stage"
    static let floorReflectionName = "chanchan_stage_floor_reflection"
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])
    private struct StonePBRTextures {
        let baseColor: TextureResource
        let normal: TextureResource?
        let roughness: TextureResource?
    }
    private static var stoneTextureCache: [StudioStoneMaterial: StonePBRTextures] = [:]

    struct StageMetrics {
        let topY: Float
        let centerZ: Float
        let footprintWidth: Float
        let footprintDepth: Float
    }

    /// Computes floor Y placed 1.2mm below the contact shadow plane to eliminate z-fighting.
    static func floorMetrics(
        for device: DeviceSpec,
        composition: SceneCompositionPreset
    ) -> StageMetrics {
        if composition != .single {
            return StageMetrics(topY: -0.0732, centerZ: 0.014, footprintWidth: 0.30, footprintDepth: 0.21)
        }
        switch device.formFactor {
        case .laptop:
            return StageMetrics(topY: -0.0652, centerZ: 0.014, footprintWidth: 0.26, footprintDepth: 0.19)
        case .tablet:
            return StageMetrics(topY: -(device.height * 0.5 + 0.018) - 0.0012, centerZ: 0, footprintWidth: 0.19, footprintDepth: 0.13)
        case .phone:
            return StageMetrics(topY: -(device.height * 0.5 + 0.016) - 0.0012, centerZ: 0, footprintWidth: 0.145, footprintDepth: 0.11)
        }
    }

    static func makeStonePBRMaterial(
        for stone: StudioStoneMaterial,
        reflectionEnabled: Bool = true,
        reliefEnabled: Bool = true
    ) async -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        if let bundle = await stoneTextures(for: stone) {
            mat.baseColor = .init(tint: .white, texture: .init(bundle.baseColor))
            if reliefEnabled, let normalTex = bundle.normal {
                mat.normal = .init(texture: .init(normalTex))
            }
            if reflectionEnabled {
                if reliefEnabled, let roughTex = bundle.roughness {
                    mat.roughness = .init(scale: 1.0, texture: .init(roughTex))
                } else {
                    mat.roughness = .init(floatLiteral: stone.pbrRoughness)
                }
                mat.metallic = .init(floatLiteral: 0.02)
                mat.clearcoat = .init(floatLiteral: stone.clearcoatIntensity)
                mat.clearcoatRoughness = .init(floatLiteral: 0.24)
            } else {
                // Pure velvety matte stone when reflection is disabled
                mat.roughness = .init(floatLiteral: 0.86)
                mat.metallic = .init(floatLiteral: 0.0)
                mat.clearcoat = .init(floatLiteral: 0.0)
            }
        } else {
            let fallback = stone.backgroundStyle.gradientColors.0.nsColor
            mat.baseColor = .init(tint: fallback)
            mat.roughness = .init(floatLiteral: reflectionEnabled ? stone.pbrRoughness : 0.86)
            mat.metallic = .init(floatLiteral: reflectionEnabled ? 0.02 : 0.0)
            mat.clearcoat = .init(floatLiteral: reflectionEnabled ? stone.clearcoatIntensity : 0.0)
        }
        return mat
    }

    private static func stoneTextures(for stone: StudioStoneMaterial) async -> StonePBRTextures? {
        if let cached = stoneTextureCache[stone] {
            return cached
        }
        guard let cg = BackgroundRenderer.stoneImage(for: stone.backgroundStyle),
              let baseTex = try? await TextureResource(
                  image: cg,
                  withName: "chanchan_stage_stone_\(stone.rawValue)",
                  options: .init(semantic: .color)
              ) else {
            return nil
        }

        let (normalCG, roughnessCG) = makeMicroReliefMaps(from: cg, stone: stone)
        var normalTex: TextureResource?
        if let normalCG {
            normalTex = try? await TextureResource(
                image: normalCG,
                withName: "chanchan_stage_normal_\(stone.rawValue)",
                options: .init(semantic: .normal)
            )
        }
        var roughnessTex: TextureResource?
        if let roughnessCG {
            roughnessTex = try? await TextureResource(
                image: roughnessCG,
                withName: "chanchan_stage_roughness_\(stone.rawValue)",
                options: .init(semantic: .raw)
            )
        }

        let bundle = StonePBRTextures(baseColor: baseTex, normal: normalTex, roughness: roughnessTex)
        stoneTextureCache[stone] = bundle
        return bundle
    }

    /// Derives subtle tangent-space Sobel normal and variable roughness maps directly from the stone's
    /// real veining and pores so HDRI specular reflections break organically across the surface.
    private static func makeMicroReliefMaps(
        from source: CGImage,
        stone: StudioStoneMaterial
    ) -> (normal: CGImage?, roughness: CGImage?) {
        let w = 1024
        let h = 576
        let count = w * h
        let srgb = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

        var srcPixels = [UInt8](repeating: 0, count: count * 4)
        guard let readCtx = CGContext(
            data: &srcPixels,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: srgb,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return (nil, nil)
        }
        readCtx.interpolationQuality = .high
        readCtx.draw(source, in: CGRect(x: 0, y: 0, width: w, height: h))

        // Pre-smooth source image with gaussian blur (radius 2.0) to eliminate pixel/JPEG noise
        // so the Sobel micro-relief reads as honed architectural stone rather than wet/bumpy rock.
        let extent = CGRect(x: 0, y: 0, width: w, height: h)
        let preInput = CIImage(cgImage: source)
        let scaleX = CGFloat(w) / max(1, preInput.extent.width)
        let scaleY = CGFloat(h) / max(1, preInput.extent.height)
        let scaledCI = preInput.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY)).cropped(to: extent)
        let preBlur = CIFilter.gaussianBlur()
        preBlur.inputImage = scaledCI.clampedToExtent()
        preBlur.radius = 2.0
        if let smoothCI = preBlur.outputImage?.cropped(to: extent),
           let smoothCG = ciContext.createCGImage(smoothCI, from: extent) {
            readCtx.clear(extent)
            readCtx.draw(smoothCG, in: extent)
        }

        // Clean luminance field (no synthetic random grain noise)
        var lum = [Float](repeating: 0, count: count)
        var goldMask = [Float](repeating: 0, count: count)
        let isOnyx = (stone == .onyxGold)
        for idx in 0..<count {
            let p = idx * 4
            let r = Float(srcPixels[p]) / 255.0
            let g = Float(srcPixels[p + 1]) / 255.0
            let b = Float(srcPixels[p + 2]) / 255.0
            let l = 0.2126 * r + 0.7152 * g + 0.0722 * b
            lum[idx] = max(0, min(1, l))
            if isOnyx && (r - b > 0.07) && l > 0.18 {
                goldMask[idx] = 1.0
            }
        }

        var normalPixels = [UInt8](repeating: 255, count: count * 4)
        var roughPixels = [UInt8](repeating: 255, count: count * 4)

        let strength = stone.normalStrength
        let baseRough = stone.pbrRoughness
        let spread = stone.roughnessSpread

        @inline(__always)
        func sampleLum(_ x: Int, _ y: Int) -> Float {
            let cx = max(0, min(w - 1, x))
            let cy = max(0, min(h - 1, y))
            return lum[cy * w + cx]
        }

        for y in 0..<h {
            for x in 0..<w {
                let tl = sampleLum(x - 1, y - 1)
                let tc = sampleLum(x,     y - 1)
                let tr = sampleLum(x + 1, y - 1)
                let ml = sampleLum(x - 1, y)
                let mr = sampleLum(x + 1, y)
                let bl = sampleLum(x - 1, y + 1)
                let bc = sampleLum(x,     y + 1)
                let br = sampleLum(x + 1, y + 1)

                let gx = (tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl)
                let gy = (bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr)

                // Tangent-space normal
                let n = simd_normalize(SIMD3<Float>(-gx * strength, -gy * strength, 1.0))
                let p = (y * w + x) * 4
                normalPixels[p]     = UInt8(max(0, min(255, Int(round((n.x * 0.5 + 0.5) * 255.0)))))
                normalPixels[p + 1] = UInt8(max(0, min(255, Int(round((n.y * 0.5 + 0.5) * 255.0)))))
                normalPixels[p + 2] = UInt8(max(0, min(255, Int(round((n.z * 0.5 + 0.5) * 255.0)))))
                normalPixels[p + 3] = 255

                // Gentle variable roughness following real veins, pores, and gold flecks
                let idx = y * w + x
                let l = lum[idx]
                let edge = min(1.0, hypot(gx, gy) * 1.8)

                var rough = baseRough + spread * edge * 0.45 + spread * (0.5 - l) * 0.35
                if isOnyx && goldMask[idx] > 0.5 {
                    rough -= 0.04
                }
                let rv = UInt8(max(0, min(255, Int(round(max(0.14, min(0.92, rough)) * 255.0)))))
                roughPixels[p]     = rv
                roughPixels[p + 1] = rv
                roughPixels[p + 2] = rv
                roughPixels[p + 3] = 255
            }
        }

        func makeImage(_ pixels: inout [UInt8]) -> CGImage? {
            let data = Data(pixels)
            guard let provider = CGDataProvider(data: data as CFData) else { return nil }
            return CGImage(
                width: w,
                height: h,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: w * 4,
                space: srgb,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
            )
        }

        return (makeImage(&normalPixels), makeImage(&roughPixels))
    }

    static func buildStage(
        preset: StudioStagePreset,
        material: StudioStoneMaterial,
        device: DeviceSpec,
        composition: SceneCompositionPreset,
        screenImage: CGImage? = nil,
        floorReflectionEnabled: Bool = true,
        reliefEnabled: Bool = true
    ) async -> Entity {
        let root = Entity()
        root.name = stageEntityName
        guard preset != .none else { return root }

        let metrics = floorMetrics(for: device, composition: composition)
        let stoneMat = await makeStonePBRMaterial(
            for: material,
            reflectionEnabled: floorReflectionEnabled,
            reliefEnabled: reliefEnabled
        )

        switch preset {
        case .none:
            break
        case .greekColumn:
            buildGreekColumn(into: root, metrics: metrics, material: stoneMat)
        case .stoneBlock:
            buildStoneBlock(into: root, metrics: metrics, material: stoneMat)
        case .ovalCyclorama:
            buildOvalCyclorama(into: root, metrics: metrics, material: stoneMat)
        }

        if floorReflectionEnabled,
           let reflection = await buildFloorReflection(
               screenImage: screenImage,
               device: device,
               composition: composition,
               preset: preset,
               material: material
           ) {
            root.addChild(reflection)
        }

        return root
    }

    // MARK: - Simulated Glossy Stone Floor Reflection

    static func buildFloorReflection(
        screenImage: CGImage?,
        device: DeviceSpec,
        composition: SceneCompositionPreset,
        preset: StudioStagePreset,
        material: StudioStoneMaterial
    ) async -> Entity? {
        guard preset != .none, material != .travertine else { return nil }
        let metrics = floorMetrics(for: device, composition: composition)

        let size = 256
        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))

        // Draw bottom ~55% of screenImage flipped vertically (or a sleek metallic silhouette if nil)
        let drawRect = CGRect(x: size / 8, y: 8, width: (size * 3) / 4, height: size - 16)
        ctx.saveGState()
        if let src = screenImage {
            let srcW = src.width
            let srcH = src.height
            let cropH = max(1, Int(Double(srcH) * 0.55))
            let cropY = max(0, srcH - cropH)
            if let bottomSlice = src.cropping(to: CGRect(x: 0, y: cropY, width: srcW, height: cropH)) {
                ctx.translateBy(x: 0, y: CGFloat(size))
                ctx.scaleBy(x: 1, y: -1)
                let rounded = CGPath(roundedRect: drawRect, cornerWidth: 18, cornerHeight: 18, transform: nil)
                ctx.addPath(rounded)
                ctx.clip()
                ctx.interpolationQuality = .high
                ctx.draw(bottomSlice, in: drawRect)
            }
        } else {
            let grad = CGGradient(
                colorsSpace: cs,
                colors: [
                    CGColor(srgbRed: 0.72, green: 0.78, blue: 0.75, alpha: 0.55),
                    CGColor(srgbRed: 0.25, green: 0.30, blue: 0.28, alpha: 0.15)
                ] as CFArray,
                locations: [0.0, 1.0]
            )
            if let grad {
                ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: CGFloat(size)), end: CGPoint(x: 0, y: 0), options: [])
            }
        }
        ctx.restoreGState()

        guard let rawRef = ctx.makeImage() else { return nil }

        // Soft gaussian blur so the reflection reads as diffused polished stone
        let ciIn = CIImage(cgImage: rawRef).clampedToExtent()
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = ciIn
        blur.radius = 5.5
        let blurredCI = (blur.outputImage ?? ciIn).cropped(to: CGRect(x: 0, y: 0, width: size, height: size))

        // Build organic vertical decay + horizontal soft edge fade mask (0.42 near base -> 0.0 far edge)
        guard let maskCtx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        maskCtx.clear(CGRect(x: 0, y: 0, width: size, height: size))
        let vMaskColors = [
            CGColor(srgbRed: 0.42, green: 0.42, blue: 0.42, alpha: 1.0),
            CGColor(srgbRed: 0.18, green: 0.18, blue: 0.18, alpha: 1.0),
            CGColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 1.0)
        ] as CFArray
        if let vg = CGGradient(colorsSpace: cs, colors: vMaskColors, locations: [0.0, 0.45, 0.96]) {
            maskCtx.drawLinearGradient(vg, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: CGFloat(size)), options: [])
        }
        // Soft radial vignette multiply to kill hard left/right plane edges
        maskCtx.setBlendMode(.multiply)
        let rColors = [
            CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1),
            CGColor(srgbRed: 0.9, green: 0.9, blue: 0.9, alpha: 1),
            CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
        ] as CFArray
        if let rg = CGGradient(colorsSpace: cs, colors: rColors, locations: [0.0, 0.48, 0.98]) {
            let center = CGPoint(x: CGFloat(size) * 0.5, y: CGFloat(size) * 0.25)
            maskCtx.drawRadialGradient(rg, startCenter: center, startRadius: 8, endCenter: center, endRadius: CGFloat(size) * 0.56, options: [])
        }
        guard let maskCG = maskCtx.makeImage() else { return nil }

        let clearCI = CIImage(color: .clear).cropped(to: CGRect(x: 0, y: 0, width: size, height: size))
        let blend = CIFilter.blendWithMask()
        blend.inputImage = blurredCI
        blend.backgroundImage = clearCI
        blend.maskImage = CIImage(cgImage: maskCG)
        guard let finalCI = blend.outputImage?.cropped(to: CGRect(x: 0, y: 0, width: size, height: size)),
              let finalCG = ciContext.createCGImage(finalCI, from: finalCI.extent) else {
            return nil
        }

        guard let tex = try? await TextureResource(
            image: finalCG,
            withName: "chanchan_stage_reflection",
            options: .init(semantic: .color)
        ) else { return nil }

        var mat = UnlitMaterial()
        mat.color = .init(tint: .white, texture: .init(tex))
        let opacity = max(0.10, min(0.32, (1.0 - material.pbrRoughness) * 0.36))
        mat.blending = .transparent(opacity: .init(scale: opacity))

        // Size cleanly inside the top stone face so reflection never overhangs edges
        let planeWidth: Float
        let planeDepth: Float
        switch preset {
        case .none:
            return nil
        case .greekColumn:
            let topRadius = max(metrics.footprintWidth, metrics.footprintDepth) * 0.56
            let abacusSide = topRadius * 2.08
            planeWidth = abacusSide * 0.72
            planeDepth = abacusSide * 0.42
        case .stoneBlock:
            planeWidth = metrics.footprintWidth * 0.88
            planeDepth = metrics.footprintDepth * 0.48
        case .ovalCyclorama:
            planeWidth = metrics.footprintWidth * 1.05
            planeDepth = metrics.footprintDepth * 0.65
        }

        let mesh = MeshResource.generatePlane(width: planeWidth, depth: planeDepth)
        let entity = ModelEntity(mesh: mesh, materials: [mat])
        entity.name = floorReflectionName
        // Flush on stone (0.6mm above stone top, 0.6mm below contact shadow plane at topY + 0.0012)
        entity.position = SIMD3<Float>(0, metrics.topY + 0.0006, metrics.centerZ + planeDepth * 0.36)
        return entity
    }

    // MARK: - 1. Classical Fluted Greek Column (Doric Abacus + Echinus + 20 Flutes + Base)

    private static func buildGreekColumn(
        into parent: Entity,
        metrics: StageMetrics,
        material: PhysicallyBasedMaterial
    ) {
        let topY = metrics.topY
        let cz = metrics.centerZ
        let topRadius = max(metrics.footprintWidth, metrics.footprintDepth) * 0.56
        let shaftRadius = topRadius * 0.76

        // Top chamfered square abacus slab
        let abacusH: Float = 0.015
        let abacusSide = topRadius * 2.08
        let abacusMesh = MeshResource.generateBox(
            width: abacusSide,
            height: abacusH,
            depth: abacusSide,
            cornerRadius: 0.0022
        )
        let abacus = ModelEntity(mesh: abacusMesh, materials: [material])
        abacus.name = "chanchan_stage_abacus"
        abacus.position = SIMD3<Float>(0, topY - abacusH * 0.5, cz)
        parent.addChild(abacus)

        // Subtle stepped echinus/abacus reveal fillet + curved Doric ovolo capital + astragal collar
        let capitalProfile: [(yOffset: Float, radius: Float)] = [
            (-0.0150, topRadius * 0.99),
            (-0.0170, topRadius * 0.97),
            (-0.0205, topRadius * 0.92),
            (-0.0245, topRadius * 0.855),
            (-0.0285, topRadius * 0.805),
            (-0.0318, shaftRadius * 1.035),
            (-0.0342, shaftRadius * 1.062), // projecting astragal collar ring
            (-0.0366, shaftRadius * 1.062),
            (-0.0385, shaftRadius * 1.022),
            (-0.0405, shaftRadius * 1.000)
        ]
        if let capMesh = try? buildLatheMesh(
            name: "chanchan_column_capital",
            profile: capitalProfile,
            segments: 64,
            uvScaleY: 3.0
        ) {
            let capital = ModelEntity(mesh: capMesh, materials: [material])
            capital.position = SIMD3<Float>(0, topY, cz)
            parent.addChild(capital)
        }

        // Authentic 20-flute Doric cylindrical shaft with subtle entasis
        let shaftTopY: Float = topY - 0.040
        let shaftHeight: Float = 0.38
        let fluteCount = 20
        if let shaftMesh = try? buildFlutedShaftMesh(
            name: "chanchan_column_shaft",
            radiusTop: shaftRadius,
            radiusBottom: shaftRadius * 1.045,
            height: shaftHeight,
            fluteCount: fluteCount,
            samplesPerFlute: 8,
            heightRings: 10
        ) {
            let shaft = ModelEntity(mesh: shaftMesh, materials: [material])
            shaft.position = SIMD3<Float>(0, shaftTopY, cz)
            parent.addChild(shaft)
        }

        // Lower Attic torus base collar (visible on wider zoomed-out angles)
        let baseProfile: [(yOffset: Float, radius: Float)] = [
            (-0.360, shaftRadius * 1.04),
            (-0.366, shaftRadius * 1.12),
            (-0.376, shaftRadius * 1.19),
            (-0.388, shaftRadius * 1.18),
            (-0.398, shaftRadius * 1.11),
            (-0.408, shaftRadius * 1.24),
            (-0.420, shaftRadius * 1.26)
        ]
        if let baseMesh = try? buildLatheMesh(
            name: "chanchan_column_base",
            profile: baseProfile,
            segments: 64,
            uvScaleY: 2.5
        ) {
            let base = ModelEntity(mesh: baseMesh, materials: [material])
            base.position = SIMD3<Float>(0, topY, cz)
            parent.addChild(base)
        }
    }

    private static func buildLatheMesh(
        name: String,
        profile: [(yOffset: Float, radius: Float)],
        segments: Int,
        uvScaleY: Float
    ) throws -> MeshResource {
        var positions: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []

        let ringStride = segments + 1
        for (j, pt) in profile.enumerated() {
            let v = Float(j) / max(1, Float(profile.count - 1)) * uvScaleY
            for i in 0...segments {
                let u = Float(i) / Float(segments)
                let theta = u * 2.0 * .pi
                let x = cos(theta) * pt.radius
                let z = sin(theta) * pt.radius
                positions.append(SIMD3<Float>(x, pt.yOffset, z))
                uvs.append(SIMD2<Float>(mirrorPingPong(u * 2.0), mirrorPingPong(v)))
            }
        }

        for j in 0..<(profile.count - 1) {
            for i in 0..<segments {
                let v00 = UInt32(j * ringStride + i)
                let v10 = UInt32(j * ringStride + i + 1)
                let v01 = UInt32((j + 1) * ringStride + i)
                let v11 = UInt32((j + 1) * ringStride + i + 1)
                // Outward-facing winding: (v10 - v00) × (v01 - v00) points radially outward
                indices.append(contentsOf: [v00, v10, v01, v10, v11, v01])
            }
        }

        let normals = computeSmoothNormals(positions: positions, indices: indices)
        var desc = MeshDescriptor(name: name)
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffer(uvs)
        desc.primitives = .triangles(indices)
        return try MeshResource.generate(from: [desc])
    }

    private static func buildFlutedShaftMesh(
        name: String,
        radiusTop: Float,
        radiusBottom: Float,
        height: Float,
        fluteCount: Int,
        samplesPerFlute: Int,
        heightRings: Int
    ) throws -> MeshResource {
        let totalSegs = fluteCount * samplesPerFlute
        let ringStride = totalSegs + 1
        var positions: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []

        let fluteDepthFactor: Float = 0.078

        for j in 0...heightRings {
            let t = Float(j) / Float(heightRings)
            let y = -t * height
            // Classical entasis: subtle convex swell along column shaft
            let entasis = sin(t * .pi) * 0.015
            let baseR = radiusTop + (radiusBottom - radiusTop) * t + radiusTop * entasis
            let fluteDepth = baseR * fluteDepthFactor

            for i in 0...totalSegs {
                let u = Float(i) / Float(totalSegs)
                let theta = u * 2.0 * .pi
                let flutePhase = (Float(i % samplesPerFlute)) / Float(samplesPerFlute)
                // Smooth concave semicircular channel meeting sharp arris ridges at p=0 and p=1
                let groove = sin(flutePhase * .pi) * fluteDepth
                let r = baseR - groove

                positions.append(SIMD3<Float>(cos(theta) * r, y, sin(theta) * r))
                uvs.append(SIMD2<Float>(mirrorPingPong(u * 2.0), mirrorPingPong(t * 2.0)))
            }
        }

        for j in 0..<heightRings {
            for i in 0..<totalSegs {
                let v00 = UInt32(j * ringStride + i)
                let v10 = UInt32(j * ringStride + i + 1)
                let v01 = UInt32((j + 1) * ringStride + i)
                let v11 = UInt32((j + 1) * ringStride + i + 1)
                indices.append(contentsOf: [v00, v10, v01, v10, v11, v01])
            }
        }

        let normals = computeSmoothNormals(positions: positions, indices: indices)
        var desc = MeshDescriptor(name: name)
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffer(uvs)
        desc.primitives = .triangles(indices)
        return try MeshResource.generate(from: [desc])
    }

    // MARK: - 2. Minimalist Beveled Architectural Stone Block

    private static func buildStoneBlock(
        into parent: Entity,
        metrics: StageMetrics,
        material: PhysicallyBasedMaterial
    ) {
        let blockW = metrics.footprintWidth * 1.18
        let blockD = metrics.footprintDepth * 1.18
        let blockH: Float = 0.28
        let mesh = MeshResource.generateBox(
            width: blockW,
            height: blockH,
            depth: blockD,
            cornerRadius: 0.0045
        )
        let block = ModelEntity(mesh: mesh, materials: [material])
        block.name = "chanchan_stone_block"
        block.position = SIMD3<Float>(0, metrics.topY - blockH * 0.5, metrics.centerZ)
        parent.addChild(block)
    }

    // MARK: - 3. 360° Curved Oval Stone Cyclorama (Seamless Floor → Fillet → Wall → Top Curve)

    private static func buildOvalCyclorama(
        into parent: Entity,
        metrics: StageMetrics,
        material: PhysicallyBasedMaterial
    ) {
        let rx: Float = 1.12
        let rz: Float = 0.92
        let segments = 72

        // Profile rings (rScale in [0, 1], yOffset >= 0 above floor)
        var profile: [(rScale: Float, yOffset: Float)] = []
        // Flat oval floor
        for k in 1...6 {
            let f = Float(k) / 6.0
            profile.append((rScale: 0.02 + f * 0.54, yOffset: 0.0))
        }
        // Seamless quarter-circle sweep fillet (r: 0.56 → 1.0, y: 0 → 0.38)
        let filletSteps = 12
        for k in 1...filletSteps {
            let a = (Float(k) / Float(filletSteps)) * (.pi * 0.5)
            let rS = 0.56 + sin(a) * 0.44
            let yO = (1.0 - cos(a)) * 0.38
            profile.append((rScale: rS, yOffset: yO))
        }
        // Tall vertical oval wall
        for k in 1...5 {
            let f = Float(k) / 5.0
            profile.append((rScale: 1.0, yOffset: 0.38 + f * 0.87))
        }
        // Subtle inward dome lip at top so steep camera pitches never expose an open edge
        let topSteps = 5
        for k in 1...topSteps {
            let a = (Float(k) / Float(topSteps)) * (.pi * 0.42)
            let rS = 1.0 - (1.0 - cos(a)) * 0.45
            let yO = 1.25 + sin(a) * 0.25
            profile.append((rScale: rS, yOffset: yO))
        }

        var positions: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []

        // Vertex 0: center cap on floor
        positions.append(SIMD3<Float>(0, 0, 0))
        uvs.append(SIMD2<Float>(0.5, 0.5))

        let ringStride = segments + 1
        for pt in profile {
            for i in 0...segments {
                let theta = (Float(i) / Float(segments)) * 2.0 * .pi
                let x = cos(theta) * rx * pt.rScale
                let z = sin(theta) * rz * pt.rScale
                let y = pt.yOffset
                positions.append(SIMD3<Float>(x, y, z))
                // Seamless mirrored planar-blended UVs (no pole pinch, continuous veins up the wall)
                let u = mirrorPingPong(0.5 + x * 0.55)
                let v = mirrorPingPong(0.5 + (z - y * 0.65) * 0.55)
                uvs.append(SIMD2<Float>(u, v))
            }
        }

        // Center fan (normals pointing +Y upward)
        for i in 0..<segments {
            let a = UInt32(1 + i)
            let b = UInt32(1 + i + 1)
            indices.append(contentsOf: [0, b, a])
        }

        // Quad strips (normals pointing +Y on floor and INWARD on oval wall)
        for j in 0..<(profile.count - 1) {
            let rowA = 1 + j * ringStride
            let rowB = 1 + (j + 1) * ringStride
            for i in 0..<segments {
                let v00 = UInt32(rowA + i)
                let v10 = UInt32(rowA + i + 1)
                let v01 = UInt32(rowB + i)
                let v11 = UInt32(rowB + i + 1)
                indices.append(contentsOf: [v00, v10, v01, v10, v11, v01])
            }
        }

        let normals = computeSmoothNormals(positions: positions, indices: indices)
        var desc = MeshDescriptor(name: "chanchan_oval_cyclorama")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffer(uvs)
        desc.primitives = .triangles(indices)

        guard let mesh = try? MeshResource.generate(from: [desc]) else { return }
        let cyc = ModelEntity(mesh: mesh, materials: [material])
        cyc.name = "chanchan_oval_cyclorama"
        cyc.position = SIMD3<Float>(0, metrics.topY, metrics.centerZ)
        parent.addChild(cyc)
    }

    // MARK: - Helpers

    private static func mirrorPingPong(_ value: Float) -> Float {
        let m = value.truncatingRemainder(dividingBy: 2.0)
        let pos = m < 0 ? m + 2.0 : m
        return pos <= 1.0 ? pos : 2.0 - pos
    }

    private static func computeSmoothNormals(
        positions: [SIMD3<Float>],
        indices: [UInt32]
    ) -> [SIMD3<Float>] {
        var accum = [SIMD3<Float>](repeating: .zero, count: positions.count)
        var idx = 0
        while idx + 2 < indices.count {
            let i0 = Int(indices[idx])
            let i1 = Int(indices[idx + 1])
            let i2 = Int(indices[idx + 2])
            let e1 = positions[i1] - positions[i0]
            let e2 = positions[i2] - positions[i0]
            let faceN = simd_cross(e1, e2)
            accum[i0] += faceN
            accum[i1] += faceN
            accum[i2] += faceN
            idx += 3
        }
        return accum.map { n in
            let len = simd_length(n)
            return len > 1e-7 ? (n / len) : SIMD3<Float>(0, 1, 0)
        }
    }
}
