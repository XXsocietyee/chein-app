import SwiftUI

@MainActor final class ClubRoleAssignmentReadModel: ObservableObject {
    struct Permit: Equatable { let context: ClubGovernanceReadContext; let visibility: UUID }
    @Published private(set) var options: ClubRoleAssignmentOptions?
    @Published private(set) var loading = false
    @Published private(set) var failure: ClubGovernanceFailure?
    private var bound: ClubGovernanceReadContext?
    private var loaded: ClubGovernanceReadContext?
    private var visibility: UUID?
    private var generation = UUID()
    private(set) var snapshotID = UUID()
    static func context(scope: ClubGovernanceScope, identity: ClubReadIdentity?, access: any ClubGovernanceAccess) -> ClubGovernanceReadContext {
        .init(operation: .roles, scope: scope, identity: identity, viewerRevision: 0,
              authorizationGeneration: access.authorizationGeneration, accessIdentity: ObjectIdentifier(access))
    }
    func bind(_ context: ClubGovernanceReadContext) {
        guard bound != context else { return }
        bound = context; visibility = nil; generation = UUID()
    }
    func activate(_ context: ClubGovernanceReadContext) -> Permit? {
        guard bound == context, !Task.isCancelled else { return nil }
        if visibility == nil {
            visibility = UUID(); generation = UUID(); snapshotID = UUID()
            loaded = nil; options = nil; loading = false; failure = nil
        }
        return permit(in: context)
    }
    func permit(in context: ClubGovernanceReadContext) -> Permit? {
        guard bound == context, let visibility else { return nil }
        return .init(context: context, visibility: visibility)
    }
    private func accepts(_ permit: Permit) -> Bool { bound == permit.context && visibility == permit.visibility }
    private func live(_ context: ClubGovernanceReadContext, access: any ClubGovernanceAccess) -> Bool {
        context.operation == .roles && (context.scope.clubID ?? 0) > 0 && context.identity?.isSignedIn == true &&
            access.isConfigured && context.identity == access.identity &&
            context.authorizationGeneration == access.authorizationGeneration && context.accessIdentity == ObjectIdentifier(access)
    }
    func accepted(_ context: ClubGovernanceReadContext, access: any ClubGovernanceAccess) -> ClubRoleAssignmentOptions? {
        guard permit(in: context) != nil, loaded == context, !loading, live(context, access: access) else { return nil }
        return options
    }
    func canSelect(_ options: ClubRoleAssignmentOptions, snapshotID: UUID, permit: Permit, access: any ClubGovernanceAccess) -> Bool {
        accepts(permit) && self.snapshotID == snapshotID && accepted(permit.context, access: access) == options
    }
    func canPrepare(scope: ClubGovernanceScope, identity: ClubReadIdentity?, access: any ClubGovernanceAccess,
                    memberID: String, roleCode: String) -> Bool {
        let context = Self.context(scope: scope, identity: identity, access: access)
        return accepted(context, access: access)?.contains(memberID: Int(memberID), roleCode: roleCode) == true
    }
    func leave(_ context: ClubGovernanceReadContext) {
        guard bound == context else { return }
        visibility = nil; generation = UUID(); snapshotID = UUID(); loaded = nil
        options = nil; loading = false; failure = nil
    }
    func load(_ permit: Permit, access: any ClubGovernanceAccess) async {
        guard accepts(permit), !Task.isCancelled else { return }
        guard live(permit.context, access: access) else {
            options = nil; loaded = nil; failure = access.identity?.isSignedIn == true ? .notConfigured : .signedOut
            loading = false; return
        }
        generation = UUID(); let request = generation
        snapshotID = UUID(); loaded = nil; options = nil; failure = nil; loading = true
        defer { if generation == request && accepts(permit) { loading = false } }
        func check() throws {
            guard accepts(permit), generation == request, live(permit.context, access: access), !Task.isCancelled else { throw CancellationError() }
        }
        do {
            try check()
            let roles = try await access.read(.roles, scope: permit.context.scope, options: [:], check: check)
            try check()
            guard roles.operation == .roles, roles.scope == permit.context.scope, roles.permissions != nil else { throw ClubGovernanceFailure.malformed }
            guard roles.permissions?.allows("ROLES", scope: permit.context.scope) == true else { throw ClubGovernanceFailure.forbidden }
            let members = try await access.read(.members, scope: permit.context.scope, options: [:], check: check)
            try check()
            guard members.permissions != nil else { throw ClubGovernanceFailure.malformed }
            guard members.permissions?.allows("ROLES", scope: permit.context.scope) == true else { throw ClubGovernanceFailure.forbidden }
            let projected = try ClubRoleAssignmentOptions(roles: roles, members: members, context: permit.context)
            loaded = permit.context; options = projected
        } catch {
            guard accepts(permit), generation == request, live(permit.context, access: access), !Task.isCancelled else { return }
            failure = error as? ClubGovernanceFailure ?? .malformed
        }
    }
}

