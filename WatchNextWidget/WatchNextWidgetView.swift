import SwiftUI
import WidgetKit
import WatchNextAppearance
import WatchNextCore

struct WatchNextWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetContentMargins) private var systemMargins
    let entry: WatchNextEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if entry.feed.ready.isEmpty && entry.feed.comingSoon.isEmpty {
                HStack {
                    Spacer(minLength: 0)
                    WidgetSectionAccessories(feed: entry.feed)
                        .layoutPriority(1)
                }
                Spacer()
                Label(emptyMessage, systemImage: "play.rectangle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                switch family {
                case .systemSmall:
                    SmallWidgetContent(entry: entry)
                case .systemMedium:
                    MediumWidgetContent(entry: entry)
                default:
                    LargeWidgetContent(entry: entry)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(margins)
        .containerBackground(for: .widget) {
            WidgetBackground(settings: appearance)
        }
        .environment(\.appearance, appearance)
        .environment(\.titleScaleLimit, entry.titleScaleLimit ?? appTitleScaleLimit)
    }

    /// Read once per render from the App Group, where Settings stores it.
    private var appearance: AppearanceSettings {
        AppearanceSettings.load(from: UserDefaults(suiteName: WatchNextConstants.appGroupIdentifier) ?? .standard)
    }

    /// The size Settings chose for every widget that does not set its own.
    private var appTitleScaleLimit: TitleScaleLimit {
        TitleScaleLimit.load(from: UserDefaults(suiteName: WatchNextConstants.appGroupIdentifier) ?? .standard)
    }

    /// The HIG's tighter 11 pt margin above and below where space is scarce,
    /// the system's in large; narrower sides everywhere, since titles need
    /// the width more than the edges do.
    private var margins: EdgeInsets {
        if family == .systemLarge {
            return EdgeInsets(top: systemMargins.top, leading: 11, bottom: systemMargins.bottom, trailing: 11)
        }
        return EdgeInsets(top: 11, leading: 8, bottom: 11, trailing: 8)
    }

    private var emptyMessage: String {
        switch entry.kindFilter {
        case .all: String(localized: .widgetEmptyAllMessage)
        case .movies: String(localized: .widgetEmptyMoviesMessage)
        case .shows: String(localized: .widgetEmptyShowsMessage)
        }
    }
}


/// The widget background follows Settings › Appearance through the App Group.
/// `.background` is the system widget surface when the texture is off; the
/// textured variant mixes into the same fixed base as the app.
private struct WidgetBackground: View {
    let settings: AppearanceSettings

    var body: some View {
        if settings.texture == .off {
            Rectangle().fill(.background)
        } else {
            AppBackground(settings: settings)
        }
    }
}
