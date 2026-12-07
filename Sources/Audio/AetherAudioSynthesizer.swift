import Foundation

/// Deterministic stereo 16-bit WAV synthesizer (soft-limited via tanh) used as instant
/// offline fallback when the device is offline and a track hasn't been cached yet.
enum AetherAudioSynthesizer {

    private struct SynthPreset {
        let bpm: Double
        let chords: [[Double]]
        let bass: [Double]
        let melody: [Double]
        let drums: Bool
    }

    private static let presets: [String: SynthPreset] = [
        "lofi": SynthPreset(
            bpm: 84,
            chords: [[261.63, 329.63, 392.00, 493.88], [220.00, 261.63, 329.63, 392.00], [174.61, 220.00, 261.63, 329.63], [196.00, 246.94, 293.66, 392.00]],
            bass: [130.81, 110.00, 87.31, 98.00],
            melody: [523.25, 493.88, 392.00, 440.00, 329.63, 392.00, 293.66, 329.63],
            drums: true
        ),
        "synthwave": SynthPreset(
            bpm: 108,
            chords: [[220.00, 261.63, 329.63], [174.61, 220.00, 261.63], [130.81, 164.81, 196.00], [196.00, 246.94, 293.66]],
            bass: [110.00, 87.31, 65.41, 98.00],
            melody: [440.00, 523.25, 659.25, 587.33, 523.25, 440.00, 392.00, 440.00],
            drums: true
        ),
        "acoustic": SynthPreset(
            bpm: 80,
            chords: [[196.00, 246.94, 293.66, 392.00], [164.81, 196.00, 246.94, 329.63], [130.81, 164.81, 196.00, 261.63], [146.83, 185.00, 220.00, 293.66]],
            bass: [98.00, 82.41, 65.41, 73.42],
            melody: [392.00, 440.00, 493.88, 392.00, 329.63, 392.00, 293.66, 329.63],
            drums: false
        ),
        "indie": SynthPreset(
            bpm: 92,
            chords: [[293.66, 369.99, 440.00], [246.94, 293.66, 369.99], [196.00, 246.94, 293.66], [220.00, 277.18, 329.63]],
            bass: [146.83, 123.47, 98.00, 110.00],
            melody: [587.33, 554.37, 440.00, 493.88, 369.99, 440.00, 329.63, 369.99],
            drums: true
        )
    ]

    static func ensureTrackWavUrl(cacheDir: URL, track: Track) -> URL {
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        let fileUrl = cacheDir.appendingPathComponent("synth_\(track.id).wav")
        if let attrs = try? FileManager.default.attributesOfItem(atPath: fileUrl.path),
           let size = attrs[.size] as? Int, size > 4096 {
            return fileUrl
        }
        let data = generateWavData(presetName: track.synthPreset, durationSec: min(max(track.durationSec, 30), 60), seedOffset: track.id)
        try? data.write(to: fileUrl, options: .atomic)
        return fileUrl
    }

