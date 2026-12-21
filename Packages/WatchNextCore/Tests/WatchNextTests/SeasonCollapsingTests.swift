import Foundation
import Testing
@testable import WatchNextCore

@Suite("Season collapsing")
struct SeasonCollapsingTests {
    private func episode(
        _ id: Int,
        series: Int,
        season: Int,
        number: Int,
        imported: TimeInterval,
        progress: Double? = nil,
        availability: AvailabilityState = .ready,
        released: TimeInterval? = nil
    ) -> MediaFeedItem {
        MediaFeedItem(
            id: "episode:\(id)",
            kind: .episode,
            title: "Series \(series)",
            subtitle: EpisodeSubtitle.make(season: season, episode: number, title: "Episode \(number)"),
            availability: availability,
            releaseDate: released.map { Date(timeIntervalSinceReferenceDate: $0) },
            importedDate: Date(timeIntervalSinceReferenceDate: imported),
            playbackProgress: progress,
            sourceIDs: .init(sonarrID: id, sonarrSeriesID: series),
            seasonNumber: season,
            episodeNumber: number
        )
    }

    private let movie = MediaFeedItem(id: "movie:1", kind: .movie, title: "Movie", availability: .ready)

    @Test("A season folds into its earliest episode and keeps the group's place")
    func foldsSeason() {
        // Newest import first, as the builder sorts ready items.
        let ready = [
            episode(5, series: 10, season: 3, number: 5, imported: 500),
            movie,
            episode(3, series: 10, season: 3, number: 3, imported: 300, progress: 0.4),
            episode(4, series: 10, season: 3, number: 4, imported: 400),
            episode(9, series: 20, season: 1, number: 9, imported: 200)
        ]

        let collapsed = MediaFeedItem.collapsingSeasons(ready)

        #expect(collapsed.map(\.id) == ["episode:3", "movie:1", "episode:9"])
        #expect(collapsed[0].collapsedEpisodeCount == 2)
        #expect(collapsed[0].collapsedEpisodesDescription == "and 2 more")
        #expect(collapsed[0].collapsedEpisodesBadge == "+2E")
        #expect(collapsed[0].playbackProgress == 0.4, "the surfaced episode keeps its own state")
        #expect(collapsed[1].collapsedEpisodeCount == nil)
        #expect(collapsed[2].collapsedEpisodeCount == nil, "a lone episode is not annotated")
    }

    @Test("Different seasons of one series stay separate")
    func separatesSeasons() {
        let ready = [
            episode(1, series: 10, season: 2, number: 1, imported: 300),
            episode(2, series: 10, season: 2, number: 2, imported: 200),
            episode(3, series: 10, season: 1, number: 1, imported: 100)
        ]
        let collapsed = MediaFeedItem.collapsingSeasons(ready)
        #expect(collapsed.map(\.id) == ["episode:1", "episode:3"])
        #expect(collapsed.map(\.collapsedEpisodeCount) == [1, nil])
    }

    @Test("Episodes without season data pass through")
    func passesThroughUnknownSeasons() {
        let legacy = MediaFeedItem(
            id: "episode:old",
            kind: .episode,
            title: "Legacy",
            availability: .ready,
            sourceIDs: .init(sonarrID: 1, sonarrSeriesID: 10)
        )
        let collapsed = MediaFeedItem.collapsingSeasons([legacy, legacy])
        #expect(collapsed.count == 2)
        #expect(collapsed.allSatisfy { $0.collapsedEpisodeCount == nil })
    }

    @Test("Hiding the surfaced episode reveals the next one")
    func hidingRevealsNext() {
        let feed = WatchNextFeed(ready: [
            episode(3, series: 10, season: 3, number: 3, imported: 300),
            episode(4, series: 10, season: 3, number: 4, imported: 400),
            episode(5, series: 10, season: 3, number: 5, imported: 500)
        ])
        let visible = feed.hiding([.item(id: "episode:3")]).collapsingSeasons()
        #expect(visible.ready.map(\.id) == ["episode:4"])
        #expect(visible.ready[0].collapsedEpisodeCount == 1)
    }

    @Test("Coming Soon keeps one row per unaired episode; old caches still decode")
    func leavesUpcomingAlone() throws {
        let upcoming = [
            episode(1, series: 10, season: 4, number: 1, imported: 0, availability: .comingSoon, released: 100),
            episode(2, series: 10, season: 4, number: 2, imported: 0, availability: .comingSoon, released: 200)
        ]
        let feed = WatchNextFeed(comingSoon: upcoming).collapsingSeasons()
        #expect(feed.comingSoon.map(\.id) == ["episode:1", "episode:2"])
        #expect(feed.comingSoon.allSatisfy { $0.collapsedEpisodeCount == nil })

        // Old caches without season fields still decode.
        let legacyJSON = """
        {"id":"episode:7","kind":"episode","title":"T","availability":"ready","sourceIDs":{}}
        """
        let decoded = try JSONDecoder().decode(MediaFeedItem.self, from: Data(legacyJSON.utf8))
        #expect(decoded.seasonNumber == nil)
        #expect(decoded.collapsedEpisodeCount == nil)
    }

