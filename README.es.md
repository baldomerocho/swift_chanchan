[English](README.md) | **Español**

<p align="center">
  <img src="docs/assets/readme-banner-es.png" alt="Chanchan — Estudio Nativo macOS de Mockups 3D y Capturas para Tiendas (Gemelos del Popol Vuh tallados en jade maya)" width="880" />
</p>

# Chanchan — Mockup 3D & Store Screenshot Studio (macOS / Swift)

Una **alternativa open-source nativa para macOS a Rotato y AppMockUp Studio**, construida con **Swift 6 + SwiftUI + RealityKit + Metal**. Crea mockups 3D fotorrealistas y videos animados de **iPhone, iPad, Mac y Android**, diseña y exporta capturas multi-slide para **App Store / Mac App Store / Google Play**, captura pantallas en vivo desde dispositivos USB y simuladores, y automatiza todo mediante CLI y **Servidor MCP**.

> *Chanchan* significa **«similar»** en lengua maya — representado por los **gemelos del Popol Vuh** (*Hunahpú / Junajpu* e *Ixbalanqué / Xbalanke*) tallados en jade. Chanchan es un proyecto open-source independiente y no está afiliado a Rotato ni a AppMockUp Studio.

<p align="center">
  <img src="docs/assets/app-ui.png" alt="Interfaz nativa macOS de Chanchan — Estudio oscuro en Obsidiana y Jade Maya" width="880" />
</p>

<p align="center">
  <img src="docs/assets/hero-multi-device.png" alt="Escena 3D MacBook Pro 16 e iPhone 16 Pro sobre Ónix Negro y Oro en Chanchan" width="820" />
</p>

<p align="center">
  <img src="docs/assets/hero-marble.png" alt="Escena 3D iPad Pro 13 e iPhone 16 Pro sobre Mármol Carrara en Chanchan" width="820" />
</p>

<p align="center">
  <img src="docs/assets/stage-greek-column.png" alt="Chanchan iPhone 16 Pro sobre una columna griega dórica 3D procedural de Mármol Carrara" width="820" />
</p>

<p align="center">
  <img src="docs/assets/hero-demo.gif" alt="GIF animado de mockup 3D orbitando una columna griega de mármol sobre Jade Maya" width="600" />
</p>

---

## Funcionalidades

### Fase 1 — Mockup Studio 3D
- **Viewport 3D interactivo (`RealityView`)** con órbita, zoom por scroll/trackpad, 6 presets de cámara y encuadre WYSIWYG 1:1 con la resolución de salida.
- **Dispositivos 3D procedurales** (`iPhone 16 Pro`, `Pixel 9 Pro`, `Galaxy S25 Ultra`, `iPad Pro 13" M4`, `MacBook Pro 16"`) + importación de modelos `.usdz` externos.
- **Renderizado offscreen Metal (`RealityRenderer`)** en espacio `sRGB` con **MSAA 4× + 2× SSAA** y canal alfa transparente real (`PNG`, `JPEG`, `HEIC`, `TIFF`).
- **Drag & Drop nativo AppKit** desde Finder/navegador y pegar capturas con `⌘V`.

### Fase 2 — Compositor Multi-Slide para Tiendas
- **Marco 2D vectorial** ultra-rápido por defecto (con confirmación explícita antes de cambiar a **3D Realista** o **3D Clay Mate**).
- 5 temas editoriales (*Editorial Suizo*, *Color Vivo*, *Fintech Serif*, *Carbono Pro*, *Panorámico*), 6 familias tipográficas con resaltado inline `*palabra*`, motivos gráficos limpios (incluyendo onda panorámica continua) y **Vista Galería**.
- **Exportación en lote** con prefijo personalizable de carpetas y archivos para:
  - **App Store 6.9"** (`1320 × 2868`), **App Store 6.5"** (`1284 × 2778`)
  - **App Store iPad 13"** (`2064 × 2752`)
  - **Mac App Store** (`2880 × 1800`)
  - **Google Play 9:16** (`1080 × 1920`), **QHD** (`1440 × 2560`), **Feature Graphic** (`1024 × 500`)

