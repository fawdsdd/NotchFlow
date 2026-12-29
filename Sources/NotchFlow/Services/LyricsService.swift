import Combine
import Foundation

private struct LRCLibRecord: Codable {
    let id: Int?
    let trackName: String?
    let artistName: String?
    let albumName: String?
    let duration: Double?
    let instrumental: Bool?
    let plainLyrics: String?
    let syncedLyrics: String?
}

private struct CachedLyrics: Codable {
    let syncedLines: [LyricLine]
    let plainText: String?
    let source: String
}

final class LyricsService: ObservableObject {
    @Published private(set) var lines: [LyricLine] = []
    @Published private(set) var plainLyrics: String?
    @Published private(set) var status: LyricsStatus = .idle
    @Published private(set) var activeLineIndex: Int?
    @Published var timingOffset: TimeInterval = 0.0

    var currentLine: LyricLine? {
        guard let idx = activeLineIndex, lines.indices.contains(idx) else { return nil }
        return lines[idx]
    }

    var nextLine: LyricLine? {
        guard let idx = activeLineIndex, lines.indices.contains(idx + 1) else { return nil }
        return lines[idx + 1]
    }

    private weak var musicService: AppleMusicService?
    private var cancellables = Set<AnyCancellable>()
    private var currentTrackKey: String = ""
    private var fetchTask: Task<Void, Never>?

