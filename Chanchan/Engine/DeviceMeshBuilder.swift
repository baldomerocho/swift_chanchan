import AppKit
import RealityKit
import simd

@MainActor
enum DeviceMeshBuilder {
    static let screenEntityName = "chanchan_screen_surface"
    static let chassisEntityName = "chanchan_chassis"
    static let backGlassEntityName = "chanchan_back_glass"
    static let primaryNodeName = "chanchan_primary_device"
    static let secondaryNodeName = "chanchan_secondary_device"

    private static var brushedMetalRoughnessTexture: TextureResource?
    private static var frostedGlassRoughnessTexture: TextureResource?
    private static var macKeyboardDeckTexture: TextureResource?
    private static var macSpeakerGrilleTexture: TextureResource?

    /// Generates and caches subtle procedural PBR roughness maps (brushed titanium, frosted glass, and MacBook keyboard deck).
    static func prepareSharedTextures() async {
        if brushedMetalRoughnessTexture == nil,
           let cg = makeBrushedMetalRoughnessCGImage(size: 256) {
            brushedMetalRoughnessTexture = try? await TextureResource(
                image: cg,
                withName: "chanchan_brushed_metal_roughness",
                options: .init(semantic: .raw)
            )
        }
        if frostedGlassRoughnessTexture == nil,
           let cg = makeFrostedGlassRoughnessCGImage(size: 256) {
            frostedGlassRoughnessTexture = try? await TextureResource(
                image: cg,
                withName: "chanchan_frosted_glass_roughness",
                options: .init(semantic: .raw)
            )
        }
        if macKeyboardDeckTexture == nil,
           let cg = makeMacKeyboardDeckCGImage(width: 768, height: 320) {
            macKeyboardDeckTexture = try? await TextureResource(
                image: cg,
                withName: "chanchan_mac_keyboard_well_v2",
                options: .init(semantic: .color)
            )
        }
        if macSpeakerGrilleTexture == nil,
           let cg = makeMacSpeakerGrilleCGImage(width: 64, height: 256) {
            macSpeakerGrilleTexture = try? await TextureResource(
                image: cg,
                withName: "chanchan_mac_speaker_grille",
                options: .init(semantic: .color)
            )
        }
    }

    /// Builds a single device or a balanced multi-device composition (Mac+iPhone, iPad+iPhone, iOS+Android).
    static func buildSceneComposition(
        composition: SceneCompositionPreset,
        primarySpec: DeviceSpec,
        primaryFinish: DeviceFinish,
        primaryScreenMaterial: RealityKit.Material,
        primaryCustomUSDZ: URL?,
        secondarySpec: DeviceSpec,
        secondaryFinish: DeviceFinish,
        secondaryScreenMaterial: RealityKit.Material,
        clayColor: RGBAColor? = nil
    ) async throws -> Entity {
        let primaryEntity: Entity
        if let usdz = primaryCustomUSDZ {
            primaryEntity = try await loadCustomUSDZ(from: usdz, screenMaterial: primaryScreenMaterial)
        } else {
            primaryEntity = try buildProceduralDevice(
                spec: primarySpec,
                finish: primaryFinish,
                screenMaterial: primaryScreenMaterial,
                clayColor: clayColor
            )
        }

        if composition == .single {
            let singleWrapper = Entity()
            singleWrapper.name = primaryNodeName
            singleWrapper.addChild(primaryEntity)
            return singleWrapper
        }

        let sceneRoot = Entity()
        sceneRoot.name = "chanchan_composition_root"

        let primaryNode = Entity()
        primaryNode.name = primaryNodeName
        primaryNode.addChild(primaryEntity)

        let secondaryEntity = try buildProceduralDevice(
            spec: secondarySpec,
            finish: secondaryFinish,
            screenMaterial: secondaryScreenMaterial,
            clayColor: clayColor
        )
        let secondaryNode = Entity()
        secondaryNode.name = secondaryNodeName
        secondaryNode.addChild(secondaryEntity)

        switch composition {
        case .single:
            break
        case .macAndIPhone:
            primaryNode.position = SIMD3<Float>(-0.022, 0.002, -0.014)
            primaryNode.scale = SIMD3<Float>(repeating: 0.88)
            primaryNode.orientation = simd_quatf(angle: 8.0 * .pi / 180.0, axis: [0, 1, 0])

            secondaryNode.position = SIMD3<Float>(0.068, -0.010, 0.048)
            secondaryNode.scale = SIMD3<Float>(repeating: 0.58)
            secondaryNode.orientation = simd_quatf(angle: -14.0 * .pi / 180.0, axis: [0, 1, 0])

        case .ipadAndIPhone:
            primaryNode.position = SIMD3<Float>(-0.026, 0.004, -0.014)
            primaryNode.scale = SIMD3<Float>(repeating: 0.90)
            primaryNode.orientation = simd_quatf(angle: 10.0 * .pi / 180.0, axis: [0, 1, 0])

            secondaryNode.position = SIMD3<Float>(0.056, -0.014, 0.032)
            secondaryNode.scale = SIMD3<Float>(repeating: 0.72)
            secondaryNode.orientation = simd_quatf(angle: -14.0 * .pi / 180.0, axis: [0, 1, 0])

        case .iosAndAndroid:
            primaryNode.position = SIMD3<Float>(-0.038, 0.004, -0.008)
            primaryNode.scale = SIMD3<Float>(repeating: 0.90)
            primaryNode.orientation = simd_quatf(angle: 12.0 * .pi / 180.0, axis: [0, 1, 0])

            secondaryNode.position = SIMD3<Float>(0.038, -0.006, 0.014)
            secondaryNode.scale = SIMD3<Float>(repeating: 0.90)
            secondaryNode.orientation = simd_quatf(angle: -12.0 * .pi / 180.0, axis: [0, 1, 0])
        }

        sceneRoot.addChild(primaryNode)
        sceneRoot.addChild(secondaryNode)
        return sceneRoot
    }

