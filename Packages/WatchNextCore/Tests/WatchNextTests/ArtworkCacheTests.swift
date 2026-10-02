import Foundation
import Testing
@testable import WatchNextCore

@Suite("Artwork coverage")
struct ArtworkCacheTests {
    @Test("Artwork reaches the surfaced episode and rows beyond sixteen raw imports")
    func displayedRows() async throws {
        let directory = URL.temporaryDirectory.appending(path: "watchnext-artwork-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let transport = PosterTransport()
        let cache = ArtworkCache(transport: transport, fileURL: { directory.appending(path: $0) })
        let episodes = (2...27).reversed().map { (number: Int) in
            MediaFeedItem(
                id: "episode:\(number)", kind: .episode, title: "Copper and Tide",
                artworkURL: URL(string: "https://example.test/episode/\(number)")!,
                artworkCacheKey: "episode-\(number)", availability: .ready,
                sourceIDs: .init(sonarrSeriesID: 10), seasonNumber: 1, episodeNumber: number
            )
        }
        let movies = (1...20).map { (number: Int) in
            MediaFeedItem(
                id: "movie:\(number)", kind: .movie, title: "Fictional movie \(number)",
                artworkURL: URL(string: "https://example.test/movie/\(number)")!,
                artworkCacheKey: "movie-\(number)", availability: .ready
            )
        }
        let feed = WatchNextFeed(ready: episodes + movies)
        #expect(feed.collapsingSeasons().ready.first?.episodeNumber == 2)
        await cache.cacheArtwork(for: feed, configuration: ServiceConfiguration(), credentials: [:])
        #expect(FileManager.default.fileExists(atPath: directory.appending(path: "episode-2").path))
        #expect(FileManager.default.fileExists(atPath: directory.appending(path: "movie-20").path))
        let requests = await transport.requests
        #expect(requests.count == 21)
        #expect(requests.first?.url.path == "/episode/2")
        #expect(requests.contains { $0.url.path == "/episode/2" })
        await cache.cacheArtwork(for: feed, configuration: ServiceConfiguration(), credentials: [:])
        #expect(await transport.requests.count == 21, "existing files do not download again")
    }

    @Test("Rows sharing a series poster download it once")
    func sharedSeriesPoster() async throws {
        let directory = URL.temporaryDirectory.appending(path: "watchnext-artwork-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let transport = PosterTransport()
        let cache = ArtworkCache(transport: transport, fileURL: { directory.appending(path: $0) })
        let episodes = (1...3).map { (season: Int) in
            MediaFeedItem(
                id: "episode:\(season)", kind: .episode, title: "Copper and Tide",
                artworkURL: URL(string: "https://example.test/Items/series/Images/Primary")!,
                artworkCacheKey: "jellyfin-series", availability: .ready,
                sourceIDs: .init(sonarrSeriesID: 10), seasonNumber: season, episodeNumber: 1
            )
        }
        await cache.cacheArtwork(for: WatchNextFeed(ready: episodes), configuration: ServiceConfiguration(), credentials: [:])
        #expect(await transport.requests.count == 1)
    }
}

private actor PosterTransport: HTTPTransport {
    private(set) var requests: [HTTPRequest] = []

    func data(for request: HTTPRequest) async throws -> Data {
        requests.append(request)
        return Data("test-artwork".utf8)
    }
}
