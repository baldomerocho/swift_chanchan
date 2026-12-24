# Chanchan — Mockup 3D & Store Screenshot Studio (macOS / Swift)

Aplicación nativa de macOS construida con **Swift 6 + SwiftUI + RealityKit + Metal** para crear mockups 3D de dispositivos iOS/Android y diseñar/exportar capturas profesionales en lote para **App Store** y **Google Play**.

## Funcionalidades actuales

### Fase 1 — Mockup Studio 3D
- **Viewport 3D interactivo (`RealityView`)** con órbita, zoom por scroll/trackpad, 6 presets de cámara y encuadre WYSIWYG 1:1 con la resolución de salida.
- **Dispositivos iOS y Android procedurales** (`iPhone 16 Pro`, `Pixel 9 Pro`, `Galaxy S25 Ultra`) + importación de modelos `.usdz` externos.
- **Carpa de difusores HDRI 32-bit float** (`EnvironmentResource`) para reflejos suaves y realistas en pantalla, cristal trasero y marco metálico.
- **Exportación offscreen PNG (`RealityRenderer` + Metal)** en espacio `sRGB` con **MSAA 4× + 2× SSAA** y canal alfa transparente real.
- **Drag & Drop nativo AppKit** desde Finder/navegador y pegar capturas con `⌘V`.

### Fase 2 — Compositor Multi-Slide para App Store & Google Play
- Editor multi-slide con **Marco 2D vectorial** ultra-rápido por defecto (y opción bajo confirmación a **3D Realista** y **3D Clay Mate**).
- 5 temas editoriales (*Editorial Suizo*, *Color Vivo*, *Fintech Serif*, *Carbono Pro*, *Panorámico*), 6 familias tipográficas con resaltado inline `*palabra*`, motivos gráficos limpios (incluyendo onda panorámica continua entre slides) y **Vista Galería**.
- **Exportación en lote** para App Store 6.9"/6.5" y Google Play 9:16/QHD/Feature con prefijo personalizable de carpetas y archivos.

### Fase 3A — Proyectos `.chan`, Multi-idioma y Plantillas
- **Proyectos `.chan`** (paquete `project.json` + `assets/*.png`, `⌘S` / `⌘⇧S` / `⌘O` y apertura desde Finder).
- **Multi-idioma** por proyecto (`es`, `en`, `pt`, `fr`, `de`, `it`, `ja`) con textos y capturas opcionales por idioma y exportación en lote por idioma + tienda.
- **Sección de Plantillas (`⌘3` / `⌘4`)** con plantilla editorial oficial y guardado de plantillas personalizadas.

### Fase 3B — Modo Recolección y Captura Directa (iPhone USB / Simulator / Android ADB)
- **Captura en vivo** desde **iPhone/iPad físico por USB** (nativo con `CoreMediaIO` + `AVFoundation`), **Simuladores iOS** (`xcrun simctl`) y **Android físicos o emuladores** (`adb`), con monitor en vivo, animación de flash y sonido nativo de obturador.
  > **Nota (iPhone físico por USB):** la primera vez que captures desde un iPhone o iPad físico conectado por USB, macOS te pedirá confirmar el permiso de **Cámara** para leer la señal de pantalla USB (es el mecanismo estándar de `CoreMediaIO` que usa QuickTime Player).
- **Flujo rápido en 3 pasos:** 1) mirar el monitor en vivo y capturar (`⌘⇧C`) → 2) redactar *Título y descripción* (navegando con `Tab`) o *Nota rápida* y ordenar la secuencia → 3) elegir la plantilla al final para generar los slides en Marco 2D. Todo se guarda dentro del paquete `.chan`.

### Fase 3C — Animación 3D y Exportación a Video
- **5 presets de movimiento 3D:** *Giro Hero*, *Zoom Dramático*, *Flotación*, *Vuelta 360°* e *Isométrico*, además de keyframes personalizados (**Fijar Inicio** → **Fijar Fin**).
- **5 curvas suaves predefinidas:** *Ease In-Out (Cubic)*, *Desaceleración (Expo Out)*, *Rebote suave (Spring)*, *Flotación (Sine)* y *Lineal*, con duración ajustable (1–10s), 30/60 FPS y modo **Ida y vuelta (Loop)**.
- **Barra de línea de tiempo flotante** en el viewport 3D con reproducción en tiempo real, scrubber manual y saltos rápidos A/B.
- **Exportación determinista a video (`⌘⇧E`)** con `RealityRenderer` + Metal (MSAA 4×) y `AVAssetWriter`: **MP4 H.264**, **MP4 HEVC (H.265)** y **MOV ProRes 4444 con canal alfa transparente real** en 1080p, 4K, 9:16 Reels y 1:1. La configuración de animación se guarda dentro del archivo `.chan`.

