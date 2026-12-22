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

### Fase 3D — CLI (`chanchan-cli`) y Servidor MCP (para Agentes de IA)
Binario nativo Swift compartido con el motor de Chanchan que expone **14 herramientas MCP** por `stdio` (JSON-RPC 2.0) y ejecución directa por terminal:
- **Dispositivos:** `devices_list`, `device_capture`
- **Proyectos `.chan`:** `project_create`, `project_inspect`
- **Mockup 3D (todos los ejes + formatos):** `mockup3d_configure`, `mockup3d_render` (`yaw`, `pitch`, `roll`, `distance`, `fov`, `panX`, `panY`, asignación de capturas, salida `png` / `jpeg` / `heic` / `tiff`)
- **Modo Recolección + Agente:** `collector_add_capture`, `collector_update_item` (el agente lee tus notas rápidas y redacta título + descripción), `collector_reorder` (define posiciones finales), `collector_generate_slides`
- **Tiendas & Multi-idioma:** `store_add_language`, `store_update_slide`, `store_apply_theme`, `store_export_batch`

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
```

Consulta el plan completo de próximas fases (Animación 3D/Video y Fase 4 de realismo) en [ROADMAP.md](ROADMAP.md).

## Compilar y ejecutar

Requisitos: macOS 15+, Xcode 16+/26+, [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
xcodegen generate
xcodebuild -project Chanchan.xcodeproj -scheme Chanchan -configuration Release -derivedDataPath .build/DerivedData build
open .build/DerivedData/Build/Products/Release/Chanchan.app
```
