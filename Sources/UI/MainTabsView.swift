import SwiftUI
import UniformTypeIdentifiers

enum AppNavTab: Int, CaseIterable {
    case home = 0
    case search = 1
    case library = 2
    case stats = 3

    var label: String {
        switch self {
        case .home: return "Trang chủ"
        case .search: return "Tìm kiếm"
        case .library: return "Thư viện"
        case .stats: return "Thống kê"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .search: return "magnifyingglass"
        case .library: return "music.note.list"
        case .stats: return "chart.bar.fill"
        }
    }
}

struct RootAetherView: View {
    @StateObject private var vm = AetherViewModel()

    @State private var activeTab: AppNavTab = .home
    @State private var showNowPlaying: Bool = false
    @State private var showThemeStudio: Bool = false
    @State private var showEqualizer: Bool = false
    @State private var showSleepTimerSheet: Bool = false
    @State private var showCreatePlaylist: Bool = false
    @State private var showFileImporter: Bool = false
    @State private var newPlaylistName: String = ""
    @State private var newPlaylistDesc: String = ""
    @State private var selectedPlaylist: Playlist? = nil

    private var accent: Color { vm.appearance.accentColor }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Pure OLED Black (#000000) base canvas
            LinearGradient(
                colors: [Color(argbHex: vm.appearance.themePreset.bgTopHex), Color.black],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            // Active Tab Screen
            Group {
                switch activeTab {
                case .home:
                    HomeTabView(
                        vm: vm,
                        onOpenSearch: { activeTab = .search },
                        onOpenTheme: { showThemeStudio = true },
                        onOpenNowPlaying: { showNowPlaying = true },
                        onCreatePlaylist: { showCreatePlaylist = true },
                        onOpenPlaylist: { selectedPlaylist = $0 }
                    )
                case .search:
                    SearchTabView(vm: vm)
                case .library:
                    LibraryTabView(
                        vm: vm,
                        onCreatePlaylist: { showCreatePlaylist = true },
                        onImportFile: { showFileImporter = true },
                        onOpenPlaylist: { selectedPlaylist = $0 }
                    )
                case .stats:
                    StatsTabView(
                        vm: vm,
                        onOpenEq: { showEqualizer = true },
                        onOpenSleepTimer: { showSleepTimerSheet = true },
                        onOpenTheme: { showThemeStudio = true }
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Toast Notification
            if let msg = vm.toastMessage {
                Text(msg)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Color(argbHex: 0xFF15181C).opacity(0.95)).overlay(Capsule().strokeBorder(accent.opacity(0.55), lineWidth: 1)))
                    .padding(.bottom, vm.currentTrack != nil ? 156 : 86)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // Persistent Bottom Chrome: OLED Scrim + Floating Liquid Glass Capsule Mini-Player + Bottom Nav Bar
            VStack(spacing: 8) {
                if let current = vm.currentTrack {
                    FloatingCapsuleMiniPlayer(
                        track: current,
                        accent: accent,
                        isPlaying: vm.isPlaying,
                        isResolving: vm.isResolvingStream,
                        positionMs: vm.positionMs,
                        durationMs: vm.durationMs,
                        onOpen: { showNowPlaying = true },
                        onTogglePlayPause: vm.togglePlayPause,
                        onNext: { vm.playNext() }
                    )
                    .padding(.horizontal, 12)
                }

                // Pure OLED Bottom Tab Bar
                HStack(spacing: 0) {
                    ForEach(AppNavTab.allCases, id: \.rawValue) { tab in
                        let selected = activeTab == tab
                        Button {
                            activeTab = tab
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: tab.icon)
                                    .font(.system(size: 19, weight: selected ? .bold : .regular))
                                Text(tab.label)
                                    .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                            }
                            .foregroundColor(selected ? .white : .white.opacity(0.45))
                            .frame(maxWidth: .infinity)
                            .padding(.top, 8)
                            .padding(.bottom, 4)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .background(Color.black.opacity(0.96).ignoresSafeArea(edges: .bottom))
                .overlay(Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5), alignment: .top)
            }
            .background(
                LinearGradient(
                    colors: [.clear, .black.opacity(0.88), .black],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea(edges: .bottom)
            )
        }
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: $showNowPlaying) {
            NowPlayingView(
                vm: vm,
                onDismiss: { showNowPlaying = false },
                onOpenTheme: { showThemeStudio = true },
                onOpenEq: { showEqualizer = true },
                onOpenSleepTimer: { showSleepTimerSheet = true }
            )
            .sheet(isPresented: $showThemeStudio) {
                ThemeStudioView(vm: vm, onDismiss: { showThemeStudio = false })
            }
            .sheet(isPresented: $showEqualizer) {
                EqualizerSheetView(vm: vm, onDismiss: { showEqualizer = false })
            }
            .sheet(isPresented: $showSleepTimerSheet) {
                SleepTimerSheetView(vm: vm, onDismiss: { showSleepTimerSheet = false })
            }
        }
        .sheet(isPresented: $showThemeStudio) {
            ThemeStudioView(vm: vm, onDismiss: { showThemeStudio = false })
        }
        .sheet(isPresented: $showEqualizer) {
            EqualizerSheetView(vm: vm, onDismiss: { showEqualizer = false })
        }
        .sheet(isPresented: $showSleepTimerSheet) {
            SleepTimerSheetView(vm: vm, onDismiss: { showSleepTimerSheet = false })
        }
        .sheet(item: $selectedPlaylist) { pl in
            PlaylistDetailSheetView(vm: vm, playlist: pl, onDismiss: { selectedPlaylist = nil })
        }
        .alert("Tạo danh sách phát mới", isPresented: $showCreatePlaylist) {
            TextField("Tên playlist", text: $newPlaylistName)
            TextField("Mô tả ngắn (tuỳ chọn)", text: $newPlaylistDesc)
            Button("Hủy", role: .cancel) {
                newPlaylistName = ""
                newPlaylistDesc = ""
            }
            Button("Tạo") {
                vm.createPlaylist(name: newPlaylistName, description: newPlaylistDesc)
                newPlaylistName = ""
                newPlaylistDesc = ""
            }
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.audio],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let first = urls.first {
                vm.importLocalAudioFile(url: first)
            }
        }
    }
}

// MARK: - Floating Liquid Glass Capsule Mini-Player

struct FloatingCapsuleMiniPlayer: View {
    let track: Track
    let accent: Color
    let isPlaying: Bool
    let isResolving: Bool
    let positionMs: Int
    let durationMs: Int
    let onOpen: () -> Void
    let onTogglePlayPause: () -> Void
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                ProceduralArtworkView(
                    title: track.title,
                    subtitle: track.artist,
                    artworkUrl: track.artworkUrl,
                    baseColorHex: track.coverColorHex,
                    accentColorHex: track.accentColorHex,
                    size: 42,
                    cornerRadius: 10
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        Text(track.artist)
                            .font(.system(size: 12))
                            .foregroundColor(OledGlass.textSecondary)
                            .lineLimit(1)
                        Text(track.qualityBadge)
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.85))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.12)))
                    }
                }

                Spacer()

                Button(action: onTogglePlayPause) {
                    Group {
                        if isResolving {
                            ProgressView().tint(.black).scaleEffect(0.75)
                        } else {
                            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.black)
                        }
                    }
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.white))
                }
                .buttonStyle(.plain)

                Button(action: onNext) {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.white.opacity(0.88))
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)

            // Integrated 2pt flush hairline progress bar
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
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(argbHex: 0xFF141619).opacity(0.92))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
        )
        .shadow(color: .black.opacity(0.65), radius: 14, y: 6)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
    }
}

