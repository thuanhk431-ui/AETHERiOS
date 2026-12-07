import AVFoundation
import Foundation
import MediaToolbox

/// Audiophile 64-bit Double Internal Software DSP Engine for iOS (1:1 port of AETHER v7.6.1):
///   PCM Input -> [1. True Pre-EQ Headroom Preamp (64-bit Double)]
///             -> [2. 5-Band Mastering RBJ Biquad EQ (105Hz LS, 230/910/3600Hz Peak, 8.5kHz HS)]
///             -> [3. Gentle Attenuation-Only RMS Auto-Leveler (tames overly loud tracks)]
///             -> [4. Stereo-Linked Transparent Peak Limiter + C-inf Tanh Soft Ceiling (<= 0.965)]
///
/// Attached directly to AVPlayerItem via MTAudioProcessingTap (zero heap allocations in render callback).
final class AetherDspEngine: @unchecked Sendable {

    struct Params: Equatable {
        var bandsDb: [Int] = [0, 0, 0, 0, 0]
        var eqEnabled: Bool = true
        var normalizeVolume: Bool = true
    }

    private static let numBands = 5
    private static let maxChannels = 8
    private static let controlBlockFrames = 64
    private static let bandFreqsHz: [Double] = [105.0, 230.0, 910.0, 3600.0, 8500.0]
    private static let bandQ: [Double] = [0.75, 1.0, 1.0, 1.1, 0.75]

    private static let levelerTargetRms: Double = 0.168
    private static let levelerMinGain: Double = 0.562
    private static let softKneeStart: Double = 0.88
    private static let softKneeHeadroom: Double = 0.08
    private static let hardCeiling: Double = 0.965
    private static let dcBlockHz: Double = 10.0
    private static let corruptDcMeanThreshold: Double = 0.45
    private static let corruptRailFractionThreshold: Double = 0.55

    private let lock = NSLock()
    private var _targetParams = Params()
    private var _onCorruptedStreamDetected: (@Sendable (String) -> Void)?

    // Audio-thread state
    private var sampleRate: Double = 48000.0
    private var dcBlockR: Double = 0.99869
    private var paramAlpha: Double = 0.06
    private var preampAlpha: Double = 0.0014
    private var rmsAlpha: Double = 0.00006
    private var levelAttackAlpha: Double = 0.00026
    private var levelReleaseAlpha: Double = 0.000028
    private var limAttackAlpha: Double = 0.08
    private var limReleaseAlpha: Double = 0.00024

    private var dcPrevX = [Double](repeating: 0.0, count: maxChannels)
    private var dcPrevY = [Double](repeating: 0.0, count: maxChannels)

    private var guardWindowFrames: Int = 24000
    private var guardFrameCount: Int = 0
    private var guardRawSum: Double = 0.0
    private var guardRailCount: Int = 0
    private var streamMutedForCorruption: Bool = false
    private var corruptionReported: Bool = false

    private var smoothedBandsDb = [Double](repeating: 0.0, count: numBands)
    private var smoothedPreampLinear: Double = 0.78
    private var framesSinceControlUpdate: Int = controlBlockFrames

    private var b0 = [Double](repeating: 1.0, count: numBands)
    private var b1 = [Double](repeating: 0.0, count: numBands)
    private var b2 = [Double](repeating: 0.0, count: numBands)
    private var a1 = [Double](repeating: 0.0, count: numBands)
    private var a2 = [Double](repeating: 0.0, count: numBands)
    private var bandActive = [Bool](repeating: false, count: numBands)
    private var z1 = [Double](repeating: 0.0, count: numBands * maxChannels)
    private var z2 = [Double](repeating: 0.0, count: numBands * maxChannels)

    private var rmsEnergySq: Double = 0.0
    private var levelerGain: Double = 1.0
    private var limiterGain: Double = 1.0
    private var frameBuf = [Double](repeating: 0.0, count: maxChannels)

