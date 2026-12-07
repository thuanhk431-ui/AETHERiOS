import Foundation
import SwiftUI

@MainActor
final class AetherViewModel: ObservableObject {

    private let store = LocalPersistenceStore()
    let audio = AetherAudioPlayer()

    // Core Library & Playback State
    @Published var tracks: [Track] = SeedCatalog.tracks
    @Published var playlists: [Playlist] = SeedCatalog.initialPlaylists
    @Published var likedIds: Set<Int> = SeedCatalog.initialLikedIds
    @Published var offlineIds: Set<Int> = []
    @Published var history: [PlayRecord] = []
    @Published var searchHistory: [String] = []

    @Published var currentTrack: Track?
    @Published var playContext: [Track] = []
    @Published var queue: [Track] = []
    @Published var isPlaying: Bool = false
    @Published var isResolvingStream: Bool = false
    @Published var isLoadingLyrics: Bool = false
    @Published var activeStreamSource: String = "AETHER Hi-Fi • Sẵn sàng"
    @Published var positionMs: Int = 0
    @Published var durationMs: Int = 243_000
    @Published var shuffleMode: ShuffleMode = .off
    @Published var repeatMode: RepeatMode = .off

    // Search, Filter & Discovery
    @Published var activeProvider: MusicProvider = .all
    @Published var searchQuery: String = ""
    @Published var onlineSearchResults: [Track] = []
    @Published var isSearchingOnline: Bool = false
    @Published var activeHomeMood: HomeRecommendationMood = .forYou
    @Published var tasteProfile: UserTasteProfile = TasteRecommendationEngine.analyzeTaste(
        catalog: SeedCatalog.tracks, history: [], likedIds: SeedCatalog.initialLikedIds, searchHistory: []
    )
    @Published var recommendedTracks: [RecommendedTrackItem] = []
    @Published var isRefreshingRecs: Bool = false

    // Settings, EQ, Theme & Utility
    @Published var settings: UserSettings = UserSettings()
    @Published var appearance: AppearanceConfig = AppearanceConfig()
    @Published var eqPresets: [EqPreset] = SeedCatalog.builtinEqPresets
    @Published var sleepTimerMinutes: Int? = nil
    @Published var toastMessage: String? = nil

    private let trackIdGen = AtomicIdGenerator(start: 200)
    private var nextPlaylistId: Int = 20
    private var artworkCache: [Int: String] = [:]
    private var playTask: Task<Void, Never>?
    private var searchTask: Task<Void, Never>?
    private var sleepTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var lastRetriedTrackId: Int?
    private var corruptedRetryMap: [Int: Int] = [:]

