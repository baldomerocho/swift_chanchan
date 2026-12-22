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
    /// Slight pan offset in meters.
    var panX: Float = 0
    var panY: Float = 0

    /// Computes camera world position and orientation looking at the origin.
    func cameraTransform() -> (position: SIMD3<Float>, target: SIMD3<Float>) {
        let yawRad = yaw * .pi / 180.0
        let pitchRad = pitch * .pi / 180.0

        let x = distance * cos(pitchRad) * sin(yawRad)
        let y = distance * sin(pitchRad)
        let z = distance * cos(pitchRad) * cos(yawRad)

        let target = SIMD3<Float>(panX, panY, 0)
        let position = SIMD3<Float>(x + panX, y + panY, z)
        return (position, target)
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
