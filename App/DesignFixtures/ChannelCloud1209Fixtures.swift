#if DEBUG
import SwiftUI
import Foundation

/// cloud-1209 channels lane: Debug-only screens for zh/en screenshots of the channel tools.
/// Synthetic data, no network: each screen talks to an in-memory dispatcher shaped like the Core contract tests.
///
/// `--design-fixture channel-notifications`          global channel notification settings (two channel overrides)
/// `--design-fixture channel-notifications-channel`  one channel's notification settings
/// `--design-fixture channel-management`             a club's channel directory as its host sees it
/// The channel list and conversation already have `d4-channels` / `d4-channel-chat` (App/DesignFixtures/D4Fixtures.swift).
@MainActor enum ChannelCloud1209Fixtures {
    static func make(_ name: String) -> AnyView {
        switch name {
        case "channel-notifications": return AnyView(ChannelNotificationFixtureScreen(channelScope: false))
        case "channel-notifications-channel": return AnyView(ChannelNotificationFixtureScreen(channelScope: true))
        case "channel-management": return AnyView(ChannelManagementFixtureScreen())
        default: return AnyView(Text(verbatim: "Unknown fixture \(name)"))
        }
    }

    /// Fixture data follows the UI language, like `D4ChannelsHost`.
    static func tt(_ en: String, _ zh: String) -> String {
        Locale.preferredLanguages.first?.hasPrefix("zh") == true ? zh : en
    }

    static let base = URL(string: "https://example.com")!

    static func envelope(_ data: Any) throws -> (Data, Int) {
        (try JSONSerialization.data(withJSONObject: ["code": 200, "data": data]), 200)
    }
}

// MARK: - Notifications

@MainActor private struct ChannelNotificationFixtureScreen: View {
    let channelScope: Bool
    private let harness: ChannelNotificationFixtureHarness?
    @State private var model: NativeChannelNotificationCoordinator?
    @State private var permission = NativeNotificationPermissionState(provider: NativeNotificationPermissionAdapter())

    init(channelScope: Bool) {
        self.channelScope = channelScope
        let harness = try? ChannelNotificationFixtureHarness()
        self.harness = harness
        let scope: NativeChannelNotificationScope? = channelScope ? harness?.channel : nil
        _model = State(initialValue: try? harness?.flow(scope: scope))
    }

    var body: some View {
        NavigationStack {
            if let model, let harness {
                if channelScope {
                    NativeChannelNotificationConversationView(model: model, permission: permission)
                } else {
                    NativeChannelNotificationGlobalView(model: model, permission: permission,
                                                        makeConversation: { try? harness.flow(scope: $0) })
                }
            } else {
                Text(verbatim: "Fixture unavailable")
            }
        }
        .themeDomain(.player)
        .cyFixtureAppearance(.dark)
    }
}

@MainActor private final class ChannelNotificationFixtureHarness {
    let channel: NativeChannelNotificationScope
    private let storage = ChannelNotificationFixtureStorage()
    private let authorizer: ChannelNotificationFixtureAuthorizer
    private let dispatcher = ChannelNotificationFixtureDispatcher()
    private let journal: NativeChannelNotificationJournal
    private let service: NativeChannelNotificationService

    init() throws {
        let session = try PlayExperienceSession(accountID: 11, epoch: 1, namespace: "CN:channel-notification-fixture", token: "fixture-token")
        let context = RuntimeDependencyContext(market: .china, baseURL: ChannelCloud1209Fixtures.base, role: "player", session: session)
        channel = try NativeChannelNotificationScope(type: 1, value: "9012")
        authorizer = ChannelNotificationFixtureAuthorizer(context: context)
        journal = NativeChannelNotificationJournal(storage: storage, owner: .init(context: context))
        service = NativeChannelNotificationService(authority: try .init(context: context, source: authorizer), transport: dispatcher)
    }

    func flow(scope: NativeChannelNotificationScope?) throws -> NativeChannelNotificationCoordinator {
        try .init(client: service, journal: journal, scope: scope)
    }
}

