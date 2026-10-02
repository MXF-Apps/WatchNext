import Foundation
import Testing
@testable import WatchNextCore

@Suite("Sonarr existing library files")
struct SonarrClientTests {
    private let now = DateCoding.parse("2026-10-02T12:00:00Z")!

    @Test("Manual library files appear without history or calendar entries", arguments: [14, 0])
    func manualImports(recentDays: Int) async throws {
        let transport = SonarrLibraryTransport()
        let configuration = ServiceConfiguration(recentLookbackDays: recentDays)
        let episodes = try await client(transport).fetchEpisodes(
            recentSince: configuration.recentStart(now: now),
            futureThrough: configuration.futureEnd(now: now)
        )
        #expect(Set(episodes.map(\.id)) == (recentDays == 0 ? [105, 106, 109] : [105, 106]))
        #expect(episodes.allSatisfy { $0.monitored == false })
        #expect(episodes.allSatisfy { $0.hasFile })
        #expect(episodes.first { $0.id == 106 }?.quality == "WEBDL-1080p")
        #expect(episodes.first { $0.id == 106 }?.fileName == "Copper - 02.mkv")

        // Episode 1 is watched; the season must surface episode 2 instead.
        let library = [105, 106, 109].map { id in
            JellyfinMediaItem(
                id: "jf-\(id)", kind: .episode, name: "Episode \(id)",
                seriesName: "Another localized title", isPlayed: id == 105,
                seriesProviderIDs: ["Tvdb": "70010"],
                fileName: "Copper - 0\(id - 104).mkv"
            )
        }
        let feed = WatchNextFeedBuilder().build(
            snapshot: SourceSnapshot(sonarrEpisodes: episodes, radarrMovies: [], jellyfinItems: library),
            configuration: configuration,
            now: now
        ).collapsingSeasons()
        #expect(feed.ready.map(\.id) == ["episode:106"])
        #expect(feed.ready.first?.collapsedEpisodeCount == (recentDays == 0 ? 1 : nil))
        #expect(feed.comingSoon.isEmpty)

        let requests = await transport.requests
        let episodeRequests = requests.filter { $0.url.path == "/api/v3/episode" }
        #expect(episodeRequests.count == 1, "skip series with no downloaded files")
        let query = URLComponents(url: try #require(episodeRequests.first).url, resolvingAgainstBaseURL: false)?.queryItems
        #expect(query?.contains(URLQueryItem(name: "seriesId", value: "10")) == true)
        #expect(query?.contains(URLQueryItem(name: "includeEpisodeFile", value: "true")) == true)
    }

    @Test("History timestamps win and duplicate library episodes are removed")
    func historyPrecedence() async throws {
        let history = """
        {"records":[{"date":"2026-10-01T12:00:00Z",
          "series":{"id":10,"title":"Copper and Tide","tvdbId":70010},
          "episode":{"id":106,"seriesId":10,"seasonNumber":1,"episodeNumber":2}}]}
        """
        let episodes = try await client(SonarrLibraryTransport(history: history)).fetchEpisodes(
            recentSince: .distantPast, futureThrough: now
        )
        let duplicates = episodes.filter { $0.id == 106 }
        #expect(duplicates.count == 1)
        #expect(duplicates.first?.importedDate == DateCoding.parse("2026-10-01T12:00:00Z"))
        #expect(duplicates.first?.fileName == "Copper - 02.mkv")
    }

    @Test("Library request failures propagate instead of silently dropping manual imports")
    func libraryFailure() async {
        await #expect(throws: NetworkError.unauthorized) {
            try await client(SonarrLibraryTransport(failsLibrary: true)).fetchEpisodes(
                recentSince: .distantPast, futureThrough: now
            )
        }
    }

    @Test("Libraries larger than one request batch load every downloaded series")
    func multipleBatches() async throws {
        let series = (1...6).map { "{\"id\":\($0),\"statistics\":{\"episodeFileCount\":1}}" }
            .joined(separator: ",")
        let transport = SonarrLibraryTransport(series: "[\(series)]")
        let episodes = try await client(transport).fetchEpisodes(recentSince: .distantPast, futureThrough: now)
        #expect(Set(episodes.map(\.seriesID)) == Set(1...6))
        let requestedSeries = await transport.requests.filter { $0.url.path == "/api/v3/episode" }
            .compactMap {
                URLComponents(url: $0.url, resolvingAgainstBaseURL: false)?.queryItems?
                    .first { $0.name == "seriesId" }?.value
            }
        #expect(Set(requestedSeries) == Set((1...6).map(String.init)))
        #expect(requestedSeries.count == 6)
    }

    private func client(_ transport: SonarrLibraryTransport) -> SonarrClient {
        SonarrClient(baseURL: URL(string: "https://example.test")!, apiKey: "test-key", transport: transport)
    }
}

private actor SonarrLibraryTransport: HTTPTransport {
    private let history: String
    private let failsLibrary: Bool
    private let series: String?
    private(set) var requests: [HTTPRequest] = []

    init(history: String = "{\"records\":[]}", failsLibrary: Bool = false, series: String? = nil) {
        self.history = history
        self.failsLibrary = failsLibrary
        self.series = series
    }

    func data(for request: HTTPRequest) async throws -> Data {
        requests.append(request)
        let response: String
        switch request.url.path {
        case "/api/v3/history": response = history
        case "/api/v3/calendar": response = "[]"
        case "/api/v3/series":
            if failsLibrary { throw NetworkError.unauthorized }
            response = series ?? """
            [{"id":10,"title":"Copper and Tide","monitored":false,"tvdbId":70010,
              "statistics":{"episodeFileCount":4}},
             {"id":20,"title":"Empty Series","statistics":{"episodeFileCount":0}}]
            """
        case "/api/v3/episode":
            if series != nil {
                let query = URLComponents(url: request.url, resolvingAgainstBaseURL: false)?.queryItems
                let seriesID = Int(query?.first { $0.name == "seriesId" }?.value ?? "") ?? 0
                response = """
                [{"id":\(seriesID * 100),"seriesId":\(seriesID),"seasonNumber":1,"episodeNumber":1,
                  "hasFile":true,"episodeFile":{"dateAdded":"2026-09-30T12:00:00Z"}}]
                """
            } else {
                response = """
                [{"id":105,"seriesId":10,"seasonNumber":1,"episodeNumber":1,"monitored":false,
                  "hasFile":true,"airDateUtc":"2007-04-01T12:00:00Z",
                  "episodeFile":{"dateAdded":"2026-09-30T12:00:00Z","relativePath":"Season 1/Copper - 01.mkv"}},
                 {"id":106,"seriesId":10,"seasonNumber":1,"episodeNumber":2,"monitored":false,
                  "hasFile":true,"airDateUtc":"2007-04-08T12:00:00Z",
                  "episodeFile":{"dateAdded":"2026-09-30T12:00:00Z",
                    "relativePath":"Season 1/Copper - 02.mkv",
                    "quality":{"quality":{"name":"WEBDL-1080p"}}}},
                 {"id":107,"seriesId":10,"seasonNumber":1,"episodeNumber":3,"hasFile":false},
                 {"id":108,"seriesId":10,"seasonNumber":1,"episodeNumber":4,"hasFile":true},
                 {"id":109,"seriesId":10,"seasonNumber":1,"episodeNumber":5,"hasFile":true,
                  "episodeFile":{"dateAdded":"2026-08-01T12:00:00Z","relativePath":"Season 1/Copper - 05.mkv"}}]
                """
            }
        default: throw NetworkError.invalidResponse
        }
        return Data(response.utf8)
    }
}