    var offlineDir: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("offline_audio", isDirectory: true)
    }

    var cacheDir: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        return caches.appendingPathComponent("audio_cache", isDirectory: true)
    }

    init() {
        loadPersistedState()
        bindAudioCallbacks()
        applySettingsToAudio()
        refreshTasteAndCatalogRecs()
        preloadStartupThumbnails()
        refreshOnlineRecommendations()
    }

    private func allocateTrackId() -> Int {
        let id = trackIdGen.next()
        store.save(id + 1, forKey: "aether_next_track_id")
        return id
    }

    private func allocatePlaylistId() -> Int {
        let id = nextPlaylistId
        nextPlaylistId += 1
        store.save(nextPlaylistId, forKey: "aether_next_pl_id")
        return id
    }

    private func loadPersistedState() {
        artworkCache = store.load("aether_artwork_cache", as: [Int: String].self) ?? [:]
        let extraTracks = store.load("aether_extra_tracks", as: [Track].self) ?? []
        var seen = Set<Int>()
        var combined: [Track] = []
        for var t in (extraTracks + SeedCatalog.tracks) {
            if seen.insert(t.id).inserted {
                if t.artworkUrl == nil, let cached = artworkCache[t.id] {
                    t.artworkUrl = cached
                }
                combined.append(t)
            }
        }
        tracks = combined
        let seededNextId = max(store.load("aether_next_track_id", as: Int.self) ?? 200, (combined.map(\.id).max() ?? 199) + 1)
        trackIdGen.seed(minValue: seededNextId)
        playlists = store.load("aether_playlists", as: [Playlist].self) ?? SeedCatalog.initialPlaylists
        nextPlaylistId = max(store.load("aether_next_pl_id", as: Int.self) ?? 20, (playlists.map(\.id).max() ?? 19) + 1)
        likedIds = store.load("aether_liked_ids", as: Set<Int>.self) ?? SeedCatalog.initialLikedIds
        offlineIds = store.load("aether_offline_ids", as: Set<Int>.self) ?? []
        history = store.load("aether_history", as: [PlayRecord].self) ?? []
        searchHistory = store.load("aether_search_history", as: [String].self) ?? []
        settings = store.load("aether_settings", as: UserSettings.self) ?? UserSettings()
        settings.eqBandsDb = AudioHeadroomEngine.sanitizeBandsDb(settings.eqBandsDb)
        appearance = store.load("aether_appearance", as: AppearanceConfig.self) ?? AppearanceConfig()
        let customEq = store.load("aether_custom_eq", as: [EqPreset].self) ?? []
        eqPresets = SeedCatalog.builtinEqPresets + customEq

        currentTrack = tracks.first { $0.id == 6 } ?? tracks.first
        playContext = tracks
        durationMs = (currentTrack?.durationSec ?? 243) * 1000
    }

    private func bindAudioCallbacks() {
        audio.onPositionUpdate = { [weak self] pos, dur in
            guard let self else { return }
            self.positionMs = pos
            if dur > 0 { self.durationMs = dur }
        }
        audio.onPlayingChanged = { [weak self] playing in
            self?.isPlaying = playing
        }
        audio.onTrackFinished = { [weak self] in
            self?.playNext(fromCompletion: true)
        }
        audio.onPlaybackError = { [weak self] msg in
            guard let self else { return }
            let isCorrupted = msg.hasPrefix("CORRUPTED_STREAM:")
            if let cur = self.currentTrack, !self.settings.offlineMode, (isCorrupted || self.lastRetriedTrackId != cur.id) {
                if isCorrupted {
                    let tries = self.corruptedRetryMap[cur.id] ?? 0
                    if tries >= 2 {
                        self.showToast("Không tìm thấy luồng sạch cho bài này")
                        return
                    }
                    self.corruptedRetryMap[cur.id] = tries + 1
                    Task {
                        await StreamResolver.shared.invalidateTrackCache(cur)
                        self.showToast("Phát hiện luồng rè/lỗi — tự chuyển nguồn sạch...")
                        self.playTrack(cur, context: self.playContext, initialSeekMs: 0, bypassCache: true)
                    }
                } else {
                    self.lastRetriedTrackId = cur.id
                    Task {
                        await StreamResolver.shared.invalidateTrackCache(cur)
                        self.showToast("Đang làm mới luồng âm thanh...")
                        self.playTrack(cur, context: self.playContext, initialSeekMs: self.positionMs, bypassCache: true)
                    }
                }
            } else {
                self.showToast("Lỗi phát nhạc: \(msg)")
            }
        }
        audio.onRemoteNext = { [weak self] in self?.playNext() }
        audio.onRemotePrevious = { [weak self] in self?.playPrevious() }
    }

    private func applySettingsToAudio() {
        audio.updateEqualizer(bandsDb: settings.eqBandsDb, enabled: settings.eqEnabled)
        audio.updateAudioProcessing(normalize: settings.normalizeVolume, crossfadeSeconds: settings.crossfadeSec)
        audio.setPlaybackSpeed(settings.playbackSpeed)
        audio.setVolume(settings.volume)
    }

    // MARK: - Toast

    func showToast(_ message: String) {
        toastMessage = message
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            if !Task.isCancelled { toastMessage = nil }
        }
    }

    // MARK: - Startup Thumbnail Preloading

    private func preloadStartupThumbnails() {
        let missing = tracks.filter { ($0.artworkUrl ?? "").isEmpty }
        guard !missing.isEmpty else { return }
        Task {
            for track in missing {
                if let art = await MusicMetadataBridge.resolveArtworkUrl(for: track) {
                    artworkCache[track.id] = art
                    if let idx = tracks.firstIndex(where: { $0.id == track.id }) {
                        tracks[idx].artworkUrl = art
                    }
                    if currentTrack?.id == track.id {
                        currentTrack?.artworkUrl = art
                    }
                }
            }
            store.save(artworkCache, forKey: "aether_artwork_cache")
            refreshTasteAndCatalogRecs()
        }
    }

    // MARK: - Playback Controls

    func playTrack(_ track: Track, context: [Track]? = nil, initialSeekMs: Int = 0, bypassCache: Bool = false) {
        if settings.offlineMode && !offlineIds.contains(track.id) && track.localFilePath == nil {
            showToast("Chế độ Ngoại tuyến đang bật: hãy tải bài này trước.")
            return
        }
        if !bypassCache {
            lastRetriedTrackId = nil
            corruptedRetryMap.removeValue(forKey: track.id)
        }

        // Ensure track exists in library list
        if !tracks.contains(where: { $0.id == track.id }) {
            tracks.insert(track, at: 0)
            persistExtraTracks()
        }

        let ctx = (context?.isEmpty == false) ? context! : (playContext.isEmpty ? tracks : playContext)
        playContext = ctx
        currentTrack = track
        positionMs = initialSeekMs
        durationMs = max(1, track.durationSec) * 1000
        isResolvingStream = true
        activeStreamSource = "Đang kết nối luồng Full-Length (\(track.provider.label))..."

        history.insert(PlayRecord(trackId: track.id, timestampMs: Int64(Date().timeIntervalSince1970 * 1000), durationSec: track.durationSec), at: 0)
        if history.count > 50 { history = Array(history.prefix(50)) }
        store.save(history, forKey: "aether_history")
        refreshTasteAndCatalogRecs()

        ensureLyricsLoaded(for: track)

        playTask?.cancel()
        playTask = Task {
            let targetUrl: URL
            var headers: [String: String] = [:]
            var isHls = false
            var label = "Offline Fallback Hi-Fi"
            var resolvedArt: String? = track.artworkUrl

            if let localPath = track.localFilePath, FileManager.default.fileExists(atPath: localPath) {
                targetUrl = URL(fileURLWithPath: localPath)
                label = "Tệp cục bộ • DSP 64-bit"
            } else if let offlineUrl = findOfflineFile(trackId: track.id), (offlineIds.contains(track.id) || settings.offlineMode) {
                targetUrl = offlineUrl
                label = "Ngoại tuyến (\(offlineUrl.pathExtension.uppercased())) • DSP 64-bit"
            } else if !settings.offlineMode,
                      let resolved = await StreamResolver.shared.resolveFullAudioStream(track: track, quality: settings.audioQuality, bypassCache: bypassCache),
                      let parsedUrl = URL(string: resolved.url) {
                targetUrl = parsedUrl
                headers = resolved.headers
                isHls = resolved.isHls
                label = resolved.source
                resolvedArt = resolved.artworkUrl ?? track.artworkUrl
                if let dur = resolved.durationSec, dur > 0 {
                    self.durationMs = dur * 1000
                }
            } else {
                targetUrl = AetherAudioSynthesizer.ensureTrackWavUrl(cacheDir: cacheDir, track: track)
                label = "Offline Hi-Fi • DSP 64-bit"
            }

            guard !Task.isCancelled, currentTrack?.id == track.id else { return }

            if let art = resolvedArt, !art.isEmpty {
                artworkCache[track.id] = art
                store.save(artworkCache, forKey: "aether_artwork_cache")
                if let idx = tracks.firstIndex(where: { $0.id == track.id }) {
                    tracks[idx].artworkUrl = art
                }
                currentTrack?.artworkUrl = art
            }

            isResolvingStream = false
            activeStreamSource = label
            await audio.play(url: targetUrl, headers: headers, isHls: isHls, track: currentTrack ?? track, initialSeekMs: initialSeekMs)
        }
    }

    func togglePlayPause() {
        if audio.isPlaying {
            audio.pause()
        } else if let cur = currentTrack {
            if activeStreamSource == "AETHER Hi-Fi • Sẵn sàng" {
                playTrack(cur, context: playContext)
            } else {
                audio.resume()
            }
        } else if let first = tracks.first {
            playTrack(first, context: tracks)
        }
    }

    func seek(toMs ms: Int) {
        positionMs = min(max(0, ms), max(1, durationMs))
        audio.seek(toMs: positionMs)
    }

    func playNext(fromCompletion: Bool = false) {
        guard let cur = currentTrack else { return }
        if fromCompletion && repeatMode == .one {
            playTrack(cur, context: playContext)
            return
        }
        if !queue.isEmpty {
            let next = queue.removeFirst()
            playTrack(next, context: playContext)
            return
        }
        let ctx = playContext.isEmpty ? tracks : playContext
        guard !ctx.isEmpty else { return }

        if shuffleMode == .smart {
            let recs = SmartRadioEngine.recommend(seed: cur, catalog: ctx, likedIds: likedIds, limit: 3)
            if let pick = recs.first {
                playTrack(pick, context: ctx)
                return
            }
        } else if shuffleMode == .on && ctx.count > 1 {
            let others = ctx.filter { $0.id != cur.id }
            if let pick = others.randomElement() {
                playTrack(pick, context: ctx)
                return
            }
        }

        let curIdx = ctx.firstIndex(where: { $0.id == cur.id }) ?? 0
        if curIdx + 1 < ctx.count {
            playTrack(ctx[curIdx + 1], context: ctx)
        } else if repeatMode == .all || !fromCompletion {
            playTrack(ctx[0], context: ctx)
        }
    }

    func playPrevious() {
        if positionMs > 3500 {
            seek(toMs: 0)
            return
        }
        let ctx = playContext.isEmpty ? tracks : playContext
        guard let cur = currentTrack, !ctx.isEmpty else { return }
        let curIdx = ctx.firstIndex(where: { $0.id == cur.id }) ?? 0
        let prevIdx = (curIdx - 1 + ctx.count) % ctx.count
        playTrack(ctx[prevIdx], context: ctx)
    }

    func toggleShuffle() {
        switch shuffleMode {
        case .off: shuffleMode = .on; showToast("Trộn bài: Bật")
        case .on: shuffleMode = .smart; showToast("Trộn bài: Thông minh (Smart Shuffle)")
        case .smart: shuffleMode = .off; showToast("Trộn bài: Tắt")
        }
    }

    func toggleRepeat() {
        switch repeatMode {
        case .off: repeatMode = .all; showToast("Lặp lại: Toàn bộ")
        case .all: repeatMode = .one; showToast("Lặp lại: 1 bài")
        case .one: repeatMode = .off; showToast("Lặp lại: Tắt")
        }
    }

    func toggleLike(_ track: Track) {
        if likedIds.contains(track.id) {
            likedIds.remove(track.id)
        } else {
            likedIds.insert(track.id)
            if !tracks.contains(where: { $0.id == track.id }) {
                tracks.insert(track, at: 0)
                persistExtraTracks()
            }
        }
        store.save(likedIds, forKey: "aether_liked_ids")
        refreshTasteAndCatalogRecs()
    }

    func enqueueNext(_ track: Track) {
        queue.removeAll { $0.id == track.id }
        queue.insert(track, at: 0)
        showToast("Sẽ phát tiếp theo: \(track.title)")
    }

    func enqueueEnd(_ track: Track) {
        queue.removeAll { $0.id == track.id }
        queue.append(track)
        showToast("Đã thêm vào hàng đợi: \(track.title)")
    }

    func removeFromQueue(at offsets: IndexSet) {
        queue.remove(atOffsets: offsets)
    }

    func startTrackRadio(from seed: Track) {
        let recs = SmartRadioEngine.recommend(seed: seed, catalog: tracks, likedIds: likedIds, limit: 6)
        queue = recs
        showToast("Đã tạo Radio \(recs.count) bài theo \(seed.title)")
    }

    // MARK: - Synced Lyrics

    func ensureLyricsLoaded(for track: Track) {
        if !track.lyricsLrc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return }
        isLoadingLyrics = true
        let trackId = track.id
        Task {
            let lrc = await MusicMetadataBridge.fetchSyncedLyrics(title: track.title, artist: track.artist)
            guard currentTrack?.id == trackId else { return }
            isLoadingLyrics = false
            if !lrc.isEmpty {
                currentTrack?.lyricsLrc = lrc
                if let idx = tracks.firstIndex(where: { $0.id == trackId }) {
                    tracks[idx].lyricsLrc = lrc
                }
            }
        }
    }

    // MARK: - Offline Downloads & Local Files

    private func findOfflineFile(trackId: Int) -> URL? {
        guard let items = try? FileManager.default.contentsOfDirectory(at: offlineDir, includingPropertiesForKeys: nil) else {
            return nil
        }
        return items.first { $0.lastPathComponent.hasPrefix("track_\(trackId).") }
    }

    func toggleOfflineDownload(_ track: Track) {
        if offlineIds.contains(track.id) {
            if let f = findOfflineFile(trackId: track.id) { try? FileManager.default.removeItem(at: f) }
            offlineIds.remove(track.id)
            store.save(offlineIds, forKey: "aether_offline_ids")
            showToast("Đã xóa bản ngoại tuyến: \(track.title)")
            return
        }
        showToast("Đang tải ngoại tuyến \(track.title)...")
        Task {
            if await StreamResolver.shared.downloadTrackOffline(track: track, quality: settings.audioQuality, offlineDir: offlineDir) != nil {
                offlineIds.insert(track.id)
                store.save(offlineIds, forKey: "aether_offline_ids")
                showToast("Đã lưu ngoại tuyến: \(track.title)")
            } else {
                showToast("Không thể tải bài này lúc này.")
            }
        }
    }

    func importLocalAudioFile(url: URL) {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        do {
            try FileManager.default.createDirectory(at: offlineDir, withIntermediateDirectories: true)
            let dest = offlineDir.appendingPathComponent("local_\(Int(Date().timeIntervalSince1970))_\(url.lastPathComponent)")
            if FileManager.default.fileExists(atPath: dest.path) {
                try FileManager.default.removeItem(at: dest)
            }
            try FileManager.default.copyItem(at: url, to: dest)
            let name = url.deletingPathExtension().lastPathComponent
            let track = Track(
                id: allocateTrackId(),
                title: name,
                artist: "Tệp trên iPhone",
                album: "Thư viện cục bộ",
                genre: "Local",
                durationSec: 210,
                bpm: 100,
                coverColorHex: 0xFF10241A,
                accentColorHex: 0xFF10B981,
                provider: .all,
                qualityBadge: url.pathExtension.uppercased().isEmpty ? "PCM" : url.pathExtension.uppercased(),
                localFilePath: dest.path,
                sourceLabel: "Thiết bị"
            )
            tracks.insert(track, at: 0)
            offlineIds.insert(track.id)
            persistExtraTracks()
            store.save(offlineIds, forKey: "aether_offline_ids")
            showToast("Đã nhập: \(name)")
            playTrack(track, context: tracks)
        } catch {
            showToast("Không đọc được tệp âm thanh.")
        }
    }

    // MARK: - Search & Persistent Search History

    func onSearchQueryChanged(_ raw: String) {
        searchQuery = raw
        let q = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        searchTask?.cancel()
        if q.count < 2 {
            onlineSearchResults = []
            isSearchingOnline = false
            return
        }
        isSearchingOnline = true
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 360_000_000)
            guard !Task.isCancelled else { return }
            let gen = self.trackIdGen
            let results = await MusicMetadataBridge.searchOnline(query: q, provider: activeProvider) {
                gen.next()
            }
            guard !Task.isCancelled else { return }
            onlineSearchResults = results
            isSearchingOnline = false
        }
    }

    func commitSearchQuery(_ raw: String) {
        let q = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else { return }
        searchHistory.removeAll { $0.caseInsensitiveCompare(q) == .orderedSame }
        searchHistory.insert(q, at: 0)
        if searchHistory.count > 12 { searchHistory = Array(searchHistory.prefix(12)) }
        store.save(searchHistory, forKey: "aether_search_history")
        refreshTasteAndCatalogRecs()
    }

    func removeSearchHistory(_ term: String) {
        searchHistory.removeAll { $0.caseInsensitiveCompare(term) == .orderedSame }
        store.save(searchHistory, forKey: "aether_search_history")
    }

    func clearSearchHistory() {
        searchHistory = []
        store.save(searchHistory, forKey: "aether_search_history")
    }

    // MARK: - Recommendations & Mood Filtering

    func selectHomeMood(_ mood: HomeRecommendationMood) {
        activeHomeMood = mood
        refreshTasteAndCatalogRecs()
        if mood != .forYou {
            refreshOnlineRecommendations(seedOverride: mood.searchSeed, moodReason: mood.reasonLabel)
        }
    }

    func refreshTasteAndCatalogRecs() {
        let profile = TasteRecommendationEngine.analyzeTaste(
            catalog: tracks, history: history, likedIds: likedIds, searchHistory: searchHistory
        )
        tasteProfile = profile
        var local = TasteRecommendationEngine.recommendFromCatalog(
            profile: profile,
            catalog: tracks,
            history: history,
            likedIds: likedIds,
            searchHistory: searchHistory,
            currentTrackId: currentTrack?.id,
            limit: 8
        )
        if activeHomeMood != .forYou {
            let kws = activeHomeMood.genreKeywords
            let filtered = local.filter { item in
                let hay = "\(item.track.genre) \(item.track.title) \(item.track.album)".lowercased()
                return kws.contains(where: { hay.contains($0) })
            }
            if !filtered.isEmpty { local = filtered }
        }
        let existingOnline = recommendedTracks.filter(\.isOnlineDiscovery)
        recommendedTracks = local + existingOnline.prefix(4)
    }

    func refreshOnlineRecommendations(seedOverride: String? = nil, moodReason: String? = nil) {
        let seed = seedOverride ?? tasteProfile.discoveryQueries.first ?? "lofi chill"
        isRefreshingRecs = true
        Task {
            let gen = self.trackIdGen
            let found = await MusicMetadataBridge.searchOnline(query: seed, provider: .all) {
                gen.next()
            }
            isRefreshingRecs = false
            let existingTitles = Set(tracks.map { $0.title.lowercased() })
            let fresh = found.filter { !existingTitles.contains($0.title.lowercased()) }.prefix(5).map { t in
                RecommendedTrackItem(
                    track: t,
                    reason: moodReason ?? "Mới • Hợp gu \(tasteProfile.topGenres.first ?? "nhạc của bạn")",
                    score: 75,
                    isOnlineDiscovery: true
                )
            }
            let local = TasteRecommendationEngine.recommendFromCatalog(
                profile: tasteProfile,
                catalog: tracks,
                history: history,
                likedIds: likedIds,
                searchHistory: searchHistory,
                currentTrackId: currentTrack?.id,
                limit: 6
            )
            recommendedTracks = local + fresh
        }
    }

    // MARK: - Playlists

    func createPlaylist(name: String, description: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let pl = Playlist(
            id: allocatePlaylistId(),
            name: clean,
            badgeLabel: "AETHER MIX",
            description: description.isEmpty ? "Danh sách phát cá nhân" : description,
            coverColorHex: 0xFF10241A,
            provider: .all,
            isCollaborative: false,
            trackIds: currentTrack.map { [$0.id] } ?? []
        )
        playlists.insert(pl, at: 0)
        store.save(playlists, forKey: "aether_playlists")
        showToast("Đã tạo playlist: \(clean)")
    }

    func addTrack(_ track: Track, toPlaylist playlistId: Int) {
        if !tracks.contains(where: { $0.id == track.id }) {
            tracks.insert(track, at: 0)
            persistExtraTracks()
        }
        guard let idx = playlists.firstIndex(where: { $0.id == playlistId }) else { return }
        if !playlists[idx].trackIds.contains(track.id) {
            playlists[idx].trackIds.append(track.id)
            store.save(playlists, forKey: "aether_playlists")
            showToast("Đã thêm vào \(playlists[idx].name)")
        }
    }

    // MARK: - Settings, EQ, Theme Studio & Sleep Timer

    func updateSettings(_ update: (inout UserSettings) -> Void) {
        update(&settings)
        settings.eqBandsDb = AudioHeadroomEngine.sanitizeBandsDb(settings.eqBandsDb)
        store.save(settings, forKey: "aether_settings")
        applySettingsToAudio()
    }

    func applyEqPreset(_ preset: EqPreset) {
        updateSettings { s in
            s.eqEnabled = true
            s.eqPresetName = preset.name
            s.eqBandsDb = AudioHeadroomEngine.sanitizeBandsDb(preset.bandsDb)
        }
    }

    func updateAppearance(_ update: (inout AppearanceConfig) -> Void) {
        update(&appearance)
        store.save(appearance, forKey: "aether_appearance")
    }

    func cyclePlayerVisualStyle() {
        let next = appearance.playerVisualStyle.next()
        updateAppearance { $0.playerVisualStyle = next }
        showToast("Kiểu trình phát: \(next.label)")
    }

    func cycleLyricEffectStyle() {
        let next = appearance.lyricEffectStyle.next()
        updateAppearance { $0.lyricEffectStyle = next }
    }

    func setSleepTimer(minutes: Int?) {
        sleepTask?.cancel()
        sleepTimerMinutes = minutes
        guard let mins = minutes, mins > 0 else {
            showToast("Đã tắt hẹn giờ ngủ")
            return
        }
        showToast("Hẹn giờ tắt nhạc sau \(mins) phút")
        sleepTask = Task {
            try? await Task.sleep(nanoseconds: UInt64(mins) * 60_000_000_000)
            guard !Task.isCancelled else { return }
            audio.pause()
            sleepTimerMinutes = nil
            showToast("Hết giờ hẹn ngủ — đã tạm dừng nhạc")
        }
    }

    // MARK: - Computed Helpers

    var filteredLibraryTracks: [Track] {
        let list = activeProvider == .all ? tracks : tracks.filter { $0.provider == activeProvider }
        return settings.offlineMode ? list.filter { offlineIds.contains($0.id) || $0.localFilePath != nil } : list
    }

    func computeStats() -> ListeningStats {
        let byId = Dictionary(uniqueKeysWithValues: tracks.map { ($0.id, $0) })
        let totalPlays = history.count
        let totalMinutes = max(totalPlays > 0 ? 1 : 0, history.reduce(0) { $0 + $1.durationSec } / 60)
        var counts: [Int: Int] = [:]
        var provCounts: [String: Int] = [:]
        for rec in history {
            counts[rec.trackId, default: 0] += 1
            if let t = byId[rec.trackId] {
                provCounts[t.provider.label, default: 0] += 1
            }
        }
        let topTracks = counts.sorted { $0.value > $1.value }.compactMap { (id, c) in byId[id].map { ($0, c) } }.prefix(5).map { $0 }
        let topGenres = provCounts.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }
        return ListeningStats(
            totalPlays: totalPlays,
            totalMinutes: totalMinutes,
            likedCount: likedIds.count,
            offlineCount: offlineIds.count,
            playlistCount: playlists.count,
            topTracks: topTracks,
            topGenres: topGenres
        )
    }

    private func persistExtraTracks() {
        let seedIds = Set(SeedCatalog.tracks.map(\.id))
        let extra = tracks.filter { !seedIds.contains($0.id) }
        store.save(extra, forKey: "aether_extra_tracks")
    }
}
