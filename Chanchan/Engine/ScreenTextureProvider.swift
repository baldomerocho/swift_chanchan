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

    /// Procedurally renders a sleek default mobile UI screenshot so the app looks great on launch.
    static func makeSampleScreenImage(for device: DeviceSpec) -> CGImage? {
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

        // Deep modern dark gradient background
        let bgColors: [CGColor] = device.platform == .ios
            ? [
                CGColor(srgbRed: 0.06, green: 0.08, blue: 0.16, alpha: 1),
                CGColor(srgbRed: 0.10, green: 0.07, blue: 0.22, alpha: 1),
                CGColor(srgbRed: 0.04, green: 0.05, blue: 0.09, alpha: 1)
            ]
            : [
                CGColor(srgbRed: 0.05, green: 0.11, blue: 0.13, alpha: 1),
                CGColor(srgbRed: 0.06, green: 0.09, blue: 0.17, alpha: 1),
                CGColor(srgbRed: 0.04, green: 0.05, blue: 0.08, alpha: 1)
            ]
        if let grad = CGGradient(colorsSpace: colorSpace, colors: bgColors as CFArray, locations: [0, 0.45, 1]) {
            ctx.drawLinearGradient(
                grad,
                start: CGPoint(x: 0, y: 0),
                end: CGPoint(x: size.width, y: size.height),
                options: []
            )
        }

        // Accent glow orb at top right
        let accentGlow: [CGColor] = device.platform == .ios
            ? [
                CGColor(srgbRed: 0.35, green: 0.45, blue: 1.0, alpha: 0.36),
                CGColor(srgbRed: 0.35, green: 0.45, blue: 1.0, alpha: 0.0)
            ]
            : [
                CGColor(srgbRed: 0.16, green: 0.84, blue: 0.68, alpha: 0.34),
                CGColor(srgbRed: 0.16, green: 0.84, blue: 0.68, alpha: 0.0)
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
        drawText(badgeLabel, in: ctx, at: CGPoint(x: 60, y: 170), fontSize: 22, weight: .bold, color: NSColor(srgbRed: 0.58, green: 0.78, blue: 1.0, alpha: 0.95))
        drawText("Chanchan 3D", in: ctx, at: CGPoint(x: 60, y: 204), fontSize: 64, weight: .bold, color: .white)
        drawText("Arrastra aquí tu captura PNG o JPG", in: ctx, at: CGPoint(x: 60, y: 284), fontSize: 30, weight: .regular, color: NSColor(white: 1.0, alpha: 0.70))

        // Hero Gradient Card
        let heroRect = CGRect(x: 56, y: 365, width: size.width - 112, height: 390)
        ctx.saveGState()
        let heroPath = CGPath(roundedRect: heroRect, cornerWidth: 44, cornerHeight: 44, transform: nil)
        ctx.addPath(heroPath)
        ctx.clip()
        let cardGradColors: [CGColor] = device.platform == .ios
            ? [
                CGColor(srgbRed: 0.30, green: 0.42, blue: 0.98, alpha: 1),
                CGColor(srgbRed: 0.56, green: 0.25, blue: 0.92, alpha: 1)
            ]
            : [
                CGColor(srgbRed: 0.08, green: 0.68, blue: 0.58, alpha: 1),
                CGColor(srgbRed: 0.14, green: 0.42, blue: 0.84, alpha: 1)
            ]
        if let cg = CGGradient(colorsSpace: colorSpace, colors: cardGradColors as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(cg, start: heroRect.origin, end: CGPoint(x: heroRect.maxX, y: heroRect.maxY), options: [])
        }
        ctx.restoreGState()

        drawText("RENDIMIENTO METAL", in: ctx, at: CGPoint(x: 96, y: 408), fontSize: 22, weight: .bold, color: NSColor(white: 1, alpha: 0.78))
        drawText("4K · 60 FPS", in: ctx, at: CGPoint(x: 96, y: 448), fontSize: 62, weight: .bold, color: .white)
        drawText("RealityKit Offscreen + Alfa", in: ctx, at: CGPoint(x: 96, y: 530), fontSize: 28, weight: .medium, color: NSColor(white: 1, alpha: 0.88))

        // Mini bar chart inside hero card
        let barHeights: [CGFloat] = [56, 86, 68, 118, 96, 134, 110, 146]
        let barBaseY: CGFloat = 712
        let barW: CGFloat = 54
        let barGap: CGFloat = 24
        for (idx, bh) in barHeights.enumerated() {
            let bx = 96 + CGFloat(idx) * (barW + barGap)
            let alpha: CGFloat = idx == barHeights.count - 1 ? 0.96 : 0.42
            fillRoundedRect(
                CGRect(x: bx, y: barBaseY - bh, width: barW, height: bh),
                radius: 14,
                color: CGColor(srgbRed: 1, green: 1, blue: 1, alpha: alpha)
            )
        }

        // Two metric cards
        let cardY: CGFloat = 795
        let halfW = (size.width - 112 - 28) * 0.5
        let cardColor = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.08)

        fillRoundedRect(CGRect(x: 56, y: cardY, width: halfW, height: 240), radius: 36, color: cardColor)
        drawText("Exportación", in: ctx, at: CGPoint(x: 88, y: cardY + 34), fontSize: 24, weight: .medium, color: NSColor(white: 1, alpha: 0.65))
        drawText("PNG Alfa", in: ctx, at: CGPoint(x: 88, y: cardY + 80), fontSize: 44, weight: .bold, color: .white)
        drawText("Fondo limpio", in: ctx, at: CGPoint(x: 88, y: cardY + 150), fontSize: 24, weight: .regular, color: NSColor(srgbRed: 0.45, green: 0.90, blue: 0.72, alpha: 1))

        fillRoundedRect(CGRect(x: 56 + halfW + 28, y: cardY, width: halfW, height: 240), radius: 36, color: cardColor)
        drawText("Modelos", in: ctx, at: CGPoint(x: 88 + halfW + 28, y: cardY + 34), fontSize: 24, weight: .medium, color: NSColor(white: 1, alpha: 0.65))
        drawText("iOS & Droid", in: ctx, at: CGPoint(x: 88 + halfW + 28, y: cardY + 80), fontSize: 42, weight: .bold, color: .white)
        drawText("+ USDZ custom", in: ctx, at: CGPoint(x: 88 + halfW + 28, y: cardY + 150), fontSize: 24, weight: .regular, color: NSColor(srgbRed: 0.62, green: 0.76, blue: 1.0, alpha: 1))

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
