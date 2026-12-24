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

## Fase 4 — Realismo y Escenarios (Backlog futuro — baja prioridad por ahora)
- [ ] Aumentar el realismo geométrico y de materiales de los dispositivos 3D (micro-textura de titanio cepillado, puertos/altavoces, óptica multicapa en cámaras, modelos USDZ de alta fidelidad).
- [ ] Crear escenarios de iluminación y reflejos HDRI más ricos y variados (estudio arquitectónico, luz natural ventana, neón controlado, reflejos personalizables).
