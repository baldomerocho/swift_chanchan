import AppKit
import CoreGraphics
import Observation
import SwiftUI

enum AppWorkspaceMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case mockup3D
    case collector
    case storeScreenshots
    case templates

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mockup3D: return "Mockup 3D"
        case .collector: return "Recolección"
        case .storeScreenshots: return "Tiendas"
        case .templates: return "Plantillas"
        }
    }

    var symbolName: String {
        switch self {
        case .mockup3D: return "cube.transparent"
        case .collector: return "camera.viewfinder"
        case .storeScreenshots: return "rectangle.stack"
        case .templates: return "square.grid.2x2"
        }
    }
}

struct StoreLanguage: Identifiable, Hashable, Codable, Sendable {
    let code: String
    let name: String

    var id: String { code }
    var badgeLabel: String { code.uppercased() }

    static let spanish = StoreLanguage(code: "es", name: "Español")
    static let english = StoreLanguage(code: "en", name: "English")
    static let portuguese = StoreLanguage(code: "pt", name: "Português")
    static let french = StoreLanguage(code: "fr", name: "Français")
    static let german = StoreLanguage(code: "de", name: "Deutsch")
    static let italian = StoreLanguage(code: "it", name: "Italiano")
    static let japanese = StoreLanguage(code: "ja", name: "日本語")

    static let catalog: [StoreLanguage] = [
        .spanish, .english, .portuguese, .french, .german, .italian, .japanese
    ]
}

struct LocalizedSlideCopy: Equatable, Codable, Sendable {
    var eyebrow: String
    var headline: String
    var subtitle: String
}

enum StorePlatformPreset: String, CaseIterable, Identifiable, Hashable, Codable, Sendable {
    case appStore69
    case appStore65
    case appStoreIPad13
    case macAppStore
    case googlePlayPhone
    case googlePlayQHD
    case googlePlayFeature

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appStore69: return "App Store 6.9\""
        case .appStore65: return "App Store 6.5\""
        case .appStoreIPad13: return "App Store iPad 13\""
        case .macAppStore: return "Mac App Store"
        case .googlePlayPhone: return "Google Play 9:16"
        case .googlePlayQHD: return "Google Play QHD"
        case .googlePlayFeature: return "Google Play Feature"
        }
    }

    var folderName: String {
        switch self {
        case .appStore69: return "AppStore_6.9_1320x2868"
        case .appStore65: return "AppStore_6.5_1284x2778"
        case .appStoreIPad13: return "AppStore_iPad13_2064x2752"
        case .macAppStore: return "MacAppStore_2880x1800"
        case .googlePlayPhone: return "GooglePlay_Phone_1080x1920"
        case .googlePlayQHD: return "GooglePlay_QHD_1440x2560"
        case .googlePlayFeature: return "GooglePlay_Feature_1024x500"
        }
    }

    var width: Int {
        switch self {
        case .appStore69: return 1320
        case .appStore65: return 1284
        case .appStoreIPad13: return 2064
        case .macAppStore: return 2880
        case .googlePlayPhone: return 1080
        case .googlePlayQHD: return 1440
        case .googlePlayFeature: return 1024
        }
    }

    var height: Int {
        switch self {
        case .appStore69: return 2868
        case .appStore65: return 2778
        case .appStoreIPad13: return 2752
        case .macAppStore: return 1800
        case .googlePlayPhone: return 1920
        case .googlePlayQHD: return 2560
        case .googlePlayFeature: return 500
        }
    }

    var aspectRatio: CGFloat {
        CGFloat(width) / CGFloat(height)
    }

    var isLandscape: Bool {
        width > height
    }

    var subtitle: String {
        "\(width) × \(height) px"
    }

    var platform: DevicePlatform {
        switch self {
        case .appStore69, .appStore65: return .ios
        case .appStoreIPad13: return .ipad
        case .macAppStore: return .macos
        case .googlePlayPhone, .googlePlayQHD, .googlePlayFeature: return .android
        }
    }
}

enum SlideLayoutTemplate: String, CaseIterable, Identifiable, Codable, Sendable {
    case topTextBottomDevice
    case bottomTextTopDevice
    case heroCenter
    case splitHorizontal

    var id: String { rawValue }

    var title: String {
        switch self {
        case .topTextBottomDevice: return "Texto arriba"
        case .bottomTextTopDevice: return "Texto abajo"
        case .heroCenter: return "Centrado"
        case .splitHorizontal: return "Lateral / Banner"
        }
    }

    var symbolName: String {
        switch self {
        case .topTextBottomDevice: return "rectangle.topthird.inset.filled"
        case .bottomTextTopDevice: return "rectangle.bottomthird.inset.filled"
        case .heroCenter: return "rectangle.center.inset.filled"
        case .splitHorizontal: return "rectangle.leadinghalf.inset.filled"
        }
    }
}

enum SlideTextAlignment: String, CaseIterable, Identifiable, Codable, Sendable {
    case center
    case leading

    var id: String { rawValue }

    var title: String {
        switch self {
        case .center: return "Centrado"
        case .leading: return "Izquierda"
        }
    }
}

enum StoreDeviceFrameStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case realistic3D
    case clay3D
    case flat2D

    var id: String { rawValue }

    var title: String {
        switch self {
        case .realistic3D: return "3D Realista"
        case .clay3D: return "3D Clay Mate"
        case .flat2D: return "Marco 2D"
        }
    }
}

