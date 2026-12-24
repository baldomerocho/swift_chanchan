import Foundation
import Observation

/// Reusable Store Screenshot template (1 built-in flagship template for now + user-saved custom templates).
struct StoreTemplate: Identifiable, Codable, Sendable {
    struct SlideBlueprint: Codable, Sendable {
        var eyebrow: String
        var headline: String
        var subtitle: String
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
        var deviceID: String
        var finishID: String
        var cameraPose: CameraPose
        var deviceScale: Double
        var deviceOffsetX: Double
        var deviceOffsetY: Double
    }

    let id: String
    var name: String
    var category: String
    var summary: String
    var isBuiltIn: Bool
    var slideBlueprints: [SlideBlueprint]

    @MainActor
    func buildSlides(defaultLanguageCode: String) -> [StoreSlide] {
        return slideBlueprints.enumerated().map { idx, bp in
            let dev = DeviceSpec.catalog.first(where: { $0.id == bp.deviceID }) ?? .iphone16Pro
            let fin = dev.finishes.first(where: { $0.id == bp.finishID }) ?? dev.finishes[0]
            let loc = LocalizedSlideCopy(eyebrow: bp.eyebrow, headline: bp.headline, subtitle: bp.subtitle)
            return StoreSlide(
                id: UUID(),
                eyebrow: bp.eyebrow,
                headline: bp.headline,
                subtitle: bp.subtitle,
                localizedCopy: [defaultLanguageCode: loc],
                layout: bp.layout,
                textAlignment: bp.textAlignment,
                fontFamily: bp.fontFamily,
                headlineScale: bp.headlineScale,
                useGradient: bp.useGradient,
                backgroundColor1: bp.backgroundColor1,
                backgroundColor2: bp.backgroundColor2,
                textColor: bp.textColor,
                accentColor: bp.accentColor,
                backdropMotif: bp.backdropMotif,
                frameStyle: bp.frameStyle,
                clayColor: bp.clayColor,
                deviceSpec: dev,
                finish: fin,
                cameraPose: bp.cameraPose,
                deviceScale: bp.deviceScale,
                deviceOffsetX: bp.deviceOffsetX,
                deviceOffsetY: bp.deviceOffsetY,
                showShadow: true,
                glassReflection: true,
                glassReflectionStrength: 0.60,
                lightingPreset: .studioSoft,
                lightIntensity: 1.0,
                screenContentMode: .fill,
                screenImage: ScreenTextureProvider.makeSampleScreenImage(for: dev),
                screenImageName: "Pantalla de ejemplo \(idx + 1)"
            )
        }
    }

