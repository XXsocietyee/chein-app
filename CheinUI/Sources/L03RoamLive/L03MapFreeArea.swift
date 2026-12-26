import SwiftUI

/// The part of a map that no control covers (K4, review of the batch 25 pictures): the top bar and chips, the button
/// column at the trailing edge, the bottom card. One helper for the drawn map (`L03Map`: pins and names stay clear of
/// it) and for the live MapKit map (`L03WalkMapScene.free` becomes the map's safe-area padding, so the first camera,
/// "all pins" and a selected pin land inside it and Apple's own labels keep clear). When the player moves the map,
/// pins may pass under the controls; that is normal. The button column keeps nothing written behind it.
public struct L03MapFreeArea: Equatable, Sendable {
    /// Covered at the top: bar and chips.
    public var top: CGFloat
    /// Covered at the bottom: the card or dock.
    public var bottom: CGFloat
    /// The button column at the trailing edge: its width (0 = none) and where it starts and ends, from the top.
    public var railWidth: CGFloat
    public var railTop: CGFloat
    public var railBottom: CGFloat

    public init(top: CGFloat, bottom: CGFloat, railWidth: CGFloat = 0, railTop: CGFloat = 0, railBottom: CGFloat = 0) {
        self.top = top
        self.bottom = bottom
        self.railWidth = railWidth
        self.railTop = railTop
        self.railBottom = railBottom
    }

    /// As MapKit safe-area padding.
    public var insets: EdgeInsets { EdgeInsets(top: top, leading: 0, bottom: bottom, trailing: railWidth) }

    /// A name centred over a pin at `point` (half its width `half`) would lie under the button column.
    func nameUnderRail(_ point: CGPoint, half: CGFloat, width: CGFloat) -> Bool {
        guard railWidth > 0 else { return false }
        let band: CGFloat = 24
        return point.y >= railTop - band && point.y <= railBottom + band && point.x + half > width - railWidth
    }

    /// roam-map (`RoamMapView`), in screen points from the top (the drawn map ignores the safe area): status bar, bar
    /// and chips down to 158; the side column from 260 (198 below the 62 pt inset), 4 buttons, 64 wide with its
    /// margin; the dock card about 250 above the bottom edge.
    static let roamMap = L03MapFreeArea(top: 158, bottom: 250, railWidth: 64, railTop: 260, railBottom: 480)

    /// The live walk (`L03WalkLivePage`), beyond the system safe area: back / places / layers row, the three figures
    /// and the list chip down to 164; the dock at the bottom; the side column from 138, four buttons.
    public static let walk = L03MapFreeArea(top: 164, bottom: 170, railWidth: 64, railTop: 138, railBottom: 344)

    /// roam-map on the real map, beyond the system safe area: the same controls as `roamMap`.
    public static let cityMap = L03MapFreeArea(top: 96, bottom: 250, railWidth: 64, railTop: 198, railBottom: 310)

    /// A map card with nothing over it (roam-start 220 pt, the results 330 pt).
    public static let card = L03MapFreeArea(top: 12, bottom: 12)
}
