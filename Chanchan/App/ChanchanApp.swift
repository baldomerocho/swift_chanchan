import AppKit
import SwiftUI
import UniformTypeIdentifiers

@main
struct ChanchanApp: App {
    @Environment(\.openWindow) private var openWindow
    @State private var showSplash = true
    @State private var workspaceMode: AppWorkspaceMode = .mockup3D
    @State private var currentDocumentURL: URL?
    @State private var sceneState = MockupSceneState()
    @State private var storeProject = StoreProjectState()
    @State private var templateLibrary = TemplateLibrary()
    @State private var captureCollector = CaptureCollectorState()
    @State private var recentProjectPaths: [String] = UserDefaults.standard.stringArray(forKey: "chanchan.recentProjects") ?? []

    var body: some Scene {
        WindowGroup("Chanchan — Mockup & Store Studio") {
            ContentView(
                workspaceMode: $workspaceMode,
                currentDocumentURL: $currentDocumentURL,
                sceneState: sceneState,
                storeProject: storeProject,
                templateLibrary: templateLibrary,
                captureCollector: captureCollector,
                onSaveProject: saveProject,
                onSaveProjectAs: saveProjectAs,
                onOpenProject: openProjectPanel
            )
            .frame(minWidth: 1180, minHeight: 740)
            .overlay {
                if showSplash {
                    SplashScreenView {
                        withAnimation(.easeOut(duration: 0.42)) {
                            showSplash = false
                        }
                    }
                    .transition(.opacity)
                    .zIndex(100)
                }
            }
            .onOpenURL { url in
                if url.pathExtension.lowercased() == "chan" {
                    openProject(at: url)
                }
            }
        }
        .defaultSize(width: 1420, height: 890)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("Acerca de Chanchan") {
                    openWindow(id: "about-chanchan")
                }
            }

            CommandGroup(replacing: .newItem) {
                Button("Abrir proyecto (.chan)…") {
                    openProjectPanel()
                }
                .keyboardShortcut("o", modifiers: [.command])

                Menu("Abrir reciente") {
                    if recentProjectPaths.isEmpty {
                        Text("No hay proyectos recientes")
                    } else {
                        ForEach(recentProjectPaths, id: \.self) { path in
                            Button(URL(fileURLWithPath: path).lastPathComponent) {
                                openProject(at: URL(fileURLWithPath: path))
                            }
                        }
                        Divider()
                        Button("Limpiar recientes") {
                            recentProjectPaths = []
                            UserDefaults.standard.removeObject(forKey: "chanchan.recentProjects")
                        }
                    }
                }

                Button("Guardar proyecto (.chan)") {
                    saveProject()
                }
                .keyboardShortcut("s", modifiers: [.command])

                Button("Guardar proyecto como…") {
                    saveProjectAs()
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])

                Divider()

