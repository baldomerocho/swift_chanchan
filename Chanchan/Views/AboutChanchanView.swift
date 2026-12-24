import SwiftUI

struct AboutChanchanView: View {
    private let gold = Color(red: 0.831, green: 0.725, blue: 0.471)
    private let borderGold = Color(red: 0.729, green: 0.647, blue: 0.424)
    private let jadeGlow = Color(red: 0.16, green: 0.58, blue: 0.42)
    private let coolMist = Color(red: 0.725, green: 0.780, blue: 0.757)
    private let offWhite = Color(red: 0.961, green: 0.969, blue: 0.965)
    private let obsidian = Color(red: 0.028, green: 0.045, blue: 0.040)

    private let pills = ["Swift 6 + Metal", "RealityKit 3D", "MCP Server", "GPL-3.0"]

    private var versionString: String {
        let info = Bundle.main.infoDictionary
        let short = (info?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
        if let build = info?["CFBundleVersion"] as? String, !build.isEmpty {
            return "v\(short) (\(build))"
        }
        return "v\(short)"
    }

    var body: some View {
        ZStack {
            obsidian

            Image("AboutBackdrop")
                .resizable()
                .scaledToFill()
                .frame(width: 760, height: 310)
                .clipped()

            // Left-to-right readability gradient scrim matching the README banner
            LinearGradient(
                stops: [
                    .init(color: obsidian.opacity(0.24), location: 0.0),
                    .init(color: obsidian.opacity(0.58), location: 0.50),
                    .init(color: obsidian.opacity(0.46), location: 1.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )

            HStack(spacing: 32) {
                // Floating transparent jade twins emblem (no gray square)
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    jadeGlow.opacity(0.34),
                                    jadeGlow.opacity(0.14),
                                    .clear
                                ],
                                center: .center,
                                startRadius: 12,
                                endRadius: 125
                            )
                        )
                        .frame(width: 220, height: 220)

                    Image("JadeEmblem")
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 182, height: 182)
                        .shadow(color: .black.opacity(0.68), radius: 22, x: 0, y: 12)
                }
                .padding(.leading, 36)

                // Right-hand typography stack
                VStack(alignment: .leading, spacing: 0) {
                    Text("ESTUDIO NATIVO MACOS · EDICIÓN JADE POPOL VUH")
                        .font(.system(size: 10.5, weight: .semibold))
                        .tracking(1.7)
                        .foregroundStyle(gold.opacity(0.95))

                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text("Chanchan")
                            .font(.system(size: 38, weight: .bold))
                            .tracking(-0.9)
                            .foregroundStyle(offWhite)

                        Text(versionString)
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(gold)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3.5)
                            .background(
                                Capsule()
                                    .fill(Color(red: 0.086, green: 0.227, blue: 0.173).opacity(0.65))
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(borderGold.opacity(0.42), lineWidth: 1)
                            )
                            .alignmentGuide(.firstTextBaseline) { d in d[.bottom] + 4 }
                    }
                    .padding(.top, 6)

                    Text("Mockups 3D, Videos Animados y Capturas para Tiendas")
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(coolMist.opacity(0.98))
                        .padding(.top, 6)

                    HStack(spacing: 8) {
                        ForEach(pills, id: \.self) { label in
                            Text(label)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Color(red: 0.886, green: 0.937, blue: 0.914))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule()
                                        .fill(Color(red: 0.086, green: 0.227, blue: 0.173).opacity(0.68))
                                )
                                .overlay(
                                    Capsule()
                                        .strokeBorder(Color(red: 0.549, green: 0.784, blue: 0.667).opacity(0.34), lineWidth: 1)
                                )
                        }
                    }
                    .padding(.top, 16)

                    Rectangle()
                        .fill(borderGold.opacity(0.22))
                        .frame(height: 1)
                        .padding(.top, 20)
                        .padding(.trailing, 42)

                    HStack(spacing: 16) {
                        Link(destination: URL(string: "https://github.com/baldomerocho/swift_chanchan")!) {
                            Label("GitHub", systemImage: "arrow.up.right.square")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Color(red: 0.886, green: 0.937, blue: 0.914))
                        }
                        .buttonStyle(.plain)
.focusEffectDisabled()

                        Link(destination: URL(string: "https://github.com/baldomerocho/swift_chanchan/blob/main/LICENSE")!) {
                            Label("Licencia GPL-3.0", systemImage: "doc.text")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(coolMist)
                        }
                        .buttonStyle(.plain)
.focusEffectDisabled()

                        Spacer()

                        Text("«Chanchan» — similar en lengua maya")
                            .font(.system(size: 11, weight: .regular).italic())
                            .foregroundStyle(gold.opacity(0.76))
                            .padding(.trailing, 42)
                    }
                    .padding(.top, 12)
                }
                .padding(.top, 10)
            }
        }
        .frame(width: 760, height: 310)
        .clipped()
        .overlay(
            Rectangle()
                .strokeBorder(borderGold.opacity(0.32), lineWidth: 1)
        )
    }
}
