import AppKit
import CoreGraphics
import Foundation

/// High-DPI compositor for App Store & Google Play multi-slide graphics (inspired by AppMockUp Studio).
/// Supports 3D Realistic, 3D Matte Clay, and razor-sharp 2D Flat vector frames, panoramic continuous waves,
/// Swiss/editorial typography with `*highlight*` inline accents, and auto-cropped zero-clipping device framing.
@MainActor
final class StoreSlideCompositor {
    private let renderer = OffscreenRenderer()

    /// Renders a glare-free, unclipped, tightly-cropped transparent 3D device PNG for a slide.
    func renderDeviceLayer(
        for slide: StoreSlide,
        size: Int = 1400
    ) async throws -> CGImage {
        // Guarantee generous camera distance so even large tilted phones (e.g. Galaxy S25 Ultra) NEVER clip!
        var safePose = slide.cameraPose
        safePose.distance = max(safePose.distance, 0.46)
        safePose.fov = min(safePose.fov, 30)

        let clay: RGBAColor? = slide.frameStyle == .clay3D ? slide.clayColor : nil

        let params = OffscreenRenderer.DeviceRenderParams(
            deviceSpec: slide.deviceSpec,
            finish: slide.finish,
            customUSDZURL: nil,
            cameraPose: safePose,
            screenImage: slide.screenImage,
            screenContentMode: slide.screenContentMode,
            glassReflectionEnabled: slide.glassReflection,
            glassReflectionStrength: slide.glassReflectionStrength,
            lightingPreset: slide.lightingPreset,
            lightIntensity: slide.lightIntensity,
            showShadow: slide.showShadow,
            clayColor: clay
        )
        let raw = try await renderer.renderTransparentDevice(params: params, width: size, height: size)
        return trimTransparentMargins(raw, paddingFraction: 0.025) ?? raw
    }

    /// Composites a complete App Store / Google Play slide image directly at `targetSize`
    /// (defaults to full store preset resolution for export; pass smaller size for instant 120fps UI previews!).
    func composeSlide(
        _ slide: StoreSlide,
        slideIndex: Int,
        totalSlides: Int,
        preset: StorePlatformPreset,
        deviceImage: CGImage?,
        targetSize: CGSize? = nil
    ) throws -> CGImage {
        let width = max(64, Int(round(targetSize?.width ?? CGFloat(preset.width))))
        let height = max(64, Int(round(targetSize?.height ?? CGFloat(preset.height))))
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw OffscreenRenderError.cgImageCreationFailed
        }

        let w = CGFloat(width)
        let h = CGFloat(height)
        let rect = CGRect(x: 0, y: 0, width: w, height: h)

        // Flip to top-left coordinates for intuitive layout & AppKit NSAttributedString typography
        ctx.translateBy(x: 0, y: h)
        ctx.scaleBy(x: 1, y: -1)

