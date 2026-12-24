import AppKit
import CoreGraphics
import RealityKit
import simd

@MainActor
enum StudioLightingBuilder {
    static let lightRigName = "chanchan_light_rig"
    static let iblEntityName = "chanchan_studio_ibl"
    static let contactShadowName = "chanchan_contact_shadow"

    private static var cachedEnvironments: [StudioLightingPreset: EnvironmentResource] = [:]

    private struct StudioDiffuserPanel {
        let dir: SIMD3<Float>
        let right: SIMD3<Float>
        let up: SIMD3<Float>
        let halfW: Float
        let halfH: Float
        let feather: Float
        let radiance: SIMD3<Float>
    }

    /// Generates and caches a true 32-bit floating-point HDRI equirectangular studio tent
    /// built with angled softbox diffusers and indirect bounce panels.
    /// Produces silky, moving glass reflections across BOTH front and back glass with deep OLED blacks
    /// and zero harsh directional glare hotspots.
    static func studioEnvironment(for preset: StudioLightingPreset) async throws -> EnvironmentResource {
        if let cached = cachedEnvironments[preset] {
            return cached
        }

        let width = 1024
        let height = 512
        var floats = [Float](repeating: 0, count: width * height * 4)

        let (roomFloor, roomCeiling, panels) = diffuserConfiguration(for: preset)

        @inline(__always)
        func smoothstep(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
            let t = max(0, min(1, (x - e0) / max(1e-5, e1 - e0)))
            return t * t * (3 - 2 * t)
        }

        for y in 0..<height {
            let v = Float(y) / Float(height - 1) // 0 = zenith (+Y), 0.5 = horizon, 1 = nadir (-Y)
            let theta = v * .pi
            let sinT = sin(theta)
            let cosT = cos(theta)
            let amb = roomFloor + (1.0 - v) * (roomCeiling - roomFloor)

            for x in 0..<width {
                let u = Float(x) / Float(width - 1)
                let phi = (u - 0.5) * 2.0 * .pi
                let ray = SIMD3<Float>(sinT * sin(phi), cosT, sinT * cos(phi))

                var rgb = SIMD3<Float>(amb * 0.94, amb * 0.97, amb * 1.04)

                for p in panels {
                    let d = simd_dot(ray, p.dir)
                    guard d > 0.15 else { continue }
                    let localX = simd_dot(ray, p.right) / d
                    let localY = simd_dot(ray, p.up) / d
                    let angX = atan(abs(localX))
                    let angY = atan(abs(localY))

                    let mX = 1.0 - smoothstep(p.halfW - p.feather, p.halfW + p.feather, angX)
                    let mY = 1.0 - smoothstep(p.halfH - p.feather, p.halfH + p.feather, angY)
                    rgb += p.radiance * (mX * mY)
                }

                let idx = (y * width + x) * 4
                floats[idx + 0] = rgb.x
                floats[idx + 1] = rgb.y
                floats[idx + 2] = rgb.z
                floats[idx + 3] = 1.0
            }
        }

        let data = floats.withUnsafeBytes { Data($0) }
        guard let provider = CGDataProvider(data: data as CFData),
              let colorSpace = CGColorSpace(name: CGColorSpace.extendedLinearSRGB)
        else {
            throw ScreenTextureError.contextCreationFailed
        }

        let bitmapInfo = CGBitmapInfo(rawValue:
            CGBitmapInfo.floatComponents.rawValue |
            CGBitmapInfo.byteOrder32Little.rawValue |
            CGImageAlphaInfo.premultipliedLast.rawValue
        )

        guard let hdriImage = CGImage(
            width: width,
            height: height,
            bitsPerComponent: 32,
            bitsPerPixel: 128,
            bytesPerRow: width * 16,
            space: colorSpace,
            bitmapInfo: bitmapInfo,
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        ) else {
            throw ScreenTextureError.contextCreationFailed
        }

        let env = try await EnvironmentResource(
            equirectangular: hdriImage,
            withName: "chanchan_hdri_diffuser_\(preset.rawValue)"
        )
        cachedEnvironments[preset] = env
        return env
    }