enum StoreFontFamily: String, CaseIterable, Identifiable, Codable, Sendable {
    case helveticaNeue
    case sfProDisplay
    case sfProRounded
    case newYorkSerif
    case avenirNext
    case dinCondensed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .helveticaNeue: return "Helvetica Neue (Suizo)"
        case .sfProDisplay: return "SF Pro Display"
        case .sfProRounded: return "SF Pro Rounded"
        case .newYorkSerif: return "New York (Editorial Serif)"
        case .avenirNext: return "Avenir Next (Geométrica)"
        case .dinCondensed: return "DIN Condensed (Impacto)"
        }
    }

    func headlineFont(size: CGFloat) -> NSFont {
        switch self {
        case .helveticaNeue:
            return NSFont(name: "HelveticaNeue-Bold", size: size) ?? NSFont.systemFont(ofSize: size, weight: .bold)
        case .sfProDisplay:
            return NSFont.systemFont(ofSize: size, weight: .bold)
        case .sfProRounded:
            let base = NSFont.systemFont(ofSize: size, weight: .heavy)
            if let desc = base.fontDescriptor.withDesign(.rounded), let f = NSFont(descriptor: desc, size: size) {
                return f
            }
            return base
        case .newYorkSerif:
            let base = NSFont.systemFont(ofSize: size, weight: .bold)
            if let desc = base.fontDescriptor.withDesign(.serif), let f = NSFont(descriptor: desc, size: size) {
                return f
            }
            return NSFont(name: "Georgia-Bold", size: size) ?? base
        case .avenirNext:
            return NSFont(name: "AvenirNext-Heavy", size: size) ?? NSFont.systemFont(ofSize: size, weight: .heavy)
        case .dinCondensed:
            return NSFont(name: "DINCondensed-Bold", size: size * 1.18) ?? NSFont.systemFont(ofSize: size, weight: .heavy)
        }
    }

    func subtitleFont(size: CGFloat) -> NSFont {
        switch self {
        case .helveticaNeue:
            return NSFont(name: "HelveticaNeue", size: size) ?? NSFont.systemFont(ofSize: size, weight: .regular)
        case .sfProDisplay:
            return NSFont.systemFont(ofSize: size, weight: .medium)
        case .sfProRounded:
            let base = NSFont.systemFont(ofSize: size, weight: .medium)
            if let desc = base.fontDescriptor.withDesign(.rounded), let f = NSFont(descriptor: desc, size: size) {
                return f
            }
            return base
        case .newYorkSerif:
            return NSFont.systemFont(ofSize: size, weight: .regular)
        case .avenirNext:
            return NSFont(name: "AvenirNext-Medium", size: size) ?? NSFont.systemFont(ofSize: size, weight: .medium)
        case .dinCondensed:
            return NSFont(name: "HelveticaNeue-Medium", size: size) ?? NSFont.systemFont(ofSize: size, weight: .medium)
        }
    }
}

enum StoreBackdropMotif: String, CaseIterable, Identifiable, Codable, Sendable {
    case none
    case softArch
    case boldCircle
    case dotGrid
    case panoramicWave

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "Limpio"
        case .softArch: return "Arco editorial"
        case .boldCircle: return "Círculo geométrico"
        case .dotGrid: return "Cuadrícula sutil"
        case .panoramicWave: return "Onda panorámica"
        }
    }
}

/// Curated editorial design systems inspired by AppMockUp Studio (distinct human graphic design, zero AI clichés).
enum StoreDesignTheme: String, CaseIterable, Identifiable, Codable, Sendable {
    case swissEditorial
    case vividConsumer
    case fintechSerif
    case darkHardware
    case panoramicFlow

    var id: String { rawValue }

    var title: String {
        switch self {
        case .swissEditorial: return "Editorial Suizo"
        case .vividConsumer: return "Color Vivo"
        case .fintechSerif: return "Fintech Serif"
        case .darkHardware: return "Carbono Pro"
        case .panoramicFlow: return "Panorámico"
        }
    }

    var previewColors: [Color] {
        switch self {
        case .swissEditorial:
            return [Color(red: 0.96, green: 0.95, blue: 0.93), Color(red: 0.88, green: 0.27, blue: 0.17)]
        case .vividConsumer:
            return [Color(red: 0.12, green: 0.30, blue: 0.98), Color(red: 1.0, green: 0.34, blue: 0.21)]
        case .fintechSerif:
            return [Color(red: 0.91, green: 0.94, blue: 0.92), Color(red: 0.08, green: 0.28, blue: 0.23)]
        case .darkHardware:
            return [Color(red: 0.07, green: 0.075, blue: 0.09), Color(red: 0.72, green: 0.97, blue: 0.23)]
        case .panoramicFlow:
            return [Color(red: 0.95, green: 0.96, blue: 0.99), Color(red: 0.20, green: 0.44, blue: 0.96)]
        }
    }
}

