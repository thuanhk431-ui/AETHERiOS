import Foundation

// MARK: - Seed Catalog & Mastering-Safe Presets (1:1 parity with AETHER v7.6.1)

enum SeedCatalog {
    static let tracks: [Track] = [
        Track(
            id: 1,
            title: "Sài Gòn Đêm Mưa (Lo-Fi Flip)",
            artist: "Kien & Nguyen",
            album: "Underground Lo-Fi",
            genre: "Lo-Fi",
            durationSec: 192,
            bpm: 84,
            coverColorHex: 0xFF2C1E10,
            accentColorHex: 0xFFD97706,
            provider: .soundcloud,
            qualityBadge: "WAV",
            synthPreset: "lofi",
            lyricsLrc: """
            [00:03.50] Đèn phố loang dài trên mặt đường ướt mưa
            [00:08.00] Tiếng xe đi qua chậm lại giữa đêm khuya
            [00:12.50] Ly cà phê sữa đá còn thơm trên bàn gỗ cũ
            [00:17.20] Nhịp trống lo-fi gõ nhẹ bên hiên nhà
            [00:22.00] Từng giọt mưa rơi đều như lời thì thầm
            [00:26.80] Thành phố ngủ yên trong ánh đèn vàng ấm
            [00:31.50] ♪
            [00:37.50] Gió thổi qua ban công mang mùi đất ẩm
            [00:42.20] Tai nghe vang lên giai điệu cũ thật chậm
            [00:47.00] Chẳng cần đi đâu vội khi đêm còn dài
            [00:51.80] Giữ riêng khoảnh khắc này cho riêng hai ta
            [00:56.80] Sài Gòn đêm mưa trôi nhẹ theo tiếng đàn
            [01:02.00] Ánh sáng neon tan vào khoảng không tĩnh lặng
            [01:07.50] ♪
            [01:14.00] Từng dòng ký ức quay về qua băng từ ấm
            [01:19.00] Ngoài kia mưa vẫn rơi đều không dừng lại
            [01:24.20] Nhắm mắt lại nghe nhịp bass thật êm
            [01:29.50] Đêm nay chỉ còn âm nhạc và cơn mưa Sài Gòn
            """,
            sourceLabel: "SoundCloud"
        ),
        Track(
            id: 2,
            title: "Resonance (Analog Tape Master)",
            artist: "HOME",
            album: "Odyssey",
            genre: "Synthwave",
            durationSec: 212,
            bpm: 100,
            coverColorHex: 0xFF2B1C0E,
            accentColorHex: 0xFFF59E0B,
            provider: .soundcloud,
            qualityBadge: "WAV",
            synthPreset: "synthwave",
            sourceLabel: "SoundCloud"
        ),
        Track(
            id: 3,
            title: "Nàng Thơ (Live Acoustic)",
            artist: "Hoàng Dũng",
            album: "Acoustic Sessions",
            genre: "Acoustic",
            durationSec: 254,
            bpm: 78,
            coverColorHex: 0xFF261214,
            accentColorHex: 0xFFFF0000,
            provider: .ytMusic,
            qualityBadge: "OPUS",
            synthPreset: "acoustic",
            sourceLabel: "YT Music"
        ),
        Track(
            id: 4,
            title: "Lạ Lùng (Phòng Trà Live)",
            artist: "Vũ.",
            album: "Acoustic Sessions",
            genre: "Indie",
            durationSec: 261,
            bpm: 80,
            coverColorHex: 0xFF241013,
            accentColorHex: 0xFFFF0000,
            provider: .ytMusic,
            qualityBadge: "OPUS",
            synthPreset: "acoustic",
            sourceLabel: "YT Music"
        ),
        Track(
            id: 5,
            title: "Lần Cuối (Acoustic Session)",
            artist: "Ngọt",
            album: "Acoustic Sessions",
            genre: "Indie",
            durationSec: 225,
            bpm: 88,
            coverColorHex: 0xFF291216,
            accentColorHex: 0xFFFF0000,
            provider: .ytMusic,
            qualityBadge: "OPUS",
            synthPreset: "indie",
            sourceLabel: "YT Music"
        ),
        Track(
            id: 6,
            title: "Midnight City",
            artist: "M83",
            album: "Hurry Up, We're Dreaming",
            genre: "Synth-Pop",
            durationSec: 243,
            bpm: 105,
            coverColorHex: 0xFF0E241C,
            accentColorHex: 0xFF1DB954,
            provider: .spotify,
            qualityBadge: "FLAC",
            synthPreset: "synthwave",
            spotifyId: "6GyFP1nfCDB8lbD2bG0Hq9",
            sourceLabel: "Spotify"
        ),
        Track(
            id: 7,
            title: "Blinding Lights",
            artist: "The Weeknd",
            album: "After Hours",
            genre: "Synth-Pop",
            durationSec: 200,
            bpm: 171,
            coverColorHex: 0xFF281012,
            accentColorHex: 0xFF1DB954,
            provider: .spotify,
            qualityBadge: "FLAC",
            synthPreset: "synthwave",
            spotifyId: "0VjIjW4GlUZAMYd2vXMi3b",
            sourceLabel: "Spotify"
        ),
        Track(
            id: 8,
            title: "Chúng Ta Của Hiện Tại",
            artist: "Sơn Tùng M-TP",
            album: "Chúng Ta",
            genre: "V-Pop",
            durationSec: 301,
            bpm: 96,
            coverColorHex: 0xFF10241A,
            accentColorHex: 0xFF1DB954,
            provider: .spotify,
            qualityBadge: "FLAC",
            synthPreset: "acoustic",
            spotifyId: "17iGUekw5nFt5mIRJcUm3R",
            sourceLabel: "Spotify"
        )
    ]

