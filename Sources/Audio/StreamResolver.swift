import CommonCrypto
import Foundation

struct ResolvedStream: Sendable {
    let url: String
    let bitrateKbps: Int
    let source: String
    var artworkUrl: String?
    var durationSec: Int?
    let isHls: Bool
    var headers: [String: String] = [:]
    let fetchedAt: Date = Date()
}

/// Universal Multi-Platform Full-Length Online Audio Stream Resolver (iOS 1:1 port of AETHER v7.6.1):
///   0. Direct Stream / Live Radio URLs (.mp3, .m4a, .flac, .wav, .m3u8)
///   1. SoundCloud Direct Transcoding (prefers Progressive MP3 for 64-bit MTAudioProcessingTap DSP, fallback AAC 160k HLS)
///   2. NhacCuaTui 320 kbps Official Studio MP3 (stream.nct.vn — V-Pop, US-UK, K-Pop)
///   3. JioSaavn 320 kbps Official Studio AAC/MP4 (DES-ECB decrypted via Apple CommonCrypto)
///   4. SoundCloud v2 3-Tier Cascade (dynamic client_id discovery + cover/remix penalty)
///   5. Audius Decentralized 320 kbps MP3 (api.audius.co)
///   6. Deezer / iTunes preview fallback
actor StreamResolver {
    static let shared = StreamResolver()

    static let desktopUA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36"
    private let cacheTTL: TimeInterval = 4 * 60

    private var cachedScClientId: String?
    private var cache: [String: ResolvedStream] = [:]
    private var brokenStreamBaseUrls: Set<String> = []

    static func normalizeStreamKey(_ url: String) -> String {
        let base = url.split(separator: "?", maxSplits: 1).first.map(String.init) ?? url
        return base.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    func markBrokenStreamUrl(_ url: String) {
        let key = Self.normalizeStreamKey(url)
        if key.hasPrefix("http") {
            brokenStreamBaseUrls.insert(key)
        }
    }

    private func isBrokenStreamUrl(_ url: String) -> Bool {
        brokenStreamBaseUrls.contains(Self.normalizeStreamKey(url))
    }

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 12
        cfg.timeoutIntervalForResource = 20
        return URLSession(configuration: cfg)
    }()

    func invalidateTrackCache(_ track: Track) {
        let prefix = "\(track.provider.rawValue)|\(track.title)|\(track.artist)|"
        cache = cache.filter { !$0.key.hasPrefix(prefix) }
    }

    // MARK: - Text Normalization & Matching

    static func stripDiacritics(_ input: String) -> String {
        let folded = input.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        return folded.replacingOccurrences(of: "đ", with: "d").replacingOccurrences(of: "Đ", with: "d")
    }

    private static func isCjkKanaHangul(_ scalar: UnicodeScalar) -> Bool {
        let v = scalar.value
        return (v >= 0x4E00 && v <= 0x9FFF) ||
            (v >= 0x3400 && v <= 0x4DBF) ||
            (v >= 0x3040 && v <= 0x309F) ||
            (v >= 0x30A0 && v <= 0x30FF) ||
            (v >= 0xAC00 && v <= 0xD7AF) ||
            (v >= 0x1100 && v <= 0x11FF)
    }

    static func cleanTitleCore(_ raw: String) -> String {
        var s = regexReplace(raw, pattern: #"\s*[\(\[（【][^\)\]）】]*[\)\]）】]"#, with: "")
        s = regexReplace(s, pattern: #"(?i)\s+-\s+(official|lyric|audio|music|video|mv).*$"#, with: "")
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func tokenize(_ input: String) -> Set<String> {
        let folded = stripDiacritics(input).lowercased()
        var out = Set<String>()
        var latinWord = ""
        var cjkRun: [Character] = []

        func flushLatin() {
            if latinWord.count >= 2 { out.insert(latinWord) }
            latinWord.removeAll(keepingCapacity: true)
        }
        func flushCjk() {
            if !cjkRun.isEmpty {
                for i in 0..<cjkRun.count {
                    out.insert(String(cjkRun[i]))
                    if i + 1 < cjkRun.count {
                        out.insert("\(cjkRun[i])\(cjkRun[i + 1])")
                    }
                }
                cjkRun.removeAll(keepingCapacity: true)
            }
        }

        for ch in folded {
            if let firstScalar = ch.unicodeScalars.first, isCjkKanaHangul(firstScalar) {
                flushLatin()
                cjkRun.append(ch)
            } else if ch.isLetter || ch.isNumber {
                flushCjk()
                latinWord.append(ch)
            } else {
                flushLatin()
                flushCjk()
            }
        }
        flushLatin()
        flushCjk()
        return out
    }

    static func isPlaceholderArtist(_ artist: String) -> Bool {
        let norm = stripDiacritics(artist).lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if norm.isEmpty { return true }
        let placeholders: Set<String> = [
            "dang cap nhat", "unknown", "unknown artist", "various artists",
            "nhieu ca si", "nhaccuatui", "youtube", "soundcloud", "soundcloud artist",
            "audius", "audius artist", "online", "spotify"
        ]
        return placeholders.contains(norm)
    }

    static func titleMatchesStrict(expected: String, candidate: String) -> Bool {
        let core = cleanTitleCore(expected)
        let exp = tokenize(core.isEmpty ? expected : core)
        if exp.isEmpty { return false }
        let cand = tokenize(candidate)
        if cand.isEmpty { return false }
        let hits = exp.filter { cand.contains($0) }.count
        return Double(hits) / Double(exp.count) >= 0.70
    }

    static func artistOverlapScore(expectedArtist: String, candidateArtist: String, candidateTitle: String) -> Int {
        if isPlaceholderArtist(expectedArtist) { return 0 }
        let exp = tokenize(expectedArtist)
        if exp.isEmpty { return 0 }
        if isPlaceholderArtist(candidateArtist) && tokenize(candidateTitle).isDisjoint(with: exp) {
            return -40
        }
        let cand = tokenize("\(candidateArtist) \(candidateTitle)")
        let hits = exp.filter { cand.contains($0) }.count
        let ratio = Double(hits) / Double(exp.count)
        if hits == exp.count { return 55 }
        if ratio >= 0.50 { return 40 }
        if hits > 0 { return 25 }
        return -35
    }

    private static let unwantedKeywords = [
        "karaoke", "instrumental", "nightcore", "slowed", "sped up", "speedup", "speed up",
        "8d audio", "tribute", "lullaby", "piano version", "ringtone", "cover",
        "翻唱", "伴奏", "男生版", "女生版", "hardstyle", "vinahouse"
    ]

    static func unwantedVariantPenalty(origTitle: String, candTitle: String) -> Int {
        let origLow = origTitle.lowercased()
        let candLow = candTitle.lowercased()
        let origRequestsSpeed = origLow.contains("变速") || origLow.contains("sped up") ||
            origLow.contains("speedup") || origLow.contains("speed up")
        var penalty = 0
        for kw in unwantedKeywords {
            let isSpeedKw = (kw == "sped up" || kw == "speedup" || kw == "speed up")
            if isSpeedKw && origRequestsSpeed { continue }
            if candLow.contains(kw) && !origLow.contains(kw) {
                penalty += (kw == "cover" || kw == "翻唱") ? 45 : 65
            }
        }
        if (candLow.contains("remix") || candLow.contains("dj版") || regexMatches(candLow, pattern: #"\bdj\b"#).isEmpty == false) &&
            !origLow.contains("remix") && !origLow.contains("flip") && !origLow.contains("dj") {
            penalty += 35
        }
        return penalty
    }

    private static func requestedVariantBonus(origTitle: String, candTitle: String) -> Int {
        let origLow = origTitle.lowercased()
        let candLow = candTitle.lowercased()
        if (origLow.contains("变速") || origLow.contains("sped up") || origLow.contains("speed up")) &&
            (candLow.contains("变速") || candLow.contains("sped up") || candLow.contains("speedup") || candLow.contains("speed up")) {
            return 22
        }
        return 0
    }

    // MARK: - JioSaavn DES-ECB Decryption via Apple CommonCrypto

    static func decryptJioSaavnUrl(_ encryptedBase64: String, prefer320: Bool = true) -> String? {
        guard let cipherData = Data(base64Encoded: encryptedBase64.trimmingCharacters(in: .whitespacesAndNewlines)),
              let keyData = "38346591".data(using: .ascii) else { return nil }

        let bufferSize = cipherData.count + kCCBlockSizeDES
        var outBytes = [UInt8](repeating: 0, count: bufferSize)
        var numDecrypted = 0

        let status = cipherData.withUnsafeBytes { cipherPtr in
            keyData.withUnsafeBytes { keyPtr in
                CCCrypt(
                    CCOperation(kCCDecrypt),
                    CCAlgorithm(kCCAlgorithmDES),
                    CCOptions(kCCOptionECBMode | kCCOptionPKCS7Padding),
                    keyPtr.baseAddress, kCCKeySizeDES,
                    nil,
                    cipherPtr.baseAddress, cipherData.count,
                    &outBytes, bufferSize,
                    &numDecrypted
                )
            }
        }
        guard status == kCCSuccess, numDecrypted > 0 else { return nil }
        guard let plain = String(bytes: outBytes.prefix(numDecrypted), encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              plain.hasPrefix("http") else { return nil }

        if prefer320 {
            return regexReplace(plain, pattern: #"_96\.mp4$"#, with: "_320.mp4")
        }
        return regexReplace(plain, pattern: #"_96\.mp4$"#, with: "_160.mp4")
    }

    // MARK: - HTTP Helper

    private func fetchString(_ urlString: String, extraHeaders: [String: String] = [:]) async -> (Int, String)? {
        guard let url = URL(string: urlString) else { return nil }
        var req = URLRequest(url: url)
        req.setValue(Self.desktopUA, forHTTPHeaderField: "User-Agent")
        for (k, v) in extraHeaders { req.setValue(v, forHTTPHeaderField: k) }
        do {
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let str = String(data: data, encoding: .utf8) ?? ""
            return (code, str)
        } catch {
            return nil
        }
    }

    private func fetchJSON(_ urlString: String, extraHeaders: [String: String] = [:]) async -> (Int, [String: Any])? {
        guard let (code, str) = await fetchString(urlString, extraHeaders: extraHeaders),
              let data = str.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return (code, obj)
    }

    // MARK: - SoundCloud v2 Client ID & Search

    func discoverSoundCloudClientId() async -> String? {
        if let cached = cachedScClientId { return cached }
        guard let (code, html) = await fetchString("https://soundcloud.com"), code == 200 else { return nil }
        let scripts = Self.regexMatches(html, pattern: #"https://a-v2\.sndcdn\.com/assets/[^"]+\.js"#)
        for scriptUrl in scripts.suffix(5).reversed() {
            guard let (sc, js) = await fetchString(scriptUrl), sc == 200 else { continue }
            if let cid = Self.regexFirstGroup(js, pattern: #"client_id:"([a-zA-Z0-9]{20,40})""#) {
                cachedScClientId = cid
                return cid
            }
        }
        return nil
    }

    func searchSoundCloudTracks(query: String, idAlloc: @Sendable () -> Int, limit: Int = 8) async -> [Track] {
        guard let clientId = await discoverSoundCloudClientId(),
              let q = query.trimmingCharacters(in: .whitespacesAndNewlines).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            return []
        }
        let url = "https://api-v2.soundcloud.com/search/tracks?q=\(q)&client_id=\(clientId)&limit=\(limit + 6)"
        guard let (code, json) = await fetchJSON(url) else { return [] }
        if code == 401 || code == 403 {
            cachedScClientId = nil
            return []
        }
        guard code == 200, let collection = json["collection"] as? [[String: Any]] else { return [] }

        var out: [Track] = []
        for item in collection {
            if out.count >= limit { break }
            let policy = (item["policy"] as? String) ?? ""
            let durMs = (item["duration"] as? Int64) ?? Int64((item["duration"] as? Int) ?? 0)
            if policy.caseInsensitiveCompare("SNIP") == .orderedSame || durMs < 65_000 { continue }

            guard let media = item["media"] as? [String: Any],
                  let transcodings = media["transcodings"] as? [[String: Any]] else { continue }
            guard let picked = pickBestSoundCloudTranscoding(transcodings) else { continue }

            let user = item["user"] as? [String: Any]
            let artist = (user?["username"] as? String) ?? "SoundCloud Artist"
            let rawArt = (item["artwork_url"] as? String) ?? ""
            let art = rawArt.replacingOccurrences(of: "-large", with: "-t500x500")
            let artOpt = art.hasPrefix("http") ? art : nil

            out.append(Track(
                id: idAlloc(),
                title: (item["title"] as? String) ?? "SoundCloud Track",
                artist: artist,
                album: "SoundCloud",
                genre: ((item["genre"] as? String)?.isEmpty == false) ? (item["genre"] as! String) : "SoundCloud",
                durationSec: max(65, Int(durMs / 1000)),
                bpm: 110,
                coverColorHex: 0xFF2B180D,
                accentColorHex: 0xFFFF5500,
                provider: .soundcloud,
                qualityBadge: "WAV",
                scTranscodingUrl: picked.url,
                scProtocol: picked.proto,
                artworkUrl: artOpt,
                sourceLabel: "SoundCloud"
            ))
        }
        return out
    }

    func resolveSoundCloudUrl(_ scUrl: String, idAlloc: @Sendable () -> Int) async -> Track? {
        guard let clientId = await discoverSoundCloudClientId(),
              let enc = scUrl.trimmingCharacters(in: .whitespacesAndNewlines).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let (code, item) = await fetchJSON("https://api-v2.soundcloud.com/resolve?url=\(enc)&client_id=\(clientId)"),
              code == 200,
              let title = item["title"] as? String, !title.isEmpty else { return nil }

        let user = item["user"] as? [String: Any]
        let artist = (user?["username"] as? String) ?? "SoundCloud Artist"
        let fullDur = (item["full_duration"] as? Int) ?? (item["duration"] as? Int) ?? 180_000
        let policy = (item["policy"] as? String) ?? ""
        let rawArt = (item["artwork_url"] as? String) ?? ""
        let art = rawArt.replacingOccurrences(of: "-large", with: "-t500x500")

        var pickedUrl: String?
        var pickedProto: String?
        if policy.caseInsensitiveCompare("SNIP") != .orderedSame,
           let media = item["media"] as? [String: Any],
           let transcodings = media["transcodings"] as? [[String: Any]],
           let picked = pickBestSoundCloudTranscoding(transcodings) {
            pickedUrl = picked.url
            pickedProto = picked.proto
        }

        return Track(
            id: idAlloc(),
            title: title,
            artist: artist,
            album: "SoundCloud",
            genre: ((item["genre"] as? String)?.isEmpty == false) ? (item["genre"] as! String) : "SoundCloud",
            durationSec: max(60, fullDur / 1000),
            bpm: 110,
            coverColorHex: 0xFF2B180D,
            accentColorHex: 0xFFFF5500,
            provider: .soundcloud,
            qualityBadge: "WAV",
            scTranscodingUrl: pickedUrl,
            scProtocol: pickedProto,
            artworkUrl: art.hasPrefix("http") ? art : nil,
            sourceLabel: "SoundCloud"
        )
    }

    /// Prefer Progressive MP3 on iOS so MTAudioProcessingTap 64-bit DSP attaches directly; fall back to AAC 160k HLS.
    private func pickBestSoundCloudTranscoding(_ transcodings: [[String: Any]]) -> (url: String, proto: String, preset: String)? {
        var progressiveBest: (String, String, String)?
        var aacHlsBest: (String, String, String)?
        var fallback: (String, String, String)?

        for tc in transcodings {
            if (tc["snipped"] as? Bool) == true { continue }
            guard let fmt = tc["format"] as? [String: Any],
                  let proto = fmt["protocol"] as? String,
                  let url = tc["url"] as? String, !url.isEmpty else { continue }
            let preset = (tc["preset"] as? String) ?? ""
            if proto == "progressive" {
                progressiveBest = (url, proto, preset)
                break
            }
            if preset.contains("aac_160") && aacHlsBest == nil {
                aacHlsBest = (url, proto, preset)
            }
            if fallback == nil && (proto == "hls" || proto == "progressive") {
                fallback = (url, proto, preset)
            }
        }
        return progressiveBest ?? aacHlsBest ?? fallback
    }

    // MARK: - Universal Full-Length Resolution Pipeline

    func resolveFullAudioStream(track: Track, quality: AudioQuality, bypassCache: Bool = false) async -> ResolvedStream? {
        let key = "\(track.provider.rawValue)|\(track.title)|\(track.artist)|\(quality.rawValue)"
        if !bypassCache, let cached = cache[key], Date().timeIntervalSince(cached.fetchedAt) < cacheTTL {
            return cached
        }

        // Engine 0: Direct Stream / Live Radio URL
        if let direct = track.directStreamUrl, direct.hasPrefix("http") {
            let isHls = direct.lowercased().contains(".m3u8")
            let stream = ResolvedStream(
                url: direct,
                bitrateKbps: 320,
                source: "\(track.sourceLabel) • Trực tiếp",
                artworkUrl: track.artworkUrl,
                durationSec: track.durationSec,
                isHls: isHls
            )
            cache[key] = stream
            return stream
        }

        let discoveredArt = track.artworkUrl

        // Engine 1: SoundCloud direct transcoding
        if let scStream = await resolveDirectSoundCloudTranscoding(track: track) {
            cache[key] = scStream
            return scStream
        }

        // Engine 2: NhacCuaTui 320 kbps Official Studio MP3 (Progressive -> 64-bit DSP!)
        if let nct = await resolveViaNhacCuaTui(track: track, discoveredArt: discoveredArt) {
            cache[key] = nct
            return nct
        }

        // Engine 3: JioSaavn 320 kbps Official Studio AAC/MP4 (Progressive -> 64-bit DSP!)
        if let saavn = await resolveViaJioSaavn(track: track, discoveredArt: discoveredArt) {
            cache[key] = saavn
            return saavn
        }

        // Engine 4: SoundCloud v2 3-Tier Cascade
        if let scMatch = await resolveViaSoundCloudMatch(track: track, discoveredArt: discoveredArt) {
            cache[key] = scMatch
            return scMatch
        }

        // Engine 5: Audius Decentralized 320 kbps MP3 (Progressive -> 64-bit DSP!)
        if let audius = await resolveViaAudius(track: track, discoveredArt: discoveredArt) {
            cache[key] = audius
            return audius
        }

        // Engine 6: Direct preview URL fallback (Deezer / iTunes)
        if let preview = track.previewUrl, preview.hasPrefix("http") {
            let s = ResolvedStream(
                url: preview,
                bitrateKbps: 128,
                source: "\(track.provider.label) • Preview",
                artworkUrl: discoveredArt,
                durationSec: 30,
                isHls: false
            )
            cache[key] = s
            return s
        }

        return nil
    }

    private func resolveDirectSoundCloudTranscoding(track: Track) async -> ResolvedStream? {
        guard let tcUrl = track.scTranscodingUrl, !tcUrl.isEmpty,
              let clientId = await discoverSoundCloudClientId() else { return nil }
        guard let (code, json) = await fetchJSON("\(tcUrl)?client_id=\(clientId)") else { return nil }
        if code == 401 || code == 403 {
            cachedScClientId = nil
            return nil
        }
        guard code == 200, let streamUrl = json["url"] as? String, streamUrl.hasPrefix("http") else { return nil }
        let dur = track.durationSec
        let isHls = (track.scProtocol ?? "hls") == "hls"
        return ResolvedStream(
            url: streamUrl,
            bitrateKbps: isHls ? 160 : 128,
            source: "SoundCloud • Full-Length (\(isHls ? "AAC 160kbps" : "MP3 128kbps") • \(formatTimeSec(dur)))",
            artworkUrl: track.artworkUrl,
            durationSec: dur,
            isHls: isHls
        )
    }

    private func extractNctStream(from html: String) -> String? {
        let hq = Self.regexMatches(html, pattern: #"https://stream\.nct\.vn/[^"'\s<>\\]+_hq\.mp3[^"'\s<>\\]*"#).first
        let std = Self.regexMatches(html, pattern: #"https://stream\.nct\.vn/[^"'\s<>\\]+\.mp3[^"'\s<>\\]*"#).first
        guard let picked = hq ?? std else { return nil }
        return picked.replacingOccurrences(of: "&download=true", with: "").replacingOccurrences(of: "&amp;", with: "&")
    }

    func resolveNhacCuaTuiPageUrl(_ pageUrl: String, idAlloc: @Sendable () -> Int) async -> Track? {
        guard let (code, html) = await fetchString(pageUrl), code == 200,
              let mp3 = extractNctStream(from: html) else { return nil }
        let rawTitle = Self.regexFirstGroup(html, pattern: #"<meta\s+property="og:title"\s+content="([^"]+)""#) ?? "NhacCuaTui Track"
        let title = rawTitle.components(separatedBy: " - ").first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? rawTitle
        let art = Self.regexFirstGroup(html, pattern: #"<meta\s+property="og:image"\s+content="([^"]+)""#)
        return Track(
            id: idAlloc(),
            title: title,
            artist: "NhacCuaTui",
            album: "NhacCuaTui 320kbps",
            genre: "V-Pop",
            durationSec: 240,
            bpm: 100,
            coverColorHex: 0xFF10241A,
            accentColorHex: 0xFF10B981,
            provider: .spotify,
            qualityBadge: mp3.contains("_hq.mp3") ? "320K" : "MP3",
            artworkUrl: (art?.hasPrefix("http") == true) ? art : nil,
            directStreamUrl: mp3,
            sourceLabel: "NhacCuaTui"
        )
    }

    private func resolveViaNhacCuaTui(track: Track, discoveredArt: String?) async -> ResolvedStream? {
        let rawCore = Self.cleanTitleCore(track.title)
        let core = rawCore.isEmpty ? track.title : rawCore
        let hasRealArtist = !Self.isPlaceholderArtist(track.artist)
        let queries = Array(NSOrderedSet(array: [
            "\(Self.stripDiacritics(core)) \(Self.stripDiacritics(track.artist))".trimmingCharacters(in: .whitespaces),
            "\(core) \(track.artist)".trimmingCharacters(in: .whitespaces),
            Self.stripDiacritics(core).trimmingCharacters(in: .whitespaces)
        ])).compactMap { $0 as? String }.filter { $0.count >= 2 }

        var allCands: [(title: String, artist: String, url: String, art: String?, score: Int)] = []
        var seenUrls = Set<String>()
        for qRaw in queries {
            guard let enc = qRaw.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                  let (code, json) = await fetchJSON("https://www.nhaccuatui.com/ajax/search?q=\(enc)"),
                  code == 200,
                  let dataObj = json["data"] as? [String: Any],
                  let songs = dataObj["song"] as? [[String: Any]] else { continue }

            for s in songs.prefix(8) {
                guard let sTitle = s["name"] as? String, !sTitle.isEmpty,
                      let sUrl = s["url"] as? String, sUrl.hasPrefix("http"),
                      !seenUrls.contains(sUrl),
                      Self.titleMatchesStrict(expected: core, candidate: sTitle) else { continue }
                seenUrls.insert(sUrl)
                let singers = (s["singer"] as? [[String: Any]])?.compactMap { $0["name"] as? String }.joined(separator: ", ") ?? ""
                if hasRealArtist && Self.isPlaceholderArtist(singers) { continue }
                let aScore = Self.artistOverlapScore(expectedArtist: track.artist, candidateArtist: singers, candidateTitle: sTitle)
                if hasRealArtist && aScore <= 0 { continue }

                let art = (s["avatar"] as? String).flatMap { $0.hasPrefix("http") ? $0 : nil }
                var score = 100 + aScore + Self.requestedVariantBonus(origTitle: track.title, candTitle: sTitle)
                score -= Self.unwantedVariantPenalty(origTitle: track.title, candTitle: sTitle)
                if score >= 100 {
                    allCands.append((sTitle, singers, sUrl, art, score))
                }
            }
            if allCands.contains(where: { $0.score >= 145 }) { break }
        }

        for match in allCands.sorted(by: { $0.score > $1.score }) {
            guard let (code, html) = await fetchString(match.url), code == 200,
                  let mp3Url = extractNctStream(from: html),
                  !isBrokenStreamUrl(mp3Url) else { continue }
            let kbps = mp3Url.contains("_hq.mp3") ? 320 : 128
            let dur = track.durationSec
            return ResolvedStream(
                url: mp3Url,
                bitrateKbps: kbps,
                source: "\(track.provider.label) • Full-Length (MP3 \(kbps)kbps • \(formatTimeSec(dur)))",
                artworkUrl: discoveredArt ?? match.art,
                durationSec: dur,
                isHls: false,
                headers: ["Referer": "https://www.nhaccuatui.com/", "User-Agent": Self.desktopUA]
            )
        }
        return nil
    }

    private func resolveViaJioSaavn(track: Track, discoveredArt: String?) async -> ResolvedStream? {
        let core = Self.cleanTitleCore(track.title)
        guard let q = "\(core) \(track.artist)".trimmingCharacters(in: .whitespaces)
            .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return nil }
        let url = "https://www.jiosaavn.com/api.php?p=1&q=\(q)&_format=json&_marker=0&api_version=4&ctx=web6dot0&n=8&__call=search.getResults"
        guard let (code, json) = await fetchJSON(url), code == 200,
              let results = json["results"] as? [[String: Any]] else { return nil }

        var best: (enc: String, has320: Bool, dur: Int, art: String?, score: Int)?
        for item in results {
            guard let sTitle = item["title"] as? String, !sTitle.isEmpty,
                  let more = item["more_info"] as? [String: Any],
                  let enc = more["encrypted_media_url"] as? String, !enc.isEmpty,
                  Self.titleMatchesStrict(expected: core, candidate: sTitle) else { continue }

            let artistMap = more["artistMap"] as? [String: Any]
            let primary = (artistMap?["primary_artists"] as? [[String: Any]])?.compactMap { $0["name"] as? String }.joined(separator: ", ")
            let artists = (primary?.isEmpty == false ? primary! : (item["subtitle"] as? String ?? ""))
            let durSec = Int((more["duration"] as? String) ?? "") ?? (more["duration"] as? Int) ?? 0
            if durSec < 60 { continue }

            let aScore = Self.artistOverlapScore(expectedArtist: track.artist, candidateArtist: artists, candidateTitle: sTitle)
            if aScore <= 0 { continue }
            var score = 100 + aScore - Self.unwantedVariantPenalty(origTitle: track.title, candTitle: sTitle)
            if track.durationSec > 60 {
                score -= min(abs(durSec - track.durationSec) / 3, 45)
            }
            if score >= 100 && (best == nil || score > best!.score) {
                let rawArt = (item["image"] as? String)?.replacingOccurrences(of: "150x150", with: "500x500")
                let art = (rawArt?.hasPrefix("http") == true) ? rawArt : nil
                let has320 = ((more["320kbps"] as? String)?.lowercased() == "true") || ((more["320kbps"] as? Bool) == true)
                best = (enc, has320, durSec, art, score)
            }
        }

        guard let top = best,
              let mediaUrl = Self.decryptJioSaavnUrl(top.enc, prefer320: top.has320) else { return nil }
        let kbps = top.has320 ? 320 : 160
        return ResolvedStream(
            url: mediaUrl,
            bitrateKbps: kbps,
            source: "\(track.provider.label) • Full-Length (AAC \(kbps)kbps • \(formatTimeSec(top.dur)))",
            artworkUrl: discoveredArt ?? top.art,
            durationSec: top.dur,
            isHls: false
        )
    }

    private func resolveViaSoundCloudMatch(track: Track, discoveredArt: String?) async -> ResolvedStream? {
        guard let clientId = await discoverSoundCloudClientId() else { return nil }
        let rawCore = Self.cleanTitleCore(track.title)
        let cleanTitle = rawCore.isEmpty ? track.title : rawCore
        let fullTitleClean = Self.regexReplace(track.title, pattern: #"[\(\)\[\]（）【】]"#, with: " ")
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let queries = Array(NSOrderedSet(array: [
            "\(cleanTitle) \(track.artist)".trimmingCharacters(in: .whitespaces),
            "\(fullTitleClean) \(track.artist)".trimmingCharacters(in: .whitespaces),
            fullTitleClean,
            cleanTitle
        ])).compactMap { $0 as? String }.filter { !$0.isEmpty }

        let targetMs = max(120, track.durationSec) * 1000
        var allCandidates: [(durMs: Int, art: String?, tcUrl: String, proto: String, preset: String, score: Int)] = []
        var seenTc = Set<String>()

        for rawQ in queries {
            guard let q = rawQ.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { continue }
            let url = "https://api-v2.soundcloud.com/search/tracks?q=\(q)&client_id=\(clientId)&limit=12"
            guard let (code, json) = await fetchJSON(url) else { continue }
            if code == 401 || code == 403 { cachedScClientId = nil; return nil }
            guard code == 200, let collection = json["collection"] as? [[String: Any]] else { continue }

            for item in collection {
                let policy = (item["policy"] as? String) ?? ""
                let fullDur = (item["full_duration"] as? Int) ?? (item["duration"] as? Int) ?? 0
                let playableDur = (item["duration"] as? Int) ?? 0
                if policy.caseInsensitiveCompare("SNIP") == .orderedSame || playableDur < 65_000 { continue }
                if fullDur > 0 && playableDur < fullDur - 5_000 && playableDur <= 35_000 { continue }
                guard let media = item["media"] as? [String: Any],
                      let transcodings = media["transcodings"] as? [[String: Any]],
                      let picked = pickBestSoundCloudTranscoding(transcodings),
                      !seenTc.contains(picked.url) else { continue }
                seenTc.insert(picked.url)

                let scTitle = (item["title"] as? String) ?? ""
                let scUser = ((item["user"] as? [String: Any])?["username"] as? String) ?? ""
                let titleOk = Self.titleMatchesStrict(expected: cleanTitle, candidate: scTitle)
                let diffSec = abs(playableDur - targetMs) / 1000
                var score = 100 - min(diffSec / 3, 80)
                if playableDur > 480_000 { score -= 40 }
                score += titleOk ? 40 : -45
                score += max(-20, Self.artistOverlapScore(expectedArtist: track.artist, candidateArtist: scUser, candidateTitle: scTitle))
                score += Self.requestedVariantBonus(origTitle: track.title, candTitle: scTitle)
                score -= Self.unwantedVariantPenalty(origTitle: track.title, candTitle: scTitle)
                if picked.proto == "progressive" { score += 18 }
                else if picked.preset.contains("aac_160") { score += 15 }

                let rawArt = (item["artwork_url"] as? String)?.replacingOccurrences(of: "-large", with: "-t500x500")
                let art = (rawArt?.hasPrefix("http") == true) ? rawArt : nil
                allCandidates.append((playableDur, art, picked.url, picked.proto, picked.preset, score))
            }
            if let topNow = allCandidates.max(by: { $0.score < $1.score }), topNow.score >= 155 {
                break
            }
        }

        for top in allCandidates.sorted(by: { $0.score > $1.score }) {
            if top.score < 60 { break }
            guard let (code, tcJson) = await fetchJSON("\(top.tcUrl)?client_id=\(clientId)"),
                  code == 200,
                  let streamUrl = tcJson["url"] as? String, streamUrl.hasPrefix("http"),
                  !isBrokenStreamUrl(streamUrl) else { continue }

            let durSec = top.durMs / 1000
            let kbps = top.preset.contains("160") ? 160 : 128
            let codec = top.preset.contains("aac") ? "AAC" : "MP3"
            return ResolvedStream(
                url: streamUrl,
                bitrateKbps: kbps,
                source: "\(track.provider.label) • Full-Length (\(codec) \(kbps)kbps • \(formatTimeSec(durSec)))",
                artworkUrl: discoveredArt ?? top.art,
                durationSec: durSec,
                isHls: top.proto == "hls"
            )
        }
        return nil
    }

    func resolveAudiusUrl(_ audUrl: String, idAlloc: @Sendable () -> Int) async -> Track? {
        guard let enc = audUrl.trimmingCharacters(in: .whitespacesAndNewlines).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let (code, json) = await fetchJSON("https://api.audius.co/v1/resolve?url=\(enc)&app_name=AETHER"),
              code == 200,
              let data = json["data"] as? [String: Any],
              let id = data["id"] as? String, !id.isEmpty else { return nil }

        let title = (data["title"] as? String) ?? "Audius Track"
        let artist = ((data["user"] as? [String: Any])?["name"] as? String) ?? "Audius Artist"
        let dur = max(30, (data["duration"] as? Int) ?? 180)
        let art = ((data["artwork"] as? [String: Any])?["480x480"] as? String).flatMap { $0.hasPrefix("http") ? $0 : nil }
        return Track(
            id: idAlloc(),
            title: title,
            artist: artist,
            album: "Audius",
            genre: ((data["genre"] as? String)?.isEmpty == false) ? (data["genre"] as! String) : "Electronic",
            durationSec: dur,
            bpm: 115,
            coverColorHex: 0xFF1A1428,
            accentColorHex: 0xFF10B981,
            provider: .soundcloud,
            qualityBadge: "320K",
            artworkUrl: art,
            directStreamUrl: "https://api.audius.co/v1/tracks/\(id)/stream?app_name=AETHER",
            sourceLabel: "Audius"
        )
    }

    private func resolveViaAudius(track: Track, discoveredArt: String?) async -> ResolvedStream? {
        let core = Self.cleanTitleCore(track.title)
        guard let q = "\(core) \(track.artist)".trimmingCharacters(in: .whitespaces)
            .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let (code, json) = await fetchJSON("https://api.audius.co/v1/tracks/search?query=\(q)&app_name=AETHER"),
              code == 200,
              let list = json["data"] as? [[String: Any]] else { return nil }

        var best: (id: String, dur: Int, art: String?, score: Int)?
        for item in list.prefix(8) {
            guard let id = item["id"] as? String, !id.isEmpty,
                  let title = item["title"] as? String,
                  Self.titleMatchesStrict(expected: core, candidate: title) else { continue }
            let artist = ((item["user"] as? [String: Any])?["name"] as? String) ?? ""
            let dur = (item["duration"] as? Int) ?? 0
            if dur < 60 { continue }
            var score = 100
            score += Self.artistOverlapScore(expectedArtist: track.artist, candidateArtist: artist, candidateTitle: title)
            score -= Self.unwantedVariantPenalty(origTitle: track.title, candTitle: title)
            if score >= 95 && (best == nil || score > best!.score) {
                let art = ((item["artwork"] as? [String: Any])?["480x480"] as? String).flatMap { $0.hasPrefix("http") ? $0 : nil }
                best = (id, dur, art, score)
            }
        }
        guard let top = best else { return nil }
        return ResolvedStream(
            url: "https://api.audius.co/v1/tracks/\(top.id)/stream?app_name=AETHER",
            bitrateKbps: 320,
            source: "\(track.provider.label) • Full-Length (Audius MP3 320kbps • \(formatTimeSec(top.dur)))",
            artworkUrl: discoveredArt ?? top.art,
            durationSec: top.dur,
            isHls: false
        )
    }

    // MARK: - Offline Download Helper

    func downloadTrackOffline(track: Track, quality: AudioQuality, offlineDir: URL) async -> URL? {
        try? FileManager.default.createDirectory(at: offlineDir, withIntermediateDirectories: true)
        if let resolved = await resolveFullAudioStream(track: track, quality: quality, bypassCache: false),
           !resolved.isHls,
           let url = URL(string: resolved.url) {
            var req = URLRequest(url: url)
            req.setValue(Self.desktopUA, forHTTPHeaderField: "User-Agent")
            for (k, v) in resolved.headers { req.setValue(v, forHTTPHeaderField: k) }
            if let (data, resp) = try? await session.data(for: req),
               let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
               data.count > 16_384 {
                let ext = resolved.url.lowercased().contains(".mp4") || resolved.url.lowercased().contains(".m4a") ? "m4a" : "mp3"
                let target = offlineDir.appendingPathComponent("track_\(track.id).\(ext)")
                try? data.write(to: target, options: .atomic)
                return target
            }
        }
        let wav = AetherAudioSynthesizer.ensureTrackWavUrl(cacheDir: offlineDir, track: track)
        return wav
    }

    // MARK: - Regex Helpers (iOS 16+ safe)

    static func regexReplace(_ text: String, pattern: String, with replacement: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        let range = NSRange(text.startIndex..., in: text)
        return regex.stringByReplacingMatches(in: text, range: range, withTemplate: replacement)
    }

    static func regexMatches(_ text: String, pattern: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap {
            Range($0.range, in: text).map { String(text[$0]) }
        }
    }

    static func regexFirstGroup(_ text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let m = regex.firstMatch(in: text, range: range), m.numberOfRanges > 1,
              let r = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[r])
    }
}