struct StoreColorPalette: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let color1: RGBAColor
    let color2: RGBAColor
    let textColor: RGBAColor
    let accentColor: RGBAColor
    let useGradient: Bool

    static let presets: [StoreColorPalette] = [
        StoreColorPalette(
            id: "warm-paper",
            name: "Papel Cálido",
            color1: RGBAColor(r: 0.96, g: 0.95, b: 0.93, a: 1),
            color2: RGBAColor(r: 0.92, g: 0.90, b: 0.86, a: 1),
            textColor: RGBAColor(r: 0.07, g: 0.075, b: 0.09, a: 1),
            accentColor: RGBAColor(r: 0.88, g: 0.27, b: 0.17, a: 1),
            useGradient: false
        ),
        StoreColorPalette(
            id: "cobalt-flat",
            name: "Cobalto",
            color1: RGBAColor(r: 0.11, g: 0.29, b: 0.96, a: 1),
            color2: RGBAColor(r: 0.07, g: 0.20, b: 0.78, a: 1),
            textColor: RGBAColor(r: 1, g: 1, b: 1, a: 1),
            accentColor: RGBAColor(r: 0.99, g: 0.82, b: 0.26, a: 1),
            useGradient: false
        ),
        StoreColorPalette(
            id: "coral-pop",
            name: "Coral",
            color1: RGBAColor(r: 0.98, g: 0.34, b: 0.22, a: 1),
            color2: RGBAColor(r: 0.86, g: 0.22, b: 0.18, a: 1),
            textColor: RGBAColor(r: 1, g: 1, b: 1, a: 1),
            accentColor: RGBAColor(r: 1.0, g: 0.92, b: 0.72, a: 1),
            useGradient: false
        ),
        StoreColorPalette(
            id: "sage-editorial",
            name: "Salvia",
            color1: RGBAColor(r: 0.90, g: 0.93, b: 0.91, a: 1),
            color2: RGBAColor(r: 0.83, g: 0.89, b: 0.85, a: 1),
            textColor: RGBAColor(r: 0.06, g: 0.17, b: 0.14, a: 1),
            accentColor: RGBAColor(r: 0.06, g: 0.50, b: 0.36, a: 1),
            useGradient: false
        ),
        StoreColorPalette(
            id: "carbon-lime",
            name: "Carbono",
            color1: RGBAColor(r: 0.07, g: 0.075, b: 0.09, a: 1),
            color2: RGBAColor(r: 0.11, g: 0.12, b: 0.145, a: 1),
            textColor: RGBAColor(r: 0.97, g: 0.97, b: 0.98, a: 1),
            accentColor: RGBAColor(r: 0.73, g: 0.97, b: 0.24, a: 1),
            useGradient: false
        ),
        StoreColorPalette(
            id: "forest-deep",
            name: "Bosque",
            color1: RGBAColor(r: 0.05, g: 0.22, b: 0.18, a: 1),
            color2: RGBAColor(r: 0.08, g: 0.34, b: 0.27, a: 1),
            textColor: RGBAColor(r: 0.97, g: 0.96, b: 0.93, a: 1),
            accentColor: RGBAColor(r: 0.45, g: 0.92, b: 0.68, a: 1),
            useGradient: false
        )
    ]
}

struct StoreSlide: Identifiable {
    let id: UUID
    /// Base (default) copy, used as fallback when a locale has no override yet.
    var eyebrow: String
    var headline: String
    var subtitle: String
    /// Per-language localized copy overrides (keyed by locale code, e.g. "es", "en").
    var localizedCopy: [String: LocalizedSlideCopy] = [:]

    var layout: SlideLayoutTemplate
    var textAlignment: SlideTextAlignment
    var fontFamily: StoreFontFamily
    var headlineScale: Double

    var useGradient: Bool
    var backgroundColor1: RGBAColor
    var backgroundColor2: RGBAColor
    var textColor: RGBAColor
    var accentColor: RGBAColor
    var backdropMotif: StoreBackdropMotif

    var frameStyle: StoreDeviceFrameStyle
    var clayColor: RGBAColor
    var deviceSpec: DeviceSpec
    var finish: DeviceFinish
    var cameraPose: CameraPose
    var deviceScale: Double
    var deviceOffsetX: Double
    var deviceOffsetY: Double
    var showShadow: Bool
    var glassReflection: Bool
    var glassReflectionStrength: Float
    var lightingPreset: StudioLightingPreset
    var lightIntensity: Float
    var screenContentMode: ScreenContentMode

    /// Base screenshot image + optional per-language localized screenshot overrides.
    var screenImage: CGImage?
    var screenImageName: String
    var localizedScreenImages: [String: CGImage] = [:]
    var localizedScreenImageNames: [String: String] = [:]

    /// Incremented whenever the 3D device render needs to be refreshed.
    var renderRevision: Int = 0
    /// Incremented whenever any visual slide property changes (for instant O(1) preview caching).
    var visualRevision: Int = 0

    func copy(for languageCode: String) -> LocalizedSlideCopy {
        if let localized = localizedCopy[languageCode] {
            return localized
        }
        return LocalizedSlideCopy(eyebrow: eyebrow, headline: headline, subtitle: subtitle)
    }

    mutating func setCopy(_ copy: LocalizedSlideCopy, for languageCode: String, isDefaultLanguage: Bool) {
        localizedCopy[languageCode] = copy
        if isDefaultLanguage {
            eyebrow = copy.eyebrow
            headline = copy.headline
            subtitle = copy.subtitle
        }
    }

    func resolvedScreenImage(for languageCode: String) -> CGImage? {
        localizedScreenImages[languageCode] ?? screenImage
    }

    func resolvedScreenImageName(for languageCode: String) -> String {
        localizedScreenImageNames[languageCode] ?? screenImageName
    }

    func hasLocalizedScreenOverride(for languageCode: String) -> Bool {
        localizedScreenImages[languageCode] != nil
    }

    /// Returns a lightweight copy resolved for a specific locale (for rendering / export).
    func resolved(for languageCode: String) -> StoreSlide {
        var s = self
        let c = copy(for: languageCode)
        s.eyebrow = c.eyebrow
        s.headline = c.headline
        s.subtitle = c.subtitle
        if let locImg = localizedScreenImages[languageCode] {
            s.screenImage = locImg
        }
        if let locName = localizedScreenImageNames[languageCode] {
            s.screenImageName = locName
        }
        return s
    }
}

@Observable
@MainActor
final class StoreProjectState {
    var slides: [StoreSlide]
    var selectedSlideID: UUID
    var activeTheme: StoreDesignTheme = .swissEditorial
    var targetStore: StorePlatformPreset = .appStore69
    var selectedExportTargets: Set<StorePlatformPreset> = [.appStore69, .googlePlayPhone]
    var exportPrefix: String = "MiApp"
    var includePrefixInFilenames: Bool = true

    // Multi-language project support
    var languages: [StoreLanguage] = [.spanish]
    var activeLanguageCode: String = StoreLanguage.spanish.code
    var selectedExportLanguages: Set<String> = [StoreLanguage.spanish.code]

    /// Cached transparent, tightly-cropped 3D renders keyed by "<slideID>_<langCode>".
    var cachedDeviceRenders: [String: CGImage] = [:]
    var cachedRenderRevisions: [String: Int] = [:]

