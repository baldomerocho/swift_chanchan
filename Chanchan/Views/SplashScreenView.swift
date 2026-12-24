import SwiftUI

struct SplashScreenView: View {
    let onDismiss: () -> Void

    @State private var appeared = false
    @State private var shimmerOffset: CGFloat = -1.0
    @State private var didDismiss = false

    private let gold = Color(red: 0.831, green: 0.725, blue: 0.471)
    private let jadeGlow = Color(red: 0.16, green: 0.58, blue: 0.42)
    private let coolMist = Color(red: 0.725, green: 0.780, blue: 0.757)
    private let offWhite = Color(red: 0.961, green: 0.969, blue: 0.965)
    private let obsidian = Color(red: 0.025, green: 0.040, blue: 0.036)

    var body: some View {
        ZStack {
            obsidian

            Image("AboutBackdrop")
                .resizable()
                .scaledToFill()
                .scaleEffect(appeared ? 1.0 : 1.04)
                .opacity(0.92)
                .ignoresSafeArea()

            // Dark radial vignette scrim for calm studio depth
            RadialGradient(
                colors: [
                    obsidian.opacity(0.28),
                    obsidian.opacity(0.72),
                    obsidian.opacity(0.88)
                ],
                center: .center,
                startRadius: 110,
                endRadius: 680
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                ZStack {
                    // Ambient emerald halo behind the jade plaque
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    jadeGlow.opacity(appeared ? 0.36 : 0.08),
                                    jadeGlow.opacity(appeared ? 0.14 : 0.0),
                                    .clear
                                ],
                                center: .center,
                                startRadius: 16,
                                endRadius: 170
                            )
                        )
                        .frame(width: 340, height: 340)
                        .scaleEffect(appeared ? 1.0 : 0.82)

                    Image("JadeEmblem")
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 196, height: 196)
                        .shadow(color: .black.opacity(0.68), radius: 28, x: 0, y: 14)
                        .scaleEffect(appeared ? 1.0 : 0.88)
                        .opacity(appeared ? 1.0 : 0.0)
                }

                VStack(spacing: 8) {
                    Text("ESTUDIO NATIVO MACOS · EDICIÓN JADE POPOL VUH")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(2.0)
                        .foregroundStyle(gold.opacity(0.95))

                    Text("Chanchan")
                        .font(.system(size: 44, weight: .bold))
                        .tracking(-1.0)
                        .foregroundStyle(offWhite)

                    Text("Mockups 3D · Videos Animados · Capturas para Tiendas")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(coolMist.opacity(0.95))
                }
                .offset(y: appeared ? 0 : 12)
                .opacity(appeared ? 1.0 : 0.0)
                .padding(.top, 12)

                // Subtle animated jade-gold progress capsule
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.10))
                        .frame(width: 160, height: 3)

                    GeometryReader { geo in
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [jadeGlow.opacity(0.2), Color(red: 0.52, green: 0.82, blue: 0.67), gold],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: 68, height: 3)
                            .offset(x: shimmerOffset * (geo.size.width + 68) - 68)
                    }
                    .frame(width: 160, height: 3)
                    .clipShape(Capsule())
                }
                .opacity(appeared ? 1.0 : 0.0)
                .padding(.top, 26)

                Spacer()

                Text("«Chanchan» — similar en lengua maya")
                    .font(.system(size: 12, weight: .regular).italic())
                    .foregroundStyle(gold.opacity(0.76))
                    .opacity(appeared ? 1.0 : 0.0)
                    .padding(.bottom, 26)
            }
            .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            dismissOnce()
        }
        .task {
            withAnimation(.spring(response: 0.72, dampingFraction: 0.82)) {
                appeared = true
            }
            withAnimation(.easeInOut(duration: 1.15).repeatForever(autoreverses: false)) {
                shimmerOffset = 1.0
            }
            try? await Task.sleep(for: .seconds(1.65))
            if !Task.isCancelled {
                dismissOnce()
            }
        }
    }

    @MainActor
    private func dismissOnce() {
        guard !didDismiss else { return }
        didDismiss = true
        onDismiss()
    }
}
