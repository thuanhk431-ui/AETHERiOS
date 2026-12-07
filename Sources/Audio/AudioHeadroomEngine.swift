import Foundation

/// Audiophile Anti-Clipping Headroom & Limiter Math Engine (1:1 port of AETHER v7.6.1).
enum AudioHeadroomEngine {
    static let minBandDb: Int = -8
    static let maxBandDb: Int = 6
    static let normalizeCeilingDb: Double = -2.2
    static let standardCeilingDb: Double = -1.0
    static let limiterThresholdNormalizedDb: Double = -1.7
    static let limiterThresholdStandardDb: Double = -1.1

    static func sanitizeBandsDb(_ bandsDb: [Int]) -> [Int] {
        if bandsDb.isEmpty { return [0, 0, 0, 0, 0] }
        let clamped = bandsDb.map { min(max($0, minBandDb), maxBandDb) }
        if clamped.count >= 5 { return Array(clamped.prefix(5)) }
        return clamped + Array(repeating: 0, count: 5 - clamped.count)
    }

    /// Computes automatic negative preamp gain (in dB, <= 0.0) applied TRUE Pre-EQ in 64-bit Double
    /// so boosting bass/treble deepens tone without ever increasing peak loudness or clipping.
    static func computePreampDb(
        bandsDb: [Int],
        eqEnabled: Bool,
        normalizeVolume: Bool
    ) -> Double {
        let baseCeilingDb = normalizeVolume ? normalizeCeilingDb : standardCeilingDb
        if !eqEnabled { return baseCeilingDb }

        let safe = sanitizeBandsDb(bandsDb)
        let positive = safe.filter { $0 > 0 }
        guard let maxBoost = positive.max(), maxBoost > 0 else { return baseCeilingDb }

        let band0 = safe.first ?? 0
        let subBassExtra: Double = band0 >= 2 ? Double(band0) * 0.15 : 0.0
        let overlapExtra: Double = min(Double(max(0, positive.count - 1)) * 0.45, 2.0)
        let eqCompensation = -(Double(maxBoost) * 1.0 + subBassExtra + overlapExtra)

        return min(max(baseCeilingDb + eqCompensation, -12.0), 0.0)
    }

    static func dbToLinearGain(_ db: Double) -> Double {
        if db >= 0.0 { return 1.0 }
        return min(max(pow(10.0, db / 20.0), 0.15), 1.0)
    }

    static func computeEffectivePlayerVolume(
        userVolume: Float,
        bandsDb: [Int],
        eqEnabled: Bool,
        normalizeVolume: Bool
    ) -> Float {
        let clampedUser = min(max(Double(userVolume), 0.0), 1.0)
        let preampDb = computePreampDb(bandsDb: bandsDb, eqEnabled: eqEnabled, normalizeVolume: normalizeVolume)
        return Float(min(max(clampedUser * dbToLinearGain(preampDb), 0.0), 1.0))
    }
}
