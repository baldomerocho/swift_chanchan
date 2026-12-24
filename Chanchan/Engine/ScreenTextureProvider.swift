import AppKit
@preconcurrency import AVFoundation
import CoreGraphics
import ImageIO
import RealityKit
import UniformTypeIdentifiers

enum ScreenTextureError: LocalizedError {
    case unreadableImage
    case contextCreationFailed

    var errorDescription: String? {
        switch self {
        case .unreadableImage:
            return "No se pudo leer la imagen seleccionada."
        case .contextCreationFailed:
            return "No se pudo preparar la textura de pantalla."
        }
    }
}

enum ScreenTextureProvider {
    /// Loads a CGImage from a local file URL (PNG, JPEG, HEIC, WebP, etc.).
    static func loadCGImage(from url: URL) throws -> CGImage {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else {
            throw ScreenTextureError.unreadableImage
        }
        return cgImage
    }

    /// Extracts a single upright frame from an MP4/MOV/M4V video at the requested timestamp.
    static func extractVideoFrame(from url: URL, atSeconds seconds: Double = 0.0) async throws -> CGImage {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 1440, height: 2880)
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.05, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.05, preferredTimescale: 600)

        let targetTime = CMTime(seconds: max(0.0, seconds), preferredTimescale: 600)
        let (image, _) = try await generator.image(at: targetTime)
        return image
    }

    /// Fits or fills the user screenshot into an exact aspect-matched canvas for the device screen.
    /// Optionally paints a subtle, glare-free diagonal studio glass sheen so the display never blows out
    /// with harsh directional light hotspots at any camera angle.
    static func prepareScreenImage(
        _ source: CGImage,
        for device: DeviceSpec,
        contentMode: ScreenContentMode,
        glassSheenStrength: Float = 0.0
    ) throws -> CGImage {
        let targetWidth = max(512, min(device.screenPixelWidth, 1440))
        let targetHeight = Int(round(CGFloat(targetWidth) / device.screenAspectRatio))

        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: targetWidth,
            height: targetHeight,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw ScreenTextureError.contextCreationFailed
        }

        ctx.interpolationQuality = .high
        ctx.setFillColor(CGColor(srgbRed: 0.05, green: 0.06, blue: 0.09, alpha: 1.0))
        ctx.fill(CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))

        let srcW = CGFloat(source.width)
        let srcH = CGFloat(source.height)
        let dstW = CGFloat(targetWidth)
        let dstH = CGFloat(targetHeight)

        let scale: CGFloat
        switch contentMode {
        case .fill:
            scale = max(dstW / srcW, dstH / srcH)
        case .fit:
            scale = min(dstW / srcW, dstH / srcH)
        }

        let drawW = srcW * scale
        let drawH = srcH * scale
        let drawX = (dstW - drawW) * 0.5
        let drawY = (dstH - drawH) * 0.5

        ctx.draw(source, in: CGRect(x: drawX, y: drawY, width: drawW, height: drawH))

        // Tasteful, controlled diagonal studio glass reflection (max ~14% opacity — never washes out UI!)
        if glassSheenStrength > 0.01 {
            let maxAlpha = CGFloat(min(1.0, max(0.0, glassSheenStrength))) * 0.14
            let sheenColors: [CGColor] = [
                CGColor(srgbRed: 1, green: 1, blue: 1, alpha: maxAlpha),
                CGColor(srgbRed: 1, green: 1, blue: 1, alpha: maxAlpha * 0.35),
                CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.0)
            ]
            if let grad = CGGradient(colorsSpace: colorSpace, colors: sheenColors as CFArray, locations: [0.0, 0.38, 0.62]) {
                ctx.saveGState()
                ctx.setBlendMode(.screen)
                ctx.drawLinearGradient(
                    grad,
                    start: CGPoint(x: 0, y: dstH),
                    end: CGPoint(x: dstW * 0.85, y: dstH * 0.15),
                    options: []
                )
                ctx.restoreGState()
            }
        }

        guard let output = ctx.makeImage() else {
            throw ScreenTextureError.contextCreationFailed
        }
        return output
    }

    @MainActor
    static func makeTextureResource(
        from source: CGImage,
        for device: DeviceSpec,
        contentMode: ScreenContentMode,
        glassSheenStrength: Float = 0.0
    ) async throws -> TextureResource {
        let prepared = try prepareScreenImage(
            source,
            for: device,
            contentMode: contentMode,
            glassSheenStrength: glassSheenStrength
        )
        return try await TextureResource(
            image: prepared,
            withName: "chanchan_screen_tex",
            options: .init(semantic: .color)
        )
    }

    /// Generates a crisp radial contact shadow texture for the floor plane.
    @MainActor
    static func makeContactShadowTexture(size: Int = 512) async throws -> TextureResource {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw ScreenTextureError.contextCreationFailed
        }

        ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))

        let colors: [CGColor] = [
            CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.48),
            CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.22),
            CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.05),
            CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.0)
        ]
        let locations: [CGFloat] = [0.0, 0.35, 0.72, 1.0]

        if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors as CFArray, locations: locations) {
            let center = CGPoint(x: CGFloat(size) * 0.5, y: CGFloat(size) * 0.5)
            ctx.drawRadialGradient(
                gradient,
                startCenter: center,
                startRadius: 0,
                endCenter: center,
                endRadius: CGFloat(size) * 0.48,
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }

        guard let image = ctx.makeImage() else {
            throw ScreenTextureError.contextCreationFailed
        }
        return try await TextureResource(
            image: image,
            withName: "chanchan_contact_shadow",
            options: .init(semantic: .color)
        )
    }

    /// Procedurally renders a sleek default UI screenshot tailored to phone, iPad, or MacBook Pro.
    static func makeSampleScreenImage(for device: DeviceSpec) -> CGImage? {
        if device.formFactor == .laptop {
            return makeSampleMacScreenImage()
        } else if device.formFactor == .tablet {
            return makeSampleIPadScreenImage()
        }

        let w = 900
        let h = Int(round(CGFloat(w) / device.screenAspectRatio))
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

        guard let ctx = CGContext(
            data: nil,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        let size = CGSize(width: w, height: h)

        // Flip coordinate system to top-left origin for crisp UI drawing.
        ctx.translateBy(x: 0, y: size.height)
        ctx.scaleBy(x: 1, y: -1)

        // Deep obsidian-forest jade gradient background
        let bgColors: [CGColor] = device.platform == .ios
            ? [
                CGColor(srgbRed: 0.035, green: 0.059, blue: 0.051, alpha: 1),
                CGColor(srgbRed: 0.055, green: 0.102, blue: 0.086, alpha: 1),
                CGColor(srgbRed: 0.024, green: 0.035, blue: 0.031, alpha: 1)
            ]
            : [
                CGColor(srgbRed: 0.031, green: 0.067, blue: 0.055, alpha: 1),
                CGColor(srgbRed: 0.051, green: 0.110, blue: 0.086, alpha: 1),
                CGColor(srgbRed: 0.024, green: 0.035, blue: 0.031, alpha: 1)
            ]
        if let grad = CGGradient(colorsSpace: colorSpace, colors: bgColors as CFArray, locations: [0, 0.45, 1]) {
            ctx.drawLinearGradient(
                grad,
                start: CGPoint(x: 0, y: 0),
                end: CGPoint(x: size.width, y: size.height),
                options: []
            )
        }

        // Subtle emerald jade ambient glow orb at top right
        let accentGlow: [CGColor] = [
            CGColor(srgbRed: 0.14, green: 0.68, blue: 0.48, alpha: 0.30),
            CGColor(srgbRed: 0.14, green: 0.68, blue: 0.48, alpha: 0.0)
        ]
        if let orb = CGGradient(colorsSpace: colorSpace, colors: accentGlow as CFArray, locations: [0, 1]) {
            let center = CGPoint(x: size.width * 0.78, y: size.height * 0.16)
            ctx.drawRadialGradient(orb, startCenter: center, startRadius: 0, endCenter: center, endRadius: 420, options: [])
        }

        // Helper for rounded rects
        func fillRoundedRect(_ rect: CGRect, radius: CGFloat, color: CGColor) {
            let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
            ctx.addPath(path)
            ctx.setFillColor(color)
            ctx.fillPath()
        }

        // Status bar text (top left clock, top right battery pill)
        drawText("9:41", in: ctx, at: CGPoint(x: 68, y: 54), fontSize: 34, weight: .semibold, color: .white)
        fillRoundedRect(CGRect(x: size.width - 134, y: 60, width: 64, height: 28), radius: 8, color: CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.88))

        // Header title
        let badgeLabel = device.platform == .ios ? "iOS STUDIO MOCKUP" : "ANDROID STUDIO MOCKUP"
        drawText(badgeLabel, in: ctx, at: CGPoint(x: 60, y: 170), fontSize: 22, weight: .bold, color: NSColor(srgbRed: 0.831, green: 0.725, blue: 0.471, alpha: 0.96))
        drawText("Chanchan 3D", in: ctx, at: CGPoint(x: 60, y: 204), fontSize: 64, weight: .bold, color: .white)
        drawText("Arrastra aquí tu captura PNG o JPG", in: ctx, at: CGPoint(x: 60, y: 284), fontSize: 30, weight: .regular, color: NSColor(srgbRed: 0.725, green: 0.780, blue: 0.757, alpha: 0.88))

        // Hero Gradient Card (Emerald Jade)
        let heroRect = CGRect(x: 56, y: 365, width: size.width - 112, height: 390)
        ctx.saveGState()
        let heroPath = CGPath(roundedRect: heroRect, cornerWidth: 44, cornerHeight: 44, transform: nil)
        ctx.addPath(heroPath)
        ctx.clip()
        let cardGradColors: [CGColor] = [
            CGColor(srgbRed: 0.059, green: 0.290, blue: 0.216, alpha: 1),
            CGColor(srgbRed: 0.106, green: 0.451, blue: 0.337, alpha: 1)
        ]
        if let cg = CGGradient(colorsSpace: colorSpace, colors: cardGradColors as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(cg, start: heroRect.origin, end: CGPoint(x: heroRect.maxX, y: heroRect.maxY), options: [])
        }
        ctx.restoreGState()

        drawText("RENDIMIENTO METAL", in: ctx, at: CGPoint(x: 96, y: 408), fontSize: 22, weight: .bold, color: NSColor(srgbRed: 0.831, green: 0.725, blue: 0.471, alpha: 0.92))
        drawText("4K · 60 FPS", in: ctx, at: CGPoint(x: 96, y: 448), fontSize: 62, weight: .bold, color: .white)
        drawText("RealityKit Offscreen + Alfa", in: ctx, at: CGPoint(x: 96, y: 530), fontSize: 28, weight: .medium, color: NSColor(srgbRed: 0.886, green: 0.937, blue: 0.914, alpha: 0.90))

        // Mini bar chart inside hero card (warm brushed gold highlight on peak bar)
        let barHeights: [CGFloat] = [56, 86, 68, 118, 96, 134, 110, 146]
        let barBaseY: CGFloat = 712
        let barW: CGFloat = 54
        let barGap: CGFloat = 24
        for (idx, bh) in barHeights.enumerated() {
            let bx = 96 + CGFloat(idx) * (barW + barGap)
            let color = idx == barHeights.count - 1
                ? CGColor(srgbRed: 0.831, green: 0.725, blue: 0.471, alpha: 0.96)
                : CGColor(srgbRed: 0.886, green: 0.937, blue: 0.914, alpha: 0.36)
            fillRoundedRect(
                CGRect(x: bx, y: barBaseY - bh, width: barW, height: bh),
                radius: 14,
                color: color
            )
        }

        // Two metric cards
        let cardY: CGFloat = 795
        let halfW = (size.width - 112 - 28) * 0.5
        let cardColor = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.065)

        fillRoundedRect(CGRect(x: 56, y: cardY, width: halfW, height: 240), radius: 36, color: cardColor)
        drawText("Exportación", in: ctx, at: CGPoint(x: 88, y: cardY + 34), fontSize: 24, weight: .medium, color: NSColor(white: 1, alpha: 0.65))
        drawText("PNG Alfa", in: ctx, at: CGPoint(x: 88, y: cardY + 80), fontSize: 44, weight: .bold, color: .white)
        drawText("Fondo limpio", in: ctx, at: CGPoint(x: 88, y: cardY + 150), fontSize: 24, weight: .regular, color: NSColor(srgbRed: 0.46, green: 0.86, blue: 0.69, alpha: 1))

        fillRoundedRect(CGRect(x: 56 + halfW + 28, y: cardY, width: halfW, height: 240), radius: 36, color: cardColor)
        drawText("Modelos", in: ctx, at: CGPoint(x: 88 + halfW + 28, y: cardY + 34), fontSize: 24, weight: .medium, color: NSColor(white: 1, alpha: 0.65))
        drawText("iOS & Droid", in: ctx, at: CGPoint(x: 88 + halfW + 28, y: cardY + 80), fontSize: 42, weight: .bold, color: .white)
        drawText("+ USDZ custom", in: ctx, at: CGPoint(x: 88 + halfW + 28, y: cardY + 150), fontSize: 24, weight: .regular, color: NSColor(srgbRed: 0.831, green: 0.725, blue: 0.471, alpha: 0.95))

        // List rows
        let rows = [
            ("App Store 6.9\"", "1320 × 2868 px"),
            ("Google Play 9:16", "1080 × 1920 px"),
            ("Mockup 4K", "3840 × 2160 px")
        ]
        var rowY: CGFloat = 1075
        for (title, detail) in rows {
            fillRoundedRect(CGRect(x: 56, y: rowY, width: size.width - 112, height: 136), radius: 32, color: cardColor)
            fillRoundedRect(CGRect(x: 84, y: rowY + 34, width: 68, height: 68), radius: 20, color: CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.14))
            drawText(title, in: ctx, at: CGPoint(x: 176, y: rowY + 30), fontSize: 32, weight: .semibold, color: .white)
            drawText(detail, in: ctx, at: CGPoint(x: 176, y: rowY + 74), fontSize: 24, weight: .regular, color: NSColor(white: 1, alpha: 0.62))
            rowY += 160
        }

        // Bottom home indicator pill
        fillRoundedRect(
            CGRect(x: (size.width - 280) * 0.5, y: size.height - 46, width: 280, height: 12),
            radius: 6,
            color: CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.82)
        )

        return ctx.makeImage()
    }

    private static func makeSampleIPadScreenImage() -> CGImage? {
        let w = 1200, h = 1600
        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.translateBy(x: 0, y: CGFloat(h)); ctx.scaleBy(x: 1, y: -1)
        let bg: [CGColor] = [CGColor(srgbRed: 0.035, green: 0.059, blue: 0.051, alpha: 1), CGColor(srgbRed: 0.055, green: 0.102, blue: 0.086, alpha: 1)]
        if let g = CGGradient(colorsSpace: cs, colors: bg as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: w, y: h), options: [])
        }
        func card(_ r: CGRect, _ rad: CGFloat, _ c: CGColor) {
            ctx.addPath(CGPath(roundedRect: r, cornerWidth: rad, cornerHeight: rad, transform: nil))
            ctx.setFillColor(c); ctx.fillPath()
        }
        // Left iPadOS sidebar
        card(CGRect(x: 28, y: 56, width: 280, height: h - 96), 28, CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.055))
        drawText("9:41", in: ctx, at: CGPoint(x: 52, y: 20), fontSize: 24, weight: .semibold, color: .white)
        drawText("Chanchan", in: ctx, at: CGPoint(x: 58, y: 96), fontSize: 36, weight: .bold, color: .white)
        for i in 0..<5 {
            let sel = i == 0
            card(CGRect(x: 48, y: 170 + i * 68, width: 240, height: 52), 14, sel ? CGColor(srgbRed: 0.106, green: 0.451, blue: 0.337, alpha: 0.55) : CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.055))
        }
        // Main canvas
        drawText("iPadOS STUDIO", in: ctx, at: CGPoint(x: 344, y: 84), fontSize: 20, weight: .bold, color: NSColor(srgbRed: 0.831, green: 0.725, blue: 0.471, alpha: 0.96))
        drawText("Productividad en 13\"", in: ctx, at: CGPoint(x: 344, y: 118), fontSize: 52, weight: .bold, color: .white)
        let hero = CGRect(x: 344, y: 210, width: 820, height: 420)
        ctx.saveGState()
        ctx.addPath(CGPath(roundedRect: hero, cornerWidth: 36, cornerHeight: 36, transform: nil))
        ctx.clip()
        if let hg = CGGradient(colorsSpace: cs, colors: [CGColor(srgbRed: 0.059, green: 0.290, blue: 0.216, alpha: 1), CGColor(srgbRed: 0.106, green: 0.451, blue: 0.337, alpha: 1)] as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(hg, start: hero.origin, end: CGPoint(x: hero.maxX, y: hero.maxY), options: [])
        }
        ctx.restoreGState()
        drawText("RENDERIZADO METAL", in: ctx, at: CGPoint(x: 384, y: 256), fontSize: 22, weight: .bold, color: NSColor(srgbRed: 0.831, green: 0.725, blue: 0.471, alpha: 0.92))
        drawText("2064 × 2752 px", in: ctx, at: CGPoint(x: 384, y: 294), fontSize: 58, weight: .bold, color: .white)
        let bars: [CGFloat] = [70, 115, 92, 160, 128, 195, 164, 224, 180]
        for (idx, bh) in bars.enumerated() {
            let c = idx == 7 ? CGColor(srgbRed: 0.831, green: 0.725, blue: 0.471, alpha: 0.96) : CGColor(srgbRed: 0.886, green: 0.937, blue: 0.914, alpha: 0.36)
            card(CGRect(x: 384 + CGFloat(idx) * 76, y: 585 - bh, width: 52, height: bh), 12, c)
        }
        // 2x2 metric grid
        let titles = [("Exportación", "PNG Alfa"), ("Estudios HDRI", "6 Escenas"), ("Animación 3D", "60 FPS"), ("MCP Server", "15 Tools")]
        for (idx, item) in titles.enumerated() {
            let col = CGFloat(idx % 2), row = CGFloat(idx / 2)
            let r = CGRect(x: 344 + col * 422, y: 668 + row * 280, width: 398, height: 248)
            card(r, 32, CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.08))
            drawText(item.0, in: ctx, at: CGPoint(x: r.minX + 34, y: r.minY + 38), fontSize: 24, weight: .medium, color: NSColor(white: 1, alpha: 0.65))
            drawText(item.1, in: ctx, at: CGPoint(x: r.minX + 34, y: r.minY + 96), fontSize: 48, weight: .bold, color: .white)
        }
        card(CGRect(x: CGFloat(w - 380) * 0.5, y: CGFloat(h - 32), width: 380, height: 10), 5, CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.8))
        return ctx.makeImage()
    }

    private static func makeSampleMacScreenImage() -> CGImage? {
        let w = 1600, h = 1034
        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.translateBy(x: 0, y: CGFloat(h)); ctx.scaleBy(x: 1, y: -1)
        let bg: [CGColor] = [CGColor(srgbRed: 0.035, green: 0.059, blue: 0.051, alpha: 1), CGColor(srgbRed: 0.055, green: 0.102, blue: 0.086, alpha: 1), CGColor(srgbRed: 0.024, green: 0.035, blue: 0.031, alpha: 1)]
        if let g = CGGradient(colorsSpace: cs, colors: bg as CFArray, locations: [0, 0.5, 1]) {
            ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: w, y: h), options: [])
        }
        func rect(_ r: CGRect, _ rad: CGFloat, _ c: CGColor) {
            ctx.addPath(CGPath(roundedRect: r, cornerWidth: rad, cornerHeight: rad, transform: nil))
            ctx.setFillColor(c); ctx.fillPath()
        }
        // macOS menu bar
        rect(CGRect(x: 0, y: 0, width: w, height: 34), 0, CGColor(srgbRed: 0.03, green: 0.05, blue: 0.04, alpha: 0.78))
        drawText("Chanchan   Archivo   Edición   Cámara   Ventana", in: ctx, at: CGPoint(x: 24, y: 8), fontSize: 16, weight: .medium, color: NSColor(white: 1, alpha: 0.9))
        // Floating Studio Window
        let win = CGRect(x: 78, y: 74, width: w - 156, height: h - 148)
        rect(win, 20, CGColor(srgbRed: 0.055, green: 0.082, blue: 0.072, alpha: 0.96))
        // Traffic light buttons
        for (i, rgb) in [(0.98, 0.37, 0.34), (0.98, 0.74, 0.18), (0.16, 0.78, 0.35)].enumerated() {
            ctx.setFillColor(CGColor(srgbRed: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1))
            ctx.fillEllipse(in: CGRect(x: win.minX + 20 + CGFloat(i) * 22, y: win.minY + 18, width: 13, height: 13))
        }
        // Left sidebar, center canvas, right inspector
        rect(CGRect(x: win.minX + 18, y: win.minY + 56, width: 250, height: win.height - 74), 14, CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.055))
        drawText("Proyectos", in: ctx, at: CGPoint(x: win.minX + 38, y: win.minY + 80), fontSize: 22, weight: .bold, color: .white)
        for i in 0..<5 {
            rect(CGRect(x: win.minX + 34, y: win.minY + 130 + CGFloat(i) * 58, width: 218, height: 42), 10, i == 1 ? CGColor(srgbRed: 0.106, green: 0.451, blue: 0.337, alpha: 0.55) : CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.055))
        }
        let hero = CGRect(x: win.minX + 292, y: win.minY + 56, width: 820, height: 460)
        ctx.saveGState()
        ctx.addPath(CGPath(roundedRect: hero, cornerWidth: 22, cornerHeight: 22, transform: nil))
        ctx.clip()
        if let hg = CGGradient(colorsSpace: cs, colors: [CGColor(srgbRed: 0.059, green: 0.290, blue: 0.216, alpha: 1), CGColor(srgbRed: 0.106, green: 0.451, blue: 0.337, alpha: 1)] as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(hg, start: hero.origin, end: CGPoint(x: hero.maxX, y: hero.maxY), options: [])
        }
        ctx.restoreGState()
        drawText("MAC APP STORE STUDIO", in: ctx, at: CGPoint(x: hero.minX + 40, y: hero.minY + 42), fontSize: 20, weight: .bold, color: NSColor(srgbRed: 0.831, green: 0.725, blue: 0.471, alpha: 0.92))
        drawText("Mockups 3D · 4K 60 FPS", in: ctx, at: CGPoint(x: hero.minX + 40, y: hero.minY + 80), fontSize: 52, weight: .bold, color: .white)
        let bars: [CGFloat] = [80, 120, 96, 168, 134, 210, 178, 240, 198, 220]
        for (idx, bh) in bars.enumerated() {
            let c = idx == 7 ? CGColor(srgbRed: 0.831, green: 0.725, blue: 0.471, alpha: 0.96) : CGColor(srgbRed: 0.886, green: 0.937, blue: 0.914, alpha: 0.36)
            rect(CGRect(x: hero.minX + 42 + CGFloat(idx) * 74, y: hero.maxY - 38 - bh, width: 48, height: bh), 10, c)
        }
        for i in 0..<2 {
            let r = CGRect(x: hero.minX + CGFloat(i) * 422, y: hero.maxY + 24, width: 398, height: 242)
            rect(r, 18, CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.065))
            drawText(i == 0 ? "ProRes 4444" : "MCP Automation", in: ctx, at: CGPoint(x: r.minX + 30, y: r.minY + 46), fontSize: 38, weight: .bold, color: .white)
            drawText(i == 0 ? "Canal alfa real" : "15 herramientas JSON-RPC", in: ctx, at: CGPoint(x: r.minX + 30, y: r.minY + 114), fontSize: 22, weight: .regular, color: NSColor(srgbRed: 0.831, green: 0.725, blue: 0.471, alpha: 0.88))
        }
        rect(CGRect(x: win.maxX - 310, y: win.minY + 56, width: 292, height: win.height - 74), 14, CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.055))
        drawText("Inspector", in: ctx, at: CGPoint(x: win.maxX - 288, y: win.minY + 80), fontSize: 22, weight: .bold, color: .white)
        for i in 0..<6 {
            rect(CGRect(x: win.maxX - 288, y: win.minY + 140 + CGFloat(i) * 90, width: 248, height: 14), 7, CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.14))
            rect(CGRect(x: win.maxX - 288, y: win.minY + 140 + CGFloat(i) * 90, width: 120 + CGFloat((i * 37) % 110), height: 14), 7, i % 2 == 0 ? CGColor(srgbRed: 0.14, green: 0.68, blue: 0.48, alpha: 0.82) : CGColor(srgbRed: 0.831, green: 0.725, blue: 0.471, alpha: 0.80))
        }
        return ctx.makeImage()
    }

    private static func drawText(
        _ string: String,
        in ctx: CGContext,
        at point: CGPoint,
        fontSize: CGFloat,
        weight: NSFont.Weight,
        color: NSColor
    ) {
        let font = NSFont.systemFont(ofSize: fontSize, weight: weight)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color
        ]
        let attrString = NSAttributedString(string: string, attributes: attrs)
        let line = CTLineCreateWithAttributedString(attrString)

        ctx.saveGState()
        // CoreText draws upright in standard (non-flipped) coordinates; flip locally around baseline.
        ctx.translateBy(x: point.x, y: point.y + fontSize)
        ctx.scaleBy(x: 1, y: -1)
        ctx.textPosition = .zero
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }
}
