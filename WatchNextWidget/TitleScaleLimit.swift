import SwiftUI

/// The smallest size a row title may shrink to before it is cut. Configured
/// per widget via Edit Widget.
enum TitleScaleLimit: Int, CaseIterable {
    case full = 100
    case ninety = 90
    case eighty = 80
    case seventy = 70
    case sixty = 60

    /// What the widget configuration stores, "80%". The Edit Widget sheet
    /// shows it as is for a widget that never changed the option.
    var storedValue: String { "\(rawValue)%" }

    init?(storedValue: String?) {
        guard let storedValue else { return nil }
        let digits = storedValue.filter(\.isNumber)
        guard let percentage = Int(digits) else { return nil }
        self.init(rawValue: percentage)
    }

    var factor: CGFloat { CGFloat(rawValue) / 100 }

    /// "80%", written the way the current locale writes a percentage.
    var title: LocalizedStringResource {
        LocalizedStringResource(stringLiteral: Double(factor).formatted(.percent))
    }
}

extension EnvironmentValues {
    /// How far the rows of this widget may shrink a title that does not fit.
    @Entry var titleScaleLimit: TitleScaleLimit = .full
}