    private static func makePanel(
        azimuthDeg: Float,
        elevationDeg: Float,
        rollDeg: Float,
        halfW: Float,
        halfH: Float,
        feather: Float,
        radiance: SIMD3<Float>
    ) -> StudioDiffuserPanel {
        let az = azimuthDeg * .pi / 180.0
        let el = elevationDeg * .pi / 180.0
        let dir = simd_normalize(SIMD3<Float>(cos(el) * sin(az), sin(el), cos(el) * cos(az)))
        let worldUp = abs(dir.y) > 0.95 ? SIMD3<Float>(0, 0, 1) : SIMD3<Float>(0, 1, 0)
        let baseRight = simd_normalize(simd_cross(worldUp, dir))
        let baseUp = simd_normalize(simd_cross(dir, baseRight))
        let r = rollDeg * .pi / 180.0
        let right = baseRight * cos(r) + baseUp * sin(r)
        let up = -baseRight * sin(r) + baseUp * cos(r)
        return StudioDiffuserPanel(
            dir: dir,
            right: right,
            up: up,
            halfW: halfW,
            halfH: halfH,
            feather: feather,
            radiance: radiance
        )
    }

    private static func diffuserConfiguration(
        for preset: StudioLightingPreset
    ) -> (roomFloor: Float, roomCeiling: Float, panels: [StudioDiffuserPanel]) {
        switch preset {
        case .studioSoft:
            return (
                roomFloor: 0.014,
                roomCeiling: 0.052,
                panels: [
                    // 1. Overhead studio diffuser canopy (sculpts top chamfer & tilted screens)
                    makePanel(azimuthDeg: 0, elevationDeg: 74, rollDeg: 0, halfW: 0.85, halfH: 0.24, feather: 0.12, radiance: [3.2, 3.25, 3.4]),
                    // 2. Front-right angled strip-box diffuser (silky diagonal sweep across glass at Hero Left!)
                    makePanel(azimuthDeg: 27, elevationDeg: -2, rollDeg: 34, halfW: 0.048, halfH: 0.46, feather: 0.024, radiance: [2.8, 3.0, 3.3]),
                    // 3. Front-left warm bounce diffuser (silky sweep across glass at Hero Right!)
                    makePanel(azimuthDeg: -27, elevationDeg: 2, rollDeg: -34, halfW: 0.048, halfH: 0.46, feather: 0.024, radiance: [2.4, 2.35, 2.25]),
                    // 4. Secondary indirect side-front panels for wide orbit angles
                    makePanel(azimuthDeg: 54, elevationDeg: 8, rollDeg: 24, halfW: 0.055, halfH: 0.48, feather: 0.028, radiance: [2.5, 2.6, 2.8]),
                    makePanel(azimuthDeg: -54, elevationDeg: 8, rollDeg: -24, halfW: 0.055, halfH: 0.48, feather: 0.028, radiance: [2.3, 2.4, 2.6]),
                    // 5. Left & right vertical rim softboxes (crisp metallic titanium rail highlights)
                    makePanel(azimuthDeg: -92, elevationDeg: 10, rollDeg: 0, halfW: 0.12, halfH: 0.65, feather: 0.07, radiance: [3.6, 3.8, 4.1]),
                    makePanel(azimuthDeg: 95, elevationDeg: 12, rollDeg: 0, halfW: 0.12, halfH: 0.65, feather: 0.07, radiance: [3.2, 3.1, 2.9]),
                    // 6. Symmetrical rear strip diffusers (identical physical glass response on rear glass!)
                    makePanel(azimuthDeg: 153, elevationDeg: 4, rollDeg: 32, halfW: 0.055, halfH: 0.46, feather: 0.028, radiance: [3.0, 3.1, 3.4]),
                    makePanel(azimuthDeg: -153, elevationDeg: -4, rollDeg: -32, halfW: 0.055, halfH: 0.46, feather: 0.028, radiance: [2.5, 2.45, 2.4])
                ]
            )

        case .dramaticRim:
            return (
                roomFloor: 0.008,
                roomCeiling: 0.028,
                panels: [
                    makePanel(azimuthDeg: 0, elevationDeg: 76, rollDeg: 0, halfW: 0.75, halfH: 0.18, feather: 0.10, radiance: [2.8, 3.0, 3.4]),
                    makePanel(azimuthDeg: 28, elevationDeg: -2, rollDeg: 36, halfW: 0.044, halfH: 0.48, feather: 0.022, radiance: [1.8, 2.8, 4.2]),
                    makePanel(azimuthDeg: -28, elevationDeg: 2, rollDeg: -36, halfW: 0.044, halfH: 0.48, feather: 0.022, radiance: [3.8, 2.2, 1.5]),
                    makePanel(azimuthDeg: -95, elevationDeg: 12, rollDeg: 0, halfW: 0.11, halfH: 0.66, feather: 0.06, radiance: [2.4, 3.8, 5.2]),
                    makePanel(azimuthDeg: 95, elevationDeg: 10, rollDeg: 0, halfW: 0.11, halfH: 0.66, feather: 0.06, radiance: [4.8, 2.8, 1.9]),
                    makePanel(azimuthDeg: 152, elevationDeg: 5, rollDeg: 30, halfW: 0.052, halfH: 0.46, feather: 0.026, radiance: [2.0, 3.0, 4.4]),
                    makePanel(azimuthDeg: -152, elevationDeg: -5, rollDeg: -30, halfW: 0.052, halfH: 0.46, feather: 0.026, radiance: [4.0, 2.4, 1.7])
                ]
            )

        case .cleanDaylight:
            return (
                roomFloor: 0.032,
                roomCeiling: 0.095,
                panels: [
                    makePanel(azimuthDeg: 0, elevationDeg: 72, rollDeg: 0, halfW: 0.95, halfH: 0.30, feather: 0.14, radiance: [3.8, 3.9, 4.1]),
                    makePanel(azimuthDeg: 26, elevationDeg: 0, rollDeg: 30, halfW: 0.054, halfH: 0.48, feather: 0.030, radiance: [3.4, 3.5, 3.7]),
                    makePanel(azimuthDeg: -26, elevationDeg: 0, rollDeg: -30, halfW: 0.054, halfH: 0.48, feather: 0.030, radiance: [3.2, 3.25, 3.3]),
                    makePanel(azimuthDeg: -90, elevationDeg: 14, rollDeg: 0, halfW: 0.16, halfH: 0.65, feather: 0.09, radiance: [4.0, 4.1, 4.3]),
                    makePanel(azimuthDeg: 90, elevationDeg: 14, rollDeg: 0, halfW: 0.16, halfH: 0.65, feather: 0.09, radiance: [3.8, 3.85, 3.9]),
                    makePanel(azimuthDeg: 154, elevationDeg: 4, rollDeg: 28, halfW: 0.060, halfH: 0.48, feather: 0.032, radiance: [3.5, 3.55, 3.7]),
                    makePanel(azimuthDeg: -154, elevationDeg: -4, rollDeg: -28, halfW: 0.060, halfH: 0.48, feather: 0.032, radiance: [3.2, 3.2, 3.3])
                ]
            )

        case .architecturalLoft:
            return (
                roomFloor: 0.022,
                roomCeiling: 0.068,
                panels: [
                    // 2x2 architectural window-pane grid with crisp mullion dark gaps
                    makePanel(azimuthDeg: 22, elevationDeg: 18, rollDeg: 10, halfW: 0.09, halfH: 0.16, feather: 0.016, radiance: [3.7, 3.55, 3.25]),
                    makePanel(azimuthDeg: 38, elevationDeg: 18, rollDeg: 10, halfW: 0.09, halfH: 0.16, feather: 0.016, radiance: [3.6, 3.45, 3.15]),
                    makePanel(azimuthDeg: 22, elevationDeg: -8, rollDeg: 10, halfW: 0.09, halfH: 0.16, feather: 0.016, radiance: [3.1, 2.95, 2.7]),
                    makePanel(azimuthDeg: 38, elevationDeg: -8, rollDeg: 10, halfW: 0.09, halfH: 0.16, feather: 0.016, radiance: [3.0, 2.85, 2.6]),
                    // Cool overhead skylight + soft warm floor bounce
                    makePanel(azimuthDeg: -18, elevationDeg: 72, rollDeg: 0, halfW: 0.72, halfH: 0.22, feather: 0.12, radiance: [2.6, 2.9, 3.5]),
                    makePanel(azimuthDeg: -60, elevationDeg: -28, rollDeg: 0, halfW: 0.45, halfH: 0.20, feather: 0.14, radiance: [1.5, 1.35, 1.15]),
                    // Opposite side rim & rear mullion bounce for 360° orbit consistency
                    makePanel(azimuthDeg: -98, elevationDeg: 10, rollDeg: 0, halfW: 0.10, halfH: 0.56, feather: 0.06, radiance: [2.7, 2.85, 3.1]),
                    makePanel(azimuthDeg: 152, elevationDeg: 12, rollDeg: 16, halfW: 0.09, halfH: 0.28, feather: 0.022, radiance: [3.2, 3.1, 2.9]),
                    makePanel(azimuthDeg: -148, elevationDeg: -4, rollDeg: -16, halfW: 0.07, halfH: 0.26, feather: 0.022, radiance: [2.4, 2.3, 2.15])
                ]
            )

        case .neonCyber:
            return (
                roomFloor: 0.006,
                roomCeiling: 0.018,
                panels: [
                    // Controlled slim cyan, magenta, and electric violet light tubes
                    makePanel(azimuthDeg: 28, elevationDeg: 4, rollDeg: 34, halfW: 0.036, halfH: 0.48, feather: 0.018, radiance: [0.6, 3.6, 4.4]),
                    makePanel(azimuthDeg: -28, elevationDeg: -2, rollDeg: -34, halfW: 0.036, halfH: 0.48, feather: 0.018, radiance: [4.2, 0.9, 3.2]),
                    makePanel(azimuthDeg: 0, elevationDeg: 74, rollDeg: 0, halfW: 0.60, halfH: 0.12, feather: 0.08, radiance: [2.2, 1.1, 4.4]),
                    // Intense side edge tubes for metallic chamfer glow
                    makePanel(azimuthDeg: -94, elevationDeg: 10, rollDeg: 0, halfW: 0.09, halfH: 0.68, feather: 0.05, radiance: [0.6, 3.6, 4.4]),
                    makePanel(azimuthDeg: 94, elevationDeg: 10, rollDeg: 0, halfW: 0.09, halfH: 0.68, feather: 0.05, radiance: [4.2, 0.9, 3.2]),
                    // Rear neon strips for back-glass reflections
                    makePanel(azimuthDeg: 152, elevationDeg: 6, rollDeg: 30, halfW: 0.042, halfH: 0.48, feather: 0.020, radiance: [0.6, 3.4, 4.2]),
                    makePanel(azimuthDeg: -152, elevationDeg: -4, rollDeg: -30, halfW: 0.042, halfH: 0.48, feather: 0.020, radiance: [4.0, 0.85, 3.1])
                ]
            )

        case .goldenSunset:
            return (
                roomFloor: 0.018,
                roomCeiling: 0.042,
                panels: [
                    // Warm amber low-angle horizon diffuser
                    makePanel(azimuthDeg: 32, elevationDeg: -4, rollDeg: 28, halfW: 0.068, halfH: 0.44, feather: 0.036, radiance: [4.2, 2.2, 1.1]),
                    // Soft rose-gold fill
                    makePanel(azimuthDeg: -28, elevationDeg: 8, rollDeg: -30, halfW: 0.062, halfH: 0.44, feather: 0.036, radiance: [3.4, 2.0, 1.8]),
                    // Cool twilight indigo overhead bounce
                    makePanel(azimuthDeg: 0, elevationDeg: 74, rollDeg: 0, halfW: 0.88, halfH: 0.24, feather: 0.14, radiance: [1.2, 1.6, 2.8]),
                    // Metallic rail horizon highlights
                    makePanel(azimuthDeg: 96, elevationDeg: 4, rollDeg: 0, halfW: 0.15, halfH: 0.56, feather: 0.08, radiance: [4.2, 2.2, 1.1]),
                    makePanel(azimuthDeg: -96, elevationDeg: 14, rollDeg: 0, halfW: 0.13, halfH: 0.58, feather: 0.08, radiance: [1.5, 1.9, 3.1]),
                    // Rear glass sunset bounce
                    makePanel(azimuthDeg: 150, elevationDeg: -2, rollDeg: 28, halfW: 0.065, halfH: 0.44, feather: 0.034, radiance: [4.0, 2.1, 1.1]),
                    makePanel(azimuthDeg: -150, elevationDeg: 8, rollDeg: -28, halfW: 0.058, halfH: 0.44, feather: 0.034, radiance: [2.8, 1.9, 2.1])
                ]
            )
        }
    }

