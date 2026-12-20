import Foundation
import Testing
@testable import WatchNextCore

@Suite("Jellyfin library mapping")
struct JellyfinClientTests {
    @Test("Library requests file paths and retains only filenames and watched state", arguments: [
        "/media/Copper and Tide/Season 1/Copper - 02.mkv",
        "D:\\Media\\Copper and Tide\\Season 1\\Copper - 02.mkv"
    ])
    func unnumberedEpisode(path: String) async throws {
        let transport = JellyfinFileTransport(path: path)
        let client = JellyfinClient(
            baseURL: URL(string: "https://example.test")!, accessToken: "test-token",
            deviceID: "test-device", transport: transport
        )
        let library = try await client.fetchLibrary(userID: "test-user")
        let item = try #require(library.first)
        #expect(library.count == 1)
        #expect(item.seasonNumber == nil)
        #expect(item.episodeNumber == nil)
        #expect(item.fileName == "Copper - 02.mkv")
        #expect(item.isPlayed)
        #expect(item.seriesProviderIDs == ["Tvdb": "70010"])
        let encoded = try JSONEncoder().encode(item)
        #expect(String(decoding: encoded, as: UTF8.self).contains("Season 1") == false)
    }

    @Test("An episode without artwork uses the series poster", arguments: [false, true])
    func seriesPosterFallback(episodeHasImage: Bool) async throws {
        let client = JellyfinClient(
            baseURL: URL(string: "https://example.test")!, accessToken: "test-token", deviceID: "test-device",
            transport: JellyfinFileTransport(path: "episode.mkv", seriesHasImage: true, episodeHasImage: episodeHasImage)
        )
        let item = try #require(try await client.fetchLibrary(userID: "test-user").first)
        let imageID = episodeHasImage ? "jf-file" : "series"
        #expect(item.artworkURL?.path == "/Items/\(imageID)/Images/Primary")
        #expect(item.artworkID == imageID)
    }

    @Test("Missing Jellyfin images leave room for Sonarr artwork")
    func absentImages() async throws {
        let client = JellyfinClient(
            baseURL: URL(string: "https://example.test")!, accessToken: "test-token", deviceID: "test-device",
            transport: JellyfinFileTransport(path: "episode.mkv")
        )
        let item = try #require(try await client.fetchLibrary(userID: "test-user").first)
        #expect(item.artworkURL == nil)
        #expect(item.artworkID == nil)
    }
}

private actor JellyfinFileTransport: HTTPTransport {
    let path: String
    let seriesHasImage: Bool
    let episodeHasImage: Bool

    init(path: String, seriesHasImage: Bool = false, episodeHasImage: Bool = false) {
        self.path = path
        self.seriesHasImage = seriesHasImage
        self.episodeHasImage = episodeHasImage
    }

    func data(for request: HTTPRequest) async throws -> Data {
        let query = URLComponents(url: request.url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        #expect(query.first { $0.name == "Fields" }?.value?.split(separator: ",").contains("Path") == true)
        if query.first(where: { $0.name == "IncludeItemTypes" })?.value == "Series" {
            return try JSONSerialization.data(withJSONObject: ["Items": [[
                "Id": "series", "Type": "Series", "Name": "Copper and Tide",
                "ProviderIds": ["Tvdb": "70010"],
                "ImageTags": seriesHasImage ? ["Primary": "poster-tag"] : [:]
            ]]])
        }
        return try JSONSerialization.data(withJSONObject: ["Items": [[
            "Id": "jf-file", "Type": "Episode", "Name": "Imported file",
            "SeriesName": "Copper and Tide", "SeriesId": "series", "Path": path,
            "ImageTags": episodeHasImage ? ["Primary": "episode-tag"] : [:],
            "UserData": ["Played": true]
        ]]])
    }
}
