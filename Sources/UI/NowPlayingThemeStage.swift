import SwiftUI

// MARK: - Living Theme Backdrop (Apple Music Blurred Cover Mesh / Vinyl Spotlight / OLED Aurora)

struct NowPlayingThemeBackdrop: View {
    let track: Track
    let visualStyle: PlayerVisualStyle
    let accent: Color
    let isPlaying: Bool

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            switch visualStyle {
            case .appleMusic:
                // Signature Apple Music full-bleed blurred album artwork liquid color mesh
                ZStack {
                    CachedArtworkImage(urlString: track.artworkUrl)
                        .scaleEffect(1.55)
                        .blur(radius: 58)
                        .saturation(1.45)
                        .opacity(0.68)
                        .ignoresSafeArea()

                    RadialGradient(
                        colors: [
                            Color(argbHex: track.coverColorHex).opacity(0.55),
                            accent.opacity(0.28),
                            Color.black.opacity(0.88)
                        ],
                        center: .top,
                        startRadius: 30,
                        endRadius: 540
                    )
                    .ignoresSafeArea()

                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.18),
                            Color.black.opacity(0.32),
                            Color.black.opacity(0.82),
                            Color.black
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea()
                }

            case .vinylDisc:
                // Warm studio spotlight over matte obsidian turntable plinth
                RadialGradient(
                    colors: [
                        Color(argbHex: 0xFF282018).opacity(0.65),
                        Color(argbHex: track.coverColorHex).opacity(0.25),
                        Color.black
                    ],
                    center: UnitPoint(x: 0.5, y: 0.36),
                    startRadius: 20,
                    endRadius: 430
                )
                .ignoresSafeArea()

            default:
                // Smooth OLED radial aurora glow derived from cover + active accent
                RadialGradient(
                    colors: [
                        Color(argbHex: track.coverColorHex).opacity(0.52),
                        accent.opacity(0.16),
                        Color.black
                    ],
                    center: UnitPoint(x: 0.5, y: 0.34),
                    startRadius: 15,
                    endRadius: 420
                )
                .ignoresSafeArea()
            }
        }
        .animation(.easeInOut(duration: 0.55), value: visualStyle)
    }
}

// MARK: - Inertial Rotation State Holder (0% CPU when paused, preserves exact angle)

final class InertialSpinState: ObservableObject {
    var angle: Double = 0
    var speedDegPerSec: Double = 0
    var lastTimestamp: TimeInterval?

    func advance(now: TimeInterval, isPlaying: Bool, targetSpeed: Double) -> Double {
        let dt: Double
        if let last = lastTimestamp {
            dt = min(max(now - last, 0.0), 0.05)
        } else {
            dt = 0.0
        }
        lastTimestamp = now

        let target = isPlaying ? targetSpeed : 0.0
        let rate = isPlaying ? 4.5 : 3.2
        speedDegPerSec += (target - speedDegPerSec) * min(1.0, dt * rate)
        if abs(speedDegPerSec) < 0.05 && !isPlaying {
            speedDegPerSec = 0.0
        }
        angle = (angle + speedDegPerSec * dt).truncatingRemainder(dividingBy: 360.0)
        return angle
    }
}

// MARK: - Main 6-Style Now Playing Visual Stage

struct NowPlayingThemeStage: View {
    let track: Track
    let visualStyle: PlayerVisualStyle
    let accent: Color
    let isPlaying: Bool
    let progressFraction: Double

    var body: some View {
        ZStack {
            switch visualStyle {
            case .liquidGlass:
                LiquidGlassArtworkStage(track: track, accent: accent, isPlaying: isPlaying)
            case .appleMusic:
                AppleMusicArtworkStage(track: track, accent: accent, isPlaying: isPlaying)
            case .vinylDisc:
                SpinningVinylTurntableStage(track: track, accent: accent, isPlaying: isPlaying)
            case .crystalCd:
                CrystalCdStage(track: track, accent: accent, isPlaying: isPlaying)
            case .cassetteTape:
                RetroCassetteStage(track: track, accent: accent, isPlaying: isPlaying, progressFraction: progressFraction)
            case .radialWave:
                RadialWaveStage(track: track, accent: accent, isPlaying: isPlaying)
            }
        }
        .frame(height: 300)
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
        .animation(.spring(response: 0.42, dampingFraction: 0.82), value: visualStyle)
    }
}