// MARK: - Tab 1: Trang chủ (Home)

struct HomeTabView: View {
    @ObservedObject var vm: AetherViewModel
    let onOpenSearch: () -> Void
    let onOpenTheme: () -> Void
    let onOpenNowPlaying: () -> Void
    let onCreatePlaylist: () -> Void
    let onOpenPlaylist: (Playlist) -> Void

    private var accent: Color { vm.appearance.accentColor }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                // Brand Header (Clean AETHER mark + Search + Palette)
                HStack(spacing: 10) {
                    ZStack {
                        Circle().strokeBorder(accent.opacity(0.45), lineWidth: 1.5).frame(width: 34, height: 34)
                        Circle().strokeBorder(accent, lineWidth: 2).frame(width: 20, height: 20)
                        Circle().fill(accent).frame(width: 7, height: 7)
                    }
                    Text("AETHER")
                        .font(.system(size: 19, weight: .black, design: .rounded))
                        .tracking(2.0)
                        .foregroundColor(.white)

                    Spacer()

                    Button(action: onOpenSearch) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(Color.white.opacity(0.08)).overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 1)))
                    }
                    .buttonStyle(.plain)

                    Button(action: onOpenTheme) {
                        Image(systemName: "paintpalette.fill")
                            .font(.system(size: 16))
                            .foregroundColor(.white)
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(Color.white.opacity(0.08)).overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 1)))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 6)

                // Compact "Tiếp tục nghe" Quick-Resume Hero Card
                if let cur = vm.currentTrack {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Tiếp tục nghe")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)

                        HStack(spacing: 14) {
                            ProceduralArtworkView(
                                title: cur.title,
                                subtitle: cur.artist,
                                artworkUrl: cur.artworkUrl,
                                baseColorHex: cur.coverColorHex,
                                accentColorHex: cur.accentColorHex,
                                size: 62,
                                cornerRadius: 14
                            )
                            VStack(alignment: .leading, spacing: 4) {
                                Text(cur.title)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                Text("\(cur.artist) • \(cur.provider.label)")
                                    .font(.system(size: 12.5))
                                    .foregroundColor(OledGlass.textSecondary)
                                    .lineLimit(1)
                                Text(formatTimeSec(cur.durationSec))
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(OledGlass.textMuted)
                            }
                            Spacer()
                            Button {
                                if vm.isPlaying { onOpenNowPlaying() } else { vm.togglePlayPause() }
                            } label: {
                                Image(systemName: vm.isPlaying ? "pause.fill" : "play.fill")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundColor(.black)
                                    .frame(width: 44, height: 44)
                                    .background(Circle().fill(Color.white))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 20, fillOpacity: 0.08, borderOpacity: 0.16)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if vm.isPlaying { onOpenNowPlaying() } else { vm.playTrack(cur, context: vm.tracks) }
                        }
                    }
                }

                // Provider Filter Pills
                ProviderFilterPillsRow(activeProvider: vm.activeProvider, totalCount: vm.tracks.count) { prov in
                    vm.activeProvider = prov
                }

                // Personalized "Gợi ý cho bạn" + Mood Pills
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 14))
                                    .foregroundColor(accent)
                                Text("Gợi ý cho bạn")
                                    .font(.system(size: 16.5, weight: .bold))
                                    .foregroundColor(.white)
                            }
                            Text("Theo gu: \(vm.tasteProfile.summaryLabel)")
                                .font(.system(size: 11.5))
                                .foregroundColor(OledGlass.textSecondary)
                        }
                        Spacer()
                        Button {
                            vm.refreshOnlineRecommendations()
                        } label: {
                            HStack(spacing: 4) {
                                if vm.isRefreshingRecs {
                                    ProgressView().tint(accent).scaleEffect(0.65)
                                } else {
                                    Image(systemName: "arrow.clockwise")
                                        .font(.system(size: 11, weight: .semibold))
                                }
                                Text("Làm mới")
                                    .font(.system(size: 11.5, weight: .semibold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.08)).overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1)))
                        }
                        .buttonStyle(.plain)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(HomeRecommendationMood.allCases) { mood in
                                let active = vm.activeHomeMood == mood
                                Button { vm.selectHomeMood(mood) } label: {
                                    Text(mood.label)
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundColor(active ? .white : .white.opacity(0.72))
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 7)
                                        .background(
                                            Capsule()
                                                .fill(active ? Color.white.opacity(0.16) : Color.white.opacity(0.06))
                                                .overlay(Capsule().strokeBorder(active ? Color.white.opacity(0.65) : Color.white.opacity(0.12), lineWidth: 1))
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(vm.recommendedTracks.prefix(8)) { item in
                                VStack(alignment: .leading, spacing: 8) {
                                    ZStack(alignment: .bottomTrailing) {
                                        ProceduralArtworkView(
                                            title: item.track.title,
                                            subtitle: item.track.artist,
                                            artworkUrl: item.track.artworkUrl,
                                            baseColorHex: item.track.coverColorHex,
                                            accentColorHex: item.track.accentColorHex,
                                            size: 138,
                                            cornerRadius: 14
                                        )
                                        Circle()
                                            .fill(Color.white)
                                            .frame(width: 34, height: 34)
                                            .overlay(Image(systemName: "play.fill").font(.system(size: 13)).foregroundColor(.black))
                                            .padding(8)
                                    }
                                    Text(item.track.title)
                                        .font(.system(size: 13.5, weight: .bold))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                    Text(item.track.artist)
                                        .font(.system(size: 11.5))
                                        .foregroundColor(OledGlass.textSecondary)
                                        .lineLimit(1)
                                    Text(item.reason)
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundColor(accent)
                                        .lineLimit(1)
                                }
                                .padding(10)
                                .frame(width: 158)
                                .liquidGlass(cornerRadius: 18)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    vm.playTrack(item.track, context: vm.recommendedTracks.map(\.track))
                                }
                            }
                        }
                    }
                }

                // "Dành cho bạn" Curated Playlists
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Dành cho bạn")
                            .font(.system(size: 16.5, weight: .bold))
                            .foregroundColor(.white)
                        Spacer()
                        Button(action: onCreatePlaylist) {
                            HStack(spacing: 4) {
                                Image(systemName: "plus").font(.system(size: 11, weight: .bold))
                                Text("Tạo mới").font(.system(size: 11.5, weight: .semibold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.08)).overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1)))
                        }
                        .buttonStyle(.plain)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(vm.playlists) { pl in
                                VStack(alignment: .leading, spacing: 8) {
                                    PlaylistCoverView(playlist: pl, tracks: vm.tracks, size: 136)
                                    Text(pl.name)
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                    Text("\(pl.trackIds.count) bài • \(pl.description)")
                                        .font(.system(size: 11.5))
                                        .foregroundColor(OledGlass.textSecondary)
                                        .lineLimit(1)
                                }
                                .padding(10)
                                .frame(width: 156)
                                .liquidGlass(cornerRadius: 18)
                                .contentShape(Rectangle())
                                .onTapGesture { onOpenPlaylist(pl) }
                            }
                        }
                    }
                }

                // Clean "Thư viện nhạc" Track List (Artwork + Title/Artist + Heart + More Menu)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Thư viện nhạc (\(vm.filteredLibraryTracks.count))")
                        .font(.system(size: 16.5, weight: .bold))
                        .foregroundColor(.white)

                    ForEach(vm.filteredLibraryTracks) { track in
                        CleanHomeTrackRow(vm: vm, track: track, context: vm.filteredLibraryTracks)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 168)
        }
    }
}

