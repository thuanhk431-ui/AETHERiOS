import SwiftUI

struct NowPlayingView: View {
    @ObservedObject var vm: AetherViewModel
    let onDismiss: () -> Void
    let onOpenTheme: () -> Void
    let onOpenEq: () -> Void
    let onOpenSleepTimer: () -> Void

    @State private var selectedTab: Int = 0 // 0: Đang phát, 1: Lời bài hát, 2: Hàng đợi

    private var track: Track {
        vm.currentTrack ?? SeedCatalog.tracks[0]
    }

    private var accent: Color {
        vm.appearance.accentColor
    }

    private var progressFraction: Double {
        Double(vm.positionMs) / Double(max(1, vm.durationMs))
    }

    var body: some View {
        ZStack {
            NowPlayingThemeBackdrop(
                track: track,
                visualStyle: vm.appearance.playerVisualStyle,
                accent: accent,
                isPlaying: vm.isPlaying
            )

            VStack(spacing: 0) {
                // Top Bar: Dismiss | Unified Segmented Pill | Palette
                HStack(spacing: 8) {
                    Button(action: onDismiss) {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 38, height: 38)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    LiquidGlassSegmentedTabs(
                        titles: ["Đang phát", "Lời bài hát", "Hàng đợi"],
                        selectedIndex: $selectedTab
                    )

                    Spacer()

                    Button(action: onOpenTheme) {
                        Image(systemName: "paintpalette.fill")
                            .font(.system(size: 17))
                            .foregroundColor(.white.opacity(0.90))
                            .frame(width: 38, height: 38)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)

                // Stream Source Pill + 1-Tap Visual Style Quick Switcher
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        if vm.isResolvingStream {
                            ProgressView().tint(accent).scaleEffect(0.65)
                        }
                        Text(vm.activeStreamSource)
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.75))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.white.opacity(0.07)).overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1)))

                    Spacer(minLength: 4)

                    Button(action: vm.cyclePlayerVisualStyle) {
                        HStack(spacing: 5) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 10.5))
                                .foregroundColor(accent)
                            Text(vm.appearance.playerVisualStyle.label)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.white.opacity(0.09)).overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1)))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)

                // Main Tab Body
                if selectedTab == 0 {
                    playerBody
                } else if selectedTab == 1 {
                    SyncedLyricsView(
                        track: track,
                        positionMs: vm.positionMs,
                        durationMs: vm.durationMs,
                        isPlaying: vm.isPlaying,
                        isLoadingLyrics: vm.isLoadingLyrics,
                        accent: accent,
                        effectStyle: vm.appearance.lyricEffectStyle,
                        onSeekMs: vm.seek(toMs:),
                        onTogglePlayPause: vm.togglePlayPause,
                        onCycleEffect: vm.cycleLyricEffectStyle
                    )
                    .onAppear { vm.ensureLyricsLoaded(for: track) }
                } else {
                    queueBody
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var playerBody: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 10)

            NowPlayingThemeStage(
                track: track,
                visualStyle: vm.appearance.playerVisualStyle,
                accent: accent,
                isPlaying: vm.isPlaying,
                progressFraction: progressFraction
            )

            Spacer(minLength: 14)

            // Title, Artist & Like
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(track.title)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text("\(track.artist) • \(track.provider.label)")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(OledGlass.textSecondary)
                        .lineLimit(1)
                }
                Spacer()
                Button {
                    vm.toggleLike(track)
                } label: {
                    let liked = vm.likedIds.contains(track.id)
                    Image(systemName: liked ? "heart.fill" : "heart")
                        .font(.system(size: 21))
                        .foregroundColor(liked ? accent : .white.opacity(0.8))
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 14)

            // Custom Sleek Seekbar
            SleekMusicSeekbar(
                positionMs: vm.positionMs,
                durationMs: vm.durationMs,
                accent: accent,
                onSeek: vm.seek(toMs:)
            )
            .padding(.horizontal, 24)
            .padding(.bottom, 22)

            // Balanced Transport Cluster
            HStack(spacing: 0) {
                Button(action: vm.toggleShuffle) {
                    Image(systemName: "shuffle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(vm.shuffleMode == .off ? .white.opacity(0.55) : accent)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)

                Spacer()

                Button(action: vm.playPrevious) {
                    Image(systemName: "backward.end.fill")
                        .font(.system(size: 26))
                        .foregroundColor(.white)
                        .frame(width: 52, height: 52)
                }
                .buttonStyle(.plain)

                Spacer()

                Button(action: vm.togglePlayPause) {
                    Image(systemName: vm.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.black)
                        .frame(width: 68, height: 68)
                        .background(Circle().fill(Color.white))
                        .shadow(color: .white.opacity(0.24), radius: 14)
                }
                .buttonStyle(.plain)

                Spacer()

                Button { vm.playNext() } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 26))
                        .foregroundColor(.white)
                        .frame(width: 52, height: 52)
                }
                .buttonStyle(.plain)

                Spacer()

                Button(action: vm.toggleRepeat) {
                    Image(systemName: vm.repeatMode == .one ? "repeat.1" : "repeat")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(vm.repeatMode == .off ? .white.opacity(0.55) : accent)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 26)

            // Clean Bottom Utility Row
            HStack {
                // Playback speed pill
                Button {
                    let speeds = [0.75, 1.0, 1.25, 1.5, 2.0]
                    let idx = speeds.firstIndex(where: { abs($0 - vm.settings.playbackSpeed) < 0.05 }) ?? 1
                    let next = speeds[(idx + 1) % speeds.count]
                    vm.updateSettings { $0.playbackSpeed = next }
                    vm.showToast(String(format: "Tốc độ phát: %.2gx", next))
                } label: {
                    Text(String(format: "%.2gx", vm.settings.playbackSpeed))
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.85))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(Color.white.opacity(0.08)).overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1)))
                }
                .buttonStyle(.plain)

                Spacer()

                Button { vm.toggleOfflineDownload(track) } label: {
                    let saved = vm.offlineIds.contains(track.id)
                    Image(systemName: saved ? "arrow.down.circle.fill" : "arrow.down.to.line")
                        .font(.system(size: 18))
                        .foregroundColor(saved ? accent : .white.opacity(0.75))
                        .frame(width: 38, height: 38)
                }
                .buttonStyle(.plain)

                Spacer()

                Button { vm.startTrackRadio(from: track) } label: {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.system(size: 18))
                        .foregroundColor(.white.opacity(0.75))
                        .frame(width: 38, height: 38)
                }
                .buttonStyle(.plain)

                Spacer()

                Button(action: onOpenSleepTimer) {
                    Image(systemName: vm.sleepTimerMinutes != nil ? "moon.fill" : "moon")
                        .font(.system(size: 18))
                        .foregroundColor(vm.sleepTimerMinutes != nil ? accent : .white.opacity(0.75))
                        .frame(width: 38, height: 38)
                }
                .buttonStyle(.plain)

                Spacer()

                Button(action: onOpenEq) {
                    Text(vm.settings.audioQuality.shortBadge)
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(Color.white.opacity(0.08)).overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1)))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 18)
        }
    }

    private var queueBody: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Đang phát")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(accent)
                    .padding(.top, 14)

                TrackRowCompact(track: track, accent: accent, isActive: true, isLiked: vm.likedIds.contains(track.id), onPlay: {}, onLike: { vm.toggleLike(track) })

                HStack {
                    Text("Tiếp theo (\(vm.queue.count))")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    if !vm.queue.isEmpty {
                        Button("Xóa hàng đợi") { vm.queue.removeAll() }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(accent)
                    }
                }
                .padding(.top, 8)

                if vm.queue.isEmpty {
                    Text("Hàng đợi trống. Chạm nút Radio hoặc chọn \"Phát kế tiếp\" trên bất kỳ bài hát nào.")
                        .font(.system(size: 13))
                        .foregroundColor(OledGlass.textSecondary)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .liquidGlass(cornerRadius: 16)
                } else {
                    ForEach(Array(vm.queue.enumerated()), id: \.offset) { idx, qTrack in
                        HStack(spacing: 12) {
                            TrackRowCompact(
                                track: qTrack,
                                accent: accent,
                                isActive: false,
                                isLiked: vm.likedIds.contains(qTrack.id),
                                onPlay: {
                                    vm.queue.remove(at: idx)
                                    vm.playTrack(qTrack, context: vm.playContext)
                                },
                                onLike: { vm.toggleLike(qTrack) }
                            )
                            Button {
                                vm.queue.remove(at: idx)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.white.opacity(0.5))
                                    .frame(width: 28, height: 28)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 32)
        }
    }
}

struct TrackRowCompact: View {
    let track: Track
    let accent: Color
    let isActive: Bool
    let isLiked: Bool
    let onPlay: () -> Void
    let onLike: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ProceduralArtworkView(
                title: track.title,
                subtitle: track.artist,
                artworkUrl: track.artworkUrl,
                baseColorHex: track.coverColorHex,
                accentColorHex: track.accentColorHex,
                size: 48,
                cornerRadius: 11
            )
            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(isActive ? accent : .white)
                    .lineLimit(1)
                Text("\(track.artist) • \(track.genre)")
                    .font(.system(size: 12))
                    .foregroundColor(OledGlass.textSecondary)
                    .lineLimit(1)
            }
            Spacer()
            Button(action: onLike) {
                Image(systemName: isLiked ? "heart.fill" : "heart")
                    .font(.system(size: 16))
                    .foregroundColor(isLiked ? accent : .white.opacity(0.45))
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isActive ? accent.opacity(0.12) : Color.white.opacity(0.04))
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onPlay)
    }
}