// MARK: - 1. AETHER Glass Stage

private struct LiquidGlassArtworkStage: View {
    let track: Track
    let accent: Color
    let isPlaying: Bool

    var body: some View {
        ProceduralArtworkView(
            title: track.title,
            subtitle: track.artist,
            artworkUrl: track.artworkUrl,
            baseColorHex: track.coverColorHex,
            accentColorHex: track.accentColorHex,
            size: 274,
            cornerRadius: 24
        )
        .scaleEffect(isPlaying ? 1.0 : 0.94)
        .shadow(color: Color(argbHex: track.coverColorHex).opacity(0.45), radius: 26, y: 14)
        .animation(.spring(response: 0.40, dampingFraction: 0.76), value: isPlaying)
    }
}

// MARK: - 2. Apple Music Elevated Floating Cover Stage

private struct AppleMusicArtworkStage: View {
    let track: Track
    let accent: Color
    let isPlaying: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            accent.opacity(isPlaying ? 0.30 : 0.12),
                            Color(argbHex: track.coverColorHex).opacity(0.24),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 20,
                        endRadius: 160
                    )
                )
                .frame(width: 300, height: 300)

            ProceduralArtworkView(
                title: track.title,
                subtitle: track.artist,
                artworkUrl: track.artworkUrl,
                baseColorHex: track.coverColorHex,
                accentColorHex: track.accentColorHex,
                size: 288,
                cornerRadius: 18
            )
            .scaleEffect(isPlaying ? 1.0 : 0.85)
            .shadow(color: .black.opacity(isPlaying ? 0.65 : 0.35), radius: isPlaying ? 30 : 12, y: isPlaying ? 18 : 8)
            .animation(.spring(response: 0.45, dampingFraction: 0.74), value: isPlaying)
        }
    }
}

// MARK: - 3. Spinning Vinyl Turntable Stage (Calibrated Groove-Landing Tonearm)

private struct SpinningVinylTurntableStage: View {
    let track: Track
    let accent: Color
    let isPlaying: Bool

    @StateObject private var spin = InertialSpinState()