struct CleanHomeTrackRow: View {
    @ObservedObject var vm: AetherViewModel
    let track: Track
    let context: [Track]

    private var accent: Color { vm.appearance.accentColor }
    private var isActive: Bool { vm.currentTrack?.id == track.id }
    private var isLiked: Bool { vm.likedIds.contains(track.id) }

    var body: some View {
        HStack(spacing: 12) {
            ProceduralArtworkView(
                title: track.title,
                subtitle: track.artist,
                artworkUrl: track.artworkUrl,
                baseColorHex: track.coverColorHex,
                accentColorHex: track.accentColorHex,
                size: 52,
                cornerRadius: 12
            )

            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(isActive ? accent : .white)
                    .lineLimit(1)
                Text("\(track.artist) • \(track.genre)")
                    .font(.system(size: 12.5))
                    .foregroundColor(OledGlass.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button { vm.toggleLike(track) } label: {
                Image(systemName: isLiked ? "heart.fill" : "heart")
                    .font(.system(size: 17))
                    .foregroundColor(isLiked ? accent : .white.opacity(0.45))
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)

            Menu {
                Button { vm.enqueueNext(track) } label: { Label("Phát kế tiếp", systemImage: "text.insert") }
                Button { vm.enqueueEnd(track) } label: { Label("Thêm vào hàng đợi", systemImage: "text.append") }
                Button { vm.startTrackRadio(from: track) } label: { Label("Tạo Radio tương tự", systemImage: "dot.radiowaves.left.and.right") }
                Button { vm.toggleOfflineDownload(track) } label: {
                    Label(vm.offlineIds.contains(track.id) ? "Xóa tải ngoại tuyến" : "Tải nghe ngoại tuyến", systemImage: "arrow.down.circle")
                }
                if !vm.playlists.isEmpty {
                    Menu("Thêm vào Playlist") {
                        ForEach(vm.playlists) { pl in
                            Button(pl.name) { vm.addTrack(track, toPlaylist: pl.id) }
                        }
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white.opacity(0.65))
                    .rotationEffect(.degrees(90))
                    .frame(width: 30, height: 34)
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isActive ? accent.opacity(0.10) : Color.white.opacity(0.035))
        )
        .contentShape(Rectangle())
        .onTapGesture {
            vm.playTrack(track, context: context)
        }
    }
}

struct ProviderFilterPillsRow: View {
    let activeProvider: MusicProvider
    let totalCount: Int
    let onSelect: (MusicProvider) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(MusicProvider.allCases) { prov in
                    let selected = activeProvider == prov
                    let pColor = Color(argbHex: prov.accentHex)
                    Button { onSelect(prov) } label: {
                        HStack(spacing: 6) {
                            if prov != .all {
                                Circle().fill(pColor).frame(width: 7, height: 7)
                            }
                            Text(prov == .all ? "Tất cả (\(totalCount))" : prov.label)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(selected ? .white : .white.opacity(0.75))
                        }
                        .padding(.horizontal, 13)
                        .padding(.vertical, 7)
                        .background(
                            Capsule()
                                .fill(selected ? pColor.opacity(0.18) : Color.white.opacity(0.06))
                                .overlay(Capsule().strokeBorder(selected ? pColor : Color.white.opacity(0.12), lineWidth: 1))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - Tab 2: Tìm kiếm (Search + Persistent History + Taste Suggestions)

struct SearchTabView: View {
    @ObservedObject var vm: AetherViewModel
    private var accent: Color { vm.appearance.accentColor }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                Text("Tìm kiếm")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.top, 8)

                // Liquid Glass Search Bar
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(OledGlass.textSecondary)
                    TextField("Tìm bài hát, nghệ sĩ, tâm trạng...", text: Binding(
                        get: { vm.searchQuery },
                        set: { vm.onSearchQueryChanged($0) }
                    ))
                    .foregroundColor(.white)
                    .submitLabel(.search)
                    .onSubmit { vm.commitSearchQuery(vm.searchQuery) }

                    if vm.isSearchingOnline {
                        ProgressView().tint(accent).scaleEffect(0.8)
                    } else if !vm.searchQuery.isEmpty {
                        Button { vm.onSearchQueryChanged("") } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(OledGlass.textSecondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .liquidGlass(cornerRadius: 16, fillOpacity: 0.09, borderOpacity: 0.16)

                ProviderFilterPillsRow(activeProvider: vm.activeProvider, totalCount: vm.tracks.count) { prov in
                    vm.activeProvider = prov
                    if vm.searchQuery.trimmingCharacters(in: .whitespaces).count >= 2 {
                        vm.onSearchQueryChanged(vm.searchQuery)
                    }
                }

                if vm.searchQuery.trimmingCharacters(in: .whitespaces).count >= 2 {
                    HStack {
                        Text("Kết quả trực tuyến (\(vm.activeProvider.label))")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundColor(accent)
                        Spacer()
                        Text("\(vm.onlineSearchResults.count) kết quả")
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundColor(OledGlass.textSecondary)
                    }

                    if vm.onlineSearchResults.isEmpty && !vm.isSearchingOnline {
                        Text("Không tìm thấy bài hát cho \"\(vm.searchQuery)\". Thử đổi nguồn hoặc từ khóa khác.")
                            .font(.system(size: 13))
                            .foregroundColor(OledGlass.textSecondary)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .liquidGlass(cornerRadius: 14)
                    } else {
                        ForEach(vm.onlineSearchResults) { t in
                            CleanHomeTrackRow(vm: vm, track: t, context: vm.onlineSearchResults)
                                .simultaneousGesture(TapGesture().onEnded {
                                    vm.commitSearchQuery(vm.searchQuery)
                                })
                        }
                    }
                } else {
                    // Persistent Search History
                    if !vm.searchHistory.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Tìm kiếm gần đây")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(.white)
                                Spacer()
                                Button("Xóa tất cả", action: vm.clearSearchHistory)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(accent)
                            }

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(vm.searchHistory, id: \.self) { term in
                                        HStack(spacing: 6) {
                                            Image(systemName: "clock.arrow.circlepath")
                                                .font(.system(size: 11))
                                                .foregroundColor(OledGlass.textSecondary)
                                            Text(term)
                                                .font(.system(size: 12.5, weight: .medium))
                                                .foregroundColor(.white)
                                                .onTapGesture {
                                                    vm.onSearchQueryChanged(term)
                                                    vm.commitSearchQuery(term)
                                                }
                                            Button { vm.removeSearchHistory(term) } label: {
                                                Image(systemName: "xmark")
                                                    .font(.system(size: 9.5, weight: .bold))
                                                    .foregroundColor(.white.opacity(0.5))
                                            }
                                            .buttonStyle(.plain)
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(Capsule().fill(Color.white.opacity(0.08)).overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1)))
                                    }
                                }
                            }
                        }
                    }

                    // Taste-based discovery section
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles").foregroundColor(accent)
                            Text("Gợi ý theo phong cách của bạn")
                                .font(.system(size: 15.5, weight: .bold))
                                .foregroundColor(.white)
                        }
                        Text("Gu nhạc: \(vm.tasteProfile.summaryLabel) • ~\(vm.tasteProfile.preferredBpm) BPM")
                            .font(.system(size: 12))
                            .foregroundColor(OledGlass.textSecondary)

                        ForEach(vm.recommendedTracks.prefix(6)) { item in
                            CleanHomeTrackRow(vm: vm, track: item.track, context: vm.recommendedTracks.map(\.track))
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 168)
        }
    }
}

