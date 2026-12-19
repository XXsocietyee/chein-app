import Foundation

/// Review gates for pages that are built but not yet released. Each flag is ON in Debug (the owner reviews the
/// simulator build) and OFF in Release, so a Release build is unchanged until the flag is flipped on purpose.
public enum CheinFeature {
    /// Native v4 lanes (team, play, event, me, passport) for the owner's 12-19 review.
    public static var v4Review1219: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }
}