### Fase 3A — Proyectos `.chan`, Multi-idioma y Plantillas
- **Proyectos `.chan`** (paquete `project.json` + `assets/*.png`, `⌘S` / `⌘⇧S` / `⌘O` y apertura desde Finder).
- **Multi-idioma** por proyecto (`es`, `en`, `pt`, `fr`, `de`, `it`, `ja`) con textos y capturas opcionales por idioma y exportación en lote organizada por idioma + tienda.
- **Sección de Plantillas** con plantilla editorial oficial y guardado de plantillas personalizadas (`.chantemplate`).

### Fase 3B — Modo Recolección y Captura Directa (iPhone USB / Simulator / Android ADB)
- **Captura en vivo** desde **iPhone/iPad físico por USB** (nativo con `CoreMediaIO` + `AVFoundation`), **Simuladores iOS/iPadOS** (`xcrun simctl`) y **Android físicos o emuladores** (`adb`), con monitor en vivo, animación de flash y sonido nativo de obturador.
  > **Nota (iPhone/iPad físico por USB):** la primera vez que captures desde un iPhone o iPad físico conectado por USB, macOS te pedirá confirmar el permiso de **Cámara** para leer la señal de pantalla USB (es el mecanismo estándar de `CoreMediaIO` que usa QuickTime Player).
- **Flujo rápido en 3 pasos:** 1) mirar el monitor en vivo y capturar (`⌘⇧C`) → 2) redactar *Título y descripción* (navegando con `Tab`) o *Nota rápida* y ordenar la secuencia → 3) elegir la plantilla al final para generar los slides en Marco 2D.

### Fase 3C — Animación 3D y Exportación a Video
- **5 presets de movimiento 3D** (*Giro Hero*, *Zoom Dramático*, *Flotación*, *Vuelta 360°*, *Isométrico*) + keyframes personalizados (**Fijar Inicio** → **Fijar Fin**).
- **5 curvas suaves predefinidas** (*Ease In-Out Cubic*, *Expo Out*, *Rebote suave Spring*, *Flotación Sine*, *Lineal*), duración (`1–10s`), `30/60 FPS` y loop **Ida y vuelta**.
- **Barra de línea de tiempo flotante** con reproducción en tiempo real, scrubber manual y saltos rápidos `A`/`B`.
- **Exportación determinista (`⌘⇧E`)** con `RealityRenderer` + Metal (`MSAA 4×`) y `AVAssetWriter`: **MP4 H.264**, **MP4 HEVC (H.265)** y **MOV ProRes 4444 con canal alfa transparente real** (`1080p`, `4K`, `9:16`, `1:1`). Se guarda dentro del archivo `.chan`.

### Fase 3D — CLI (`chanchan-cli`) y Servidor MCP (`v1.0.0`)
Binario nativo Swift compartido con el motor de Chanchan que expone **15 herramientas MCP** por `stdio` (JSON-RPC 2.0) y ejecución directa por terminal:
- **Dispositivos:** `devices_list`, `device_capture`
- **Proyectos `.chan`:** `project_create`, `project_inspect`
- **Mockup 3D y Video:** `mockup3d_configure`, `mockup3d_render`, `mockup3d_render_video` (escenas multi-dispositivo `sceneComposition`, fondos custom color/degradado/imagen con desenfoque, todos los ejes de rotación y paneo X/Y/Z, 6 presets HDRI, `environmentRotation` `0–360°`, `screenVideoPath`, multi-keyframe `keyframes`, títulos animados `textOverlay`, `png`/`jpeg`/`heic`/`tiff`, MP4 H.264/HEVC, MOV ProRes 4444 alfa y **GIF animado**)
- **Modo Recolección + Agente:** `collector_add_capture`, `collector_update_item` (convierte notas rápidas en título + descripción), `collector_reorder`, `collector_generate_slides`
- **Tiendas & Multi-idioma:** `store_add_language`, `store_update_slide`, `store_apply_theme`, `store_export_batch`

