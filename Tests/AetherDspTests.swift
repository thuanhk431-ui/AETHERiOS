import XCTest
@testable import AETHER

final class AetherDspTests: XCTestCase {

    func testAllMaxEqNeverClipsOnFullScaleSignal() {
        let engine = AetherDspEngine()
        engine.updateParams(bandsDb: [6, 6, 6, 6, 6], eqEnabled: true, normalizeVolume: true)
        engine.configure(sampleRate: 48000.0)

        let frames = 24000
        var buf = [Float](repeating: 0, count: frames * 2)
        for f in 0..<frames {
            let t = Double(f) / 48000.0
            let wave = min(max(
                0.42 * sin(2.0 * .pi * 60.0 * t) +
                0.28 * sin(2.0 * .pi * 230.0 * t) +
                0.24 * sin(2.0 * .pi * 910.0 * t) +
                0.20 * sin(2.0 * .pi * 3600.0 * t) +
                0.18 * sin(2.0 * .pi * 12000.0 * t),
                -1.0
            ), 1.0)
            buf[f * 2] = Float(wave)
            buf[f * 2 + 1] = Float(wave)
        }

        buf.withUnsafeMutableBufferPointer { ptr in
            engine.processInterleavedFloat(ptr.baseAddress!, frameCount: frames, channelCount: 2)
        }

        var maxAbs: Float = 0
        var sqSum = 0.0
        for i in 4000..<buf.count {
            let v = buf[i]
            XCTAssertTrue(v.isFinite, "DSP sample must never be NaN/Inf")
            maxAbs = max(maxAbs, abs(v))
            sqSum += Double(v) * Double(v)
        }
        let rms = sqrt(sqSum / Double(buf.count - 4000))
        XCTAssertLessThanOrEqual(maxAbs, 0.97, "Output peak must stay strictly below clipping ceiling")
        XCTAssertGreaterThan(rms, 0.08, "Output must retain real musical energy")
    }

    func testBassBoostLifts60HzAbove910Hz() {
        let engine = AetherDspEngine()
        engine.updateParams(bandsDb: [4, 2, 0, 0, 0], eqEnabled: true, normalizeVolume: false)

        func runSine(freq: Double) -> Double {
            engine.configure(sampleRate: 48000.0)
            let frames = 16000
            var buf = [Float](repeating: 0, count: frames * 2)
            for f in 0..<frames {
                let s = Float(sin(2.0 * .pi * freq * Double(f) / 48000.0) * 0.35)
                buf[f * 2] = s
                buf[f * 2 + 1] = s
            }
            buf.withUnsafeMutableBufferPointer { ptr in
                engine.processInterleavedFloat(ptr.baseAddress!, frameCount: frames, channelCount: 2)
            }
            var sq = 0.0
            for i in 4000..<buf.count { sq += Double(buf[i]) * Double(buf[i]) }
            return sqrt(sq / Double(buf.count - 4000))
        }

        let bassRms = runSine(freq: 60.0)
        let midRms = runSine(freq: 910.0)
        XCTAssertGreaterThan(bassRms, midRms * 1.25, "Bass Boost should lift 60 Hz cleanly above 910 Hz")
    }

    func testAutoLevelerTamesHotTrack() {
        let frames = 48000
        func runHot(normalize: Bool) -> Double {
            let engine = AetherDspEngine()
            engine.updateParams(bandsDb: [0, 0, 0, 0, 0], eqEnabled: true, normalizeVolume: normalize)
            engine.configure(sampleRate: 48000.0)
            var buf = [Float](repeating: 0, count: frames * 2)
            for f in 0..<frames {
                let s = Float(sin(2.0 * .pi * 440.0 * Double(f) / 48000.0) * 0.95)
                buf[f * 2] = s
                buf[f * 2 + 1] = s
            }
            buf.withUnsafeMutableBufferPointer { ptr in
                engine.processInterleavedFloat(ptr.baseAddress!, frameCount: frames, channelCount: 2)
            }
            var sq = 0.0
            for i in frames..<buf.count { sq += Double(buf[i]) * Double(buf[i]) }
            return sqrt(sq / Double(buf.count - frames))
        }

        let offRms = runHot(normalize: false)
        let onRms = runHot(normalize: true)
        XCTAssertLessThan(onRms, offRms * 0.72, "Normalized loud track must be calmer than unnormalized")
    }

