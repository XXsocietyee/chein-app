import SwiftUI

struct ClubNotificationAudienceOption: Identifiable, Equatable {
    let id: String
    let enabled: Bool
    let needsActivity: Bool
    let count: Int?
}

@MainActor final class ClubNotificationAudienceReadModel: ObservableObject {
    struct Context: Hashable { let read: ClubGovernanceReadContext; let namespace: String }
    struct Permit: Equatable { let context: Context; let visibility: UUID }
    static let audienceIDs = ["ALL_MEMBERS", "ADMINS", "REGISTERED", "WAITLIST", "NO_SHOW", "INACTIVE"]
    static let eventAudienceIDs: Set<String> = ["REGISTERED", "WAITLIST", "NO_SHOW"]
    @Published private(set) var options: [ClubNotificationAudienceOption]?
    @Published private(set) var loading = false
    @Published private(set) var failure: ClubGovernanceFailure?
    @Published private(set) var countsUnavailable = false
    private var bound: Context?
    private var loaded: Context?
    private var visibility: UUID?
    private var generation = UUID()
    private(set) var snapshotID = UUID()

    static func context(scope: ClubGovernanceScope, identity: ClubReadIdentity?, access: any ClubGovernanceAccess) -> Context {
        .init(read: .init(operation: .audienceCounts, scope: scope, identity: identity, viewerRevision: 0,
                         authorizationGeneration: access.authorizationGeneration, accessIdentity: ObjectIdentifier(access)),
              namespace: access.storageNamespace)
    }
    func bind(_ context: Context) {
        guard bound != context else { return }
        bound = context; visibility = nil; generation = UUID()
    }
    func activate(_ context: Context) -> Permit? {
        guard bound == context, !Task.isCancelled else { return nil }
        if visibility == nil { clear(); visibility = UUID() }
        return permit(in: context)
    }
    func permit(in context: Context) -> Permit? {
        guard bound == context, let visibility else { return nil }
        return .init(context: context, visibility: visibility)
    }
    private func accepts(_ permit: Permit) -> Bool { bound == permit.context && visibility == permit.visibility }
    private func live(_ context: Context, access: any ClubGovernanceAccess) -> Bool {
        let read = context.read
        return read.operation == .audienceCounts && (read.scope.clubID ?? 0) > 0 &&
            (read.scope.activityID.map { $0 > 0 } ?? true) && read.identity?.isSignedIn == true &&
            access.isConfigured && read.identity == access.identity && read.authorizationGeneration == access.authorizationGeneration &&
            read.accessIdentity == ObjectIdentifier(access) && context.namespace == access.storageNamespace
    }
    func accepted(_ context: Context, access: any ClubGovernanceAccess) -> [ClubNotificationAudienceOption]? {
        guard permit(in: context) != nil, loaded == context, !loading, live(context, access: access) else { return nil }
        return options
    }
    func canSelect(_ id: String, snapshotID: UUID, permit: Permit, access: any ClubGovernanceAccess) -> Bool {
        accepts(permit) && self.snapshotID == snapshotID &&
            accepted(permit.context, access: access)?.contains(where: { $0.id == id && $0.enabled }) == true
    }
    func canPrepare(_ id: String, context: Context, access: any ClubGovernanceAccess) -> Bool {
        accepted(context, access: access)?.contains(where: { $0.id == id && $0.enabled }) == true
    }
    func leave(_ context: Context) {
        guard bound == context else { return }
        visibility = nil; clear()
    }
    private func clear() {
        generation = UUID(); snapshotID = UUID(); loaded = nil; options = nil
        loading = false; failure = nil; countsUnavailable = false
    }
    static func project(_ snapshot: ClubGovernanceSnapshot, operation: ClubGovernanceRead,
                        scope: ClubGovernanceScope) throws -> [ClubNotificationAudienceOption] {
        guard snapshot.operation == operation, snapshot.scope == scope,
              let permissions = snapshot.permissions else { throw ClubGovernanceFailure.targetChanged }
        let clubAllowed = permissions.allows("club:notify:send", scope: scope)
        let eventAllowed = (scope.activityID ?? 0) > 0 && permissions.allows("club:event:operate", scope: scope)
        guard clubAllowed || eventAllowed else { throw ClubGovernanceFailure.forbidden }
        if operation == .audienceCounts, snapshot.value["counts"].object == nil { throw ClubGovernanceFailure.malformed }
        return audienceIDs.map { id in
            let eventOnly = eventAudienceIDs.contains(id)
            let enabled = eventOnly ? eventAllowed : clubAllowed
            let count: Int?
            if operation == .audienceCounts, enabled, case .integer(let value) = snapshot.value["counts"][id], value >= 0 {
                count = value
            } else { count = nil }
            return .init(id: id, enabled: enabled, needsActivity: eventOnly && scope.activityID == nil, count: count)
        }
    }
    func load(_ permit: Permit, access: any ClubGovernanceAccess, isCurrent: @escaping () -> Bool) async {
        guard accepts(permit), isCurrent(), !Task.isCancelled else { return }
        guard live(permit.context, access: access) else {
            clear(); failure = access.identity?.isSignedIn == true ? .notConfigured : .signedOut; return
        }
        clear(); let request = generation; loading = true
        defer { if generation == request && accepts(permit) { loading = false } }
        func check() throws {
            guard isCurrent(), accepts(permit), generation == request,
                  live(permit.context, access: access), !Task.isCancelled else { throw CancellationError() }
        }
        do {
            try check()
            let authority = try await access.read(.access, scope: permit.context.read.scope, options: [:], check: check)
            try check()
            let authorized = try Self.project(authority, operation: .access, scope: permit.context.read.scope)
            do {
                try check()
                let counts = try await access.read(.audienceCounts, scope: permit.context.read.scope, options: [:], check: check)
                try check()
                options = try Self.project(counts, operation: .audienceCounts, scope: permit.context.read.scope)
            } catch {
                try check()
                if let failure = error as? ClubGovernanceFailure,
                   [.forbidden, .signedOut, .notConfigured, .targetChanged, .staleReview].contains(failure) { throw failure }
                // Counts are optional display data. The existing preview still validates recipients before any send.
                options = authorized; countsUnavailable = true
            }
            try check(); loaded = permit.context
        } catch {
            do { try check() } catch { return }
            options = nil; loaded = nil; failure = error as? ClubGovernanceFailure ?? .malformed
        }
    }
}

