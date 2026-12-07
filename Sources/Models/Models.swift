import SwiftUI

// MARK: - Color Hex Helper (supports 0xAARRGGBB & 0xRRGGBB)

extension Color {
    init(argbHex: UInt64) {
        let a: Double
        let r: Double
        let g: Double
        let b: Double
        if argbHex > 0xFFFFFF {
            a = Double((argbHex >> 24) & 0xFF) / 255.0
            r = Double((argbHex >> 16) & 0xFF) / 255.0
            g = Double((argbHex >> 8) & 0xFF) / 255.0
            b = Double(argbHex & 0xFF) / 255.0
        } else {
            a = 1.0
            r = Double((argbHex >> 16) & 0xFF) / 255.0
            g = Double((argbHex >> 8) & 0xFF) / 255.0
            b = Double(argbHex & 0xFF) / 255.0
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

// MARK: - Core Enums

enum MusicProvider: String, CaseIterable, Codable, Identifiable, Sendable {
    case all = "all"
    case spotify = "spotify"
    case ytMusic = "ytmusic"
    case soundcloud = "soundcloud"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return "Tất cả"
        case .spotify: return "Spotify"
        case .ytMusic: return "YT Music"
        case .soundcloud: return "SoundCloud"
        }
    }

    var accentHex: UInt64 {
        switch self {
        case .all: return 0xFF10B981
        case .spotify: return 0xFF1DB954
        case .ytMusic: return 0xFFFF0000
        case .soundcloud: return 0xFFFF5500
        }
    }

    var qualityBadge: String {
        switch self {
        case .all, .spotify: return "FLAC"
        case .ytMusic: return "OPUS"
        case .soundcloud: return "WAV"
        }
    }
}

enum AudioQuality: String, CaseIterable, Codable, Identifiable, Sendable {
    case normal = "96k"
    case high = "160k"
    case veryHigh = "320k"
    case lossless = "lossless"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .normal: return "Normal (96 kbps)"
        case .high: return "High (160 kbps)"
        case .veryHigh: return "Very High (320 kbps)"
        case .lossless: return "24-BIT / 96KHZ FLAC"
        }
    }

    var shortBadge: String {
        switch self {
        case .normal: return "96K"
        case .high: return "160K"
        case .veryHigh: return "320K"
        case .lossless: return "Lossless"
        }
    }

    var sampleRate: Int {
        switch self {
        case .normal: return 22050
        case .high: return 32000
        case .veryHigh: return 44100
        case .lossless: return 48000
        }
    }

    var bitrateKbps: Int {
        switch self {
        case .normal: return 96
        case .high: return 160
        case .veryHigh: return 320
        case .lossless: return 1411
        }
    }
}

enum AppThemePreset: String, CaseIterable, Codable, Identifiable {
    case aetherObsidian = "aether"
    case appleMusicRose = "apple_music"
    case vinylNoir = "vinyl_noir"
    case spotifyMatte = "obsidian"
    case warmVinyl = "vinyl"
    case arcticSlate = "arctic"
    case roseInk = "rose"
    case midnightViolet = "midnight_violet"
    case sunsetCopper = "sunset_copper"
    case amoledPure = "amoled"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .aetherObsidian: return "OLED Thuần Đen"
        case .appleMusicRose: return "Apple Music"
        case .vinylNoir: return "Đĩa Than Vàng"
        case .spotifyMatte: return "AETHER Xanh"
        case .warmVinyl: return "Vinyl Ấm"
        case .arcticSlate: return "Băng Lam"
        case .roseInk: return "Hồng Trầm"
        case .midnightViolet: return "Tím Vũ Trụ"
        case .sunsetCopper: return "Hoàng Hôn Đồng"
        case .amoledPure: return "Bạch Kim OLED"
        }
    }

    var primaryHex: UInt64 {
        switch self {
        case .aetherObsidian: return 0xFF10B981
        case .appleMusicRose: return 0xFFFA243C
        case .vinylNoir: return 0xFFE5A93C
        case .spotifyMatte: return 0xFF1DB954
        case .warmVinyl: return 0xFFD97706
        case .arcticSlate: return 0xFF38BDF8
        case .roseInk: return 0xFFE11D48
        case .midnightViolet: return 0xFFA855F7
        case .sunsetCopper: return 0xFFFB923C
        case .amoledPure: return 0xFFE5E7EB
        }
    }

    var secondaryHex: UInt64 {
        switch self {
        case .aetherObsidian: return 0xFF34D399
        case .appleMusicRose: return 0xFFFF6482
        case .vinylNoir: return 0xFFF5C869
        case .spotifyMatte: return 0xFF1ED760
        case .warmVinyl: return 0xFFF59E0B
        case .arcticSlate: return 0xFF0EA5E9
        case .roseInk: return 0xFFFB7185
        case .midnightViolet: return 0xFFC084FC
        case .sunsetCopper: return 0xFFFDBA74
        case .amoledPure: return 0xFFFFFFFF
        }
    }

    var bgTopHex: UInt64 {
        switch self {
        case .aetherObsidian, .spotifyMatte, .amoledPure: return 0xFF000000
        case .appleMusicRose: return 0xFF1A060C
        case .vinylNoir: return 0xFF0D0A06
        case .warmVinyl: return 0xFF080604
        case .arcticSlate: return 0xFF03070A
        case .roseInk: return 0xFF090305
        case .midnightViolet: return 0xFF0B0516
        case .sunsetCopper: return 0xFF130804
        }
    }
}

