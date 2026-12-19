import Foundation

/// Build-time review gates for native pages that are not released yet.
///
/// Every gate is ON in Debug (the owner reviews in the Debug simulator build) and OFF in Release,
/// so a Release build is unchanged until a gate is removed.
public enum CheinFeature {
    /// Native v4 lanes for the owner review of 12-19 (handoff/NATIVE-V4-BRIEFS.md):
    /// team, play, event + appeals, me / settings / invoices / minors, passport.
    public static var v4Review1219: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }
}
