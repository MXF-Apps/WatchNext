import Testing
@testable import WatchNextCore

@Suite("Cross-service matching")
struct MediaMatcherTests {
    @Test("Radarr movie matches Jellyfin by TMDb ID")
    func movieTMDbMatch() throws {
        let fixture = try FixtureSnapshot.load()
        let movie = try #require(fixture.radarrMovies.first)
        let match = MediaMatcher().matchMovie(movie, in: fixture.jellyfinItems)
        #expect(match?.id == "jf-movie-dune")
    }

    @Test("Radarr movie falls back to IMDb ID")
    func movieIMDbMatch() throws {
        let fixture = try FixtureSnapshot.load()
        let original = try #require(fixture.radarrMovies.first)
        let movie = RadarrMovie(
            id: original.id,
            title: original.title,
            year: original.year,
            monitored: original.monitored,
            hasFile: original.hasFile,
            releaseDate: original.releaseDate,
            importedDate: original.importedDate,
            quality: original.quality,
            tmdbID: "wrong",
            imdbID: original.imdbID,
            artworkURL: nil
        )
        #expect(MediaMatcher().matchMovie(movie, in: fixture.jellyfinItems)?.id == "jf-movie-dune")
    }

    @Test("Sonarr series matches Jellyfin by TVDB ID")
    func seriesProviderMatch() throws {
        let fixture = try FixtureSnapshot.load()
        let episode = try #require(fixture.sonarrEpisodes.first)
        #expect(MediaMatcher().matchEpisode(episode, in: fixture.jellyfinItems)?.id == "jf-episode-305")
    }

    @Test("Episode falls back to season and episode after series match")
    func episodeNumberFallback() throws {
        let fixture = try FixtureSnapshot.load()
        let original = try #require(fixture.sonarrEpisodes.first)
        let episode = SonarrEpisode(
            id: original.id,
            seriesID: original.seriesID,
            seriesTitle: original.seriesTitle,
            episodeTitle: original.episodeTitle,
            seasonNumber: original.seasonNumber,
            episodeNumber: original.episodeNumber,
            monitored: original.monitored,
            hasFile: original.hasFile,
            airDate: original.airDate,
            importedDate: original.importedDate,
            quality: original.quality,
            tvdbSeriesID: original.tvdbSeriesID,
            tvdbEpisodeID: "wrong",
            tmdbSeriesID: original.tmdbSeriesID,
            artworkURL: nil
        )
        #expect(MediaMatcher().matchEpisode(episode, in: fixture.jellyfinItems)?.id == "jf-episode-305")
    }

    @Test("Missing Jellyfin episode numbers fall back to a unique exact filename within the series")
    func exactFileMatch() {
        let otherSeries = fileItem(id: "other", series: "Different series")
        let match = MediaMatcher().matchEpisode(fileEpisode(), in: [otherSeries, fileItem()])
        #expect(match?.id == "jf-file")
        #expect(match?.isPlayed == false)
        #expect(MediaMatcher().matchEpisode(fileEpisode(), in: [otherSeries]) == nil)
    }

    @Test("Filename matching rejects duplicates, absent filenames and known numbering conflicts")
    func unsafeFileMatches() {
        let matcher = MediaMatcher()
        #expect(matcher.matchEpisode(fileEpisode(), in: [fileItem(), fileItem(id: "duplicate")]) == nil)
        #expect(matcher.matchEpisode(fileEpisode(fileName: nil), in: [fileItem()]) == nil)
        #expect(matcher.matchEpisode(fileEpisode(fileName: ""), in: [fileItem(fileName: "")]) == nil)
        #expect(matcher.matchEpisode(fileEpisode(), in: [fileItem(fileName: "copper - 02.mkv")]) == nil)
        #expect(matcher.matchEpisode(fileEpisode(), in: [fileItem(season: 2)]) == nil)
        #expect(matcher.matchEpisode(fileEpisode(), in: [fileItem(number: 3)]) == nil)
    }

    @Test("Episode numbers retain precedence over the file fallback")
    func numberedMatchPrecedence() {
        let numbered = fileItem(id: "numbered", fileName: "another-version.mkv", season: 1, number: 2)
        #expect(MediaMatcher().matchEpisode(fileEpisode(), in: [fileItem(), numbered])?.id == "numbered")
    }

    private func fileEpisode(fileName: String? = "Copper - 02.mkv") -> SonarrEpisode {
        SonarrEpisode(
            id: 106, seriesID: 10, seriesTitle: "Copper and Tide", episodeTitle: nil,
            seasonNumber: 1, episodeNumber: 2, monitored: false, hasFile: true,
            airDate: nil, importedDate: nil, quality: nil,
            tvdbSeriesID: nil, tvdbEpisodeID: nil, tmdbSeriesID: nil, artworkURL: nil,
            fileName: fileName
        )
    }

    private func fileItem(
        id: String = "jf-file", series: String = "Copper and Tide",
        fileName: String? = "Copper - 02.mkv", season: Int? = nil, number: Int? = nil
    ) -> JellyfinMediaItem {
        JellyfinMediaItem(
            id: id, kind: .episode, name: "Imported episode", seriesName: series,
            seasonNumber: season, episodeNumber: number, isPlayed: false, fileName: fileName
        )
    }
}