    static let initialPlaylists: [Playlist] = [
        Playlist(id: 1, name: "Đêm Sài Gòn & Synth", badgeLabel: "SPOTIFY MIX", description: "M83, Hoàng Dũng, Vũ, Ngọt", coverColorHex: 0xFF0F241B, provider: .spotify, isCollaborative: true, trackIds: [6, 7, 8]),
        Playlist(id: 2, name: "Acoustic Sessions", badgeLabel: "YT MUSIC LIVE", description: "Bản thu live phòng trà không tạp âm", coverColorHex: 0xFF241114, provider: .ytMusic, isCollaborative: false, trackIds: [3, 4, 5]),
        Playlist(id: 3, name: "Underground Lo-Fi", badgeLabel: "SOUNDCLOUD", description: "Beat tape độc lập & Chillhop", coverColorHex: 0xFF26170D, provider: .soundcloud, isCollaborative: true, trackIds: [1, 2])
    ]

    static let initialLikedIds: Set<Int> = [1, 2, 6, 7]

    static let builtinEqPresets: [EqPreset] = [
        EqPreset(name: "Flat", bandsDb: [0, 0, 0, 0, 0]),
        EqPreset(name: "Bass Boost", bandsDb: [4, 2, -1, 0, 1]),
        EqPreset(name: "Vocal Clarity", bandsDb: [-2, 0, 3, 3, 0]),
        EqPreset(name: "Electronic", bandsDb: [3, 1, -1, 2, 3]),
        EqPreset(name: "Rock", bandsDb: [3, 0, -1, 2, 4]),
        EqPreset(name: "Acoustic", bandsDb: [1, 2, 0, 2, 1]),
        EqPreset(name: "Late Night", bandsDb: [-3, 0, 2, 1, -2]),
        EqPreset(name: "Jazz", bandsDb: [2, 1, -1, 2, 2])
    ]
}

// MARK: - LRC Synced Lyrics Parser

