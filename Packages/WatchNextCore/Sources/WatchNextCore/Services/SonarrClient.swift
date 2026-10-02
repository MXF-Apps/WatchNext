import Foundation

public struct SonarrClient: SonarrServicing {
    private let baseURL: URL
    private let apiKey: String
    private let transport: any HTTPTransport

    public init(baseURL: URL, apiKey: String, transport: any HTTPTransport = URLSessionTransport()) {
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.transport = transport
    }

    public func testConnection() async throws -> ServiceHealth {
        let data = try await get(path: "/api/v3/system/status")
        do {
            let status = try JSONDecoder().decode(StatusDTO.self, from: data)
            return ServiceHealth(name: status.appName ?? "Sonarr", version: status.version)
        } catch let error as DecodingError {
            logger.error("Could not decode Sonarr status.", error: error, category: "Sonarr")
            throw NetworkError.decoding("Sonarr status")
        }
    }

    public func fetchEpisodes(recentSince: Date, futureThrough: Date) async throws -> [SonarrEpisode] {
        async let historyData = get(
            path: "/api/v3/history",
            queryItems: [
                .init(name: "page", value: "1"),
                .init(name: "pageSize", value: "250"),
                .init(name: "sortKey", value: "date"),
                .init(name: "sortDirection", value: "descending"),
                // The v3 API binds eventType as int[]; 3 is DownloadFolderImported in EpisodeHistoryEventType.
                .init(name: "eventType", value: "3"),
                .init(name: "includeSeries", value: "true"),
                .init(name: "includeEpisode", value: "true")
            ]
        )
        async let calendarData = get(
            path: "/api/v3/calendar",
            queryItems: [
                .init(name: "start", value: DateCoding.queryString(recentSince)),
                .init(name: "end", value: DateCoding.queryString(futureThrough)),
                .init(name: "includeSeries", value: "true"),
                .init(name: "includeEpisodeFile", value: "true")
            ]
        )
        async let existingEpisodes = fetchExistingEpisodes(recentSince: recentSince)

        do {
            let history = try JSONDecoder().decode(HistoryPageDTO.self, from: await historyData)
            let calendar = try JSONDecoder().decode([EpisodeDTO].self, from: await calendarData)
            let imported = history.records.compactMap { record -> SonarrEpisode? in
                guard let importedDate = DateCoding.parse(record.date), importedDate >= recentSince else {
                    return nil
                }
                return map(record: record, importedDate: importedDate)
            }
            let upcoming = calendar.map { map(episode: $0, importedDate: nil) }
            // Existing library files can lack a download-import history event,
            // especially when they were manually assigned inside the series folder.
            // Keep history first so its import timestamp wins when both sources exist.
            return deduplicate(imported + (try await existingEpisodes) + upcoming)
        } catch let error as DecodingError {
            logger.error("Could not decode Sonarr episodes.", error: error, category: "Sonarr")
            throw NetworkError.decoding("Sonarr episodes")
        }
    }

    private func fetchExistingEpisodes(recentSince: Date) async throws -> [SonarrEpisode] {
        let data = try await get(path: "/api/v3/series")
        let series = try JSONDecoder().decode([SeriesDTO].self, from: data)
            .filter { $0.id != nil && $0.statistics?.episodeFileCount != 0 }

        // Sonarr requires a series ID for its episode endpoint. Bound the number
        // of requests in flight, including for large libraries and widgets.
        return try await withThrowingTaskGroup(of: [SonarrEpisode].self) { group in
            var iterator = series.makeIterator()
            for _ in 0..<4 {
                guard let next = iterator.next() else { break }
                group.addTask { try await fetchExistingEpisodes(in: next, recentSince: recentSince) }
            }

            var episodes: [SonarrEpisode] = []
            for try await batch in group {
                episodes.append(contentsOf: batch)
                if let next = iterator.next() {
                    group.addTask { try await fetchExistingEpisodes(in: next, recentSince: recentSince) }
                }
            }
            return episodes
        }
    }

    private func fetchExistingEpisodes(in series: SeriesDTO, recentSince: Date) async throws -> [SonarrEpisode] {
        guard let seriesID = series.id else { return [] }
        try Task.checkCancellation()
        let data = try await get(
            path: "/api/v3/episode",
            queryItems: [
                .init(name: "seriesId", value: String(seriesID)),
                .init(name: "includeEpisodeFile", value: "true")
            ]
        )
        let episodes = try JSONDecoder().decode([EpisodeDTO].self, from: data)
        let existing = episodes.compactMap { episode -> SonarrEpisode? in
            guard episode.hasFile == true,
                  let date = DateCoding.parse(episode.episodeFile?.dateAdded),
                  date >= recentSince else { return nil }
            return map(episode: episode, seriesOverride: series, importedDate: nil, qualityOverride: nil)
        }
        #if DEBUG
        let files = episodes.filter { $0.hasFile == true }
        let dated = files.filter { DateCoding.parse($0.episodeFile?.dateAdded) != nil }
        logger.debug(
            "Sonarr series \(seriesID): \(files.count) episodes with files, \(dated.count) with valid file dates, \(existing.count) inside the recent window.",
            category: "Sonarr"
        )
        #endif
        return existing
    }