### Fase 3D — CLI (`chanchan-cli`) y Servidor MCP (para Agentes de IA)
Binario nativo Swift compartido con el motor de Chanchan que expone **15 herramientas MCP** (`v0.5.0`) por `stdio` (JSON-RPC 2.0) y ejecución directa por terminal:
- **Dispositivos:** `devices_list`, `device_capture`
- **Proyectos `.chan`:** `project_create`, `project_inspect`
- **Mockup 3D (todos los ejes, formatos, reflejos HDRI y video):** `mockup3d_configure`, `mockup3d_render` (`png` / `jpeg` / `heic` / `tiff`), `mockup3d_render_video` (MP4 H.264/HEVC y MOV ProRes 4444 transparente) — soporta `environmentRotation` (`0–360°`), 6 presets HDRI y `screenVideoPath` (`videoTime` para fotograma fijo)
- **Modo Recolección + Agente:** `collector_add_capture`, `collector_update_item` (el agente lee tus notas rápidas y redacta título + descripción), `collector_reorder` (define posiciones finales), `collector_generate_slides`
- **Tiendas & Multi-idioma:** `store_add_language`, `store_update_slide`, `store_apply_theme`, `store_export_batch`

### Fase 4 — Realismo de Hardware, Escenarios HDRI y Video en Pantalla
- **Texturas PBR procedurales y micro-detalles:** chasis con rugosidad de titanio cepillado, cristal trasero esmerilado satinado, óptica multicapa con iris y aro especular zafiro, flash LED, LiDAR/sensor AF, auricular superior, bandas de antena, puerto USB-C inferior con rejillas de altavoz/micrófono y botón *Camera Control* en iPhone 16 Pro.
- **6 escenarios HDRI 32-bit float + ángulo de reflejos:** añade *Loft Arquitectónico*, *Neón Controlado* y *Hora Dorada* junto al slider **Ángulo de reflejos (`0–360°`)** sincronizado en tiempo real en viewport, PNG y video (`inheritsRotation = true`).
- **Video en pantalla:** arrastra o importa archivos `MP4`, `MOV` o `M4V` en la pantalla del Mockup 3D para previsualizar en bucle (`VideoMaterial`) y exportar videos con sincronización determinista fotograma a fotograma.

#### Configuración MCP (`mcp_config.json` / Claude Desktop / Cursor / Antigravity)

```json
{
  "mcpServers": {
    "chanchan": {
      "command": "/Users/baldomerocho/Projects/editor/chanchan/.build/DerivedData/Build/Products/Release/chanchan-cli",
      "args": ["mcp"]
    }
  }
}
```

#### Uso rápido desde CLI

```bash
# Compilar la app y el CLI/MCP en Release
xcodegen generate
xcodebuild -project Chanchan.xcodeproj -scheme chanchan-cli -configuration Release -derivedDataPath .build/DerivedData build
xcodebuild -project Chanchan.xcodeproj -scheme Chanchan -configuration Release -derivedDataPath .build/DerivedData build

# Ejemplos CLI
./.build/DerivedData/Build/Products/Release/chanchan-cli devices
./.build/DerivedData/Build/Products/Release/chanchan-cli call mockup3d_render '{"outputPath":"/tmp/hero.jpg","deviceId":"iphone-16-pro","yaw":-25,"pitch":8,"roll":5,"format":"jpeg"}'
./.build/DerivedData/Build/Products/Release/chanchan-cli call mockup3d_render_video '{"outputPath":"/tmp/hero.mp4","deviceId":"iphone-16-pro","animationPreset":"heroReveal","easing":"easeOutExpo","duration":3.0,"fps":30,"codec":"h264MP4"}'
```

Consulta el historial de fases y estado completo en [ROADMAP.md](ROADMAP.md).

## Compilar y ejecutar

Requisitos: macOS 15+, Xcode 16+/26+, [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
xcodegen generate
xcodebuild -project Chanchan.xcodeproj -scheme Chanchan -configuration Release -derivedDataPath .build/DerivedData build
open .build/DerivedData/Build/Products/Release/Chanchan.app
```
