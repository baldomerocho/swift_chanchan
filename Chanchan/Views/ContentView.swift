import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Binding var workspaceMode: AppWorkspaceMode
    @Binding var currentDocumentURL: URL?
    @Bindable var sceneState: MockupSceneState
    @Bindable var storeProject: StoreProjectState
    @Bindable var templateLibrary: TemplateLibrary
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
                .frame(width: 340)
            }

            ToolbarItemGroup(placement: .primaryAction) {
                if workspaceMode != .templates {
                    Button {
                        openScreenFilePicker()
                    } label: {
                        Label("Importar captura", systemImage: "photo.badge.plus")
                    }
                    .help("Elegir captura de pantalla (⌘I)")
                }

                if workspaceMode == .mockup3D {
                    Button {
                        sceneState.showExportSheet = true
                    } label: {
                        Label("Exportar PNG", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.borderedProminent)
                    .help("Exportar mockup en PNG transparente o con fondo (⌘E)")
                } else {
                    Button {
                        storeProject.showBatchExportSheet = true
                    } label: {
                        Label("Exportar Lote", systemImage: "square.and.arrow.up.on.square")
                    }
                    .buttonStyle(.borderedProminent)
                    .help("Exportar todos los slides para App Store y Google Play (⌘E)")
                }

                if workspaceMode != .templates {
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
        .sheet(isPresented: $sceneState.showExportSheet) {
            ExportSheetView(state: sceneState)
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
        .onChange(of: sceneState.requestOpenUSDZPicker) { _, shouldOpen in
            if shouldOpen {
                sceneState.requestOpenUSDZPicker = false
                openUSDZFilePicker()
            }
        }
    }

    private func openScreenFilePicker() {
        let panel = NSOpenPanel()
        panel.title = "Seleccionar captura de pantalla"
        panel.allowedContentTypes = [.png, .jpeg, .heic, .webP, .tiff]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        if panel.runModal() == .OK, let url = panel.url {
            do {
                let image = try ScreenTextureProvider.loadCGImage(from: url)
                switch workspaceMode {
                case .mockup3D:
                    sceneState.setScreenImage(image, name: url.lastPathComponent)
                case .storeScreenshots, .templates:
                    storeProject.setScreenImage(image, name: url.lastPathComponent)
                }
            } catch {
                sceneState.statusMessage = error.localizedDescription
                storeProject.statusMessage = error.localizedDescription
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
