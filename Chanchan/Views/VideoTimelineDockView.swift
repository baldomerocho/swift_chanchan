import SwiftUI

/// Classic NLE-style docked video timeline editor (Transport + Time Ruler + Playhead + 3 visual tracks:
/// Camera Keyframes, Text Overlay Clip with drag/trim handles, and Screen Media track).
struct VideoTimelineDockView: View {
    @Bindable var state: MockupSceneState

    @State private var selectedKeyframeID: UUID?
    @State private var dragBaseAppear: Double?
    @State private var dragBaseDisappear: Double?

    private let trackHeaderWidth: CGFloat = 122
    private let trackRowHeight: CGFloat = 34
    private let rulerHeight: CGFloat = 24

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            transportBar
            Divider()

            HStack(spacing: 0) {
                // Track Headers column
                VStack(spacing: 0) {
                    Color.clear
                        .frame(height: rulerHeight)
                        .overlay(alignment: .leading) {
                            Text("PISTAS")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.tertiary)
                                .padding(.leading, 12)
                        }
                    Divider()

                    trackHeader(
                        title: "Cámara 3D",
                        symbol: "video.fill",
                        tint: .indigo,
                        trailingAction: {
                            Button {
                                state.addKeyframeAtCurrentTime()
                            } label: {
                                Image(systemName: "plus.diamond.fill")
                                    .font(.caption2)
                            }
                            .buttonStyle(.borderless)
                            .help("Añadir keyframe en el cabezal")
                        }
                    )
                    Divider()

                    trackHeader(
                        title: "Títulos",
                        symbol: "textformat.alt",
                        tint: .orange,
                        trailingAction: {
                            Button {
                                state.textOverlay.isEnabled.toggle()
                            } label: {
                                Image(systemName: state.textOverlay.isEnabled ? "eye.fill" : "eye.slash")
                                    .font(.caption2)
                                    .foregroundStyle(state.textOverlay.isEnabled ? .primary : .secondary)
                            }
                            .buttonStyle(.borderless)
                            .help("Mostrar u ocultar títulos en video")
                        }
                    )
                    Divider()

                    trackHeader(
                        title: "Pantalla",
                        symbol: state.screenVideoURL != nil ? "film.fill" : "photo.fill",
                        tint: .teal,
                        trailingAction: {
                            Button {
                                state.requestOpenScreenPicker = true
                            } label: {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.caption2)
                            }
                            .buttonStyle(.borderless)
                            .help("Cambiar imagen o video de pantalla")
                        }
                    )
                }
                .frame(width: trackHeaderWidth)
                .background(Color.primary.opacity(0.03))

                Divider()

                // Interactive Timeline Lanes + Ruler + Continuous Playhead
                GeometryReader { geo in
                    let laneW = max(120, geo.size.width)
                    let playheadX = laneW * CGFloat(max(0, min(1, state.animationProgress)))

                    ZStack(alignment: .topLeading) {
                        VStack(spacing: 0) {
                            timeRuler(width: laneW)
                            Divider()
                            cameraTrackLane(width: laneW)
                            Divider()
                            titlesTrackLane(width: laneW)
                            Divider()
                            screenTrackLane(width: laneW)
                        }

                        // Vertical Playhead spanning ruler + all 3 tracks
                        Rectangle()
                            .fill(Color.accentColor)
                            .frame(width: 2, height: rulerHeight + trackRowHeight * 3 + 3)
                            .offset(x: playheadX - 1, y: 0)
                            .allowsHitTesting(false)

                        // Scrubber triangle cap on ruler
                        Image(systemName: "arrowtriangle.down.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(Color.accentColor)
                            .offset(x: playheadX - 5, y: 0)
                            .allowsHitTesting(false)
                    }
                }
                .frame(height: rulerHeight + trackRowHeight * 3 + 3)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Transport Header

    private var transportBar: some View {
        HStack(spacing: 10) {
            // Transport controls
            HStack(spacing: 4) {
                Button {
                    state.isPlayingAnimation = false
                    state.scrubAnimation(to: 0.0)
                } label: {
                    Image(systemName: "backward.end.fill")
                        .font(.caption)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.borderless)
                .help("Ir al inicio")

                Button {
                    if !state.isPlayingAnimation && state.animationProgress >= 0.99 {
                        state.scrubAnimation(to: 0.0)
                    }
                    state.isPlayingAnimation.toggle()
                } label: {
                    Image(systemName: state.isPlayingAnimation ? "pause.fill" : "play.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 24)
                        .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                .help(state.isPlayingAnimation ? "Pausar" : "Reproducir")

                Button {
                    state.isPlayingAnimation = false
                    state.scrubAnimation(to: 1.0)
                } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.caption)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.borderless)
                .help("Ir al final")
            }

            Divider().frame(height: 16)

            // Monospaced timecode readout
            Text("\(formatTime(state.animationProgress * state.animation.duration)) / \(formatTime(state.animation.duration))")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.primary)

            // Quick duration +/-
            HStack(spacing: 2) {
                Button {
                    state.animation.duration = max(1.0, state.animation.duration - 0.5)
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 9, weight: .bold))
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .help("Acortar duración (-0.5s)")

                Button {
                    state.animation.duration = min(15.0, state.animation.duration + 0.5)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 9, weight: .bold))
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .help("Alargar duración (+0.5s)")
            }

            Divider().frame(height: 16)

            Button {
                state.addKeyframeAtCurrentTime()
            } label: {
                Label("Keyframe", systemImage: "plus.diamond.fill")
                    .font(.caption.weight(.medium))
            }
            .controlSize(.small)

            if let selID = selectedKeyframeID,
               let idx = state.animation.effectiveKeyframes.firstIndex(where: { $0.id == selID }),
               idx > 0 && idx < state.animation.effectiveKeyframes.count - 1 {
                Button(role: .destructive) {
                    state.removeKeyframe(id: selID)
                    selectedKeyframeID = nil
                } label: {
                    Label("Eliminar KF", systemImage: "trash")
                        .font(.caption)
                }
                .controlSize(.small)
            }

            Menu {
                ForEach(AnimationMotionPreset.allCases) { preset in
                    Button {
                        state.isPlayingAnimation = false
                        state.applyAnimationPreset(preset)
                    } label: {
                        Label(preset.title, systemImage: preset.symbolName)
                    }
                }
            } label: {
                Label(state.animation.activePreset?.title ?? "Preset", systemImage: "wand.and.stars")
                    .font(.caption.weight(.medium))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Spacer()

            Toggle("Loop", isOn: $state.animation.pingPong)
                .font(.caption)
                .toggleStyle(.checkbox)

            Button {
                state.isPlayingAnimation = false
                state.showVideoExportSheet = true
            } label: {
                Label("Exportar…", systemImage: "film.stack")
                    .font(.caption.weight(.semibold))
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)

            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    state.isPlayingAnimation = false
                    state.showAnimationTimeline = false
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.borderless)
            .help("Cerrar línea de tiempo")
        }
        .padding(.horizontal, 12)
        .frame(height: 38)
        .background(Color.primary.opacity(0.025))
    }

    // MARK: - Ruler & Tracks

    private func trackHeader<Trailing: View>(
        title: String,
        symbol: String,
        tint: Color,
        @ViewBuilder trailingAction: () -> Trailing
    ) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 11))
                .foregroundStyle(tint)
                .frame(width: 16)
            Text(title)
                .font(.caption.weight(.medium))
                .lineLimit(1)
            Spacer(minLength: 2)
            trailingAction()
        }
        .padding(.horizontal, 10)
        .frame(height: trackRowHeight)
    }

    private func timeRuler(width: CGFloat) -> some View {
        let dur = max(0.5, state.animation.duration)
        let tickCount = Int(floor(dur * 2))
        return ZStack(alignment: .bottomLeading) {
            Color.primary.opacity(0.02)
            ForEach(0...tickCount, id: \.self) { idx in
                let sec = Double(idx) * 0.5
                let x = width * CGFloat(sec / dur)
                let isMajor = idx.isMultiple(of: 2)
                VStack(alignment: .leading, spacing: 1) {
                    if isMajor {
                        Text("\(Int(sec))s")
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    Rectangle()
                        .fill(Color.primary.opacity(isMajor ? 0.35 : 0.16))
                        .frame(width: 1, height: isMajor ? 8 : 4)
                }
                .offset(x: min(width - 14, x), y: 0)
            }
        }
        .frame(width: width, height: rulerHeight)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    state.isPlayingAnimation = false
                    let frac = Double(value.location.x / max(1, width))
                    state.scrubAnimation(to: frac)
                }
        )
    }

    private func cameraTrackLane(width: CGFloat) -> some View {
        let kfs = state.animation.effectiveKeyframes
        return ZStack(alignment: .leading) {
            // Track clip span
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.indigo.opacity(0.18))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color.indigo.opacity(0.45), lineWidth: 1)
                )
                .frame(height: 22)
                .padding(.horizontal, 2)

            // Subtle connecting line between keyframes
            Rectangle()
                .fill(Color.indigo.opacity(0.42))
                .frame(height: 1.5)

            // Keyframe diamonds (endpoints fixed at 0/1; intermediate diamonds draggable to retime!)
            ForEach(Array(kfs.enumerated()), id: \.element.id) { idx, kf in
                let isEndpoint = (idx == 0 || idx == kfs.count - 1)
                let isSelected = selectedKeyframeID == kf.id || abs(state.animationProgress - kf.time) < 0.025
                let x = width * CGFloat(max(0, min(1, kf.time)))

                Image(systemName: isSelected ? "diamond.fill" : "diamond")
                    .font(.system(size: isSelected ? 13 : 11, weight: .bold))
                    .foregroundStyle(isEndpoint ? Color.indigo : Color.cyan)
                    .background(Color(nsColor: .windowBackgroundColor).opacity(0.7).clipShape(Circle()))
                    .frame(width: 22, height: 22)
                    .position(x: max(10, min(width - 10, x)), y: trackRowHeight * 0.5)
                    .help(kf.label.isEmpty ? formatTime(kf.time * state.animation.duration) : "\(kf.label) (\(formatTime(kf.time * state.animation.duration)))")
                    .onTapGesture {
                        selectedKeyframeID = kf.id
                        state.jumpToKeyframe(kf)
                    }
                    .gesture(
                        DragGesture(minimumDistance: 3)
                            .onChanged { value in
                                guard !isEndpoint else { return }
                                selectedKeyframeID = kf.id
                                let newT = max(0.05, min(0.95, Double(value.location.x / max(1, width))))
                                retimeKeyframe(id: kf.id, to: newT)
                            }
                    )
            }
        }
        .frame(width: width, height: trackRowHeight)
        .contentShape(Rectangle())
    }

    private func titlesTrackLane(width: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            if state.textOverlay.isEnabled {
                let startX = width * CGFloat(max(0, min(0.95, state.textOverlay.appearAt)))
                let endX = width * CGFloat(max(state.textOverlay.appearAt + 0.05, min(1.0, state.textOverlay.disappearAt)))
                let clipW = max(36, endX - startX)

                HStack(spacing: 0) {
                    // Left trim handle (appearAt)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.orange)
                        .frame(width: 7, height: 22)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 1)
                                .onChanged { val in
                                    if dragBaseAppear == nil { dragBaseAppear = state.textOverlay.appearAt }
                                    let baseA = dragBaseAppear ?? state.textOverlay.appearAt
                                    let delta = Double(val.translation.width / max(1, width))
                                    state.textOverlay.appearAt = max(0.0, min(state.textOverlay.disappearAt - 0.08, baseA + delta))
                                }
                                .onEnded { _ in dragBaseAppear = nil }
                        )

                    // Clip body (slide whole clip)
                    Text(state.textOverlay.headline.replacingOccurrences(of: "*", with: "").replacingOccurrences(of: "\n", with: " "))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, maxHeight: 22, alignment: .leading)
                        .background(Color.orange.opacity(0.68))
                        .gesture(
                            DragGesture(minimumDistance: 2)
                                .onChanged { val in
                                    if dragBaseAppear == nil {
                                        dragBaseAppear = state.textOverlay.appearAt
                                        dragBaseDisappear = state.textOverlay.disappearAt
                                    }
                                    let baseA = dragBaseAppear ?? state.textOverlay.appearAt
                                    let baseD = dragBaseDisappear ?? state.textOverlay.disappearAt
                                    let span = baseD - baseA
                                    let delta = Double(val.translation.width / max(1, width))
                                    let newA = max(0.0, min(1.0 - span, baseA + delta))
                                    state.textOverlay.appearAt = newA
                                    state.textOverlay.disappearAt = newA + span
                                }
                                .onEnded { _ in
                                    dragBaseAppear = nil
                                    dragBaseDisappear = nil
                                }
                        )

                    // Right trim handle (disappearAt)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.orange)
                        .frame(width: 7, height: 22)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 1)
                                .onChanged { val in
                                    if dragBaseDisappear == nil { dragBaseDisappear = state.textOverlay.disappearAt }
                                    let baseD = dragBaseDisappear ?? state.textOverlay.disappearAt
                                    let delta = Double(val.translation.width / max(1, width))
                                    state.textOverlay.disappearAt = max(state.textOverlay.appearAt + 0.08, min(1.0, baseD + delta))
                                }
                                .onEnded { _ in dragBaseDisappear = nil }
                        )
                }
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                .frame(width: clipW, height: 22)
                .offset(x: startX)
            } else {
                Button {
                    state.textOverlay.isEnabled = true
                } label: {
                    Text("+ Activar títulos animados en este clip")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: 22)
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .strokeBorder(Color.secondary.opacity(0.32), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                        )
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 4)
            }
        }
        .frame(width: width, height: trackRowHeight)
    }

    private func screenTrackLane(width: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.teal.opacity(0.24))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color.teal.opacity(0.55), lineWidth: 1)
                )
                .frame(height: 22)
                .overlay(alignment: .leading) {
                    HStack(spacing: 6) {
                        Image(systemName: state.screenVideoURL != nil ? "film" : "photo")
                            .font(.system(size: 10))
                            .foregroundStyle(.teal)
                        Text(state.screenVideoURL != nil ? "Video en pantalla: \(state.screenImageName)" : "Captura fija: \(state.screenImageName)")
                            .font(.system(size: 10, weight: .medium))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 8)
                }
                .padding(.horizontal, 2)
        }
        .frame(width: width, height: trackRowHeight)
    }

    // MARK: - Helpers

    private func retimeKeyframe(id: UUID, to newTime: Double) {
        var wps = state.animation.effectiveKeyframes
        guard let idx = wps.firstIndex(where: { $0.id == id }) else { return }
        wps[idx].time = newTime
        wps[idx].label = String(format: "%.1fs", newTime * state.animation.duration)
        wps.sort { $0.time < $1.time }
        state.animation.waypoints = wps
        state.animation.startPose = wps.first!.pose
        state.animation.endPose = wps.last!.pose
        state.animation.activePreset = nil
        state.scrubAnimation(to: newTime)
    }

    private func formatTime(_ seconds: Double) -> String {
        let clamped = max(0, seconds)
        let mins = Int(clamped) / 60
        let secs = clamped.truncatingRemainder(dividingBy: 60)
        return String(format: "%02d:%04.1f", mins, secs)
    }
}