@MainActor struct ClubNotificationAudienceView: View {
    let context: ClubNotificationAudienceReadModel.Context
    let access: any ClubGovernanceAccess
    @ObservedObject var model: ClubNotificationAudienceReadModel
    @Binding var selection: String
    let canEdit: () -> Bool
    let isCurrent: () -> Bool
    @Environment(\.locale) private var locale
    var body: some View {
        let expected = context
        let permit = model.permit(in: expected)
        let snapshot = model.snapshotID
        // Rows sit in the 选择受众 card (wxml): label, optional hint, `N 人` when the count is a number, 已选 / 选择.
        // This group is not its own screen: the notify form already owns the one title.
        Group {
            if model.loading || permit == nil {
                CYSkeleton(variant: .row, label: "club.loading")
                    .accessibilityIdentifier("club.audience.loading")
            }
            if isCurrent(), let permit, let options = model.accepted(expected, access: access) {
                // Not from a session: the three 本场 rows are omitted entirely (notify/index.js hidden).
                // vf 12-11 (MP notify .ds-card > .row): one list, rows split by a hairline, no stack gap between them.
                let shown = options.filter { !$0.needsActivity }
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { index, option in
                        if index > 0 { Divider() }
                        Button {
                            guard canEdit(), isCurrent(), model.canSelect(option.id, snapshotID: snapshot, permit: permit, access: access) else { return }
                            if selection != option.id {
                                selection = option.id
                                CYHaptics.selection.play()
                            }
                        } label: {
                            audienceRow(option)
                        }
                        .disabled(!canEdit() || !option.enabled)
                        .accessibilityAddTraits(selection == option.id ? .isSelected : [])
                        .accessibilityIdentifier("club.audience.choice." + option.id)
                    }
                }
            }
            if isCurrent(), permit != nil, let failure = model.failure, failure != .forbidden {
                // wxml:16-17 cy-error: title, sub (errorText), 重新加载.
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Label(LocalizedStringKey(ClubOpsNetworkFailureClassifier.kind(failure) == .network ? "clubR8b.notify.networkFailed" : "clubR8b.notify.unavailable"),
                          systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: errorSubtitle(failure))
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityIdentifier("club.audience.error")
                Button {
                    guard canEdit(), isCurrent(), let permit else { return }
                    Task { await model.load(permit, access: access, isCurrent: isCurrent) }
                } label: {
                    Text("clubOpsNotify.retry", tableName: "ClubOpsJoinNotify")
                }
                .disabled(!canEdit() || model.loading)
                .accessibilityIdentifier("club.audience.reload")
            }
            if isCurrent(), permit != nil, model.failure == .forbidden {
                // wxml no-permission: title only. 返回 is the navigation back, not a second sentence.
                ContentUnavailableView {
                    Label {
                        Text("clubOpsNotify.denied.title", tableName: "ClubOpsJoinNotify")
                    } icon: {
                        Image(systemName: "lock")
                    }
                }
                .accessibilityIdentifier("clubOpsNotify.denied")
            }
        }
        .buttonStyle(.plain)
    }
    /// Network fail() uses 网络没有连上. A status error uses the server sentence, or 通知权限暂时不可用.
    private func errorSubtitle(_ failure: ClubGovernanceFailure) -> String {
        if ClubOpsNetworkFailureClassifier.kind(failure) == .network {
            return String(localized: LocalizedStringResource("club.activityReport.networkDetail", locale: locale))
        }
        if let message = failure.message?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty {
            return message
        }
        return String(localized: LocalizedStringResource("club.pp2.notify.permissionUnavailable", locale: locale))
    }
    private func audienceRow(_ option: ClubNotificationAudienceOption) -> some View {
        let selected = selection == option.id
        // vf 12-11 (MP .row): 26rpx vertical padding, 20rpx gap; `.row-title` body primary, `.row-desc` caption tertiary
        // space-1 under it; `.row-count` caption tertiary with space-2 after it; `.row-value` label tertiary, brand 700 when on.
        return HStack(alignment: .center, spacing: ClubMP.rpx(20)) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(LocalizedStringKey("club.gov.choice." + option.id))
                    .cyText(.body)
                    .foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                // Hint only when this session exists and the role cannot notify it (index.js hint).
                if !option.enabled, !option.needsActivity, ClubNotificationAudienceReadModel.eventAudienceIDs.contains(option.id) {
                    ClubOpsJoinNotifyCopy.text("clubOpsJN.notify.eventDenied")
                        .cyText(.caption)
                        .foregroundStyle(CYColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let count = option.count {
                ClubOpsJoinNotifyCopy.people(count)
                    .cyText(.caption, monospacedDigit: true)
                    .foregroundStyle(CYColor.textTertiary)
                    .padding(.trailing, CYDS.Space.x2)
            }
            // MP wxml row-value: 已选 / 选择.
            Text(selected ? LocalizedStringKey("club.rolePicker.selected") : LocalizedStringKey("poll.choose"))
                .cyText(.label, weight: selected ? .bold : .regular)
                .foregroundStyle(selected ? CYColor.brand : CYColor.textTertiary)
        }
        .padding(.vertical, ClubMP.rpx(26))
        .opacity(option.enabled ? 1 : 0.45)
        .contentShape(Rectangle())
    }
}