### Fase 4 — Realismo de Hardware PBR, 6 Escenarios HDRI y Video en Pantalla
- **Texturas PBR procedurales y micro-detalles:** chasis con rugosidad de titanio cepillado, cristal trasero esmerilado satinado, óptica multicapa con iris y aro especular zafiro, flash LED, LiDAR/sensor AF, auricular superior, bandas de antena, puerto USB-C inferior con rejillas de altavoz/micrófono y botón *Camera Control* en iPhone 16 Pro.
- **6 escenarios HDRI 32-bit float:** *Estudio Suave*, *Contraluz Pro*, *Luz Día*, *Loft Arquitectónico* (ventanal 2×2), *Neón Controlado* (cian/magenta/violeta) y *Hora Dorada*.
- **Ángulo de reflejos en tiempo real (`0–360°`)** con `inheritsRotation = true` y paridad 1:1 en `RealityView`, `OffscreenRenderer` y `VideoExporter`.
- **Video en pantalla (`VideoMaterial`):** arrastra o importa `MP4`, `MOV` o `M4V` para previsualizar en bucle silenciado y exportar videos sincronizados fotograma a fotograma conservando los reflejos de cristal.

### Fase 5 — Catálogo Multi-Dispositivo (iPad Pro 13" M4 y MacBook Pro 16")
- **iPad Pro 13" (M4)** procedural en 3D y 2D (altavoces cuádruples, botón superior, módulo doble con LiDAR y flash, *Negro Espacial* / *Plata*, UI de ejemplo iPadOS a 2 columnas).
- **MacBook Pro 16"** procedural en 3D y 2D (base unibody de aluminio, teclado procedural y trackpad Force Touch, bisagra, muesca frontal, puertos MagSafe/USB-C/HDMI, notch en pantalla, labio base en Marco 2D, UI de ejemplo macOS 16:10).
- **Nuevos presets de tienda:** `App Store iPad 13"` (`2064 × 2752`) y `Mac App Store` (`2880 × 1800`).

### Fase 6 — Títulos Animados en Video y Timeline Multi-Keyframe
- **Tipografía cinética animada** (*Lateral Izquierdo*, *Lateral Derecho*, *Superior Centrado*, *Inferior*) con *Deslizar suave*, *Rebote (Spring)*, *Línea por línea* y *Estático*, resaltado `*palabra*`, tiempos `Aparece / Desaparece` y paridad 1:1 en viewport, PNG, MP4 y ProRes 4444 transparente.
- **Storyboard multi-keyframe** (3+ puntos con botón `+ KF`, chips navegables y eliminables) más 2 nuevos presets (*Historia 3-Tiempos* y *Órbita y Zoom*), persistido en `.chan` y controlable por MCP (`keyframes` y `textOverlay`).

### Fase 7 — MacBook Pro Estilizado, Escenas Multi-Dispositivo e Inspector de 4 Pestañas
- **MacBook Pro 16" refinado:** base y tapa ultra-delgadas, aluminio real visible en el reposamanos, pozo de teclado negro mate empotrado, altavoces punteados, trackpad Force Touch con borde fino, pies de goma, bisagra discreta y apertura de 105°.
- **Escenas 3D multi-dispositivo:** `Individual`, `Mac + iPhone`, `iPad + iPhone` e `iOS + Android` con dispositivo, acabado y captura independientes en viewport, PNG, video, `.chan` y MCP (`v0.8.0`).
- **Inspector simplificado en 4 pestañas** (`Escena`, `Encuadre`, `Estudio`, `Video`) con tarjetas aireadas, swatches visuales de fondo e iluminación HDRI, y controles avanzados plegables para rotación/paneo X/Y/Z y títulos en video.