    var body: some View {
        TimelineView(.animation(paused: !isPlaying && spin.speedDegPerSec == 0)) { ctx in
            let angle = spin.advance(now: ctx.date.timeIntervalSinceReferenceDate, isPlaying: isPlaying, targetSpeed: 34.0)

            ZStack(alignment: .center) {
                // Vinyl Platter & Micro-Grooves (offset slightly left to make room for gimbal)
                ZStack {
                    // Rotating 12" Matte Black Vinyl with 18 concentric micro-grooves
                    Canvas { c, sz in
                        let center = CGPoint(x: sz.width / 2, y: sz.height / 2)
                        let r = min(sz.width, sz.height) / 2
                        let vinylR = r * 0.96

                        // Brushed platter outer rim
                        c.fill(
                            Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                            with: .radialGradient(
                                Gradient(colors: [Color(argbHex: 0xFF1D1F22), Color(argbHex: 0xFF0A0B0D)]),
                                center: center, startRadius: 10, endRadius: r
                            )
                        )
                        c.stroke(
                            Path(ellipseIn: CGRect(x: center.x - r + 1, y: center.y - r + 1, width: (r - 1) * 2, height: (r - 1) * 2)),
                            with: .color(.white.opacity(0.16)), lineWidth: 1.5
                        )
                        // Matte obsidian vinyl face
                        c.fill(
                            Path(ellipseIn: CGRect(x: center.x - vinylR, y: center.y - vinylR, width: vinylR * 2, height: vinylR * 2)),
                            with: .color(Color(argbHex: 0xFF0B0C0E))
                        )
                        // 18 concentric micro-grooves
                        for i in 1...18 {
                            let frac = 0.45 + (Double(i) / 18.0) * 0.49
                            let gr = vinylR * frac
                            let alpha = (i % 4 == 0) ? 0.13 : 0.055
                            c.stroke(
                                Path(ellipseIn: CGRect(x: center.x - gr, y: center.y - gr, width: gr * 2, height: gr * 2)),
                                with: .color(.white.opacity(alpha)), lineWidth: 0.8
                            )
                        }
                        // Subtle groove highlight marker
                        let dotR: CGFloat = 2.0
                        let dotCenter = CGPoint(x: center.x, y: center.y - vinylR * 0.82)
                        c.fill(
                            Path(ellipseIn: CGRect(x: dotCenter.x - dotR, y: dotCenter.y - dotR, width: dotR * 2, height: dotR * 2)),
                            with: .color(accent.opacity(0.45))
                        )
                    }
                    .frame(width: 260, height: 260)
                    .rotationEffect(.degrees(angle))

                    // Rotating circular center album label
                    ProceduralArtworkView(
                        title: track.title,
                        subtitle: track.artist,
                        artworkUrl: track.artworkUrl,
                        baseColorHex: track.coverColorHex,
                        accentColorHex: track.accentColorHex,
                        size: 106,
                        circular: true
                    )
                    .rotationEffect(.degrees(angle))

                    // Stationary room-light diagonal vinyl sheen + center metal spindle pin
                    Canvas { c, sz in
                        let center = CGPoint(x: sz.width / 2, y: sz.height / 2)
                        let r = min(sz.width, sz.height) / 2 * 0.95
                        c.fill(
                            Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                            with: .conicGradient(
                                Gradient(stops: [
                                    .init(color: .clear, location: 0.00),
                                    .init(color: .white.opacity(0.12), location: 0.10),
                                    .init(color: .clear, location: 0.20),
                                    .init(color: .clear, location: 0.52),
                                    .init(color: .white.opacity(0.10), location: 0.62),
                                    .init(color: .clear, location: 0.72),
                                    .init(color: .clear, location: 1.00)
                                ]),
                                center: center
                            )
                        )
                        // Center steel spindle
                        let spR: CGFloat = 12
                        c.fill(Path(ellipseIn: CGRect(x: center.x - spR, y: center.y - spR, width: spR * 2, height: spR * 2)), with: .color(Color(argbHex: 0xFF1A1B1E)))
                        c.stroke(Path(ellipseIn: CGRect(x: center.x - spR, y: center.y - spR, width: spR * 2, height: spR * 2)), with: .color(.white.opacity(0.35)), lineWidth: 1.2)
                        let holeR: CGFloat = 5.5
                        c.fill(Path(ellipseIn: CGRect(x: center.x - holeR, y: center.y - holeR, width: holeR * 2, height: holeR * 2)), with: .color(Color(argbHex: 0xFF050506)))
                    }
                    .frame(width: 260, height: 260)
                }
                .offset(x: -16)

                // Pivoting Brushed-Metal Tonearm (calibrated: +8° lands squarely on black vinyl grooves, -14° rests off-platter)
                VinylTonearmOverlay(accent: accent, isPlaying: isPlaying)
                    .frame(width: 304, height: 286)
            }
            .frame(width: 304, height: 286)
        }
    }
}

private struct VinylTonearmOverlay: View {
    let accent: Color
    let isPlaying: Bool