    var showBatchExportSheet: Bool = false
    var statusMessage: String?

    init() {
        let initial = Self.buildThemeSlides(.swissEditorial, device: .iphone16Pro)
        self.slides = initial
        self.selectedSlideID = initial[0].id
    }

    var defaultLanguageCode: String {
        languages.first?.code ?? "es"
    }

    var activeLanguage: StoreLanguage {
        languages.first(where: { $0.code == activeLanguageCode }) ?? languages.first ?? .spanish
    }

    var selectedIndex: Int {
        slides.firstIndex(where: { $0.id == selectedSlideID }) ?? 0
    }

    var selectedSlide: StoreSlide {
        get { slides[selectedIndex] }
        set { slides[selectedIndex] = newValue }
    }

    func renderCacheKey(for slideID: UUID, languageCode: String? = nil) -> String {
        let lang = languageCode ?? activeLanguageCode
        let slide = slides.first(where: { $0.id == slideID })
        let effectiveLang = (slide?.hasLocalizedScreenOverride(for: lang) == true) ? lang : "base"
        return "\(slideID.uuidString)_\(effectiveLang)"
    }

    func updateSelectedSlide(mark3DDirty: Bool = false, _ mutate: (inout StoreSlide) -> Void) {
        let idx = selectedIndex
        mutate(&slides[idx])
        slides[idx].visualRevision += 1
        if mark3DDirty {
            slides[idx].renderRevision += 1
        }
    }

    func updateSelectedCopy(_ mutate: (inout LocalizedSlideCopy) -> Void) {
        let lang = activeLanguageCode
        let isDefault = (lang == defaultLanguageCode)
        updateSelectedSlide { slide in
            var copy = slide.copy(for: lang)
            mutate(&copy)
            slide.setCopy(copy, for: lang, isDefaultLanguage: isDefault)
        }
    }

    // MARK: - Multi-Language Management

    func addLanguage(_ language: StoreLanguage) {
        guard !languages.contains(where: { $0.code == language.code }) else {
            activeLanguageCode = language.code
            return
        }
        languages.append(language)
        selectedExportLanguages.insert(language.code)
        // Seed new language copy from default language so the user can edit/translate immediately
        let sourceCode = defaultLanguageCode
        for i in slides.indices {
            if slides[i].localizedCopy[language.code] == nil {
                slides[i].localizedCopy[language.code] = slides[i].copy(for: sourceCode)
            }
            slides[i].visualRevision += 1
        }
        activeLanguageCode = language.code
        statusMessage = "Idioma añadido: \(language.name) (\(language.badgeLabel))"
    }

    func removeLanguage(code: String) {
        guard languages.count > 1, code != defaultLanguageCode else { return }
        languages.removeAll { $0.code == code }
        selectedExportLanguages.remove(code)
        for i in slides.indices {
            slides[i].localizedCopy.removeValue(forKey: code)
            slides[i].localizedScreenImages.removeValue(forKey: code)
            slides[i].localizedScreenImageNames.removeValue(forKey: code)
            slides[i].visualRevision += 1
        }
        if activeLanguageCode == code {
            activeLanguageCode = defaultLanguageCode
        }
        statusMessage = "Idioma eliminado: \(code.uppercased())"
    }

    func clearLocalizedScreenOverrideForSelectedSlide() {
        let lang = activeLanguageCode
        guard lang != defaultLanguageCode else { return }
        updateSelectedSlide(mark3DDirty: true) { slide in
            slide.localizedScreenImages.removeValue(forKey: lang)
            slide.localizedScreenImageNames.removeValue(forKey: lang)
        }
        statusMessage = "Usando captura base en \(lang.uppercased())"
    }

    /// Applies an entire AppMockUp-inspired editorial theme across all slides while preserving user screenshots & copy.
    func applyTheme(_ theme: StoreDesignTheme) {
        activeTheme = theme
        let templates = Self.themeVisuals(for: theme, count: slides.count)
        for i in slides.indices {
            let v = templates[i % templates.count]
            slides[i].fontFamily = v.font
            slides[i].textAlignment = v.alignment
            slides[i].useGradient = v.useGradient
            slides[i].backgroundColor1 = v.bg1
            slides[i].backgroundColor2 = v.bg2
            slides[i].textColor = v.text
            slides[i].accentColor = v.accent
            slides[i].backdropMotif = v.motif
            slides[i].clayColor = v.clayColor
            slides[i].layout = v.layout
            slides[i].cameraPose = v.pose
            slides[i].visualRevision += 1
            if slides[i].frameStyle != .flat2D {
                slides[i].renderRevision += 1
            }
        }
        statusMessage = "Tema aplicado: \(theme.title)"
    }

    /// Applies a StoreTemplate either preserving user copy/screenshots (style-only) or loading its full slide deck.
    func applyTemplate(_ template: StoreTemplate, replaceSlides: Bool) {
        if replaceSlides {
            let built = template.buildSlides(defaultLanguageCode: defaultLanguageCode)
            guard !built.isEmpty else { return }
            slides = built
            selectedSlideID = built[0].id
            cachedDeviceRenders.removeAll()
            cachedRenderRevisions.removeAll()
            statusMessage = "Plantilla cargada: \(template.name)"
        } else {
            guard !template.slideBlueprints.isEmpty else { return }
            for i in slides.indices {
                let bp = template.slideBlueprints[i % template.slideBlueprints.count]
                slides[i].layout = bp.layout
                slides[i].textAlignment = bp.textAlignment
                slides[i].fontFamily = bp.fontFamily
                slides[i].headlineScale = bp.headlineScale
                slides[i].useGradient = bp.useGradient
                slides[i].backgroundColor1 = bp.backgroundColor1
                slides[i].backgroundColor2 = bp.backgroundColor2
                slides[i].textColor = bp.textColor
                slides[i].accentColor = bp.accentColor
                slides[i].backdropMotif = bp.backdropMotif
                slides[i].clayColor = bp.clayColor
                slides[i].cameraPose = bp.cameraPose
                slides[i].deviceScale = bp.deviceScale
                slides[i].deviceOffsetX = bp.deviceOffsetX
                slides[i].deviceOffsetY = bp.deviceOffsetY
                slides[i].visualRevision += 1
                if slides[i].frameStyle != .flat2D {
                    slides[i].renderRevision += 1
                }
            }
            statusMessage = "Estilo de plantilla aplicado: \(template.name)"
        }
    }