    /// Initial flagship template (as requested: start cleanly with 1 curated template + extensible gallery).
    static let editorialSwissLaunch = StoreTemplate(
        id: "builtin-editorial-swiss-launch",
        name: "Editorial Suizo — Lanzamiento",
        category: "Productividad & Utilidades",
        summary: "4 slides con ritmo claro/oscuro, tipografía suiza Helvetica Neue, acentos en color y marco 2D ultra-rápido (con opción 3D bajo demanda).",
        isBuiltIn: true,
        slideBlueprints: [
            SlideBlueprint(
                eyebrow: "",
                headline: "Tu rutina diaria,\nbajo *control*",
                subtitle: "Simple, clara y diseñada para enfocarte en lo importante.",
                layout: .topTextBottomDevice,
                textAlignment: .leading,
                fontFamily: .helveticaNeue,
                headlineScale: 1.0,
                useGradient: false,
                backgroundColor1: RGBAColor(r: 0.96, g: 0.95, b: 0.93, a: 1),
                backgroundColor2: RGBAColor(r: 0.96, g: 0.95, b: 0.93, a: 1),
                textColor: RGBAColor(r: 0.08, g: 0.08, b: 0.09, a: 1),
                accentColor: RGBAColor(r: 0.88, g: 0.27, b: 0.17, a: 1),
                backdropMotif: .softArch,
                frameStyle: .flat2D,
                clayColor: RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1),
                deviceID: DeviceSpec.iphone16Pro.id,
                finishID: DeviceFinish.naturalTitanium.id,
                cameraPose: CameraPose(yaw: 0, pitch: 0, roll: 0, distance: 0.45, fov: 28),
                deviceScale: 1.0,
                deviceOffsetX: 0,
                deviceOffsetY: 0
            ),
            SlideBlueprint(
                eyebrow: "",
                headline: "Métricas *reales*\nen un segundo",
                subtitle: "Visualiza tu avance sin tablas complicadas ni ruido.",
                layout: .topTextBottomDevice,
                textAlignment: .leading,
                fontFamily: .helveticaNeue,
                headlineScale: 1.0,
                useGradient: false,
                backgroundColor1: RGBAColor(r: 0.08, g: 0.085, b: 0.10, a: 1),
                backgroundColor2: RGBAColor(r: 0.08, g: 0.085, b: 0.10, a: 1),
                textColor: RGBAColor(r: 0.97, g: 0.96, b: 0.94, a: 1),
                accentColor: RGBAColor(r: 0.95, g: 0.42, b: 0.25, a: 1),
                backdropMotif: .dotGrid,
                frameStyle: .flat2D,
                clayColor: RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1),
                deviceID: DeviceSpec.iphone16Pro.id,
                finishID: DeviceFinish.blackTitanium.id,
                cameraPose: CameraPose(yaw: -16, pitch: 4, roll: 0, distance: 0.46, fov: 28),
                deviceScale: 1.0,
                deviceOffsetX: 0,
                deviceOffsetY: 0
            ),
            SlideBlueprint(
                eyebrow: "",
                headline: "Listo en iPhone\ny *Android*",
                subtitle: "Sincronizado al instante entre todos tus dispositivos.",
                layout: .bottomTextTopDevice,
                textAlignment: .leading,
                fontFamily: .helveticaNeue,
                headlineScale: 1.0,
                useGradient: false,
                backgroundColor1: RGBAColor(r: 0.92, g: 0.95, b: 0.93, a: 1),
                backgroundColor2: RGBAColor(r: 0.92, g: 0.95, b: 0.93, a: 1),
                textColor: RGBAColor(r: 0.06, g: 0.15, b: 0.12, a: 1),
                accentColor: RGBAColor(r: 0.07, g: 0.50, b: 0.35, a: 1),
                backdropMotif: .none,
                frameStyle: .flat2D,
                clayColor: RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1),
                deviceID: DeviceSpec.pixel9Pro.id,
                finishID: DeviceFinish.obsidian.id,
                cameraPose: CameraPose(yaw: 0, pitch: 0, roll: 0, distance: 0.45, fov: 28),
                deviceScale: 1.0,
                deviceOffsetX: 0,
                deviceOffsetY: 0
            ),
            SlideBlueprint(
                eyebrow: "",
                headline: "Privacidad *total*\ndesde el inicio",
                subtitle: "Rápido, ligero y siempre bajo tus propias reglas.",
                layout: .heroCenter,
                textAlignment: .center,
                fontFamily: .helveticaNeue,
                headlineScale: 1.0,
                useGradient: false,
                backgroundColor1: RGBAColor(r: 0.96, g: 0.95, b: 0.93, a: 1),
                backgroundColor2: RGBAColor(r: 0.96, g: 0.95, b: 0.93, a: 1),
                textColor: RGBAColor(r: 0.08, g: 0.08, b: 0.09, a: 1),
                accentColor: RGBAColor(r: 0.14, g: 0.38, b: 0.92, a: 1),
                backdropMotif: .softArch,
                frameStyle: .flat2D,
                clayColor: RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1),
                deviceID: DeviceSpec.iphone16Pro.id,
                finishID: DeviceFinish.naturalTitanium.id,
                cameraPose: CameraPose(yaw: 16, pitch: 4, roll: 0, distance: 0.46, fov: 28),
                deviceScale: 1.0,
                deviceOffsetX: 0,
                deviceOffsetY: 0
            )
        ]
    )

    static let fintechDarkPro = StoreTemplate(
        id: "builtin-fintech-dark-pro",
        name: "Fintech Oscuro — Carbono",
        category: "Finanzas & Banca",
        summary: "4 slides premium en obsidiana con tipografía serif New York, acentos esmeralda/oro y Marco 2D limpio.",
        isBuiltIn: true,
        slideBlueprints: [
            SlideBlueprint(eyebrow: "BANCA PRIVADA", headline: "Tu patrimonio,\nen *tiempo real*", subtitle: "Rinde más cada día sin comisiones ocultas.", layout: .topTextBottomDevice, textAlignment: .leading, fontFamily: .newYorkSerif, headlineScale: 1.0, useGradient: true, backgroundColor1: RGBAColor(r: 0.05, g: 0.06, b: 0.08, a: 1), backgroundColor2: RGBAColor(r: 0.08, g: 0.11, b: 0.14, a: 1), textColor: RGBAColor(r: 0.96, g: 0.96, b: 0.98, a: 1), accentColor: RGBAColor(r: 0.22, g: 0.82, b: 0.60, a: 1), backdropMotif: .dotGrid, frameStyle: .flat2D, clayColor: RGBAColor(r: 0.12, g: 0.13, b: 0.15, a: 1), deviceID: DeviceSpec.iphone16Pro.id, finishID: DeviceFinish.blackTitanium.id, cameraPose: CameraPreset.front.pose, deviceScale: 1.0, deviceOffsetX: 0, deviceOffsetY: 0),
            SlideBlueprint(eyebrow: "ANALÍTICA", headline: "Control *total*\nde tus gastos", subtitle: "Categorías automáticas y alertas inteligentes.", layout: .bottomTextTopDevice, textAlignment: .leading, fontFamily: .newYorkSerif, headlineScale: 1.0, useGradient: true, backgroundColor1: RGBAColor(r: 0.07, g: 0.07, b: 0.09, a: 1), backgroundColor2: RGBAColor(r: 0.12, g: 0.10, b: 0.08, a: 1), textColor: RGBAColor(r: 0.97, g: 0.95, b: 0.90, a: 1), accentColor: RGBAColor(r: 0.92, g: 0.72, b: 0.34, a: 1), backdropMotif: .softArch, frameStyle: .flat2D, clayColor: RGBAColor(r: 0.12, g: 0.13, b: 0.15, a: 1), deviceID: DeviceSpec.iphone16Pro.id, finishID: DeviceFinish.desertTitanium.id, cameraPose: CameraPreset.front.pose, deviceScale: 1.0, deviceOffsetX: 0, deviceOffsetY: 0),
            SlideBlueprint(eyebrow: "SEGURIDAD", headline: "Blindado con\n*cifrado* local", subtitle: "Autenticación biométrica y control total de tarjetas.", layout: .topTextBottomDevice, textAlignment: .center, fontFamily: .newYorkSerif, headlineScale: 1.0, useGradient: true, backgroundColor1: RGBAColor(r: 0.05, g: 0.08, b: 0.10, a: 1), backgroundColor2: RGBAColor(r: 0.06, g: 0.13, b: 0.14, a: 1), textColor: RGBAColor(r: 0.96, g: 0.98, b: 0.98, a: 1), accentColor: RGBAColor(r: 0.28, g: 0.86, b: 0.76, a: 1), backdropMotif: .boldCircle, frameStyle: .flat2D, clayColor: RGBAColor(r: 0.12, g: 0.13, b: 0.15, a: 1), deviceID: DeviceSpec.iphone16Pro.id, finishID: DeviceFinish.naturalTitanium.id, cameraPose: CameraPreset.front.pose, deviceScale: 1.0, deviceOffsetX: 0, deviceOffsetY: 0),
            SlideBlueprint(eyebrow: "GLOBAL", headline: "Paga en *todo*\nel mundo", subtitle: "Tipo de cambio interbancario al instante.", layout: .heroCenter, textAlignment: .center, fontFamily: .newYorkSerif, headlineScale: 1.0, useGradient: true, backgroundColor1: RGBAColor(r: 0.06, g: 0.06, b: 0.08, a: 1), backgroundColor2: RGBAColor(r: 0.10, g: 0.12, b: 0.18, a: 1), textColor: RGBAColor(r: 0.97, g: 0.97, b: 0.99, a: 1), accentColor: RGBAColor(r: 0.92, g: 0.72, b: 0.34, a: 1), backdropMotif: .none, frameStyle: .flat2D, clayColor: RGBAColor(r: 0.12, g: 0.13, b: 0.15, a: 1), deviceID: DeviceSpec.pixel9Pro.id, finishID: DeviceFinish.obsidian.id, cameraPose: CameraPreset.front.pose, deviceScale: 1.0, deviceOffsetX: 0, deviceOffsetY: 0)
        ]
    )

    static let vividSocialLaunch = StoreTemplate(
        id: "builtin-vivid-social-launch",
        name: "Color Vivo — Social",
        category: "Social & Lifestyle",
        summary: "4 slides vibrantes con SF Pro Rounded, fondos en cobalto, coral y violeta con círculos editoriales.",
        isBuiltIn: true,
        slideBlueprints: [
            SlideBlueprint(eyebrow: "CONECTA", headline: "Comparte tu\n*momento* hoy", subtitle: "Rápido, expresivo y diseñado para tu comunidad.", layout: .topTextBottomDevice, textAlignment: .center, fontFamily: .sfProRounded, headlineScale: 1.0, useGradient: true, backgroundColor1: RGBAColor(r: 0.18, g: 0.34, b: 0.95, a: 1), backgroundColor2: RGBAColor(r: 0.38, g: 0.22, b: 0.92, a: 1), textColor: RGBAColor(r: 1, g: 1, b: 1, a: 1), accentColor: RGBAColor(r: 1.0, g: 0.86, b: 0.32, a: 1), backdropMotif: .boldCircle, frameStyle: .flat2D, clayColor: RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1), deviceID: DeviceSpec.iphone16Pro.id, finishID: DeviceFinish.naturalTitanium.id, cameraPose: CameraPreset.front.pose, deviceScale: 1.0, deviceOffsetX: 0, deviceOffsetY: 0),
            SlideBlueprint(eyebrow: "DESCUBRE", headline: "Ideas *frescas*\ncada mañana", subtitle: "Sigue creadores y guarda lo que te inspira.", layout: .bottomTextTopDevice, textAlignment: .center, fontFamily: .sfProRounded, headlineScale: 1.0, useGradient: true, backgroundColor1: RGBAColor(r: 0.94, g: 0.32, b: 0.38, a: 1), backgroundColor2: RGBAColor(r: 0.96, g: 0.56, b: 0.26, a: 1), textColor: RGBAColor(r: 1, g: 1, b: 1, a: 1), accentColor: RGBAColor(r: 1.0, g: 0.96, b: 0.72, a: 1), backdropMotif: .softArch, frameStyle: .flat2D, clayColor: RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1), deviceID: DeviceSpec.iphone16Pro.id, finishID: DeviceFinish.blackTitanium.id, cameraPose: CameraPreset.front.pose, deviceScale: 1.0, deviceOffsetX: 0, deviceOffsetY: 0),
            SlideBlueprint(eyebrow: "CREA", headline: "Edita sin\n*límites*", subtitle: "Herramientas fluidas en la palma de tu mano.", layout: .topTextBottomDevice, textAlignment: .center, fontFamily: .sfProRounded, headlineScale: 1.0, useGradient: true, backgroundColor1: RGBAColor(r: 0.08, g: 0.62, b: 0.56, a: 1), backgroundColor2: RGBAColor(r: 0.14, g: 0.42, b: 0.84, a: 1), textColor: RGBAColor(r: 1, g: 1, b: 1, a: 1), accentColor: RGBAColor(r: 0.72, g: 1.0, b: 0.86, a: 1), backdropMotif: .boldCircle, frameStyle: .flat2D, clayColor: RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1), deviceID: DeviceSpec.pixel9Pro.id, finishID: DeviceFinish.porcelain.id, cameraPose: CameraPreset.front.pose, deviceScale: 1.0, deviceOffsetX: 0, deviceOffsetY: 0),
            SlideBlueprint(eyebrow: "LISTO", headline: "Empieza *gratis*\nahora mismo", subtitle: "Disponible en App Store y Google Play.", layout: .heroCenter, textAlignment: .center, fontFamily: .sfProRounded, headlineScale: 1.0, useGradient: true, backgroundColor1: RGBAColor(r: 0.46, g: 0.18, b: 0.84, a: 1), backgroundColor2: RGBAColor(r: 0.86, g: 0.24, b: 0.62, a: 1), textColor: RGBAColor(r: 1, g: 1, b: 1, a: 1), accentColor: RGBAColor(r: 1.0, g: 0.90, b: 0.44, a: 1), backdropMotif: .softArch, frameStyle: .flat2D, clayColor: RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1), deviceID: DeviceSpec.iphone16Pro.id, finishID: DeviceFinish.naturalTitanium.id, cameraPose: CameraPreset.front.pose, deviceScale: 1.0, deviceOffsetX: 0, deviceOffsetY: 0)
        ]
    )

    static let panoramicStoryFlow = StoreTemplate(
        id: "builtin-panoramic-story-flow",
        name: "Panorámico Continuo — Historia",
        category: "Narrativa Visual",
        summary: "4 slides conectados por una onda panorámica continua entre capturas, ideal para carriles de App Store.",
        isBuiltIn: true,
        slideBlueprints: [
            SlideBlueprint(eyebrow: "PASO 1", headline: "Todo en un\n*solo lugar*", subtitle: "Tu flujo diario conectado de principio a fin.", layout: .topTextBottomDevice, textAlignment: .leading, fontFamily: .sfProDisplay, headlineScale: 1.0, useGradient: true, backgroundColor1: RGBAColor(r: 0.95, g: 0.96, b: 0.99, a: 1), backgroundColor2: RGBAColor(r: 0.88, g: 0.92, b: 0.98, a: 1), textColor: RGBAColor(r: 0.08, g: 0.11, b: 0.20, a: 1), accentColor: RGBAColor(r: 0.24, g: 0.42, b: 0.96, a: 1), backdropMotif: .panoramicWave, frameStyle: .flat2D, clayColor: RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1), deviceID: DeviceSpec.iphone16Pro.id, finishID: DeviceFinish.naturalTitanium.id, cameraPose: CameraPreset.front.pose, deviceScale: 1.0, deviceOffsetX: 0, deviceOffsetY: 0),
            SlideBlueprint(eyebrow: "PASO 2", headline: "Organiza con\n*claridad*", subtitle: "Prioridades claras sin saturación visual.", layout: .topTextBottomDevice, textAlignment: .leading, fontFamily: .sfProDisplay, headlineScale: 1.0, useGradient: true, backgroundColor1: RGBAColor(r: 0.95, g: 0.96, b: 0.99, a: 1), backgroundColor2: RGBAColor(r: 0.88, g: 0.92, b: 0.98, a: 1), textColor: RGBAColor(r: 0.08, g: 0.11, b: 0.20, a: 1), accentColor: RGBAColor(r: 0.24, g: 0.42, b: 0.96, a: 1), backdropMotif: .panoramicWave, frameStyle: .flat2D, clayColor: RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1), deviceID: DeviceSpec.iphone16Pro.id, finishID: DeviceFinish.blackTitanium.id, cameraPose: CameraPreset.front.pose, deviceScale: 1.0, deviceOffsetX: 0, deviceOffsetY: 0),
            SlideBlueprint(eyebrow: "PASO 3", headline: "Automatiza lo\n*repetitivo*", subtitle: "Ahorra horas cada semana con un toque.", layout: .topTextBottomDevice, textAlignment: .leading, fontFamily: .sfProDisplay, headlineScale: 1.0, useGradient: true, backgroundColor1: RGBAColor(r: 0.95, g: 0.96, b: 0.99, a: 1), backgroundColor2: RGBAColor(r: 0.88, g: 0.92, b: 0.98, a: 1), textColor: RGBAColor(r: 0.08, g: 0.11, b: 0.20, a: 1), accentColor: RGBAColor(r: 0.24, g: 0.42, b: 0.96, a: 1), backdropMotif: .panoramicWave, frameStyle: .flat2D, clayColor: RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1), deviceID: DeviceSpec.iphone16Pro.id, finishID: DeviceFinish.naturalTitanium.id, cameraPose: CameraPreset.front.pose, deviceScale: 1.0, deviceOffsetX: 0, deviceOffsetY: 0),
            SlideBlueprint(eyebrow: "PASO 4", headline: "Crece a tu\n*propio ritmo*", subtitle: "Sincronizado en tiempo real en iOS y Android.", layout: .topTextBottomDevice, textAlignment: .leading, fontFamily: .sfProDisplay, headlineScale: 1.0, useGradient: true, backgroundColor1: RGBAColor(r: 0.95, g: 0.96, b: 0.99, a: 1), backgroundColor2: RGBAColor(r: 0.88, g: 0.92, b: 0.98, a: 1), textColor: RGBAColor(r: 0.08, g: 0.11, b: 0.20, a: 1), accentColor: RGBAColor(r: 0.24, g: 0.42, b: 0.96, a: 1), backdropMotif: .panoramicWave, frameStyle: .flat2D, clayColor: RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1), deviceID: DeviceSpec.galaxyS25Ultra.id, finishID: DeviceFinish.titaniumSilverBlue.id, cameraPose: CameraPreset.front.pose, deviceScale: 1.0, deviceOffsetX: 0, deviceOffsetY: 0)
        ]
    )

    static let appleEcosystemShowcase = StoreTemplate(
        id: "builtin-apple-ecosystem-showcase",
        name: "iPad & Mac — Pro",
        category: "Productividad Pro",
        summary: "3 slides en formato amplio diseñados para iPad Pro 13\" y MacBook Pro 16\" con estética minimalista.",
        isBuiltIn: true,
        slideBlueprints: [
            SlideBlueprint(eyebrow: "macOS NATIVO", headline: "Potencia *Pro*\nen tu escritorio", subtitle: "Velocidad Metal y flujos sin distracciones.", layout: .topTextBottomDevice, textAlignment: .center, fontFamily: .sfProDisplay, headlineScale: 1.0, useGradient: true, backgroundColor1: RGBAColor(r: 0.07, g: 0.08, b: 0.12, a: 1), backgroundColor2: RGBAColor(r: 0.14, g: 0.16, b: 0.26, a: 1), textColor: RGBAColor(r: 0.98, g: 0.98, b: 1.0, a: 1), accentColor: RGBAColor(r: 0.44, g: 0.66, b: 1.0, a: 1), backdropMotif: .dotGrid, frameStyle: .flat2D, clayColor: RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1), deviceID: DeviceSpec.macbookPro16.id, finishID: DeviceFinish.spaceBlack.id, cameraPose: CameraPreset.front.pose, deviceScale: 1.05, deviceOffsetX: 0, deviceOffsetY: 0),
            SlideBlueprint(eyebrow: "iPadOS", headline: "Diseñado para\n*13 pulgadas*", subtitle: "Amplio espacio de trabajo y controles precisos.", layout: .topTextBottomDevice, textAlignment: .center, fontFamily: .sfProDisplay, headlineScale: 1.0, useGradient: true, backgroundColor1: RGBAColor(r: 0.95, g: 0.96, b: 0.98, a: 1), backgroundColor2: RGBAColor(r: 0.88, g: 0.90, b: 0.95, a: 1), textColor: RGBAColor(r: 0.09, g: 0.10, b: 0.14, a: 1), accentColor: RGBAColor(r: 0.22, g: 0.42, b: 0.96, a: 1), backdropMotif: .softArch, frameStyle: .flat2D, clayColor: RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1), deviceID: DeviceSpec.ipadPro13.id, finishID: DeviceFinish.silverAluminum.id, cameraPose: CameraPreset.front.pose, deviceScale: 1.0, deviceOffsetX: 0, deviceOffsetY: 0),
            SlideBlueprint(eyebrow: "ECOSISTEMA", headline: "Sincronizado en\n*todos* tus equipos", subtitle: "Empieza en iPad y termina en tu Mac al instante.", layout: .heroCenter, textAlignment: .center, fontFamily: .sfProDisplay, headlineScale: 1.0, useGradient: true, backgroundColor1: RGBAColor(r: 0.06, g: 0.07, b: 0.10, a: 1), backgroundColor2: RGBAColor(r: 0.12, g: 0.10, b: 0.22, a: 1), textColor: RGBAColor(r: 0.98, g: 0.98, b: 1.0, a: 1), accentColor: RGBAColor(r: 0.56, g: 0.50, b: 1.0, a: 1), backdropMotif: .boldCircle, frameStyle: .flat2D, clayColor: RGBAColor(r: 0.14, g: 0.15, b: 0.17, a: 1), deviceID: DeviceSpec.macbookPro16.id, finishID: DeviceFinish.silverAluminum.id, cameraPose: CameraPreset.front.pose, deviceScale: 1.05, deviceOffsetX: 0, deviceOffsetY: 0)
        ]
    )
}