    /// Builds a complete procedural 3D smartphone (iOS or Android) with realistic corners,
    /// metallic rails (or minimalist matte Clay finish), side buttons, front cutout, rear cameras, and a UV-exact screen mesh.
    static func buildProceduralDevice(
        spec: DeviceSpec,
        finish: DeviceFinish,
        screenMaterial: RealityKit.Material,
        clayColor: RGBAColor? = nil
    ) throws -> Entity {
        if spec.formFactor == .laptop {
            return try buildProceduralLaptop(
                spec: spec,
                finish: finish,
                screenMaterial: screenMaterial,
                clayColor: clayColor
            )
        }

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

        // 5. Front camera cutout & earpiece micro-slit — skip on clean Clay mode for minimal aesthetic
        if !isClay {
            addFrontCutout(to: root, spec: spec)
            if spec.formFactor == .phone {
                addEarpieceSlit(to: root, spec: spec)
            }
        }

        // 6. Side hardware buttons, antenna bands & bottom USB-C / speaker hardware
        addSideButtons(to: root, spec: spec, material: frameMat, includeCameraControl: !isClay)
        if !isClay {
            if spec.formFactor == .phone {
                addAntennaBands(to: root, spec: spec)
            }
            addBottomHardware(to: root, spec: spec, frameMat: frameMat)
        }

        // 7. Rear camera module (signature per device)
        if !isClay {
            try addRearCameraModule(to: root, spec: spec, finish: finish, frameMat: frameMat)
        }

        return root
    }