    var body: some View {
        ZStack {
            // Static gimbal mount
            Canvas { c, sz in
                let pivot = CGPoint(x: sz.width * 0.87, y: sz.height * 0.14)
                let r: CGFloat = 20
                c.fill(
                    Path(ellipseIn: CGRect(x: pivot.x - r, y: pivot.y - r, width: r * 2, height: r * 2)),
                    with: .radialGradient(
                        Gradient(colors: [Color(argbHex: 0xFF4A4E57), Color(argbHex: 0xFF1B1D22)]),
                        center: pivot, startRadius: 2, endRadius: r
                    )
                )
                c.stroke(
                    Path(ellipseIn: CGRect(x: pivot.x - r, y: pivot.y - r, width: r * 2, height: r * 2)),
                    with: .color(.white.opacity(0.26)), lineWidth: 1.2
                )
            }

            // Rotating arm tube + cartridge headshell
            Canvas { c, sz in
                let pivot = CGPoint(x: sz.width * 0.87, y: sz.height * 0.14)
                let elbow = CGPoint(x: pivot.x - 4, y: pivot.y + 112)
                let tip = CGPoint(x: pivot.x - 36, y: pivot.y + 150)

                // Counterweight
                var cw = Path()
                cw.move(to: CGPoint(x: pivot.x + 2, y: pivot.y - 24))
                cw.addLine(to: pivot)
                c.stroke(cw, with: .color(Color(argbHex: 0xFF8C929E)), style: StrokeStyle(lineWidth: 7, lineCap: .round))

                // Brushed aluminum tonearm tube
                var arm = Path()
                arm.move(to: pivot)
                arm.addLine(to: elbow)
                arm.addLine(to: tip)
                c.stroke(arm, with: .color(Color(argbHex: 0xFFD1D5DB)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))

                // Headshell cartridge
                var head = Path()
                head.move(to: CGPoint(x: tip.x + 9, y: tip.y - 10))
                head.addLine(to: CGPoint(x: tip.x - 5, y: tip.y + 6))
                c.stroke(head, with: .color(Color(argbHex: 0xFF262930)), style: StrokeStyle(lineWidth: 10, lineCap: .round))

                // Active stylus pin indicator
                let pinR: CGFloat = 3.2
                c.fill(
                    Path(ellipseIn: CGRect(x: tip.x - 5 - pinR, y: tip.y + 6 - pinR, width: pinR * 2, height: pinR * 2)),
                    with: .color(isPlaying ? accent : .white.opacity(0.32))
                )

                // Center gimbal bolt
                let boltR: CGFloat = 5
                c.fill(Path(ellipseIn: CGRect(x: pivot.x - boltR, y: pivot.y - boltR, width: boltR * 2, height: boltR * 2)), with: .color(.white))
            }
            .rotationEffect(.degrees(isPlaying ? 8 : -14), anchor: UnitPoint(x: 0.87, y: 0.14))
            .animation(.spring(response: 0.72, dampingFraction: 0.76), value: isPlaying)
        }
    }
}

// MARK: - 4. Crystal Iridescent CD Stage

private struct CrystalCdStage: View {
    let track: Track
    let accent: Color
    let isPlaying: Bool

    @StateObject private var spin = InertialSpinState()

    var body: some View {
        TimelineView(.animation(paused: !isPlaying && spin.speedDegPerSec == 0)) { ctx in
            let angle = spin.advance(now: ctx.date.timeIntervalSinceReferenceDate, isPlaying: isPlaying, targetSpeed: 42.0)

            ZStack {
                ProceduralArtworkView(
                    title: track.title,
                    subtitle: track.artist,
                    artworkUrl: track.artworkUrl,
                    baseColorHex: track.coverColorHex,
                    accentColorHex: track.accentColorHex,
                    size: 266,
                    circular: true
                )
                .rotationEffect(.degrees(angle))

                // Iridescent prismatic optical sheen + polycarbonate clamping ring
                Canvas { c, sz in
                    let center = CGPoint(x: sz.width / 2, y: sz.height / 2)
                    let r = min(sz.width, sz.height) / 2
                    c.fill(
                        Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                        with: .conicGradient(
                            Gradient(colors: [
                                .clear,
                                Color(argbHex: 0xFF38BDF8).opacity(0.24),
                                Color(argbHex: 0xFFF472B6).opacity(0.22),
                                Color(argbHex: 0xFFFDE047).opacity(0.18),
                                .clear,
                                Color(argbHex: 0xFF34D399).opacity(0.20),
                                Color(argbHex: 0xFFA855F7).opacity(0.22),
                                .clear
                            ]),
                            center: center
                        )
                    )
                    c.stroke(Path(ellipseIn: CGRect(x: 1, y: 1, width: sz.width - 2, height: sz.height - 2)), with: .color(.white.opacity(0.40)), lineWidth: 1.6)

                    // Transparent polycarbonate inner clamping hub
                    let outerHub: CGFloat = 42
                    let midHub: CGFloat = 32
                    let holeR: CGFloat = 20
                    c.fill(Path(ellipseIn: CGRect(x: center.x - outerHub, y: center.y - outerHub, width: outerHub * 2, height: outerHub * 2)), with: .color(.black.opacity(0.45)))
                    c.stroke(Path(ellipseIn: CGRect(x: center.x - outerHub, y: center.y - outerHub, width: outerHub * 2, height: outerHub * 2)), with: .color(.white.opacity(0.38)), lineWidth: 1.5)
                    c.stroke(Path(ellipseIn: CGRect(x: center.x - midHub, y: center.y - midHub, width: midHub * 2, height: midHub * 2)), with: .color(.white.opacity(0.24)), lineWidth: 1)
                    c.fill(Path(ellipseIn: CGRect(x: center.x - holeR, y: center.y - holeR, width: holeR * 2, height: holeR * 2)), with: .color(Color(argbHex: 0xFF060708)))
                    c.stroke(Path(ellipseIn: CGRect(x: center.x - holeR, y: center.y - holeR, width: holeR * 2, height: holeR * 2)), with: .color(.white.opacity(0.32)), lineWidth: 1.2)
                }
                .frame(width: 266, height: 266)
            }
            .shadow(color: accent.opacity(0.22), radius: 22)
        }
    }
}

