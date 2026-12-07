import AVFoundation
import Foundation
import MediaPlayer
import UIKit

/// Native iOS Audio Engine combining AVPlayer, 64-bit Double MTAudioProcessingTap DSP,
/// background AVAudioSession(.playback), Lock Screen MPNowPlayingInfoCenter, and AirPods remote controls.
@MainActor
final class AetherAudioPlayer {

    let dspEngine = AetherDspEngine()

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var failObserver: NSObjectProtocol?
    private var crossfadeTimer: Timer?
    private var isHlsActive: Bool = false

    private var userVolume: Float = 0.9
    private var playbackSpeed: Double = 1.0
    private var crossfadeSec: Int = 3
    private var eqBandsDb: [Int] = [0, 0, 0, 0, 0]
    private var eqEnabled: Bool = true
    private var normalizeVolume: Bool = true

    var onPositionUpdate: ((Int, Int) -> Void)?
    var onPlayingChanged: ((Bool) -> Void)?
    var onTrackFinished: (() -> Void)?
    var onPlaybackError: ((String) -> Void)?
    var onRemoteNext: (() -> Void)?
    var onRemotePrevious: (() -> Void)?

    private var currentTrack: Track?
    private var currentMediaUrl: String?
    private var currentArtworkImage: UIImage?

