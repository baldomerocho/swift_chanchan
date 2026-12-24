@preconcurrency import AVFoundation
import AppKit
import CoreGraphics
import CoreImage
import CoreMediaIO
import Foundation
import ImageIO

enum ConnectedDeviceSource: String, Hashable, Sendable {
    case iosPhysicalUSB
    case iosSimulator
    case androidADB
}

struct ConnectedMobileDevice: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let platform: DevicePlatform
    let source: ConnectedDeviceSource
    let subtitle: String

    var suggestedSpec: DeviceSpec {
        let lower = name.lowercased()
        switch platform {
        case .ios:
            return lower.contains("ipad") ? .ipadPro13 : .iphone16Pro
        case .ipad:
            return .ipadPro13
        case .macos:
            return .macbookPro16
        case .android:
            if lower.contains("ultra") || lower.contains("s24") || lower.contains("s25") || lower.contains("sm-s9") {
                return .galaxyS25Ultra
            }
            return .pixel9Pro
        }
    }
}

enum DeviceCaptureError: LocalizedError {
    case toolNotFound(String)
    case commandFailed(String)
    case invalidImageData
    case cameraPermissionDenied
    case usbDeviceNotFound
    case captureTimedOut

    var errorDescription: String? {
        switch self {
        case .toolNotFound(let tool):
            return "No se encontró \(tool) instalado en este Mac."
        case .commandFailed(let detail):
            return "Error al capturar pantalla: \(detail)"
        case .invalidImageData:
            return "La captura recibida del dispositivo no es una imagen válida."
        case .cameraPermissionDenied:
            return "Permiso denegado para captura de pantalla USB. Actívalo en Ajustes del Sistema → Privacidad y Seguridad → Cámara."
        case .usbDeviceNotFound:
            return "El iPhone USB ya no está conectado o bloqueado."
        case .captureTimedOut:
            return "Tiempo agotado esperando la pantalla del iPhone (asegúrate de tenerlo desbloqueado y conectado por USB)."
        }
    }
}

/// Plays native macOS shutter sound with zero external dependencies.
@MainActor
enum ShutterSoundPlayer {
    private static let cachedSound: NSSound? = {
        let paths = [
            "/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/system/Shutter.aif",
            "/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/system/Screen Capture.aif"
        ]
        for path in paths where FileManager.default.fileExists(atPath: path) {
            if let s = NSSound(contentsOfFile: path, byReference: true) {
                return s
            }
        }
        return NSSound(named: NSSound.Name("Pop"))
    }()

    static func play() {
        guard let sound = cachedSound else { return }
        sound.stop()
        sound.play()
    }
}

/// Streams a live screen preview from physical USB iPhones (AVCaptureSession ~24 fps),
/// iOS Simulators, or Android ADB devices so users see exactly what is on screen BEFORE capturing.
@Observable
@MainActor
final class LiveDevicePreviewController {
    var latestFrame: CGImage?
    var isStreaming: Bool = false
    var activeDeviceID: String?
    var previewError: String?

    private var usbSession: AVCaptureSession?
    private var usbDelegate: ContinuousFrameGrabber?
    private var pollTask: Task<Void, Never>?

    func start(device: ConnectedMobileDevice) async {
        stop()
        activeDeviceID = device.id
        previewError = nil

        switch device.source {
        case .iosPhysicalUSB:
            await startUSBStream(device: device)
        case .iosSimulator, .androidADB:
            startPollingStream(device: device)
        }
    }

    func stop() {
        pollTask?.cancel()
        pollTask = nil

        if let session = usbSession {
            DispatchQueue.global(qos: .userInitiated).async {
                session.stopRunning()
            }
        }
        usbSession = nil
        usbDelegate = nil
        isStreaming = false
        activeDeviceID = nil
    }