    func updateParams(bandsDb: [Int], eqEnabled: Bool, normalizeVolume: Bool) {
        let clean = AudioHeadroomEngine.sanitizeBandsDb(bandsDb)
        lock.lock()
        _targetParams = Params(bandsDb: clean, eqEnabled: eqEnabled, normalizeVolume: normalizeVolume)
        lock.unlock()
    }

    func snapshotParams() -> Params {
        lock.lock()
        let p = _targetParams
        lock.unlock()
        return p
    }

    func setOnCorruptedStreamDetected(_ callback: (@Sendable (String) -> Void)?) {
        lock.lock()
        _onCorruptedStreamDetected = callback
        lock.unlock()
    }

    func configure(sampleRate: Double) {
        let sr = max(8000.0, min(sampleRate, 192000.0))
        self.sampleRate = sr
        dcBlockR = min(max(exp(-2.0 * Double.pi * Self.dcBlockHz / sr), 0.95), 0.9998)
        guardWindowFrames = max(4000, min(Int((sr * 0.50).rounded()), 96000))
        paramAlpha = 1.0 - exp(-Double(Self.controlBlockFrames) / (0.022 * sr))
        preampAlpha = 1.0 - exp(-1.0 / (0.015 * sr))
        rmsAlpha = 1.0 - exp(-1.0 / (0.350 * sr))
        levelAttackAlpha = 1.0 - exp(-1.0 / (0.080 * sr))
        levelReleaseAlpha = 1.0 - exp(-1.0 / (0.750 * sr))
        limAttackAlpha = 1.0 - exp(-1.0 / (0.00025 * sr))
        limReleaseAlpha = 1.0 - exp(-1.0 / (0.085 * sr))
        resetState()
    }

    func resetState() {
        for i in 0..<dcPrevX.count {
            dcPrevX[i] = 0.0
            dcPrevY[i] = 0.0
        }
        guardFrameCount = 0
        guardRawSum = 0.0
        guardRailCount = 0
        streamMutedForCorruption = false
        corruptionReported = false
        for i in 0..<z1.count {
            z1[i] = 0.0
            z2[i] = 0.0
        }
        rmsEnergySq = 0.0
        levelerGain = 1.0
        limiterGain = 1.0
        framesSinceControlUpdate = Self.controlBlockFrames

        let cfg = snapshotParams()
        for b in 0..<Self.numBands {
            let targetDb = cfg.eqEnabled ? Double(cfg.bandsDb[b]) : 0.0
            smoothedBandsDb[b] = targetDb
            updateBiquadCoefficients(bandIdx: b, userGainDb: targetDb)
        }
        let preampDb = AudioHeadroomEngine.computePreampDb(
            bandsDb: cfg.bandsDb,
            eqEnabled: cfg.eqEnabled,
            normalizeVolume: cfg.normalizeVolume
        )
        smoothedPreampLinear = AudioHeadroomEngine.dbToLinearGain(preampDb)
    }

