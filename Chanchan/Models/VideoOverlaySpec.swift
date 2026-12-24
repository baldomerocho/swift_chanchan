import Foundation

enum VideoOverlayPosition: String, CaseIterable, Identifiable, Codable, Sendable {
    case leftSplit
    case rightSplit
    case topCenter
    case bottomCenter

    var id: String { rawValue }

    var title: String {
        switch self {
        case .leftSplit: return "Lateral Izquierdo"
        case .rightSplit: return "Lateral Derecho"
        case .topCenter: return "Superior Centrado"
        case .bottomCenter: return "Inferior (Lower-Third)"
        }
    }
}

enum VideoOverlayAnimation: String, CaseIterable, Identifiable, Codable, Sendable {
    case fadeSlideUp
    case scalePop
    case staggerLines
    case none

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fadeSlideUp: return "Deslizar suave"
        case .scalePop: return "Rebote (Spring)"
        case .staggerLines: return "Línea por línea"
        case .none: return "Estático"
        }
    }
}

struct VideoTextOverlayConfig: Equatable, Codable, Sendable {
    var isEnabled: Bool = false
    var eyebrow: String = "NUEVO LANZAMIENTO"
    var headline: String = "Diseña mockups *en segundos*"
    var subtitle: String = "Animaciones 3D suaves y exportación 4K lista para tiendas."
    var position: VideoOverlayPosition = .leftSplit
    var animation: VideoOverlayAnimation = .fadeSlideUp
    var fontFamily: StoreFontFamily = .sfProDisplay
    var textColor: RGBAColor = RGBAColor(r: 0.98, g: 0.98, b: 1.0, a: 1.0)
    var accentColor: RGBAColor = RGBAColor(r: 0.42, g: 0.62, b: 1.0, a: 1.0)
    var headlineScale: Double = 1.0
    var appearAt: Double = 0.05
    var disappearAt: Double = 1.0
}
