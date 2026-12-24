import Foundation

/// Standards-compliant Model Context Protocol (MCP) JSON-RPC 2.0 Server over stdio.
/// Allows AI agents (Antigravity, Claude Desktop, Cursor, Gemini CLI, etc.) to inspect `.chan` projects,
/// read user collector notes, author store titles/descriptions, reorder slides, rotate 3D devices on every axis,
/// capture live iPhone/Android screens, and export multi-language App Store & Google Play batches.
@MainActor
final class ChanchanMCPServer {
    private let engine = ChanchanToolEngine()

    func runStdioLoop() async {
        // Disable stdout buffering so JSON-RPC responses flush immediately
        setbuf(stdout, nil)

        while let line = readLine(strippingNewline: true) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }

            // Support optional Content-Length header framing in addition to newline-delimited JSON-RPC
            let jsonString: String
            if trimmed.lowercased().hasPrefix("content-length:") {
                let lenStr = trimmed.dropFirst("content-length:".count).trimmingCharacters(in: .whitespaces)
                guard let contentLength = Int(lenStr), contentLength > 0 else { continue }
                // Consume blank separator line
                _ = readLine(strippingNewline: false)
                let data = FileHandle.standardInput.readData(ofLength: contentLength)
                guard let body = String(data: data, encoding: .utf8) else { continue }
                jsonString = body
            } else {
                jsonString = trimmed
            }

            guard let data = jsonString.data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            else {
                writeJSON([
                    "jsonrpc": "2.0",
                    "id": NSNull(),
                    "error": ["code": -32700, "message": "Parse error: invalid JSON"]
                ])
                continue
            }

