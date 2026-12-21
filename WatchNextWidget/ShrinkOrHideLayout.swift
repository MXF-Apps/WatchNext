import SwiftUI

/// Gives its single view the width it is offered as long as that is at least
/// `limit` of the view's ideal width, and no width at all below that. A view
/// left without width keeps its ideal layout, for its height and baseline, and
/// is expected to be clipped by the caller.
struct ShrinkOrHideLayout: Layout {
    let limit: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        let ideal = subview.sizeThatFits(.unspecified)
        if let width = proposal.width, width < smallestWidth(for: ideal) {
            return CGSize(width: 0, height: ideal.height)
        }
        return subview.sizeThatFits(proposal)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        let ideal = subview.sizeThatFits(.unspecified)
        if bounds.width < smallestWidth(for: ideal) {
            subview.place(at: bounds.origin, proposal: .unspecified)
            return
        }
        subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }

    private func smallestWidth(for ideal: CGSize) -> CGFloat {
        (ideal.width * limit).rounded(.up)
    }
}