/// Member / role selectors: one row each that opens a layered picker sheet over the command sheet
/// (pp2, MP roles wxml:84-117 `cy-sheet` 选择成员 / 选择角色). Choice is local; existing prepare/confirm owns every write gate.
@MainActor struct ClubRoleAssignmentPicker: View {
    let scope: ClubGovernanceScope
    let identity: ClubReadIdentity?
    let access: any ClubGovernanceAccess
    @ObservedObject var model: ClubRoleAssignmentReadModel
    @Binding var memberID: String
    @Binding var roleCode: String
    let canEdit: () -> Bool
    var applySelection: (String, String) -> Void = { _, _ in }
    @Environment(\.clubRoleActivityLabel) private var activityLabel
    @Environment(\.clubFocusMemberID) private var focusMemberID
    @Environment(\.locale) private var locale
    @State private var memberSheet = false
    @State private var roleSheet = false
    private var context: ClubGovernanceReadContext { ClubRoleAssignmentReadModel.context(scope: scope, identity: identity, access: access) }
    var body: some View {
        let expected = context
        let permit = model.permit(in: expected)
        // CLB-r10-nat-roles-01: each part is its own Form row (Group, not one VStack row), so each Picker pushes on its own.
        Group {
            // MP roles wxml:8 subtitle is the session only. A club-wide page has no scope line.
            if scope.activityID != nil {
                VStack(alignment: .leading, spacing: 4) {
                    // CLB-roles-02: name the scope, never the activity id (MC-044).
                    Text("club.rolePicker.eventScopeOnly").cyText(.bodyCompact).accessibilityIdentifier("club.rolePicker.eventScope")
                    // CLB-roles-02: the session by its label (MP activitySubtitle), 未命名 when the entry did not carry one.
                    Group {
                        if let activityLabel { Text(verbatim: activityLabel) } else { Text("club.rolePicker.untitledSession") }
                    }
                    .cyText(.meta).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("club.rolePicker.eventLabel")
                }
            }
            if model.loading || permit == nil { CYSkeleton(variant: .row, label: "club.loading").accessibilityIdentifier("club.rolePicker.loading") }
            if permit != nil, let failure = model.failure {
                Label { Text(LocalizedStringKey(failure.localizationKey)).fixedSize(horizontal: false, vertical: true) } icon: {
                    Image(systemName: failure == .forbidden ? "lock.shield" : "exclamationmark.triangle").accessibilityHidden(true)
                }.accessibilityIdentifier("club.rolePicker.error")
            }
            if let options = model.accepted(expected, access: access), let permit {
                let readID = model.snapshotID
                if options.hasUnverifiedMembers { Text("club.rolePicker.unverified").cyText(.bodyCompact) }
                if options.members.isEmpty { Text("club.rolePicker.empty").accessibilityIdentifier("club.rolePicker.empty") }
                else {
                    // CLB-r10-nat-roles-01 (MP roles wxml:84-91 member / role pickers): one system `Picker(.navigationLink)`
                    // row each; the selection still passes canEdit + canSelect before it is written.
                    memberPicker(options, permit: permit, readID: readID)
                    rolePicker(options, permit: permit, readID: readID)
                }
            }
            if model.failure != .forbidden {
                Button {
                    guard canEdit(), let permit else { return }
                    Task { await model.load(permit, access: access) }
                } label: {
                    Text(LocalizedStringKey(model.failure == nil ? "club.gov.refresh" : "action.retry"))
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.cy(.text, fullWidth: false))
                .disabled(model.loading || permit == nil).accessibilityIdentifier("club.rolePicker.reload")
            }
        }
        // CLB-G16 (MP roles js:195, 312): a `memberId` link starts with that member chosen, once the read has it.
        .onChange(of: model.options, initial: true) { _, _ in
            guard memberID.isEmpty, let focusMemberID, canEdit(),
                  let options = model.accepted(context, access: access),
                  options.members.contains(where: { $0.id == focusMemberID }) else { return }
            memberID = String(focusMemberID)
            applySelection(memberID, roleCode)
        }
    }
    private func memberPicker(_ options: ClubRoleAssignmentOptions, permit: ClubRoleAssignmentReadModel.Permit, readID: UUID) -> some View {
        let current = options.members.first { String($0.id) == memberID }
        return pickRow(Text("club.rolePicker.member"), value: current.map { memberTitle($0) }) { memberSheet = true }
            .accessibilityIdentifier("club.rolePicker.openMembers")
            .cyLayeredSheet(isPresented: $memberSheet) {
                CYPickerSheet(title: "club.rolePicker.member",
                              options: options.members.map { (member: ClubRoleAssignableMember) -> (id: String, title: String, detail: String?) in
                                  (id: String(member.id), title: memberTitle(member), detail: nil)
                              },
                              selection: Binding<String?>(get: { memberID.isEmpty ? nil : memberID }, set: { picked in
                                  guard let picked, !picked.isEmpty, canEdit(), model.canSelect(options, snapshotID: readID, permit: permit, access: access) else { return }
                                  memberID = picked
                                  applySelection(picked, roleCode)
                              }),
                              onClose: { memberSheet = false })
            }
    }
    private func rolePicker(_ options: ClubRoleAssignmentOptions, permit: ClubRoleAssignmentReadModel.Permit, readID: UUID) -> some View {
        let current = options.roles.first { $0.code == roleCode }
        return pickRow(Text("club.gov.field.roleName"), value: current?.name) { roleSheet = true }
            // The row reads 角色; VoiceOver keeps the sheet name 选择角色 (MP aria-label).
            .accessibilityLabel(Text("club.rolePicker.role"))
            .accessibilityIdentifier("club.rolePicker.openRoles")
            .cyLayeredSheet(isPresented: $roleSheet) {
                CYPickerSheet(title: "club.rolePicker.role",
                              options: options.roles.map { (role: ClubRoleAssignableOption) -> (id: String, title: String, detail: String?) in
                                  (id: role.code, title: role.name, detail: appLocalized(String.LocalizationValue(role.summaryKey), locale: locale))
                              },
                              selection: Binding<String?>(get: { roleCode.isEmpty ? nil : roleCode }, set: { picked in
                                  guard let picked, !picked.isEmpty, canEdit(), model.canSelect(options, snapshotID: readID, permit: permit, access: access) else { return }
                                  roleCode = picked
                                  applySelection(memberID, picked)
                              }),
                              onClose: { roleSheet = false })
            }
    }
    /// MP roles `row` + `row-pick` + slide-arrow: title left, the pick (or 未选择) right.
    /// vf 12-11 (MP roles wxss:21-24, 39-41): 26 rpx above and below, 20 rpx gaps; title body 28 rpx in the title colour;
    /// the pick label 24 rpx and the 28 rpx arrow in `--cy-text-secondary` (= text tertiary), 8 rpx apart.
    private func pickRow(_ title: Text, value: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: ClubMP.rpx(20)) {
                title.cyText(.body).foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: 0)
                HStack(spacing: CYDS.Space.x1) {
                    Group {
                        if let value { Text(verbatim: value) } else { Text("club.rolePicker.unselected") }
                    }
                    .cyText(.meta)
                    .multilineTextAlignment(.trailing)
                    Image(systemName: "chevron.right")
                        .cyText(.caption, weight: .semibold)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(CYDS.Tone.text3)
            }
            .padding(.vertical, ClubMP.rpx(26))
            .frame(minHeight: CYSpacing.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    /// MP roles js shapeMembers: a blank nickname is 城瘾玩家, never an id. 未命名 is only the session subtitle.
    private func memberTitle(_ member: ClubRoleAssignableMember) -> String {
        member.nickname ?? String(localized: LocalizedStringResource("clubOpsJN.join.playerFallback", table: "ClubOpsJoinNotify", locale: locale))
    }
}