    /// Creates an ImageBasedLight entity using the shared 32-bit float HDRI studio diffuser tent.
    static func buildIBLLightEntity(
        environment: EnvironmentResource,
        intensityMultiplier: Float,
        rotationDegrees: Float = 0
    ) -> Entity {
        let iblEntity = Entity()
        iblEntity.name = iblEntityName
        let exponent = log2(max(0.2, intensityMultiplier))
        var iblComp = ImageBasedLightComponent(
            source: .single(environment),
            intensityExponent: exponent
        )
        iblComp.inheritsRotation = true
        iblEntity.components.set(iblComp)
        updateIBLRotation(rotationDegrees, on: iblEntity)
        return iblEntity
    }

    /// Rotates the active HDRI environment around the vertical Y axis for zero-rebuild reflection adjustment.
    static func updateIBLRotation(_ rotationDegrees: Float, on iblEntity: Entity?) {
        iblEntity?.orientation = simd_quatf(angle: rotationDegrees * .pi / 180.0, axis: [0, 1, 0])
    }

    /// Attaches an explicit IBL receiver to the device so RealityView uses OUR HDRI diffuser studio
    /// (instead of RealityView's hidden default environment), ensuring 1:1 parity with RealityRenderer.
    static func bindIBLReceiver(on target: Entity, lightEntity: Entity) {
        target.components.set(ImageBasedLightReceiverComponent(imageBasedLight: lightEntity))
    }