    func testLrcParserAndTasteEngine() {
        let parsed = LrcParser.parse(SeedCatalog.tracks[0].lyricsLrc)
        XCTAssertGreaterThan(parsed.count, 10)
        XCTAssertEqual(LrcParser.activeLineIndex(lines: parsed, positionMs: 1000), -1)
        XCTAssertEqual(LrcParser.activeLineIndex(lines: parsed, positionMs: 4000), 0)

        let profile = TasteRecommendationEngine.analyzeTaste(
            catalog: SeedCatalog.tracks,
            history: [PlayRecord(trackId: 6, timestampMs: 1000, durationSec: 243)],
            likedIds: [1, 6],
            searchHistory: ["lofi chill"]
        )
        XCTAssertFalse(profile.topGenres.isEmpty)
        let recs = TasteRecommendationEngine.recommendFromCatalog(
            profile: profile,
            catalog: SeedCatalog.tracks,
            history: [],
            likedIds: [1, 6],
            searchHistory: ["lofi chill"]
        )
        XCTAssertFalse(recs.isEmpty)
    }

    func testStage0DcBlockerAndCjkStreamMatching() {
        let engine = AetherDspEngine()
        engine.updateParams(bandsDb: [0, 0, 0, 0, 0], eqEnabled: true, normalizeVolume: false)
        engine.configure(sampleRate: 48000.0)

        let frames = 48000
        var buf = [Float](repeating: 0, count: frames * 2)
        for f in 0..<frames {
            let music = 0.25 * sin(2.0 * .pi * 220.0 * Double(f) / 48000.0)
            let s = Float(0.30 + music)
            buf[f * 2] = s
            buf[f * 2 + 1] = s
        }
        buf.withUnsafeMutableBufferPointer { ptr in
            engine.processInterleavedFloat(ptr.baseAddress!, frameCount: frames, channelCount: 2)
        }
        var sum = 0.0
        var sq = 0.0
        let start = frames
        for i in start..<buf.count {
            let v = Double(buf[i])
            sum += v
            sq += v * v
        }
        let n = Double(buf.count - start)
        XCTAssertLessThan(abs(sum / n), 0.005, "DC blocker must strip +0.30 DC offset")
        XCTAssertGreaterThan(sqrt(sq / n), 0.12, "220 Hz music energy must remain intact")

        // CJK matching must reject placeholder/wrong artists and match real artist 陈雪凝
        XCTAssertTrue(StreamResolver.tokenize("绿色 (变速版)").contains("绿色"))
        XCTAssertLessThan(StreamResolver.artistOverlapScore(expectedArtist: "陈雪凝", candidateArtist: "Đang Cập Nhật", candidateTitle: "绿色"), 0)
        XCTAssertLessThan(StreamResolver.artistOverlapScore(expectedArtist: "陈雪凝", candidateArtist: "杨洪基", candidateTitle: "绿色"), 0)
        XCTAssertGreaterThanOrEqual(
            StreamResolver.artistOverlapScore(expectedArtist: "陈雪凝", candidateArtist: "chỉ là up nhạc", candidateTitle: "Màu xanh - 绿色. Trần Tuyết Ngưng - 陈雪凝"),
            50
        )
    }

    func testCorruptedDcRailTriggersAutoGuardAndMutesBuzz() {
        let engine = AetherDspEngine()
        engine.updateParams(bandsDb: [0, 0, 0, 0, 0], eqEnabled: true, normalizeVolume: true)
        engine.configure(sampleRate: 48000.0)

        let lock = NSLock()
        var detected: String?
        engine.setOnCorruptedStreamDetected { reason in
            lock.lock()
            detected = reason
            lock.unlock()
        }

        let frames = 48000
        var buf = [Float](repeating: 0, count: frames * 2)
        for f in 0..<frames {
            let v: Float = (f % 60 == 0) ? 0.72 : 0.995
            buf[f * 2] = v
            buf[f * 2 + 1] = v
        }
        buf.withUnsafeMutableBufferPointer { ptr in
            engine.processInterleavedFloat(ptr.baseAddress!, frameCount: frames, channelCount: 2)
        }

        lock.lock()
        let got = detected
        lock.unlock()
        XCTAssertNotNil(got, "Corrupted DC-railed stream must trigger auto-failover callback")

        var tailMax: Float = 0
        for i in (28000 * 2)..<buf.count {
            tailMax = max(tailMax, abs(buf[i]))
        }
        XCTAssertEqual(tailMax, 0.0, accuracy: 1e-6, "Corrupted stream must be muted to 0 after detection")
    }
}