@Observable
@MainActor
final class TemplateLibrary {
    var builtInTemplates: [StoreTemplate] = [
        .editorialSwissLaunch,
        .fintechDarkPro,
        .vividSocialLaunch,
        .panoramicStoryFlow,
        .appleEcosystemShowcase
    ]
    var userTemplates: [StoreTemplate] = []

    private var templatesDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return appSupport.appendingPathComponent("Chanchan/Templates", isDirectory: true)
    }

    init() {
        loadUserTemplates()
    }

    var allTemplates: [StoreTemplate] {
        builtInTemplates + userTemplates
    }

    func loadUserTemplates() {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(at: templatesDirectory, includingPropertiesForKeys: nil) else {
            userTemplates = []
            return
        }
        let decoder = JSONDecoder()
        userTemplates = urls
            .filter { $0.pathExtension.lowercased() == "chantemplate" }
            .compactMap { url in
                guard let data = try? Data(contentsOf: url) else { return nil }
                return try? decoder.decode(StoreTemplate.self, from: data)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func saveCurrentProjectAsTemplate(name: String, category: String, from project: StoreProjectState) throws {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { return }

        let blueprints = project.slides.map { s in
            let copy = s.copy(for: project.activeLanguageCode)
            return StoreTemplate.SlideBlueprint(
                eyebrow: copy.eyebrow,
                headline: copy.headline,
                subtitle: copy.subtitle,
                layout: s.layout,
                textAlignment: s.textAlignment,
                fontFamily: s.fontFamily,
                headlineScale: s.headlineScale,
                useGradient: s.useGradient,
                backgroundColor1: s.backgroundColor1,
                backgroundColor2: s.backgroundColor2,
                textColor: s.textColor,
                accentColor: s.accentColor,
                backdropMotif: s.backdropMotif,
                frameStyle: s.frameStyle,
                clayColor: s.clayColor,
                deviceID: s.deviceSpec.id,
                finishID: s.finish.id,
                cameraPose: s.cameraPose,
                deviceScale: s.deviceScale,
                deviceOffsetX: s.deviceOffsetX,
                deviceOffsetY: s.deviceOffsetY
            )
        }

        let template = StoreTemplate(
            id: "user-\(UUID().uuidString)",
            name: cleanName,
            category: category.isEmpty ? "Personalizada" : category,
            summary: "\(blueprints.count) slides guardados desde tu proyecto actual.",
            isBuiltIn: false,
            slideBlueprints: blueprints
        )

        let fm = FileManager.default
        try fm.createDirectory(at: templatesDirectory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(template)
        let fileURL = templatesDirectory.appendingPathComponent("\(template.id).chantemplate")
        try data.write(to: fileURL, options: .atomic)
        loadUserTemplates()
    }

    func deleteUserTemplate(_ template: StoreTemplate) {
        guard !template.isBuiltIn else { return }
        let fileURL = templatesDirectory.appendingPathComponent("\(template.id).chantemplate")
        try? FileManager.default.removeItem(at: fileURL)
        loadUserTemplates()
    }
}
