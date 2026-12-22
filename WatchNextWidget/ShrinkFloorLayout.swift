import SwiftUI

/// Lets its single view shrink down to `limit` of its ideal width and never
/// reports a smaller one, so a stack running short of width takes it from
/// its other views instead of cutting this one.
struct ShrinkFloorLayout: Layout {
    let limit: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        let ideal = subview.sizeThatFits(.unspecified)
        guard let width = proposal.width else { return ideal }
        let smallestWidth = (ideal.width * limit).rounded(.up)
        let offered = ProposedViewSize(width: max(width, smallestWidth), height: proposal.height)
        return subview.sizeThatFits(offered)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
