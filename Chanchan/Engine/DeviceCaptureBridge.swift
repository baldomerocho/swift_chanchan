import CoreGraphics
import Foundation
import ImageIO

struct ConnectedMobileDevice: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let platform: DevicePlatform
    let subtitle: String

    var suggestedSpec: DeviceSpec {
        let lower = name.lowercased()
        switch platform {
        case .ios:
            return .iphone16Pro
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

    var errorDescription: String? {
        switch self {
        case .toolNotFound(let tool):
            return "No se encontró \(tool) instalado en este Mac."
        case .commandFailed(let detail):
            return "Error al capturar pantalla: \(detail)"
        case .invalidImageData:
            return "La captura recibida del dispositivo no es una imagen PNG válida."
        }
    }
}

/// Discovers running iOS Simulators (`xcrun simctl`) and connected Android devices/emulators (`adb`)
/// and captures crisp PNG screenshots directly into memory.
enum DeviceCaptureBridge {
    static func discoverConnectedDevices() async -> [ConnectedMobileDevice] {
        async let ios = discoverBootedIOSSimulators()
        async let android = discoverAndroidADBDevices()
        return await ios + android
    }

    static func captureScreenshot(from device: ConnectedMobileDevice) async throws -> CGImage {
        switch device.platform {
        case .ios:
            return try await captureIOSSimulator(udid: device.id)
        case .android:
            return try await captureAndroidADB(serial: device.id)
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
                results.append(ConnectedMobileDevice(
                    id: sim.udid,
                    name: sim.name,
                    platform: .ios,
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

                // Read pipes before waitUntilExit to prevent buffer deadlock on large PNG payloads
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