enum PlayerVisualStyle: String, CaseIterable, Codable, Identifiable {
    case liquidGlass = "liquid_glass"
    case appleMusic = "apple_music"
    case vinylDisc = "vinyl_disc"
    case crystalCd = "crystal_cd"
    case cassetteTape = "cassette_tape"
    case radialWave = "radial_wave"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .liquidGlass: return "AETHER Glass"
        case .appleMusic: return "Apple Music"
        case .vinylDisc: return "Đĩa than xoay"
        case .crystalCd: return "Đĩa CD Pha lê"
        case .cassetteTape: return "Băng Cassette"
        case .radialWave: return "Sóng âm tròn"
        }
    }

    var description: String {
        switch self {
        case .liquidGlass: return "Nền OLED đen kính mờ tối giản"
        case .appleMusic: return "Cực quang màu bìa tràn viền & bìa nổi bồng bềnh"
        case .vinylDisc: return "Đĩa vinyl rãnh đen quay mượt & cần kim tự hạ"
        case .crystalCd: return "Đĩa CD ánh sắc cầu vồng xoay liên tục"
        case .cassetteTape: return "Hai trục băng quay & dây từ chạy theo tiến độ"
        case .radialWave: return "Vòng 48 cột quang phổ thở quanh bìa tròn"
        }
    }

    func next() -> PlayerVisualStyle {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .liquidGlass }
        return all[(idx + 1) % all.count]
    }
}

enum LyricEffectStyle: String, CaseIterable, Codable, Identifiable {
    case karaoke = "karaoke"
    case spotlight = "spotlight"
    case wave = "wave"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .karaoke: return "Karaoke"
        case .spotlight: return "Tiêu điểm"
        case .wave: return "Sóng chữ"
        }
    }

    func next() -> LyricEffectStyle {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .karaoke }
        return all[(idx + 1) % all.count]
    }
}

enum ShuffleMode: String, Codable {
    case off, on, smart
}

enum RepeatMode: String, Codable {
    case off, all, one
}

enum HomeRecommendationMood: String, CaseIterable, Identifiable {
    case forYou = "for_you"
    case chillLofi = "lofi"
    case vpopIndie = "vpop"
    case synthNight = "synth"
    case acoustic = "acoustic"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .forYou: return "Cho bạn"
        case .chillLofi: return "Lo-Fi & Chill"
        case .vpopIndie: return "V-Pop & Indie"
        case .synthNight: return "Synth Đêm"
        case .acoustic: return "Acoustic"
        }
    }

    var searchSeed: String {
        switch self {
        case .forYou: return ""
        case .chillLofi: return "lofi chill night"
        case .vpopIndie: return "vpop indie chill"
        case .synthNight: return "synthwave night drive"
        case .acoustic: return "acoustic phòng trà"
        }
    }

    var genreKeywords: [String] {
        switch self {
        case .forYou: return []
        case .chillLofi: return ["lo-fi", "lofi", "ambient", "chill"]
        case .vpopIndie: return ["v-pop", "indie", "pop"]
        case .synthNight: return ["synth-pop", "synthwave", "electronic"]
        case .acoustic: return ["acoustic", "indie"]
        }
    }

    var reasonLabel: String {
        switch self {
        case .forYou: return "Hợp gu của bạn"
        case .chillLofi: return "Thư giãn • Lo-Fi"
        case .vpopIndie: return "Gợi ý V-Pop & Indie"
        case .synthNight: return "Nhịp Synth Đêm"
        case .acoustic: return "Mộc • Acoustic"
        }
    }
}

// MARK: - Domain Structs

struct LyricLine: Identifiable, Equatable, Codable, Sendable {
    let timeMs: Int64
    let text: String
    var id: String { "\(timeMs)_\(text.prefix(16))" }
}

struct Track: Identifiable, Equatable, Codable, Hashable, Sendable {
    let id: Int
    var title: String
    var artist: String
    var album: String
    var genre: String
    var durationSec: Int
    var bpm: Int
    var coverColorHex: UInt64
    var accentColorHex: UInt64
    var provider: MusicProvider = .spotify
    var qualityBadge: String = "FLAC"
    var synthPreset: String = "lofi"
    var lyricsLrc: String = ""
    var localFilePath: String? = nil
    var spotifyId: String? = nil
    var ytVideoId: String? = nil
    var scTranscodingUrl: String? = nil
    var scProtocol: String? = nil
    var artworkUrl: String? = nil
    var previewUrl: String? = nil
    var directStreamUrl: String? = nil
    var isLiveStream: Bool = false
    var sourceLabel: String = "Spotify"
}

