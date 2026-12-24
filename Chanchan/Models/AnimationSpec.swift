import Foundation

enum AnimationEasingCurve: String, CaseIterable, Identifiable, Codable, Sendable {
    case easeInOutCubic
    case easeOutExpo
    case springSoft
    case easeInOutSine
    case linear

    var id: String { rawValue }

    var title: String {
        switch self {
        case .easeInOutCubic: return "Suave (Ease In-Out)"
        case .easeOutExpo: return "Desaceleración (Expo Out)"
        case .springSoft: return "Rebote suave (Spring)"
        case .easeInOutSine: return "Flotación (Sine)"
        case .linear: return "Lineal (Constante)"
        }
    }

    /// Evaluates normalized time t in [0, 1] into an eased progress value.
    func evaluate(_ rawT: Double) -> Double {
        let t = max(0.0, min(1.0, rawT))
        switch self {
        case .linear:
            return t
        case .easeInOutCubic:
            return t < 0.5
                ? 4.0 * t * t * t
                : 1.0 - pow(-2.0 * t + 2.0, 3.0) / 2.0
        case .easeOutExpo:
            return t >= 1.0 ? 1.0 : 1.0 - pow(2.0, -10.0 * t)
        case .easeInOutSine:
            return -(cos(.pi * t) - 1.0) / 2.0
        case .springSoft:
            // Smooth underdamped spring settling cleanly at 1.0 with ~4.5% organic overshoot
            if t <= 0 { return 0 }
            if t >= 1 { return 1 }
            let decay = exp(-6.2 * t)
            let osc = cos(9.5 * t)
            let val = 1.0 - decay * osc
            // Normalize exact end value at t=1 so there is zero jump
            let endCorrection = 1.0 - exp(-6.2) * cos(9.5)
            return val / endCorrection
        }
    }
}

enum AnimationMotionPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case heroReveal
    case dramaticZoom
    case gentleFloat
    case turntable360
    case isometricSweep

    var id: String { rawValue }

    var title: String {
        switch self {
        case .heroReveal: return "Giro Hero"
        case .dramaticZoom: return "Zoom Dramático"
        case .gentleFloat: return "Flotación"
        case .turntable360: return "Vuelta 360°"
        case .isometricSweep: return "Isométrico"
        }
    }

    var symbolName: String {
        switch self {
        case .heroReveal: return "wand.and.stars"
        case .dramaticZoom: return "arrow.up.left.and.arrow.down.right"
        case .gentleFloat: return "water.waves"
        case .turntable360: return "arrow.trianglehead.2.clockwise.rotate.90"
        case .isometricSweep: return "cube"
        }
    }

    func makeConfig() -> MockupAnimationConfig {
        switch self {
        case .heroReveal:
            return MockupAnimationConfig(
                startPose: CameraPose(yaw: -44, pitch: -8, roll: 10, distance: 0.44, fov: 35),
                endPose: CameraPose(yaw: 16, pitch: 5, roll: -2, distance: 0.34, fov: 32),
                duration: 3.0,
                fps: 30,
                easing: .easeOutExpo,
                pingPong: false,
                activePreset: .heroReveal
            )
        case .dramaticZoom:
            return MockupAnimationConfig(
                startPose: CameraPose(yaw: -26, pitch: 16, roll: -8, distance: 0.25, fov: 36),
                endPose: CameraPose(yaw: 4, pitch: 2, roll: 0, distance: 0.36, fov: 32),
                duration: 3.0,
                fps: 30,
                easing: .easeInOutCubic,
                pingPong: false,
                activePreset: .dramaticZoom
            )
        case .gentleFloat:
            return MockupAnimationConfig(
                startPose: CameraPose(yaw: -14, pitch: 6, roll: -4, distance: 0.36, fov: 33),
                endPose: CameraPose(yaw: 14, pitch: -4, roll: 4, distance: 0.36, fov: 33),
                duration: 4.0,
                fps: 30,
                easing: .easeInOutSine,
                pingPong: true,
                activePreset: .gentleFloat
            )
        case .turntable360:
            return MockupAnimationConfig(
                startPose: CameraPose(yaw: 0, pitch: 8, roll: 0, distance: 0.38, fov: 33),
                endPose: CameraPose(yaw: 360, pitch: 8, roll: 0, distance: 0.38, fov: 33),
                duration: 5.0,
                fps: 30,
                easing: .linear,
                pingPong: false,
                activePreset: .turntable360
            )
        case .isometricSweep:
            return MockupAnimationConfig(
                startPose: CameraPose(yaw: -48, pitch: 26, roll: 14, distance: 0.42, fov: 32),
                endPose: CameraPose(yaw: 22, pitch: 10, roll: -5, distance: 0.36, fov: 32),
                duration: 3.5,
                fps: 30,
                easing: .springSoft,
                pingPong: false,
                activePreset: .isometricSweep
            )
        }
    }
}