    private static func buildProceduralLaptop(
        spec: DeviceSpec,
        finish: DeviceFinish,
        screenMaterial: RealityKit.Material,
        clayColor: RGBAColor?
    ) throws -> Entity {
        let root = Entity()
        root.name = "chanchan_device_root"

        let isClay = clayColor != nil
        let frameMat = clayColor.map { makeClayMaterial(color: $0) } ?? makeFrameMaterial(finish: finish)
        let bezelMat = clayColor.map { makeClayMaterial(color: $0) } ?? makeGlossyBlackMaterial(roughness: 0.12)

        // 1. Sleek razor-thin anodized aluminum unibody base deck
        let deckDepth: Float = 0.122
        let deckThickness: Float = 0.0035
        let baseY: Float = -0.050
        let baseZ: Float = 0.016
        let baseMesh = try makeExtrudedRoundedRectMesh(
            name: "chanchan_laptop_base",
            width: spec.width,
            height: deckDepth,
            depth: deckThickness,
            cornerRadius: 0.0068,
            bevel: 0.00075
        )
        let baseEntity = ModelEntity(mesh: baseMesh, materials: [frameMat])
        baseEntity.name = "chanchan_laptop_base"
        baseEntity.orientation = simd_quatf(angle: .pi * 0.5, axis: [1, 0, 0])
        baseEntity.position = SIMD3<Float>(0, baseY, baseZ)
        root.addChild(baseEntity)

        let topY = baseY + deckThickness * 0.5

        // 2. Inset matte-black anodized keyboard well (leaves real Space Black / Silver aluminum deck exposed!)
        let wellW = spec.width * 0.72
        let wellH = deckDepth * 0.43
        let wellZ = baseZ - deckDepth * 0.15
        let wellMesh = try makeRoundedPlateMesh(
            name: "mac_keyboard_well",
            width: wellW,
            height: wellH,
            cornerRadius: 0.0032,
            facingForward: true
        )
        let wellMat: RealityKit.Material
        if let clay = clayColor {
            wellMat = makeClayMaterial(color: RGBAColor(r: max(0, clay.r - 0.06), g: max(0, clay.g - 0.06), b: max(0, clay.b - 0.06), a: clay.a))
        } else if let deckTex = macKeyboardDeckTexture {
            var mat = PhysicallyBasedMaterial()
            mat.baseColor = .init(tint: .white, texture: .init(deckTex))
            mat.metallic = .init(floatLiteral: 0.12)
            mat.roughness = .init(floatLiteral: 0.58)
            wellMat = mat
        } else {
            wellMat = makeGlossyBlackMaterial(roughness: 0.55)
        }
        let wellEntity = ModelEntity(mesh: wellMesh, materials: [wellMat])
        wellEntity.orientation = simd_quatf(angle: -.pi * 0.5, axis: [1, 0, 0])
        wellEntity.position = SIMD3<Float>(0, topY + 0.00014, wellZ)
        root.addChild(wellEntity)

        // Flanking speaker-grille strips beside keyboard well
        if !isClay, let spTex = macSpeakerGrilleTexture {
            var spMat = PhysicallyBasedMaterial()
            spMat.baseColor = .init(tint: .white, texture: .init(spTex))
            spMat.metallic = .init(floatLiteral: 0.35)
            spMat.roughness = .init(floatLiteral: 0.55)
            let spMesh = try makeRoundedPlateMesh(name: "mac_sp_grille", width: 0.012, height: wellH * 0.96, cornerRadius: 0.0018, facingForward: true)
            for side: Float in [-1, 1] {
                let sp = ModelEntity(mesh: spMesh, materials: [spMat])
                sp.orientation = simd_quatf(angle: -.pi * 0.5, axis: [1, 0, 0])
                sp.position = SIMD3<Float>(side * (wellW * 0.5 + 0.0105), topY + 0.00012, wellZ)
                root.addChild(sp)
            }
        }

        // Sleek Force Touch trackpad recess (same anodized aluminum with subtle hairline outline)
        let tpW = spec.width * 0.36
        let tpH = deckDepth * 0.34
        let tpZ = baseZ + deckDepth * 0.27
        let tpOutlineMesh = try makeRoundedPlateMesh(name: "mac_tp_outline", width: tpW + 0.0012, height: tpH + 0.0012, cornerRadius: 0.0038, facingForward: true)
        let tpOutline = ModelEntity(mesh: tpOutlineMesh, materials: [makeDielectricBandMaterial()])
        tpOutline.orientation = simd_quatf(angle: -.pi * 0.5, axis: [1, 0, 0])
        tpOutline.position = SIMD3<Float>(0, topY + 0.00010, tpZ)
        root.addChild(tpOutline)

        let tpInnerMesh = try makeRoundedPlateMesh(name: "mac_tp_inner", width: tpW, height: tpH, cornerRadius: 0.0033, facingForward: true)
        let tpInner = ModelEntity(mesh: tpInnerMesh, materials: [frameMat])
        tpInner.name = "chanchan_cam_accent_trackpad"
        tpInner.orientation = simd_quatf(angle: -.pi * 0.5, axis: [1, 0, 0])
        tpInner.position = SIMD3<Float>(0, topY + 0.00016, tpZ)
        root.addChild(tpInner)

        if !isClay {
            let darkMat = makeGlossyBlackMaterial(roughness: 0.45)
            // 4 low-profile matte-black rubber feet underneath base deck
            let footMesh = MeshResource.generateCylinder(height: 0.00055, radius: 0.0040)
            let footX = spec.width * 0.42
            let footZ = deckDepth * 0.38
            for sx: Float in [-1, 1] {
                for sz: Float in [-1, 1] {
                    let foot = ModelEntity(mesh: footMesh, materials: [darkMat])
                    foot.position = SIMD3<Float>(sx * footX, baseY - deckThickness * 0.5 - 0.00022, baseZ + sz * footZ)
                    root.addChild(foot)
                }
            }

            // Front thumb-scoop notch
            let scoop = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.020, height: 0.0014, depth: 0.0009, cornerRadius: 0.00035),
                materials: [darkMat]
            )
            scoop.position = SIMD3<Float>(0, baseY + 0.0009, baseZ + deckDepth * 0.5 - 0.0001)
            root.addChild(scoop)

