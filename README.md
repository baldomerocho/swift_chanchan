**English** | [Español](README.es.md)

<p align="center">
  <img src="docs/assets/readme-banner.png" alt="Chanchan — Native macOS 3D Mockup & Store Screenshot Studio (Popol Vuh Hero Twins carved in Mayan jade)" width="880" />
</p>

# Chanchan — Native macOS 3D Mockup & Store Screenshot Studio

An open-source, native macOS **alternative to Rotato and AppMockUp Studio**, built with **Swift 6 + SwiftUI + RealityKit + Metal**. Create photorealistic 3D mockups and animated videos for **iPhone, iPad, Mac, and Android**, design multi-slide **App Store / Mac App Store / Google Play** screenshot sets, capture live screens directly from USB devices and simulators, and automate entire workflows through a native CLI and **MCP Server**.

> *Chanchan* means **"similar"** in Mayan — represented by the **Hero Twins of the Popol Vuh** (*Hunahpú / Junajpu* and *Ixbalanqué / Xbalanke*) carved in jade. Chanchan is an independent open-source project and is not affiliated with Rotato or AppMockUp Studio.

<p align="center">
  <img src="docs/assets/app-ui.png" alt="Chanchan native macOS Studio UI — Obsidian and Mayan Jade dark interface" width="880" />
</p>

<p align="center">
  <img src="docs/assets/hero-multi-device.png" alt="Chanchan MacBook Pro 16 and iPhone 16 Pro 3D scene on Black Onyx and Gold stone" width="820" />
</p>

<p align="center">
  <img src="docs/assets/hero-marble.png" alt="Chanchan iPad Pro 13 and iPhone 16 Pro 3D scene on Carrara white marble" width="820" />
</p>

<p align="center">
  <img src="docs/assets/stage-greek-column.png" alt="Chanchan iPhone 16 Pro on a 3D procedural fluted Carrara marble Greek column" width="820" />
</p>

<p align="center">
  <img src="docs/assets/hero-demo.gif" alt="Chanchan animated 3D mockup GIF orbiting a fluted Greek marble column over Mayan Jade" width="600" />
</p>

---

## Features

### Phase 1 — 3D Mockup Studio
- **Interactive 3D Viewport (`RealityView`)** with orbit, scroll/pinch zoom, 6 camera presets, and exact 1:1 WYSIWYG framing matching the output aspect ratio.
- **Procedural 3D devices** (`iPhone 16 Pro`, `Pixel 9 Pro`, `Galaxy S25 Ultra`, `iPad Pro 13" M4`, `MacBook Pro 16"`) plus custom `.usdz` model import.
- **Offscreen Metal rendering (`RealityRenderer`)** in `sRGB` with **MSAA 4× + 2× SSAA** and true alpha transparency (`PNG`, `JPEG`, `HEIC`, `TIFF`).
- **Native AppKit Drag & Drop** from Finder or browsers, plus paste from clipboard (`⌘V`).

### Phase 2 — Multi-Slide Store Screenshot Composer
- Fast **2D vector frame** by default (with an explicit confirmation dialog before switching slides to **3D Realistic** or **3D Clay Matte**).
- 5 editorial themes (*Editorial Suizo*, *Color Vivo*, *Fintech Serif*, *Carbono Pro*, *Panorámico*), 6 macOS font families with inline `*word*` accent highlighting, clean geometric motifs (including a continuous panoramic wave), and **Gallery View**.
- **Batch export** with customizable folder/file prefixes for:
  - **App Store 6.9"** (`1320 × 2868`), **App Store 6.5"** (`1284 × 2778`)
  - **App Store iPad 13"** (`2064 × 2752`)
  - **Mac App Store** (`2880 × 1800`)
  - **Google Play 9:16** (`1080 × 1920`), **QHD** (`1440 × 2560`), **Feature Graphic** (`1024 × 500`)

### Phase 3A — `.chan` Projects, Multi-Language & Templates
- **`.chan` package format** (`project.json` + `assets/*.png`, `⌘S` / `⌘⇧S` / `⌘O` and Finder double-click).
- **Multi-language projects** (`es`, `en`, `pt`, `fr`, `de`, `it`, `ja`) with localized copy, optional per-language screenshots, and organized batch export folders.
- **Templates Gallery** with built-in editorial template and custom `.chantemplate` saving.

### Phase 3B — Capture Collector Mode (iPhone USB / Simulator / Android ADB)
- **Live device capture** from **physical USB iPhone/iPad** (native `CoreMediaIO` + `AVFoundation`), **iOS/iPadOS Simulators** (`xcrun simctl`), and **physical/emulated Android** (`adb`), with live preview, shutter flash animation, and native shutter sound.
  > **Note (physical iPhone/iPad via USB):** the first time you capture from a physical iPhone or iPad connected via USB, macOS will ask for **Camera** permission to read the USB screen feed (the same standard `CoreMediaIO` mechanism used by QuickTime Player).