                Button("Capturar pantalla de Simulator / ADB") {
                    Task {
                        if workspaceMode == .collector {
                            await captureCollector.captureFromSelectedDevice()
                        } else if let dev = captureCollector.selectedDevice {
                            if let img = try? await DeviceCaptureBridge.captureScreenshot(from: dev) {
                                let name = "\(dev.name) (En vivo)"
                                if workspaceMode == .mockup3D {
                                    sceneState.setScreenImage(img, name: name)
                                } else {
                                    storeProject.setScreenImage(img, name: name)
                                }
                            }
                        } else {
                            workspaceMode = .collector
                            await captureCollector.refreshConnectedDevices()
                        }
                    }
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])

                Button("Importar captura de pantalla…") {
                    sceneState.requestOpenScreenPicker = true
                }
                .keyboardShortcut("i", modifiers: [.command])

                Button("Importar modelo .usdz…") {
                    sceneState.requestOpenUSDZPicker = true
                }
                .keyboardShortcut("i", modifiers: [.command, .shift])

                Divider()

                Button(workspaceMode == .mockup3D ? "Exportar PNG…" : "Exportar capturas en lote…") {
                    switch workspaceMode {
                    case .mockup3D:
                        sceneState.showExportSheet = true
                    case .storeScreenshots, .templates, .collector:
                        storeProject.showBatchExportSheet = true
                    }
                }
                .keyboardShortcut("e", modifiers: [.command])

                Button("Exportar Video 3D…") {
                    workspaceMode = .mockup3D
                    sceneState.isPlayingAnimation = false
                    sceneState.showVideoExportSheet = true
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
            }

            CommandGroup(replacing: .undoRedo) {
                Button("Deshacer") {
                    sceneState.undo()
                }
                .keyboardShortcut("z", modifiers: [.command])
                .disabled(!sceneState.canUndo)

                Button("Rehacer") {
                    sceneState.redo()
                }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!sceneState.canRedo)
            }

            CommandGroup(replacing: .pasteboard) {
                Button("Pegar captura desde portapapeles") {
                    let pb = NSPasteboard.general
                    if let nsImage = NSImage(pasteboard: pb),
                       let cgImage = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                        applyPastedImage(cgImage, name: "Portapapeles")
                    } else if let urls = pb.readObjects(
                        forClasses: [NSURL.self],
                        options: [.urlReadingFileURLsOnly: true]
                    ) as? [URL], let first = urls.first,
                              let cgImage = try? ScreenTextureProvider.loadCGImage(from: first) {
                        applyPastedImage(cgImage, name: first.lastPathComponent)
                    }
                }
                .keyboardShortcut("v", modifiers: [.command])
            }

            CommandMenu("Espacio de trabajo") {
                Button("Mockup 3D") {
                    workspaceMode = .mockup3D
                }
                .keyboardShortcut("1", modifiers: [.command])

                Button("Recolección de Capturas") {
                    workspaceMode = .collector
                }
                .keyboardShortcut("2", modifiers: [.command])

                Button("Capturas de Tienda") {
                    workspaceMode = .storeScreenshots
                }
                .keyboardShortcut("3", modifiers: [.command])

                Button("Plantillas") {
                    workspaceMode = .templates
                }
                .keyboardShortcut("4", modifiers: [.command])

                Divider()

                Button("Añadir nuevo slide") {
                    workspaceMode = .storeScreenshots
                    storeProject.addSlide()
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            }

            CommandMenu("Cámara") {
                ForEach(CameraPreset.allCases) { preset in
                    Button(preset.title) {
                        sceneState.apply(preset: preset)
                    }
                }
                Divider()
                Button("Restablecer cámara") {
                    sceneState.isPlayingAnimation = false
                    sceneState.resetCamera()
                }
                .keyboardShortcut("0", modifiers: [.command])

                Divider()
                Button(sceneState.isPlayingAnimation ? "Pausar animación 3D" : "Reproducir animación 3D") {
                    workspaceMode = .mockup3D
                    sceneState.showAnimationTimeline = true
                    sceneState.isPlayingAnimation.toggle()
                }
                Button(sceneState.showAnimationTimeline ? "Ocultar línea de tiempo" : "Mostrar línea de tiempo") {
                    workspaceMode = .mockup3D
                    sceneState.showAnimationTimeline.toggle()
                }
            }
        }

        Window("Acerca de Chanchan", id: "about-chanchan") {
            AboutChanchanView()
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
    }

    // MARK: - .chan Project Persistence

    @MainActor
    private func saveProject() {
        if let url = currentDocumentURL {
            do {
                try ChanProjectIO.save(
                    workspaceMode: workspaceMode,
                    sceneState: sceneState,
                    storeProject: storeProject,
                    collector: captureCollector,
                    to: url
                )
                let msg = "Guardado: \(url.lastPathComponent)"
                sceneState.statusMessage = msg
                storeProject.statusMessage = msg
            } catch {
                let msg = "Error al guardar: \(error.localizedDescription)"
                sceneState.statusMessage = msg
                storeProject.statusMessage = msg
            }
        } else {
            saveProjectAs()
        }
    }

    @MainActor
    private func saveProjectAs() {
        let panel = NSSavePanel()
        panel.title = "Guardar proyecto de Chanchan (.chan)"
        panel.allowedContentTypes = [.chanProject]
        let defaultName = storeProject.exportPrefix.isEmpty ? "MiProyecto" : storeProject.exportPrefix
        panel.nameFieldStringValue = "\(defaultName).chan"

        if panel.runModal() == .OK, var url = panel.url {
            if url.pathExtension.lowercased() != "chan" {
                url.appendPathExtension("chan")
            }
            do {
                try ChanProjectIO.save(
                    workspaceMode: workspaceMode,
                    sceneState: sceneState,
                    storeProject: storeProject,
                    collector: captureCollector,
                    to: url
                )
                currentDocumentURL = url
                recordRecentProject(url)
                let msg = "Proyecto guardado: \(url.lastPathComponent)"
                sceneState.statusMessage = msg
                storeProject.statusMessage = msg
            } catch {
                let msg = "Error al guardar: \(error.localizedDescription)"
                sceneState.statusMessage = msg
                storeProject.statusMessage = msg
            }
        }
    }

    @MainActor
    private func openProjectPanel() {
        let panel = NSOpenPanel()
        panel.title = "Abrir proyecto de Chanchan (.chan)"
        panel.allowedContentTypes = [.chanProject]
        panel.allowsMultipleSelection = false
        panel.canChooseFiles = true
        panel.canChooseDirectories = false

        if panel.runModal() == .OK, let url = panel.url {
            openProject(at: url)
        }
    }

    @MainActor
    private func openProject(at url: URL) {
        do {
            let restoredMode = try ChanProjectIO.load(
                from: url,
                into: sceneState,
                storeProject: storeProject,
                collector: captureCollector
            )
            currentDocumentURL = url
            workspaceMode = restoredMode
            recordRecentProject(url)
        } catch {
            let msg = "No se pudo abrir \(url.lastPathComponent): \(error.localizedDescription)"
            sceneState.statusMessage = msg
            storeProject.statusMessage = msg
        }
    }

    private func recordRecentProject(_ url: URL) {
        let path = url.path
        var updated = recentProjectPaths.filter { $0 != path }
        updated.insert(path, at: 0)
        if updated.count > 8 { updated = Array(updated.prefix(8)) }
        recentProjectPaths = updated
        UserDefaults.standard.set(updated, forKey: "chanchan.recentProjects")
    }

    private func applyPastedImage(_ image: CGImage, name: String) {
        switch workspaceMode {
        case .mockup3D:
            sceneState.setScreenImage(image, name: name)
        case .collector:
            captureCollector.appendCapturedImage(image, sourceName: name)
        case .storeScreenshots, .templates:
            storeProject.setScreenImage(image, name: name)
        }
    }
}
