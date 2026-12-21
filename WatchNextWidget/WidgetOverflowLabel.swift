import SwiftUI
import WidgetKit

/// The count of rows a widget section leaves out: "+2 more", or "+2" in the small widget.
struct WidgetOverflowLabel: View {
    @Environment(\.widgetFamily) private var family
    let count: Int

    var body: some View {
        Text(text)
    }

    private var text: String {
        if family == .systemSmall {
            return String(localized: .widgetOverflowCompactLabel(count: count))
        }
        return String(localized: .widgetOverflowLabel(count: count))
    }
}
