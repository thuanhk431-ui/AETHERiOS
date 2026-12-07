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
}