    /// Light indirect-only rim accent rig. All primary glass & metallic reflections are driven by the
    /// 32-bit float HDRI studio diffusers so reflections glide smoothly without pinpoint glare hotspots.
    /// When `castsShadows` is true (used with 3D architectural stone stages), adds a soft overhead
    /// shadow-casting key light so the device projects real dynamic shadows across the stone grain.
    static func buildLightRig(
        preset: StudioLightingPreset,
        intensityMultiplier: Float,
        castsShadows: Bool = false
    ) -> Entity {
        let rig = Entity()
        rig.name = lightRigName

        let scale = max(0.15, intensityMultiplier)

        switch preset {
        case .studioSoft:
            rig.addChild(makeDirectionalLight(
                name: "indirect_rim_left",
                color: NSColor(srgbRed: 0.94, green: 0.97, blue: 1.0, alpha: 1),
                intensity: 220 * scale,
                position: [-0.80, 0.45, -0.15]
            ))
            rig.addChild(makeDirectionalLight(
                name: "indirect_rim_right",
                color: NSColor(srgbRed: 1.0, green: 0.96, blue: 0.92, alpha: 1),
                intensity: 180 * scale,
                position: [0.80, 0.30, -0.15]
            ))

        case .dramaticRim:
            rig.addChild(makeDirectionalLight(
                name: "rim_cool",
                color: NSColor(srgbRed: 0.48, green: 0.76, blue: 1.0, alpha: 1),
                intensity: 420 * scale,
                position: [-0.75, 0.40, -0.35]
            ))
            rig.addChild(makeDirectionalLight(
                name: "rim_warm",
                color: NSColor(srgbRed: 1.0, green: 0.70, blue: 0.50, alpha: 1),
                intensity: 340 * scale,
                position: [0.75, -0.12, -0.35]
            ))

        case .cleanDaylight:
            rig.addChild(makeDirectionalLight(
                name: "indirect_top",
                color: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1),
                intensity: 260 * scale,
                position: [-0.45, 0.85, -0.10]
            ))

        case .architecturalLoft:
            rig.addChild(makeDirectionalLight(
                name: "loft_window_warm",
                color: NSColor(srgbRed: 1.0, green: 0.94, blue: 0.86, alpha: 1),
                intensity: 280 * scale,
                position: [0.75, 0.50, -0.12]
            ))
            rig.addChild(makeDirectionalLight(
                name: "loft_sky_cool",
                color: NSColor(srgbRed: 0.80, green: 0.88, blue: 1.0, alpha: 1),
                intensity: 170 * scale,
                position: [-0.65, 0.72, -0.20]
            ))

        case .neonCyber:
            rig.addChild(makeDirectionalLight(
                name: "neon_cyan_rim",
                color: NSColor(srgbRed: 0.18, green: 0.92, blue: 1.0, alpha: 1),
                intensity: 340 * scale,
                position: [-0.80, 0.32, -0.32]
            ))
            rig.addChild(makeDirectionalLight(
                name: "neon_magenta_rim",
                color: NSColor(srgbRed: 1.0, green: 0.24, blue: 0.78, alpha: 1),
                intensity: 320 * scale,
                position: [0.80, -0.10, -0.32]
            ))

        case .goldenSunset:
            rig.addChild(makeDirectionalLight(
                name: "sunset_amber_key",
                color: NSColor(srgbRed: 1.0, green: 0.62, blue: 0.34, alpha: 1),
                intensity: 340 * scale,
                position: [0.82, 0.12, -0.22]
            ))
            rig.addChild(makeDirectionalLight(
                name: "sunset_twilight_fill",
                color: NSColor(srgbRed: 0.52, green: 0.60, blue: 0.98, alpha: 1),
                intensity: 190 * scale,
                position: [-0.72, 0.65, -0.28]
            ))
        }

