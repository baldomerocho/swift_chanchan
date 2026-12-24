import SwiftUI

/// Bespoke macOS obsidian + Mayan jade design system inspired by Pixelmator Pro, Screen Studio, and Spline.
/// Eliminates nested "AI card soup" and disables stuck system focus-ring rectangles on custom controls.
enum StudioPalette {
    static let canvasWell = Color(red: 0.055, green: 0.067, blue: 0.063)       // #0E1110
    static let chrome = Color(red: 0.082, green: 0.096, blue: 0.092)           // #151817
    static let chromeElevated = Color(red: 0.114, green: 0.133, blue: 0.127)   // #1D2220
    static let chromeHover = Color(red: 0.145, green: 0.168, blue: 0.160)      // #252B29

    static let hairline = Color.white.opacity(0.075)
    static let hairlineStrong = Color.white.opacity(0.13)

    static let jade = Color(red: 0.180, green: 0.627, blue: 0.459)             // #2EA075
    static let jadeBright = Color(red: 0.306, green: 0.769, blue: 0.580)       // #4EC494
    static let jadeFill = Color(red: 0.180, green: 0.627, blue: 0.459).opacity(0.16)
    static let gold = Color(red: 0.831, green: 0.725, blue: 0.471)             // #D4B978
    static let teal = Color(red: 0.360, green: 0.680, blue: 0.720)

    static let textPrimary = Color(red: 0.949, green: 0.965, blue: 0.957)      // #F2F6F4
    static let textSecondary = Color(red: 0.580, green: 0.635, blue: 0.612)    // #94A29C
    static let textMuted = Color(red: 0.420, green: 0.475, blue: 0.455)        // #6B7974
    static let valueText = Color(red: 0.839, green: 0.878, blue: 0.863)        // #D6E0DC
}

// MARK: - Hairline-Divided Pro Inspector Section (Pixelmator Pro / Figma style)

struct StudioSection<Trailing: View, Content: View>: View {
    let title: String
    let trailing: Trailing
    let content: Content

    init(
        _ title: String,
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(StudioPalette.textSecondary)
                Spacer(minLength: 4)
                trailing
            }
            content
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(StudioPalette.hairline)
                .frame(height: 1)
        }
    }
}

extension StudioSection where Trailing == EmptyView {
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.init(title, trailing: { EmptyView() }, content: content)
    }
}

// MARK: - Selectable Tile Button (Zero stuck focus ring + smooth hover)

struct StudioSelectTile: View {
    let title: String
    var symbolName: String? = nil
    var swatch: AnyView? = nil
    let isSelected: Bool
    var alignment: Alignment = .center
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let swatch {
                    swatch
                } else if let symbolName {
                    Image(systemName: symbolName)
                        .font(.system(size: 10.5, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? StudioPalette.jadeBright : StudioPalette.textSecondary)
                }
                Text(title)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? StudioPalette.textPrimary : StudioPalette.valueText)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if alignment == .leading {
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, alignment: alignment)
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background(
                backgroundFill,
                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(
                        isSelected ? StudioPalette.jadeBright.opacity(0.55) : (isHovered ? StudioPalette.hairlineStrong : StudioPalette.hairline),
                        lineWidth: 1
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovered = hovering
            }
        }
    }

    private var backgroundFill: Color {
        if isSelected { return StudioPalette.jadeFill }
        return isHovered ? StudioPalette.chromeHover : StudioPalette.chromeElevated
    }
}

// MARK: - Precision Slim Scrubber Slider (Spline / Screen Studio style)

struct StudioScrubberSlider: View {
    let label: String
    @Binding var value: Float
    let range: ClosedRange<Float>
    let format: String
    var defaultValue: Float? = nil

    @State private var isHovered = false
    @State private var isDragging = false

    private var fraction: CGFloat {
        let span = max(1e-6, range.upperBound - range.lowerBound)
        return CGFloat(max(0, min(1, (value - range.lowerBound) / span)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(label)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isDragging ? StudioPalette.textPrimary : StudioPalette.textSecondary)
                    .lineLimit(1)

                Spacer()

                Text(String(format: format, value))
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(isDragging ? StudioPalette.jadeBright : StudioPalette.valueText)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        StudioPalette.chromeElevated,
                        in: RoundedRectangle(cornerRadius: 4, style: .continuous)
                    )
            }

            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let knobSize: CGFloat = (isDragging || isHovered) ? 12 : 10
                let thumbX = min(max(0, fraction * width), width)

