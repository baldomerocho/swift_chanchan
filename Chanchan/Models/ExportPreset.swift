import SwiftUI

enum ExportResolutionPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case mockup4K
    case mockupHD
    case square2K
    case appStore69
    case appStore65
    case appStoreIPad13
    case macAppStore
    case googlePlayPhone
    case googlePlayFeature

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mockup4K: return "Mockup 4K (16:9)"
        case .mockupHD: return "Mockup Full HD (16:9)"
        case .square2K: return "Redes / Cuadrado (1:1)"
        case .appStore69: return "App Store 6.9\""
        case .appStore65: return "App Store 6.5\""
        case .appStoreIPad13: return "App Store iPad 13\""
        case .macAppStore: return "Mac App Store (16:10)"
        case .googlePlayPhone: return "Google Play 9:16"
        case .googlePlayFeature: return "Google Play Feature"
        }
    }

    var width: Int {
        switch self {
        case .mockup4K: return 3840
        case .mockupHD: return 1920
        case .square2K: return 2048
        case .appStore69: return 1320
        case .appStore65: return 1284
        case .appStoreIPad13: return 2064
        case .macAppStore: return 2880
        case .googlePlayPhone: return 1080
        case .googlePlayFeature: return 1024
        }
    }

    var height: Int {
        switch self {
        case .mockup4K: return 2160
        case .mockupHD: return 1080
        case .square2K: return 2048
        case .appStore69: return 2868
        case .appStore65: return 2778
        case .appStoreIPad13: return 2752
        case .macAppStore: return 1800
        case .googlePlayPhone: return 1920
        case .googlePlayFeature: return 500
        }
    }

    var subtitle: String {
        "\(width) × \(height) px"
    }
}

struct CustomBackgroundConfig: Equatable, Codable, Sendable {
    var color1: RGBAColor = RGBAColor(r: 0.08, g: 0.11, b: 0.22, a: 1.0)
    var color2: RGBAColor = RGBAColor(r: 0.30, g: 0.18, b: 0.54, a: 1.0)
    var gradientAngleDegrees: Double = 135.0
    var imageBlurRadius: Double = 0.0
}

enum ViewportBackgroundStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case transparent
    case studioDark
    case studioLight
    case gradientIndigo
    case gradientSunset
    case customSolid
    case customGradient
    case customImage

    var id: String { rawValue }

    var title: String {
        switch self {
        case .transparent: return "Transparente"
        case .studioDark: return "Estudio Oscuro"
        case .studioLight: return "Estudio Claro"
        case .gradientIndigo: return "Índigo"
        case .gradientSunset: return "Atardecer"
        case .customSolid: return "Color"
        case .customGradient: return "Degradado"
        case .customImage: return "Imagen"
        }
    }

    var isTransparent: Bool {
        self == .transparent
    }

    var gradientColors: (RGBAColor, RGBAColor) {
        switch self {
        case .transparent:
            return (RGBAColor(r: 0, g: 0, b: 0, a: 0), RGBAColor(r: 0, g: 0, b: 0, a: 0))
        case .studioDark:
            return (RGBAColor(r: 0.08, g: 0.09, b: 0.12, a: 1), RGBAColor(r: 0.14, g: 0.15, b: 0.20, a: 1))
        case .studioLight:
            return (RGBAColor(r: 0.95, g: 0.96, b: 0.98, a: 1), RGBAColor(r: 0.86, g: 0.89, b: 0.94, a: 1))
        case .gradientIndigo:
            return (RGBAColor(r: 0.09, g: 0.10, b: 0.26, a: 1), RGBAColor(r: 0.30, g: 0.20, b: 0.56, a: 1))
        case .gradientSunset:
            return (RGBAColor(r: 0.95, g: 0.42, b: 0.32, a: 1), RGBAColor(r: 0.54, g: 0.20, b: 0.52, a: 1))
        case .customSolid:
            let d = CustomBackgroundConfig()
            return (d.color1, d.color1)
        case .customGradient:
            let d = CustomBackgroundConfig()
            return (d.color1, d.color2)
        case .customImage:
            return (RGBAColor(r: 0.08, g: 0.09, b: 0.12, a: 1), RGBAColor(r: 0.12, g: 0.13, b: 0.18, a: 1))
        }
    }
}

enum StudioLightingPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case studioSoft
    case dramaticRim
    case cleanDaylight
    case architecturalLoft
    case neonCyber
    case goldenSunset

    var id: String { rawValue }

    var title: String {
        switch self {
        case .studioSoft: return "Estudio Suave"
        case .dramaticRim: return "Contraluz Pro"
        case .cleanDaylight: return "Luz Día"
        case .architecturalLoft: return "Loft Arquitectónico"
        case .neonCyber: return "Neón Controlado"
        case .goldenSunset: return "Hora Dorada"
        }
    }
}

enum ScreenContentMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case fill
    case fit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fill: return "Rellenar"
        case .fit: return "Ajustar"
        }
    }
}