        if castsShadows {
            let shadowKey = makeDirectionalLight(
                name: "stage_shadow_caster",
                color: NSColor(srgbRed: 1.0, green: 0.99, blue: 0.97, alpha: 1),
                intensity: 260 * scale,
                position: [-0.42, 0.92, 0.42]
            )
            let shadow = DirectionalLightComponent.Shadow(
                maximumDistance: 1.6,
                depthBias: 1.5
            )
            shadowKey.components.set(shadow)
            rig.addChild(shadowKey)
        }

        return rig
    }

    /// Creates a soft floating contact shadow plane underneath the device or multi-device composition.
    static func buildContactShadow(
        for device: DeviceSpec,
        composition: SceneCompositionPreset = .single,
        shadowTexture: TextureResource?
    ) -> Entity {
        let shadowEntity = Entity()
        shadowEntity.name = contactShadowName

        guard let shadowTexture else { return shadowEntity }

        var mat = UnlitMaterial()
        mat.color = .init(tint: .white, texture: .init(shadowTexture))
        mat.blending = .transparent(opacity: .init(scale: 0.72))

        let planeWidth: Float
        let planeDepth: Float
        let posY: Float
        let posZ: Float
        if composition != .single {
            planeWidth = 0.28
            planeDepth = 0.20
            posY = -0.072
            posZ = 0.014
        } else {
            switch device.formFactor {
            case .laptop:
                planeWidth = device.width * 1.38
                planeDepth = 0.175
                posY = -0.064
                posZ = 0.014
            case .tablet:
                planeWidth = device.width * 1.45
                planeDepth = device.width * 0.85
                posY = -(device.height * 0.5 + 0.018)
                posZ = 0
            case .phone:
                planeWidth = max(0.11, device.width * 1.85)
                planeDepth = max(0.08, device.width * 1.15)
                posY = -(device.height * 0.5 + 0.016)
                posZ = 0
            }
        }

        let mesh = MeshResource.generatePlane(width: planeWidth, depth: planeDepth)
        let model = ModelEntity(mesh: mesh, materials: [mat])
        model.position = SIMD3<Float>(0, posY, posZ)
        shadowEntity.addChild(model)
        return shadowEntity
    }

    /// Applies the exact CameraPose to a PerspectiveCamera entity.
    static func applyCameraPose(_ pose: CameraPose, to camera: PerspectiveCamera) {
        let (position, target) = pose.cameraTransform()
        camera.look(at: target, from: position, relativeTo: nil)
        var component = camera.camera
        component.fieldOfViewInDegrees = pose.fov
        component.fieldOfViewOrientation = .vertical
        component.near = 0.05
        component.far = 4.0
        camera.camera = component
    }

    private static func makeDirectionalLight(
        name: String,
        color: NSColor,
        intensity: Float,
        position: SIMD3<Float>
    ) -> Entity {
        let entity = Entity()
        entity.name = name
        var light = DirectionalLightComponent(color: color, intensity: intensity)
        light.isRealWorldProxy = false
        entity.components.set(light)
        entity.look(at: .zero, from: position, relativeTo: nil)
        return entity
    }
}
