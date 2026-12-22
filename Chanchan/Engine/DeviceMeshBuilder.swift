import AppKit
import RealityKit
import simd

@MainActor
enum DeviceMeshBuilder {
    static let screenEntityName = "chanchan_screen_surface"
    static let chassisEntityName = "chanchan_chassis"
    static let backGlassEntityName = "chanchan_back_glass"

    /// Builds a complete procedural 3D smartphone (iOS or Android) with realistic corners,
    /// metallic rails (or minimalist matte Clay finish), side buttons, front cutout, rear cameras, and a UV-exact screen mesh.
    static func buildProceduralDevice(
        spec: DeviceSpec,
        finish: DeviceFinish,
        screenMaterial: RealityKit.Material,
        clayColor: RGBAColor? = nil
    ) throws -> Entity {
        let root = Entity()
        root.name = "chanchan_device_root"

        let isClay = clayColor != nil
        let frameMat = clayColor.map { makeClayMaterial(color: $0) } ?? makeFrameMaterial(finish: finish)
        let backMat = clayColor.map { makeClayMaterial(color: $0) } ?? makeBackGlassMaterial(finish: finish)
        let bezelMat = clayColor.map { makeClayMaterial(color: $0) } ?? makeGlossyBlackMaterial(roughness: 0.18)

        // 1. Metallic outer frame (extruded rounded rectangle with chamfered edges)
        let chassisMesh = try makeExtrudedRoundedRectMesh(
            name: chassisEntityName,
            width: spec.width,
            height: spec.height,
            depth: spec.depth,
            cornerRadius: spec.cornerRadius,
            bevel: 0.0009
        )
        let chassisEntity = ModelEntity(mesh: chassisMesh, materials: [frameMat])
        chassisEntity.name = chassisEntityName
        root.addChild(chassisEntity)

        // 2. Back satin glass inset plate (-Z) — clean Z clearance to prevent depth-buffer Z-fighting
        let backInset: Float = 0.0014
        let backMesh = try makeRoundedPlateMesh(
            name: backGlassEntityName,
            width: spec.width - backInset * 2,
            height: spec.height - backInset * 2,
            cornerRadius: max(0.001, spec.cornerRadius - backInset),
            facingForward: false
        )
        let backEntity = ModelEntity(mesh: backMesh, materials: [backMat])
        backEntity.name = backGlassEntityName
        backEntity.position = SIMD3<Float>(0, 0, -(spec.depth * 0.5 + 0.00022))
        root.addChild(backEntity)

        // 3. Front glossy black bezel glass (+Z)
        let bezelInset: Float = 0.0010
        let frontBezelMesh = try makeRoundedPlateMesh(
            name: "front_bezel",
            width: spec.width - bezelInset * 2,
            height: spec.height - bezelInset * 2,
            cornerRadius: max(0.001, spec.cornerRadius - bezelInset),
            facingForward: true
        )
        let frontBezelEntity = ModelEntity(mesh: frontBezelMesh, materials: [bezelMat])
        frontBezelEntity.position = SIMD3<Float>(0, 0, spec.depth * 0.5 + 0.00022)
        root.addChild(frontBezelEntity)

        // 4. Active display surface (exact 0..1 UVs, rounded display corners)
        let screenMesh = try makeRoundedPlateMesh(
            name: screenEntityName,
            width: spec.screenWidth,
            height: spec.screenHeight,
            cornerRadius: spec.screenCornerRadius,
            facingForward: true
        )
        let screenEntity = ModelEntity(mesh: screenMesh, materials: [screenMaterial])
        screenEntity.name = screenEntityName
        screenEntity.position = SIMD3<Float>(0, 0, spec.depth * 0.5 + 0.00046)
        root.addChild(screenEntity)

        // 5. Front camera cutout (Dynamic Island or Punch-Hole) — skip on clean Clay mode for minimal aesthetic
        if !isClay {
            addFrontCutout(to: root, spec: spec)
        }

        // 6. Side hardware buttons
        addSideButtons(to: root, spec: spec, material: frameMat)

        // 7. Rear camera module (signature per device)
        if !isClay {
            try addRearCameraModule(to: root, spec: spec, finish: finish, frameMat: frameMat)
        }

        return root
    }

