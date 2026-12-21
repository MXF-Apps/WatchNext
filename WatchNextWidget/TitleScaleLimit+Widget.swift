import AppIntents
import SwiftUI
import WatchNextAppearance

extension TitleScaleLimit {
    /// Stored by a widget that follows the app's settings. Edit Widget shows
    /// it as is for a widget that never changed the option.
    static let automaticStoredValue = "Auto"

    /// What the widget configuration stores for an explicit size, "80%".
    var storedValue: String { "\(rawValue)%" }

    /// Nil for the automatic choice and for a value this version does not know.
    init?(storedValue: String?) {
        guard let storedValue else { return nil }
        let digits = storedValue.filter(\.isNumber)
        guard let percentage = Int(digits) else { return nil }
        self.init(rawValue: percentage)
    }

    var title: LocalizedStringResource {
        LocalizedStringResource(stringLiteral: percentText)
    }
}

extension EnvironmentValues {
    /// How far the rows of this widget may shrink a title that does not fit.
    @Entry var titleScaleLimit: TitleScaleLimit = .default
}