// MARK: - 5. Smoked-Glass Retro Cassette Stage (Dual Rotating Reels + Tape Transfer)

private struct RetroCassetteStage: View {
    let track: Track
    let accent: Color
    let isPlaying: Bool
    let progressFraction: Double

    @StateObject private var spin = InertialSpinState()

    var body: some View {
        TimelineView(.animation(paused: !isPlaying && spin.speedDegPerSec == 0)) { ctx in
            let angle = spin.advance(now: ctx.date.timeIntervalSinceReferenceDate, isPlaying: isPlaying, targetSpeed: 54.0)
            let p = min(max(progressFraction, 0.0), 1.0)

            VStack(spacing: 14) {
                // Top cassette label strip
                HStack(spacing: 10) {
                    ProceduralArtworkView(
                        title: track.title,
                        subtitle: track.artist,
                        artworkUrl: track.artworkUrl,
                        baseColorHex: track.coverColorHex,
                        accentColorHex: track.accentColorHex,
                        size: 38,
                        cornerRadius: 8
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Text(track.artist)
                            .font(.system(size: 11.5))
                            .foregroundColor(.white.opacity(0.60))
                            .lineLimit(1)
                    }
                    Spacer()
                    Text("SIDE A")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.75))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
                )

                // Smoked window with dual 6-tooth spools & dynamic magnetic tape pack
                Canvas { c, sz in
                    let leftCenter = CGPoint(x: sz.width * 0.28, y: sz.height * 0.5)
                    let rightCenter = CGPoint(x: sz.width * 0.72, y: sz.height * 0.5)
                    let leftTapeR = CGFloat(24.0 + (1.0 - p) * 16.0)
                    let rightTapeR = CGFloat(24.0 + p * 16.0)

                    // Magnetic tape bridge
                    var tapeLine = Path()
                    tapeLine.move(to: CGPoint(x: leftCenter.x, y: leftCenter.y + leftTapeR - 2))
                    tapeLine.addLine(to: CGPoint(x: rightCenter.x, y: rightCenter.y + rightTapeR - 2))
                    c.stroke(tapeLine, with: .color(Color(argbHex: 0xFF5A3B28)), lineWidth: 1.5)

                    func drawReel(center: CGPoint, tapeR: CGFloat) {
                        c.fill(Path(ellipseIn: CGRect(x: center.x - tapeR, y: center.y - tapeR, width: tapeR * 2, height: tapeR * 2)), with: .color(Color(argbHex: 0xFF2E1E16)))
                        c.stroke(Path(ellipseIn: CGRect(x: center.x - tapeR, y: center.y - tapeR, width: tapeR * 2, height: tapeR * 2)), with: .color(Color(argbHex: 0xFF6B4A35).opacity(0.6)), lineWidth: 1)

                        let hubR: CGFloat = 15
                        c.fill(Path(ellipseIn: CGRect(x: center.x - hubR, y: center.y - hubR, width: hubR * 2, height: hubR * 2)), with: .color(.white))
                        let innerR: CGFloat = 8
                        c.fill(Path(ellipseIn: CGRect(x: center.x - innerR, y: center.y - innerR, width: innerR * 2, height: innerR * 2)), with: .color(Color(argbHex: 0xFF0A0B0D)))

                        // 6 sprocket teeth rotating with angle
                        for k in 0..<6 {
                            let rad = (angle + Double(k) * 60.0) * .pi / 180.0
                            var tooth = Path()
                            tooth.move(to: CGPoint(x: center.x + CGFloat(cos(rad)) * 7, y: center.y + CGFloat(sin(rad)) * 7))
                            tooth.addLine(to: CGPoint(x: center.x + CGFloat(cos(rad)) * 15, y: center.y + CGFloat(sin(rad)) * 15))
                            c.stroke(tooth, with: .color(Color(argbHex: 0xFF0A0B0D)), lineWidth: 2.5)
                        }
                    }

                    drawReel(center: leftCenter, tapeR: leftTapeR)
                    drawReel(center: rightCenter, tapeR: rightTapeR)
                }
                .frame(height: 92)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.black.opacity(0.68))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
                )

                // Bottom stencil & guide pins
                HStack {
                    Text("TYPE IV • HI-FI")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.50))
                    Spacer()
                    HStack(spacing: 16) {
                        Circle().fill(.white.opacity(0.35)).frame(width: 5, height: 5)
                        Circle().fill(.white).frame(width: 6, height: 6)
                        Circle().fill(.white.opacity(0.35)).frame(width: 5, height: 5)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(.white.opacity(0.08)).overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 1)))
                    Spacer()
                    Text("AETHER")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.62))
                }
            }
            .padding(16)
            .frame(width: 304)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color(argbHex: 0xFF141519).opacity(0.92))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 1.2))
            )
            .shadow(color: .black.opacity(0.55), radius: 20, y: 10)
        }
    }
}