                ZStack(alignment: .leading) {
                    // Track background
                    Capsule()
                        .fill(Color.white.opacity(0.11))
                        .frame(height: 3)

                    // Active filled track
                    Capsule()
                        .fill(isDragging ? StudioPalette.jadeBright : StudioPalette.jade)
                        .frame(width: max(0, thumbX), height: 3)

                    // Precision thumb
                    Circle()
                        .fill(StudioPalette.textPrimary)
                        .frame(width: knobSize, height: knobSize)
                        .shadow(color: .black.opacity(0.45), radius: 2, y: 1)
                        .overlay(
                            Circle()
                                .strokeBorder(StudioPalette.jade.opacity(isDragging ? 0.9 : 0.0), lineWidth: 1.5)
                        )
                        .position(x: max(knobSize * 0.5, min(width - knobSize * 0.5, thumbX)), y: geo.size.height * 0.5)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            isDragging = true
                            let pct = max(0, min(1, gesture.location.x / width))
                            let next = range.lowerBound + Float(pct) * (range.upperBound - range.lowerBound)
                            value = next
                        }
                        .onEnded { _ in
                            isDragging = false
                        }
                )
            }
            .frame(height: 16)
            .onHover { hovering in
                withAnimation(.easeOut(duration: 0.12)) {
                    isHovered = hovering
                }
            }
            .onTapGesture(count: 2) {
                if let defaultValue {
                    value = defaultValue
                }
            }
        }
        .focusEffectDisabled()
    }
}

// MARK: - Compact Studio Toggle Row

struct StudioToggleRow: View {
    let label: String
    @Binding var isOn: Bool

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(StudioPalette.valueText)
            Spacer()
            Toggle(label, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(StudioPalette.jade)
                .focusEffectDisabled()
        }
        .contentShape(Rectangle())
        .onTapGesture {
            isOn.toggle()
        }
    }
}

// MARK: - Clean Icon Button (Zero stuck focus ring + subtle hover pill)

struct StudioIconButton: View {
    let symbolName: String
    var isActive: Bool = false
    var size: CGFloat = 26
    var iconSize: CGFloat = 11.5
    var helpText: String? = nil
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        let btn = Button(action: action) {
            Image(systemName: symbolName)
                .font(.system(size: iconSize, weight: isActive ? .semibold : .medium))
                .foregroundStyle(isActive ? StudioPalette.jadeBright : (isHovered ? StudioPalette.textPrimary : StudioPalette.textSecondary))
                .frame(width: size, height: size)
                .background(
                    isActive ? StudioPalette.jadeFill : (isHovered ? Color.white.opacity(0.08) : Color.clear),
                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovered = hovering
            }
        }

        if let helpText {
            btn.help(helpText)
        } else {
            btn
        }
    }
}

// MARK: - Clean Subtle Secondary Button (Replaces chunky system bordered buttons in inspector)

struct StudioActionButton: View {
    let title: String
    var symbolName: String? = nil
    var prominent: Bool = false
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let symbolName {
                    Image(systemName: symbolName)
                        .font(.system(size: 11, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(prominent ? Color(red: 0.04, green: 0.09, blue: 0.07) : StudioPalette.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                prominent
                    ? (isHovered ? StudioPalette.jadeBright : StudioPalette.jade)
                    : (isHovered ? StudioPalette.chromeHover : StudioPalette.chromeElevated),
                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(prominent ? Color.clear : (isHovered ? StudioPalette.hairlineStrong : StudioPalette.hairline), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovered = hovering
            }
        }
    }
}

// MARK: - Clean Segmented Strip (Zero focus ring)

struct StudioSegmentedPicker<T: Identifiable & Hashable>: View {
    let options: [T]
    @Binding var selection: T
    let title: (T) -> String
    var symbol: ((T) -> String)? = nil

    @Namespace private var pillNamespace

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { item in
                let isSelected = selection == item
                Button {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                        selection = item
                    }
                } label: {
                    HStack(spacing: 4) {
                        if let sym = symbol?(item) {
                            Image(systemName: sym)
                                .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
                        }
                        Text(title(item))
                            .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(isSelected ? StudioPalette.textPrimary : StudioPalette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5.5)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                .fill(Color.white.opacity(0.11))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5)
                                )
                                .matchedGeometryEffect(id: "studio_seg_pill", in: pillNamespace)
                        }
                    }
                    .contentShape(RoundedRectangle(cornerRadius: 5.5, style: .continuous))
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
            }
        }
        .padding(3)
        .background(StudioPalette.canvasWell, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(StudioPalette.hairline, lineWidth: 1)
        )
    }
}