enum LrcParser {
    private static let regex = try! NSRegularExpression(pattern: #"^\[(\d{2}):(\d{2})(?:\.(\d{1,3}))?\]\s*(.*)$"#)

    static func parse(_ lrc: String) -> [LyricLine] {
        guard !lrc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [] }
        var result: [LyricLine] = []
        for raw in lrc.components(separatedBy: .newlines) {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            let range = NSRange(trimmed.startIndex..., in: trimmed)
            guard let m = regex.firstMatch(in: trimmed, range: range),
                  let rMin = Range(m.range(at: 1), in: trimmed),
                  let rSec = Range(m.range(at: 2), in: trimmed),
                  let rTxt = Range(m.range(at: 4), in: trimmed),
                  let mins = Int64(trimmed[rMin]),
                  let secs = Int64(trimmed[rSec]) else { continue }
            var ms: Int64 = 0
            if m.range(at: 3).location != NSNotFound, let rMs = Range(m.range(at: 3), in: trimmed) {
                let rawMs = String(trimmed[rMs]).padding(toLength: 3, withPad: "0", startingAt: 0)
                ms = Int64(rawMs) ?? 0
            }
            let txt = String(trimmed[rTxt]).trimmingCharacters(in: .whitespaces)
            result.append(LyricLine(timeMs: (mins * 60 + secs) * 1000 + ms, text: txt.isEmpty ? "♪" : txt))
        }
        return result.sorted { $0.timeMs < $1.timeMs }
    }

    static func activeLineIndex(lines: [LyricLine], positionMs: Int64) -> Int {
        var active = -1
        for (i, line) in lines.enumerated() {
            if line.timeMs <= positionMs + 150 { active = i } else { break }
        }
        return active
    }
}

// MARK: - Smart Radio & Taste Recommendation Engine

enum SmartRadioEngine {
    static func recommend(seed: Track, catalog: [Track], likedIds: Set<Int>, limit: Int = 6) -> [Track] {
        catalog.filter { $0.id != seed.id }.sorted { a, b in
            score(a, seed: seed, liked: likedIds) > score(b, seed: seed, liked: likedIds)
        }.prefix(limit).map { $0 }
    }

    private static func score(_ c: Track, seed: Track, liked: Set<Int>) -> Int {
        var s = 0
        if c.genre.caseInsensitiveCompare(seed.genre) == .orderedSame { s += 50 }
        if c.artist.caseInsensitiveCompare(seed.artist) == .orderedSame { s += 30 }
        s += max(0, 25 - abs(c.bpm - seed.bpm))
        if liked.contains(c.id) { s += 10 }
        return s
    }
}

enum TasteRecommendationEngine {
    private static let genreHints: [([String], String)] = [
        (["lofi", "lo-fi", "chill", "study", "mưa", "rain"], "Lo-Fi"),
        (["synth", "synthwave", "retrowave", "outrun", "80s", "neon"], "Synthwave"),
        (["synth-pop", "synthpop", "weeknd", "m83", "pop"], "Synth-Pop"),
        (["acoustic", "phòng trà", "guitar", "live", "mộc"], "Acoustic"),
        (["indie", "ngọt", "vũ", "cá hồi hoang", "chillies"], "Indie"),
        (["v-pop", "vpop", "sơn tùng", "ballad", "việt", "nhạc trẻ"], "V-Pop"),
        (["rap", "hip-hop", "hiphop", "trap", "underground"], "Hip-Hop"),
        (["edm", "house", "electronic", "remix"], "Electronic"),
        (["jazz", "piano", "ambient", "sleep", "ngủ"], "Ambient")
    ]