    private func updateBiquadCoefficients(bandIdx: Int, userGainDb: Double) {
        let effectiveDb = userGainDb > 0.0 ? userGainDb * 0.85 : userGainDb
        if abs(effectiveDb) < 0.02 {
            bandActive[bandIdx] = false
            b0[bandIdx] = 1.0
            b1[bandIdx] = 0.0
            b2[bandIdx] = 0.0
            a1[bandIdx] = 0.0
            a2[bandIdx] = 0.0
            return
        }

        let fc = max(20.0, min(Self.bandFreqsHz[bandIdx], sampleRate * 0.40))
        let aGain = pow(10.0, effectiveDb / 40.0)
        let w0 = 2.0 * Double.pi * fc / sampleRate
        let cosW0 = cos(w0)
        let sinW0 = sin(w0)

        let rb0: Double
        let rb1: Double
        let rb2: Double
        let ra0: Double
        let ra1: Double
        let ra2: Double

        if bandIdx == 0 {
            let slope = Self.bandQ[0]
            let rad = max((aGain + 1.0 / aGain) * (1.0 / slope - 1.0) + 2.0, 1e-6)
            let alpha = (sinW0 / 2.0) * sqrt(rad)
            let twoSqrtAAlpha = 2.0 * sqrt(aGain) * alpha
            rb0 = aGain * ((aGain + 1.0) - (aGain - 1.0) * cosW0 + twoSqrtAAlpha)
            rb1 = 2.0 * aGain * ((aGain - 1.0) - (aGain + 1.0) * cosW0)
            rb2 = aGain * ((aGain + 1.0) - (aGain - 1.0) * cosW0 - twoSqrtAAlpha)
            ra0 = (aGain + 1.0) + (aGain - 1.0) * cosW0 + twoSqrtAAlpha
            ra1 = -2.0 * ((aGain - 1.0) + (aGain + 1.0) * cosW0)
            ra2 = (aGain + 1.0) + (aGain - 1.0) * cosW0 - twoSqrtAAlpha
        } else if bandIdx == Self.numBands - 1 {
            let slope = Self.bandQ[Self.numBands - 1]
            let rad = max((aGain + 1.0 / aGain) * (1.0 / slope - 1.0) + 2.0, 1e-6)
            let alpha = (sinW0 / 2.0) * sqrt(rad)
            let twoSqrtAAlpha = 2.0 * sqrt(aGain) * alpha
            rb0 = aGain * ((aGain + 1.0) + (aGain - 1.0) * cosW0 + twoSqrtAAlpha)
            rb1 = -2.0 * aGain * ((aGain - 1.0) + (aGain + 1.0) * cosW0)
            rb2 = aGain * ((aGain + 1.0) + (aGain - 1.0) * cosW0 - twoSqrtAAlpha)
            ra0 = (aGain + 1.0) - (aGain - 1.0) * cosW0 + twoSqrtAAlpha
            ra1 = 2.0 * ((aGain - 1.0) - (aGain + 1.0) * cosW0)
            ra2 = (aGain + 1.0) - (aGain - 1.0) * cosW0 - twoSqrtAAlpha
        } else {
            let alpha = sinW0 / (2.0 * Self.bandQ[bandIdx])
            rb0 = 1.0 + alpha * aGain
            rb1 = -2.0 * cosW0
            rb2 = 1.0 - alpha * aGain
            ra0 = 1.0 + alpha / aGain
            ra1 = -2.0 * cosW0
            ra2 = 1.0 - alpha / aGain
        }

        let invA0 = 1.0 / ra0
        b0[bandIdx] = rb0 * invA0
        b1[bandIdx] = rb1 * invA0
        b2[bandIdx] = rb2 * invA0
        a1[bandIdx] = ra1 * invA0
        a2[bandIdx] = ra2 * invA0
        bandActive[bandIdx] = true
    }

    @inline(__always)
    private func softLimitSample(_ x: Double) -> Double {
        if !x.isFinite { return 0.0 }
        let ax = abs(x)
        if ax <= Self.softKneeStart { return x }
        let over = (ax - Self.softKneeStart) / Self.softKneeHeadroom
        let shaped = Self.softKneeStart + Self.softKneeHeadroom * tanh(over)
        let signed = x >= 0.0 ? shaped : -shaped
        return min(max(signed, -Self.hardCeiling), Self.hardCeiling)
    }

