import Foundation

/// Review gates for native pages that are built but still under owner review.
/// Each flag is ON in Debug (the owner reviews in the Debug simulator build) and OFF in Release,
/// so a Release build stays exactly as it was until the owner signs a page off.
public enum CheinFeature {
    /// Owner 12-19 review build (handoff/NATIVE-V4-BRIEFS.md): every v4 lane's new pages and states.
    public static var v4Review1219: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }
}
