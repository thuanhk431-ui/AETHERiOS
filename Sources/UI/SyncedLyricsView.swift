import SwiftUI

/// Upgraded Synced Lyrics Engine (1:1 port of AETHER v7.3/v7.6):
/// - 3 one-tap lyric effects: Karaoke (word sweep), Tiêu điểm (Apple Music depth blur + radial bloom), Sóng chữ (kinetic shimmer).
/// - 3-dot breathing intro & interlude countdown.
/// - Smooth vertical edge-fade mask + tap-any-line to seek + floating minimal control dock.
struct SyncedLyricsView: View {
    let track: Track
    let positionMs: Int
    let durationMs: Int
    let isPlaying: Bool
    let isLoadingLyrics: Bool
    let accent: Color
    let effectStyle: LyricEffectStyle
    let onSeekMs: (Int) -> Void
    let onTogglePlayPause: () -> Void
    let onCycleEffect: () -> Void

    @State private var userBrowsing: Bool = false
    @State private var browseResetTask: Task<Void, Never>?

    private var lines: [LyricLine] {
        LrcParser.parse(track.lyricsLrc)
    }

    var body: some View {
        TimelineView(.animation(paused: !isPlaying)) { _ in
            let currentMs = Int64(positionMs)
            let activeIdx = LrcParser.activeLineIndex(lines: lines, positionMs: currentMs)

            VStack(spacing: 0) {
                if isLoadingLyrics {
                    Spacer()
                    ProgressView()
                        .tint(accent)
                        .scaleEffect(1.2)
                    Text("Đang tải lời bài hát đồng bộ...")
                        .font(.system(size: 13.5))
                        .foregroundColor(OledGlass.textSecondary)
                        .padding(.top, 12)
                    Spacer()
                } else if lines.isEmpty {
                    Spacer()
                    Image(systemName: "quote.bubble")
                        .font(.system(size: 36))
                        .foregroundColor(.white.opacity(0.35))
                    Text("Chưa có lời đồng bộ cho bài hát này")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white.opacity(0.85))
                        .padding(.top, 10)
                    Text("\(track.title) — \(track.artist)")
                        .font(.system(size: 12.5))
                        .foregroundColor(OledGlass.textSecondary)
                        .padding(.top, 4)
                    Spacer()
                } else {
                    ScrollViewReader { proxy in
                        ScrollView(.vertical, showsIndicators: false) {
                            LazyVStack(alignment: .leading, spacing: 22) {
                                // 3-dot breathing intro countdown before first lyric line
                                if let first = lines.first, activeIdx < 0 && first.timeMs > 1200 {
                                    BreathingInterludeDots(
                                        progress: min(max(Double(currentMs) / Double(max(1, first.timeMs)), 0.0), 1.0),
                                        accent: accent
                                    )
                                    .padding(.top, 28)
                                }

                                ForEach(Array(lines.enumerated()), id: \.offset) { idx, line in
                                    let isActive = idx == activeIdx
                                    let distance = activeIdx < 0 ? min(idx + 1, 4) : abs(idx - activeIdx)
                                    let nextTimeMs = (idx + 1 < lines.count) ? lines[idx + 1].timeMs : Int64(max(durationMs, Int(line.timeMs) + 4000))
                                    let lineProgress: Double = {
                                        guard isActive else { return idx < activeIdx ? 1.0 : 0.0 }
                                        let span = Double(max(400, nextTimeMs - line.timeMs))
                                        return min(max(Double(currentMs - line.timeMs) / span, 0.0), 1.0)
                                    }()

                                    if line.text == "♪" {
                                        BreathingInterludeDots(
                                            progress: isActive ? lineProgress : 0.0,
                                            accent: accent
                                        )
                                        .opacity(isActive ? 1.0 : 0.35)
                                        .id(idx)
                                    } else {
                                        LyricLineRow(
                                            text: line.text,
                                            isActive: isActive,
                                            isPast: activeIdx >= 0 && idx < activeIdx,
                                            distance: distance,
                                            lineProgress: lineProgress,
                                            userBrowsing: userBrowsing,
                                            effectStyle: effectStyle,
                                            accent: accent
                                        )
                                        .id(idx)
                                        .onTapGesture {
                                            onSeekMs(Int(line.timeMs))
                                            markUserBrowsing()
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 24)
                            .padding(.vertical, 72)
                        }
                        .simultaneousGesture(
                            DragGesture().onChanged { _ in markUserBrowsing() }
                        )
                        .mask(
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: 0.0),
                                    .init(color: .white, location: 0.11),
                                    .init(color: .white, location: 0.87),
                                    .init(color: .clear, location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .onChange(of: activeIdx) { newIdx in
                            guard newIdx >= 0, !userBrowsing else { return }
                            withAnimation(.easeOut(duration: 0.45)) {
                                proxy.scrollTo(newIdx, anchor: .center)
                            }
                        }
                    }
                }

                // Minimal Floating Control Bar (Play/Pause + 1-tap Lyric Effect Switch + Hairline Progress)
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        ProceduralArtworkView(
                            title: track.title,
                            subtitle: track.artist,
                            artworkUrl: track.artworkUrl,
                            baseColorHex: track.coverColorHex,
                            accentColorHex: track.accentColorHex,
                            size: 36,
                            cornerRadius: 8
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.title)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                            Text(track.artist)
                                .font(.system(size: 11.5))
                                .foregroundColor(OledGlass.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer()

                        Button(action: onCycleEffect) {
                            HStack(spacing: 5) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 11))
                                Text(effectStyle.label)
                                    .font(.system(size: 11.5, weight: .semibold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(accent.opacity(0.24)).overlay(Capsule().strokeBorder(accent.opacity(0.45), lineWidth: 1)))
                        }
                        .buttonStyle(.plain)

                        Button(action: onTogglePlayPause) {
                            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.black)
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(Color.white))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)

                    GeometryReader { g in
                        let frac = min(max(Double(positionMs) / Double(max(1, durationMs)), 0.0), 1.0)
                        ZStack(alignment: .leading) {
                            Color.white.opacity(0.12)
                            accent.frame(width: g.size.width * frac)
                        }
                    }
                    .frame(height: 2)
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .liquidGlass(cornerRadius: 18, fillOpacity: 0.10, borderOpacity: 0.18)
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
        }
    }

    private func markUserBrowsing() {
        userBrowsing = true
        browseResetTask?.cancel()
        browseResetTask = Task {
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            if !Task.isCancelled { userBrowsing = false }
        }
    }
}

private struct LyricLineRow: View {
    let text: String
    let isActive: Bool
    let isPast: Bool
    let distance: Int
    let lineProgress: Double
    let userBrowsing: Bool
    let effectStyle: LyricEffectStyle
    let accent: Color

    private var blurRadius: CGFloat {
        if isActive || userBrowsing || distance <= 0 { return 0 }
        switch effectStyle {
        case .spotlight: return distance == 1 ? 2.0 : (distance == 2 ? 3.5 : 4.8)
        case .karaoke: return distance == 1 ? 0.9 : (distance == 2 ? 1.9 : 3.0)
        case .wave: return distance == 1 ? 0.6 : (distance == 2 ? 1.4 : 2.3)
        }
    }

    private var textOpacity: Double {
        if isActive { return 1.0 }
        if userBrowsing { return 0.72 }
        return isPast ? 0.34 : 0.42
    }

    var body: some View {
        HStack(spacing: 10) {
            if isActive && effectStyle == .wave {
                RoundedRectangle(cornerRadius: 2)
                    .fill(LinearGradient(colors: [accent, .white], startPoint: .top, endPoint: .bottom))
                    .frame(width: 3.5, height: 28)
            }

            Group {
                if isActive && effectStyle == .karaoke {
                    karaokeAttributedText
                } else {
                    Text(text)
                        .foregroundColor(.white.opacity(textOpacity))
                }
            }
            .font(.system(size: 24, weight: isActive ? .bold : .semibold))
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        .background(
            Group {
                if isActive {
                    RadialGradient(
                        colors: [accent.opacity(0.28), Color.clear],
                        center: .leading,
                        startRadius: 4,
                        endRadius: 220
                    )
                    .blur(radius: 14)
                }
            }
        )
        .scaleEffect(isActive ? 1.04 : 0.97, anchor: .leading)
        .offset(y: (isActive && effectStyle == .wave) ? -3 : 0)
        .blur(radius: blurRadius)
        .animation(.spring(response: 0.36, dampingFraction: 0.78), value: isActive)
        .animation(.easeOut(duration: 0.25), value: blurRadius)
    }

    private var karaokeAttributedText: Text {
        let chars = Array(text)
        let litCount = min(chars.count, max(1, Int((Double(chars.count) * lineProgress).rounded(.up))))
        let lit = String(chars.prefix(litCount))
        let rest = String(chars.dropFirst(litCount))
        return Text(lit).foregroundColor(.white) + Text(rest).foregroundColor(.white.opacity(0.42))
    }
}

private struct BreathingInterludeDots: View {
    let progress: Double
    let accent: Color

    var body: some View {
        HStack(spacing: 10) {
            ForEach(0..<3, id: \.self) { i in
                let threshold = Double(i) / 3.0
                let lit = progress >= threshold
                Circle()
                    .fill(lit ? Color.white : Color.white.opacity(0.28))
                    .frame(width: lit ? 10 : 8, height: lit ? 10 : 8)
                    .shadow(color: lit ? accent.opacity(0.65) : .clear, radius: 6)
            }
        }
        .padding(.vertical, 6)
    }
}