    func addSlide() {
        let base = selectedSlide
        let defaultHeadline = "Nueva pantalla\ncon *claridad*"
        let defaultSub = "Arrastra aquí tu captura para actualizar el diseño."
        var locCopy: [String: LocalizedSlideCopy] = [:]
        for lang in languages {
            locCopy[lang.code] = LocalizedSlideCopy(eyebrow: "", headline: defaultHeadline, subtitle: defaultSub)
        }
        let newSlide = StoreSlide(
            id: UUID(),
            eyebrow: "",
            headline: defaultHeadline,
            subtitle: defaultSub,
            localizedCopy: locCopy,
            layout: base.layout,
            textAlignment: base.textAlignment,
            fontFamily: base.fontFamily,
            headlineScale: base.headlineScale,
            useGradient: base.useGradient,
            backgroundColor1: base.backgroundColor1,
            backgroundColor2: base.backgroundColor2,
            textColor: base.textColor,
            accentColor: base.accentColor,
            backdropMotif: base.backdropMotif,
            frameStyle: .flat2D,
            clayColor: base.clayColor,
            deviceSpec: base.deviceSpec,
            finish: base.finish,
            cameraPose: base.cameraPose,
            deviceScale: base.deviceScale,
            deviceOffsetX: 0,
            deviceOffsetY: 0,
            showShadow: base.showShadow,
            glassReflection: base.glassReflection,
            glassReflectionStrength: base.glassReflectionStrength,
            lightingPreset: base.lightingPreset,
            lightIntensity: base.lightIntensity,
            screenContentMode: base.screenContentMode,
            screenImage: ScreenTextureProvider.makeSampleScreenImage(for: base.deviceSpec),
            screenImageName: "Pantalla de ejemplo \(slides.count + 1)"
        )
        slides.append(newSlide)
        selectedSlideID = newSlide.id
        statusMessage = "Slide \(slides.count) añadido"
    }

    func duplicateSelectedSlide() {
        let src = selectedSlide
        let copy = StoreSlide(
            id: UUID(),
            eyebrow: src.eyebrow,
            headline: src.headline,
            subtitle: src.subtitle,
            localizedCopy: src.localizedCopy,
            layout: src.layout,
            textAlignment: src.textAlignment,
            fontFamily: src.fontFamily,
            headlineScale: src.headlineScale,
            useGradient: src.useGradient,
            backgroundColor1: src.backgroundColor1,
            backgroundColor2: src.backgroundColor2,
            textColor: src.textColor,
            accentColor: src.accentColor,
            backdropMotif: src.backdropMotif,
            frameStyle: src.frameStyle,
            clayColor: src.clayColor,
            deviceSpec: src.deviceSpec,
            finish: src.finish,
            cameraPose: src.cameraPose,
            deviceScale: src.deviceScale,
            deviceOffsetX: src.deviceOffsetX,
            deviceOffsetY: src.deviceOffsetY,
            showShadow: src.showShadow,
            glassReflection: src.glassReflection,
            glassReflectionStrength: src.glassReflectionStrength,
            lightingPreset: src.lightingPreset,
            lightIntensity: src.lightIntensity,
            screenContentMode: src.screenContentMode,
            screenImage: src.screenImage,
            screenImageName: src.screenImageName,
            localizedScreenImages: src.localizedScreenImages,
            localizedScreenImageNames: src.localizedScreenImageNames
        )
        let insertAt = selectedIndex + 1
        slides.insert(copy, at: insertAt)
        selectedSlideID = copy.id
        statusMessage = "Slide duplicado"
    }

    func deleteSlide(id: UUID) {
        guard slides.count > 1, let idx = slides.firstIndex(where: { $0.id == id }) else { return }
        slides.remove(at: idx)
        let prefix = id.uuidString
        cachedDeviceRenders = cachedDeviceRenders.filter { !$0.key.hasPrefix(prefix) }
        cachedRenderRevisions = cachedRenderRevisions.filter { !$0.key.hasPrefix(prefix) }
        selectedSlideID = slides[min(idx, slides.count - 1)].id
    }

    func moveSelectedSlide(offset: Int) {
        let idx = selectedIndex
        let dest = idx + offset
        guard dest >= 0, dest < slides.count else { return }
        slides.swapAt(idx, dest)
    }

    func applyStyleToAllSlides() {
        let src = selectedSlide
        for i in slides.indices {
            slides[i].useGradient = src.useGradient
            slides[i].backgroundColor1 = src.backgroundColor1
            slides[i].backgroundColor2 = src.backgroundColor2
            slides[i].textColor = src.textColor
            slides[i].accentColor = src.accentColor
            slides[i].backdropMotif = src.backdropMotif
            slides[i].fontFamily = src.fontFamily
            slides[i].textAlignment = src.textAlignment
            slides[i].headlineScale = src.headlineScale
            slides[i].visualRevision += 1
        }
        statusMessage = "Estilo aplicado a los \(slides.count) slides"
    }

