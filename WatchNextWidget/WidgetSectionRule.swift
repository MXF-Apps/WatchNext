import SwiftUI

/// The hairline of a section title. Draws nothing when it is left with less
/// than `shortestLength`, where it would read as a stray dash.
struct WidgetSectionRule: Shape {
    let shortestLength: CGFloat

    func path(in rect: CGRect) -> Path {
        if rect.width < shortestLength {
            return Path()
        }
        return Path(rect)
    }
}