@MainActor private final class ChannelNotificationFixtureStorage: NativeChannelNotificationStorage {
    var rows: [String: Data] = [:]
    func read(_ key: String) throws -> Data? { rows[key] }
    func write(_ data: Data, key: String) throws { rows[key] = data }
    func remove(_ key: String) throws { rows.removeValue(forKey: key) }
}

@MainActor private final class ChannelNotificationFixtureAuthorizer: NativeChannelNotificationAuthorizing {
    let currentContext: RuntimeDependencyContext?
    var authorizationVersion: UUID? = UUID()
    let revision = UUID()
    init(context: RuntimeDependencyContext) { currentContext = context }
    func retireAuthorization(context: RuntimeDependencyContext, authorizationVersion: UUID) {
        if self.authorizationVersion == authorizationVersion { self.authorizationVersion = nil }
    }
    func authorizationRevision(for operation: NativeChannelNotificationOperation, scope: NativeChannelNotificationScope?) -> UUID? {
        authorizationVersion == nil ? nil : revision
    }
}

/// Reads answer with two channel overrides and an unread summary; writes are refused like an offline network.
@MainActor private final class ChannelNotificationFixtureDispatcher: NativeChannelNotificationDispatching {
    func send(_ request: URLRequest, fence: NativeChannelNotificationDispatchFence) async throws -> (Data, Int) {
        guard fence.isCurrent, request.httpMethod != "POST" else { throw URLError(.notConnectedToInternet) }
        let path = request.url?.path ?? ""
        if path.hasSuffix("unread-summary") {
            let summary: [String: Any] = ["total": 7, "mention_count": 2, "has_mention": 1,
                                          "by_tab": ["dm": 1, "sys": 0, "channel": 6] as [String: Int]]
            return try ChannelCloud1209Fixtures.envelope(summary)
        }
        if path.contains("notification-requests") { throw URLError(.notConnectedToInternet) }
        let rows: [[String: Any]] = [Self.row(id: "9012", level: 2, muted: false), Self.row(id: "9013", level: 3, muted: true)]
        let directory: [String: Any] = ["list": rows, "defaults": ["level": 1, "effective_level": 1] as [String: Int],
                                        "server_time": "2026-12-09T12:30:00.000000Z"]
        return try ChannelCloud1209Fixtures.envelope(directory)
    }

    private static func row(id: String, level: Int, muted: Bool) -> [String: Any] {
        ["scope_type": 1, "scope_id": id, "level": level, "version": 1, "permanent_muted": muted,
         "muted_until": NSNull(), "quiet_start": NSNull(), "quiet_end": NSNull(), "quiet_tz": NSNull(),
         "suppress_broadcast": false, "suppress_team_status": false, "show_preview": NSNull(), "effective_level": level,
         "effective": ["level": level, "muted": muted, "permanent_muted": muted, "quiet": false,
                       "suppress_broadcast": false, "suppress_team_status": false, "show_preview": true] as [String: Any]]
    }
}

// MARK: - Management

@MainActor private struct ChannelManagementFixtureScreen: View {
    private let harness: ChannelManagementFixtureHarness?
    @State private var model: NativeChannelManagementCoordinator?

    init() {
        let harness = try? ChannelManagementFixtureHarness()
        self.harness = harness
        _model = State(initialValue: try? harness?.coordinator())
    }

    var body: some View {
        NavigationStack {
            if let model {
                NativeChannelManagementDirectoryView(model: model, spaceName: ChannelCloud1209Fixtures.tt("Weekend Walkers", "周末漫游俱乐部"))
            } else {
                Text(verbatim: "Fixture unavailable")
            }
        }
        .themeDomain(.player)
        .cyFixtureAppearance(.dark)
    }
}

@MainActor private final class ChannelManagementFixtureHarness {
    private let context: RuntimeDependencyContext
    private let scope: NativeChannelManagementScope
    private let approval: NativeChannelManagementApproval
    private let transport = ChannelManagementFixtureTransport()
    private let storage = ChannelManagementFixtureStorage()