    private func startUSBStream(device: ConnectedMobileDevice) async {
        await DeviceCaptureBridge.enableCMIOScreenCaptureIfNeeded()

        let status = AVCaptureDevice.authorizationStatus(for: .video)
        if status == .notDetermined {
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            guard granted else {
                previewError = DeviceCaptureError.cameraPermissionDenied.localizedDescription
                return
            }
        } else if status == .denied || status == .restricted {
            previewError = DeviceCaptureError.cameraPermissionDenied.localizedDescription
            return
        }

        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.external],
            mediaType: .muxed,
            position: .unspecified
        )
        guard let captureDevice = discovery.devices.first(where: { $0.uniqueID == device.id }) else {
            previewError = DeviceCaptureError.usbDeviceNotFound.localizedDescription
            return
        }

        let session = AVCaptureSession()
        let grabber = ContinuousFrameGrabber { [weak self] frame in
            Task { @MainActor [weak self] in
                guard let self, self.activeDeviceID == device.id else { return }
                self.latestFrame = frame
            }
        }
        let queue = DispatchQueue(label: "com.chanchan.usb.ios.livepreview")

        do {
            session.beginConfiguration()
            let input = try AVCaptureDeviceInput(device: captureDevice)
            guard session.canAddInput(input) else {
                session.commitConfiguration()
                previewError = "No se pudo conectar la señal de pantalla USB."
                return
            }
            session.addInput(input)

            let output = AVCaptureVideoDataOutput()
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(grabber, queue: queue)
            guard session.canAddOutput(output) else {
                session.commitConfiguration()
                previewError = "No se pudo inicializar la vista previa USB."
                return
            }
            session.addOutput(output)
            session.commitConfiguration()
        } catch {
            previewError = error.localizedDescription
            return
        }

        usbSession = session
        usbDelegate = grabber
        isStreaming = true

        DispatchQueue.global(qos: .userInitiated).async {
            session.startRunning()
        }
    }

    private func startPollingStream(device: ConnectedMobileDevice) {
        isStreaming = true
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let frame = try await DeviceCaptureBridge.captureScreenshot(from: device)
                    guard !Task.isCancelled else { break }
                    await MainActor.run {
                        guard let self, self.activeDeviceID == device.id else { return }
                        self.latestFrame = frame
                        self.previewError = nil
                    }
                } catch {
                    guard !Task.isCancelled else { break }
                    await MainActor.run {
                        self?.previewError = error.localizedDescription
                    }
                }
                try? await Task.sleep(for: .milliseconds(750))
            }
        }
    }

    private final class ContinuousFrameGrabber: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
        private let onFrame: @Sendable (CGImage) -> Void
        private let ciContext = CIContext(options: [.useSoftwareRenderer: false])
        private var lastEmitTime: CFTimeInterval = 0
        private let minInterval: CFTimeInterval = 1.0 / 24.0

        init(onFrame: @escaping @Sendable (CGImage) -> Void) {
            self.onFrame = onFrame
        }

        func captureOutput(
            _ output: AVCaptureOutput,
            didOutput sampleBuffer: CMSampleBuffer,
            from connection: AVCaptureConnection
        ) {
            let now = CACurrentMediaTime()
            guard now - lastEmitTime >= minInterval else { return }
            guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
            let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
            guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return }
            lastEmitTime = now
            onFrame(cgImage)
        }
    }
}

/// Discovers and captures screenshots from:
/// 1) Physical USB iPhones (native macOS CoreMediaIO + AVFoundation screen capture, same as QuickTime Player)
/// 2) Booted iOS Simulators (`xcrun simctl`)
/// 3) Connected Android physical phones & emulators (`adb`)
enum DeviceCaptureBridge {
    private static let cmioEnabledLock = NSLock()
    nonisolated(unsafe) private static var didEnableCMIO = false

    static func discoverConnectedDevices() async -> [ConnectedMobileDevice] {
        async let usbIOS = discoverPhysicalUSBIOSDevices()
        async let simIOS = discoverBootedIOSSimulators()
        async let android = discoverAndroidADBDevices()
        return await usbIOS + simIOS + android
    }

    static func captureScreenshot(from device: ConnectedMobileDevice) async throws -> CGImage {
        switch device.source {
        case .iosPhysicalUSB:
            return try await capturePhysicalUSBIOS(uniqueID: device.id)
        case .iosSimulator:
            return try await captureIOSSimulator(udid: device.id)
        case .androidADB:
            return try await captureAndroidADB(serial: device.id)
        }
    }

    // MARK: - Physical USB iPhone / iPad (CoreMediaIO + AVFoundation)

