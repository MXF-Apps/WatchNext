import SwiftUI
import WatchNextAppearance
import WatchNextCore

/// Video quality or relative release time, for comfortable rows.
struct WidgetItemStatus: View {
    @Environment(\.palette) private var palette
    let item: MediaFeedItem
    var font: Font = .caption
    var hintFormat: WidgetHintFormat = .full

    var body: some View {
        if item.availability == .ready {
            // The section already says "ready": the line keeps only what
            // differs from row to row, and disappears when there is nothing.
            if let status = joined(item.qualityDescription) {
                status
                    .font(font)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        } else if item.isAwaitingDownload, let text = item.relativeReleaseText(hintFormat) {
            HStack(spacing: 4) {
                Image(systemName: "magnifyingglass")
                joined(hintFormat == .full ? String(localized: item.kind == .movie ? .mediaReleaseMovieLabel(time: text) : .mediaReleaseEpisodeLabel(time: text)) : text)
            }
            .font(font)
            .fontWeight(.semibold)
            .foregroundStyle(palette.released)
            .lineLimit(1)
            .accessibilityLabel(String(localized: item.kind == .movie ? .mediaReleaseMovieAccessibilityLabel(time: text) : .mediaReleaseEpisodeAccessibilityLabel(time: text)))
        } else if let text = item.relativeReleaseText(hintFormat) {
            joined(text)
                .font(font)
                .foregroundStyle(palette.upcoming)
                .lineLimit(1)
        }
    }

    /// Appends a bold, tinted "and N more" when the row stands in for a whole
    /// season, or the count of a grouped series. Nil when there is neither
    /// text nor count.
    private func joined(_ text: String?) -> Text? {
        let more = collapsedSummary.map { Text($0).bold().foregroundStyle(palette.emphasis) }
        guard let text else { return more }
        guard let more else { return Text(text) }
        return Text(text) + Text(verbatim: " · ") + more
    }

    /// "and 8 more, +3 seasons" spelled out in the large widget only; small
    /// and medium keep the "+8 +3S" badge of their dense rows.
    private var collapsedSummary: String? {
        if hintFormat == .short, item.collapsedSeasonCount != nil {
            return item.collapsedBadge
        }
        return item.collapsedDescription
    }
}

extension MediaFeedItem {
    /// Full: "in 6 days", "in 22 hours", "2 hours ago", or a single larger unit for older releases.
    /// Short labels omit direction and use the magnifier to identify past releases.
    func relativeReleaseText(_ format: WidgetHintFormat, now: Date = .now) -> String? {
        guard let releaseDate else { return nil }
        if let age = ReleaseAge.label(since: releaseDate, now: now, compact: format == .short) {
            return age
        }
        switch format {
        case .full:
            return releaseDate.formatted(
                Date.RelativeFormatStyle(
                    allowedFields: [.day, .hour, .minute],
                    presentation: .numeric,
                    unitsStyle: .wide
                )
            )
        case .short:
            let seconds = abs(releaseDate.timeIntervalSince(now))
            guard seconds >= 30 else { return String(localized: .mediaReleaseNowLabel) }
            let minutes = (seconds / 60).rounded()
            if minutes < 60 { return Duration.seconds(minutes * 60).formatted(.units(allowed: [.minutes], width: .narrow)) }
            let hours = (seconds / 3600).rounded()
            if hours < 24 { return Duration.seconds(hours * 3600).formatted(.units(allowed: [.hours], width: .narrow)) }
            return Duration.seconds((seconds / 86400).rounded() * 86400).formatted(.units(allowed: [.days], width: .narrow))
        }
    }

    /// Full: "S04E20". Short: "E20". Nil for movies.
    func episodeCode(_ format: WidgetHintFormat) -> String? {
        guard kind == .episode else { return nil }
        switch format {
        case .full:
            return shortSubtitle
        case .short:
            if let episodeNumber { return "E\(episodeNumber)" }
            return shortSubtitle?.components(separatedBy: "E").last.map { "E\($0)" }
        }
    }

    /// The episode code without the episode title ("S04E20"), or nil for movies.
    var shortSubtitle: String? {
        guard kind == .episode, let subtitle else { return nil }
        return subtitle.components(separatedBy: " — ").first
    }
}