    func applyDeviceToAllSlides() {
        let src = selectedSlide
        for i in slides.indices {
            slides[i].frameStyle = src.frameStyle
            slides[i].clayColor = src.clayColor
            slides[i].deviceSpec = src.deviceSpec
            slides[i].finish = src.finish
            slides[i].lightingPreset = src.lightingPreset
            slides[i].lightIntensity = src.lightIntensity
            slides[i].glassReflection = src.glassReflection
            slides[i].glassReflectionStrength = src.glassReflectionStrength
            slides[i].showShadow = src.showShadow
            if slides[i].screenImageName.hasPrefix("Pantalla de ejemplo") {
                slides[i].screenImage = ScreenTextureProvider.makeSampleScreenImage(for: src.deviceSpec)
            }
            slides[i].visualRevision += 1
            slides[i].renderRevision += 1
        }
        statusMessage = "\(src.deviceSpec.name) (\(src.frameStyle.title)) aplicado a todos"
    }

    func setScreenImage(_ image: CGImage, name: String, forSlideID id: UUID? = nil) {
        let targetID = id ?? selectedSlideID
        guard let idx = slides.firstIndex(where: { $0.id == targetID }) else { return }

        if activeLanguageCode == defaultLanguageCode {
            slides[idx].screenImage = image
            slides[idx].screenImageName = name
        } else {
            slides[idx].localizedScreenImages[activeLanguageCode] = image
            slides[idx].localizedScreenImageNames[activeLanguageCode] = name
        }
        slides[idx].visualRevision += 1
        slides[idx].renderRevision += 1
        let langTag = languages.count > 1 ? " [\(activeLanguageCode.uppercased())]" : ""
        statusMessage = "Captura aplicada al slide \(idx + 1)\(langTag): \(name)"
    }

    // MARK: - Editorial Theme Blueprints

    private struct SlideVisual {
        let font: StoreFontFamily
        let alignment: SlideTextAlignment
        let useGradient: Bool
        let bg1: RGBAColor
        let bg2: RGBAColor
        let text: RGBAColor
        let accent: RGBAColor
        let motif: StoreBackdropMotif
        let frameStyle: StoreDeviceFrameStyle
        let clayColor: RGBAColor
        let layout: SlideLayoutTemplate
        let pose: CameraPose
    }

    private static func themeVisuals(for theme: StoreDesignTheme, count: Int) -> [SlideVisual] {
        let poseFront = CameraPose(yaw: 0, pitch: 0, roll: 0, distance: 0.44, fov: 28)
        let poseLeft = CameraPose(yaw: -16, pitch: 4, roll: 0, distance: 0.45, fov: 28)
        let poseRight = CameraPose(yaw: 16, pitch: 4, roll: 0, distance: 0.45, fov: 28)
        let poseTilt = CameraPose(yaw: -14, pitch: 6, roll: 5, distance: 0.46, fov: 28)

        let whiteClay = RGBAColor(r: 0.96, g: 0.96, b: 0.97, a: 1)
        let darkClay = RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1)