    /// Processes planar (non-interleaved) Float32 stereo/multi-channel buffers in place (Core Audio native format).
    func processNonInterleavedFloat(channels ptrs: [UnsafeMutablePointer<Float>], frameCount: Int) {
        let chCount = min(ptrs.count, Self.maxChannels)
        guard chCount > 0, frameCount > 0 else { return }

        let cfg = snapshotParams()
        let targetPreampDb = AudioHeadroomEngine.computePreampDb(
            bandsDb: cfg.bandsDb,
            eqEnabled: cfg.eqEnabled,
            normalizeVolume: cfg.normalizeVolume
        )
        let targetPreampLinear = AudioHeadroomEngine.dbToLinearGain(targetPreampDb)
        let normalize = cfg.normalizeVolume
        let limiterThreshold = normalize ? 0.82 : 0.88

        for f in 0..<frameCount {
            stepControlBlock(cfg: cfg)
            smoothedPreampLinear += (targetPreampLinear - smoothedPreampLinear) * preampAlpha

            var frameSqSum = 0.0
            var framePeak = 0.0
            var frameRawAvg = 0.0
            var frameRawPeak = 0.0
            for ch in 0..<chCount {
                let raw = Double(ptrs[ch][f])
                let cleanRaw = raw.isFinite ? raw : 0.0
                frameRawAvg += cleanRaw
                let absRaw = abs(cleanRaw)
                if absRaw > frameRawPeak { frameRawPeak = absRaw }
                var dcFree = cleanRaw - dcPrevX[ch] + dcBlockR * dcPrevY[ch]
                if abs(dcFree) < 1e-24 { dcFree = 0.0 }
                dcPrevX[ch] = cleanRaw
                dcPrevY[ch] = dcFree
                var sample = dcFree * smoothedPreampLinear
                sample = runBiquads(sample: sample, channel: ch)
                frameBuf[ch] = sample
                frameSqSum += sample * sample
                let absS = abs(sample)
                if absS > framePeak { framePeak = absS }
            }

            stepCorruptionGuard(frameRawAvg: frameRawAvg, frameRawPeak: frameRawPeak, chCount: chCount)
            let gain = stepDynamics(frameSqSum: frameSqSum, framePeak: framePeak, chCount: chCount, normalize: normalize, limiterThreshold: limiterThreshold)
            let outputGain = streamMutedForCorruption ? 0.0 : gain
            for ch in 0..<chCount {
                ptrs[ch][f] = Float(softLimitSample(frameBuf[ch] * outputGain))
            }
        }
    }

    /// Processes interleaved Float32 samples in place (also directly exercisable in XCTest).
    func processInterleavedFloat(_ samples: UnsafeMutablePointer<Float>, frameCount: Int, channelCount: Int) {
        let chCount = min(channelCount, Self.maxChannels)
        guard chCount > 0, frameCount > 0 else { return }

        let cfg = snapshotParams()
        let targetPreampDb = AudioHeadroomEngine.computePreampDb(
            bandsDb: cfg.bandsDb,
            eqEnabled: cfg.eqEnabled,
            normalizeVolume: cfg.normalizeVolume
        )
        let targetPreampLinear = AudioHeadroomEngine.dbToLinearGain(targetPreampDb)
        let normalize = cfg.normalizeVolume
        let limiterThreshold = normalize ? 0.82 : 0.88

        for f in 0..<frameCount {
            stepControlBlock(cfg: cfg)
            smoothedPreampLinear += (targetPreampLinear - smoothedPreampLinear) * preampAlpha

            let base = f * channelCount
            var frameSqSum = 0.0
            var framePeak = 0.0
            var frameRawAvg = 0.0
            var frameRawPeak = 0.0
            for ch in 0..<chCount {
                let raw = Double(samples[base + ch])
                let cleanRaw = raw.isFinite ? raw : 0.0
                frameRawAvg += cleanRaw
                let absRaw = abs(cleanRaw)
                if absRaw > frameRawPeak { frameRawPeak = absRaw }
                var dcFree = cleanRaw - dcPrevX[ch] + dcBlockR * dcPrevY[ch]
                if abs(dcFree) < 1e-24 { dcFree = 0.0 }
                dcPrevX[ch] = cleanRaw
                dcPrevY[ch] = dcFree
                var sample = dcFree * smoothedPreampLinear
                sample = runBiquads(sample: sample, channel: ch)
                frameBuf[ch] = sample
                frameSqSum += sample * sample
                let absS = abs(sample)
                if absS > framePeak { framePeak = absS }
            }

            stepCorruptionGuard(frameRawAvg: frameRawAvg, frameRawPeak: frameRawPeak, chCount: chCount)
            let gain = stepDynamics(frameSqSum: frameSqSum, framePeak: framePeak, chCount: chCount, normalize: normalize, limiterThreshold: limiterThreshold)
            let outputGain = streamMutedForCorruption ? 0.0 : gain
            for ch in 0..<chCount {
                samples[base + ch] = Float(softLimitSample(frameBuf[ch] * outputGain))
            }
        }
    }

