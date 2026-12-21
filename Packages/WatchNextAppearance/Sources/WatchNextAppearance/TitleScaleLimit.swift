import Foundation

/// The smallest size a widget row title may shrink to before it is cut.
/// Chosen in the app's settings for every widget, and per widget via Edit
/// Widget.
public enum TitleScaleLimit: Int, CaseIterable, Identifiable, Sendable {
    case full = 100
    case ninety = 90
    case eighty = 80
    case seventy = 70
    case sixty = 60

    public var id: Self { self }

    public var factor: CGFloat { CGFloat(rawValue) / 100 }

    /// "80%", written the way the current locale writes a percentage.
    public var percentText: String { Double(factor).formatted(.percent) }

    public static let `default` = TitleScaleLimit.full

    /// Holds the percentage, in the App Group defaults so widgets read what the app saved.
    public static let storageKey = "WatchNext.Appearance.widgetTitleScaleLimit"

    /// Reads the app-wide choice; a missing or unknown value falls back to the default.
    public static func load(from defaults: UserDefaults) -> TitleScaleLimit {
        TitleScaleLimit(rawValue: defaults.integer(forKey: storageKey)) ?? .default
    }
}