        switch theme {
        case .swissEditorial:
            return [
                SlideVisual(
                    font: .helveticaNeue, alignment: .leading, useGradient: false,
                    bg1: RGBAColor(r: 0.96, g: 0.95, b: 0.93, a: 1), bg2: RGBAColor(r: 0.96, g: 0.95, b: 0.93, a: 1),
                    text: RGBAColor(r: 0.08, g: 0.08, b: 0.09, a: 1), accent: RGBAColor(r: 0.88, g: 0.27, b: 0.17, a: 1),
                    motif: .softArch, frameStyle: .flat2D, clayColor: darkClay, layout: .topTextBottomDevice, pose: poseFront
                ),
                SlideVisual(
                    font: .helveticaNeue, alignment: .leading, useGradient: false,
                    bg1: RGBAColor(r: 0.09, g: 0.095, b: 0.11, a: 1), bg2: RGBAColor(r: 0.09, g: 0.095, b: 0.11, a: 1),
                    text: RGBAColor(r: 0.97, g: 0.96, b: 0.94, a: 1), accent: RGBAColor(r: 0.95, g: 0.42, b: 0.25, a: 1),
                    motif: .dotGrid, frameStyle: .flat2D, clayColor: darkClay, layout: .topTextBottomDevice, pose: poseLeft
                ),
                SlideVisual(
                    font: .helveticaNeue, alignment: .leading, useGradient: false,
                    bg1: RGBAColor(r: 0.93, g: 0.95, b: 0.93, a: 1), bg2: RGBAColor(r: 0.93, g: 0.95, b: 0.93, a: 1),
                    text: RGBAColor(r: 0.07, g: 0.14, b: 0.11, a: 1), accent: RGBAColor(r: 0.08, g: 0.52, b: 0.36, a: 1),
                    motif: .none, frameStyle: .flat2D, clayColor: darkClay, layout: .bottomTextTopDevice, pose: poseFront
                ),
                SlideVisual(
                    font: .helveticaNeue, alignment: .center, useGradient: false,
                    bg1: RGBAColor(r: 0.96, g: 0.95, b: 0.93, a: 1), bg2: RGBAColor(r: 0.96, g: 0.95, b: 0.93, a: 1),
                    text: RGBAColor(r: 0.08, g: 0.08, b: 0.09, a: 1), accent: RGBAColor(r: 0.14, g: 0.38, b: 0.92, a: 1),
                    motif: .softArch, frameStyle: .flat2D, clayColor: darkClay, layout: .heroCenter, pose: poseRight
                )
            ]

        case .vividConsumer:
            return [
                SlideVisual(
                    font: .sfProRounded, alignment: .center, useGradient: false,
                    bg1: RGBAColor(r: 0.12, g: 0.30, b: 0.98, a: 1), bg2: RGBAColor(r: 0.12, g: 0.30, b: 0.98, a: 1),
                    text: RGBAColor(r: 1, g: 1, b: 1, a: 1), accent: RGBAColor(r: 1.0, g: 0.85, b: 0.25, a: 1),
                    motif: .boldCircle, frameStyle: .flat2D, clayColor: whiteClay, layout: .topTextBottomDevice, pose: poseLeft
                ),
                SlideVisual(
                    font: .sfProRounded, alignment: .center, useGradient: false,
                    bg1: RGBAColor(r: 0.99, g: 0.34, b: 0.22, a: 1), bg2: RGBAColor(r: 0.99, g: 0.34, b: 0.22, a: 1),
                    text: RGBAColor(r: 1, g: 1, b: 1, a: 1), accent: RGBAColor(r: 1.0, g: 0.94, b: 0.68, a: 1),
                    motif: .boldCircle, frameStyle: .flat2D, clayColor: whiteClay, layout: .topTextBottomDevice, pose: poseRight
                ),
                SlideVisual(
                    font: .sfProRounded, alignment: .center, useGradient: false,
                    bg1: RGBAColor(r: 0.04, g: 0.48, b: 0.36, a: 1), bg2: RGBAColor(r: 0.04, g: 0.48, b: 0.36, a: 1),
                    text: RGBAColor(r: 1, g: 1, b: 1, a: 1), accent: RGBAColor(r: 0.65, g: 0.98, b: 0.72, a: 1),
                    motif: .boldCircle, frameStyle: .flat2D, clayColor: whiteClay, layout: .bottomTextTopDevice, pose: poseTilt
                ),
                SlideVisual(
                    font: .sfProRounded, alignment: .center, useGradient: false,
                    bg1: RGBAColor(r: 0.98, g: 0.80, b: 0.22, a: 1), bg2: RGBAColor(r: 0.98, g: 0.80, b: 0.22, a: 1),
                    text: RGBAColor(r: 0.08, g: 0.08, b: 0.10, a: 1), accent: RGBAColor(r: 0.12, g: 0.26, b: 0.86, a: 1),
                    motif: .boldCircle, frameStyle: .flat2D, clayColor: darkClay, layout: .heroCenter, pose: poseFront
                )
            ]

        case .fintechSerif:
            return [
                SlideVisual(
                    font: .newYorkSerif, alignment: .center, useGradient: false,
                    bg1: RGBAColor(r: 0.92, g: 0.94, b: 0.93, a: 1), bg2: RGBAColor(r: 0.92, g: 0.94, b: 0.93, a: 1),
                    text: RGBAColor(r: 0.06, g: 0.16, b: 0.14, a: 1), accent: RGBAColor(r: 0.07, g: 0.46, b: 0.36, a: 1),
                    motif: .softArch, frameStyle: .flat2D, clayColor: darkClay, layout: .topTextBottomDevice, pose: poseFront
                ),
                SlideVisual(
                    font: .newYorkSerif, alignment: .center, useGradient: false,
                    bg1: RGBAColor(r: 0.95, g: 0.93, b: 0.90, a: 1), bg2: RGBAColor(r: 0.95, g: 0.93, b: 0.90, a: 1),
                    text: RGBAColor(r: 0.13, g: 0.10, b: 0.08, a: 1), accent: RGBAColor(r: 0.72, g: 0.36, b: 0.14, a: 1),
                    motif: .softArch, frameStyle: .flat2D, clayColor: darkClay, layout: .topTextBottomDevice, pose: poseLeft
                ),
                SlideVisual(
                    font: .newYorkSerif, alignment: .center, useGradient: false,
                    bg1: RGBAColor(r: 0.91, g: 0.93, b: 0.97, a: 1), bg2: RGBAColor(r: 0.91, g: 0.93, b: 0.97, a: 1),
                    text: RGBAColor(r: 0.07, g: 0.11, b: 0.22, a: 1), accent: RGBAColor(r: 0.14, g: 0.36, b: 0.86, a: 1),
                    motif: .softArch, frameStyle: .flat2D, clayColor: darkClay, layout: .bottomTextTopDevice, pose: poseFront
                ),
                SlideVisual(
                    font: .newYorkSerif, alignment: .center, useGradient: false,
                    bg1: RGBAColor(r: 0.06, g: 0.17, b: 0.15, a: 1), bg2: RGBAColor(r: 0.06, g: 0.17, b: 0.15, a: 1),
                    text: RGBAColor(r: 0.96, g: 0.95, b: 0.92, a: 1), accent: RGBAColor(r: 0.56, g: 0.88, b: 0.68, a: 1),
                    motif: .softArch, frameStyle: .flat2D, clayColor: darkClay, layout: .heroCenter, pose: poseRight
                )
            ]

        case .darkHardware:
            return [
                SlideVisual(
                    font: .sfProDisplay, alignment: .leading, useGradient: false,
                    bg1: RGBAColor(r: 0.065, g: 0.07, b: 0.085, a: 1), bg2: RGBAColor(r: 0.065, g: 0.07, b: 0.085, a: 1),
                    text: RGBAColor(r: 0.97, g: 0.97, b: 0.98, a: 1), accent: RGBAColor(r: 0.72, g: 0.97, b: 0.24, a: 1),
                    motif: .dotGrid, frameStyle: .flat2D, clayColor: darkClay, layout: .topTextBottomDevice, pose: poseLeft
                ),
                SlideVisual(
                    font: .sfProDisplay, alignment: .leading, useGradient: false,
                    bg1: RGBAColor(r: 0.065, g: 0.07, b: 0.085, a: 1), bg2: RGBAColor(r: 0.065, g: 0.07, b: 0.085, a: 1),
                    text: RGBAColor(r: 0.97, g: 0.97, b: 0.98, a: 1), accent: RGBAColor(r: 0.36, g: 0.78, b: 1.0, a: 1),
                    motif: .dotGrid, frameStyle: .flat2D, clayColor: darkClay, layout: .topTextBottomDevice, pose: poseRight
                ),
                SlideVisual(
                    font: .sfProDisplay, alignment: .leading, useGradient: false,
                    bg1: RGBAColor(r: 0.065, g: 0.07, b: 0.085, a: 1), bg2: RGBAColor(r: 0.065, g: 0.07, b: 0.085, a: 1),
                    text: RGBAColor(r: 0.97, g: 0.97, b: 0.98, a: 1), accent: RGBAColor(r: 1.0, g: 0.68, b: 0.24, a: 1),
                    motif: .dotGrid, frameStyle: .flat2D, clayColor: darkClay, layout: .bottomTextTopDevice, pose: poseTilt
                ),
                SlideVisual(
                    font: .sfProDisplay, alignment: .center, useGradient: false,
                    bg1: RGBAColor(r: 0.065, g: 0.07, b: 0.085, a: 1), bg2: RGBAColor(r: 0.065, g: 0.07, b: 0.085, a: 1),
                    text: RGBAColor(r: 0.97, g: 0.97, b: 0.98, a: 1), accent: RGBAColor(r: 0.72, g: 0.97, b: 0.24, a: 1),
                    motif: .dotGrid, frameStyle: .flat2D, clayColor: darkClay, layout: .heroCenter, pose: poseFront
                )
            ]

        case .panoramicFlow:
            return [
                SlideVisual(
                    font: .avenirNext, alignment: .center, useGradient: false,
                    bg1: RGBAColor(r: 0.96, g: 0.97, b: 0.99, a: 1), bg2: RGBAColor(r: 0.96, g: 0.97, b: 0.99, a: 1),
                    text: RGBAColor(r: 0.08, g: 0.10, b: 0.16, a: 1), accent: RGBAColor(r: 0.16, g: 0.40, b: 0.96, a: 1),
                    motif: .panoramicWave, frameStyle: .flat2D, clayColor: darkClay, layout: .topTextBottomDevice, pose: poseLeft
                ),
                SlideVisual(
                    font: .avenirNext, alignment: .center, useGradient: false,
                    bg1: RGBAColor(r: 0.96, g: 0.97, b: 0.99, a: 1), bg2: RGBAColor(r: 0.96, g: 0.97, b: 0.99, a: 1),
                    text: RGBAColor(r: 0.08, g: 0.10, b: 0.16, a: 1), accent: RGBAColor(r: 0.16, g: 0.40, b: 0.96, a: 1),
                    motif: .panoramicWave, frameStyle: .flat2D, clayColor: darkClay, layout: .bottomTextTopDevice, pose: poseRight
                ),
                SlideVisual(
                    font: .avenirNext, alignment: .center, useGradient: false,
                    bg1: RGBAColor(r: 0.96, g: 0.97, b: 0.99, a: 1), bg2: RGBAColor(r: 0.96, g: 0.97, b: 0.99, a: 1),
                    text: RGBAColor(r: 0.08, g: 0.10, b: 0.16, a: 1), accent: RGBAColor(r: 0.16, g: 0.40, b: 0.96, a: 1),
                    motif: .panoramicWave, frameStyle: .flat2D, clayColor: darkClay, layout: .topTextBottomDevice, pose: poseTilt
                ),
                SlideVisual(
                    font: .avenirNext, alignment: .center, useGradient: false,
                    bg1: RGBAColor(r: 0.96, g: 0.97, b: 0.99, a: 1), bg2: RGBAColor(r: 0.96, g: 0.97, b: 0.99, a: 1),
                    text: RGBAColor(r: 0.08, g: 0.10, b: 0.16, a: 1), accent: RGBAColor(r: 0.16, g: 0.40, b: 0.96, a: 1),
                    motif: .panoramicWave, frameStyle: .flat2D, clayColor: darkClay, layout: .heroCenter, pose: poseFront
                )
            ]
        }
    }

    static func buildThemeSlides(_ theme: StoreDesignTheme, device: DeviceSpec) -> [StoreSlide] {
        let visuals = themeVisuals(for: theme, count: 4)
        let copy: [(String, String)] = [
            ("Tu rutina diaria,\nbajo *control*", "Simple, clara y diseñada para enfocarte en lo importante."),
            ("Métricas *reales*\nen un segundo", "Sigue tu progreso sin tablas complicadas ni ruido visual."),
            ("Listo en iPhone\ny *Android*", "Tu experiencia sincronizada al instante donde vayas."),
            ("Privacidad *total*\ndesde el inicio", "Rápido, ligero y siempre bajo tus propias reglas.")
        ]

        let finishes: [DeviceFinish] = [.naturalTitanium, .blackTitanium, .desertTitanium, .naturalTitanium]
        let sample = ScreenTextureProvider.makeSampleScreenImage(for: device)

        return (0..<4).map { idx in
            let v = visuals[idx]
            let loc = LocalizedSlideCopy(eyebrow: "", headline: copy[idx].0, subtitle: copy[idx].1)
            return StoreSlide(
                id: UUID(),
                eyebrow: "",
                headline: copy[idx].0,
                subtitle: copy[idx].1,
                localizedCopy: [StoreLanguage.spanish.code: loc],
                layout: v.layout,
                textAlignment: v.alignment,
                fontFamily: v.font,
                headlineScale: 1.0,
                useGradient: v.useGradient,
                backgroundColor1: v.bg1,
                backgroundColor2: v.bg2,
                textColor: v.text,
                accentColor: v.accent,
                backdropMotif: v.motif,
                frameStyle: v.frameStyle,
                clayColor: v.clayColor,
                deviceSpec: device,
                finish: finishes[idx % finishes.count],
                cameraPose: v.pose,
                deviceScale: 1.0,
                deviceOffsetX: 0,
                deviceOffsetY: 0,
                showShadow: true,
                glassReflection: true,
                glassReflectionStrength: 0.60,
                lightingPreset: .studioSoft,
                lightIntensity: 1.0,
                screenContentMode: .fill,
                screenImage: sample,
                screenImageName: "Pantalla de ejemplo \(idx + 1)"
            )
        }
    }
}
