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
- **Sección de Plantillas (`⌘3`)** con plantilla editorial oficial y guardado de plantillas personalizadas.

Consulta el plan completo de próximas fases (Modo Recolección Simulator/ADB, Animación 3D/Video y CLI/MCP) en [ROADMAP.md](ROADMAP.md).

## Compilar y ejecutar

Requisitos: macOS 15+, Xcode 16+/26+, [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
xcodegen generate
xcodebuild -project Chanchan.xcodeproj -scheme Chanchan -configuration Release -derivedDataPath .build/DerivedData build
open .build/DerivedData/Build/Products/Release/Chanchan.app
```