    private let cacheDirectory: URL = {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = caches.appendingPathComponent("NotchFlow/Lyrics", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    private let urlSession: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        config.httpAdditionalHeaders = [
            "User-Agent": "NotchFlow/1.0 (https://github.com/fawdsdd/NotchFlow)"
        ]
        return URLSession(configuration: config)
    }()

    init(musicService: AppleMusicService) {
        self.musicService = musicService

        musicService.$track
            .removeDuplicates { lhs, rhs in
                lhs.persistentID == rhs.persistentID && lhs.title == rhs.title && lhs.artist == rhs.artist
            }
            .sink { [weak self] track in
                self?.handleTrackChange(track)
            }
            .store(in: &cancellables)

        musicService.$livePosition
            .sink { [weak self] position in
                self?.updateActiveLine(for: position)
            }
            .store(in: &cancellables)
    }

    func adjustOffset(by delta: TimeInterval) {
        timingOffset = max(-10.0, min(10.0, timingOffset + delta))
        if let pos = musicService?.livePosition {
            updateActiveLine(for: pos)
        }
    }

    func resetOffset() {
        timingOffset = 0.0
        if let pos = musicService?.livePosition {
            updateActiveLine(for: pos)
        }
    }

    func forceRefetch() {
        guard let track = musicService?.track, track.hasTrack else { return }
        let key = cacheKey(for: track)
        try? FileManager.default.removeItem(at: cacheURL(for: key))
        currentTrackKey = ""
        handleTrackChange(track)
    }

    private func handleTrackChange(_ track: TrackInfo) {
        fetchTask?.cancel()

        guard track.hasTrack else {
            currentTrackKey = ""
            lines = []
            plainLyrics = nil
            activeLineIndex = nil
            status = .idle
            return
        }

        let key = cacheKey(for: track)
        guard key != currentTrackKey else { return }
        currentTrackKey = key
        timingOffset = 0.0
        lines = []
        plainLyrics = nil
        activeLineIndex = nil
        status = .loading

        if let cached = loadCache(for: key) {
            applyCached(cached)
            return
        }

        fetchTask = Task { [weak self] in
            guard let self = self else { return }
            await self.fetchLyrics(for: track, cacheKey: key)
        }
    }

    private func applyCached(_ cached: CachedLyrics) {
        if !cached.syncedLines.isEmpty {
            lines = cached.syncedLines
            plainLyrics = cached.plainText
            status = .synced(source: cached.source)
            if let pos = musicService?.livePosition {
                updateActiveLine(for: pos)
            }
        } else if let plain = cached.plainText, !plain.isEmpty {
            lines = []
            plainLyrics = plain
            status = .plain(source: cached.source)
        } else {
            lines = []
            plainLyrics = nil
            status = .notFound
        }
    }

    private func fetchLyrics(for track: TrackInfo, cacheKey: String) async {
        // 1. Exact LRCLIB match
        if let record = await queryLRCLibExact(track: track) {
            if let synced = record.syncedLyrics, !synced.isEmpty {
                let parsed = Self.parseLRC(synced)
                if !parsed.isEmpty {
                    let cached = CachedLyrics(syncedLines: parsed, plainText: record.plainLyrics, source: "LRCLIB")
                    saveCache(cached, for: cacheKey)
                    await MainActor.run { self.applyCached(cached) }
                    return
                }
            }
            if let plain = record.plainLyrics, !plain.isEmpty {
                // Keep plain as fallback while trying search for synced lyrics
                if let searchRecord = await queryLRCLibSearch(track: track, cleanedTitle: false),
                   let synced = searchRecord.syncedLyrics, !synced.isEmpty {
                    let parsed = Self.parseLRC(synced)
                    if !parsed.isEmpty {
                        let cached = CachedLyrics(syncedLines: parsed, plainText: searchRecord.plainLyrics ?? plain, source: "LRCLIB")
                        saveCache(cached, for: cacheKey)
                        await MainActor.run { self.applyCached(cached) }
                        return
                    }
                }
                let cached = CachedLyrics(syncedLines: [], plainText: plain, source: "LRCLIB")
                saveCache(cached, for: cacheKey)
                await MainActor.run { self.applyCached(cached) }
                return
            }
        }

        if Task.isCancelled { return }

        // 2. LRCLIB search (raw title, then cleaned title)
        for cleaned in [false, true] {
            if Task.isCancelled { return }
            if let record = await queryLRCLibSearch(track: track, cleanedTitle: cleaned) {
                if let synced = record.syncedLyrics, !synced.isEmpty {
                    let parsed = Self.parseLRC(synced)
                    if !parsed.isEmpty {
                        let cached = CachedLyrics(syncedLines: parsed, plainText: record.plainLyrics, source: "LRCLIB")
                        saveCache(cached, for: cacheKey)
                        await MainActor.run { self.applyCached(cached) }
                        return
                    }
                }
                if let plain = record.plainLyrics, !plain.isEmpty {
                    let cached = CachedLyrics(syncedLines: [], plainText: plain, source: "LRCLIB")
                    saveCache(cached, for: cacheKey)
                    await MainActor.run { self.applyCached(cached) }
                    return
                }
            }
        }

        if Task.isCancelled { return }

        // 3. Fallback to Apple Music embedded lyrics
        let embedded: String? = await withCheckedContinuation { continuation in
            guard let musicService = self.musicService else {
                continuation.resume(returning: nil)
                return
            }
            musicService.fetchEmbeddedLyrics { lyrics in
                continuation.resume(returning: lyrics)
            }
        }

        if Task.isCancelled { return }

        if let embedded = embedded, !embedded.isEmpty {
            let parsed = Self.parseLRC(embedded)
            let cached = CachedLyrics(
                syncedLines: parsed,
                plainText: embedded,
                source: "Apple Music"
            )
            saveCache(cached, for: cacheKey)
            await MainActor.run { self.applyCached(cached) }
        } else {
            await MainActor.run {
                self.lines = []
                self.plainLyrics = nil
                self.status = .notFound
            }
        }
    }

    private func queryLRCLibExact(track: TrackInfo) async -> LRCLibRecord? {
        var components = URLComponents(string: "https://lrclib.net/api/get")
        var items = [
            URLQueryItem(name: "track_name", value: track.title),
            URLQueryItem(name: "artist_name", value: track.artist)
        ]
        if !track.album.isEmpty {
            items.append(URLQueryItem(name: "album_name", value: track.album))
        }
        if track.duration > 0 {
            items.append(URLQueryItem(name: "duration", value: String(Int(round(track.duration)))))
        }
        components?.queryItems = items

        guard let url = components?.url else { return nil }
        do {
            let (data, response) = try await urlSession.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return nil
            }
            return try JSONDecoder().decode(LRCLibRecord.self, from: data)
        } catch {
            return nil
        }
    }

