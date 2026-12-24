import Foundation
import simd

struct CameraPose: Equatable, Codable, Sendable {
    /// Horizontal orbit angle around the device (degrees).
    var yaw: Float
    /// Vertical elevation angle (degrees).
    var pitch: Float
    /// Device roll / tilt around Z axis (degrees).
    var roll: Float
    /// Distance from origin to camera in meters.
    var distance: Float
    /// Vertical field of view in degrees.
    var fov: Float
    /// 3D pan offset in meters (X/Y/Z).
    var panX: Float = 0
    var panY: Float = 0
    var panZ: Float = 0

    init(
        yaw: Float,
        pitch: Float,
        roll: Float,
        distance: Float,
        fov: Float,
        panX: Float = 0,
        panY: Float = 0,
        panZ: Float = 0
    ) {
        self.yaw = yaw
        self.pitch = pitch
        self.roll = roll
        self.distance = distance
        self.fov = fov
        self.panX = panX
        self.panY = panY
        self.panZ = panZ
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.yaw = try c.decode(Float.self, forKey: .yaw)
        self.pitch = try c.decode(Float.self, forKey: .pitch)
        self.roll = try c.decode(Float.self, forKey: .roll)
        self.distance = try c.decode(Float.self, forKey: .distance)
        self.fov = try c.decode(Float.self, forKey: .fov)
        self.panX = try c.decodeIfPresent(Float.self, forKey: .panX) ?? 0
        self.panY = try c.decodeIfPresent(Float.self, forKey: .panY) ?? 0
        self.panZ = try c.decodeIfPresent(Float.self, forKey: .panZ) ?? 0
    }

    /// Computes camera world position and orientation looking at the panned target.
    func cameraTransform() -> (position: SIMD3<Float>, target: SIMD3<Float>) {
        let yawRad = yaw * .pi / 180.0
        let pitchRad = pitch * .pi / 180.0

        let x = distance * cos(pitchRad) * sin(yawRad)
        let y = distance * sin(pitchRad)
        let z = distance * cos(pitchRad) * cos(yawRad)

        let target = SIMD3<Float>(panX, panY, panZ)
        let position = SIMD3<Float>(x + panX, y + panY, z + panZ)
        return (position, target)
    }

    /// Orthonormal camera basis vectors in world space for accurate screen-space panning at any orbit angle.
    func cameraBasis() -> (right: SIMD3<Float>, up: SIMD3<Float>, forward: SIMD3<Float>) {
        let yawRad = yaw * .pi / 180.0
        let pitchRad = pitch * .pi / 180.0
        let offset = SIMD3<Float>(
            cos(pitchRad) * sin(yawRad),
            sin(pitchRad),
            cos(pitchRad) * cos(yawRad)
        )
        let forward = simd_normalize(-offset)
        let worldUp = abs(forward.y) > 0.98 ? SIMD3<Float>(0, 0, 1) : SIMD3<Float>(0, 1, 0)
        let right = simd_normalize(simd_cross(forward, worldUp))
        let up = simd_normalize(simd_cross(right, forward))
        return (right, up, forward)
    }

    var deviceRollQuaternion: simd_quatf {
        simd_quatf(angle: roll * .pi / 180.0, axis: SIMD3<Float>(0, 0, 1))
    }
}

enum CameraPreset: String, CaseIterable, Identifiable, Sendable {
    case front
    case heroLeft
    case heroRight
    case isometric
    case floating
    case backQuarter

    var id: String { rawValue }

    var title: String {
        switch self {
        case .front: return "Frontal"
        case .heroLeft: return "Hero Izq."
        case .heroRight: return "Hero Der."
        case .isometric: return "Isométrico"
        case .floating: return "Flotando"
        case .backQuarter: return "Trasera 3/4"
        }
    }

    var symbolName: String {
        switch self {
        case .front: return "rectangle.portrait"
        case .heroLeft: return "rotate.left"
        case .heroRight: return "rotate.right"
        case .isometric: return "cube"
        case .floating: return "sparkles"
        case .backQuarter: return "camera.viewfinder"
        }
    }

    var pose: CameraPose {
        switch self {
        case .front:
            return CameraPose(yaw: 0, pitch: 0, roll: 0, distance: 0.34, fov: 32)
        case .heroLeft:
            return CameraPose(yaw: -26, pitch: 8, roll: 4, distance: 0.36, fov: 34)
        case .heroRight:
            return CameraPose(yaw: 26, pitch: 8, roll: -4, distance: 0.36, fov: 34)
        case .isometric:
            return CameraPose(yaw: -36, pitch: 22, roll: 12, distance: 0.40, fov: 32)
        case .floating:
            return CameraPose(yaw: 18, pitch: -10, roll: -13, distance: 0.37, fov: 35)
        case .backQuarter:
            return CameraPose(yaw: 152, pitch: 10, roll: 0, distance: 0.36, fov: 34)
        }
    }
}
