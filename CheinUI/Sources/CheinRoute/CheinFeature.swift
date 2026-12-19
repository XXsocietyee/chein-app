import Foundation

/// Build-time feature gates for native pages under owner review.
public enum CheinFeature {
    /// Native v4 pages and states for the owner's 12-19 review (handoff/NATIVE-V4-BRIEFS.md).
    /// On in Debug (simulator review builds), off in Release, so Release keeps the current pages.
    public static var v4Review1219: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }
}
