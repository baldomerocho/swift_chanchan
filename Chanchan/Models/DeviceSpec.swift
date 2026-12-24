import SwiftUI
import AppKit

enum DevicePlatform: String, CaseIterable, Identifiable, Codable, Sendable {
    case ios = "iOS"
    case ipad = "iPadOS"
    case macos = "macOS"
    case android = "Android"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .ios: return "iphone"
        case .ipad: return "ipad"
        case .macos: return "laptopcomputer"
        case .android: return "smartphone"
        }
    }
}

enum SceneCompositionPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case single
    case macAndIPhone
    case ipadAndIPhone
    case iosAndAndroid

    var id: String { rawValue }

    var title: String {
        switch self {
        case .single: return "Individual"
        case .macAndIPhone: return "Mac + iPhone"
        case .ipadAndIPhone: return "iPad + iPhone"
        case .iosAndAndroid: return "iOS + Android"
        }
    }

    var symbolName: String {
        switch self {
        case .single: return "iphone"
        case .macAndIPhone: return "laptopcomputer.and.iphone"
        case .ipadAndIPhone: return "ipad.and.iphone"
        case .iosAndAndroid: return "iphone.gen3.radiowaves.left.and.right"
        }
    }
}

enum DeviceFormFactor: String, Codable, Sendable {
    case phone
    case tablet
    case laptop
}

enum ScreenCutoutStyle: String, Sendable {
    case dynamicIsland
    case punchHole
    case macNotch
    case none
}

enum RearCameraLayout: String, Sendable {
    case iphoneTriple
    case pixelVisor
    case galaxyVertical
    case ipadProDual
    case none
}

struct DeviceFinish: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let frameColor: RGBAColor
    let backColor: RGBAColor
    let metallic: Float
    let roughness: Float

    var swatchColor: Color {
        Color(red: frameColor.r, green: frameColor.g, blue: frameColor.b)
    }

    static let naturalTitanium = DeviceFinish(
        id: "natural-titanium",
        name: "Titanio Natural",
        frameColor: RGBAColor(r: 0.66, g: 0.64, b: 0.60, a: 1.0),
        backColor: RGBAColor(r: 0.72, g: 0.70, b: 0.66, a: 1.0),
        metallic: 0.88,
        roughness: 0.28
    )

    static let blackTitanium = DeviceFinish(
        id: "black-titanium",
        name: "Titanio Negro",
        frameColor: RGBAColor(r: 0.16, g: 0.16, b: 0.18, a: 1.0),
        backColor: RGBAColor(r: 0.11, g: 0.11, b: 0.13, a: 1.0),
        metallic: 0.85,
        roughness: 0.30
    )

    static let desertTitanium = DeviceFinish(
        id: "desert-titanium",
        name: "Titanio Arena",
        frameColor: RGBAColor(r: 0.78, g: 0.69, b: 0.59, a: 1.0),
        backColor: RGBAColor(r: 0.84, g: 0.76, b: 0.67, a: 1.0),
        metallic: 0.86,
        roughness: 0.26
    )

    static let obsidian = DeviceFinish(
        id: "obsidian",
        name: "Obsidian",
        frameColor: RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1.0),
        backColor: RGBAColor(r: 0.12, g: 0.13, b: 0.15, a: 1.0),
        metallic: 0.90,
        roughness: 0.20
    )

    static let porcelain = DeviceFinish(
        id: "porcelain",
        name: "Porcelain",
        frameColor: RGBAColor(r: 0.82, g: 0.80, b: 0.77, a: 1.0),
        backColor: RGBAColor(r: 0.91, g: 0.89, b: 0.86, a: 1.0),
        metallic: 0.88,
        roughness: 0.18
    )

    static let hazel = DeviceFinish(
        id: "hazel",
        name: "Hazel",
        frameColor: RGBAColor(r: 0.43, g: 0.46, b: 0.44, a: 1.0),
        backColor: RGBAColor(r: 0.50, g: 0.53, b: 0.51, a: 1.0),
        metallic: 0.86,
        roughness: 0.22
    )

    static let titaniumSilverBlue = DeviceFinish(
        id: "titanium-silver-blue",
        name: "Titanium Silverblue",
        frameColor: RGBAColor(r: 0.58, g: 0.64, b: 0.71, a: 1.0),
        backColor: RGBAColor(r: 0.64, g: 0.70, b: 0.77, a: 1.0),
        metallic: 0.88,
        roughness: 0.26
    )

    static let spaceBlack = DeviceFinish(
        id: "space-black",
        name: "Negro Espacial",
        frameColor: RGBAColor(r: 0.15, g: 0.15, b: 0.17, a: 1.0),
        backColor: RGBAColor(r: 0.13, g: 0.13, b: 0.15, a: 1.0),
        metallic: 0.88,
        roughness: 0.25
    )

    static let silverAluminum = DeviceFinish(
        id: "silver-aluminum",
        name: "Plata",
        frameColor: RGBAColor(r: 0.81, g: 0.82, b: 0.84, a: 1.0),
        backColor: RGBAColor(r: 0.83, g: 0.84, b: 0.86, a: 1.0),
        metallic: 0.90,
        roughness: 0.22
    )
}

