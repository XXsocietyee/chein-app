import CheinRoute
import Network
import Observation
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Global connectivity state aligned with mini-program `utils/network-status.js`.
/// Presentation + retry/queue notification only: no read or write is gated behind it blindly.
@MainActor @Observable final class NetworkReachability {
    private(set) var isOffline = false
    private(set) var lastConnectedAt: Date? = Date()
    private(set) var stillOfflineAfterRecheck = false
    @ObservationIgnored private var monitor: NWPathMonitor?
    #if DEBUG
    /// `--e2e-force-offline` keeps the banner up on a simulator that still has a network path.
    private var simulateOffline = false
    #endif

    func start() {
        guard monitor == nil else { return }
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status != .unsatisfied
            Task { @MainActor [weak self] in
                guard let self else { return }
                #if DEBUG
                if self.simulateOffline {
                    self.applyConnectivity(online: false)
                    return
                }
                #endif
                self.applyConnectivity(online: online)
            }
        }
        monitor.start(queue: DispatchQueue(label: "chein.reachability"))
        self.monitor = monitor
    }

    func stop() { monitor?.cancel(); monitor = nil }

    @discardableResult
    func recheck() -> Bool {
        #if DEBUG
        // QA-210: 重试连接 never ends a forced-offline run; the banner stays and the retry reports still offline.
        if simulateOffline { applyConnectivity(online: false); stillOfflineAfterRecheck = true; return false }
        #endif
        if let monitor {
            let online = monitor.currentPath.status != .unsatisfied
            applyConnectivity(online: online)
            stillOfflineAfterRecheck = !online
            return online
        }
        stillOfflineAfterRecheck = isOffline
        return !isOffline
    }

    func applyConnectivity(online: Bool) {
        let nextOffline = !online
        SharedNetworkReachabilityState.shared.setOnline(online)
        if online {
            lastConnectedAt = Date()
            stillOfflineAfterRecheck = false
        }
        guard isOffline != nextOffline else { return } // Deduplicate identical emissions (`network-status.js`).
        isOffline = nextOffline
    }

    #if DEBUG
    func setSimulatedOffline(_ offline: Bool) {
        simulateOffline = offline
        applyConnectivity(online: !offline)
    }
    #endif
}

/// "Offline: showing saved content" banner backed by `CYStatusOfflineBanner`.
struct OfflineCapsule: View {
    var cachedAt: Date? = nil
    var stillOffline: Bool = false
    var onRetry: (() -> Void)? = nil

    var body: some View {
        if let onRetry {
            CYStatusOfflineBanner(
                messageKey: "cy.state.offline.banner.title",
                cachedAt: cachedAt,
                stillOffline: stillOffline,
                onRetry: onRetry
            )
            .accessibilityIdentifier("offline.capsule")
        } else {
            Label("offline.capsule", systemImage: "wifi.slash")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYColor.textPrimary)
                .padding(.horizontal, CYSpacing.md).padding(.vertical, CYSpacing.xs)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(CYColor.borderStrong, lineWidth: 1))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("offline.capsule"))
                .accessibilityAddTraits(.isStaticText)
                .accessibilityIdentifier("offline.capsule")
        }
    }
}

extension View {
    /// Shown on the root shells under the navigation bar.
    /// Inset, not overlay: pages lay out below the banner, so it never covers a header, back button or tabs.
    /// QA-227: a navigation stack's bar does not move for an inset outside the stack, so the banner covered the back
    /// button of every page with a system bar (topic, 推荐主题). Each stack now shows it under its own bar
    /// (`cheinTopBanner`); the shell inset stays only while no stack is on screen (pages with their own header).
    func offlineCapsule(_ reachability: NetworkReachability) -> some View {
        modifier(OfflineCapsuleInset(reachability: reachability))
    }
}

struct OfflineCapsuleInset: ViewModifier {
    let reachability: NetworkReachability
    @State private var stackShowsBanner = false

    func body(content: Content) -> some View {
        let offline = reachability.isOffline
        let stillOffline = reachability.stillOfflineAfterRecheck
        let stackBanner: CheinTopBanner? = offline ? CheinTopBanner({ Self.banner(reachability, stillOffline: stillOffline) }) : nil
        return content
            .environment(\.cheinTopBanner, stackBanner)
            .onPreferenceChange(CheinStackShowsTopBanner.self) { stackShowsBanner = $0 }
            .safeAreaInset(edge: .top, spacing: 0) {
                if Self.shellShowsBanner(offline: offline, stackShowsBanner: stackShowsBanner) {
                    Self.banner(reachability, stillOffline: stillOffline)
                }
            }
            .animation(CYMotion.fade, value: offline)
    }

    /// QA-227: the shell draws the banner only when no stack on screen draws it under its bar.
    static func shellShowsBanner(offline: Bool, stackShowsBanner: Bool) -> Bool { offline && !stackShowsBanner }

    static func banner(_ reachability: NetworkReachability, stillOffline: Bool) -> some View {
        // QA-247: the root banner sits over every page and cannot tell whether that page shows cached content;
        // `lastConnectedAt` is when the network was last up, not a cache time. A cache time is shown only by a
        // page that renders cached content (it passes its own `cachedAt`).
        OfflineCapsule(
            cachedAt: nil,
            stillOffline: stillOffline,
            onRetry: { _ = reachability.recheck() }
        )
        .padding(.horizontal, CYSpacing.md)
        .padding(.vertical, CYSpacing.xs)
        .transition(.opacity)
        .accessibilitySortPriority(100)
    }
}
