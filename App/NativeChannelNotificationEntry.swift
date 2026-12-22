import SwiftUI

/// The session host retains one factory and one protected account journal owner.
/// Construction performs no network operation and creates no authority grant.
@MainActor struct NativeChannelNotificationEntry: View {
    @Environment(\.locale) private var locale
    private func n(_ key: String) -> String { NativeChannelNotificationPresentation.localized("notification." + key, locale: locale) }
    let permission: NativeNotificationPermissionState
    let makeFlow: (NativeChannelNotificationScope?) -> NativeChannelNotificationCoordinator?
    /// `api/im/notify-pref` has no backend controller yet; the entry stays hidden until it is live.
    static var preferencesLive: Bool { ChinaReviewedRouteCapability.mark(for: "api/im/notify-pref") == .liveInProduction }
    var body: some View {
        if Self.preferencesLive {
            NavigationLink {
                NativeChannelNotificationGlobalDestination(permission: permission, makeFlow: makeFlow)
            } label: { Label { Text("notification.global.title", tableName: "NativeChannelNotification") } icon: { Image(systemName: "bell") } }
            .accessibilityIdentifier("notification.settings.entry")
        }
    }
}

@MainActor struct NativeChannelNotificationDestination: View {
    @Environment(\.locale) private var locale
    private func n(_ key: String) -> String { NativeChannelNotificationPresentation.localized("notification." + key, locale: locale) }
    let scope: NativeChannelNotificationScope
    let permission: NativeNotificationPermissionState
    let makeFlow: (NativeChannelNotificationScope) -> NativeChannelNotificationCoordinator?
    @State private var model: NativeChannelNotificationCoordinator?
    @State private var attempted = false
    var body: some View {
        Group {
            if let model { NativeChannelNotificationConversationView(model: model, permission: permission) }
            else if attempted { RouteUnavailableState(identifier: "channel.notify.unavailable", title: Text(verbatim: NativeChannelNotificationCopy.text("entry.unavailable", locale: locale))) }
            else { CYSkeleton(variant: .row, labelText: Text(verbatim: NativeChannelNotificationCopy.text("state.loading", locale: locale))) }
        }.task { if !attempted { model = makeFlow(scope); attempted = true } }
    }
}
@MainActor private struct NativeChannelNotificationGlobalDestination: View {
    @Environment(\.locale) private var locale
    private func n(_ key: String) -> String { NativeChannelNotificationPresentation.localized("notification." + key, locale: locale) }
    let permission: NativeNotificationPermissionState
    let makeFlow: (NativeChannelNotificationScope?) -> NativeChannelNotificationCoordinator?
    @State private var model: NativeChannelNotificationCoordinator?
    @State private var attempted = false
    var body: some View {
        Group {
            if let model { NativeChannelNotificationGlobalView(model: model, permission: permission, makeConversation: { makeFlow($0) }) }
            else if attempted { RouteUnavailableState(identifier: "channel.notify.unavailable", title: Text(verbatim: NativeChannelNotificationCopy.text("entry.unavailable", locale: locale))) }
            else { CYSkeleton(variant: .row, labelText: Text(verbatim: NativeChannelNotificationCopy.text("state.loading", locale: locale))) }
        }.task { if !attempted { model = makeFlow(nil); attempted = true } }
    }
}