struct Playlist: Identifiable, Equatable, Codable, Sendable {
    let id: Int
    var name: String
    var badgeLabel: String = "PLAYLIST"
    var description: String
    var coverColorHex: UInt64
    var provider: MusicProvider = .spotify
    var isCollaborative: Bool = false
    var trackIds: [Int]
}

struct EqPreset: Identifiable, Equatable, Codable, Sendable {
    var name: String
    var bandsDb: [Int]
    var builtin: Bool = true
    var id: String { name }
}

struct UserSettings: Equatable, Codable {
    var audioQuality: AudioQuality = .lossless
    var crossfadeSec: Int = 3
    var gapless: Bool = true
    var normalizeVolume: Bool = true
    var playbackSpeed: Double = 1.0
    var volume: Float = 0.9
    var eqEnabled: Bool = true
    var eqPresetName: String = "Flat"
    var eqBandsDb: [Int] = [0, 0, 0, 0, 0]
    var offlineMode: Bool = false
}

struct AppearanceConfig: Equatable, Codable {
    var themePreset: AppThemePreset = .aetherObsidian
    var playerVisualStyle: PlayerVisualStyle = .vinylDisc
    var lyricEffectStyle: LyricEffectStyle = .karaoke
    var customAccentHex: UInt64? = nil
    var ambientEnabled: Bool = true

    var activeAccentHex: UInt64 {
        customAccentHex ?? themePreset.primaryHex
    }

    var accentColor: Color {
        Color(argbHex: activeAccentHex)
    }
}

struct PlayRecord: Equatable, Codable {
    let trackId: Int
    let timestampMs: Int64
    let durationSec: Int
}

struct UserTasteProfile: Equatable {
    let topGenres: [String]
    let topArtists: [String]
    let preferredBpm: Int
    let preferredProvider: MusicProvider
    let summaryLabel: String
    let discoveryQueries: [String]
}

struct RecommendedTrackItem: Identifiable, Equatable {
    let track: Track
    let reason: String
    let score: Int
    let isOnlineDiscovery: Bool
    var id: String { "\(track.id)_\(isOnlineDiscovery)" }
}

struct ListeningStats {
    let totalPlays: Int
    let totalMinutes: Int
    let likedCount: Int
    let offlineCount: Int
    let playlistCount: Int
    let topTracks: [(Track, Int)]
    let topGenres: [(String, Int)]
}

struct CuratedThemeBundle: Identifiable {
    let id: String
    let name: String
    let subtitle: String
    let preset: AppThemePreset
    let visualStyle: PlayerVisualStyle
    let symbolName: String
}

let curatedThemeBundles: [CuratedThemeBundle] = [
    CuratedThemeBundle(
        id: "apple_music",
        name: "Apple Music",
        subtitle: "Cực quang bìa & Hồng",
        preset: .appleMusicRose,
        visualStyle: .appleMusic,
        symbolName: "music.note"
    ),
    CuratedThemeBundle(
        id: "spinning_vinyl",
        name: "Đĩa than xoay",
        subtitle: "Đĩa vinyl & cần kim vàng",
        preset: .vinylNoir,
        visualStyle: .vinylDisc,
        symbolName: "opticaldisc"
    ),
    CuratedThemeBundle(
        id: "crystal_cd",
        name: "Đĩa CD Pha lê",
        subtitle: "Ánh cầu vồng & Băng Lam",
        preset: .arcticSlate,
        visualStyle: .crystalCd,
        symbolName: "circle.circle"
    ),
    CuratedThemeBundle(
        id: "retro_cassette",
        name: "Băng Cassette",
        subtitle: "Hoài cổ ấm & Dây từ",
        preset: .sunsetCopper,
        visualStyle: .cassetteTape,
        symbolName: "recordingtape"
    ),
    CuratedThemeBundle(
        id: "radial_wave",
        name: "Sóng âm Vũ trụ",
        subtitle: "48 cột quang phổ & Tím",
        preset: .midnightViolet,
        visualStyle: .radialWave,
        symbolName: "waveform.circle"
    ),
    CuratedThemeBundle(
        id: "aether_oled",
        name: "AETHER OLED",
        subtitle: "Đen thuần & Kính mờ",
        preset: .aetherObsidian,
        visualStyle: .liquidGlass,
        symbolName: "sparkles"
    )
]

func formatTimeSec(_ sec: Int) -> String {
    let safe = max(0, sec)
    let m = safe / 60
    let s = safe % 60
    return String(format: "%d:%02d", m, s)
}