- **3-step workflow:** 1) monitor & capture (`⌘⇧C`) → 2) write *Title & Description* (`Tab` navigation) or leave a *Quick Note* and reorder → 3) pick a template at the end to generate 2D-framed slides.

### Phase 3C — 3D Animation & Video Export
- **5 motion presets** (*Hero Reveal*, *Dramatic Zoom*, *Gentle Float*, *Turntable 360°*, *Isometric Sweep*) + custom **Start / End** camera keyframes.
- **5 smooth easing curves** (*Ease In-Out Cubic*, *Expo Out*, *Soft Spring*, *Sine*, *Linear*), duration (`1–10s`), `30/60 FPS`, and **Ping-Pong Loop**.
- **Floating timeline bar** with live playback, scrubber, and `A`/`B` jumps.
- **Deterministic frame-by-frame export (`⌘⇧E`)** via `RealityRenderer` + Metal (`MSAA 4×`) → `AVAssetWriter`: **MP4 H.264**, **MP4 HEVC (H.265)**, and **MOV ProRes 4444 with real alpha transparency** (`1080p`, `4K`, `9:16`, `1:1`). Saved inside `.chan`.

### Phase 3D — CLI (`chanchan-cli`) & MCP Server (`v1.0.0`)
Native Swift binary sharing Chanchan's core engine, exposing **15 JSON-RPC 2.0 MCP tools** over `stdio` and direct CLI invocation:
- **Devices:** `devices_list`, `device_capture`
- **Projects:** `project_create`, `project_inspect`
- **3D Mockups & Video:** `mockup3d_configure`, `mockup3d_render`, `mockup3d_render_video` (multi-device `sceneComposition`, custom solid/gradient/blurred-image backgrounds, all rotation & pan X/Y/Z axes, 6 HDRI presets, `environmentRotation` `0–360°`, `screenVideoPath`, multi-keyframe `keyframes`, animated `textOverlay`, `png`/`jpeg`/`heic`/`tiff`, MP4 H.264/HEVC, MOV ProRes 4444 alpha, and **animated GIF**)
- **Collector Mode + Agent Authoring:** `collector_add_capture`, `collector_update_item` (turn raw user notes into store titles/descriptions), `collector_reorder`, `collector_generate_slides`
- **Stores & Multi-Language:** `store_add_language`, `store_update_slide`, `store_apply_theme`, `store_export_batch`

### Phase 4 — Hardware PBR Realism, 6 HDRI Studios & Video-on-Screen
- **Procedural PBR roughness maps & micro-details:** brushed titanium frame, satin frosted back glass, multi-layer sapphire camera optics with iris & specular collar, LED flash, LiDAR/AF sensor, earpiece slit, antenna bands, bottom USB-C cavity with speaker/mic grilles, and iPhone 16 Pro *Camera Control* button.
- **6 procedural 32-bit float HDRI studios:** *Studio Soft*, *Dramatic Rim*, *Clean Daylight*, *Architectural Loft* (2×2 mullioned window), *Controlled Neon* (cyan/magenta/violet), and *Golden Sunset*.
- **Real-time Reflection Angle (`0–360°`)** using `inheritsRotation = true` with 1:1 parity across `RealityView`, `OffscreenRenderer`, and `VideoExporter`.
- **Video-on-Screen (`VideoMaterial`):** drop or pick `MP4`, `MOV`, or `M4V` recordings for muted looping playback in the viewport and frame-synced deterministic video export with optical glass reflections preserved.

### Phase 5 — Multi-Device Studio (iPad Pro 13" M4 & MacBook Pro 16")
- **iPad Pro 13" (M4)** in procedural 3D & 2D (quad speakers, top power button, dual rear camera plateau with LiDAR & flash, *Space Black* / *Silver*, adaptive 2-column iPadOS sample UI).
- **MacBook Pro 16"** in procedural 3D & 2D (unibody aluminum deck, procedural keyboard & Force Touch trackpad, hinge barrel, front thumb-scoop, side MagSafe/USB-C/HDMI ports, centered display notch, wide 2D aluminum base lip, adaptive 16:10 macOS studio window sample UI).
- **New store presets:** `App Store iPad 13"` (`2064 × 2752`) and `Mac App Store` (`2880 × 1800`).

### Phase 6 — Animated Video Text Overlays & Multi-Keyframe Timeline
- **Kinetic typography overlays** (`Left Split`, `Right Split`, `Top Center`, `Lower-Third`) with *Fade Slide Up*, *Soft Spring Pop*, *Stagger Lines*, and *Static* animations, inline `*word*` accent highlighting, configurable `Appear / Disappear` timing, and 1:1 WYSIWYG parity across live viewport, PNG, MP4, and transparent ProRes 4444 exports.
- **Multi-keyframe camera storyboards** (3+ waypoints with `+ KF`, jump/delete chips) plus 2 multi-beat presets (*3-Beat Showcase* and *Orbit & Zoom*), saved in `.chan` and controllable via MCP (`keyframes` and `textOverlay`).