    @inline(__always)
    private func stepCorruptionGuard(frameRawAvg: Double, frameRawPeak: Double, chCount: Int) {
        guard !streamMutedForCorruption else { return }
        guardFrameCount += 1
        guardRawSum += frameRawAvg / Double(chCount)
        if frameRawPeak >= 0.95 { guardRailCount += 1 }
        if guardFrameCount >= guardWindowFrames {
            let meanDc = abs(guardRawSum / Double(guardFrameCount))
            let railRatio = Double(guardRailCount) / Double(guardFrameCount)
            guardFrameCount = 0
            guardRawSum = 0.0
            guardRailCount = 0
            if meanDc > Self.corruptDcMeanThreshold && railRatio > Self.corruptRailFractionThreshold {
                streamMutedForCorruption = true
                if !corruptionReported {
                    corruptionReported = true
                    lock.lock()
                    let cb = _onCorruptedStreamDetected
                    lock.unlock()
                    let detail = String(format: "DC-rail corrupted stream (mean=%.2f, rail=%d%%)", meanDc, Int((railRatio * 100.0).rounded()))
                    cb?(detail)
                }
            }
        }
    }

    @inline(__always)
    private func stepControlBlock(cfg: Params) {
        if framesSinceControlUpdate >= Self.controlBlockFrames {
            framesSinceControlUpdate = 0
            for b in 0..<Self.numBands {
                let targetDb = cfg.eqEnabled ? Double(cfg.bandsDb[b]) : 0.0
                let diff = targetDb - smoothedBandsDb[b]
                if abs(diff) > 1e-4 {
                    let nextDb = abs(diff) < 0.01 ? targetDb : smoothedBandsDb[b] + diff * paramAlpha
                    smoothedBandsDb[b] = nextDb
                    updateBiquadCoefficients(bandIdx: b, userGainDb: nextDb)
                }
            }
        }
        framesSinceControlUpdate += 1
    }

    @inline(__always)
    private func runBiquads(sample input: Double, channel ch: Int) -> Double {
        var sample = input
        for b in 0..<Self.numBands {
            if !bandActive[b] { continue }
            let idx = b * Self.maxChannels + ch
            let out = b0[b] * sample + z1[idx]
            var nextZ1 = b1[b] * sample - a1[b] * out + z2[idx]
            var nextZ2 = b2[b] * sample - a2[b] * out
            if abs(nextZ1) < 1e-24 { nextZ1 = 0.0 }
            if abs(nextZ2) < 1e-24 { nextZ2 = 0.0 }
            z1[idx] = nextZ1
            z2[idx] = nextZ2
            sample = out
        }
        return sample
    }

    @inline(__always)
    private func stepDynamics(
        frameSqSum: Double,
        framePeak: Double,
        chCount: Int,
        normalize: Bool,
        limiterThreshold: Double
    ) -> Double {
        let meanSq = frameSqSum / Double(chCount)
        rmsEnergySq += (meanSq - rmsEnergySq) * rmsAlpha
        let desiredLevelGain: Double
        if normalize {
            let rms = sqrt(max(rmsEnergySq, 0.0))
            if rms > Self.levelerTargetRms {
                desiredLevelGain = min(max(pow(Self.levelerTargetRms / rms, 0.65), Self.levelerMinGain), 1.0)
            } else {
                desiredLevelGain = 1.0
            }
        } else {
            desiredLevelGain = 1.0
        }
        let levelAlpha = desiredLevelGain < levelerGain ? levelAttackAlpha : levelReleaseAlpha
        levelerGain += (desiredLevelGain - levelerGain) * levelAlpha

        let leveledPeak = framePeak * levelerGain
        let desiredLimGain = leveledPeak > limiterThreshold
            ? min(max(limiterThreshold / leveledPeak, 0.15), 1.0)
            : 1.0
        let limAlpha = desiredLimGain < limiterGain ? limAttackAlpha : limReleaseAlpha
        limiterGain += (desiredLimGain - limiterGain) * limAlpha

        return levelerGain * limiterGain
    }
}