    /// Loads an external .usdz model, normalizes its scale to match studio camera framing,
    /// and attempts to apply the screen material to any mesh named "screen" or "display".
    static func loadCustomUSDZ(
        from url: URL,
        screenMaterial: RealityKit.Material
    ) async throws -> Entity {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }

        let loaded = try await Entity(contentsOf: url)
        let wrapper = Entity()
        wrapper.name = "chanchan_custom_usdz_root"

        // Normalize visual bounds so height is ~0.15m centered at origin.
        let bounds = loaded.visualBounds(relativeTo: nil)
        let extents = bounds.extents
        let maxDim = max(extents.x, max(extents.y, extents.z))
        if maxDim > 0.0001 {
            let targetHeight: Float = 0.152
            let scale = targetHeight / maxDim
            loaded.scale = SIMD3<Float>(repeating: scale)
            let scaledCenter = bounds.center * scale
            loaded.position = -scaledCenter
        }

        wrapper.addChild(loaded)
        applyScreenMaterialToCustomHierarchy(root: wrapper, material: screenMaterial)
        return wrapper
    }

    /// Updates only the screen material on an existing procedural or custom USDZ hierarchy.
    static func updateScreenMaterial(in root: Entity, material: RealityKit.Material) {
        if let screen = root.findEntity(named: screenEntityName) as? ModelEntity {
            screen.model?.materials = [material]
            return
        }
        applyScreenMaterialToCustomHierarchy(root: root, material: material)
    }

    /// Updates metallic frame & back glass materials on a procedural device without rebuilding meshes.
    static func updateFinishMaterials(in root: Entity, finish: DeviceFinish) {
        let frameMat = makeFrameMaterial(finish: finish)
        let backMat = makeBackGlassMaterial(finish: finish)

        if let chassis = root.findEntity(named: chassisEntityName) as? ModelEntity {
            chassis.model?.materials = [frameMat]
        }
        if let back = root.findEntity(named: backGlassEntityName) as? ModelEntity {
            back.model?.materials = [backMat]
        }
        for child in root.children where child.name.hasPrefix("chanchan_button_") || child.name.hasPrefix("chanchan_cam_accent_") {
            if let model = child as? ModelEntity {
                model.model?.materials = [frameMat]
            }
        }
    }

    /// Creates a physically-consistent active display material that responds smoothly to the diffused studio IBL
    /// as you rotate the phone (matching the rear glass & bezel) while keeping UI colors crisp and glare-free.
    static func makeScreenMaterial(
        texture: TextureResource?,
        glassReflection: Bool,
        reflectionStrength: Float = 0.35
    ) -> RealityKit.Material {
        guard let texture else {
            return makeGlossyBlackMaterial(roughness: 0.16)
        }

        if glassReflection && reflectionStrength > 0.01 {
            let strength = max(0.0, min(1.0, reflectionStrength))
            var mat = PhysicallyBasedMaterial()
            mat.baseColor = .init(tint: NSColor(srgbRed: 0.008, green: 0.008, blue: 0.012, alpha: 1.0))
            mat.emissiveColor = .init(texture: .init(texture))
            mat.emissiveIntensity = 1.0
            mat.metallic = .init(floatLiteral: 0.0)
            // Crisp optical glass paired with 32-bit float HDRI studio diffusers:
            // reflects soft diagonal studio light panels without ever burning out into a white fireball!
            mat.roughness = .init(floatLiteral: 0.06)
            mat.specular = .init(floatLiteral: 0.15 + strength * 0.55)
            mat.clearcoat = .init(floatLiteral: strength * 0.92)
            mat.clearcoatRoughness = .init(floatLiteral: 0.03)
            return mat
        } else {
            var unlit = UnlitMaterial()
            unlit.color = .init(tint: .white, texture: .init(texture))
            return unlit
        }
    }

    // MARK: - Materials

    private static func makeClayMaterial(color: RGBAColor) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = .init(tint: color.nsColor)
        mat.metallic = .init(floatLiteral: 0.0)
        mat.roughness = .init(floatLiteral: 0.72)
        mat.specular = .init(floatLiteral: 0.12)
        return mat
    }

    private static func makeFrameMaterial(finish: DeviceFinish) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = .init(tint: finish.frameColor.nsColor)
        mat.metallic = .init(floatLiteral: finish.metallic)
        mat.roughness = .init(floatLiteral: finish.roughness)
        mat.clearcoat = .init(floatLiteral: 0.25)
        mat.clearcoatRoughness = .init(floatLiteral: 0.15)
        return mat
    }

    private static func makeBackGlassMaterial(finish: DeviceFinish) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = .init(tint: finish.backColor.nsColor)
        mat.metallic = .init(floatLiteral: 0.10)
        mat.roughness = .init(floatLiteral: 0.34)
        mat.clearcoat = .init(floatLiteral: 0.36)
        mat.clearcoatRoughness = .init(floatLiteral: 0.22)
        return mat
    }

    private static func makeGlossyBlackMaterial(roughness: Float) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = .init(tint: NSColor(srgbRed: 0.02, green: 0.02, blue: 0.025, alpha: 1.0))
        mat.metallic = .init(floatLiteral: 0.08)
        mat.roughness = .init(floatLiteral: roughness)
        mat.clearcoat = .init(floatLiteral: 0.85)
        mat.clearcoatRoughness = .init(floatLiteral: 0.04)
        return mat
    }

    private static func makeLensMaterial() -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = .init(tint: NSColor(srgbRed: 0.03, green: 0.05, blue: 0.11, alpha: 1.0))
        mat.metallic = .init(floatLiteral: 0.25)
        mat.roughness = .init(floatLiteral: 0.03)
        mat.clearcoat = .init(floatLiteral: 1.0)
        mat.clearcoatRoughness = .init(floatLiteral: 0.02)
        return mat
    }

    // MARK: - Device Details

    private static func addFrontCutout(to root: Entity, spec: DeviceSpec) {
        let zFront = spec.depth * 0.5 + 0.00066
        let blackMat = makeGlossyBlackMaterial(roughness: 0.04)
        let lensMat = makeLensMaterial()

        switch spec.cutout {
        case .dynamicIsland:
            let pillW: Float = 0.0195
            let pillH: Float = 0.0056
            if let pillMesh = try? makeRoundedPlateMesh(
                name: "dynamic_island",
                width: pillW,
                height: pillH,
                cornerRadius: pillH * 0.5,
                facingForward: true
            ) {
                let island = ModelEntity(mesh: pillMesh, materials: [blackMat])
                island.position = SIMD3<Float>(0, spec.screenHeight * 0.5 - 0.0068, zFront)
                root.addChild(island)

                let lens = ModelEntity(
                    mesh: .generateCylinder(height: 0.0002, radius: 0.0014),
                    materials: [lensMat]
                )
                lens.orientation = simd_quatf(angle: .pi * 0.5, axis: [1, 0, 0])
                lens.position = SIMD3<Float>(pillW * 0.26, spec.screenHeight * 0.5 - 0.0068, zFront + 0.00008)
                root.addChild(lens)
            }

        case .punchHole:
            let ring = ModelEntity(
                mesh: .generateCylinder(height: 0.00018, radius: 0.0022),
                materials: [blackMat]
            )
            ring.orientation = simd_quatf(angle: .pi * 0.5, axis: [1, 0, 0])
            ring.position = SIMD3<Float>(0, spec.screenHeight * 0.5 - 0.0054, zFront)
            root.addChild(ring)

            let lens = ModelEntity(
                mesh: .generateCylinder(height: 0.00022, radius: 0.0012),
                materials: [lensMat]
            )
            lens.orientation = simd_quatf(angle: .pi * 0.5, axis: [1, 0, 0])
            lens.position = SIMD3<Float>(0, spec.screenHeight * 0.5 - 0.0054, zFront + 0.00004)
            root.addChild(lens)

        case .none:
            break
        }
    }

    private static func addSideButtons(to root: Entity, spec: DeviceSpec, material: PhysicallyBasedMaterial) {
        let buttonDepth: Float = 0.0026
        let protrude: Float = 0.0007
        let halfW = spec.width * 0.5

        func addButton(name: String, sideX: Float, y: Float, height: Float) {
            let mesh = MeshResource.generateBox(
                width: protrude * 2,
                height: height,
                depth: buttonDepth,
                cornerRadius: 0.0006
            )
            let btn = ModelEntity(mesh: mesh, materials: [material])
            btn.name = "chanchan_button_\(name)"
            btn.position = SIMD3<Float>(sideX, y, 0)
            root.addChild(btn)
        }

        switch spec.platform {
        case .ios:
            // Power button (right)
            addButton(name: "power", sideX: halfW + protrude * 0.35, y: spec.height * 0.14, height: 0.017)
            // Action button + Volume Up/Down (left)
            addButton(name: "action", sideX: -(halfW + protrude * 0.35), y: spec.height * 0.25, height: 0.007)
            addButton(name: "vol_up", sideX: -(halfW + protrude * 0.35), y: spec.height * 0.15, height: 0.012)
            addButton(name: "vol_down", sideX: -(halfW + protrude * 0.35), y: spec.height * 0.05, height: 0.012)

        case .android:
            // Power + Volume rocker on right edge
            addButton(name: "power", sideX: halfW + protrude * 0.35, y: spec.height * 0.18, height: 0.011)
            addButton(name: "vol_rocker", sideX: halfW + protrude * 0.35, y: spec.height * 0.04, height: 0.023)
        }
    }

    private static func addRearCameraModule(
        to root: Entity,
        spec: DeviceSpec,
        finish: DeviceFinish,
        frameMat: PhysicallyBasedMaterial
    ) throws {
        let zBack = -(spec.depth * 0.5)
        let lensMat = makeLensMaterial()
        let housingMat = makeGlossyBlackMaterial(roughness: 0.12)

        func addLens(at pos: SIMD3<Float>, outerRadius: Float, height: Float) {
            let bezel = ModelEntity(
                mesh: .generateCylinder(height: height, radius: outerRadius),
                materials: [frameMat]
            )
            bezel.name = "chanchan_cam_accent_ring"
            bezel.orientation = simd_quatf(angle: .pi * 0.5, axis: [1, 0, 0])
            bezel.position = pos
            root.addChild(bezel)

            let inner = ModelEntity(
                mesh: .generateCylinder(height: height + 0.00025, radius: outerRadius * 0.78),
                materials: [housingMat]
            )
            inner.orientation = simd_quatf(angle: .pi * 0.5, axis: [1, 0, 0])
            inner.position = pos - SIMD3<Float>(0, 0, 0.0001)
            root.addChild(inner)

            let glass = ModelEntity(
                mesh: .generateCylinder(height: height + 0.00038, radius: outerRadius * 0.44),
                materials: [lensMat]
            )
            glass.orientation = simd_quatf(angle: .pi * 0.5, axis: [1, 0, 0])
            glass.position = pos - SIMD3<Float>(0, 0, 0.00015)
            root.addChild(glass)
        }

        switch spec.rearCamera {
        case .iphoneTriple:
            // Signature square frosted plateau on upper-right (from rear view, which is +X in device coords)
            let plateauSize: Float = 0.033
            let plateauDepth: Float = 0.0018
            let plateauMesh = try makeExtrudedRoundedRectMesh(
                name: "iphone_cam_plateau",
                width: plateauSize,
                height: plateauSize,
                depth: plateauDepth,
                cornerRadius: 0.0075,
                bevel: 0.0004
            )
            var plateauMat = makeBackGlassMaterial(finish: finish)
            plateauMat.roughness = .init(floatLiteral: 0.14)
            let plateau = ModelEntity(mesh: plateauMesh, materials: [plateauMat])
            let cx: Float = spec.width * 0.5 - plateauSize * 0.5 - 0.0042
            let cy: Float = spec.height * 0.5 - plateauSize * 0.5 - 0.0042
            plateau.position = SIMD3<Float>(cx, cy, zBack - plateauDepth * 0.5)
            root.addChild(plateau)

            let lz = zBack - plateauDepth - 0.0010
            addLens(at: SIMD3<Float>(cx + 0.0072, cy + 0.0076, lz), outerRadius: 0.0068, height: 0.0022)
            addLens(at: SIMD3<Float>(cx + 0.0072, cy - 0.0076, lz), outerRadius: 0.0068, height: 0.0022)
            addLens(at: SIMD3<Float>(cx - 0.0072, cy, lz), outerRadius: 0.0068, height: 0.0022)

        case .pixelVisor:
            // Pixel 9 Pro signature pill-shaped horizontal camera bar
            let barW: Float = spec.width * 0.78
            let barH: Float = 0.0195
            let barD: Float = 0.0030
            let barMesh = try makeExtrudedRoundedRectMesh(
                name: "pixel_cam_visor",
                width: barW,
                height: barH,
                depth: barD,
                cornerRadius: barH * 0.5,
                bevel: 0.0006
            )
            let bar = ModelEntity(mesh: barMesh, materials: [frameMat])
            bar.name = "chanchan_cam_accent_visor"
            let cy: Float = spec.height * 0.5 - 0.025
            bar.position = SIMD3<Float>(0, cy, zBack - barD * 0.5)
            root.addChild(bar)

            // Black glass pill inside visor
            let stripMesh = try makeRoundedPlateMesh(
                name: "pixel_visor_glass",
                width: barW * 0.72,
                height: barH * 0.68,
                cornerRadius: barH * 0.34,
                facingForward: false
            )
            let strip = ModelEntity(mesh: stripMesh, materials: [housingMat])
            strip.position = SIMD3<Float>(-barW * 0.06, cy, zBack - barD - 0.00012)
            root.addChild(strip)

            let lz = zBack - barD - 0.00025
            addLens(at: SIMD3<Float>(-0.012, cy, lz), outerRadius: 0.0044, height: 0.0004)
            addLens(at: SIMD3<Float>(0.0, cy, lz), outerRadius: 0.0044, height: 0.0004)
            addLens(at: SIMD3<Float>(0.011, cy, lz), outerRadius: 0.0040, height: 0.0004)

        case .galaxyVertical:
            // Galaxy S25 Ultra vertical floating camera rings
            let cx: Float = spec.width * 0.5 - 0.0135
            let topY: Float = spec.height * 0.5 - 0.016
            let lz = zBack - 0.0014
            addLens(at: SIMD3<Float>(cx, topY, lz), outerRadius: 0.0066, height: 0.0028)
            addLens(at: SIMD3<Float>(cx, topY - 0.0165, lz), outerRadius: 0.0066, height: 0.0028)
            addLens(at: SIMD3<Float>(cx, topY - 0.0330, lz), outerRadius: 0.0066, height: 0.0028)
            // Secondary sensor rings
            addLens(at: SIMD3<Float>(cx - 0.014, topY - 0.0082, lz + 0.0004), outerRadius: 0.0036, height: 0.0018)
            addLens(at: SIMD3<Float>(cx - 0.014, topY - 0.0248, lz + 0.0004), outerRadius: 0.0036, height: 0.0018)
        }
    }

    private static func applyScreenMaterialToCustomHierarchy(root: Entity, material: RealityKit.Material) {
        let keywords = ["screen", "display", "pantalla", "lcd", "oled"]
        var matched = false

        func walk(_ entity: Entity) {
            if let model = entity as? ModelEntity {
                let lower = entity.name.lowercased()
                if keywords.contains(where: { lower.contains($0) }) {
                    model.model?.materials = [material]
                    matched = true
                }
            }
            for child in entity.children {
                walk(child)
            }
        }
        walk(root)

        // Fallback: if no explicit "screen" entity name existed, don't overwrite the entire phone chassis.
        _ = matched
    }

    // MARK: - Procedural Rounded-Rect Mesh Generation

    /// Builds a 2D perimeter loop of points for a rounded rectangle centered at (0, 0), CCW order.
    private static func roundedRectPerimeter(
        width: Float,
        height: Float,
        cornerRadius: Float,
        segmentsPerCorner: Int = 24
    ) -> [SIMD2<Float>] {
        let r = min(cornerRadius, min(width, height) * 0.49)
        let hw = width * 0.5 - r
        let hh = height * 0.5 - r

        let corners: [(cx: Float, cy: Float, startAngle: Float)] = [
            (hw, hh, 0),
            (-hw, hh, .pi * 0.5),
            (-hw, -hh, .pi),
            (hw, -hh, .pi * 1.5)
        ]

        var points: [SIMD2<Float>] = []
        points.reserveCapacity(4 * (segmentsPerCorner + 1))

        for corner in corners {
            for s in 0...segmentsPerCorner {
                let angle = corner.startAngle + (.pi * 0.5) * (Float(s) / Float(segmentsPerCorner))
                let x = corner.cx + r * cos(angle)
                let y = corner.cy + r * sin(angle)
                points.append(SIMD2<Float>(x, y))
            }
        }
        return points
    }

    /// Generates a flat rounded-rectangle plate mesh with exact 0..1 UVs.
    private static func makeRoundedPlateMesh(
        name: String,
        width: Float,
        height: Float,
        cornerRadius: Float,
        facingForward: Bool
    ) throws -> MeshResource {
        let ring = roundedRectPerimeter(width: width, height: height, cornerRadius: cornerRadius)
        let normal = SIMD3<Float>(0, 0, facingForward ? 1 : -1)

        var positions: [SIMD3<Float>] = [SIMD3<Float>(0, 0, 0)]
        var normals: [SIMD3<Float>] = [normal]
        var uvs: [SIMD2<Float>] = [SIMD2<Float>(0.5, 0.5)]

        for p in ring {
            positions.append(SIMD3<Float>(p.x, p.y, 0))
            normals.append(normal)
            let u = (p.x + width * 0.5) / width
            let v = (p.y + height * 0.5) / height
            uvs.append(SIMD2<Float>(u, v))
        }

        var indices: [UInt32] = []
        let count = ring.count
        indices.reserveCapacity(count * 3)
        for i in 0..<count {
            let curr = UInt32(i + 1)
            let next = UInt32((i + 1) % count + 1)
            if facingForward {
                indices.append(contentsOf: [0, curr, next])
            } else {
                indices.append(contentsOf: [0, next, curr])
            }
        }

        var descriptor = MeshDescriptor(name: name)
        descriptor.positions = MeshBuffer(positions)
        descriptor.normals = MeshBuffer(normals)
        descriptor.textureCoordinates = MeshBuffer(uvs)
        descriptor.primitives = .triangles(indices)
        return try MeshResource.generate(from: [descriptor])
    }

    /// Generates a solid 3D extruded rounded-rectangle prism with subtly chamfered front & back rims.
    private static func makeExtrudedRoundedRectMesh(
        name: String,
        width: Float,
        height: Float,
        depth: Float,
        cornerRadius: Float,
        bevel: Float
    ) throws -> MeshResource {
        let clampedBevel = min(bevel, depth * 0.28)
        let halfD = depth * 0.5

        // Six Z slices from back to front for a smooth, rounded metallic edge without hard creases
        struct Slice {
            let z: Float
            let inset: Float
            let normalZ: Float
        }

        let b = clampedBevel
        let slices: [Slice] = [
            Slice(z: -halfD, inset: b, normalZ: -0.82),
            Slice(z: -halfD + b * 0.32, inset: b * 0.35, normalZ: -0.45),
            Slice(z: -halfD + b, inset: 0, normalZ: 0.0),
            Slice(z: halfD - b, inset: 0, normalZ: 0.0),
            Slice(z: halfD - b * 0.32, inset: b * 0.35, normalZ: 0.45),
            Slice(z: halfD, inset: b, normalZ: 0.82)
        ]

        let baseRing = roundedRectPerimeter(width: width, height: height, cornerRadius: cornerRadius, segmentsPerCorner: 24)
        let n = baseRing.count

        // Outward 2D normals for each perimeter vertex
        var ringNormals2D: [SIMD2<Float>] = []
        ringNormals2D.reserveCapacity(n)
        for i in 0..<n {
            let prev = baseRing[(i - 1 + n) % n]
            let next = baseRing[(i + 1) % n]
            let tangent = next - prev
            let out = SIMD2<Float>(tangent.y, -tangent.x)
            let len = simd_length(out)
            ringNormals2D.append(len > 1e-6 ? out / len : SIMD2<Float>(1, 0))
        }

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []

        // Side bands across slices
        for sIdx in 0..<slices.count {
            let s = slices[sIdx]
            let ring = roundedRectPerimeter(
                width: max(0.002, width - s.inset * 2),
                height: max(0.002, height - s.inset * 2),
                cornerRadius: max(0.0005, cornerRadius - s.inset),
                segmentsPerCorner: 24
            )
            let vCoord = Float(sIdx) / Float(slices.count - 1)
            for i in 0..<n {
                let p = ring[i]
                positions.append(SIMD3<Float>(p.x, p.y, s.z))
                let n2 = ringNormals2D[i]
                let n3 = simd_normalize(SIMD3<Float>(n2.x, n2.y, s.normalZ))
                normals.append(n3)
                uvs.append(SIMD2<Float>(Float(i) / Float(n), vCoord))
            }
        }

        for sIdx in 0..<(slices.count - 1) {
            let rowA = sIdx * n
            let rowB = (sIdx + 1) * n
            for i in 0..<n {
                let nextI = (i + 1) % n
                let a0 = UInt32(rowA + i)
                let a1 = UInt32(rowA + nextI)
                let b0 = UInt32(rowB + i)
                let b1 = UInt32(rowB + nextI)
                indices.append(contentsOf: [a0, a1, b1, a0, b1, b0])
            }
        }

        // Front cap (+halfD)
        let frontCenterIndex = UInt32(positions.count)
        positions.append(SIMD3<Float>(0, 0, halfD))
        normals.append(SIMD3<Float>(0, 0, 1))
        uvs.append(SIMD2<Float>(0.5, 0.5))

        let frontCapStart = UInt32(positions.count)
        let capRing = roundedRectPerimeter(
            width: max(0.002, width - clampedBevel * 2),
            height: max(0.002, height - clampedBevel * 2),
            cornerRadius: max(0.0005, cornerRadius - clampedBevel),
            segmentsPerCorner: 24
        )
        for p in capRing {
            positions.append(SIMD3<Float>(p.x, p.y, halfD))
            normals.append(SIMD3<Float>(0, 0, 1))
            uvs.append(SIMD2<Float>((p.x + width * 0.5) / width, (p.y + height * 0.5) / height))
        }
        for i in 0..<n {
            let curr = frontCapStart + UInt32(i)
            let next = frontCapStart + UInt32((i + 1) % n)
            indices.append(contentsOf: [frontCenterIndex, curr, next])
        }

        // Back cap (-halfD)
        let backCenterIndex = UInt32(positions.count)
        positions.append(SIMD3<Float>(0, 0, -halfD))
        normals.append(SIMD3<Float>(0, 0, -1))
        uvs.append(SIMD2<Float>(0.5, 0.5))

        let backCapStart = UInt32(positions.count)
        for p in capRing {
            positions.append(SIMD3<Float>(p.x, p.y, -halfD))
            normals.append(SIMD3<Float>(0, 0, -1))
            uvs.append(SIMD2<Float>((p.x + width * 0.5) / width, (p.y + height * 0.5) / height))
        }
        for i in 0..<n {
            let curr = backCapStart + UInt32(i)
            let next = backCapStart + UInt32((i + 1) % n)
            indices.append(contentsOf: [backCenterIndex, next, curr])
        }

        var descriptor = MeshDescriptor(name: name)
        descriptor.positions = MeshBuffer(positions)
        descriptor.normals = MeshBuffer(normals)
        descriptor.textureCoordinates = MeshBuffer(uvs)
        descriptor.primitives = .triangles(indices)
        return try MeshResource.generate(from: [descriptor])
    }
}