    static func enableCMIOScreenCaptureIfNeeded() async {
        let shouldWait: Bool = cmioEnabledLock.withLock {
            if didEnableCMIO { return false }
            var prop = CMIOObjectPropertyAddress(
                mSelector: CMIOObjectPropertySelector(kCMIOHardwarePropertyAllowScreenCaptureDevices),
                mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
                mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain)
            )
            var allow: UInt32 = 1
            CMIOObjectSetPropertyData(
                CMIOObjectID(kCMIOObjectSystemObject),
                &prop,
                0,
                nil,
                UInt32(MemoryLayout<UInt32>.size),
                &allow
            )
            didEnableCMIO = true
            return true
        }
        if shouldWait {
            try? await Task.sleep(for: .milliseconds(350))
        }
    }

    private static func discoverPhysicalUSBIOSDevices() async -> [ConnectedMobileDevice] {
        await enableCMIOScreenCaptureIfNeeded()
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.external],
            mediaType: .muxed,
            position: .unspecified
        )
        return discovery.devices
            .filter { $0.modelID == "iOS Device" && $0.isConnected && !$0.isSuspended }
            .map { dev in
                let plat: DevicePlatform = dev.localizedName.localizedCaseInsensitiveContains("ipad") ? .ipad : .ios
                return ConnectedMobileDevice(
                    id: dev.uniqueID,
                    name: dev.localizedName,
                    platform: plat,
                    source: .iosPhysicalUSB,
                    subtitle: "iPhone / iPad · USB"
                )
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func capturePhysicalUSBIOS(uniqueID: String) async throws -> CGImage {
        await enableCMIOScreenCaptureIfNeeded()

        let status = AVCaptureDevice.authorizationStatus(for: .video)
        if status == .notDetermined {
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            guard granted else { throw DeviceCaptureError.cameraPermissionDenied }
        } else if status == .denied || status == .restricted {
            throw DeviceCaptureError.cameraPermissionDenied
        }

        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.external],
            mediaType: .muxed,
            position: .unspecified
        )
        guard let device = discovery.devices.first(where: { $0.uniqueID == uniqueID }) else {
            throw DeviceCaptureError.usbDeviceNotFound
        }

        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let session = AVCaptureSession()
                let grabber = SingleFrameGrabber()
                let queue = DispatchQueue(label: "com.chanchan.usb.ios.capture")

                do {
                    session.beginConfiguration()
                    let input = try AVCaptureDeviceInput(device: device)
                    guard session.canAddInput(input) else {
                        session.commitConfiguration()
                        continuation.resume(throwing: DeviceCaptureError.commandFailed("No se pudo abrir la señal USB del iPhone."))
                        return
                    }
                    session.addInput(input)

                    let output = AVCaptureVideoDataOutput()
                    output.alwaysDiscardsLateVideoFrames = true
                    output.setSampleBufferDelegate(grabber, queue: queue)
                    guard session.canAddOutput(output) else {
                        session.commitConfiguration()
                        continuation.resume(throwing: DeviceCaptureError.commandFailed("No se pudo configurar la salida de video USB."))
                        return
                    }
                    session.addOutput(output)
                    session.commitConfiguration()
                } catch {
                    continuation.resume(throwing: DeviceCaptureError.commandFailed(error.localizedDescription))
                    return
                }

                let semaphore = DispatchSemaphore(value: 0)
                var capturedImage: CGImage?

                grabber.onFrame = { cgImage in
                    capturedImage = cgImage
                    semaphore.signal()
                }

                session.startRunning()
                let waitResult = semaphore.wait(timeout: .now() + 5.0)
                session.stopRunning()

                if waitResult == .success, let image = capturedImage {
                    continuation.resume(returning: image)
                } else {
                    continuation.resume(throwing: DeviceCaptureError.captureTimedOut)
                }
            }
        }
    }

    private final class SingleFrameGrabber: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
        var onFrame: ((CGImage) -> Void)?
        private let ciContext = CIContext(options: [.useSoftwareRenderer: false])
        private var finished = false

        func captureOutput(
            _ output: AVCaptureOutput,
            didOutput sampleBuffer: CMSampleBuffer,
            from connection: AVCaptureConnection
        ) {
            guard !finished, let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
            let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
            guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return }
            finished = true
            onFrame?(cgImage)
        }
    }

    // MARK: - iOS Simulator (`xcrun simctl`)

    private struct SimctlDevicesResponse: Decodable {
        let devices: [String: [SimctlDevice]]
    }

    private struct SimctlDevice: Decodable {
        let udid: String
        let name: String
        let state: String
        let isAvailable: Bool?
    }

    private static func discoverBootedIOSSimulators() async -> [ConnectedMobileDevice] {
        guard let output = try? await runProcess(
            executable: "/usr/bin/xcrun",
            arguments: ["simctl", "list", "devices", "booted", "-j"]
        ), let decoded = try? JSONDecoder().decode(SimctlDevicesResponse.self, from: output) else {
            return []
        }

        var results: [ConnectedMobileDevice] = []
        for (runtimeKey, devices) in decoded.devices {
            let cleanRuntime = runtimeKey
                .replacingOccurrences(of: "com.apple.CoreSimulator.SimRuntime.", with: "")
                .replacingOccurrences(of: "-", with: " ")
            for sim in devices where sim.state.lowercased() == "booted" && (sim.isAvailable ?? true) {
                let plat: DevicePlatform = sim.name.localizedCaseInsensitiveContains("ipad") ? .ipad : .ios
                results.append(ConnectedMobileDevice(
                    id: sim.udid,
                    name: sim.name,
                    platform: plat,
                    source: .iosSimulator,
                    subtitle: "\(cleanRuntime) · Simulador"
                ))
            }
        }
        return results.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func captureIOSSimulator(udid: String) async throws -> CGImage {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("chanchan_sim_\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        _ = try await runProcess(
            executable: "/usr/bin/xcrun",
            arguments: ["simctl", "io", udid, "screenshot", "--type=png", tempURL.path]
        )

        let data = try Data(contentsOf: tempURL)
        return try decodePNG(data)
    }

    // MARK: - Android (`adb`)

    private static func locateADB() -> String? {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        var candidates: [String] = []

        if let envHome = ProcessInfo.processInfo.environment["ANDROID_HOME"] {
            candidates.append("\(envHome)/platform-tools/adb")
        }
        if let envRoot = ProcessInfo.processInfo.environment["ANDROID_SDK_ROOT"] {
            candidates.append("\(envRoot)/platform-tools/adb")
        }
        candidates.append(contentsOf: [
            "\(home)/Library/Android/sdk/platform-tools/adb",
            "/opt/homebrew/bin/adb",
            "/usr/local/bin/adb",
            "/usr/bin/adb"
        ])

        for path in candidates where fm.isExecutableFile(atPath: path) {
            return path
        }
        return nil
    }

    private static func discoverAndroidADBDevices() async -> [ConnectedMobileDevice] {
        guard let adbPath = locateADB(),
              let data = try? await runProcess(executable: adbPath, arguments: ["devices", "-l"]),
              let text = String(data: data, encoding: .utf8)
        else {
            return []
        }

        var results: [ConnectedMobileDevice] = []
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("List of devices"), !line.hasPrefix("*") else { continue }
            let parts = line.split(whereSeparator: \.isWhitespace).map(String.init)
            guard parts.count >= 2, parts[1] == "device" else { continue }

            let serial = parts[0]
            let modelToken = parts.first(where: { $0.hasPrefix("model:") })?
                .replacingOccurrences(of: "model:", with: "")
                .replacingOccurrences(of: "_", with: " ")
            let isEmulator = serial.hasPrefix("emulator-")
            let displayName = modelToken ?? (isEmulator ? "Emulador Android" : "Dispositivo Android")
            let subtitle = isEmulator ? "\(serial) · Emulador ADB" : "\(serial) · ADB"

            results.append(ConnectedMobileDevice(
                id: serial,
                name: displayName,
                platform: .android,
                source: .androidADB,
                subtitle: subtitle
            ))
        }
        return results
    }

    private static func captureAndroidADB(serial: String) async throws -> CGImage {
        guard let adbPath = locateADB() else {
            throw DeviceCaptureError.toolNotFound("adb (Android Platform Tools)")
        }
        let data = try await runProcess(
            executable: adbPath,
            arguments: ["-s", serial, "exec-out", "screencap", "-p"]
        )
        return try decodePNG(data)
    }

    // MARK: - Process Runner & Image Decoding

    private static func decodePNG(_ data: Data) throws -> CGImage {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else {
            throw DeviceCaptureError.invalidImageData
        }
        return cgImage
    }

    private static func runProcess(executable: String, arguments: [String]) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: executable)
                process.arguments = arguments

                let outPipe = Pipe()
                let errPipe = Pipe()
                process.standardOutput = outPipe
                process.standardError = errPipe

                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: DeviceCaptureError.commandFailed(error.localizedDescription))
                    return
                }

                let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()

                if process.terminationStatus == 0 {
                    continuation.resume(returning: outData)
                } else {
                    let errMsg = String(data: errData, encoding: .utf8)?
                        .trimmingCharacters(in: .whitespacesAndNewlines) ?? "Código \(process.terminationStatus)"
                    continuation.resume(throwing: DeviceCaptureError.commandFailed(errMsg))
                }
            }
        }
    }
}
