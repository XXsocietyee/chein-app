import SwiftUI

/// What the kit's rows, fields and capsules change at the accessibility text sizes. Below them nothing changes.
enum CheinLargeText {
    /// Side by side; at the accessibility sizes one under the other, from the leading edge.
    static func line<Content: View>(_ size: DynamicTypeSize, alignment: VerticalAlignment = .center, spacing: CGFloat? = nil,
                                    stacked: CGFloat = 4, @ViewBuilder content: () -> Content) -> some View {
        let layout: AnyLayout = size.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: stacked))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        return layout { content() }
    }

    /// A single-line field is a capsule. Grown to the accessibility sizes its round ends would leave the first letters
    /// outside the fill, so there it takes the corners of a multi-line field.
    static func fieldShape(_ size: DynamicTypeSize, multiline: Bool = false) -> AnyShape {
        if multiline || size.isAccessibilitySize {
            return AnyShape(CheinRadius.continuous(CheinRadius.fieldArea))
        }
        return AnyShape(Capsule(style: .continuous))
    }
}

/// The sides of a full-width capsule's title: at the accessibility sizes the title takes several lines and must stay
/// inside the round ends (its ink is the page's own colour outside them).
struct CheinCapsuleInset: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize
    var base: CGFloat = 0

    func body(content: Content) -> some View {
        content.padding(.horizontal, typeSize.isAccessibilitySize ? max(base, CheinFormMetrics.fieldInset) : base)
    }
}
