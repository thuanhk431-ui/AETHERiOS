import SwiftUI

// MARK: - Pure OLED Liquid Glass Design Tokens

enum OledGlass {
    static let background = Color.black
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.62)
    static let textMuted = Color.white.opacity(0.38)
}

struct LiquidGlassSurfaceModifier: ViewModifier {
    var cornerRadius: CGFloat = 18
    var fillOpacity: Double = 0.075
    var borderOpacity: Double = 0.14
    var tint: Color = .white

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(tint.opacity(fillOpacity))
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(borderOpacity * 1.35),
                                        Color.white.opacity(borderOpacity * 0.45),
                                        Color.white.opacity(borderOpacity * 0.85)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
            )
    }
}

extension View {
    func liquidGlass(
        cornerRadius: CGFloat = 18,
        fillOpacity: Double = 0.075,
        borderOpacity: Double = 0.14,
        tint: Color = .white
    ) -> some View {
        modifier(LiquidGlassSurfaceModifier(
            cornerRadius: cornerRadius,
            fillOpacity: fillOpacity,
            borderOpacity: borderOpacity,
            tint: tint
        ))
    }
}

// MARK: - In-Memory Image Cache for Zero-Flicker Artwork

final class ArtworkMemoryCache {
    static let shared = NSCache<NSString, UIImage>()
}

struct CachedArtworkImage: View {
    let urlString: String?
    @State private var loadedImage: UIImage?

    var body: some View {
        Group {
            if let img = loadedImage {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                Color.clear
            }
        }
        .task(id: urlString) {
            guard let urlString, let url = URL(string: urlString) else {
                loadedImage = nil
                return
            }
            if let cached = ArtworkMemoryCache.shared.object(forKey: urlString as NSString) {
                loadedImage = cached
                return
            }
            if let (data, _) = try? await URLSession.shared.data(from: url),
               let img = UIImage(data: data) {
                ArtworkMemoryCache.shared.setObject(img, forKey: urlString as NSString)
                loadedImage = img
            }
        }
    }
}

// MARK: - Procedural Artwork (Real Cover First + Concentric Vinyl Monogram Fallback)

struct ProceduralArtworkView: View {
    let title: String
    let subtitle: String
    let artworkUrl: String?
    let baseColorHex: UInt64
    let accentColorHex: UInt64
    var size: CGFloat = 56
    var cornerRadius: CGFloat = 12
    var circular: Bool = false

    private var monogram: String {
        let words = title.split(whereSeparator: { $0.isWhitespace }).filter { !$0.isEmpty }
        if words.count >= 2 {
            return String(words[0].prefix(1) + words[1].prefix(1)).uppercased()
        }
        return String(title.prefix(2)).uppercased()
    }

    var body: some View {
        ZStack {
            // Rich procedural vinyl-ring fallback underneath
            LinearGradient(
                colors: [
                    Color(argbHex: baseColorHex),
                    Color(argbHex: accentColorHex).opacity(0.65),
                    Color.black.opacity(0.92)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Canvas { ctx, sz in
                let center = CGPoint(x: sz.width / 2, y: sz.height / 2)
                let maxR = min(sz.width, sz.height) * 0.48
                for frac in [0.92, 0.72, 0.52, 0.34] {
                    let r = maxR * frac
                    let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                    ctx.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(0.11)), lineWidth: 0.9)
                }
            }

            Text(monogram)
                .font(.system(size: max(12, size * 0.28), weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.90))

            // Real album cover layered seamlessly on top once loaded
            CachedArtworkImage(urlString: artworkUrl)
                .frame(width: size, height: size)
        }
        .frame(width: size, height: size)
        .clipShape(circular ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)))
        .overlay(
            Group {
                if circular {
                    Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                } else {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                }
            }
        )
    }
}

struct AnyShape: Shape {
    private let pathBuilder: (CGRect) -> Path
    init<S: Shape>(_ wrapped: S) {
        self.pathBuilder = { rect in wrapped.path(in: rect) }
    }
    func path(in rect: CGRect) -> Path { pathBuilder(rect) }
}

// MARK: - Playlist Cover (Single Real Cover or 2x2 Collage)

struct PlaylistCoverView: View {
    let playlist: Playlist
    let tracks: [Track]
    var size: CGFloat = 132

    private var plTracks: [Track] {
        playlist.trackIds.compactMap { id in tracks.first { $0.id == id } }
    }

    var body: some View {
        let covers = plTracks.compactMap(\.artworkUrl).filter { $0.hasPrefix("http") }
        Group {
            if covers.count >= 4 {
                let half = size / 2
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        CachedArtworkImage(urlString: covers[0]).frame(width: half, height: half).clipped()
                        CachedArtworkImage(urlString: covers[1]).frame(width: half, height: half).clipped()
                    }
                    HStack(spacing: 0) {
                        CachedArtworkImage(urlString: covers[2]).frame(width: half, height: half).clipped()
                        CachedArtworkImage(urlString: covers[3]).frame(width: half, height: half).clipped()
                    }
                }
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
            } else {
                ProceduralArtworkView(
                    title: playlist.name,
                    subtitle: playlist.description,
                    artworkUrl: covers.first,
                    baseColorHex: playlist.coverColorHex,
                    accentColorHex: playlist.provider.accentHex,
                    size: size,
                    cornerRadius: 16
                )
            }
        }
    }
}