// MARK: - Tab 3: Thư viện (Library + Offline Mode + Local iPhone File Import)

struct LibraryTabView: View {
    @ObservedObject var vm: AetherViewModel
    let onCreatePlaylist: () -> Void
    let onImportFile: () -> Void
    let onOpenPlaylist: (Playlist) -> Void

    private var accent: Color { vm.appearance.accentColor }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Thư viện")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Button(action: onImportFile) {
                        HStack(spacing: 5) {
                            Image(systemName: "folder.badge.plus").font(.system(size: 13))
                            Text("Nhập nhạc").font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(Color.white.opacity(0.09)).overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1)))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 8)

                // Offline Mode Switch Card
                Toggle(isOn: Binding(
                    get: { vm.settings.offlineMode },
                    set: { v in vm.updateSettings { $0.offlineMode = v } }
                )) {
                    HStack(spacing: 12) {
                        Image(systemName: "icloud.slash.fill")
                            .foregroundColor(vm.settings.offlineMode ? accent : OledGlass.textSecondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Ngoại tuyến")
                                .font(.system(size: 14.5, weight: .semibold))
                                .foregroundColor(.white)
                            Text("Chỉ phát các bài đã tải xuống & tệp trên iPhone")
                                .font(.system(size: 11.5))
                                .foregroundColor(OledGlass.textSecondary)
                        }
                    }
                }
                .tint(accent)
                .padding(14)
                .liquidGlass(cornerRadius: 16)

                // Playlists
                HStack {
                    Text("Danh sách phát (\(vm.playlists.count))")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Button("+ Tạo mới", action: onCreatePlaylist)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(accent)
                }

                ForEach(vm.playlists) { pl in
                    HStack(spacing: 14) {
                        PlaylistCoverView(playlist: pl, tracks: vm.tracks, size: 58)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(pl.name)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                            Text("\(pl.trackIds.count) bài • \(pl.description)")
                                .font(.system(size: 12))
                                .foregroundColor(OledGlass.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white.opacity(0.4))
                    }
                    .padding(10)
                    .liquidGlass(cornerRadius: 16)
                    .contentShape(Rectangle())
                    .onTapGesture { onOpenPlaylist(pl) }
                }

                // Liked Tracks
                let liked = vm.tracks.filter { vm.likedIds.contains($0.id) }
                if !liked.isEmpty {
                    Text("Bài hát đã thích (\(liked.count))")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.top, 4)

                    ForEach(liked) { t in
                        CleanHomeTrackRow(vm: vm, track: t, context: liked)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 168)
        }
    }
}

