import SwiftUI

/// Environment dependency carrying everything needed to summarize, resolve, and
/// present an in-game IM channel without coupling feature screens to `AppSession`.
@MainActor struct InGameChannelHost {
    let reader: any InGameChannelReading
    let messagingReader: any MessagingReading
    let messageSender: @MainActor (Int) -> MessageActionCoordinator?
    let mediaReader: (any SocialMessageMediaReading)?
    let expanded: IMExpandedNavigationContext?
    let viewIdentity: @MainActor () -> String
}

private struct InGameChannelHostKey: EnvironmentKey {
    static let defaultValue: InGameChannelHost? = nil
}

extension EnvironmentValues {
    var inGameChannelHost: InGameChannelHost? {
        get { self[InGameChannelHostKey.self] }
        set { self[InGameChannelHostKey.self] = newValue }
    }
}

extension AppSession {
    /// TEST uses the existing history lease and sender. No new send authority is granted.
    var inGameChannelReader: InGameChannelReader {
        #if DEBUG
        let history = messagingReader
        if TestHostOnlyRouteAdmission.testHostActive, history.isConfigured,
           let api = regionalConfiguration?.apiConfiguration,
           let captured = currentIMSafetySession, history.identity == captured.identity {
            let service = InGameChannelService(configuration: api, transport: runtimeHTTPTransport,
                enabledPaths: [InGameChannelService.resolvePath, InGameChannelService.summaryPath])
            return InGameChannelReader(service: service, session: { [weak self] in
                guard TestHostOnlyRouteAdmission.testHostActive, history.isConfigured,
                      history.identity == captured.identity, self?.currentIMSafetySession == captured else { return nil }
                return captured
            })
        }
        #endif
        return InGameChannelReader(service: nil, session: { nil })
    }

    /// Host bundle injected into Activity, Play, Roam, and City game screens.
    var inGameChannelHost: InGameChannelHost {
        InGameChannelHost(
            reader: inGameChannelReader,
            messagingReader: messagingReader,
            messageSender: { [weak self] conversationID in self?.messageSender(for: conversationID) },
            mediaReader: socialMessageMediaReader,
            expanded: imExpandedNavigation,
            viewIdentity: { [weak self] in self?.messagingViewIdentity ?? "signed-out" }
        )
    }
}
