import Foundation

/// The share funnel steps CheinUI can see. The host app turns them into analytics events (no PII: kinds, public
/// ids and channel names only) and drops them while the `shareLinks` flag is off.
public enum CheinShareFunnelEvent: Equatable, Sendable {
    /// A share link left the app. `channel` is the share-sheet activity (`com.apple.UIKit.activity.Message`) or
    /// `copy_link`.
    case shareCreated(CheinShareTarget, channel: String)
    /// A page opened from a share link was shown by the frame.
    case detailVisible(page: String, id: Int?, entryChannel: String)
    /// A live play session became active for this topic or activity.
    case runStarted(topicID: Int?, activityID: Int?)
}

public enum CheinShareFunnel {
    /// Installed by the host app on the main actor; nil reports nothing.
    public static var sink: ((CheinShareFunnelEvent) -> Void)?

    public static func report(_ event: CheinShareFunnelEvent) { sink?(event) }
}
