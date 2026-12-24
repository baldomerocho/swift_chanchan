import AppKit
import CoreGraphics
import Foundation

/// Shared kinetic typography renderer used 1:1 across live ViewportView, static OffscreenRenderer,
/// and deterministic frame-by-frame VideoExporter (including transparent ProRes 4444).
@MainActor
enum VideoOverlayCompositor {
    static func composite(
        _ overlay: VideoTextOverlayConfig,
        atNormalizedTime t: Double,
        over image: CGImage
    ) throws -> CGImage {
        let w = image.width
        let h = image.height
        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw OffscreenRenderError.cgImageCreationFailed
        }

        let rect = CGRect(x: 0, y: 0, width: w, height: h)
        ctx.clear(rect)
        ctx.draw(image, in: rect)

        ctx.saveGState()
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        draw(overlay, atNormalizedTime: t, in: ctx, size: rect.size)
        ctx.restoreGState()

        guard let out = ctx.makeImage() else {
            throw OffscreenRenderError.cgImageCreationFailed
        }
        return out
    }

    /// Draws animated kinetic titles into a top-left flipped CGContext.
    static func draw(
        _ overlay: VideoTextOverlayConfig,
        atNormalizedTime rawT: Double,
        in ctx: CGContext,
        size: CGSize
    ) {
        guard overlay.isEnabled else { return }

        let w = size.width
        let h = size.height
        guard w > 32, h > 32 else { return }

        let t = max(0.0, min(1.0, rawT))
        let appear = max(0.0, min(0.90, overlay.appearAt))
        let disappear = max(appear + 0.05, min(1.0, overlay.disappearAt))
        let enterWindow = 0.16
        let exitWindow = 0.12

        func lineState(delay: Double) -> (alpha: CGFloat, offsetY: CGFloat, scale: CGFloat) {
            if overlay.animation == .none {
                return (1.0, 0.0, 1.0)
            }
            let start = appear + delay
            if t < start {
                return (0.0, h * 0.032, 0.90)
            }

            let inRaw = max(0.0, min(1.0, (t - start) / enterWindow))
            let outAlpha: Double
            if disappear >= 0.98 {
                outAlpha = 1.0
            } else if t <= disappear - exitWindow {
                outAlpha = 1.0
            } else if t >= disappear {
                outAlpha = 0.0
            } else {
                let outRaw = (t - (disappear - exitWindow)) / exitWindow
                outAlpha = 1.0 - (outRaw * outRaw * (3.0 - 2.0 * outRaw))
            }

            let easeCubic = 1.0 - pow(1.0 - inRaw, 3.0)
            switch overlay.animation {
            case .fadeSlideUp, .staggerLines:
                return (
                    CGFloat(easeCubic * outAlpha),
                    CGFloat((1.0 - easeCubic) * Double(h) * 0.034),
                    1.0
                )
            case .scalePop:
                let spring = AnimationEasingCurve.springSoft.evaluate(inRaw)
                return (
                    CGFloat(min(1.0, inRaw * 1.45) * outAlpha),
                    0.0,
                    CGFloat(0.84 + 0.16 * spring)
                )
            case .none:
                return (1.0, 0.0, 1.0)
            }
        }

        let isLandscape = w >= h * 1.15
        let minDim = min(w, h)
        let fontScale = max(0.6, min(1.5, overlay.headlineScale))

        let padX = w * (isLandscape ? 0.068 : 0.08)
        let textRect: CGRect
        let alignment: NSTextAlignment
        let headlineSize: CGFloat
        let subtitleSize: CGFloat
        let eyebrowSize: CGFloat

        switch overlay.position {
        case .leftSplit:
            let blockW = isLandscape ? w * 0.42 : w * 0.84
            let blockY = isLandscape ? h * 0.28 : h * 0.075
            textRect = CGRect(x: padX, y: blockY, width: blockW, height: h * 0.46)
            alignment = .left
            headlineSize = minDim * (isLandscape ? 0.082 : 0.076) * fontScale
            subtitleSize = minDim * (isLandscape ? 0.030 : 0.030) * fontScale
            eyebrowSize = minDim * 0.022 * fontScale

        case .rightSplit:
            let blockW = isLandscape ? w * 0.42 : w * 0.84
            let blockX = isLandscape ? w - padX - blockW : padX
            let blockY = isLandscape ? h * 0.28 : h * 0.075
            textRect = CGRect(x: blockX, y: blockY, width: blockW, height: h * 0.46)
            alignment = isLandscape ? .right : .left
            headlineSize = minDim * (isLandscape ? 0.082 : 0.076) * fontScale
            subtitleSize = minDim * (isLandscape ? 0.030 : 0.030) * fontScale
            eyebrowSize = minDim * 0.022 * fontScale

        case .topCenter:
            textRect = CGRect(x: padX, y: h * 0.065, width: w - padX * 2, height: h * 0.30)
            alignment = .center
            headlineSize = minDim * 0.072 * fontScale
            subtitleSize = minDim * 0.028 * fontScale
            eyebrowSize = minDim * 0.021 * fontScale

        case .bottomCenter:
            let blockH = h * (isLandscape ? 0.26 : 0.22)
            textRect = CGRect(x: padX, y: h - blockH - h * 0.06, width: w - padX * 2, height: blockH)
            alignment = .center
            headlineSize = minDim * 0.064 * fontScale
            subtitleSize = minDim * 0.026 * fontScale
            eyebrowSize = minDim * 0.020 * fontScale
        }

        let prevContext = NSGraphicsContext.current
        let nsContext = NSGraphicsContext(cgContext: ctx, flipped: true)
        NSGraphicsContext.current = nsContext
        defer { NSGraphicsContext.current = prevContext }

        let shadow = NSShadow()
        shadow.shadowColor = NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.48)
        shadow.shadowBlurRadius = max(4, minDim * 0.018)
        shadow.shadowOffset = NSSize(width: 0, height: -max(2, minDim * 0.004))

        var cursorY = textRect.minY
        let stagger = (overlay.animation == .staggerLines) ? 0.08 : 0.0

        func withLineTransform(
            state: (alpha: CGFloat, offsetY: CGFloat, scale: CGFloat),
            pivot: CGPoint,
            body: () -> Void
        ) {
            guard state.alpha > 0.008 else { return }
            ctx.saveGState()
            ctx.setAlpha(state.alpha)
            if abs(state.scale - 1.0) > 0.002 {
                ctx.translateBy(x: pivot.x, y: pivot.y)
                ctx.scaleBy(x: state.scale, y: state.scale)
                ctx.translateBy(x: -pivot.x, y: -pivot.y)
            }
            ctx.translateBy(x: 0, y: state.offsetY)
            body()
            ctx.restoreGState()
        }

        // 1. Eyebrow
        let eyebrowText = overlay.eyebrow.trimmingCharacters(in: .whitespacesAndNewlines)
        if !eyebrowText.isEmpty {
            let st = lineState(delay: 0.0)
            let para = NSMutableParagraphStyle()
            para.alignment = alignment
            let font = NSFont.systemFont(ofSize: max(10, eyebrowSize), weight: .bold)
            let attr = NSAttributedString(string: eyebrowText.uppercased(), attributes: [
                .font: font,
                .foregroundColor: overlay.accentColor.nsColor,
                .paragraphStyle: para,
                .kern: eyebrowSize * 0.14,
                .shadow: shadow
            ])
            let b = attr.boundingRect(with: CGSize(width: textRect.width, height: 80), options: [.usesLineFragmentOrigin])
            let drawRect = CGRect(x: textRect.minX, y: cursorY, width: textRect.width, height: ceil(b.height) + 4)
            withLineTransform(state: st, pivot: CGPoint(x: drawRect.midX, y: drawRect.midY)) {
                attr.draw(with: drawRect, options: [.usesLineFragmentOrigin])
            }
            cursorY += ceil(b.height) + headlineSize * 0.18
        }

        // 2. Headline (supports *accent* spans)
        let headlineText = overlay.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        if !headlineText.isEmpty {
            let st = lineState(delay: stagger)
            let para = NSMutableParagraphStyle()
            para.alignment = alignment
            para.lineHeightMultiple = 1.04
            let font = overlay.fontFamily.headlineFont(size: max(16, headlineSize))
            let attr = parseAccentString(
                headlineText,
                font: font,
                baseColor: overlay.textColor.nsColor,
                accentColor: overlay.accentColor.nsColor,
                paragraphStyle: para,
                kern: -headlineSize * 0.025,
                shadow: shadow
            )
            let b = attr.boundingRect(
                with: CGSize(width: textRect.width, height: textRect.height),
                options: [.usesLineFragmentOrigin, .usesFontLeading]
            )
            let drawRect = CGRect(x: textRect.minX, y: cursorY, width: textRect.width, height: ceil(b.height) + 8)
            withLineTransform(state: st, pivot: CGPoint(x: drawRect.midX, y: drawRect.midY)) {
                attr.draw(with: drawRect, options: [.usesLineFragmentOrigin, .usesFontLeading])
            }
            cursorY += ceil(b.height) + subtitleSize * 0.45
        }

        // 3. Subtitle
        let subtitleText = overlay.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !subtitleText.isEmpty {
            let st = lineState(delay: stagger * 2.0)
            let para = NSMutableParagraphStyle()
            para.alignment = alignment
            para.lineHeightMultiple = 1.24
            let subColor = NSColor(
                srgbRed: overlay.textColor.r,
                green: overlay.textColor.g,
                blue: overlay.textColor.b,
                alpha: 0.78
            )
            let attr = NSAttributedString(string: subtitleText, attributes: [
                .font: overlay.fontFamily.subtitleFont(size: max(11, subtitleSize)),
                .foregroundColor: subColor,
                .paragraphStyle: para,
                .shadow: shadow
            ])
            let b = attr.boundingRect(
                with: CGSize(width: textRect.width, height: max(40, textRect.maxY - cursorY)),
                options: [.usesLineFragmentOrigin, .usesFontLeading]
            )
            let drawRect = CGRect(x: textRect.minX, y: cursorY, width: textRect.width, height: ceil(b.height) + 6)
            withLineTransform(state: st, pivot: CGPoint(x: drawRect.midX, y: drawRect.midY)) {
                attr.draw(with: drawRect, options: [.usesLineFragmentOrigin, .usesFontLeading])
            }
        }
    }

    private static func parseAccentString(
        _ input: String,
        font: NSFont,
        baseColor: NSColor,
        accentColor: NSColor,
        paragraphStyle: NSParagraphStyle,
        kern: CGFloat,
        shadow: NSShadow
    ) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let baseAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: baseColor,
            .paragraphStyle: paragraphStyle,
            .kern: kern,
            .shadow: shadow
        ]
        let accentAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: accentColor,
            .paragraphStyle: paragraphStyle,
            .kern: kern,
            .shadow: shadow
        ]
        let parts = input.components(separatedBy: "*")
        for (idx, part) in parts.enumerated() where !part.isEmpty {
            let isAccented = (idx % 2 == 1) && (idx < parts.count - 1)
            result.append(NSAttributedString(string: part, attributes: isAccented ? accentAttrs : baseAttrs))
        }
        return result
    }
}