        // 1. Background fill or gradient
        if slide.useGradient {
            let colors: [CGColor] = [slide.backgroundColor1.cgColor, slide.backgroundColor2.cgColor]
            if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors as CFArray, locations: [0, 1]) {
                ctx.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: 0, y: 0),
                    end: CGPoint(x: w * 0.85, y: h),
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                )
            }
        } else {
            ctx.setFillColor(slide.backgroundColor1.cgColor)
            ctx.fill(rect)
        }

        // 2. Clean graphic motif (Swiss arch, geometric circle, dot grid, or continuous panoramic wave)
        drawBackdropMotif(
            for: slide,
            slideIndex: slideIndex,
            totalSlides: max(1, totalSlides),
            in: ctx,
            canvas: rect,
            isLandscape: preset.isLandscape
        )

        // 3. Draw Device Layer (either razor-sharp 2D vector frame OR tightly-cropped 3D RealityKit render)
        if slide.frameStyle == .flat2D {
            drawFlat2DDevice(for: slide, in: ctx, canvas: rect, isLandscape: preset.isLandscape)
        } else if let deviceImage {
            let deviceRect = computeDeviceRect(
                for: slide,
                deviceAspect: CGFloat(deviceImage.width) / max(1, CGFloat(deviceImage.height)),
                in: rect,
                isLandscape: preset.isLandscape
            )
            ctx.saveGState()
            ctx.interpolationQuality = .high
            ctx.translateBy(x: deviceRect.origin.x, y: deviceRect.origin.y + deviceRect.height)
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(deviceImage, in: CGRect(origin: .zero, size: deviceRect.size))
            ctx.restoreGState()
        }

        // 4. Draw Editorial Typography Layer (Optional Eyebrow + Headline with *accent* + Subtitle)
        drawTypography(for: slide, in: ctx, canvas: rect, isLandscape: preset.isLandscape)

        guard let result = ctx.makeImage() else {
            throw OffscreenRenderError.cgImageCreationFailed
        }
        return result
    }

    /// Exports all slides across all selected languages and App Store / Google Play presets into organized subfolders.
    func exportBatch(
        slides: [StoreSlide],
        presets: [StorePlatformPreset],
        languages: [String],
        to folderURL: URL,
        prefix: String,
        includePrefixInFilenames: Bool,
        format: ExportImageFormat = .png,
        quality: Double = 0.92,
        onProgress: @MainActor (Int, Int, String) -> Void
    ) async throws -> Int {
        let fm = FileManager.default
        let activeLanguages = languages.isEmpty ? ["es"] : languages
        let isMultiLanguage = activeLanguages.count > 1
        let totalSteps = slides.count * presets.count * activeLanguages.count
        var completed = 0
        let cleanPrefix = Self.sanitizedPrefix(prefix)

        // Cache 3D renders per (slideID, effectiveScreenLang) so shared screens are rendered only once!
        var renderedDevices: [String: CGImage] = [:]

        for lang in activeLanguages {
            let langTag = Self.sanitizedPrefix(lang)
            let langRootFolder: URL
            if isMultiLanguage {
                let langFolderName = cleanPrefix.isEmpty ? langTag : "\(cleanPrefix)_\(langTag)"
                langRootFolder = folderURL.appendingPathComponent(langFolderName, isDirectory: true)
            } else {
                langRootFolder = folderURL
            }

            // Render 3D devices needed for this language
            for (idx, slide) in slides.enumerated() where slide.frameStyle != .flat2D {
                let cacheKey = "\(slide.id.uuidString)_\(slide.hasLocalizedScreenOverride(for: lang) ? lang : "base")"
                if renderedDevices[cacheKey] == nil {
                    onProgress(completed, totalSteps, "Renderizando móvil 3D [\(lang.uppercased())] slide \(idx + 1)…")
                    let resolved = slide.resolved(for: lang)
                    renderedDevices[cacheKey] = try await renderDeviceLayer(for: resolved, size: 1800)
                }
            }

            for preset in presets {
                let folderName: String
                if isMultiLanguage {
                    folderName = preset.folderName
                } else {
                    folderName = cleanPrefix.isEmpty ? preset.folderName : "\(cleanPrefix)_\(preset.folderName)"
                }
                let presetFolder = langRootFolder.appendingPathComponent(folderName, isDirectory: true)
                try fm.createDirectory(at: presetFolder, withIntermediateDirectories: true)

                for (idx, slide) in slides.enumerated() {
                    let resolved = slide.resolved(for: lang)
                    let cacheKey = "\(slide.id.uuidString)_\(slide.hasLocalizedScreenOverride(for: lang) ? lang : "base")"
                    onProgress(completed, totalSteps, "Exportando [\(lang.uppercased())] \(preset.title) · Slide \(idx + 1)/\(slides.count)…")

                    let composed = try composeSlide(
                        resolved,
                        slideIndex: idx,
                        totalSlides: slides.count,
                        preset: preset,
                        deviceImage: renderedDevices[cacheKey]
                    )
                    let imgData = try ImageOutputEncoder.encode(composed, format: format, quality: quality)

                    let slug = sanitizedSlug(from: resolved.headline.replacingOccurrences(of: "*", with: ""), fallback: "slide-\(idx + 1)")
                    let baseName = String(format: "%02d_%@.%@", idx + 1, slug, format.fileExtension)
                    let filePrefix: String
                    if includePrefixInFilenames {
                        if isMultiLanguage {
                            filePrefix = cleanPrefix.isEmpty ? "\(langTag)_" : "\(cleanPrefix)_\(langTag)_"
                        } else {
                            filePrefix = cleanPrefix.isEmpty ? "" : "\(cleanPrefix)_"
                        }
                    } else {
                        filePrefix = ""
                    }
                    let filename = "\(filePrefix)\(baseName)"
                    let fileURL = presetFolder.appendingPathComponent(filename)
                    try imgData.write(to: fileURL, options: .atomic)

                    completed += 1
                    onProgress(completed, totalSteps, "Guardado [\(lang.uppercased())] \(folderName)/\(filename)")
                }
            }
        }

        return completed
    }

    static func sanitizedPrefix(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let mapped = trimmed.map { ch -> Character in
            if ch.isLetter || ch.isNumber || ch == "-" || ch == "_" {
                return ch
            }
            return "_"
        }
        return String(mapped)
            .split(separator: "_", omittingEmptySubsequences: true)
            .joined(separator: "_")
    }

    // MARK: - Backdrop Motifs (Clean Graphic Design, Zero AI Glow Clichés)

    private func drawBackdropMotif(
        for slide: StoreSlide,
        slideIndex: Int,
        totalSlides: Int,
        in ctx: CGContext,
        canvas: CGRect,
        isLandscape: Bool
    ) {
        let w = canvas.width
        let h = canvas.height
        let layout = effectiveLayout(for: slide, isLandscape: isLandscape)

        ctx.saveGState()
        defer { ctx.restoreGState() }

        switch slide.backdropMotif {
        case .none:
            break

        case .softArch:
            // Clean architectural arch framing the device area
            let fillAlpha: CGFloat = isDark(slide.backgroundColor1) ? 0.08 : 0.055
            ctx.setFillColor(CGColor(srgbRed: slide.textColor.r, green: slide.textColor.g, blue: slide.textColor.b, alpha: fillAlpha))

            let archRect: CGRect
            if layout == .splitHorizontal {
                archRect = CGRect(x: w * 0.50, y: h * 0.08, width: w * 0.44, height: h * 0.96)
            } else if layout == .bottomTextTopDevice {
                archRect = CGRect(x: w * 0.08, y: -h * 0.08, width: w * 0.84, height: h * 0.72)
            } else {
                archRect = CGRect(x: w * 0.08, y: h * 0.34, width: w * 0.84, height: h * 0.72)
            }
            let radius = min(archRect.width, archRect.height) * 0.46
            let path = CGPath(roundedRect: archRect, cornerWidth: radius, cornerHeight: radius, transform: nil)
            ctx.addPath(path)
            ctx.fillPath()

        case .boldCircle:
            // Large crisp editorial circle offset cleanly behind the device
            let circleColor = isDark(slide.backgroundColor1)
                ? CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.09)
                : CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.16)
            ctx.setFillColor(circleColor)

            let diameter = min(w, h) * (isLandscape ? 1.05 : 1.02)
            let center: CGPoint
            switch layout {
            case .topTextBottomDevice:
                center = CGPoint(x: w * 0.5, y: h * 0.72)
            case .bottomTextTopDevice:
                center = CGPoint(x: w * 0.5, y: h * 0.32)
            case .heroCenter:
                center = CGPoint(x: w * 0.5, y: h * 0.58)
            case .splitHorizontal:
                center = CGPoint(x: w * 0.76, y: h * 0.54)
            }
            let circleRect = CGRect(
                x: center.x - diameter * 0.5,
                y: center.y - diameter * 0.5,
                width: diameter,
                height: diameter
            )
            ctx.fillEllipse(in: circleRect)

        case .dotGrid:
            // Subtle architectural Swiss dot grid
            let step = max(24, min(w, h) * 0.042)
            let dotR = max(1.4, min(w, h) * 0.0024)
            let alpha: CGFloat = isDark(slide.backgroundColor1) ? 0.14 : 0.10
            ctx.setFillColor(CGColor(srgbRed: slide.textColor.r, green: slide.textColor.g, blue: slide.textColor.b, alpha: alpha))

            var y = step * 0.6
            while y < h {
                var x = step * 0.6
                while x < w {
                    ctx.fillEllipse(in: CGRect(x: x - dotR, y: y - dotR, width: dotR * 2, height: dotR * 2))
                    x += step
                }
                y += step
            }

        case .panoramicWave:
            // Continuous panoramic ribbon flowing seamlessly across Slide 0 -> 1 -> 2 -> N!
            let totalW = w * CGFloat(max(1, totalSlides))
            let slideOffsetX = w * CGFloat(slideIndex)
            let samples = 48

            let path = CGMutablePath()
            let baseY = h * (isLandscape ? 0.62 : 0.58)
            let amp = h * (isLandscape ? 0.16 : 0.11)

            for i in 0...samples {
                let localX = (CGFloat(i) / CGFloat(samples)) * w
                let globalT = (slideOffsetX + localX) / max(1, totalW)
                let waveY = baseY + sin(globalT * .pi * 2.0 * 1.15 - 0.4) * amp
                if i == 0 {
                    path.move(to: CGPoint(x: localX, y: waveY))
                } else {
                    path.addLine(to: CGPoint(x: localX, y: waveY))
                }
            }
            path.addLine(to: CGPoint(x: w, y: h))
            path.addLine(to: CGPoint(x: 0, y: h))
            path.closeSubpath()

            ctx.addPath(path)
            ctx.setFillColor(CGColor(srgbRed: slide.accentColor.r, green: slide.accentColor.g, blue: slide.accentColor.b, alpha: 0.16))
            ctx.fillPath()

            // Crisp top stroke along the continuous wave
            let strokePath = CGMutablePath()
            for i in 0...samples {
                let localX = (CGFloat(i) / CGFloat(samples)) * w
                let globalT = (slideOffsetX + localX) / max(1, totalW)
                let waveY = baseY + sin(globalT * .pi * 2.0 * 1.15 - 0.4) * amp
                if i == 0 {
                    strokePath.move(to: CGPoint(x: localX, y: waveY))
                } else {
                    strokePath.addLine(to: CGPoint(x: localX, y: waveY))
                }
            }
            ctx.addPath(strokePath)
            ctx.setStrokeColor(CGColor(srgbRed: slide.accentColor.r, green: slide.accentColor.g, blue: slide.accentColor.b, alpha: 0.32))
            ctx.setLineWidth(max(2.5, min(w, h) * 0.004))
            ctx.strokePath()
        }
    }

    // MARK: - Razor-Sharp Flat 2D Vector Device Frame

    private func drawFlat2DDevice(
        for slide: StoreSlide,
        in ctx: CGContext,
        canvas: CGRect,
        isLandscape: Bool
    ) {
        let spec = slide.deviceSpec
        let isLaptop = spec.formFactor == .laptop
        let deviceAspect = isLaptop ? CGFloat(spec.width * 1.12 / (spec.height * 1.08)) : CGFloat(spec.width / spec.height)
        let fullRect = computeDeviceRect(for: slide, deviceAspect: deviceAspect, in: canvas, isLandscape: isLandscape)
        let frameRect: CGRect
        if isLaptop {
            let lidW = fullRect.width / 1.12
            let lidH = fullRect.height * 0.90
            frameRect = CGRect(x: fullRect.midX - lidW * 0.5, y: fullRect.minY, width: lidW, height: lidH)
        } else {
            frameRect = fullRect
        }

        let cornerRatio = CGFloat(spec.cornerRadius / spec.width)
        let outerRadius = frameRect.width * cornerRatio
        let bezelW = frameRect.width * CGFloat(spec.bezel / spec.width) * (spec.formFactor == .phone ? 1.35 : 1.05)
        let screenRect = frameRect.insetBy(dx: bezelW, dy: bezelW)
        let screenRadius = max(4, outerRadius - bezelW * 0.85)

        ctx.saveGState()
        defer { ctx.restoreGState() }

        // Optional subtle 2D tilt from camera roll
        if abs(slide.cameraPose.roll) > 0.2 {
            let cx = frameRect.midX
            let cy = frameRect.midY
            ctx.translateBy(x: cx, y: cy)
            ctx.rotate(by: CGFloat(-slide.cameraPose.roll * .pi / 180.0))
            ctx.translateBy(x: -cx, y: -cy)
        }

        let outerPath = CGPath(roundedRect: frameRect, cornerWidth: outerRadius, cornerHeight: outerRadius, transform: nil)

        // Soft editorial drop shadow
        if slide.showShadow {
            ctx.saveGState()
            ctx.setShadow(
                offset: CGSize(width: 0, height: -frameRect.height * 0.025),
                blur: frameRect.width * 0.14,
                color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.28)
            )
            ctx.addPath(outerPath)
            ctx.setFillColor(CGColor(srgbRed: 0.08, green: 0.085, blue: 0.10, alpha: 1))
            ctx.fillPath()
            ctx.restoreGState()
        }

        // Outer metallic frame body
        ctx.addPath(outerPath)
        ctx.setFillColor(slide.finish.frameColor.cgColor)
        ctx.fillPath()

        // Inner glossy black bezel
        let bezelRect = frameRect.insetBy(dx: bezelW * 0.28, dy: bezelW * 0.28)
        let bezelPath = CGPath(roundedRect: bezelRect, cornerWidth: max(4, outerRadius - bezelW * 0.28), cornerHeight: max(4, outerRadius - bezelW * 0.28), transform: nil)
        ctx.addPath(bezelPath)
        ctx.setFillColor(CGColor(srgbRed: 0.05, green: 0.055, blue: 0.065, alpha: 1))
        ctx.fillPath()

        // Screen screenshot clipped neatly to rounded corners (zero intermediate allocation!)
        let screenPath = CGPath(roundedRect: screenRect, cornerWidth: screenRadius, cornerHeight: screenRadius, transform: nil)
        ctx.saveGState()
        ctx.addPath(screenPath)
        ctx.clip()

        if let src = slide.screenImage {
            ctx.setFillColor(CGColor(srgbRed: 0.05, green: 0.06, blue: 0.09, alpha: 1))
            ctx.fill(screenRect)

            let srcW = CGFloat(src.width)
            let srcH = CGFloat(src.height)
            let scale: CGFloat = slide.screenContentMode == .fill
                ? max(screenRect.width / max(1, srcW), screenRect.height / max(1, srcH))
                : min(screenRect.width / max(1, srcW), screenRect.height / max(1, srcH))
            let drawW = srcW * scale
            let drawH = srcH * scale
            let drawX = screenRect.midX - drawW * 0.5
            let drawY = screenRect.midY - drawH * 0.5

            ctx.saveGState()
            ctx.interpolationQuality = .high
            ctx.translateBy(x: drawX, y: drawY + drawH)
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(src, in: CGRect(x: 0, y: 0, width: drawW, height: drawH))
            ctx.restoreGState()

            // Optional subtle diagonal sheen for 2D vector frame
            if slide.glassReflection && slide.glassReflectionStrength > 0.01 {
                let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
                let maxAlpha = CGFloat(min(1.0, slide.glassReflectionStrength)) * 0.14
                let colors: [CGColor] = [
                    CGColor(srgbRed: 1, green: 1, blue: 1, alpha: maxAlpha),
                    CGColor(srgbRed: 1, green: 1, blue: 1, alpha: maxAlpha * 0.35),
                    CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.0)
                ]
                if let g = CGGradient(colorsSpace: colorSpace, colors: colors as CFArray, locations: [0, 0.38, 0.62]) {
                    ctx.saveGState()
                    ctx.setBlendMode(.screen)
                    ctx.drawLinearGradient(
                        g,
                        start: CGPoint(x: screenRect.minX, y: screenRect.minY),
                        end: CGPoint(x: screenRect.maxX * 0.9, y: screenRect.maxY * 0.75),
                        options: []
                    )
                    ctx.restoreGState()
                }
            }
        } else {
            ctx.setFillColor(CGColor(srgbRed: 0.1, green: 0.1, blue: 0.12, alpha: 1))
            ctx.fill(screenRect)
        }
        ctx.restoreGState()

        // Subtle cutout (Dynamic Island or punch-hole)
        ctx.setFillColor(CGColor(srgbRed: 0.03, green: 0.03, blue: 0.04, alpha: 1))
        switch spec.cutout {
        case .dynamicIsland:
            let pillW = screenRect.width * 0.29
            let pillH = screenRect.width * 0.082
            let pillRect = CGRect(
                x: screenRect.midX - pillW * 0.5,
                y: screenRect.minY + screenRect.width * 0.045,
                width: pillW,
                height: pillH
            )
            ctx.addPath(CGPath(roundedRect: pillRect, cornerWidth: pillH * 0.5, cornerHeight: pillH * 0.5, transform: nil))
            ctx.fillPath()
        case .punchHole:
            let d = screenRect.width * 0.056
            ctx.fillEllipse(in: CGRect(
                x: screenRect.midX - d * 0.5,
                y: screenRect.minY + screenRect.width * 0.045,
                width: d,
                height: d
            ))
        case .macNotch:
            let notchW = screenRect.width * 0.12
            let notchH = screenRect.height * 0.032
            let notchRect = CGRect(x: screenRect.midX - notchW * 0.5, y: screenRect.minY, width: notchW, height: notchH)
            ctx.addPath(CGPath(roundedRect: notchRect, cornerWidth: notchH * 0.28, cornerHeight: notchH * 0.28, transform: nil))
            ctx.fillPath()
        case .none:
            break
        }

        // Crisp 1px outer rim highlight
        ctx.addPath(outerPath)
        ctx.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.22))
        ctx.setLineWidth(max(1.5, frameRect.width * 0.004))
        ctx.strokePath()

        // MacBook Pro wide metallic aluminum base lip beneath the display lid
        if isLaptop {
            let baseH = max(8, fullRect.height * 0.085)
            let baseRect = CGRect(x: fullRect.minX, y: frameRect.maxY - baseH * 0.12, width: fullRect.width, height: baseH)
            let basePath = CGPath(roundedRect: baseRect, cornerWidth: baseH * 0.45, cornerHeight: baseH * 0.45, transform: nil)
            ctx.addPath(basePath)
            ctx.setFillColor(slide.finish.frameColor.cgColor)
            ctx.fillPath()
            // Thumb scoop recess in center of base lip
            let scoopW = baseRect.width * 0.14
            let scoopH = baseH * 0.36
            let scoopRect = CGRect(x: baseRect.midX - scoopW * 0.5, y: baseRect.minY, width: scoopW, height: scoopH)
            ctx.addPath(CGPath(roundedRect: scoopRect, cornerWidth: scoopH * 0.5, cornerHeight: scoopH * 0.5, transform: nil))
            ctx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.32))
            ctx.fillPath()
        }
    }

    // MARK: - Layout Math (Aspect-Aware & Zero Clipping!)

    private func effectiveLayout(for slide: StoreSlide, isLandscape: Bool) -> SlideLayoutTemplate {
        if isLandscape && slide.layout != .splitHorizontal {
            return .splitHorizontal
        }
        return slide.layout
    }

    private func computeDeviceRect(
        for slide: StoreSlide,
        deviceAspect: CGFloat,
        in rect: CGRect,
        isLandscape: Bool
    ) -> CGRect {
        let w = rect.width
        let h = rect.height
        let scale = CGFloat(slide.deviceScale)
        let offsetX = CGFloat(slide.deviceOffsetX) * w
        let offsetY = CGFloat(slide.deviceOffsetY) * h

        let targetH: CGFloat
        let targetW: CGFloat
        let centerX: CGFloat
        let centerY: CGFloat

        switch effectiveLayout(for: slide, isLandscape: isLandscape) {
        case .topTextBottomDevice:
            // Device sits cleanly below headline, peeking gracefully near bottom without cutting off the top
            let boxH = h * 0.67 * scale
            let boxW = w * 0.78 * scale
            let fitted = fitAspect(deviceAspect, insideWidth: boxW, height: boxH)
            targetW = fitted.width
            targetH = fitted.height
            centerX = w * 0.5 + offsetX
            centerY = h * 0.685 + offsetY

        case .bottomTextTopDevice:
            let boxH = h * 0.65 * scale
            let boxW = w * 0.78 * scale
            let fitted = fitAspect(deviceAspect, insideWidth: boxW, height: boxH)
            targetW = fitted.width
            targetH = fitted.height
            centerX = w * 0.5 + offsetX
            centerY = h * 0.355 + offsetY

        case .heroCenter:
            let boxH = h * 0.62 * scale
            let boxW = w * 0.74 * scale
            let fitted = fitAspect(deviceAspect, insideWidth: boxW, height: boxH)
            targetW = fitted.width
            targetH = fitted.height
            centerX = w * 0.5 + offsetX
            centerY = h * 0.59 + offsetY

        case .splitHorizontal:
            if isLandscape {
                // Google Play Feature Graphic (1024×500): phone fits ENTIRELY inside height cleanly or peeks smoothly at bottom with full top visible!
                let boxH = h * 0.86 * scale
                let boxW = w * 0.36 * scale
                let fitted = fitAspect(deviceAspect, insideWidth: boxW, height: boxH)
                targetW = fitted.width
                targetH = fitted.height
                centerX = w * 0.77 + offsetX
                centerY = h * 0.52 + offsetY
            } else {
                let boxH = h * 0.60 * scale
                let boxW = w * 0.62 * scale
                let fitted = fitAspect(deviceAspect, insideWidth: boxW, height: boxH)
                targetW = fitted.width
                targetH = fitted.height
                centerX = w * 0.64 + offsetX
                centerY = h * 0.60 + offsetY
            }
        }

        return CGRect(
            x: centerX - targetW * 0.5,
            y: centerY - targetH * 0.5,
            width: targetW,
            height: targetH
        )
    }

    private func fitAspect(_ aspect: CGFloat, insideWidth maxW: CGFloat, height maxH: CGFloat) -> CGSize {
        let safeAspect = max(0.25, min(3.0, aspect))
        let hFromW = maxW / safeAspect
        if hFromW <= maxH {
            return CGSize(width: maxW, height: hFromW)
        } else {
            return CGSize(width: maxH * safeAspect, height: maxH)
        }
    }

    // MARK: - Editorial Typography with `*accent*` Inline Highlight

    private func drawTypography(
        for slide: StoreSlide,
        in ctx: CGContext,
        canvas: CGRect,
        isLandscape: Bool
    ) {
        let layout = effectiveLayout(for: slide, isLandscape: isLandscape)
        let w = canvas.width
        let h = canvas.height
        let minDim = min(w, h)
        let fontScale = CGFloat(slide.headlineScale)

        let textRect: CGRect
        let alignment: NSTextAlignment
        let headlineSize: CGFloat
        let subtitleSize: CGFloat
        let eyebrowSize: CGFloat

        switch layout {
        case .topTextBottomDevice:
            let padX = w * 0.085
            textRect = CGRect(x: padX, y: h * 0.062, width: w - padX * 2, height: h * 0.26)
            alignment = slide.textAlignment == .center ? .center : .left
            headlineSize = minDim * 0.082 * fontScale
            subtitleSize = minDim * 0.032 * fontScale
            eyebrowSize = minDim * 0.023 * fontScale

        case .bottomTextTopDevice:
            let padX = w * 0.085
            textRect = CGRect(x: padX, y: h * 0.72, width: w - padX * 2, height: h * 0.24)
            alignment = slide.textAlignment == .center ? .center : .left
            headlineSize = minDim * 0.078 * fontScale
            subtitleSize = minDim * 0.031 * fontScale
            eyebrowSize = minDim * 0.023 * fontScale

        case .heroCenter:
            let padX = w * 0.085
            textRect = CGRect(x: padX, y: h * 0.056, width: w - padX * 2, height: h * 0.22)
            alignment = slide.textAlignment == .center ? .center : .left
            headlineSize = minDim * 0.076 * fontScale
            subtitleSize = minDim * 0.030 * fontScale
            eyebrowSize = minDim * 0.022 * fontScale

        case .splitHorizontal:
            if isLandscape {
                let padX = w * 0.068
                textRect = CGRect(x: padX, y: h * 0.16, width: w * 0.50, height: h * 0.70)
                alignment = .left
                headlineSize = h * 0.125 * fontScale
                subtitleSize = h * 0.050 * fontScale
                eyebrowSize = h * 0.034 * fontScale
            } else {
                let padX = w * 0.08
                textRect = CGRect(x: padX, y: h * 0.085, width: w * 0.62, height: h * 0.28)
                alignment = .left
                headlineSize = minDim * 0.076 * fontScale
                subtitleSize = minDim * 0.030 * fontScale
                eyebrowSize = minDim * 0.022 * fontScale
            }
        }

        let prevContext = NSGraphicsContext.current
        let nsContext = NSGraphicsContext(cgContext: ctx, flipped: true)
        NSGraphicsContext.current = nsContext
        defer { NSGraphicsContext.current = prevContext }

        var cursorY = textRect.minY

        // Optional clean typographic eyebrow (plain tracked accent text — NO cliché pill box!)
        let trimmedEyebrow = slide.eyebrow.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedEyebrow.isEmpty {
            let para = NSMutableParagraphStyle()
            para.alignment = alignment
            let font = NSFont.systemFont(ofSize: max(11, eyebrowSize), weight: .bold)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: slide.accentColor.nsColor,
                .paragraphStyle: para,
                .kern: eyebrowSize * 0.12
            ]
            let attr = NSAttributedString(string: trimmedEyebrow.uppercased(), attributes: attrs)
            let bounds = attr.boundingRect(with: CGSize(width: textRect.width, height: 80), options: [.usesLineFragmentOrigin])
            attr.draw(with: CGRect(x: textRect.minX, y: cursorY, width: textRect.width, height: ceil(bounds.height) + 4), options: [.usesLineFragmentOrigin])
            cursorY += ceil(bounds.height) + headlineSize * 0.22
        }

        // Headline with `*highlighted*` inline accent support
        let trimmedHeadline = slide.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedHeadline.isEmpty {
            let para = NSMutableParagraphStyle()
            para.alignment = alignment
            para.lineHeightMultiple = 1.02

            let font = slide.fontFamily.headlineFont(size: max(18, headlineSize))
            let attrHeadline = parseAccentAttributedString(
                trimmedHeadline,
                font: font,
                baseColor: slide.textColor.nsColor,
                accentColor: slide.accentColor.nsColor,
                paragraphStyle: para,
                kern: -headlineSize * 0.028
            )
            let bounds = attrHeadline.boundingRect(
                with: CGSize(width: textRect.width, height: textRect.height),
                options: [.usesLineFragmentOrigin, .usesFontLeading]
            )
            let drawRect = CGRect(x: textRect.minX, y: cursorY, width: textRect.width, height: ceil(bounds.height) + 6)
            attrHeadline.draw(with: drawRect, options: [.usesLineFragmentOrigin, .usesFontLeading])
            cursorY += ceil(bounds.height) + subtitleSize * 0.55
        }

        // Subtitle
        let trimmedSubtitle = slide.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedSubtitle.isEmpty {
            let para = NSMutableParagraphStyle()
            para.alignment = alignment
            para.lineHeightMultiple = 1.26

            let subFont = slide.fontFamily.subtitleFont(size: max(12, subtitleSize))
            let subColor = NSColor(
                srgbRed: slide.textColor.r,
                green: slide.textColor.g,
                blue: slide.textColor.b,
                alpha: 0.72
            )
            let subAttrs: [NSAttributedString.Key: Any] = [
                .font: subFont,
                .foregroundColor: subColor,
                .paragraphStyle: para
            ]
            let attrSub = NSAttributedString(string: trimmedSubtitle, attributes: subAttrs)
            let drawRect = CGRect(x: textRect.minX, y: cursorY, width: textRect.width, height: max(40, textRect.maxY - cursorY))
            attrSub.draw(with: drawRect, options: [.usesLineFragmentOrigin, .usesFontLeading])
        }
    }

    /// Parses `*word*` segments into accent-colored spans cleanly without showing literal asterisks.
    private func parseAccentAttributedString(
        _ input: String,
        font: NSFont,
        baseColor: NSColor,
        accentColor: NSColor,
        paragraphStyle: NSParagraphStyle,
        kern: CGFloat
    ) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let baseAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: baseColor,
            .paragraphStyle: paragraphStyle,
            .kern: kern
        ]
        let accentAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: accentColor,
            .paragraphStyle: paragraphStyle,
            .kern: kern
        ]

        let parts = input.components(separatedBy: "*")
        for (idx, part) in parts.enumerated() where !part.isEmpty {
            let isAccented = (idx % 2 == 1) && (idx < parts.count - 1)
            result.append(NSAttributedString(string: part, attributes: isAccented ? accentAttrs : baseAttrs))
        }
        return result
    }

    // MARK: - Alpha Bounding-Box Auto-Crop (Guarantees Zero Clipping!)

    private func trimTransparentMargins(_ image: CGImage, paddingFraction: CGFloat) -> CGImage? {
        let w = image.width
        let h = image.height
        let bytesPerRow = w * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * h)

        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &pixels,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))

        var minX = w
        var minY = h
        var maxX = 0
        var maxY = 0
        let alphaThreshold: UInt8 = 6

        // Stride by 2px for ultra-fast scan (~1ms at 1400px)
        for y in stride(from: 0, to: h, by: 2) {
            let rowOffset = y * bytesPerRow
            for x in stride(from: 0, to: w, by: 2) {
                if pixels[rowOffset + x * 4 + 3] > alphaThreshold {
                    if x < minX { minX = x }
                    if x > maxX { maxX = x }
                    if y < minY { minY = y }
                    if y > maxY { maxY = y }
                }
            }
        }

        guard maxX > minX, maxY > minY else { return nil }

        let padX = Int(CGFloat(maxX - minX) * paddingFraction)
        let padY = Int(CGFloat(maxY - minY) * paddingFraction)
        let cropX = max(0, minX - padX)
        let cropY = max(0, minY - padY)
        let cropW = min(w - cropX, (maxX - minX) + padX * 2 + 2)
        let cropH = min(h - cropY, (maxY - minY) + padY * 2 + 2)

        return image.cropping(to: CGRect(x: cropX, y: cropY, width: cropW, height: cropH))
    }

    private func isDark(_ color: RGBAColor) -> Bool {
        let luminance = 0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b
        return luminance < 0.45
    }

    private func sanitizedSlug(from text: String, fallback: String) -> String {
        let lower = text.folding(options: .diacriticInsensitive, locale: .current).lowercased()
        let allowed = lower.map { ch -> Character in
            (ch.isLetter || ch.isNumber) ? ch : "-"
        }
        let collapsed = String(allowed)
            .split(separator: "-")
            .prefix(4)
            .joined(separator: "-")
        return collapsed.isEmpty ? fallback : collapsed
    }
}
