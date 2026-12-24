import CoreGraphics
import Foundation
import Observation

enum CollectorEntryMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case structuredCopy
    case simpleNote

    var id: String { rawValue }

    var title: String {
        switch self {
        case .structuredCopy: return "Título y descripción"
        case .simpleNote: return "Nota rápida"
        }
    }

    var symbolName: String {
        switch self {
        case .structuredCopy: return "text.alignleft"
        case .simpleNote: return "note.text"
        }
    }
}

struct CollectedCaptureItem: Identifiable {
    let id: UUID
    var image: CGImage
    var sourceName: String
    var platform: DevicePlatform
    var suggestedDevice: DeviceSpec
    var capturedAt: Date

    var entryMode: CollectorEntryMode
    var note: String
    var eyebrow: String
    var headline: String
    var subtitle: String

    init(
        id: UUID = UUID(),
        image: CGImage,
        sourceName: String,
        platform: DevicePlatform,
        suggestedDevice: DeviceSpec,
        capturedAt: Date = Date(),
        entryMode: CollectorEntryMode = .structuredCopy,
        note: String = "",
        eyebrow: String = "",
        headline: String = "",
        subtitle: String = ""
    ) {
        self.id = id
        self.image = image
        self.sourceName = sourceName
        self.platform = platform
        self.suggestedDevice = suggestedDevice
        self.capturedAt = capturedAt
        self.entryMode = entryMode
        self.note = note
        self.eyebrow = eyebrow
        self.headline = headline
        self.subtitle = subtitle
    }

    /// Resolves either the structured copy or the quick note into a clean store slide copy.
    func resolvedSlideCopy(index: Int) -> LocalizedSlideCopy {
        switch entryMode {
        case .structuredCopy:
            let h = headline.trimmingCharacters(in: .whitespacesAndNewlines)
            let s = subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
            let e = eyebrow.trimmingCharacters(in: .whitespacesAndNewlines)
            if !h.isEmpty || !s.isEmpty {
                return LocalizedSlideCopy(
                    eyebrow: e,
                    headline: h.isEmpty ? "Pantalla \(index + 1)" : h,
                    subtitle: s
                )
            }
            return parseNoteFallback(index: index)

        case .simpleNote:
            return parseNoteFallback(index: index)
        }
    }

    var summaryTitle: String {
        let trimmedHeadline = headline.trimmingCharacters(in: .whitespacesAndNewlines)
        if entryMode == .structuredCopy && !trimmedHeadline.isEmpty {
            return trimmedHeadline.replacingOccurrences(of: "\n", with: " ")
        }
        let firstNoteLine = note
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first(where: { !$0.isEmpty })
        return firstNoteLine ?? sourceName
    }

    private func parseNoteFallback(index: Int) -> LocalizedSlideCopy {
        let lines = note
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard let first = lines.first else {
            return LocalizedSlideCopy(eyebrow: "", headline: "Pantalla \(index + 1)", subtitle: "")
        }
        let rest = lines.dropFirst().joined(separator: " ")
        return LocalizedSlideCopy(eyebrow: "", headline: first, subtitle: rest)
    }
}

@Observable
@MainActor
final class CaptureCollectorState {
    var connectedDevices: [ConnectedMobileDevice] = []
    var selectedDeviceID: String?
    var isScanningDevices: Bool = false
    var isCapturing: Bool = false
    var isLivePreviewEnabled: Bool = true
    var isShutterSoundEnabled: Bool = true
    var lastCaptureTriggerCount: Int = 0
    let livePreview = LiveDevicePreviewController()

    var items: [CollectedCaptureItem] = []
    var selectedItemID: UUID?
    var defaultEntryMode: CollectorEntryMode = .structuredCopy

    /// Template chosen at the end of the collection workflow.
    var selectedTemplateID: String = StoreTemplate.editorialSwissLaunch.id
    var replaceExistingSlides: Bool = true

    var statusMessage: String?
    var errorMessage: String?

    var selectedDevice: ConnectedMobileDevice? {
        connectedDevices.first(where: { $0.id == selectedDeviceID }) ?? connectedDevices.first
    }

    var selectedIndex: Int? {
        guard let id = selectedItemID else { return nil }
        return items.firstIndex(where: { $0.id == id })
    }

    func refreshConnectedDevices() async {
        isScanningDevices = true
        defer { isScanningDevices = false }

        let found = await DeviceCaptureBridge.discoverConnectedDevices()
        connectedDevices = found
        if let current = selectedDeviceID, found.contains(where: { $0.id == current }) {
            // keep selection
        } else {
            selectedDeviceID = found.first?.id
        }
        if found.isEmpty {
            statusMessage = "Sin simuladores iOS o dispositivos ADB activos"
        } else {
            statusMessage = "\(found.count) dispositivo(s) detectado(s)"
        }
    }