    init() throws {
        let session = try PlayExperienceSession(accountID: 11, epoch: 1, namespace: "CN:channel-management-fixture", token: "fixture-token")
        context = RuntimeDependencyContext(market: .china, baseURL: ChannelCloud1209Fixtures.base, role: "player", session: session)
        scope = try NativeChannelManagementScope(guildKind: 1, guildID: NativeChannelManagementID("42"))
        approval = try NativeChannelManagementApproval(context: context, viewerRevision: 2, scope: scope,
            operations: [.directory, .detail, .managementInventory, .metadataCommand, .metadataReceipt, .permissionsRead, .governanceReceipt],
            expiresAt: Date().addingTimeInterval(24 * 60 * 60))
    }

    func coordinator() throws -> NativeChannelManagementCoordinator {
        let context = context, approval = approval
        let service = try NativeChannelManagementHTTPService(context: context, viewerRevision: 2, scope: scope,
            configuration: try APIConfiguration(baseURL: ChannelCloud1209Fixtures.base), transport: transport,
            current: { context }, viewer: { 2 }, selectedApproval: { approval })
        let journal = NativeChannelManagementJournal(owner: service.owner, scope: service.scope, storage: storage)
        return try NativeChannelManagementCoordinator(service: service, journal: journal)
    }
}

@MainActor private final class ChannelManagementFixtureStorage: ProjectEditDataStorage {
    var values: [String: Data] = [:]
    func read(_ key: String) throws -> Data? { values[key] }
    func write(_ data: Data, key: String) throws { values[key] = data }
    func remove(_ key: String) throws { values[key] = nil }
}

/// Answers the directory read with two categories and three channels; every other call fails like a dropped request.
@MainActor private final class ChannelManagementFixtureTransport: NativeChannelManagementDispatching {
    func send(_ request: URLRequest, fence: NativeChannelManagementDispatchFence) async throws -> (Data, Int) {
        guard fence.isCurrent else { throw NativeChannelManagementError.changedIdentity }
        guard request.httpMethod == "GET", request.url?.path == "/api/guilds/1/42/channels" else {
            throw NativeChannelManagementError.outcomeUnknown
        }
        let tt = ChannelCloud1209Fixtures.tt
        let announcements: [String: Any] = [
            "category": ["id": "100", "name": tt("Announcements", "公告"), "kind": 0] as [String: Any],
            "channels": [Self.channel(id: "9011", name: tt("club-news", "俱乐部动态"), kind: 2, parent: "100", position: 0)],
        ]
        let community: [String: Any] = [
            "category": ["id": "200", "name": tt("Community", "社区"), "kind": 0] as [String: Any],
            "channels": [Self.channel(id: "9012", name: tt("weekend-walks", "周末徒步"), kind: 1, parent: "200", position: 0),
                         Self.channel(id: "9013", name: tt("photo-spots", "拍照点位"), kind: 1, parent: "200", position: 1)],
        ]
        let directory: [String: Any] = ["guild_kind": 1, "guild_id": "42", "groups": [announcements, community],
                                        "ungrouped": [] as [[String: Any]]]
        return try ChannelCloud1209Fixtures.envelope(directory)
    }

    private static func channel(id: String, name: String, kind: Int, parent: String, position: Int) -> [String: Any] {
        ["id": id, "guild_kind": 1, "guild_id": "42", "parent_id": parent, "kind": kind, "name": name,
         "topic": ChannelCloud1209Fixtures.tt("Plans, photos and meet-ups", "路线、照片和集合安排"), "position": position,
         "is_default": position == 0 && kind == 2 ? 1 : 0, "status": 0, "version": "5", "perm_version": "8", "visibility": 1,
         "slowmode_sec": 0, "archive_reason": NSNull(),
         "my_permissions_list": ["VIEW_CHANNEL", "READ_HISTORY", "MANAGE_CHANNEL", "MANAGE_ROLE"] as [String]]
    }
}
#endif
