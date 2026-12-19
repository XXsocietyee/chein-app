import Foundation

/// Build-time feature gates for pages that are still in owner review.
///
/// `v4Review1219` (owner 12-19: "complete development of all pages so I can review them together"): every native v4
/// page and state built for that review sits behind this flag. It is ON in Debug (the simulator build the owner reviews)
/// and OFF in Release, so a Release build is unchanged until the owner signs the pages off.
public enum CheinFeature {
    #if DEBUG
    public static let v4Review1219 = true
    #else
    public static let v4Review1219 = false
    #endif
}