struct RGBAColor: Hashable, Codable, Sendable {
    let r: Double
    let g: Double
    let b: Double
    let a: Double

    var nsColor: NSColor {
        NSColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    var cgColor: CGColor {
        CGColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    var swiftUIColor: Color {
        Color(red: r, green: g, blue: b, opacity: a)
    }
}

struct DeviceSpec: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let subtitle: String
    let platform: DevicePlatform
    var formFactor: DeviceFormFactor = .phone
    /// Physical outer dimensions in normalized studio meters.
    let width: Float
    let height: Float
    let depth: Float
    let cornerRadius: Float
    let bezel: Float
    let screenCornerRadius: Float
    /// Logical/pixel screen dimensions for texture aspect ratio.
    let screenPixelWidth: Int
    let screenPixelHeight: Int
    let cutout: ScreenCutoutStyle
    let rearCamera: RearCameraLayout
    let finishes: [DeviceFinish]

    var screenWidth: Float { width - bezel * 2 }
    var screenHeight: Float { height - bezel * 2 }
    var screenAspectRatio: CGFloat { CGFloat(screenPixelWidth) / CGFloat(screenPixelHeight) }

    static let iphone16Pro = DeviceSpec(
        id: "iphone-16-pro",
        name: "iPhone 16 Pro",
        subtitle: "6.3\" · 1206×2622",
        platform: .ios,
        width: 0.0715,
        height: 0.1496,
        depth: 0.00825,
        cornerRadius: 0.0112,
        bezel: 0.0024,
        screenCornerRadius: 0.0092,
        screenPixelWidth: 1206,
        screenPixelHeight: 2622,
        cutout: .dynamicIsland,
        rearCamera: .iphoneTriple,
        finishes: [.naturalTitanium, .blackTitanium, .desertTitanium]
    )

    static let pixel9Pro = DeviceSpec(
        id: "pixel-9-pro",
        name: "Pixel 9 Pro",
        subtitle: "6.3\" · 1280×2856",
        platform: .android,
        width: 0.0720,
        height: 0.1528,
        depth: 0.0085,
        cornerRadius: 0.0118,
        bezel: 0.0028,
        screenCornerRadius: 0.0094,
        screenPixelWidth: 1280,
        screenPixelHeight: 2856,
        cutout: .punchHole,
        rearCamera: .pixelVisor,
        finishes: [.obsidian, .porcelain, .hazel]
    )

    static let galaxyS25Ultra = DeviceSpec(
        id: "galaxy-s25-ultra",
        name: "Galaxy S25 Ultra",
        subtitle: "6.9\" · 1440×3120",
        platform: .android,
        width: 0.0776,
        height: 0.1628,
        depth: 0.0082,
        cornerRadius: 0.0052,
        bezel: 0.0023,
        screenCornerRadius: 0.0036,
        screenPixelWidth: 1440,
        screenPixelHeight: 3120,
        cutout: .punchHole,
        rearCamera: .galaxyVertical,
        finishes: [.titaniumSilverBlue, .blackTitanium, .naturalTitanium]
    )

    static let ipadPro13 = DeviceSpec(
        id: "ipad-pro-13",
        name: "iPad Pro 13\"",
        subtitle: "13\" M4 · 2064×2752",
        platform: .ipad,
        formFactor: .tablet,
        width: 0.1207,
        height: 0.1577,
        depth: 0.0044,
        cornerRadius: 0.0076,
        bezel: 0.0048,
        screenCornerRadius: 0.0042,
        screenPixelWidth: 2064,
        screenPixelHeight: 2752,
        cutout: .none,
        rearCamera: .ipadProDual,
        finishes: [.spaceBlack, .silverAluminum]
    )

    static let macbookPro16 = DeviceSpec(
        id: "macbook-pro-16",
        name: "MacBook Pro 16\"",
        subtitle: "16.2\" · 3456×2234",
        platform: .macos,
        formFactor: .laptop,
        width: 0.1850,
        height: 0.1260,
        depth: 0.0019,
        cornerRadius: 0.0056,
        bezel: 0.0034,
        screenCornerRadius: 0.0028,
        screenPixelWidth: 3456,
        screenPixelHeight: 2234,
        cutout: .macNotch,
        rearCamera: .none,
        finishes: [.spaceBlack, .silverAluminum]
    )

    static let catalog: [DeviceSpec] = [
        .iphone16Pro,
        .pixel9Pro,
        .galaxyS25Ultra,
        .ipadPro13,
        .macbookPro16
    ]
}