enum VideoExportCodec: String, CaseIterable, Identifiable, Codable, Sendable {
    case h264MP4
    case hevcMP4
    case proRes4444Alpha

    var id: String { rawValue }

    var title: String {
        switch self {
        case .h264MP4: return "MP4 — H.264 (Universal)"
        case .hevcMP4: return "MP4 — HEVC / H.265"
        case .proRes4444Alpha: return "MOV — ProRes 4444 (Transparente)"
        }
    }

    var fileExtension: String {
        switch self {
        case .h264MP4, .hevcMP4: return "mp4"
        case .proRes4444Alpha: return "mov"
        }
    }

    var supportsAlpha: Bool {
        self == .proRes4444Alpha
    }
}

enum VideoExportResolution: String, CaseIterable, Identifiable, Codable, Sendable {
    case hd1080p
    case uhd4K
    case verticalReels
    case square1080

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hd1080p: return "Full HD 16:9 (1920×1080)"
        case .uhd4K: return "4K UHD 16:9 (3840×2160)"
        case .verticalReels: return "Vertical 9:16 (1080×1920)"
        case .square1080: return "Cuadrado 1:1 (1080×1080)"
        }
    }

    var width: Int {
        switch self {
        case .hd1080p: return 1920
        case .uhd4K: return 3840
        case .verticalReels: return 1080
        case .square1080: return 1080
        }
    }

    var height: Int {
        switch self {
        case .hd1080p: return 1080
        case .uhd4K: return 2160
        case .verticalReels: return 1920
        case .square1080: return 1080
        }
    }
}

struct MockupAnimationConfig: Equatable, Codable, Sendable {
    var startPose: CameraPose
    var endPose: CameraPose
    var duration: Double
    var fps: Int
    var easing: AnimationEasingCurve
    var pingPong: Bool
    var activePreset: AnimationMotionPreset?

    func pose(atNormalizedTime rawT: Double) -> CameraPose {
        let clamped = max(0.0, min(1.0, rawT))
        let localT: Double
        if pingPong {
            localT = clamped <= 0.5 ? (clamped * 2.0) : ((1.0 - clamped) * 2.0)
        } else {
            localT = clamped
        }
        let k = Float(easing.evaluate(localT))

        func lerp(_ a: Float, _ b: Float) -> Float {
            a + (b - a) * k
        }

        return CameraPose(
            yaw: lerp(startPose.yaw, endPose.yaw),
            pitch: max(-85, min(85, lerp(startPose.pitch, endPose.pitch))),
            roll: lerp(startPose.roll, endPose.roll),
            distance: max(0.18, min(1.2, lerp(startPose.distance, endPose.distance))),
            fov: max(14, min(75, lerp(startPose.fov, endPose.fov))),
            panX: lerp(startPose.panX, endPose.panX),
            panY: lerp(startPose.panY, endPose.panY)
        )
    }

    var totalFrames: Int {
        max(2, Int(round(max(0.5, duration) * Double(max(15, fps)))))
    }
}