    init() {
        configureAudioSession()
        setupRemoteCommandCenter()
        dspEngine.updateParams(bandsDb: eqBandsDb, eqEnabled: eqEnabled, normalizeVolume: normalizeVolume)
        dspEngine.setOnCorruptedStreamDetected { [weak self] reason in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let badUrl = self.currentMediaUrl
                self.cancelCrossfade()
                self.player?.pause()
                if let badUrl, !badUrl.isEmpty {
                    await StreamResolver.shared.markBrokenStreamUrl(badUrl)
                }
                self.onPlaybackError?("CORRUPTED_STREAM:\(reason)")
            }
        }
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            // Keep running cleanly in simulator/non-active contexts
        }
    }

    private func setupRemoteCommandCenter() {
        let cc = MPRemoteCommandCenter.shared()
        cc.playCommand.isEnabled = true
        cc.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        cc.pauseCommand.isEnabled = true
        cc.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        cc.togglePlayPauseCommand.isEnabled = true
        cc.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.isPlaying { self.pause() } else { self.resume() }
            }
            return .success
        }
        cc.nextTrackCommand.isEnabled = true
        cc.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.onRemoteNext?() }
            return .success
        }
        cc.previousTrackCommand.isEnabled = true
        cc.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.onRemotePrevious?() }
            return .success
        }
        cc.changePlaybackPositionCommand.isEnabled = true
        cc.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(toMs: Int(posEvent.positionTime * 1000.0)) }
            return .success
        }
    }

    var isPlaying: Bool {
        guard let p = player else { return false }
        return p.timeControlStatus == .playing || p.rate > 0.01
    }

    func play(url: URL, headers: [String: String], isHls: Bool, track: Track, initialSeekMs: Int = 0) async {
        configureAudioSession()
        cleanupPlayerObservers()
        cancelCrossfade()

        currentTrack = track
        currentMediaUrl = url.absoluteString
        isHlsActive = isHls
        dspEngine.updateParams(bandsDb: eqBandsDb, eqEnabled: eqEnabled, normalizeVolume: normalizeVolume)

        let assetOptions: [String: Any] = headers.isEmpty ? [:] : ["AVURLAssetHTTPHeaderFieldsKey": headers]
        let asset = AVURLAsset(url: url, options: assetOptions)
        let item = AVPlayerItem(asset: asset)

        // Attach our 64-bit Double anti-clipping DSP tap on all progressive/local/offline tracks!
        if !isHls {
            if let audioTracks = try? await asset.loadTracks(withMediaType: .audio),
               let audioTrack = audioTracks.first,
               let mix = AetherAudioTapFactory.makeAudioMix(for: audioTrack, engine: dspEngine) {
                item.audioMix = mix
            }
        }

        let avPlayer = player ?? AVPlayer()
        avPlayer.automaticallyWaitsToMinimizeStalling = true
        avPlayer.replaceCurrentItem(with: item)
        self.player = avPlayer

        if initialSeekMs > 0 {
            let t = CMTime(value: Int64(initialSeekMs), timescale: 1000)
            await avPlayer.seek(to: t)
        }

        let targetVol = targetPlayerVolume()
        if crossfadeSec > 0 {
            startCrossfade(targetVolume: targetVol)
        } else {
            avPlayer.volume = targetVol
        }

        avPlayer.playImmediately(atRate: Float(playbackSpeed))
        onPlayingChanged?(true)

        attachPlayerObservers(player: avPlayer, item: item, track: track)
        updateNowPlayingInfo(track: track, positionSec: Double(initialSeekMs) / 1000.0, durationSec: Double(track.durationSec), isPlaying: true)
        loadNowPlayingArtwork(for: track)
    }

    private func targetPlayerVolume() -> Float {
        if isHlsActive {
            // HLS bypasses MTAudioProcessingTap on iOS, so apply safe headroom attenuation here
            return AudioHeadroomEngine.computeEffectivePlayerVolume(
                userVolume: userVolume,
                bandsDb: eqBandsDb,
                eqEnabled: eqEnabled,
                normalizeVolume: normalizeVolume
            )
        }
        // Progressive/local streams receive full Pre-EQ headroom inside 64-bit AetherDspEngine
        return min(max(userVolume, 0.0), 1.0)
    }

    private func startCrossfade(targetVolume: Float) {
        cancelCrossfade()
        let duration = min(max(Double(crossfadeSec) * 0.28, 0.3), 2.8)
        let stepInterval = 0.025
        let totalSteps = max(12, Int(duration / stepInterval))
        var step = 0
        player?.volume = max(0.01, targetVolume * 0.05)

        crossfadeTimer = Timer.scheduledTimer(withTimeInterval: stepInterval, repeats: true) { [weak self] timer in
            Task { @MainActor [weak self] in
                guard let self else { timer.invalidate(); return }
                step += 1
                let frac = min(1.0, Double(step) / Double(totalSteps))
                let curve = Float(sin(frac * (.pi / 2.0)))
                self.player?.volume = min(max(targetVolume * (0.05 + 0.95 * curve), 0.0), 1.0)
                if step >= totalSteps {
                    timer.invalidate()
                    self.crossfadeTimer = nil
                    self.player?.volume = self.targetPlayerVolume()
                }
            }
        }
    }

    private func cancelCrossfade() {
        crossfadeTimer?.invalidate()
        crossfadeTimer = nil
    }

    private func attachPlayerObservers(player: AVPlayer, item: AVPlayerItem, track: Track) {
        let interval = CMTime(value: 1, timescale: 10)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let posSec = time.seconds.isFinite ? max(0.0, time.seconds) : 0.0
                let itemDur = item.duration.seconds
                let durSec = (itemDur.isFinite && itemDur > 1.0) ? itemDur : Double(track.durationSec)
                self.onPositionUpdate?(Int(posSec * 1000.0), Int(durSec * 1000.0))
                self.updateNowPlayingInfo(track: track, positionSec: posSec, durationSec: durSec, isPlaying: self.isPlaying)
            }
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.onPlayingChanged?(false)
                self?.onTrackFinished?()
            }
        }

        failObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] note in
            let msg = (note.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error)?.localizedDescription ?? "Stream failed"
            Task { @MainActor [weak self] in
                self?.onPlaybackError?(msg)
            }
        }
    }

    private func cleanupPlayerObservers() {
        if let obs = timeObserver, let p = player {
            p.removeTimeObserver(obs)
        }
        timeObserver = nil
        if let e = endObserver { NotificationCenter.default.removeObserver(e) }
        endObserver = nil
        if let f = failObserver { NotificationCenter.default.removeObserver(f) }
        failObserver = nil
    }

    func pause() {
        player?.pause()
        onPlayingChanged?(false)
        if let t = currentTrack {
            let pos = player?.currentTime().seconds ?? 0
            updateNowPlayingInfo(track: t, positionSec: pos.isFinite ? pos : 0, durationSec: Double(t.durationSec), isPlaying: false)
        }
    }

    func resume() {
        configureAudioSession()
        player?.playImmediately(atRate: Float(playbackSpeed))
        onPlayingChanged?(true)
        if let t = currentTrack {
            let pos = player?.currentTime().seconds ?? 0
            updateNowPlayingInfo(track: t, positionSec: pos.isFinite ? pos : 0, durationSec: Double(t.durationSec), isPlaying: true)
        }
    }

    func seek(toMs ms: Int) {
        let clamped = max(0, ms)
        let t = CMTime(value: Int64(clamped), timescale: 1000)
        player?.seek(to: t, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func updateEqualizer(bandsDb: [Int], enabled: Bool) {
        eqBandsDb = AudioHeadroomEngine.sanitizeBandsDb(bandsDb)
        eqEnabled = enabled
        dspEngine.updateParams(bandsDb: eqBandsDb, eqEnabled: eqEnabled, normalizeVolume: normalizeVolume)
        if crossfadeTimer == nil {
            player?.volume = targetPlayerVolume()
        }
    }

    func updateAudioProcessing(normalize: Bool, crossfadeSeconds: Int) {
        normalizeVolume = normalize
        crossfadeSec = min(max(crossfadeSeconds, 0), 12)
        dspEngine.updateParams(bandsDb: eqBandsDb, eqEnabled: eqEnabled, normalizeVolume: normalizeVolume)
        if crossfadeTimer == nil {
            player?.volume = targetPlayerVolume()
        }
    }

    func setPlaybackSpeed(_ speed: Double) {
        playbackSpeed = min(max(speed, 0.5), 2.0)
        if isPlaying {
            player?.rate = Float(playbackSpeed)
        }
    }

    func setVolume(_ vol: Float) {
        userVolume = min(max(vol, 0.0), 1.0)
        cancelCrossfade()
        player?.volume = targetPlayerVolume()
    }

    // MARK: - Lock Screen & Control Center Now Playing

    private func updateNowPlayingInfo(track: Track, positionSec: Double, durationSec: Double, isPlaying: Bool) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album,
            MPMediaItemPropertyPlaybackDuration: durationSec,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: positionSec,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? playbackSpeed : 0.0
        ]
        if let img = currentArtworkImage {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: img.size) { _ in img }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func loadNowPlayingArtwork(for track: Track) {
        currentArtworkImage = nil
        guard let artStr = track.artworkUrl, let url = URL(string: artStr) else { return }
        let trackId = track.id
        Task {
            guard let (data, _) = try? await URLSession.shared.data(from: url),
                  let image = UIImage(data: data) else { return }
            if self.currentTrack?.id == trackId {
                self.currentArtworkImage = image
                let pos = self.player?.currentTime().seconds ?? 0
                self.updateNowPlayingInfo(
                    track: track,
                    positionSec: pos.isFinite ? pos : 0,
                    durationSec: Double(track.durationSec),
                    isPlaying: self.isPlaying
                )
            }
        }
    }
}
