import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Binding var workspaceMode: AppWorkspaceMode
    @Binding var currentDocumentURL: URL?
    @Bindable var sceneState: MockupSceneState
    @Bindable var storeProject: StoreProjectState
    @Bindable var templateLibrary: TemplateLibrary
    @Bindable var captureCollector: CaptureCollectorState
    let onSaveProject: () -> Void
    let onSaveProjectAs: () -> Void
    let onOpenProject: () -> Void

    @State private var showInspector = true

    var body: some View {
        HStack(spacing: 0) {
            switch workspaceMode {
            case .mockup3D:
                ViewportView(state: sceneState)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if showInspector {
                    Divider()
                    InspectorView(
                        state: sceneState,
                        onImportScreen: openScreenFilePicker,
                        onImportUSDZ: openUSDZFilePicker
                    )
                }

            case .collector:
                CaptureCollectorView(
                    collector: captureCollector,
                    storeProject: storeProject,
                    templateLibrary: templateLibrary,
                    onSlidesGenerated: {
                        workspaceMode = .storeScreenshots
                    }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            case .storeScreenshots:
                StoreComposerView(
                    project: storeProject,
                    onImportScreenForSelectedSlide: openScreenFilePicker
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if showInspector {
                    Divider()
                    StoreInspectorView(
                        project: storeProject,
                        onImportScreen: openScreenFilePicker
                    )
                }

            case .templates:
                TemplatesGalleryView(
                    project: storeProject,
                    library: templateLibrary,
                    onTemplateApplied: {
                        workspaceMode = .storeScreenshots
                    }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle(currentDocumentURL?.deletingPathExtension().lastPathComponent ?? "Chanchan")
        .navigationSubtitle(currentDocumentURL != nil ? ".chan" : "Sin guardar")
        .tint(StudioPalette.jade)
        .preferredColorScheme(.dark)
        .background(StudioPalette.canvasWell)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                HStack(spacing: 6) {
                    Button(action: onOpenProject) {
                        Label("Abrir .chan", systemImage: "folder")
                    }
                    .help("Abrir proyecto .chan (⌘O)")

                    Button(action: onSaveProject) {
                        Label("Guardar", systemImage: "square.and.arrow.down")
                    }
                    .help("Guardar proyecto .chan (⌘S)")
                }
            }

            ToolbarItem(placement: .principal) {
                Picker("Modo", selection: $workspaceMode) {
                    ForEach(AppWorkspaceMode.allCases) { mode in
                        Label(mode.title, systemImage: mode.symbolName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 440)
            }

            ToolbarItemGroup(placement: .primaryAction) {
                if workspaceMode == .mockup3D || workspaceMode == .storeScreenshots {
                    // Quick 1-click capture directly from booted iOS Simulator / Android ADB into 3D or active slide
                    Menu {
                        if captureCollector.connectedDevices.isEmpty {
                            Text("No hay simuladores iOS ni dispositivos ADB activos")
                        } else {
                            ForEach(captureCollector.connectedDevices) { dev in
                                Button {
                                    Task { await captureDirectIntoCurrentMode(from: dev) }
                                } label: {
                                    Label("\(dev.name) (\(dev.platform.rawValue))", systemImage: dev.platform.symbolName)
                                }
                            }
                        }
                        Divider()
                        Button {
                            Task { await captureCollector.refreshConnectedDevices() }
                        } label: {
                            Label("Buscar dispositivos", systemImage: "arrow.clockwise")
                        }
                        Button {
                            workspaceMode = .collector
                        } label: {
                            Label("Abrir Modo Recolección…", systemImage: "camera.viewfinder")
                        }
                    } label: {
                        Label("Capturar", systemImage: "camera.viewfinder")
                    }
                    .help("Capturar pantalla directo desde iOS Simulator o Android ADB")

                    Button {
                        openScreenFilePicker()
                    } label: {
                        Label("Importar captura", systemImage: "photo.badge.plus")
                    }
                    .help("Elegir captura de pantalla (⌘I)")
                }

                if workspaceMode == .mockup3D {
                    Button {
                        sceneState.isPlayingAnimation = false
                        sceneState.showVideoExportSheet = true
                    } label: {
                        Label("Exportar Video", systemImage: "film")
                    }
                    .help("Exportar animación 3D en MP4 o MOV transparente (⌘⇧E)")

                    Button {
                        sceneState.showExportSheet = true
                    } label: {
                        Label("Exportar PNG", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.borderedProminent)
                    .help("Exportar mockup en PNG transparente o con fondo (⌘E)")
                } else if workspaceMode == .storeScreenshots || workspaceMode == .templates {
                    Button {
                        storeProject.showBatchExportSheet = true
                    } label: {
                        Label("Exportar Lote", systemImage: "square.and.arrow.up.on.square")
                    }
                    .buttonStyle(.borderedProminent)
                    .help("Exportar todos los slides para App Store y Google Play (⌘E)")
                }

                if workspaceMode == .mockup3D || workspaceMode == .storeScreenshots {
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            showInspector.toggle()
                        }
                    } label: {
                        Label("Inspector", systemImage: "sidebar.right")
                    }
                    .help("Mostrar u ocultar panel inspector")
                }
            }
        }
        .task {
            await captureCollector.refreshConnectedDevices()
        }
        .sheet(isPresented: $sceneState.showExportSheet) {
            ExportSheetView(state: sceneState)
        }
        .sheet(isPresented: $sceneState.showVideoExportSheet) {
            VideoExportSheetView(state: sceneState)
        }
        .sheet(isPresented: $storeProject.showBatchExportSheet) {
            StoreBatchExportSheet(project: storeProject)
        }
        .onChange(of: sceneState.requestOpenScreenPicker) { _, shouldOpen in
            if shouldOpen {
                sceneState.requestOpenScreenPicker = false
                openScreenFilePicker()
            }
        }
        .onChange(of: sceneState.requestOpenSecondaryScreenPicker) { _, shouldOpen in
            if shouldOpen {
                sceneState.requestOpenSecondaryScreenPicker = false
                openSecondaryScreenFilePicker()
            }
        }
        .onChange(of: sceneState.requestOpenBackgroundImagePicker) { _, shouldOpen in
            if shouldOpen {
                sceneState.requestOpenBackgroundImagePicker = false
                openBackgroundImagePicker()
            }
        }
        .onChange(of: sceneState.requestOpenUSDZPicker) { _, shouldOpen in
            if shouldOpen {
                sceneState.requestOpenUSDZPicker = false
                openUSDZFilePicker()
            }
        }
    }

    private func captureDirectIntoCurrentMode(from device: ConnectedMobileDevice) async {
        do {
            let image = try await DeviceCaptureBridge.captureScreenshot(from: device)
            let name = "\(device.name) (En vivo)"
            switch workspaceMode {
            case .mockup3D:
                sceneState.setScreenImage(image, name: name)
            case .storeScreenshots:
                storeProject.setScreenImage(image, name: name)
            case .collector:
                captureCollector.appendCapturedImage(
                    image,
                    sourceName: name,
                    platform: device.platform,
                    suggestedDevice: device.suggestedSpec
                )
            case .templates:
                break
            }
        } catch {
            sceneState.statusMessage = error.localizedDescription
            storeProject.statusMessage = error.localizedDescription
        }
    }

    private func openScreenFilePicker() {
        let panel = NSOpenPanel()
        panel.title = workspaceMode == .mockup3D
            ? "Seleccionar captura de pantalla o video"
            : "Seleccionar captura de pantalla"
        panel.allowedContentTypes = workspaceMode == .mockup3D
            ? [.png, .jpeg, .heic, .webP, .tiff, .mpeg4Movie, .quickTimeMovie]
            : [.png, .jpeg, .heic, .webP, .tiff]
        panel.allowsMultipleSelection = (workspaceMode == .collector)
        panel.canChooseDirectories = false

        if panel.runModal() == .OK {
            if workspaceMode == .collector {
                for url in panel.urls {
                    if let img = try? ScreenTextureProvider.loadCGImage(from: url) {
                        captureCollector.appendCapturedImage(img, sourceName: url.lastPathComponent)
                    }
                }
                return
            }
            guard let url = panel.url else { return }
            let ext = url.pathExtension.lowercased()
            if workspaceMode == .mockup3D && (ext == "mp4" || ext == "mov" || ext == "m4v") {
                Task {
                    let thumb = try? await ScreenTextureProvider.extractVideoFrame(from: url, atSeconds: 0.0)
                    sceneState.setScreenVideo(url, thumbnail: thumb)
                }
                return
            }
            do {
                let image = try ScreenTextureProvider.loadCGImage(from: url)
                switch workspaceMode {
                case .mockup3D:
                    sceneState.setScreenImage(image, name: url.lastPathComponent)
                case .storeScreenshots, .templates, .collector:
                    storeProject.setScreenImage(image, name: url.lastPathComponent)
                }
            } catch {
                sceneState.statusMessage = error.localizedDescription
                storeProject.statusMessage = error.localizedDescription
            }
        }
    }

    private func openSecondaryScreenFilePicker() {
        let panel = NSOpenPanel()
        panel.title = "Seleccionar captura para dispositivo secundario"
        panel.allowedContentTypes = [.png, .jpeg, .heic, .webP, .tiff]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        if panel.runModal() == .OK, let url = panel.url {
            if let image = try? ScreenTextureProvider.loadCGImage(from: url) {
                sceneState.setSecondaryScreenImage(image, name: url.lastPathComponent)
            }
        }
    }

    private func openBackgroundImagePicker() {
        let panel = NSOpenPanel()
        panel.title = "Seleccionar imagen de fondo"
        panel.allowedContentTypes = [.png, .jpeg, .heic, .webP, .tiff]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        if panel.runModal() == .OK, let url = panel.url {
            if let image = try? ScreenTextureProvider.loadCGImage(from: url) {
                sceneState.setBackgroundImage(image, name: url.lastPathComponent)
            }
        }
    }

    private func openUSDZFilePicker() {
        let panel = NSOpenPanel()
        panel.title = "Seleccionar modelo 3D (.usdz)"
        panel.allowedContentTypes = [UTType(filenameExtension: "usdz") ?? .data]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        if panel.runModal() == .OK, let url = panel.url {
            workspaceMode = .mockup3D
            sceneState.setCustomUSDZ(url)
        }
    }
}