### Fase 8 — Línea de Tiempo NLE, Fondos Custom, GIF Animado y 5 Plantillas
- **Línea de tiempo clásica estilo editor (NLE)** (`VideoTimelineDockView`): barra de transporte, regla de tiempo (`0.5s`), cabezal arrastrable y 3 pistas visuales (*Cámara 3D* con diamantes arrastrables, *Títulos* con asas de recorte/deslizamiento y *Pantalla*).
- **Fondos personalizados en 3D:** color sólido libre, degradado de 2 colores con ángulo e imagen propia con desenfoque gaussiano opcional, sincronizados 1:1 en viewport, PNG, video y GIF.
- **6 fondos de piedras nobles y minerales** (`stoneJadeMaya`, `stoneChineseJade`, `stoneOnyxGold`, `stoneCarraraMarble`, `stoneNeroMarquina`, `stoneTravertine`): *Jade Maya*, *Jade Chino (Celadón)*, *Ónix & Oro*, *Mármol Carrara*, *Nero Marquina* y *Travertino*, con desenfoque bokeh opcional en la app, CLI y MCP.
- **3 escenarios 3D arquitectónicos procedurales de piedra** (`greekColumn`, `stoneBlock`, `ovalCyclorama`): **Columna Griega** dórica (ábaco biselado, equino curvo, collar astrágalo y 20 estrías cóncavas), **Bloque de Piedra** biselado minimalista y **Sinfín Ovalado** de 360° — combinables con cualquiera de las 6 piedras PBR, con sombras direccionales dinámicas reales (`DirectionalLightComponent.Shadow`) y reflejo sutil simulado en piedra pulida (`stageReflectionEnabled`).
- **Exportación a GIF animado** (`animatedGIF`) lista para READMEs de GitHub, Notion, X y Product Hunt.
- **5 plantillas oficiales para Tiendas** (todas en Marco 2D por defecto): *Editorial Suizo*, *Fintech Oscuro*, *Color Vivo Social*, *Panorámico Continuo* e *iPad & Mac Pro*.

### Fase 9 — Acabado v1.0.0 y Distribución
- Icono oficial `AppIcon`, **Deshacer / Rehacer** (`⌘Z` / `⌘⇧Z`), menú **Abrir reciente** para proyectos `.chan` y empaquetado `.dmg` automatizado en [`scripts/package_release.sh`](scripts/package_release.sh).

<p align="center">
  <img src="docs/assets/store-showcase.png" alt="Ejemplo de captura App Store 6.9 hecha con Chanchan" width="240" />
</p>

---

## Configuración MCP (`mcp_config.json` / Claude Desktop / Cursor / Antigravity)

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

## Compilar y ejecutar

Requisitos: **macOS 15+**, **Xcode 16+/26+**, [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
xcodegen generate

# Compilar CLI / MCP en Release
xcodebuild -project Chanchan.xcodeproj -scheme chanchan-cli -configuration Release -derivedDataPath .build/DerivedData build

# Compilar y abrir Chanchan.app en Release
xcodebuild -project Chanchan.xcodeproj -scheme Chanchan -configuration Release -derivedDataPath .build/DerivedData build
open .build/DerivedData/Build/Products/Release/Chanchan.app

# Ejemplos CLI
./.build/DerivedData/Build/Products/Release/chanchan-cli devices
./.build/DerivedData/Build/Products/Release/chanchan-cli call mockup3d_render '{"outputPath":"/tmp/hero.jpg","deviceId":"macbook-pro-16","finishId":"silver-aluminum","lightingPreset":"architecturalLoft","environmentRotation":45,"format":"jpeg"}'
./.build/DerivedData/Build/Products/Release/chanchan-cli call mockup3d_render_video '{"outputPath":"/tmp/hero.mp4","deviceId":"iphone-16-pro","animationPreset":"heroReveal","easing":"easeOutExpo","duration":3.0,"fps":30,"codec":"h264MP4"}'
```

Consulta el historial de fases y estado completo en [ROADMAP.md](ROADMAP.md).

## Licencia

Distribuido bajo la licencia [GNU General Public License v3.0 (GPL-3.0)](LICENSE).