            // Side ports (MagSafe + 2x USB-C left, HDMI + USB-C right)
            let halfW = spec.width * 0.5 + 0.00006
            for zOff: Float in [-0.032, -0.021, -0.011] {
                let port = ModelEntity(mesh: MeshResource.generateBox(width: 0.00025, height: 0.0012, depth: 0.0044, cornerRadius: 0.0004), materials: [darkMat])
                port.position = SIMD3<Float>(-halfW, baseY, baseZ + zOff)
                root.addChild(port)
            }
            for zOff: Float in [-0.030, -0.016] {
                let port = ModelEntity(mesh: MeshResource.generateBox(width: 0.00025, height: 0.0013, depth: 0.0058, cornerRadius: 0.0004), materials: [darkMat])
                port.position = SIMD3<Float>(halfW, baseY, baseZ + zOff)
                root.addChild(port)
            }
        }

        // 3. Slim recessed dark hinge clutch tucked cleanly into rear edge
        let hingeMat = clayColor.map { makeClayMaterial(color: $0) } ?? makeGlossyBlackMaterial(roughness: 0.35)
        let hinge = ModelEntity(
            mesh: .generateCylinder(height: spec.width * 0.78, radius: 0.0014),
            materials: [hingeMat]
        )
        hinge.orientation = simd_quatf(angle: .pi * 0.5, axis: [0, 0, 1])
        hinge.position = SIMD3<Float>(0, topY + 0.0002, baseZ - deckDepth * 0.5 + 0.0022)
        root.addChild(hinge)

        // 4. Sleek slim display lid tilted ~105° open (-0.26 rad)
        let lidPivot = Entity()
        lidPivot.name = "chanchan_laptop_lid_pivot"
        lidPivot.position = SIMD3<Float>(0, topY + 0.0003, baseZ - deckDepth * 0.5 + 0.0015)
        lidPivot.orientation = simd_quatf(angle: -0.26, axis: [1, 0, 0])

        let lidCenterY = spec.height * 0.5 + 0.0012
        let lidMesh = try makeExtrudedRoundedRectMesh(
            name: chassisEntityName,
            width: spec.width,
            height: spec.height,
            depth: spec.depth,
            cornerRadius: spec.cornerRadius,
            bevel: 0.00045
        )
        let lidEntity = ModelEntity(mesh: lidMesh, materials: [frameMat])
        lidEntity.name = chassisEntityName
        lidEntity.position = SIMD3<Float>(0, lidCenterY, 0)
        lidPivot.addChild(lidEntity)

        let bezelInset: Float = 0.0009
        let frontBezelMesh = try makeRoundedPlateMesh(
            name: "mac_front_bezel",
            width: spec.width - bezelInset * 2,
            height: spec.height - bezelInset * 2,
            cornerRadius: max(0.001, spec.cornerRadius - bezelInset),
            facingForward: true
        )
        let frontBezel = ModelEntity(mesh: frontBezelMesh, materials: [bezelMat])
        frontBezel.position = SIMD3<Float>(0, lidCenterY, spec.depth * 0.5 + 0.00018)
        lidPivot.addChild(frontBezel)

        let screenMesh = try makeRoundedPlateMesh(
            name: screenEntityName,
            width: spec.screenWidth,
            height: spec.screenHeight,
            cornerRadius: spec.screenCornerRadius,
            facingForward: true
        )
        let screenEntity = ModelEntity(mesh: screenMesh, materials: [screenMaterial])
        screenEntity.name = screenEntityName
        screenEntity.position = SIMD3<Float>(0, lidCenterY + 0.0008, spec.depth * 0.5 + 0.00038)
        lidPivot.addChild(screenEntity)

        if !isClay {
            // Refined centered MacBook Pro camera notch
            let notchW: Float = 0.0155
            let notchH: Float = 0.0032
            if let notchMesh = try? makeRoundedPlateMesh(
                name: "mac_notch",
                width: notchW,
                height: notchH,
                cornerRadius: 0.0009,
                facingForward: true
            ) {
                let notch = ModelEntity(mesh: notchMesh, materials: [makeGlossyBlackMaterial(roughness: 0.05)])
                notch.position = SIMD3<Float>(0, lidCenterY + 0.0008 + spec.screenHeight * 0.5 - notchH * 0.5 + 0.00025, spec.depth * 0.5 + 0.00054)
                lidPivot.addChild(notch)

                let lens = ModelEntity(
                    mesh: .generateCylinder(height: 0.00018, radius: 0.00085),
                    materials: [makeCoatedLensMaterial()]
                )
                lens.orientation = simd_quatf(angle: .pi * 0.5, axis: [1, 0, 0])
                lens.position = SIMD3<Float>(0, lidCenterY + 0.0008 + spec.screenHeight * 0.5 - notchH * 0.5 + 0.00025, spec.depth * 0.5 + 0.00064)
                lidPivot.addChild(lens)
            }
        }

        root.addChild(lidPivot)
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
        if let laptopBase = root.findEntity(named: "chanchan_laptop_base") as? ModelEntity {
            laptopBase.model?.materials = [frameMat]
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
        if let brushed = brushedMetalRoughnessTexture {
            let scale = max(0.35, min(2.2, finish.roughness / 0.28))
            mat.roughness = .init(scale: scale, texture: .init(brushed))
        } else {
            mat.roughness = .init(floatLiteral: finish.roughness)
        }
        mat.clearcoat = .init(floatLiteral: 0.25)
        mat.clearcoatRoughness = .init(floatLiteral: 0.15)
        return mat
    }

    private static func makeBackGlassMaterial(finish: DeviceFinish) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = .init(tint: finish.backColor.nsColor)
        mat.metallic = .init(floatLiteral: 0.10)
        if let frosted = frostedGlassRoughnessTexture {
            mat.roughness = .init(scale: 0.95, texture: .init(frosted))
        } else {
            mat.roughness = .init(floatLiteral: 0.34)
        }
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

    private static func makeCoatedLensMaterial() -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = .init(tint: NSColor(srgbRed: 0.02, green: 0.04, blue: 0.12, alpha: 1.0))
        mat.metallic = .init(floatLiteral: 0.35)
        mat.roughness = .init(floatLiteral: 0.02)
        mat.clearcoat = .init(floatLiteral: 1.0)
        mat.clearcoatRoughness = .init(floatLiteral: 0.01)
        return mat
    }

    private static func makeLensMaterial() -> PhysicallyBasedMaterial {
        makeCoatedLensMaterial()
    }

    private static func makeFlashDiffuserMaterial() -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = .init(tint: NSColor(srgbRed: 0.96, green: 0.91, blue: 0.78, alpha: 1.0))
        mat.metallic = .init(floatLiteral: 0.05)
        mat.roughness = .init(floatLiteral: 0.28)
        mat.clearcoat = .init(floatLiteral: 0.65)
        mat.clearcoatRoughness = .init(floatLiteral: 0.08)
        return mat
    }

    private static func makeDielectricBandMaterial() -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = .init(tint: NSColor(srgbRed: 0.24, green: 0.24, blue: 0.27, alpha: 1.0))
        mat.metallic = .init(floatLiteral: 0.0)
        mat.roughness = .init(floatLiteral: 0.62)
        return mat
    }

    private static func makeBrushedMetalRoughnessCGImage(size: Int) -> CGImage? {
        var bytes = [UInt8](repeating: 70, count: size * size)
        var seed: UInt64 = 0x9E3779B97F4A7C15
        @inline(__always)
        func nextRand() -> Float {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Float((seed >> 33) & 0xFFFF) / Float(0xFFFF)
        }
        for y in 0..<size {
            let rowBase = 58.0 + nextRand() * 20.0
            var streak: Float = 0.0
            for x in 0..<size {
                streak = streak * 0.88 + (nextRand() - 0.5) * 14.0
                let val = max(52.0, min(88.0, rowBase + streak))
                bytes[y * size + x] = UInt8(val)
            }
        }
        let data = Data(bytes)
        guard let provider = CGDataProvider(data: data as CFData),
              let cs = CGColorSpace(name: CGColorSpace.linearGray)
        else { return nil }
        return CGImage(
            width: size,
            height: size,
            bitsPerComponent: 8,
            bitsPerPixel: 8,
            bytesPerRow: size,
            space: cs,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }

    private static func makeFrostedGlassRoughnessCGImage(size: Int) -> CGImage? {
        var bytes = [UInt8](repeating: 92, count: size * size)
        var seed: UInt64 = 0x517CC1B727220A95
        @inline(__always)
        func nextRand() -> Float {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Float((seed >> 33) & 0xFFFF) / Float(0xFFFF)
        }
        for i in 0..<(size * size) {
            let val = 78.0 + nextRand() * 27.0
            bytes[i] = UInt8(max(78.0, min(105.0, val)))
        }
        let data = Data(bytes)
        guard let provider = CGDataProvider(data: data as CFData),
              let cs = CGColorSpace(name: CGColorSpace.linearGray)
        else { return nil }
        return CGImage(
            width: size,
            height: size,
            bitsPerComponent: 8,
            bitsPerPixel: 8,
            bytesPerRow: size,
            space: cs,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }

    private static func makeMacKeyboardDeckCGImage(width: Int, height: Int) -> CGImage? {
        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        let w = CGFloat(width), h = CGFloat(height)
        // Deep matte anodized black keyboard well (no ugly gray slab!)
        ctx.setFillColor(CGColor(srgbRed: 0.045, green: 0.047, blue: 0.055, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

        // Crisp staggered keycap rows with subtle keycap rim bevel highlight
        let rows = 6
        let padX: CGFloat = 14
        let padY: CGFloat = 14
        let rowGap: CGFloat = 8
        let keyH = (h - padY * 2 - CGFloat(rows - 1) * rowGap) / CGFloat(rows)
        for r in 0..<rows {
            let cols = r == 0 ? 14 : (r == 5 ? 9 : 13)
            let colGap: CGFloat = 8
            let keyW = (w - padX * 2 - CGFloat(cols - 1) * colGap) / CGFloat(cols)
            let ky = padY + CGFloat(r) * (keyH + rowGap)
            for c in 0..<cols {
                let kx = padX + CGFloat(c) * (keyW + colGap)
                let rect = CGRect(x: kx, y: ky, width: keyW, height: keyH)
                let p = CGPath(roundedRect: rect, cornerWidth: 5, cornerHeight: 5, transform: nil)
                ctx.addPath(p)
                ctx.setFillColor(CGColor(srgbRed: 0.09, green: 0.095, blue: 0.11, alpha: 1))
                ctx.fillPath()
                ctx.addPath(p)
                ctx.setStrokeColor(CGColor(srgbRed: 0.24, green: 0.25, blue: 0.28, alpha: 0.42))
                ctx.setLineWidth(1.0)
                ctx.strokePath()
            }
        }
        return ctx.makeImage()
    }

    private static func makeMacSpeakerGrilleCGImage(width: Int, height: Int) -> CGImage? {
        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.setFillColor(CGColor(srgbRed: 0.06, green: 0.065, blue: 0.075, alpha: 0.72))
        let cols = 6, rows = 26
        let stepX = CGFloat(width - 10) / CGFloat(cols - 1)
        let stepY = CGFloat(height - 14) / CGFloat(rows - 1)
        for r in 0..<rows {
            for c in 0..<cols {
                let x = 5 + CGFloat(c) * stepX
                let y = 7 + CGFloat(r) * stepY
                ctx.fillEllipse(in: CGRect(x: x - 1.4, y: y - 1.4, width: 2.8, height: 2.8))
            }
        }
        return ctx.makeImage()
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

        case .macNotch:
            let notchW: Float = 0.0175
            let notchH: Float = 0.0038
            if let notchMesh = try? makeRoundedPlateMesh(
                name: "mac_notch",
                width: notchW,
                height: notchH,
                cornerRadius: 0.0010,
                facingForward: true
            ) {
                let notch = ModelEntity(mesh: notchMesh, materials: [blackMat])
                notch.position = SIMD3<Float>(0, spec.screenHeight * 0.5 - notchH * 0.5, zFront)
                root.addChild(notch)
            }

        case .none:
            break
        }
    }

    private static func addEarpieceSlit(to root: Entity, spec: DeviceSpec) {
        let zFront = spec.depth * 0.5 + 0.00050
        let slitW: Float = 0.0155
        let slitH: Float = 0.00075
        let slitMat = makeGlossyBlackMaterial(roughness: 0.55)
        if let slitMesh = try? makeRoundedPlateMesh(
            name: "earpiece_slit",
            width: slitW,
            height: slitH,
            cornerRadius: slitH * 0.5,
            facingForward: true
        ) {
            let slit = ModelEntity(mesh: slitMesh, materials: [slitMat])
            slit.name = "chanchan_earpiece_slit"
            slit.position = SIMD3<Float>(0, spec.height * 0.5 - 0.0017, zFront)
            root.addChild(slit)
        }
    }

    private static func addAntennaBands(to root: Entity, spec: DeviceSpec) {
        let bandMat = makeDielectricBandMaterial()
        let bandH: Float = 0.0011
        let bandD: Float = spec.depth - 0.0010
        let halfW = spec.width * 0.5
        let yPositions: [Float] = [spec.height * 0.36, -spec.height * 0.36]
        let sides: [Float] = [-halfW - 0.00004, halfW + 0.00004]

        for (si, x) in sides.enumerated() {
            for (yi, y) in yPositions.enumerated() {
                let mesh = MeshResource.generateBox(width: 0.00018, height: bandH, depth: bandD, cornerRadius: 0.00005)
                let band = ModelEntity(mesh: mesh, materials: [bandMat])
                band.name = "chanchan_antenna_\(si)_\(yi)"
                band.position = SIMD3<Float>(x, y, 0)
                root.addChild(band)
            }
        }
    }

    private static func addBottomHardware(to root: Entity, spec: DeviceSpec, frameMat: PhysicallyBasedMaterial) {
        let bottomY = -(spec.height * 0.5 + 0.00005)
        let darkCavityMat = makeGlossyBlackMaterial(roughness: 0.45)

        // Centered USB-C port cavity + inner metallic tongue pill
        let portW: Float = 0.0086
        let portD: Float = 0.0028
        let portMesh = MeshResource.generateBox(width: portW, height: 0.00025, depth: portD, cornerRadius: 0.0012)
        let port = ModelEntity(mesh: portMesh, materials: [darkCavityMat])
        port.name = "chanchan_usbc_cavity"
        port.position = SIMD3<Float>(0, bottomY, 0)
        root.addChild(port)

        let tongueMesh = MeshResource.generateBox(width: portW * 0.72, height: 0.00032, depth: 0.00075, cornerRadius: 0.00025)
        let tongue = ModelEntity(mesh: tongueMesh, materials: [frameMat])
        tongue.name = "chanchan_cam_accent_usbc_tongue"
        tongue.position = SIMD3<Float>(0, bottomY - 0.00003, 0)
        root.addChild(tongue)

        // Flanking speaker grille holes (quad speakers for tablet, dual bottom for phone)
        if spec.formFactor == .tablet {
            let topY = spec.height * 0.5 + 0.00005
            for yEdge in [bottomY, topY] {
                for side: Float in [-1, 1] {
                    for i in 0..<5 {
                        let hole = ModelEntity(
                            mesh: .generateCylinder(height: 0.00028, radius: 0.00062),
                            materials: [darkCavityMat]
                        )
                        hole.position = SIMD3<Float>(side * (0.022 + Float(i) * 0.0034), yEdge, 0)
                        root.addChild(hole)
                    }
                }
            }
        } else {
            for i in 0..<5 {
                let hole = ModelEntity(
                    mesh: .generateCylinder(height: 0.00028, radius: 0.00052),
                    materials: [darkCavityMat]
                )
                hole.position = SIMD3<Float>(0.0095 + Float(i) * 0.0021, bottomY, 0)
                root.addChild(hole)
            }
            for i in 0..<3 {
                let hole = ModelEntity(
                    mesh: .generateCylinder(height: 0.00028, radius: 0.00052),
                    materials: [darkCavityMat]
                )
                hole.position = SIMD3<Float>(-0.0095 - Float(i) * 0.0021, bottomY, 0)
                root.addChild(hole)
            }
            let micHole = ModelEntity(
                mesh: .generateCylinder(height: 0.00028, radius: 0.00034),
                materials: [darkCavityMat]
            )
            micHole.position = SIMD3<Float>(-0.0178, bottomY, 0)
            root.addChild(micHole)
        }
    }

    private static func addSideButtons(
        to root: Entity,
        spec: DeviceSpec,
        material: PhysicallyBasedMaterial,
        includeCameraControl: Bool = true
    ) {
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
            // iPhone 16 Pro recessed sapphire-glass Camera Control pill (lower-right)
            if includeCameraControl {
                let ccMesh = MeshResource.generateBox(
                    width: 0.0005,
                    height: 0.0145,
                    depth: 0.0025,
                    cornerRadius: 0.00022
                )
                let ccMat = makeGlossyBlackMaterial(roughness: 0.08)
                let cc = ModelEntity(mesh: ccMesh, materials: [ccMat])
                cc.name = "chanchan_camera_control"
                cc.position = SIMD3<Float>(halfW + 0.00018, -spec.height * 0.14, 0)
                root.addChild(cc)
            }

        case .android:
            // Power + Volume rocker on right edge
            addButton(name: "power", sideX: halfW + protrude * 0.35, y: spec.height * 0.18, height: 0.011)
            addButton(name: "vol_rocker", sideX: halfW + protrude * 0.35, y: spec.height * 0.04, height: 0.023)

        case .ipad:
            // Top power button + upper-right volume buttons
            let topBtn = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.013, height: protrude * 2, depth: buttonDepth, cornerRadius: 0.0005),
                materials: [material]
            )
            topBtn.name = "chanchan_button_power"
            topBtn.position = SIMD3<Float>(spec.width * 0.32, spec.height * 0.5 + protrude * 0.35, 0)
            root.addChild(topBtn)
            addButton(name: "vol_up", sideX: halfW + protrude * 0.35, y: spec.height * 0.34, height: 0.011)
            addButton(name: "vol_down", sideX: halfW + protrude * 0.35, y: spec.height * 0.25, height: 0.011)

        case .macos:
            break
        }
    }

    private static func addRearCameraModule(
        to root: Entity,
        spec: DeviceSpec,
        finish: DeviceFinish,
        frameMat: PhysicallyBasedMaterial
    ) throws {
        let zBack = -(spec.depth * 0.5)
        let lensMat = makeCoatedLensMaterial()
        let housingMat = makeGlossyBlackMaterial(roughness: 0.12)
        let irisMat = makeGlossyBlackMaterial(roughness: 0.55)
        let flashMat = makeFlashDiffuserMaterial()
        let lidarMat = makeGlossyBlackMaterial(roughness: 0.06)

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
                mesh: .generateCylinder(height: height + 0.00022, radius: outerRadius * 0.80),
                materials: [housingMat]
            )
            inner.orientation = simd_quatf(angle: .pi * 0.5, axis: [1, 0, 0])
            inner.position = pos - SIMD3<Float>(0, 0, 0.00009)
            root.addChild(inner)

            // Inner matte aperture iris ring for realistic multi-layer depth
            let iris = ModelEntity(
                mesh: .generateCylinder(height: height + 0.00030, radius: outerRadius * 0.60),
                materials: [irisMat]
            )
            iris.orientation = simd_quatf(angle: .pi * 0.5, axis: [1, 0, 0])
            iris.position = pos - SIMD3<Float>(0, 0, 0.00012)
            root.addChild(iris)

            let glass = ModelEntity(
                mesh: .generateCylinder(height: height + 0.00040, radius: outerRadius * 0.44),
                materials: [lensMat]
            )
            glass.orientation = simd_quatf(angle: .pi * 0.5, axis: [1, 0, 0])
            glass.position = pos - SIMD3<Float>(0, 0, 0.00016)
            root.addChild(glass)

            // Micro specular rim collar around the coated sapphire optic
            var rimMat = PhysicallyBasedMaterial()
            rimMat.baseColor = .init(tint: NSColor(srgbRed: 0.48, green: 0.58, blue: 0.78, alpha: 1.0))
            rimMat.metallic = .init(floatLiteral: 0.92)
            rimMat.roughness = .init(floatLiteral: 0.10)
            let rim = ModelEntity(
                mesh: .generateCylinder(height: height + 0.00036, radius: outerRadius * 0.49),
                materials: [rimMat]
            )
            rim.orientation = simd_quatf(angle: .pi * 0.5, axis: [1, 0, 0])
            rim.position = pos - SIMD3<Float>(0, 0, 0.00014)
            root.addChild(rim)
        }

        func addFlashAndLidar(flashPos: SIMD3<Float>, lidarPos: SIMD3<Float>, flashRadius: Float = 0.0029, lidarRadius: Float = 0.0028) {
            let flash = ModelEntity(
                mesh: .generateCylinder(height: 0.00045, radius: flashRadius),
                materials: [flashMat]
            )
            flash.orientation = simd_quatf(angle: .pi * 0.5, axis: [1, 0, 0])
            flash.position = flashPos
            root.addChild(flash)

            let lidar = ModelEntity(
                mesh: .generateCylinder(height: 0.00045, radius: lidarRadius),
                materials: [lidarMat]
            )
            lidar.orientation = simd_quatf(angle: .pi * 0.5, axis: [1, 0, 0])
            lidar.position = lidarPos
            root.addChild(lidar)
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
            addFlashAndLidar(
                flashPos: SIMD3<Float>(cx - 0.0072, cy + 0.0098, zBack - plateauDepth - 0.00018),
                lidarPos: SIMD3<Float>(cx - 0.0072, cy - 0.0098, zBack - plateauDepth - 0.00018)
            )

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
            addFlashAndLidar(
                flashPos: SIMD3<Float>(barW * 0.35, cy + 0.0034, zBack - barD - 0.00014),
                lidarPos: SIMD3<Float>(barW * 0.35, cy - 0.0034, zBack - barD - 0.00014),
                flashRadius: 0.0023,
                lidarRadius: 0.0020
            )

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
            // Flash & laser AF sensor nestled between secondary rings
            addFlashAndLidar(
                flashPos: SIMD3<Float>(cx - 0.014, topY - 0.0165, zBack - 0.00020),
                lidarPos: SIMD3<Float>(cx - 0.014, topY - 0.0008, zBack - 0.00020),
                flashRadius: 0.0020,
                lidarRadius: 0.0016
            )

        case .ipadProDual:
            let plateauSize: Float = 0.028
            let plateauDepth: Float = 0.0014
            let plateauMesh = try makeExtrudedRoundedRectMesh(
                name: "ipad_cam_plateau",
                width: plateauSize,
                height: plateauSize,
                depth: plateauDepth,
                cornerRadius: 0.0065,
                bevel: 0.00035
            )
            let plateau = ModelEntity(mesh: plateauMesh, materials: [frameMat])
            plateau.name = "chanchan_cam_accent_plateau"
            let cx: Float = spec.width * 0.5 - plateauSize * 0.5 - 0.006
            let cy: Float = spec.height * 0.5 - plateauSize * 0.5 - 0.006
            plateau.position = SIMD3<Float>(cx, cy, zBack - plateauDepth * 0.5)
            root.addChild(plateau)

            let lz = zBack - plateauDepth - 0.0008
            addLens(at: SIMD3<Float>(cx + 0.0062, cy + 0.0064, lz), outerRadius: 0.0056, height: 0.0016)
            addLens(at: SIMD3<Float>(cx + 0.0062, cy - 0.0064, lz), outerRadius: 0.0056, height: 0.0016)
            addFlashAndLidar(
                flashPos: SIMD3<Float>(cx - 0.0062, cy + 0.0064, zBack - plateauDepth - 0.00018),
                lidarPos: SIMD3<Float>(cx - 0.0062, cy - 0.0064, zBack - plateauDepth - 0.00018),
                flashRadius: 0.0024,
                lidarRadius: 0.0024
            )

        case .none:
            break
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
