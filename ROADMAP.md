# Chanchan — Roadmap de Desarrollo

## Completado
- **Fase 1 — Mockup Studio 3D:** Viewport interactivo `RealityView` + modelos procedurales (iPhone 16 Pro, Pixel 9 Pro, Galaxy S25 Ultra) + soporte `.usdz` + carpa de difusores HDRI 32-bit float + exportación offscreen PNG alfa (`RealityRenderer` + Metal MSAA 4× + 2× SSAA) + drag & drop nativo AppKit.
- **Fase 2 — Compositor Multi-Slide para Tiendas:** Editor multi-slide con vista Galería, temas editoriales inspirados en AppMockUp Studio, 6 familias tipográficas + resaltado `*palabra*`, marcos 3D Realista / 3D Clay Mate / Marco 2D, onda panorámica continua, vista previa cacheada a tamaño nativo y exportación en lote con prefijo configurable.

## Fase 3 — Producción, Automatización y Video
- [x] **3A — Proyectos `.chan`, Multi-idioma y Sección de Plantillas** *(completado)*
  - Guardar y abrir proyectos completos en formato paquete `.chan` (`⌘S` / `⌘⇧S` / `⌘O` + doble clic en Finder).
  - Multi-idioma por proyecto (`es`, `en`, `pt`, `fr`, `de`, etc.) con textos y capturas opcionales por idioma y exportación en lote organizada por idioma + tienda.
  - Nueva pestaña **Plantillas** (`⌘3`) empezando con 1 plantilla editorial curada + guardado de plantillas propias.
- [x] **3B — Modo Recolección de Capturas (iOS Simulator + Android ADB)** *(completado)*
  - Captura directa desde simuladores iOS (`xcrun simctl`) y dispositivos/emuladores Android (`adb`).
  - Flujo rápido por etapas: 1) capturar pantalla → 2) dejar nota simple o redactar título y descripción navegando con `Tab` y ordenar la secuencia → 3) elegir plantilla al final para generar los slides.
- [x] **3C — Animación 3D y Exportación a Video (estilo Rotato)** *(completado)*
  - Keyframes de cámara (Inicio → Fin) con 5 curvas suaves predefinidas (*Ease In-Out*, *Expo Out*, *Spring*, *Sine*, *Lineal*), 5 presets de movimiento (*Giro Hero*, *Zoom Dramático*, *Flotación*, *Vuelta 360°*, *Isométrico*), loop *Ida y vuelta* y barra flotante de reproducción + scrubber en el viewport.
  - Exportación determinista fotograma a fotograma con `RealityRenderer` + Metal (MSAA 4×) a **MP4 H.264**, **MP4 HEVC** y **MOV ProRes 4444 con canal alfa transparente real** (`AVAssetWriter`), persistencia en `.chan` y automatización vía `mockup3d_render_video`.
- [x] **3D — CLI (`chanchan-cli`) y Servidor MCP** *(completado)*
  - Binario nativo Swift `chanchan-cli` con comandos directos y servidor MCP JSON-RPC 2.0 por `stdio` (15 herramientas).
  - Control total por agente: dispositivos/captura, rotación 3D en todos los ejes, animación y renderizado de video 3D, formatos `png`/`jpeg`/`heic`/`tiff`, lectura de notas del Modo Recolección en `.chan`, redacción de título/descripción, reordenamiento, generación de slides con plantilla, multi-idioma y exportación en lote.

## Fase 4 — Realismo, Escenarios HDRI y Video en Pantalla
- [x] **Realismo geométrico y PBR de dispositivos 3D** *(completado)*
  - Mapas de rugosidad procedurales (titanio cepillado direccional y cristal trasero satinado/esmerilado) cacheados en memoria.
  - Óptica multicapa con iris mate, borde especular zafiro, flash LED, sensor LiDAR/AF, ranura de auricular superior, bandas dieléctricas de antena, puerto USB-C inferior con rejillas de altavoz/micrófono y botón *Camera Control* en iPhone 16 Pro.
- [x] **Escenarios de iluminación y reflejos HDRI avanzados + rotación** *(completado)*
  - 6 estudios HDRI 32-bit float: *Estudio Suave*, *Contraluz Pro*, *Luz Día*, *Loft Arquitectónico* (ventanal 2×2), *Neón Controlado* (cian/magenta/violeta) y *Hora Dorada*.
  - Control deslizante **Ángulo de reflejos** (`0–360°`) en tiempo real con `inheritsRotation = true` y paridad 1:1 en `RealityView`, `OffscreenRenderer` y `VideoExporter`.
- [x] **Video en pantalla (`VideoMaterial`) y exportación sincronizada** *(completado)*
  - Arrastrar o elegir videos `MP4`/`MOV`/`M4V` en la pantalla del dispositivo con reproducción en bucle silenciado en el viewport y extracción determinista fotograma a fotograma en exportaciones de video (`screenVideoPath` en CLI/MCP).

## Fase 5 — Catálogo Multi-Dispositivo (iPad Pro 13" M4 + MacBook Pro 16")
- [x] **iPad Pro 13" (M4) en 3D y 2D** *(completado)*
  - Altavoces cuádruples, botón superior, módulo doble de cámara con LiDAR y flash, acabados *Negro Espacial* / *Plata* y UI de ejemplo iPadOS a 2 columnas.
- [x] **MacBook Pro 16" en 3D y 2D** *(completado)*
  - Base unibody de aluminio con teclado procedural y trackpad Force Touch, bisagra, muesca frontal, puertos MagSafe/USB-C/HDMI, pantalla 16:10 con notch, labio metálico en Marco 2D y UI de ejemplo macOS.
- [x] **Presets App Store iPad 13" (`2064×2752`) y Mac App Store (`2880×1800`)** *(completado)*
  - Integrados en el compositor de tiendas, exportación por lotes, auto-detección en Recolección y servidor MCP (`v0.6.0`).

## Fase 6 — Títulos Animados en Video y Storyboard Multi-Keyframe
- [x] **Tipografía cinética animada 1:1 en Viewport, PNG y Video** *(completado)*
  - Posiciones *Lateral Izquierdo*, *Lateral Derecho*, *Superior Centrado* e *Inferior (Lower-Third)* con animaciones *Deslizar suave*, *Rebote (Spring)*, *Línea por línea* y *Estático*, soporte `*palabra*` acentuada, tiempos `Aparece / Desaparece` y transparencia real en ProRes 4444.
- [x] **Timeline Multi-Keyframe (3+ puntos) y 2 nuevos presets** *(completado)*
  - Botón `+ KF` / **Añadir Keyframe aquí**, chips navegables/eliminables y presets *Historia 3-Tiempos* (`showcaseStory`) y *Órbita y Zoom* (`orbitAndZoom`).
  - Persistido en `.chan` y expuesto en el servidor MCP (`v0.7.0`: `keyframes` y `textOverlay`).

## Backlog de Pulido Visual
- [ ] Refinar proporciones y esbeltez del modelo 3D de MacBook Pro 16" (hacer la base y bisagra más delgadas y estilizadas).