    @Test("Aired episodes awaiting download fold; unaired ones of the same season stay apart")
    func foldsAiredBacklog() {
        // Oldest air date first, as the builder sorts Coming Soon.
        let comingSoon = [
            episode(1, series: 10, season: 1, number: 1, imported: 0, availability: .awaitingDownload, released: -300),
            episode(2, series: 10, season: 1, number: 2, imported: 0, availability: .awaitingDownload, released: -200),
            episode(3, series: 10, season: 1, number: 3, imported: 0, availability: .awaitingDownload, released: -100),
            episode(9, series: 20, season: 2, number: 9, imported: 0, availability: .awaitingDownload, released: -50),
            episode(4, series: 10, season: 1, number: 4, imported: 0, availability: .comingSoon, released: 100),
            episode(5, series: 10, season: 1, number: 5, imported: 0, availability: .comingSoon, released: 200)
        ]
        let feed = WatchNextFeed(comingSoon: comingSoon).collapsingSeasons()

        #expect(feed.comingSoon.map(\.id) == ["episode:1", "episode:9", "episode:4", "episode:5"])
        #expect(feed.comingSoon[0].collapsedEpisodeCount == 2)
        #expect(feed.comingSoon[0].collapsedEpisodesBadge == "+2E")
        #expect(feed.comingSoon[0].isAwaitingDownload, "the surfaced row keeps the magnifier and its own air date")
        #expect(feed.comingSoon[1].collapsedEpisodeCount == nil, "a lone aired episode is not annotated")
        #expect(feed.comingSoon.dropFirst(2).allSatisfy { $0.collapsedEpisodeCount == nil })
    }

    @Test("Hiding the surfaced aired episode reveals the next one")
    func hidingRevealsNextAired() {
        let feed = WatchNextFeed(comingSoon: [
            episode(1, series: 10, season: 1, number: 1, imported: 0, availability: .awaitingDownload, released: -300),
            episode(2, series: 10, season: 1, number: 2, imported: 0, availability: .awaitingDownload, released: -200)
        ])
        let visible = feed.hiding([.item(id: "episode:1")]).collapsingSeasons()
        #expect(visible.comingSoon.map(\.id) == ["episode:2"])
        #expect(visible.comingSoon[0].collapsedEpisodeCount == nil)
    }

    @Test("A grouped series takes one row per section and counts its other seasons")
    func groupsSeries() {
        let feed = WatchNextFeed(
            ready: [
                episode(21, series: 10, season: 2, number: 1, imported: 600),
                episode(13, series: 10, season: 1, number: 3, imported: 500),
                movie,
                episode(12, series: 10, season: 1, number: 2, imported: 400),
                episode(31, series: 10, season: 3, number: 1, imported: 300),
                episode(91, series: 20, season: 1, number: 1, imported: 200),
                episode(92, series: 20, season: 2, number: 1, imported: 100)
            ],
            comingSoon: [
                episode(41, series: 10, season: 4, number: 1, imported: 0, availability: .awaitingDownload, released: -100),
                episode(42, series: 10, season: 4, number: 2, imported: 0, availability: .comingSoon, released: 100),
                episode(51, series: 10, season: 5, number: 1, imported: 0, availability: .comingSoon, released: 200),
                episode(93, series: 20, season: 3, number: 1, imported: 0, availability: .comingSoon, released: 300),
                episode(94, series: 20, season: 3, number: 2, imported: 0, availability: .comingSoon, released: 400)
            ]
        )

        let grouped = feed.collapsingSeasons(groupingSeries: [10])

        #expect(grouped.ready.map(\.id) == ["episode:12", "movie:1", "episode:91", "episode:92"])
        #expect(grouped.ready[0].collapsedEpisodeCount == 1, "only the later episodes of the surfaced season")
        #expect(grouped.ready[0].collapsedSeasonCount == 2)
        #expect(grouped.ready[0].collapsedBadge == "+1E +2S")
        #expect(grouped.ready[0].collapsedDescription == "and 1 more, +2 seasons")
        #expect(grouped.ready[2].collapsedSeasonCount == nil, "other series keep one row per season")

        #expect(grouped.comingSoon.map(\.id) == ["episode:41", "episode:93", "episode:94"])
        #expect(grouped.comingSoon[0].collapsedEpisodeCount == 1, "unaired episodes of a grouped series fold too")
        #expect(grouped.comingSoon[0].collapsedSeasonCount == 1)
        #expect(grouped.comingSoon[0].isAwaitingDownload)

        let ungrouped = feed.collapsingSeasons()
        #expect(ungrouped.ready.map(\.id) == ["episode:21", "episode:12", "movie:1", "episode:31", "episode:91", "episode:92"])
        #expect(ungrouped.ready.allSatisfy { $0.collapsedSeasonCount == nil })
    }

    @Test("A grouped series with one episode per season shows only the season count")
    func groupsSingleEpisodeSeasons() {
        let ready = [
            episode(21, series: 10, season: 2, number: 1, imported: 200),
            episode(11, series: 10, season: 1, number: 1, imported: 100)
        ]

        let grouped = MediaFeedItem.collapsingSeasons(ready, groupingSeries: [10])

        #expect(grouped.map(\.id) == ["episode:11"])
        #expect(grouped[0].collapsedEpisodeCount == nil)
        #expect(grouped[0].collapsedBadge == "+1S")
        #expect(grouped[0].collapsedDescription == "+1 season")
    }

    @Test("Specials never lead a grouped series")
    func groupedSeriesSkipsSpecials() {
        let ready = [
            episode(1, series: 10, season: 0, number: 1, imported: 300),
            episode(21, series: 10, season: 2, number: 4, imported: 200),
            episode(2, series: 10, season: 0, number: 2, imported: 100)
        ]

        let grouped = MediaFeedItem.collapsingSeasons(ready, groupingSeries: [10])

        #expect(grouped.map(\.id) == ["episode:21"])
        #expect(grouped[0].collapsedEpisodeCount == nil)
        #expect(grouped[0].collapsedSeasonCount == 1)
    }
}