    static func generateWavData(presetName: String, durationSec: Int, sampleRate: Int = 22050, seedOffset: Int = 0) -> Data {
        let preset = presets[presetName] ?? presets["lofi"]!
        let channels = 2
        let bitsPerSample = 16
        let totalFrames = max(sampleRate, durationSec * sampleRate)
        let dataSize = totalFrames * channels * 2
        var data = Data(capacity: 44 + dataSize)

        func appendU32(_ v: UInt32) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        func appendU16(_ v: UInt16) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        data.append(contentsOf: "RIFF".utf8)
        appendU32(UInt32(36 + dataSize))
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        appendU32(16)
        appendU16(1)
        appendU16(UInt16(channels))
        appendU32(UInt32(sampleRate))
        appendU32(UInt32(sampleRate * channels * 2))
        appendU16(UInt16(channels * 2))
        appendU16(UInt16(bitsPerSample))
        data.append(contentsOf: "data".utf8)
        appendU32(UInt32(dataSize))

        let beatDur = 60.0 / preset.bpm
        let barDur = beatDur * 4.0
        let pitchShift = pow(2.0, Double((seedOffset % 5) - 2) / 12.0)

        var noiseState: UInt64 = UInt64((1234567 + seedOffset * 9973) & 0x7FFFFFFF)
        func nextNoise() -> Double {
            noiseState = (1664525 &* noiseState &+ 1013904223) & 0xFFFFFFFF
            return (Double(noiseState) / 4294967295.0) * 2.0 - 1.0
        }

        var pcm = [Int16](repeating: 0, count: totalFrames * 2)
        for i in 0..<totalFrames {
            let t = Double(i) / Double(sampleRate)
            let barIdx = Int(t / barDur)
            let barPos = t.truncatingRemainder(dividingBy: barDur) / barDur
            let beatPos = t.truncatingRemainder(dividingBy: beatDur) / beatDur
            let eighthIdx = Int(t / (beatDur * 0.5))
            let eighthPos = t.truncatingRemainder(dividingBy: beatDur * 0.5) / (beatDur * 0.5)

            let chord = preset.chords[barIdx % preset.chords.count]
            let bassFreq = preset.bass[barIdx % preset.bass.count] * pitchShift
            let melFreq = preset.melody[(eighthIdx + seedOffset) % preset.melody.count] * pitchShift

            let fadeIn = min(1.0, t / 0.8)
            let fadeOut = min(1.0, (Double(durationSec) - t) / 1.2)
            let masterEnv = max(0.0, min(fadeIn, fadeOut))

            let padEnv = min(1.0, barPos * 8.0) * (0.75 + 0.25 * sin(Double.pi * barPos))
            var padL = 0.0
            var padR = 0.0
            for f in chord {
                let freq = f * pitchShift
                padL += sin(2.0 * Double.pi * t * freq * 0.999)
                padR += sin(2.0 * Double.pi * t * freq * 1.001)
            }
            padL = (padL / Double(chord.count)) * padEnv * 0.28
            padR = (padR / Double(chord.count)) * padEnv * 0.28

            let bassEnv = exp(-beatPos * 2.2)
            let bassSample = sin(2.0 * Double.pi * t * bassFreq) * bassEnv * 0.30

            let melEnv = min(1.0, eighthPos * 18.0) * exp(-eighthPos * 3.8)
            let melSample = sin(2.0 * Double.pi * t * melFreq) * melEnv * 0.22
            let pan = 0.5 + 0.3 * sin(t * 0.7 + Double(seedOffset))

            var drumSample = 0.0
            if preset.drums {
                let beatInBar = Int(t.truncatingRemainder(dividingBy: barDur) / beatDur)
                if (beatInBar == 0 || beatInBar == 2) && beatPos < 0.22 {
                    let kickFreq = 120.0 * exp(-beatPos * 26.0) + 42.0
                    drumSample += sin(2.0 * Double.pi * kickFreq * beatPos * beatDur) * exp(-beatPos * 14.0) * 0.34
                }
                if (beatInBar == 1 || beatInBar == 3) && beatPos < 0.16 {
                    drumSample += nextNoise() * exp(-beatPos * 24.0) * 0.14
                }
            }

            let mixL = (padL + bassSample + melSample * (1.0 - pan * 0.4) + drumSample) * 0.78
            let mixR = (padR + bassSample + melSample * (0.6 + pan * 0.4) + drumSample) * 0.78
            let sL = min(max(tanh(mixL) * masterEnv * 0.88, -0.92), 0.92)
            let sR = min(max(tanh(mixR) * masterEnv * 0.88, -0.92), 0.92)
            pcm[i * 2] = Int16((sL * 32767.0).rounded())
            pcm[i * 2 + 1] = Int16((sR * 32767.0).rounded())
        }

        pcm.withUnsafeBytes { data.append(contentsOf: $0) }
        return data
    }
}