    func captureFromSelectedDevice() async {
        guard let device = selectedDevice else {
            errorMessage = "Conecta un iPhone USB, un dispositivo Android (ADB) o inicia un Simulador de iOS primero."
            return
        }
        isCapturing = true
        errorMessage = nil
        defer { isCapturing = false }

        do {
            // If we already have a live USB/screen preview frame for this device, snap it instantaneously (0ms!)
            let cgImage: CGImage
            if livePreview.isStreaming,
               livePreview.activeDeviceID == device.id,
               let liveFrame = livePreview.latestFrame {
                cgImage = liveFrame
            } else {
                cgImage = try await DeviceCaptureBridge.captureScreenshot(from: device)
            }

            if isShutterSoundEnabled {
                ShutterSoundPlayer.play()
            }
            lastCaptureTriggerCount += 1

            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm:ss"
            let label = "\(device.name) · \(formatter.string(from: Date()))"
            appendCapturedImage(
                cgImage,
                sourceName: label,
                platform: device.platform,
                suggestedDevice: device.suggestedSpec
            )
            statusMessage = "Captura #\(items.count) tomada de \(device.name)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func appendCapturedImage(
        _ image: CGImage,
        sourceName: String,
        platform: DevicePlatform = .ios,
        suggestedDevice: DeviceSpec = .iphone16Pro
    ) {
        let item = CollectedCaptureItem(
            image: image,
            sourceName: sourceName,
            platform: platform,
            suggestedDevice: suggestedDevice,
            entryMode: defaultEntryMode
        )
        items.append(item)
        selectedItemID = item.id
        errorMessage = nil
    }

    func updateSelectedItem(_ mutate: (inout CollectedCaptureItem) -> Void) {
        guard let idx = selectedIndex else { return }
        mutate(&items[idx])
    }

    func selectNextItem() {
        guard let idx = selectedIndex, idx + 1 < items.count else { return }
        selectedItemID = items[idx + 1].id
    }

    func selectPreviousItem() {
        guard let idx = selectedIndex, idx > 0 else { return }
        selectedItemID = items[idx - 1].id
    }

    func moveItem(id: UUID, offset: Int) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        let dest = idx + offset
        guard dest >= 0, dest < items.count else { return }
        items.swapAt(idx, dest)
    }

    func moveItems(from source: IndexSet, to destination: Int) {
        items.move(fromOffsets: source, toOffset: destination)
    }

    func deleteItem(id: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items.remove(at: idx)
        if items.isEmpty {
            selectedItemID = nil
        } else {
            selectedItemID = items[min(idx, items.count - 1)].id
        }
    }

    func clearAll() {
        items.removeAll()
        selectedItemID = nil
        statusMessage = "Bandeja de recolección limpiada"
    }

    /// Step 3 of the Collector workflow: applies the chosen template at the end and generates
    /// ready-to-export slides (defaulting to crisp Marco 2D) inside `StoreProjectState`.
    func generateSlides(
        into project: StoreProjectState,
        using template: StoreTemplate
    ) {
        guard !items.isEmpty else { return }
        let blueprints = template.slideBlueprints.isEmpty
            ? StoreTemplate.editorialSwissLaunch.slideBlueprints
            : template.slideBlueprints
        let defaultLang = project.defaultLanguageCode

        let generatedSlides: [StoreSlide] = items.enumerated().map { idx, item in
            let bp = blueprints[idx % blueprints.count]
            let copy = item.resolvedSlideCopy(index: idx)
            let spec = item.suggestedDevice
            let finish = spec.finishes.first ?? .naturalTitanium

            var localizedMap: [String: LocalizedSlideCopy] = [:]
            for lang in project.languages {
                localizedMap[lang.code] = copy
            }
            if localizedMap[defaultLang] == nil {
                localizedMap[defaultLang] = copy
            }

            return StoreSlide(
                id: UUID(),
                eyebrow: copy.eyebrow,
                headline: copy.headline,
                subtitle: copy.subtitle,
                localizedCopy: localizedMap,
                layout: bp.layout,
                textAlignment: bp.textAlignment,
                fontFamily: bp.fontFamily,
                headlineScale: bp.headlineScale,
                useGradient: bp.useGradient,
                backgroundColor1: bp.backgroundColor1,
                backgroundColor2: bp.backgroundColor2,
                textColor: bp.textColor,
                accentColor: bp.accentColor,
                backdropMotif: bp.backdropMotif,
                frameStyle: .flat2D, // Always fast Marco 2D by default
                clayColor: bp.clayColor,
                deviceSpec: spec,
                finish: finish,
                cameraPose: bp.cameraPose,
                deviceScale: bp.deviceScale,
                deviceOffsetX: bp.deviceOffsetX,
                deviceOffsetY: bp.deviceOffsetY,
                showShadow: true,
                glassReflection: true,
                glassReflectionStrength: 0.60,
                lightingPreset: .studioSoft,
                lightIntensity: 1.0,
                screenContentMode: .fill,
                screenImage: item.image,
                screenImageName: item.sourceName,
                renderRevision: 1,
                visualRevision: 1
            )
        }

        if replaceExistingSlides {
            project.slides = generatedSlides
            project.selectedSlideID = generatedSlides[0].id
            project.cachedDeviceRenders.removeAll()
            project.cachedRenderRevisions.removeAll()
        } else {
            project.slides.append(contentsOf: generatedSlides)
            project.selectedSlideID = generatedSlides[0].id
        }

        // Auto-select matching store platform preset based on first captured device
        if let firstPlatform = items.first?.platform {
            if firstPlatform == .android && project.targetStore.platform != .android {
                project.targetStore = .googlePlayPhone
            } else if firstPlatform == .ipad && project.targetStore.platform != .ipad {
                project.targetStore = .appStoreIPad13
            } else if firstPlatform == .macos && project.targetStore.platform != .macos {
                project.targetStore = .macAppStore
            } else if firstPlatform == .ios && project.targetStore.platform != .ios {
                project.targetStore = .appStore69
            }
        }

        project.statusMessage = "\(generatedSlides.count) slides generados con «\(template.name)»"
    }
}