    static func analyzeTaste(
        catalog: [Track],
        history: [PlayRecord],
        likedIds: Set<Int>,
        searchHistory: [String]
    ) -> UserTasteProfile {
        let byId = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, $0) })
        var genreW: [String: Int] = [:]
        var artistW: [String: Int] = [:]
        var provW: [MusicProvider: Int] = [:]
        var bpmSum = 0
        var bpmTotal = 0

        func addSignal(_ t: Track, weight: Int) {
            let g = t.genre.trimmingCharacters(in: .whitespaces)
            if !g.isEmpty && !["music", "online", "spotify"].contains(g.lowercased()) {
                genreW[g, default: 0] += weight
            }
            let a = t.artist.trimmingCharacters(in: .whitespaces)
            if !a.isEmpty && a.lowercased() != "local file" {
                artistW[a, default: 0] += weight
            }
            if t.provider != .all { provW[t.provider, default: 0] += weight }
            if (50...220).contains(t.bpm) {
                bpmSum += t.bpm * weight
                bpmTotal += weight
            }
        }

        for id in likedIds { if let t = byId[id] { addSignal(t, weight: 6) } }
        for (idx, rec) in history.prefix(30).enumerated() {
            let w = idx < 3 ? 5 : (idx < 10 ? 3 : 2)
            if let t = byId[rec.trackId] { addSignal(t, weight: w) }
        }

        let cleanSearches = searchHistory
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.count >= 2 && !$0.lowercased().hasPrefix("http") && !$0.lowercased().hasPrefix("spotify:") }

        for (idx, q) in cleanSearches.prefix(8).enumerated() {
            let qLow = q.lowercased()
            let w = idx < 3 ? 5 : 3
            for (kws, canonical) in genreHints where kws.contains(where: { qLow.contains($0) }) {
                genreW[canonical, default: 0] += w
            }
            for t in catalog where t.artist.lowercased().contains(qLow) || t.title.lowercased().contains(qLow) {
                addSignal(t, weight: 2)
            }
        }

        var topGenres = genreW.sorted { $0.value > $1.value }.map(\.key).prefix(3).map { $0 }
        if topGenres.isEmpty { topGenres = ["Synth-Pop", "Lo-Fi", "Acoustic"] }
        let topArtists = artistW.sorted { $0.value > $1.value }.map(\.key).prefix(3).map { $0 }
        let prefBpm = bpmTotal > 0 ? min(max(Int((Double(bpmSum) / Double(bpmTotal)).rounded()), 65), 180) : 98
        let prefProv = provW.max { $0.value < $1.value }?.key ?? .all

        var seeds: [String] = []
        func appendSeed(_ s: String) {
            if !s.isEmpty && !seeds.contains(where: { $0.caseInsensitiveCompare(s) == .orderedSame }) {
                seeds.append(s)
            }
        }
        cleanSearches.prefix(2).forEach(appendSeed)
        if let firstArtist = topArtists.first {
            appendSeed(firstArtist)
        }
        for g in topGenres {
            switch g.lowercased() {
            case "lo-fi": appendSeed("lofi chill night")
            case "acoustic": appendSeed("acoustic phòng trà việt")
            case "indie": appendSeed("indie việt chill")
            case "synth-pop", "synthwave": appendSeed("synthwave night drive")
            case "v-pop": appendSeed("vpop chill ballad")
            default: appendSeed("\(g) chill mix")
            }
        }

        return UserTasteProfile(
            topGenres: topGenres,
            topArtists: topArtists,
            preferredBpm: prefBpm,
            preferredProvider: prefProv,
            summaryLabel: topGenres.joined(separator: " • "),
            discoveryQueries: Array(seeds.prefix(5))
        )
    }

    static func recommendFromCatalog(
        profile: UserTasteProfile,
        catalog: [Track],
        history: [PlayRecord],
        likedIds: Set<Int>,
        searchHistory: [String],
        currentTrackId: Int? = nil,
        limit: Int = 8
    ) -> [RecommendedTrackItem] {
        guard !catalog.isEmpty else { return [] }
        let recent3 = Set(history.prefix(3).map(\.trackId))
        let candidates = catalog.filter { $0.id != currentTrackId }
        let list = candidates.isEmpty ? catalog : candidates

        return list.map { track in
            var score = 10
            var reason = "Gợi ý cho bạn"
            var reasonW = 0

            func consider(_ r: String, _ w: Int) {
                if w > reasonW { reasonW = w; reason = r }
            }

            if let gRank = profile.topGenres.firstIndex(where: { $0.caseInsensitiveCompare(track.genre) == .orderedSame }) {
                let pts = gRank == 0 ? 45 : (gRank == 1 ? 34 : 24)
                score += pts
                consider("Hợp gu \(track.genre)", pts)
            }
            if let aRank = profile.topArtists.firstIndex(where: { $0.caseInsensitiveCompare(track.artist) == .orderedSame }) {
                let pts = aRank == 0 ? 38 : 28
                score += pts
                consider("Nghệ sĩ bạn thích • \(track.artist)", pts)
            }
            if likedIds.contains(track.id) { score += 16 }
            if recent3.contains(track.id) { score -= 18 }
            score += max(0, 15 - abs(track.bpm - profile.preferredBpm) / 5)

            return RecommendedTrackItem(track: track, reason: reason, score: score, isOnlineDiscovery: false)
        }
        .sorted { $0.score > $1.score }
        .prefix(limit)
        .map { $0 }
    }
}

