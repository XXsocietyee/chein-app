import Foundation
import SwiftUI

/// be-platform client wiring (chengyin BE-PLATFORM-REPORT item 7): the MetricKit buffer goes to
/// `POST api/app/diagnostics` when `appDiagnostics` is on, and analytics batches carry the attribution fields when
/// `platformMetrics` is on. Both flags come from `POST api/config/features`; anything but a literal `true` is off.
/// Kept out of AppSession.swift, which is line-ratcheted.
@MainActor private enum PlatformTelemetryFlagCache {
    static var entry: (key: String, at: Date, flags: LaunchFeatureFlags)?
    static let lifetime: TimeInterval = 600
}

extension AppSession {
    /// The two telemetry flags for the signed-in context, read at most every 10 minutes per account and host.
    func platformTelemetryFlags() async -> LaunchFeatureFlags {
        guard let context = currentRuntimeDependencyContext, let reader = g6FeatureFlagsReader() else { return .allOff }
        let key = "\(context.baseURL.absoluteString)|\(context.session.accountID)|\(context.session.epoch)"
        if let entry = PlatformTelemetryFlagCache.entry, entry.key == key,
           Date().timeIntervalSince(entry.at) < PlatformTelemetryFlagCache.lifetime { return entry.flags }
        guard case .loaded(let flags) = await reader.load(token: g6Token()) else { return .allOff }
        guard let now = currentRuntimeDependencyContext, now == context else { return .allOff }
        PlatformTelemetryFlagCache.entry = (key, Date(), flags)
        return flags
    }

    var platformAppFacts: MetricKitDiagnosticsUpload.AppFacts {
        let info = Bundle.main.infoDictionary ?? [:]
        return .init(shortVersion: info["CFBundleShortVersionString"] as? String, build: info["CFBundleVersion"] as? String,
                     osVersion: MetricKitReporter.osVersion(), deviceModel: MetricKitReporter.deviceModel(),
                     region: regionalConfiguration?.market.rawValue, testBuild: MetricKitReporter.isTestBuild)
    }

    /// Batch attribution for `api/analytics/events/batch`, empty unless `platformMetrics` is on.
    func analyticsBatchAttribution() async -> [String: PlayWireValue] {
        guard await platformTelemetryFlags().isOn("platformMetrics") else { return [:] }
        return AnalyticsEventClient.attribution(platformAppFacts)
    }

    /// Hands the MetricKit buffer an upload pass when the privacy agreement is accepted, a member is signed in, the route
    /// is offered on this host and `appDiagnostics` is on. Otherwise the buffer stays on the device for a later pass.
    func uploadPendingDiagnostics() async {
        // Nothing leaves the device before the privacy agreement is accepted, or after it is withdrawn.
        guard UsageConsentEnvironment.policy.granted,
              let context = currentRuntimeDependencyContext, let token = g6Token(),
              ChinaReviewedRouteCapability.offersFeature("/" + MetricKitDiagnosticsUpload.path, baseURL: context.baseURL),
              await platformTelemetryFlags().isOn(MetricKitDiagnosticsUpload.featureKey),
              currentRuntimeDependencyContext == context, g6Token() == token else { return }
        MetricKitReporter.shared.upload(.init(baseURL: context.baseURL, token: token, facts: platformAppFacts))
    }
}

/// Runs an upload pass when the app comes to the foreground and whenever the signed-in member changes (a crash
/// from before login is sent after login).
struct PlatformDiagnosticsUploadTrigger: ViewModifier {
    @ObservedObject var session: AppSession
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        content.task(id: "\(session.account?.id ?? 0)|\(phase == .active)") {
            guard phase == .active, session.account != nil else { return }
            await session.uploadPendingDiagnostics()
        }
    }
}
