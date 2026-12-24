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
    var color1: RGBAColor = RGBAColor(r: 0.04, g: 0.10, b: 0.08, a: 1.0)
    var color2: RGBAColor = RGBAColor(r: 0.10, g: 0.34, b: 0.25, a: 1.0)
    var gradientAngleDegrees: Double = 135.0
    var imageBlurRadius: Double = 0.0
}

enum ViewportBackgroundStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case transparent
    case studioDark
    case studioLight
    case gradientIndigo
    case gradientSunset
    case stoneJadeMaya
    case stoneChineseJade
    case stoneOnyxGold
    case stoneCarraraMarble
    case stoneNeroMarquina
    case stoneTravertine
    case customSolid
    case customGradient
    case customImage

    static let studioAndColorPresets: [ViewportBackgroundStyle] = [
        .transparent, .studioDark, .studioLight, .gradientIndigo,
        .gradientSunset, .customSolid, .customGradient, .customImage
    ]

    static let stonePresets: [ViewportBackgroundStyle] = [
        .stoneJadeMaya, .stoneChineseJade, .stoneOnyxGold,
        .stoneCarraraMarble, .stoneNeroMarquina, .stoneTravertine
    ]

    var id: String { rawValue }

    var title: String {
        switch self {
        case .transparent: return "Transparente"
        case .studioDark: return "Estudio Oscuro"
        case .studioLight: return "Estudio Claro"
        case .gradientIndigo: return "Índigo"
        case .gradientSunset: return "Atardecer"
        case .stoneJadeMaya: return "Jade Maya"
        case .stoneChineseJade: return "Jade Chino"
        case .stoneOnyxGold: return "Ónix & Oro"
        case .stoneCarraraMarble: return "Mármol Carrara"
        case .stoneNeroMarquina: return "Nero Marquina"
        case .stoneTravertine: return "Travertino"
        case .customSolid: return "Color"
        case .customGradient: return "Degradado"
        case .customImage: return "Imagen"
        }
    }

    var isTransparent: Bool {
        self == .transparent
    }

    var isStone: Bool {
        stoneResourceName != nil
    }

    var stoneResourceName: String? {
        switch self {
        case .stoneJadeMaya: return "stone_jade_maya"
        case .stoneChineseJade: return "stone_chinese_jade"
        case .stoneOnyxGold: return "stone_onyx_gold"
        case .stoneCarraraMarble: return "stone_carrara_marble"
        case .stoneNeroMarquina: return "stone_nero_marquina"
        case .stoneTravertine: return "stone_travertine"
        default: return nil
        }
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
        case .stoneJadeMaya:
            return (RGBAColor(r: 0.05, g: 0.18, b: 0.13, a: 1), RGBAColor(r: 0.02, g: 0.08, b: 0.06, a: 1))
        case .stoneChineseJade:
            return (RGBAColor(r: 0.72, g: 0.82, b: 0.76, a: 1), RGBAColor(r: 0.52, g: 0.65, b: 0.58, a: 1))
        case .stoneOnyxGold:
            return (RGBAColor(r: 0.07, g: 0.07, b: 0.06, a: 1), RGBAColor(r: 0.02, g: 0.02, b: 0.02, a: 1))
        case .stoneCarraraMarble:
            return (RGBAColor(r: 0.94, g: 0.93, b: 0.91, a: 1), RGBAColor(r: 0.83, g: 0.82, b: 0.80, a: 1))
        case .stoneNeroMarquina:
            return (RGBAColor(r: 0.09, g: 0.09, b: 0.10, a: 1), RGBAColor(r: 0.03, g: 0.03, b: 0.04, a: 1))
        case .stoneTravertine:
            return (RGBAColor(r: 0.82, g: 0.76, b: 0.67, a: 1), RGBAColor(r: 0.67, g: 0.60, b: 0.51, a: 1))
        case .customSolid:
            let d = CustomBackgroundConfig()
            return (d.color1, d.color1)
        case .customGradient:
            let d = CustomBackgroundConfig()
            return (d.color1, d.color2)
        case .customImage:
            return (RGBAColor(r: 0.04, g: 0.10, b: 0.08, a: 1), RGBAColor(r: 0.10, g: 0.34, b: 0.25, a: 1))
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

enum StudioStagePreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case none
    case greekColumn
    case stoneBlock
    case ovalCyclorama

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "Ninguno"
        case .greekColumn: return "Columna Griega"
        case .stoneBlock: return "Bloque de Piedra"
        case .ovalCyclorama: return "Sinfín Ovalado"
        }
    }

    var symbolName: String {
        switch self {
        case .none: return "square.dashed"
        case .greekColumn: return "building.columns"
        case .stoneBlock: return "cube.fill"
        case .ovalCyclorama: return "oval.inset.filled"
        }
    }
}

enum StudioStoneMaterial: String, CaseIterable, Identifiable, Codable, Sendable {
    case jadeMaya
    case chineseJade
    case onyxGold
    case carraraMarble
    case neroMarquina
    case travertine

    var id: String { rawValue }

    var title: String {
        switch self {
        case .jadeMaya: return "Jade Maya"
        case .chineseJade: return "Jade Chino"
        case .onyxGold: return "Ónix & Oro"
        case .carraraMarble: return "Mármol Carrara"
        case .neroMarquina: return "Nero Marquina"
        case .travertine: return "Travertino"
        }
    }

    var backgroundStyle: ViewportBackgroundStyle {
        switch self {
        case .jadeMaya: return .stoneJadeMaya
        case .chineseJade: return .stoneChineseJade
        case .onyxGold: return .stoneOnyxGold
        case .carraraMarble: return .stoneCarraraMarble
        case .neroMarquina: return .stoneNeroMarquina
        case .travertine: return .stoneTravertine
        }
    }

    var pbrRoughness: Float {
        switch self {
        case .onyxGold: return 0.22
        case .neroMarquina: return 0.24
        case .jadeMaya: return 0.24
        case .chineseJade: return 0.28
        case .carraraMarble: return 0.29
        case .travertine: return 0.58
        }
    }

    var clearcoatIntensity: Float {
        switch self {
        case .onyxGold: return 0.18
        case .jadeMaya: return 0.16
        case .neroMarquina: return 0.14
        case .chineseJade: return 0.12
        case .carraraMarble: return 0.10
        case .travertine: return 0.0
        }
    }

    var normalStrength: Float {
        switch self {
        case .travertine: return 2.10
        case .onyxGold: return 1.05
        case .neroMarquina: return 0.90
        case .jadeMaya: return 0.85
        case .carraraMarble: return 0.72
        case .chineseJade: return 0.55
        }
    }

    var roughnessSpread: Float {
        switch self {
        case .travertine: return 0.24
        case .onyxGold: return 0.16
        case .neroMarquina: return 0.15
        case .jadeMaya: return 0.14
        case .carraraMarble: return 0.12
        case .chineseJade: return 0.10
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
