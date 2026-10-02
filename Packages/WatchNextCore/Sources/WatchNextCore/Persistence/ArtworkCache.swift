import Foundation

public actor ArtworkCache: ArtworkCaching {
    private let transport: any HTTPTransport
    private let fileURL: @Sendable (String) -> URL?

    public init(
        transport: any HTTPTransport = URLSessionTransport(),
        fileURL: @escaping @Sendable (String) -> URL? = { ArtworkLocation.fileURL(for: $0) }
    ) {
        self.transport = transport
        self.fileURL = fileURL
    }

    public func cacheArtwork(
        for feed: WatchNextFeed,
        configuration: ServiceConfiguration,
        credentials: [CredentialKey: String]
    ) async {
        // Cache the surfaced episode, which can fall outside the first sixteen
        // raw imports when a whole season arrives at once. Cover every row.
        let displayed = feed.collapsingSeasons()
        let candidates = displayed.ready + displayed.comingSoon
        for item in candidates {
            guard
                let remoteURL = item.artworkURL,
                let cacheKey = item.artworkCacheKey,
                let fileURL = fileURL(cacheKey),
                FileManager.default.fileExists(atPath: fileURL.path()) == false
            else { continue }

            do {
                let data = try await transport.data(
                    for: HTTPRequest(url: remoteURL, headers: headers(
                        for: remoteURL,
                        configuration: configuration,
                        credentials: credentials
                    ))
                )
                try FileManager.default.createDirectory(
                    at: fileURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try data.write(to: fileURL, options: .atomic)
            } catch {
                logger.warning(
                    "Could not cache artwork for item \(item.id).",
                    error: error,
                    category: "Artwork"
                )
                continue
            }
        }
    }

    private func headers(
        for url: URL,
        configuration: ServiceConfiguration,
        credentials: [CredentialKey: String]
    ) -> [String: String] {
        if sameService(url, configuration.jellyfinBaseURL),
           let token = credentials[.jellyfinAccessToken] {
            return ["X-Emby-Token": token]
        }
        if sameService(url, configuration.sonarrBaseURL),
           let key = credentials[.sonarrAPIKey] {
            return ["X-Api-Key": key]
        }
        if sameService(url, configuration.radarrBaseURL),
           let key = credentials[.radarrAPIKey] {
            return ["X-Api-Key": key]
        }
        return [:]
    }

    private func sameService(_ first: URL, _ second: URL?) -> Bool {
        guard let second else { return false }
        return first.host() == second.host() && first.port == second.port
    }
}