// MARK: - Tab 4: Thống kê & EQ (Listening Stats, Top Tracks, Quick EQ / Sleep / Theme)

struct StatsTabView: View {
    @ObservedObject var vm: AetherViewModel
    let onOpenEq: () -> Void
    let onOpenSleepTimer: () -> Void
    let onOpenTheme: () -> Void

    private var accent: Color { vm.appearance.accentColor }

    var body: some View {
        let stats = vm.computeStats()
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                Text("Thống kê nghe nhạc")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.top, 8)

                // 4-Metric Liquid Glass Summary Card
                HStack {
                    statMetric(value: "\(stats.totalPlays)", label: "Lượt phát")
                    statMetric(value: "\(stats.totalMinutes)p", label: "Phút nghe")
                    statMetric(value: "\(stats.likedCount)", label: "Đã thích")
                    statMetric(value: "\(stats.offlineCount)", label: "Ngoại tuyến")
                }
                .padding(.vertical, 18)
                .liquidGlass(cornerRadius: 20)

                // Audio & Utilities
                Text("Âm thanh & Tiện ích")
                    .font(.system(size: 16.5, weight: .bold))
                    .foregroundColor(.white)

                HStack(spacing: 12) {
                    Button(action: onOpenEq) {
                        VStack(alignment: .leading, spacing: 10) {
                            Image(systemName: "chart.bar.fill")
                                .font(.system(size: 20))
                                .foregroundColor(.white)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Bộ chỉnh âm EQ")
                                    .font(.system(size: 14.5, weight: .bold))
                                    .foregroundColor(.white)
                                Text("\(vm.settings.eqPresetName) • DSP 64-bit")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(OledGlass.textSecondary)
                                    .lineLimit(1)
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .liquidGlass(cornerRadius: 18)
                    }
                    .buttonStyle(.plain)

                    Button(action: onOpenSleepTimer) {
                        VStack(alignment: .leading, spacing: 10) {
                            Image(systemName: "moon.fill")
                                .font(.system(size: 20))
                                .foregroundColor(.white)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Hẹn giờ ngủ")
                                    .font(.system(size: 14.5, weight: .bold))
                                    .foregroundColor(.white)
                                Text(vm.sleepTimerMinutes.map { "\($0) phút" } ?? "Đang tắt")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(vm.sleepTimerMinutes != nil ? accent : OledGlass.textSecondary)
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .liquidGlass(cornerRadius: 18)
                    }
                    .buttonStyle(.plain)
                }

                // Theme Studio Quick Card
                Button(action: onOpenTheme) {
                    HStack(spacing: 14) {
                        Image(systemName: "paintpalette.fill")
                            .font(.system(size: 20))
                            .foregroundColor(.white)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Giao diện & Trình phát")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                            Text("\(vm.appearance.themePreset.label) • \(vm.appearance.playerVisualStyle.label)")
                                .font(.system(size: 12))
                                .foregroundColor(OledGlass.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white.opacity(0.45))
                    }
                    .padding(16)
                    .liquidGlass(cornerRadius: 18)
                }
                .buttonStyle(.plain)

                // Top Tracks
                if !stats.topTracks.isEmpty {
                    Text("Top bài hát")
                        .font(.system(size: 16.5, weight: .bold))
                        .foregroundColor(.white)

                    ForEach(Array(stats.topTracks.enumerated()), id: \.offset) { idx, pair in
                        let (track, plays) = pair
                        HStack(spacing: 12) {
                            Text("#\(idx + 1)")
                                .font(.system(size: 14, weight: .bold, design: .monospaced))
                                .foregroundColor(idx == 0 ? accent : OledGlass.textSecondary)
                                .frame(width: 28)
                            ProceduralArtworkView(
                                title: track.title,
                                subtitle: track.artist,
                                artworkUrl: track.artworkUrl,
                                baseColorHex: track.coverColorHex,
                                accentColorHex: track.accentColorHex,
                                size: 46,
                                cornerRadius: 10
                            )
                            VStack(alignment: .leading, spacing: 2) {
                                Text(track.title)
                                    .font(.system(size: 14.5, weight: .semibold))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                Text(track.artist)
                                    .font(.system(size: 12))
                                    .foregroundColor(OledGlass.textSecondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Text("\(plays) lượt")
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundColor(OledGlass.textSecondary)
                        }
                        .padding(12)
                        .liquidGlass(cornerRadius: 16)
                        .contentShape(Rectangle())
                        .onTapGesture { vm.playTrack(track, context: vm.tracks) }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 168)
        }
    }

    private func statMetric(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(OledGlass.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Sleep Timer & Playlist Detail Sheets

struct SleepTimerSheetView: View {
    @ObservedObject var vm: AetherViewModel
    let onDismiss: () -> Void
    private let options = [5, 15, 30, 45, 60]

    var body: some View {
        ZStack {
            Color(argbHex: 0xFF0A0B0D).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Image(systemName: "moon.stars.fill").foregroundColor(vm.appearance.accentColor)
                    Text("Hẹn giờ tắt nhạc").font(.system(size: 19, weight: .bold)).foregroundColor(.white)
                    Spacer()
                    Button("Đóng", action: onDismiss).foregroundColor(vm.appearance.accentColor)
                }
                .padding(.bottom, 6)

                ForEach(options, id: \.self) { mins in
                    let active = vm.sleepTimerMinutes == mins
                    Button {
                        vm.setSleepTimer(minutes: mins)
                        onDismiss()
                    } label: {
                        HStack {
                            Text("Tắt nhạc sau \(mins) phút")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)
                            Spacer()
                            if active { Image(systemName: "checkmark.circle.fill").foregroundColor(vm.appearance.accentColor) }
                        }
                        .padding(15)
                        .liquidGlass(cornerRadius: 14, fillOpacity: active ? 0.14 : 0.06)
                    }
                    .buttonStyle(.plain)
                }

                if vm.sleepTimerMinutes != nil {
                    Button {
                        vm.setSleepTimer(minutes: nil)
                        onDismiss()
                    } label: {
                        Text("Tắt hẹn giờ")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.red)
                            .frame(maxWidth: .infinity)
                            .padding(14)
                            .liquidGlass(cornerRadius: 14)
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(20)
        }
        .preferredColorScheme(.dark)
    }
}

struct PlaylistDetailSheetView: View {
    @ObservedObject var vm: AetherViewModel
    let playlist: Playlist
    let onDismiss: () -> Void

    private var plTracks: [Track] {
        playlist.trackIds.compactMap { id in vm.tracks.first { $0.id == id } }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 16) {
                    HStack {
                        Spacer()
                        Button("Đóng", action: onDismiss)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(vm.appearance.accentColor)
                    }
                    PlaylistCoverView(playlist: playlist, tracks: vm.tracks, size: 170)
                    Text(playlist.name)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.white)
                    Text(playlist.description)
                        .font(.system(size: 13))
                        .foregroundColor(OledGlass.textSecondary)

                    Button {
                        if let first = plTracks.first {
                            vm.playTrack(first, context: plTracks)
                            onDismiss()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "play.fill")
                            Text("Phát toàn bộ (\(plTracks.count) bài)")
                        }
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 26)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(Color.white))
                    }
                    .buttonStyle(.plain)

                    VStack(spacing: 8) {
                        ForEach(plTracks) { t in
                            CleanHomeTrackRow(vm: vm, track: t, context: plTracks)
                        }
                    }
                    .padding(.top, 8)
                }
                .padding(20)
            }
        }
        .preferredColorScheme(.dark)
    }
}
