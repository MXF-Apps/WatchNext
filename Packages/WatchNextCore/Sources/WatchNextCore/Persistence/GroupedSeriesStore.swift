import Foundation
import WatchNextLogging

/// App Group–backed list of the series whose seasons share one widget row.
/// Written by the app, read by the widget.
public actor GroupedSeriesStore {
    private let defaults: UserDefaults
    private let key = "WatchNext.GroupedSeries"
    private let logger: WatchNextLogger

    public init(
        appGroupIdentifier: String = WatchNextConstants.appGroupIdentifier,
        logger: WatchNextLogger = .shared
    ) {
        self.logger = logger
        if let defaults = UserDefaults(suiteName: appGroupIdentifier) {
            self.defaults = defaults
        } else {
            self.defaults = .standard
            logger.warning(
                "App Group \(appGroupIdentifier) is unavailable; grouped series use standard defaults.",
                category: "GroupedSeries"
            )
        }
    }

    public func seriesIDs() -> Set<Int> {
        let stored = defaults.array(forKey: key) as? [Int] ?? []
        return Set(stored)
    }

    public func group(_ sonarrSeriesID: Int) {
        var current = seriesIDs()
        guard current.insert(sonarrSeriesID).inserted else { return }
        save(current)
        logger.info("Grouped series \(sonarrSeriesID) in the widget.", category: "GroupedSeries")
    }

    public func ungroup(_ sonarrSeriesID: Int) {
        var current = seriesIDs()
        guard current.remove(sonarrSeriesID) != nil else { return }
        save(current)
        logger.info("Ungrouped series \(sonarrSeriesID) in the widget.", category: "GroupedSeries")
    }

    /// Forgets every grouped series.
    public func removeAll() {
        defaults.removeObject(forKey: key)
        logger.info("Removed every grouped series.", category: "GroupedSeries")
    }

    private func save(_ seriesIDs: Set<Int>) {
        defaults.set(seriesIDs.sorted(), forKey: key)
    }
}
