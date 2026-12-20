public extension WatchNextFeed {
    /// Folds episodes of the same series and season into their earliest
    /// episode, so a whole imported season takes one row instead of ten.
    ///
    /// People watch a season in order, so the earliest unwatched episode is the
    /// one to surface; the row keeps the group's place in the list (the position
    /// of its first member, i.e. the newest import) and records how many later
    /// episodes it stands in for. Movies and episodes without season data pass
    /// through untouched.
    ///
    /// Ready folds every season. Coming Soon folds only the episodes that have
    /// aired and are still awaiting download: a backlog of six old episodes is
    /// one row with a multiplier, while episodes that have not aired yet keep
    /// one row each, since each has its own date to show. Apply after hiding so
    /// that hiding the surfaced episode reveals the next.
    ///
    /// A series listed in `groupedSeriesIDs` takes a single row per section
    /// instead: every season folds into the next episode to watch, unaired
    /// episodes included, and the row also records how many other seasons it
    /// stands in for.
    func collapsingSeasons(groupingSeries groupedSeriesIDs: Set<Int> = []) -> WatchNextFeed {
        var copy = self
        copy.ready = MediaFeedItem.collapsingSeasons(ready, groupingSeries: groupedSeriesIDs)
        copy.comingSoon = MediaFeedItem.collapsingSeasons(
            comingSoon,
            groupingSeries: groupedSeriesIDs,
            where: \.isAwaitingDownload
        )
        return copy
    }
}

public extension MediaFeedItem {
    /// Aired or released, not yet imported: shown in Coming Soon with a magnifier.
    var isAwaitingDownload: Bool { availability == .awaitingDownload }

    /// "and 4 more" when this row stands in for later episodes, else nil.
    var collapsedEpisodesDescription: String? {
        collapsedEpisodeCount.map { String(localized: "media.season.additionalEpisodes", defaultValue: "and \($0) more", bundle: .module) }
    }

    /// "+2 seasons" when this row stands in for other seasons of its series, else nil.
    var collapsedSeasonsDescription: String? {
        collapsedSeasonCount.map { String(localized: "media.series.additionalSeasons", defaultValue: "+\($0) seasons", bundle: .module) }
    }

    /// Everything this row stands in for: "and 4 more", "+2 seasons" or
    /// "and 4 more, +2 seasons". Nil when nothing is folded.
    var collapsedDescription: String? {
        guard let seasons = collapsedSeasonsDescription else { return collapsedEpisodesDescription }
        guard let episodes = collapsedEpisodesDescription else { return seasons }
        return String(localized: "media.season.additionalEpisodesAndSeasons", defaultValue: "\(episodes), \(seasons)", bundle: .module)
    }

    /// "×5" when this row stands in for later episodes: the total number of
    /// episodes folded into it, so it reads as a multiplier and cannot be
    /// confused with a "+N more" overflow count. Nil when nothing is folded.
    var collapsedEpisodesBadge: String? {
        collapsedEpisodeCount.map { "×\($0 + 1)" }
    }

    /// "+2S" when this row stands in for other seasons of its series, written
    /// like the season letter of an episode code. Nil otherwise.
    var collapsedSeasonsBadge: String? {
        collapsedSeasonCount.map { "+\($0)S" }
    }

    /// "×5", "+2S" or "×5 +2S". Nil when nothing is folded.
    var collapsedBadge: String? {
        let badges = [collapsedEpisodesBadge, collapsedSeasonsBadge].compactMap(\.self)
        if badges.isEmpty { return nil }
        return badges.joined(separator: " ")
    }

    /// The `collapsingSeasons` algorithm for one section; see `WatchNextFeed`.
    /// Only items that satisfy `foldable` take part in a season group; the
    /// others keep their own row, in place. Episodes of a grouped series
    /// always take part, in one group for the whole series.
    static func collapsingSeasons(
        _ items: [MediaFeedItem],
        groupingSeries groupedSeriesIDs: Set<Int> = [],
        where foldable: (MediaFeedItem) -> Bool = { _ in true }
    ) -> [MediaFeedItem] {
        struct FoldKey: Hashable {
            let seriesID: Int
            /// Nil when every season of the series shares the row.
            let season: Int?
        }
        struct Group {
            var representative: MediaFeedItem
            var episodesBySeason: [Int: Int]
        }

        var groups: [FoldKey: Group] = [:]
        var order: [(key: FoldKey?, item: MediaFeedItem)] = []

        for item in items {
            guard
                item.kind == .episode,
                let seriesID = item.sourceIDs.sonarrSeriesID,
                let season = item.seasonNumber,
                item.episodeNumber != nil
            else {
                order.append((nil, item))
                continue
            }
            let isGroupedSeries = groupedSeriesIDs.contains(seriesID)
            guard isGroupedSeries || foldable(item) else {
                order.append((nil, item))
                continue
            }
            let key = FoldKey(seriesID: seriesID, season: isGroupedSeries ? nil : season)
            if var group = groups[key] {
                group.episodesBySeason[season, default: 0] += 1
                if item.watchOrder < group.representative.watchOrder {
                    group.representative = item
                }
                groups[key] = group
            } else {
                groups[key] = Group(representative: item, episodesBySeason: [season: 1])
                order.append((key, item))
            }
        }

        return order.map { entry in
            guard let key = entry.key, let group = groups[key] else { return entry.item }
            var representative = group.representative
            let episodesInSeason = representative.seasonNumber.flatMap { group.episodesBySeason[$0] } ?? 1
            let laterEpisodes = episodesInSeason - 1
            let otherSeasons = group.episodesBySeason.count - 1
            representative.collapsedEpisodeCount = laterEpisodes > 0 ? laterEpisodes : nil
            representative.collapsedSeasonCount = otherSeasons > 0 ? otherSeasons : nil
            return representative
        }
    }

    /// Where the episode sits in watching order: regular seasons first, then
    /// specials (season 0), which are extras rather than the place to start.
    private var watchOrder: (season: Int, episode: Int) {
        let season = seasonNumber ?? .max
        let isSpecials = season == 0
        return (isSpecials ? .max : season, episodeNumber ?? .max)
    }
}
