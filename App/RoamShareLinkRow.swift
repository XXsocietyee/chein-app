import SwiftUI

/// RSESS-2: the share composer publishes the footprint snapshot so the shared link opens this walk
/// (`subpackageRoam/session?shareToken=`). Failed → 重试; no reviewed publisher → the dormant line as before.
@MainActor struct RoamShareLinkRow: View {
    let record: RoamHistoryRecord
    let includeRoute: Bool
    let routeName: String?
    @Environment(\.roamShareSnapshotPublisher) private var makePublisher
    @Environment(\.socialRoamCapabilities) private var capabilities
    @State private var reason: RoamShareLinkReason?
    @State private var publishing = false

    var body: some View {
        Group {
            if let publisher = makePublisher?() {
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    switch reason {
                    case .ready(let token)?:
                        if let url = RoamShareSnapshotPublisher.link(token: token) {
                            ShareLink(item: url) { Label("roam.shareLink.send", systemImage: "link") }
                                .frame(minHeight: 44)
                                .accessibilityIdentifier("roam.shareLink.send")
                        }
                        Text("roam.shareLink.ready").cyText(.meta).foregroundStyle(.secondary)
                    case .failed?:
                        CYSectionFailure {
                            Text("roam.shareLink.failed")
                        } actions: {
                            Button("action.retry") { Task { await publish(publisher) } }
                                .accessibilityIdentifier("roam.shareLink.retry")
                        }
                    case .unavailable?:
                        RoamShareLinkDormantNotice()
                    case nil:
                        ProgressView { Text("roam.shareLink.publishing") }.accessibilityIdentifier("roam.shareLink.publishing")
                    }
                }
                // MP: every open republishes with the current clipping; a route toggle changes the snapshot.
                .task(id: PublishKey(ts: record.ts, includeRoute: includeRoute)) { await publish(publisher) }
            } else {
                RoamShareLinkDormantNotice()
            }
        }
        .accessibilityIdentifier("roam.shareLink")
    }
    private struct PublishKey: Hashable { let ts: Int64; let includeRoute: Bool }
    private func publish(_ publisher: RoamShareSnapshotPublisher) async {
        guard !publishing else { return }
        guard record.serverSessionID != nil else { reason = .unavailable; return }
        publishing = true; reason = nil
        defer { publishing = false }
        // A failed 停止分享 is retried first; while it still fails no new link is made (shows the failed row).
        let result = await RoamShareRevokeFirst.publish(capabilities) {
            // Same trim rule as 分享这次漫游 at its default (both ends, places in a cut end without coordinates).
            await publisher.publish(record, includeRoute: includeRoute, routeName: routeName, trimPercent: RoamWalkShareTrim.defaultPercent)
        }
        guard !Task.isCancelled else { return }
        reason = result
    }
}

/// ui-1 walk-share (review on #700): every caller that makes a share link goes through Core
/// `RoamWalkShareFlow.publishAfterPendingRevoke` — a pending revoke (`RoamShareRevokePending`, per account) is
/// retried first, and no new link is made until it worked.
extension SocialRoamCapabilities {
    func walkShareFlow(publish: @escaping (_ trimPercent: Int) async -> RoamShareLinkReason = { _ in .unavailable }) -> RoamWalkShareFlow {
        let accountID = self.accountID, client = self.client
        return RoamWalkShareFlow(
            isPending: { UserDefaults.standard.bool(forKey: RoamShareRevokePending.key(accountID)) },
            setPending: { RoamShareRevokePending.mark($0, accountID: accountID) },
            revoke: { await RoamPlayerExtrasService(client: client).revokeShareSnapshots() },
            publish: publish)
    }
}

enum RoamShareRevokeFirst {
    /// The older share rows (fixed clip). No capabilities (no account to check the mark against) → no link.
    @MainActor static func publish(_ capabilities: SocialRoamCapabilities?,
                                   _ makeLink: () async -> RoamShareLinkReason) async -> RoamShareLinkReason {
        guard let capabilities else { return .failed }
        switch await capabilities.walkShareFlow().publishAfterPendingRevoke(makeLink) {
        case .link(let token): return .ready(token)
        case .imageOnly, .revokeStillPending, .failed: return .failed
        }
    }
}

private struct RoamShareSnapshotPublisherKey: EnvironmentKey {
    static let defaultValue: (@MainActor () -> RoamShareSnapshotPublisher?)? = nil
}
extension EnvironmentValues {
    var roamShareSnapshotPublisher: (@MainActor () -> RoamShareSnapshotPublisher?)? {
        get { self[RoamShareSnapshotPublisherKey.self] }
        set { self[RoamShareSnapshotPublisherKey.self] = newValue }
    }
}

extension AppSession {
    /// The publish is a write: it needs the reviewed roam live-write approval for this exact path and account.
    func makeRoamShareSnapshotPublisher() -> RoamShareSnapshotPublisher? {
        guard let context = currentRuntimeDependencyContext,
              let configuration = regionalConfiguration?.apiConfiguration,
              let approval = composition.roamLiveWriteApproval(context),
              approval.allows(configuration: configuration, namespace: context.session.namespace,
                  accountID: context.session.accountID, path: RoamShareSnapshotPublisher.path),
              let wire = compositionTransport.makeRoamLiveWriteTransport() else { return nil }
        let accountID = context.session.accountID
        return RoamShareSnapshotPublisher(configuration: configuration, transport: wire, token: { [weak self] in
            guard let self, self.currentRuntimeDependencyContext?.session.accountID == accountID else { return nil }
            return self.token
        })
    }
}