            if let response = await handleRequest(json) {
                writeJSON(response)
            }
        }
    }

    private func handleRequest(_ req: [String: Any]) async -> [String: Any]? {
        let method = req["method"] as? String ?? ""
        let id = req["id"]

        // Notifications have no id and expect no response
        if method == "notifications/initialized" || method == "notifications/cancelled" {
            return nil
        }

        let responseID: Any = id ?? NSNull()

        switch method {
        case "initialize":
            let clientVersion = (req["params"] as? [String: Any])?["protocolVersion"] as? String ?? "2024-11-05"
            return [
                "jsonrpc": "2.0",
                "id": responseID,
                "result": [
                    "protocolVersion": clientVersion,
                    "capabilities": [
                        "tools": ["listChanged": false]
                    ],
                    "serverInfo": [
                        "name": "chanchan-mcp",
                        "version": "1.0.0"
                    ]
                ]
            ]

        case "ping":
            return [
                "jsonrpc": "2.0",
                "id": responseID,
                "result": [:]
            ]

        case "tools/list":
            return [
                "jsonrpc": "2.0",
                "id": responseID,
                "result": [
                    "tools": Self.toolDefinitions()
                ]
            ]

        case "tools/call":
            guard let params = req["params"] as? [String: Any],
                  let toolName = params["name"] as? String
            else {
                return [
                    "jsonrpc": "2.0",
                    "id": responseID,
                    "error": ["code": -32602, "message": "Missing tool 'name' in params"]
                ]
            }
            let args = params["arguments"] as? [String: Any] ?? [:]

            do {
                let payload = try await engine.execute(tool: toolName, arguments: args)
                let prettyText = encodePrettyJSON(payload)
                return [
                    "jsonrpc": "2.0",
                    "id": responseID,
                    "result": [
                        "content": [
                            ["type": "text", "text": prettyText]
                        ],
                        "isError": false
                    ]
                ]
            } catch {
                return [
                    "jsonrpc": "2.0",
                    "id": responseID,
                    "result": [
                        "content": [
                            ["type": "text", "text": "Error: \(error.localizedDescription)"]
                        ],
                        "isError": true
                    ]
                ]
            }

        default:
            if id == nil { return nil }
            return [
                "jsonrpc": "2.0",
                "id": responseID,
                "error": ["code": -32601, "message": "Method not found: \(method)"]
            ]
        }
    }

    private func writeJSON(_ dict: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: dict, options: [.sortedKeys]),
              let str = String(data: data, encoding: .utf8)
        else { return }
        FileHandle.standardOutput.write(Data((str + "\n").utf8))
    }

    private func encodePrettyJSON(_ dict: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: dict, options: [.prettyPrinted, .sortedKeys]),
              let str = String(data: data, encoding: .utf8)
        else { return "{}" }
        return str
    }

    // MARK: - MCP Tool Schema Catalog

    static func toolDefinitions() -> [[String: Any]] {
        let deviceIds = DeviceSpec.catalog.map(\.id)
        let formats = ExportImageFormat.allCases.map(\.rawValue)
        let backgrounds = ViewportBackgroundStyle.allCases.map(\.rawValue)
        let stagePresets = StudioStagePreset.allCases.map(\.rawValue)
        let stageMaterials = StudioStoneMaterial.allCases.map(\.rawValue)
        let cameraPresets = CameraPreset.allCases.map(\.rawValue)
        let lightingPresets = StudioLightingPreset.allCases.map(\.rawValue)
        let exportPresets = ExportResolutionPreset.allCases.map(\.rawValue)
        let storePresets = StorePlatformPreset.allCases.map(\.rawValue)
        let layouts = SlideLayoutTemplate.allCases.map(\.rawValue)
        let fonts = StoreFontFamily.allCases.map(\.rawValue)
        let motifs = StoreBackdropMotif.allCases.map(\.rawValue)
        let frameStyles = StoreDeviceFrameStyle.allCases.map(\.rawValue)
        let themes = StoreDesignTheme.allCases.map(\.rawValue)
        let animationPresets = AnimationMotionPreset.allCases.map(\.rawValue)
        let animationCurves = AnimationEasingCurve.allCases.map(\.rawValue)
        let videoCodecs = VideoExportCodec.allCases.map(\.rawValue)
        let videoResolutions = VideoExportResolution.allCases.map(\.rawValue)
        let compositions = SceneCompositionPreset.allCases.map(\.rawValue)
        let overlayPositions = VideoOverlayPosition.allCases.map(\.rawValue)
        let overlayAnimations = VideoOverlayAnimation.allCases.map(\.rawValue)
        let keyframeArraySchema: [String: Any] = [
            "type": "array",
            "description": "Secuencia multi-keyframe (2 o más puntos). Cada objeto acepta: time (0–1), label, yaw, pitch, roll, distance, fov, panX, panY, panZ.",
            "items": [
                "type": "object",
                "properties": [
                    "time": prop("number", "Tiempo normalizado (0.0 a 1.0)."),
                    "label": prop("string", "Etiqueta opcional del keyframe."),
                    "yaw": prop("number", "Rotación horizontal en grados."),
                    "pitch": prop("number", "Elevación vertical en grados."),
                    "roll": prop("number", "Inclinación eje Z en grados."),
                    "distance": prop("number", "Distancia en metros."),
                    "fov": prop("number", "FOV en grados."),
                    "panX": prop("number", "Desplazamiento X en metros."),
                    "panY": prop("number", "Desplazamiento Y en metros."),
                    "panZ": prop("number", "Desplazamiento Z en metros.")
                ]
            ]
        ]
        let textOverlaySchema: [String: Any] = [
            "type": "object",
            "description": "Superposición de títulos animados en video/imagen.",
            "properties": [
                "isEnabled": prop("boolean", "Mostrar títulos animados."),
                "eyebrow": prop("string", "Antetítulo superior."),
                "headline": prop("string", "Título principal (*palabra* = acento)."),
                "subtitle": prop("string", "Subtítulo descriptivo."),
                "position": enumProp(overlayPositions, "Ubicación del texto."),
                "animation": enumProp(overlayAnimations, "Animación de entrada/salida."),
                "fontFamily": enumProp(fonts, "Tipografía."),
                "headlineScale": prop("number", "Escala del título (0.6 a 1.5)."),
                "appearAt": prop("number", "Momento de aparición (0.0 a 0.9)."),
                "disappearAt": prop("number", "Momento de salida (0.15 a 1.0)."),
                "textColor": prop("string", "Color hex #RRGGBB del texto."),
                "accentColor": prop("string", "Color hex #RRGGBB de acento.")
            ]
        ]
        let poseObjectSchema: [String: Any] = [
            "type": "object",
            "description": "Pose de cámara 3D con propiedades opcionales: yaw, pitch, roll, distance, fov, panX, panY, panZ.",
            "properties": [
                "yaw": prop("number", "Rotación horizontal en grados."),
                "pitch": prop("number", "Elevación vertical en grados (-85 a 85)."),
                "roll": prop("number", "Inclinación eje Z en grados."),
                "distance": prop("number", "Distancia en metros (0.18 a 1.2)."),
                "fov": prop("number", "Campo de visión en grados (14 a 75)."),
                "panX": prop("number", "Desplazamiento horizontal en metros."),
                "panY": prop("number", "Desplazamiento vertical en metros."),
                "panZ": prop("number", "Desplazamiento en profundidad Z en metros.")
            ]
        ]

        return [
            tool(
                name: "devices_list",
                description: "Lista los dispositivos conectados listos para captura en vivo (iPhone/iPad físico por USB, Simuladores iOS y Android ADB).",
                properties: [:],
                required: []
            ),
            tool(
                name: "device_capture",
                description: "Captura una pantalla en vivo desde un iPhone USB, Simulador iOS o Android ADB. Puede guardarla a disco y/o añadirla directamente a un proyecto .chan (cola de recolección o Mockup 3D).",
                properties: [
                    "deviceId": prop("string", "ID o nombre parcial del dispositivo (opcional; usa el primero conectado si se omite)."),
                    "platform": prop("string", "Filtrar por plataforma: 'iOS' o 'Android'."),
                    "outputPath": prop("string", "Ruta de salida opcional para guardar la captura."),
                    "format": enumProp(formats, "Formato de imagen de salida (png, jpeg, heic, tiff)."),
                    "quality": prop("number", "Calidad de compresión 0.1–1.0 para jpeg/heic."),
                    "projectPath": prop("string", "Ruta opcional de un proyecto .chan donde inyectar la captura."),
                    "assignTo": enumProp(["collector", "mockup3d"], "Destino dentro del proyecto .chan: 'collector' o 'mockup3d'."),
                    "note": prop("string", "Nota rápida opcional si se añade al modo recolección.")
                ],
                required: []
            ),
            tool(
                name: "project_create",
                description: "Crea un nuevo archivo de proyecto .chan en disco.",
                properties: [
                    "projectPath": prop("string", "Ruta donde crear el proyecto (extensión .chan)."),
                    "prefix": prop("string", "Prefijo de exportación de carpetas/archivos (ej. 'MiApp')."),
                    "theme": enumProp(themes, "Tema editorial inicial."),
                    "languages": arrayProp("string", "Códigos de idioma iniciales (ej. ['es', 'en']).")
                ],
                required: ["projectPath"]
            ),
            tool(
                name: "project_inspect",
                description: "Inspecciona un proyecto .chan: devuelve estado 3D, todas las capturas del Modo Recolección (con sus IDs, orden, notas del usuario, títulos e imagePath), todos los slides de tienda, idiomas y catálogos disponibles.",
                properties: [
                    "projectPath": prop("string", "Ruta al proyecto .chan.")
                ],
                required: ["projectPath"]
            ),
            tool(
                name: "mockup3d_configure",
                description: "Configura el Mockup 3D de un proyecto .chan: modelo de dispositivo, acabado, rotación 3D de cámara y objeto en todos los ejes (yaw, pitch, roll, distance, fov, panX, panY), iluminación, reflejo, fondo y captura de pantalla asignada.",
                properties: [
                    "projectPath": prop("string", "Ruta al proyecto .chan."),
                    "sceneComposition": enumProp(compositions, "Composición de escena 3D (single, macAndIPhone, ipadAndIPhone, iosAndAndroid)."),
                    "deviceId": enumProp(deviceIds, "Modelo de dispositivo 3D principal."),
                    "finishId": prop("string", "ID del acabado metálico del dispositivo principal."),
                    "secondaryDeviceId": enumProp(deviceIds, "Modelo del dispositivo secundario en escenas multi-dispositivo."),
                    "secondaryFinishId": prop("string", "Acabado del dispositivo secundario."),
                    "secondaryScreenImagePath": prop("string", "Captura de pantalla para el dispositivo secundario."),
                    "customUSDZPath": prop("string", "Ruta opcional a un modelo .usdz externo."),
                    "screenImagePath": prop("string", "Ruta a la imagen PNG/JPG/HEIC que se asignará a la pantalla del dispositivo."),
                    "screenVideoPath": prop("string", "Ruta opcional a un video MP4/MOV/M4V para reproducir en la pantalla del dispositivo."),
                    "videoTime": prop("number", "Segundo del video a extraer como miniatura/fotograma fijo (por defecto 0.0)."),
                    "cameraPreset": enumProp(cameraPresets, "Preset base de cámara 3D."),
                    "yaw": prop("number", "Rotación horizontal en grados (-180 a 180)."),
                    "pitch": prop("number", "Elevación vertical en grados (-85 a 85)."),
                    "roll": prop("number", "Inclinación/giro del dispositivo en eje Z en grados (-180 a 180)."),
                    "distance": prop("number", "Distancia de cámara en metros (0.18 a 1.2)."),
                    "fov": prop("number", "Campo de visión vertical en grados (14 a 75)."),
                    "panX": prop("number", "Desplazamiento horizontal de cámara en metros."),
                    "panY": prop("number", "Desplazamiento vertical de cámara en metros."),
                    "panZ": prop("number", "Desplazamiento en profundidad Z de cámara en metros."),
                    "lightingPreset": enumProp(lightingPresets, "Escenario de difusores HDRI."),
                    "environmentRotation": prop("number", "Ángulo de rotación de los reflejos HDRI en grados (0 a 360)."),
                    "lightIntensity": prop("number", "Multiplicador de intensidad de luz (0.2 a 2.5)."),
                    "glassReflectionEnabled": prop("boolean", "Activar o desactivar reflejo óptico de cristal."),
                    "glassReflectionStrength": prop("number", "Intensidad de reflejo de cristal (0.0 a 1.0)."),
                    "showShadow": prop("boolean", "Mostrar sombra de contacto."),
                    "screenContentMode": enumProp(["fill", "fit"], "Ajuste de la captura en pantalla."),
                    "background": enumProp(backgrounds, "Fondo del lienzo."),
                    "stagePreset": enumProp(stagePresets, "Escenario 3D arquitectónico (none, greekColumn, stoneBlock, ovalCyclorama)."),
                    "stageMaterial": enumProp(stageMaterials, "Piedra PBR del escenario 3D (jadeMaya, chineseJade, onyxGold, carraraMarble, neroMarquina, travertine)."),
                    "stageReflectionEnabled": prop("boolean", "Activar reflejo sutil simulado del dispositivo sobre la piedra pulida."),
                    "stageReliefEnabled": prop("boolean", "Activar micro-relieve PBR sutil (normal + rugosidad variable) en la piedra 3D."),
                    "exportPreset": enumProp(exportPresets, "Preset de resolución de salida."),
                    "animationPreset": enumProp(animationPresets, "Preset de movimiento 3D predefinido."),
                    "startPose": poseObjectSchema,
                    "endPose": poseObjectSchema,
                    "keyframes": keyframeArraySchema,
                    "textOverlay": textOverlaySchema,
                    "easing": enumProp(animationCurves, "Curva de suavizado de la animación."),
                    "duration": prop("number", "Duración de la animación en segundos (0.5 a 20)."),
                    "fps": prop("integer", "Fotogramas por segundo (30 o 60)."),
                    "pingPong": prop("boolean", "Activar loop ida y vuelta.")
                ],
                required: ["projectPath"]
            ),
            tool(
                name: "mockup3d_render",
                description: "Renderiza un Mockup 3D offscreen con RealityKit + Metal (MSAA 4× + 2× SSAA) a PNG, JPEG, HEIC o TIFF. Puede leer un proyecto .chan o renderizar directo pasando screenImagePath + parámetros de cámara/rotación.",
                properties: [
                    "outputPath": prop("string", "Ruta del archivo de imagen a generar."),
                    "projectPath": prop("string", "Ruta opcional a un proyecto .chan base."),
                    "screenImagePath": prop("string", "Captura de pantalla a inyectar en el dispositivo."),
                    "screenVideoPath": prop("string", "Video MP4/MOV opcional para extraer un fotograma en pantalla."),
                    "videoTime": prop("number", "Segundo del video a renderizar (por defecto 0.0)."),
                    "sceneComposition": enumProp(compositions, "Composición de escena 3D (single, macAndIPhone, ipadAndIPhone, iosAndAndroid)."),
                    "deviceId": enumProp(deviceIds, "Modelo de dispositivo 3D."),
                    "finishId": prop("string", "ID del acabado del dispositivo."),
                    "secondaryDeviceId": enumProp(deviceIds, "Modelo secundario (escenas multi-dispositivo)."),
                    "secondaryFinishId": prop("string", "Acabado secundario."),
                    "secondaryScreenImagePath": prop("string", "Captura de pantalla para el dispositivo secundario."),
                    "cameraPreset": enumProp(cameraPresets, "Preset de cámara."),
                    "yaw": prop("number", "Rotación eje Y / órbita horizontal en grados."),
                    "pitch": prop("number", "Rotación eje X / elevación en grados."),
                    "roll": prop("number", "Giro eje Z / inclinación en grados."),
                    "distance": prop("number", "Distancia en metros."),
                    "fov": prop("number", "FOV en grados."),
                    "panX": prop("number", "Pan X en metros."),
                    "panY": prop("number", "Pan Y en metros."),
                    "panZ": prop("number", "Pan Z en metros."),
                    "lightingPreset": enumProp(lightingPresets, "Preset de difusores HDRI."),
                    "environmentRotation": prop("number", "Ángulo de rotación de los reflejos HDRI en grados (0 a 360)."),
                    "lightIntensity": prop("number", "Intensidad de luz."),
                    "glassReflectionEnabled": prop("boolean", "Reflejo de cristal."),
                    "glassReflectionStrength": prop("number", "Intensidad de reflejo (0–1)."),
                    "showShadow": prop("boolean", "Sombra de contacto."),
                    "background": enumProp(backgrounds, "Fondo (transparent, studioDark, studioLight, gradientIndigo, gradientSunset, stoneJadeMaya, stoneChineseJade, stoneOnyxGold, stoneCarraraMarble, stoneNeroMarquina, stoneTravertine, customSolid, customGradient, customImage)."),
                    "stagePreset": enumProp(stagePresets, "Escenario 3D arquitectónico (none, greekColumn, stoneBlock, ovalCyclorama)."),
                    "stageMaterial": enumProp(stageMaterials, "Piedra PBR del escenario 3D (jadeMaya, chineseJade, onyxGold, carraraMarble, neroMarquina, travertine)."),
                    "stageReflectionEnabled": prop("boolean", "Activar reflejo sutil simulado del dispositivo sobre la piedra pulida."),
                    "stageReliefEnabled": prop("boolean", "Activar micro-relieve PBR sutil (normal + rugosidad variable) en la piedra 3D."),
                    "customBgColor1": prop("string", "Color hex #RRGGBB para customSolid o inicio de customGradient."),
                    "customBgColor2": prop("string", "Color hex #RRGGBB para fin de customGradient."),
                    "customBgAngle": prop("number", "Ángulo en grados para customGradient (0–360)."),
                    "backgroundImagePath": prop("string", "Ruta a una imagen de fondo personalizada."),
                    "backgroundBlur": prop("number", "Desenfoque gaussiano en px para backgroundImagePath (0–40)."),
                    "exportPreset": enumProp(exportPresets, "Preset de resolución."),
                    "width": prop("integer", "Ancho exacto en píxeles (sobrescribe exportPreset)."),
                    "height": prop("integer", "Alto exacto en píxeles (sobrescribe exportPreset)."),
                    "textOverlay": textOverlaySchema,
                    "format": enumProp(formats, "Formato de salida: png, jpeg, heic o tiff."),
                    "quality": prop("number", "Calidad 0.1–1.0 para jpeg/heic.")
                ],
                required: ["outputPath"]
            ),
            tool(
                name: "mockup3d_render_video",
                description: "Renderiza una animación 3D del dispositivo con curvas suaves a video MP4 (H.264/HEVC) o MOV ProRes 4444 con canal alfa transparente real, fotograma a fotograma con RealityKit + Metal.",
                properties: [
                    "outputPath": prop("string", "Ruta del archivo de video a generar (.mp4 o .mov)."),
                    "projectPath": prop("string", "Ruta opcional a un proyecto .chan base."),
                    "screenImagePath": prop("string", "Captura de pantalla PNG/JPG/HEIC a mostrar en el dispositivo."),
                    "screenVideoPath": prop("string", "Video MP4/MOV/M4V opcional sincronizado fotograma a fotograma en la pantalla del dispositivo."),
                    "sceneComposition": enumProp(compositions, "Composición de escena 3D (single, macAndIPhone, ipadAndIPhone, iosAndAndroid)."),
                    "deviceId": enumProp(deviceIds, "Modelo de dispositivo 3D."),
                    "finishId": prop("string", "ID del acabado del dispositivo."),
                    "secondaryDeviceId": enumProp(deviceIds, "Modelo secundario (escenas multi-dispositivo)."),
                    "secondaryFinishId": prop("string", "Acabado secundario."),
                    "secondaryScreenImagePath": prop("string", "Captura de pantalla para el dispositivo secundario."),
                    "animationPreset": enumProp(animationPresets, "Preset de animación 3D (incluye multi-keyframe showcaseStory y orbitAndZoom)."),
                    "startPose": poseObjectSchema,
                    "endPose": poseObjectSchema,
                    "keyframes": keyframeArraySchema,
                    "textOverlay": textOverlaySchema,
                    "easing": enumProp(animationCurves, "Curva de suavizado (easeInOutCubic, easeOutExpo, springSoft, easeInOutSine, linear)."),
                    "duration": prop("number", "Duración del video en segundos (ej. 3.0)."),
                    "fps": prop("integer", "Fotogramas por segundo (30 o 60)."),
                    "pingPong": prop("boolean", "true para animación ida y vuelta."),
                    "codec": enumProp(videoCodecs, "Códec y contenedor: h264MP4, hevcMP4, proRes4444Alpha (transparente) o animatedGIF."),
                    "resolution": enumProp(videoResolutions, "Resolución estándar: hd1080p, uhd4K, verticalReels o square1080."),
                    "width": prop("integer", "Ancho exacto en píxeles (sobrescribe resolution)."),
                    "height": prop("integer", "Alto exacto en píxeles (sobrescribe resolution)."),
                    "background": enumProp(backgrounds, "Fondo del video (usa transparent con proRes4444Alpha)."),
                    "stagePreset": enumProp(stagePresets, "Escenario 3D arquitectónico (none, greekColumn, stoneBlock, ovalCyclorama)."),
                    "stageMaterial": enumProp(stageMaterials, "Piedra PBR del escenario 3D (jadeMaya, chineseJade, onyxGold, carraraMarble, neroMarquina, travertine)."),
                    "stageReflectionEnabled": prop("boolean", "Activar reflejo sutil simulado del dispositivo sobre la piedra pulida."),
                    "stageReliefEnabled": prop("boolean", "Activar micro-relieve PBR sutil (normal + rugosidad variable) en la piedra 3D."),
                    "customBgColor1": prop("string", "Color hex #RRGGBB para fondo personalizado."),
                    "customBgColor2": prop("string", "Segundo color hex #RRGGBB para degradado personalizado."),
                    "customBgAngle": prop("number", "Ángulo en grados del degradado personalizado."),
                    "backgroundImagePath": prop("string", "Imagen de fondo personalizada."),
                    "backgroundBlur": prop("number", "Desenfoque gaussiano en px para imagen de fondo."),
                    "lightingPreset": enumProp(lightingPresets, "Escenario de difusores HDRI."),
                    "environmentRotation": prop("number", "Ángulo de rotación de los reflejos HDRI en grados (0 a 360)."),
                    "lightIntensity": prop("number", "Intensidad de luz."),
                    "glassReflectionEnabled": prop("boolean", "Activar reflejo de cristal."),
                    "glassReflectionStrength": prop("number", "Intensidad de reflejo de cristal (0–1)."),
                    "showShadow": prop("boolean", "Mostrar sombra de contacto.")
                ],
                required: ["outputPath"]
            ),
            tool(
                name: "collector_add_capture",
                description: "Añade una captura de pantalla (y opcionalmente una nota rápida o título/descripción) a la cola de Recolección de un proyecto .chan.",
                properties: [
                    "projectPath": prop("string", "Ruta al proyecto .chan."),
                    "imagePath": prop("string", "Ruta a la imagen PNG/JPG/HEIC."),
                    "sourceName": prop("string", "Nombre descriptivo opcional."),
                    "platform": enumProp(["iOS", "Android", "iPadOS", "macOS"], "Plataforma de la captura."),
                    "suggestedDeviceId": enumProp(deviceIds, "Marco de dispositivo sugerido."),
                    "note": prop("string", "Nota rápida del usuario."),
                    "headline": prop("string", "Título redactado (admite *palabra* para acento)."),
                    "subtitle": prop("string", "Descripción / subtítulo."),
                    "eyebrow": prop("string", "Antetítulo opcional."),
                    "entryMode": enumProp(["structuredCopy", "simpleNote"], "Modo de redacción del ítem.")
                ],
                required: ["projectPath", "imagePath"]
            ),
            tool(
                name: "collector_update_item",
                description: "Edita un elemento de la cola de Recolección por id o index. Ideal para que un agente lea la nota rápida del usuario y redacte el título (con *palabra* destacada), descripción y dispositivo sugerido.",
                properties: [
                    "projectPath": prop("string", "Ruta al proyecto .chan."),
                    "id": prop("string", "UUID del elemento en la cola."),
                    "index": prop("integer", "Índice base 0 del elemento (alternativa a id)."),
                    "headline": prop("string", "Título principal del slide (usa *palabra* para color acento)."),
                    "subtitle": prop("string", "Descripción / subtítulo del slide."),
                    "eyebrow": prop("string", "Antetítulo opcional."),
                    "note": prop("string", "Nota rápida."),
                    "entryMode": enumProp(["structuredCopy", "simpleNote"], "Modo de redacción."),
                    "suggestedDeviceId": enumProp(deviceIds, "Dispositivo sugerido."),
                    "imagePath": prop("string", "Ruta opcional para reemplazar la captura.")
                ],
                required: ["projectPath"]
            ),
            tool(
                name: "collector_reorder",
                description: "Define el orden/posiciones finales de las capturas en el Modo Recolección pasando un arreglo ordenado de IDs o índices.",
                properties: [
                    "projectPath": prop("string", "Ruta al proyecto .chan."),
                    "orderedIds": arrayProp("string", "Lista ordenada de UUIDs de los elementos."),
                    "orderedIndices": arrayProp("integer", "Alternativa: lista ordenada de índices actuales (ej. [2, 0, 1]).")
                ],
                required: ["projectPath"]
            ),
            tool(
                name: "collector_generate_slides",
                description: "Aplica la plantilla elegida al final del flujo de Recolección y genera todos los slides ordenados (en Marco 2D por defecto) dentro del proyecto .chan.",
                properties: [
                    "projectPath": prop("string", "Ruta al proyecto .chan."),
                    "templateId": prop("string", "ID de plantilla (ej. 'builtin-editorial-swiss-launch')."),
                    "theme": enumProp(themes, "Tema editorial opcional a aplicar tras generar los slides."),
                    "replaceExistingSlides": prop("boolean", "true para reemplazar los slides existentes, false para añadir al final.")
                ],
                required: ["projectPath"]
            ),
            tool(
                name: "store_add_language",
                description: "Añade un idioma al proyecto de tiendas .chan (ej. 'en', 'pt', 'fr', 'de').",
                properties: [
                    "projectPath": prop("string", "Ruta al proyecto .chan."),
                    "languageCode": prop("string", "Código ISO de idioma (ej. 'en', 'es', 'pt')."),
                    "languageName": prop("string", "Nombre legible opcional del idioma.")
                ],
                required: ["projectPath", "languageCode"]
            ),
            tool(
                name: "store_update_slide",
                description: "Actualiza un slide de tienda por index o slideId: textos localizados por idioma, plantilla de layout, fuente, motivo, estilo de marco (flat2D/realistic3D/clay3D), rotación 3D, escala/posición y captura.",
                properties: [
                    "projectPath": prop("string", "Ruta al proyecto .chan."),
                    "index": prop("integer", "Índice base 0 del slide."),
                    "slideId": prop("string", "UUID del slide (alternativa a index)."),
                    "language": prop("string", "Código de idioma a editar (ej. 'es', 'en')."),
                    "headline": prop("string", "Título principal (*palabra* = color acento)."),
                    "subtitle": prop("string", "Descripción / subtítulo."),
                    "eyebrow": prop("string", "Antetítulo opcional."),
                    "layout": enumProp(layouts, "Distribución del slide."),
                    "textAlignment": enumProp(["center", "leading"], "Alineación del texto."),
                    "fontFamily": enumProp(fonts, "Familia tipográfica."),
                    "backdropMotif": enumProp(motifs, "Motivo gráfico de fondo."),
                    "frameStyle": enumProp(frameStyles, "Estilo de dispositivo (flat2D, realistic3D, clay3D)."),
                    "deviceId": enumProp(deviceIds, "Modelo de dispositivo."),
                    "finishId": prop("string", "Acabado del dispositivo."),
                    "deviceScale": prop("number", "Escala del móvil (0.5 a 1.8)."),
                    "deviceOffsetX": prop("number", "Desplazamiento X (-0.45 a 0.45)."),
                    "deviceOffsetY": prop("number", "Desplazamiento Y (-0.35 a 0.35)."),
                    "headlineScale": prop("number", "Escala tipográfica (0.6 a 1.6)."),
                    "yaw": prop("number", "Rotación 3D Yaw en grados."),
                    "pitch": prop("number", "Elevación 3D Pitch en grados."),
                    "roll": prop("number", "Inclinación Roll en grados."),
                    "distance": prop("number", "Distancia 3D en metros."),
                    "screenImagePath": prop("string", "Ruta opcional de captura de pantalla para este slide/idioma.")
                ],
                required: ["projectPath"]
            ),
            tool(
                name: "store_apply_theme",
                description: "Aplica uno de los temas editoriales a todos los slides de tienda del proyecto .chan.",
                properties: [
                    "projectPath": prop("string", "Ruta al proyecto .chan."),
                    "theme": enumProp(themes, "Tema editorial.")
                ],
                required: ["projectPath", "theme"]
            ),
            tool(
                name: "store_export_batch",
                description: "Exporta en lote todos los slides de tienda a subcarpetas organizadas por idioma y tamaño de App Store / Google Play en PNG, JPEG, HEIC o TIFF con prefijo configurable.",
                properties: [
                    "projectPath": prop("string", "Ruta al proyecto .chan."),
                    "outputDir": prop("string", "Carpeta destino donde crear las subcarpetas exportadas."),
                    "presets": arrayProp("string", "Tamaños a exportar: \(storePresets.joined(separator: ", "))."),
                    "languages": arrayProp("string", "Idiomas a exportar (ej. ['es', 'en'])."),
                    "prefix": prop("string", "Prefijo de carpetas y archivos."),
                    "includePrefixInFilenames": prop("boolean", "Incluir prefijo en los nombres de archivo."),
                    "format": enumProp(formats, "Formato de imagen de salida (png, jpeg, heic, tiff)."),
                    "quality": prop("number", "Calidad 0.1–1.0 para jpeg/heic.")
                ],
                required: ["projectPath", "outputDir"]
            )
        ]
    }

    private static func tool(
        name: String,
        description: String,
        properties: [String: Any],
        required: [String]
    ) -> [String: Any] {
        [
            "name": name,
            "description": description,
            "inputSchema": [
                "type": "object",
                "properties": properties,
                "required": required
            ]
        ]
    }

    private static func prop(_ type: String, _ description: String) -> [String: Any] {
        ["type": type, "description": description]
    }

    private static func enumProp(_ values: [String], _ description: String) -> [String: Any] {
        ["type": "string", "enum": values, "description": description]
    }

    private static func arrayProp(_ itemType: String, _ description: String) -> [String: Any] {
        ["type": "array", "items": ["type": itemType], "description": description]
    }
}