// MARK: - MediaToolbox Real-Time Tap Factory for AVPlayerItem

private final class TapContextBox {
    let engine: AetherDspEngine
    var isNonInterleaved: Bool = true
    var channelCount: Int = 2
    var channelPtrs: [UnsafeMutablePointer<Float>] = []

    init(engine: AetherDspEngine) {
        self.engine = engine
    }
}

enum AetherAudioTapFactory {

    static func makeAudioMix(for track: AVAssetTrack, engine: AetherDspEngine) -> AVAudioMix? {
        let box = TapContextBox(engine: engine)
        var callbacks = MTAudioProcessingTapCallbacks(
            version: kMTAudioProcessingTapCallbacksVersion_0,
            clientInfo: Unmanaged.passRetained(box).toOpaque(),
            init: { _, clientInfo, tapStorageOut in
                tapStorageOut.pointee = clientInfo
            },
            finalize: { tap in
                let raw = MTAudioProcessingTapGetStorage(tap)
                Unmanaged<TapContextBox>.fromOpaque(raw).release()
            },
            prepare: { tap, _, processingFormat in
                let raw = MTAudioProcessingTapGetStorage(tap)
                let ctx = Unmanaged<TapContextBox>.fromOpaque(raw).takeUnretainedValue()
                let asbd = processingFormat.pointee
                ctx.isNonInterleaved = (asbd.mFormatFlags & kAudioFormatFlagIsNonInterleaved) != 0
                ctx.channelCount = Int(asbd.mChannelsPerFrame)
                ctx.engine.configure(sampleRate: asbd.mSampleRate)
            },
            unprepare: { tap in
                let raw = MTAudioProcessingTapGetStorage(tap)
                let ctx = Unmanaged<TapContextBox>.fromOpaque(raw).takeUnretainedValue()
                ctx.engine.resetState()
            },
            process: { tap, numberFrames, _, bufferListInOut, numberFramesOut, flagsOut in
                let status = MTAudioProcessingTapGetSourceAudio(
                    tap,
                    numberFrames,
                    bufferListInOut,
                    flagsOut,
                    nil,
                    numberFramesOut
                )
                guard status == noErr, numberFramesOut.pointee > 0 else { return }

                let raw = MTAudioProcessingTapGetStorage(tap)
                let ctx = Unmanaged<TapContextBox>.fromOpaque(raw).takeUnretainedValue()
                let frames = Int(numberFramesOut.pointee)
                let abl = UnsafeMutableAudioBufferListPointer(bufferListInOut)

                if ctx.isNonInterleaved {
                    ctx.channelPtrs.removeAll(keepingCapacity: true)
                    for buf in abl {
                        if let mData = buf.mData {
                            ctx.channelPtrs.append(mData.assumingMemoryBound(to: Float.self))
                        }
                    }
                    ctx.engine.processNonInterleavedFloat(channels: ctx.channelPtrs, frameCount: frames)
                } else if let first = abl.first, let mData = first.mData {
                    let ptr = mData.assumingMemoryBound(to: Float.self)
                    ctx.engine.processInterleavedFloat(ptr, frameCount: frames, channelCount: max(1, ctx.channelCount))
                }
            }
        )

        var tap: Unmanaged<MTAudioProcessingTap>?
        let err = MTAudioProcessingTapCreate(
            kCFAllocatorDefault,
            &callbacks,
            kMTAudioProcessingTapCreationFlag_PostEffects,
            &tap
        )
        guard err == noErr, let createdTap = tap?.takeRetainedValue() else {
            return nil
        }

        let inputParams = AVMutableAudioMixInputParameters(track: track)
        inputParams.audioTapProcessor = createdTap
        let mix = AVMutableAudioMix()
        mix.inputParameters = [inputParams]
        return mix
    }
}