// MARK: - Unified Liquid Glass Segmented Tabs (Đang phát | Lời bài hát | Hàng đợi)

struct LiquidGlassSegmentedTabs: View {
    let titles: [String]
    @Binding var selectedIndex: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(titles.enumerated()), id: \.offset) { idx, title in
                let isSelected = idx == selectedIndex
                Button {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.78)) {
                        selectedIndex = idx
                    }
                } label: {
                    Text(title)
                        .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                        .foregroundColor(isSelected ? .white : .white.opacity(0.58))
                        .padding(.horizontal, 13)
                        .padding(.vertical, 7)
                        .background(
                            Capsule()
                                .fill(isSelected ? Color.white.opacity(0.16) : Color.clear)
                                .overlay(
                                    Capsule()
                                        .strokeBorder(isSelected ? Color.white.opacity(0.24) : Color.clear, lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            Capsule()
                .fill(Color.white.opacity(0.07))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        )
    }
}

// MARK: - Sleek Custom Music Seekbar (Zero Artifacts, Smooth Drag Expand)

struct SleekMusicSeekbar: View {
    let positionMs: Int
    let durationMs: Int
    let accent: Color
    let onSeek: (Int) -> Void

    @State private var isDragging: Bool = false
    @State private var dragFraction: Double = 0

    private var safeDuration: Double { max(1.0, Double(durationMs)) }
    private var currentFraction: Double {
        isDragging ? dragFraction : min(max(Double(positionMs) / safeDuration, 0.0), 1.0)
    }

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let w = max(1, geo.size.width)
                let h: CGFloat = isDragging ? 7 : 4.5
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.18))
                        .frame(height: h)

                    Capsule()
                        .fill(Color.white)
                        .frame(width: max(h, w * currentFraction), height: h)
                        .shadow(color: accent.opacity(isDragging ? 0.55 : 0.20), radius: 6)
                }
                .frame(height: 24)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if !isDragging {
                                withAnimation(.spring(response: 0.22, dampingFraction: 0.75)) {
                                    isDragging = true
                                }
                            }
                            dragFraction = min(max(Double(value.location.x / w), 0.0), 1.0)
                        }
                        .onEnded { value in
                            let finalFrac = min(max(Double(value.location.x / w), 0.0), 1.0)
                            onSeek(Int(finalFrac * safeDuration))
                            withAnimation(.spring(response: 0.22, dampingFraction: 0.75)) {
                                isDragging = false
                            }
                        }
                )
            }
            .frame(height: 24)

            let shownPosSec = Int((currentFraction * safeDuration) / 1000.0)
            let remSec = max(0, Int(safeDuration / 1000.0) - shownPosSec)
            HStack {
                Text(formatTimeSec(shownPosSec))
                Spacer()
                Text("-\(formatTimeSec(remSec))")
            }
            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
            .foregroundColor(OledGlass.textSecondary)
        }
    }
}

// MARK: - Clean Center-Zero Equalizer Band Slider

struct SleekEqBandSlider: View {
    let valueDb: Int
    let minDb: Int
    let maxDb: Int
    let accent: Color
    let onChange: (Int) -> Void

    var body: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let range = Double(maxDb - minDb)
            let zeroFrac = Double(0 - minDb) / range
            let valFrac = Double(valueDb - minDb) / range
            let startX = min(zeroFrac, valFrac) * w
            let fillW = abs(valFrac - zeroFrac) * w
            let thumbX = valFrac * w

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.14))
                    .frame(height: 5)

                // Center 0 dB hairline notch
                Rectangle()
                    .fill(Color.white.opacity(0.45))
                    .frame(width: 1.5, height: 11)
                    .offset(x: zeroFrac * w - 0.75)

                Capsule()
                    .fill(valueDb >= 0 ? accent : Color(argbHex: 0xFF38BDF8))
                    .frame(width: max(3, fillW), height: 5)
                    .offset(x: startX)

                Circle()
                    .fill(Color.white)
                    .frame(width: 16, height: 16)
                    .shadow(color: .black.opacity(0.5), radius: 3)
                    .offset(x: min(max(thumbX - 8, 0), w - 16))
            }
            .frame(height: 26)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        let f = min(max(Double(v.location.x / w), 0.0), 1.0)
                        let db = Int((Double(minDb) + f * range).rounded())
                        if db != valueDb { onChange(db) }
                    }
            )
        }
        .frame(height: 26)
    }
}