    private func get(path: String, queryItems: [URLQueryItem] = []) async throws -> Data {
        let url = try EndpointBuilder.makeURL(baseURL: baseURL, path: path, queryItems: queryItems)
        return try await transport.data(for: HTTPRequest(url: url, headers: ["X-Api-Key": apiKey]))
    }

    private func map(record: HistoryRecordDTO, importedDate: Date) -> SonarrEpisode? {
        guard let episode = record.episode, let series = record.series else { return nil }
        return map(
            episode: episode,
            seriesOverride: series,
            importedDate: importedDate,
            qualityOverride: record.quality?.quality?.name
        )
    }

    private func map(episode: EpisodeDTO, importedDate: Date?) -> SonarrEpisode {
        map(episode: episode, seriesOverride: episode.series, importedDate: importedDate, qualityOverride: nil)
    }

    private func map(
        episode: EpisodeDTO,
        seriesOverride: SeriesDTO?,
        importedDate: Date?,
        qualityOverride: String?
    ) -> SonarrEpisode {
        let series = seriesOverride
        return SonarrEpisode(
            id: episode.id,
            seriesID: episode.seriesId,
            seriesTitle: series?.title ?? String(localized: "media.series.unknown.title", defaultValue: "Unknown Series", bundle: .module),
            episodeTitle: episode.title,
            seasonNumber: episode.seasonNumber,
            episodeNumber: episode.episodeNumber,
            monitored: episode.monitored ?? series?.monitored ?? false,
            hasFile: importedDate != nil || episode.hasFile == true,
            airDate: DateCoding.parse(episode.airDateUtc),
            importedDate: importedDate ?? DateCoding.parse(episode.episodeFile?.dateAdded),
            quality: qualityOverride ?? episode.episodeFile?.quality?.quality?.name,
            tvdbSeriesID: series?.tvdbId.map(String.init),
            tvdbEpisodeID: episode.tvdbId.map(String.init),
            tmdbSeriesID: series?.tmdbId.map(String.init),
            artworkURL: artworkURL(from: series?.images),
            fileName: MediaFileName.from(path: episode.episodeFile?.relativePath ?? episode.episodeFile?.path)
        )
    }

    private func artworkURL(from images: [ImageDTO]?) -> URL? {
        guard let image = images?.first(where: { $0.coverType == "poster" }) ?? images?.first else {
            return nil
        }
        if let remoteURL = image.remoteUrl.flatMap(URL.init(string:)) { return remoteURL }
        guard let path = image.url else { return nil }
        return try? EndpointBuilder.makeURL(baseURL: baseURL, path: path)
    }

    private func deduplicate(_ episodes: [SonarrEpisode]) -> [SonarrEpisode] {
        var byID: [Int: SonarrEpisode] = [:]
        for episode in episodes {
            if var existing = byID[episode.id], existing.importedDate != nil {
                // History often omits episodeFile; retain the current file identity
                // from the library request without replacing the import timestamp.
                if existing.fileName == nil {
                    existing.fileName = episode.fileName
                    byID[episode.id] = existing
                }
                continue
            }
            byID[episode.id] = episode
        }
        return Array(byID.values)
    }
}

private extension SonarrClient {
    struct StatusDTO: Decodable {
        let appName: String?
        let version: String?
    }

    struct HistoryPageDTO: Decodable {
        let records: [HistoryRecordDTO]
    }

    struct HistoryRecordDTO: Decodable {
        let date: String?
        let quality: QualityWrapperDTO?
        let series: SeriesDTO?
        let episode: EpisodeDTO?
    }

    struct EpisodeDTO: Decodable {
        let id: Int
        let seriesId: Int
        let title: String?
        let seasonNumber: Int
        let episodeNumber: Int
        let airDateUtc: String?
        let monitored: Bool?
        let hasFile: Bool?
        let tvdbId: Int?
        let series: SeriesDTO?
        let episodeFile: EpisodeFileDTO?
    }

    struct SeriesDTO: Decodable, Sendable {
        let id: Int?
        let title: String?
        let monitored: Bool?
        let tvdbId: Int?
        let tmdbId: Int?
        let images: [ImageDTO]?
        let statistics: SeriesStatisticsDTO?
    }

    struct SeriesStatisticsDTO: Decodable, Sendable {
        let episodeFileCount: Int?
    }

    struct EpisodeFileDTO: Decodable {
        let dateAdded: String?
        let quality: QualityWrapperDTO?
        let relativePath: String?
        let path: String?
    }

    struct QualityWrapperDTO: Decodable {
        let quality: QualityDTO?
    }

    struct QualityDTO: Decodable {
        let name: String?
    }

    struct ImageDTO: Decodable, Sendable {
        let coverType: String?
        let url: String?
        let remoteUrl: String?
    }
}