### Phase 7 — Sleek MacBook Pro, Multi-Device 3D Scenes & Clean 4-Tab UI
- **Refined MacBook Pro 16"**: razor-thin aluminum base and lid, real metallic palm rest, recessed black keyboard well, dotted speaker grilles, hairline Force Touch trackpad, rubber feet, slim tucked hinge, and 105° open angle.
- **Multi-device 3D compositions**: `Single`, `Mac + iPhone`, `iPad + iPhone`, and `iOS + Android` with independent primary/secondary devices, finishes, and screen images across viewport, PNG, video, `.chan`, and MCP (`v0.8.0`).
- **Simplified 4-tab inspector** (`Scene`, `Framing`, `Studio`, `Video`) with airy cards, visual background & HDRI mood swatches, and collapsible fine-tune controls for rotation/pan X/Y/Z and video titles.

### Phase 8 — NLE Video Timeline, Custom Backgrounds, Animated GIF & 5 Templates
- **Classic NLE-style docked timeline** (`VideoTimelineDockView`): transport controls, time ruler (`0.5s` ticks), draggable playhead, and 3 visual tracks (*3D Camera* with draggable keyframe diamonds, *Titles* clip with trim/slide handles, and *Screen Media*).
- **Custom 3D backgrounds**: free solid color, angled 2-color gradient, and custom image with optional Gaussian blur — synced 1:1 across viewport, PNG, video, and GIF exports.
- **6 luxury stone & mineral studio backgrounds** (`stoneJadeMaya`, `stoneChineseJade`, `stoneOnyxGold`, `stoneCarraraMarble`, `stoneNeroMarquina`, `stoneTravertine`): *Mayan Jade*, *Chinese Celadon Jade*, *Black Onyx & Gold*, *Carrara Marble*, *Nero Marquina*, and *Roman Travertine*, with optional bokeh blur across the app, CLI, and MCP.
- **3 procedural 3D architectural stone stages** (`greekColumn`, `stoneBlock`, `ovalCyclorama`): a fluted **Greek Doric Column** (abacus, curved echinus, astragal collar, and 20 concave flutes), a minimalist beveled **Stone Block**, and a seamless 360° **Oval Curved Cyclorama** — all accepting any of the 6 PBR stone materials, with real dynamic cast shadows (`DirectionalLightComponent.Shadow`) and subtle simulated glossy floor reflections (`stageReflectionEnabled`).
- **Animated GIF export** (`animatedGIF`) ready for GitHub READMEs, Notion, X, and Product Hunt.
- **5 official Store templates** (all defaulting to fast 2D vector frames): *Editorial Suizo*, *Fintech Oscuro*, *Color Vivo Social*, *Panorámico Continuo*, and *iPad & Mac Pro*.

### Phase 9 — v1.0.0 Polish & Distribution
- Official macOS `AppIcon`, **Undo / Redo** (`⌘Z` / `⌘⇧Z`), **Open Recent** `.chan` menu, and automated `.dmg` packaging via [`scripts/package_release.sh`](scripts/package_release.sh).

<p align="center">
  <img src="docs/assets/store-showcase.png" alt="Chanchan App Store 6.9 screenshot example" width="240" />
</p>

---

## MCP Configuration (`mcp_config.json` / Claude Desktop / Cursor / Antigravity)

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

## Build & Run

Requirements: **macOS 15+**, **Xcode 16+/26+**, [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
xcodegen generate

# Build CLI / MCP server (Release)
xcodebuild -project Chanchan.xcodeproj -scheme chanchan-cli -configuration Release -derivedDataPath .build/DerivedData build

# Build & launch Chanchan.app (Release)
xcodebuild -project Chanchan.xcodeproj -scheme Chanchan -configuration Release -derivedDataPath .build/DerivedData build
open .build/DerivedData/Build/Products/Release/Chanchan.app

# Quick CLI examples
./.build/DerivedData/Build/Products/Release/chanchan-cli devices
./.build/DerivedData/Build/Products/Release/chanchan-cli call mockup3d_render '{"outputPath":"/tmp/hero.jpg","deviceId":"macbook-pro-16","finishId":"silver-aluminum","lightingPreset":"architecturalLoft","environmentRotation":45,"format":"jpeg"}'
./.build/DerivedData/Build/Products/Release/chanchan-cli call mockup3d_render_video '{"outputPath":"/tmp/hero.mp4","deviceId":"iphone-16-pro","animationPreset":"heroReveal","easing":"easeOutExpo","duration":3.0,"fps":30,"codec":"h264MP4"}'
```

See [ROADMAP.md](ROADMAP.md) for the complete development history.

## License

Licensed under the [GNU General Public License v3.0 (GPL-3.0)](LICENSE).