final class AtomicIdGenerator: @unchecked Sendable {
    private let lock = NSLock()
    private var current: Int

    init(start: Int = 200) {
        self.current = start
    }

    func seed(minValue: Int) {
        lock.lock()
        if minValue > current { current = minValue }
        lock.unlock()
    }

    func next() -> Int {
        lock.lock()
        let v = current
        current += 1
        lock.unlock()
        return v
    }
}

// MARK: - Online Metadata, Artwork, Search & Synced Lyrics Bridge

enum MusicMetadataBridge {
    private static let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 10
        return URLSession(configuration: c)
    }()

    /// 4-tier artwork resolver: Spotify oEmbed -> Deezer -> iTunes -> iTunes title-only.
    static func resolveArtworkUrl(for track: Track) async -> String? {
        if let existing = track.artworkUrl, existing.hasPrefix("http") { return existing }

        if let spId = track.spotifyId, !spId.isEmpty,
           let url = URL(string: "https://open.spotify.com/oembed?url=https://open.spotify.com/track/\(spId)"),
           let (data, _) = try? await session.data(from: url),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let thumb = json["thumbnail_url"] as? String, thumb.hasPrefix("http") {
            return thumb
        }

        let cleanTitle = StreamResolver.cleanTitleCore(track.title)
        let query = "\(cleanTitle) \(track.artist)".trimmingCharacters(in: .whitespaces)
        if let enc = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            if let url = URL(string: "https://api.deezer.com/search?q=\(enc)&limit=1"),
               let (data, _) = try? await session.data(from: url),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let arr = json["data"] as? [[String: Any]],
               let album = arr.first?["album"] as? [String: Any],
               let cover = (album["cover_big"] as? String) ?? (album["cover_medium"] as? String),
               cover.hasPrefix("http") {
                return cover
            }

            if let url = URL(string: "https://itunes.apple.com/search?term=\(enc)&media=music&limit=1"),
               let (data, _) = try? await session.data(from: url),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let arr = json["results"] as? [[String: Any]],
               let art100 = arr.first?["artworkUrl100"] as? String {
                let art512 = art100.replacingOccurrences(of: "100x100", with: "512x512")
                if art512.hasPrefix("http") { return art512 }
            }
        }
        return nil
    }

    static func fetchSyncedLyrics(title: String, artist: String) async -> String {
        let cleanTitle = StreamResolver.cleanTitleCore(title)
        guard let tEnc = cleanTitle.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let aEnc = artist.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://lrclib.net/api/get?track_name=\(tEnc)&artist_name=\(aEnc)") else {
            return ""
        }
        var req = URLRequest(url: url)
        req.setValue("AetherMusic/7.6.2", forHTTPHeaderField: "User-Agent")
        guard let (data, resp) = try? await session.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return "" }

        if let synced = json["syncedLyrics"] as? String, !synced.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return synced
        }
        if let plain = json["plainLyrics"] as? String, !plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let lines = plain.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            return lines.enumerated().map { idx, line in
                let sec = idx * 4
                return String(format: "[%02d:%02d.00] %@", sec / 60, sec % 60, line)
            }.joined(separator: "\n")
        }
        return ""
    }

    static func searchOnline(query: String, provider: MusicProvider, idAlloc: @escaping @Sendable () -> Int) async -> [Track] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }

        var collected: [Track] = []
        if provider == .soundcloud || provider == .all {
            let sc = await StreamResolver.shared.searchSoundCloudTracks(query: trimmed, idAlloc: idAlloc, limit: provider == .soundcloud ? 10 : 5)
            collected.append(contentsOf: sc)
        }
        if provider != .soundcloud {
            let dz = await searchDeezer(query: trimmed, provider: provider == .ytMusic ? .ytMusic : .spotify, idAlloc: idAlloc)
            collected.append(contentsOf: dz)
            if dz.isEmpty {
                let it = await searchItunes(query: trimmed, idAlloc: idAlloc)
                collected.append(contentsOf: it)
            }
        }
        return collected
    }

    private static func searchDeezer(query: String, provider: MusicProvider, idAlloc: @Sendable () -> Int) async -> [Track] {
        guard let enc = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://api.deezer.com/search?q=\(enc)&limit=10"),
              let (data, _) = try? await session.data(from: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = json["data"] as? [[String: Any]] else { return [] }

        return list.map { item in
            let artist = (item["artist"] as? [String: Any])?["name"] as? String ?? "Unknown"
            let album = item["album"] as? [String: Any]
            let cover = (album?["cover_big"] as? String) ?? (album?["cover_medium"] as? String)
            return Track(
                id: idAlloc(),
                title: (item["title"] as? String) ?? "Unknown",
                artist: artist,
                album: (album?["title"] as? String) ?? "Single",
                genre: provider == .ytMusic ? "YT Music" : "Pop",
                durationSec: max(30, (item["duration"] as? Int) ?? 200),
                bpm: 110,
                coverColorHex: provider == .ytMusic ? 0xFF281014 : 0xFF11261C,
                accentColorHex: provider.accentHex,
                provider: provider,
                qualityBadge: provider.qualityBadge,
                artworkUrl: cover,
                previewUrl: item["preview"] as? String,
                sourceLabel: provider.label
            )
        }
    }

    private static func searchItunes(query: String, idAlloc: @Sendable () -> Int) async -> [Track] {
        guard let enc = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://itunes.apple.com/search?term=\(enc)&media=music&limit=10"),
              let (data, _) = try? await session.data(from: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = json["results"] as? [[String: Any]] else { return [] }

        return list.map { item in
            let art = (item["artworkUrl100"] as? String)?.replacingOccurrences(of: "100x100", with: "512x512")
            return Track(
                id: idAlloc(),
                title: (item["trackName"] as? String) ?? "Unknown",
                artist: (item["artistName"] as? String) ?? "Unknown",
                album: (item["collectionName"] as? String) ?? "Single",
                genre: (item["primaryGenreName"] as? String) ?? "Pop",
                durationSec: max(30, ((item["trackTimeMillis"] as? Int) ?? 200_000) / 1000),
                bpm: 110,
                coverColorHex: 0xFF11261C,
                accentColorHex: 0xFF1DB954,
                provider: .spotify,
                qualityBadge: "FLAC",
                artworkUrl: art,
                previewUrl: item["previewUrl"] as? String,
                sourceLabel: "Spotify"
            )
        }
    }
}

// MARK: - UserDefaults Persistence Store

final class LocalPersistenceStore {
    private let defaults = UserDefaults.standard
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    func load<T: Decodable>(_ key: String, as type: T.Type) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? decoder.decode(type, from: data)
    }

    func save<T: Encodable>(_ value: T, forKey key: String) {
        if let data = try? encoder.encode(value) {
            defaults.set(data, forKey: key)
        }
    }
}