// MARK: - 6. Radial 48-Bar Harmonic Spectrum Stage

private struct RadialWaveStage: View {
    let track: Track
    let accent: Color
    let isPlaying: Bool

    var body: some View {
        TimelineView(.animation(paused: !isPlaying)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate

            ZStack {
                Canvas { c, sz in
                    let center = CGPoint(x: sz.width / 2, y: sz.height / 2)
                    let baseR: Double = 104
                    let count = 48
                    for i in 0..<count {
                        let theta = (Double(i) / Double(count)) * 2.0 * .pi
                        let energy: Double
                        if isPlaying {
                            let w1 = sin(theta * 3.0 + t * 3.6) * 0.5 + 0.5
                            let w2 = cos(theta * 5.0 - t * 2.4) * 0.5 + 0.5
                            let w3 = sin(theta * 7.0 + t * 5.2) * 0.5 + 0.5
                            energy = (0.45 * w1 + 0.35 * w2 + 0.20 * w3)
                        } else {
                            energy = 0.12
                        }
                        let barLen = 8.0 + energy * 32.0
                        let p1 = CGPoint(x: center.x + cos(theta) * baseR, y: center.y + sin(theta) * baseR)
                        let p2 = CGPoint(x: center.x + cos(theta) * (baseR + barLen), y: center.y + sin(theta) * (baseR + barLen))
                        var p = Path()
                        p.move(to: p1)
                        p.addLine(to: p2)
                        c.stroke(p, with: .color(.white.opacity(0.45 + energy * 0.55)), style: StrokeStyle(lineWidth: 2.8, lineCap: .round))
                    }
                }
                .frame(width: 296, height: 296)

                ProceduralArtworkView(
                    title: track.title,
                    subtitle: track.artist,
                    artworkUrl: track.artworkUrl,
                    baseColorHex: track.coverColorHex,
                    accentColorHex: track.accentColorHex,
                    size: 192,
                    circular: true
                )
                .shadow(color: accent.opacity(0.32), radius: 22)
            }
        }
    }
}