    private func queryLRCLibSearch(track: TrackInfo, cleanedTitle: Bool) async -> LRCLibRecord? {
        let titleQuery = cleanedTitle ? Self.cleanTrackTitle(track.title) : track.title
        guard !titleQuery.isEmpty else { return nil }

        var components = URLComponents(string: "https://lrclib.net/api/search")
        if cleanedTitle {
            components?.queryItems = [
                URLQueryItem(name: "q", value: "\(titleQuery) \(track.artist)")
            ]
        } else {
            components?.queryItems = [
                URLQueryItem(name: "track_name", value: titleQuery),
                URLQueryItem(name: "artist_name", value: track.artist)
            ]
        }

        guard let url = components?.url else { return nil }
        do {
            let (data, response) = try await urlSession.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return nil
            }
            let results = try JSONDecoder().decode([LRCLibRecord].self, from: data)
            guard !results.isEmpty else { return nil }

            // Prefer records with syncedLyrics and closest duration match
            let syncedCandidates = results.filter { ($0.syncedLyrics?.isEmpty == false) }
            if let bestSynced = pickClosestByDuration(syncedCandidates, targetDuration: track.duration) {
                return bestSynced
            }
            return pickClosestByDuration(results, targetDuration: track.duration)
        } catch {
            return nil
        }
    }

    private func pickClosestByDuration(_ records: [LRCLibRecord], targetDuration: TimeInterval) -> LRCLibRecord? {
        guard !records.isEmpty else { return nil }
        guard targetDuration > 0 else { return records.first }
        return records.min { lhs, rhs in
            let lDiff = abs((lhs.duration ?? targetDuration) - targetDuration)
            let rDiff = abs((rhs.duration ?? targetDuration) - targetDuration)
            return lDiff < rDiff
        }
    }

    private func updateActiveLine(for position: TimeInterval) {
        guard !lines.isEmpty else {
            if activeLineIndex != nil { activeLineIndex = nil }
            return
        }

        let effective = position + timingOffset
        var matched: Int? = nil
        for i in stride(from: lines.count - 1, through: 0, by: -1) {
            if lines[i].timestamp <= effective + 0.08 {
                matched = i
                break
            }
        }
        if activeLineIndex != matched {
            activeLineIndex = matched
        }
    }

    static func parseLRC(_ raw: String) -> [LyricLine] {
        let pattern = #"\[(\d{1,3}):(\d{2})(?:[\.:](\d{1,3}))?\]"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }

        var parsed: [LyricLine] = []
        let rawLines = raw.components(separatedBy: .newlines)

        for rawLine in rawLines {
            let nsLine = rawLine as NSString
            let matches = regex.matches(in: rawLine, range: NSRange(location: 0, length: nsLine.length))
            guard !matches.isEmpty else { continue }

            let lastMatchEnd = matches.last!.range.location + matches.last!.range.length
            let text = nsLine.substring(from: lastMatchEnd).trimmingCharacters(in: .whitespacesAndNewlines)

            for match in matches {
                let minStr = nsLine.substring(with: match.range(at: 1))
                let secStr = nsLine.substring(with: match.range(at: 2))
                var fracSeconds: TimeInterval = 0
                if match.range(at: 3).location != NSNotFound {
                    let fracStr = nsLine.substring(with: match.range(at: 3))
                    if let fracVal = Double(fracStr) {
                        switch fracStr.count {
                        case 1: fracSeconds = fracVal / 10.0
                        case 2: fracSeconds = fracVal / 100.0
                        default: fracSeconds = fracVal / 1000.0
                        }
                    }
                }
                if let minutes = Double(minStr), let seconds = Double(secStr) {
                    let total = minutes * 60.0 + seconds + fracSeconds
                    if !text.isEmpty {
                        parsed.append(LyricLine(timestamp: total, text: text))
                    }
                }
            }
        }

        return parsed.sorted { $0.timestamp < $1.timestamp }
    }

    private static func cleanTrackTitle(_ title: String) -> String {
        var result = title
        let patterns = [
            #"\s*\((?:feat\.?|ft\.?|with|remaster(?:ed)?|live|deluxe|radio edit|version|explicit)[^)]*\)"#,
            #"\s*\[(?:feat\.?|ft\.?|remaster(?:ed)?|live|deluxe|explicit)[^\]]*\]"#,
            #"\s*-\s*(?:Remaster(?:ed)?|Single|Live|Acoustic|Deluxe).*$"#
        ]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                let range = NSRange(location: 0, length: (result as NSString).length)
                result = regex.stringByReplacingMatches(in: result, range: range, withTemplate: "")
            }
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func cacheKey(for track: TrackInfo) -> String {
        let base = "\(track.artist)_\(track.title)_\(Int(round(track.duration)))".lowercased()
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-"))
        let cleaned = base.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        return String(cleaned).prefix(120).description
    }

    private func cacheURL(for key: String) -> URL {
        cacheDirectory.appendingPathComponent("\(key).json")
    }

    private func loadCache(for key: String) -> CachedLyrics? {
        let url = cacheURL(for: key)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(CachedLyrics.self, from: data)
    }

    private func saveCache(_ cached: CachedLyrics, for key: String) {
        let url = cacheURL(for: key)
        if let data = try? JSONEncoder().encode(cached) {
            try? data.write(to: url, options: .atomic)
        }
    }
}
