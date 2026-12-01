import SwiftUI

/// Current assignments stay in the original list above. Only exact historical audits settle intents.
struct ClubRoleAssignmentRecoverySection: View {
    let recovery: ClubRoleAssignmentRecovery?
    let context: ClubGovernanceReadContext
    let access: any ClubGovernanceAccess
    let onReceipt: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @State private var history: [ClubRoleAssignmentHistory] = []
    @State private var displayedContext: ClubGovernanceReadContext?
    @State private var visible = false
    @State private var busy = false
    @State private var issue = false
    @State private var refresh: UInt64 = 0
    @State private var generation: UInt64 = 0
    private struct Trigger: Hashable { let context: ClubGovernanceReadContext; let visible: Bool; let active: Bool; let refresh: UInt64 }
    /// MP `pages/club/roles` has no history block; it shows only when this scope can read saved changes (no setup wording in Release).
    private var configured: Bool { access.identity == context.identity && recovery?.canRead(scope: context.scope, identity: context.identity) == true }
    private var readable: Bool { visible && scenePhase == .active && access.identity == context.identity && access.authorizationGeneration == context.authorizationGeneration && recovery?.canRead(scope: context.scope, identity: context.identity) == true }
    var body: some View {
        Section {
            if configured {
                if busy { CYSkeleton(variant: .row, labelText: Text("roleAssign.loading", tableName: "ClubRoleAssignment")).listRowBackground(Color.clear) }
                if issue { Text("roleAssign.unavailable", tableName: "ClubRoleAssignment") }
                if displayedContext == context {
                    ForEach(history) { item in
                        VStack(alignment: .leading, spacing: 3) {
                            ClubRoleHistoryCopy.member(item.entry.targetMemberID)
                            ClubRoleHistoryCopy.role(item.entry.roleCode).foregroundStyle(.secondary)
                            Text(LocalizedStringKey(item.entry.outcome == "NOT_SENT" ? "roleAssign.notSent" : item.receipt?.state == "APPLIED" ? "roleAssign.applied" : "roleAssign.unknown"), tableName: "ClubRoleAssignment")
                            ClubRoleHistoryCopy.reference(item.entry.requestID)
                            if let ms = item.receipt?.appliedAt { Text(Date(timeIntervalSince1970: Double(ms) / 1000), style: .date).cyText(.meta) }
                        }.privacySensitive().accessibilityIdentifier("club.roleAssign.history.\(item.id)")
                    }
                }
                Button { refresh &+= 1 } label: { Text("roleAssign.reconcile", tableName: "ClubRoleAssignment") }
                    .disabled(busy).accessibilityIdentifier("club.roleAssign.reconcile")
            }
        } header: { if configured { Text("roleAssign.history", tableName: "ClubRoleAssignment") } }
        .onAppear { visible = true }
        .onDisappear { visible = false; generation &+= 1; history = []; displayedContext = nil }
        .onChange(of: context) { _, _ in generation &+= 1; history = []; displayedContext = nil }
        .onChange(of: scenePhase) { _, phase in if phase != .active { generation &+= 1; history = []; displayedContext = nil } }
        .task(id: Trigger(context: context, visible: visible, active: scenePhase == .active, refresh: refresh)) { await restore() }
    }
    @MainActor private func restore() async {
        generation &+= 1; let revision = generation, captured = context
        history = []; displayedContext = nil; issue = false; busy = false
        guard readable, let recovery else { return }; busy = true
        func check() throws {
            guard readable, context == captured, generation == revision, !Task.isCancelled else { throw ClubRoleAssignmentFailure.stale }
        }
        do {
            let values = try await recovery.history(scope: captured.scope, identity: captured.identity, access: access, check: check)
            try check(); history = values; displayedContext = captured; busy = false
            if refresh > 0 { onReceipt() }
        } catch {
            guard generation == revision, context == captured, readable, !Task.isCancelled else { return }
            history = []; displayedContext = nil; busy = false; issue = true
        }
    }
}

/// Plain owner copy for the role-change history rows (no raw role codes, request UUIDs or audit ids).
enum ClubRoleHistoryCopy {
    static func member(_ id: Int) -> Text { member(String(id)) }
    static func member(_ id: String) -> Text {
        Text("roleAssign.member \(id)", tableName: "ClubRoleAssignment")
    }
    static func role(_ code: String) -> Text {
        switch code.uppercased() {
        case "CLUB_CO_OWNER": return Text("roleAssign.role.coOwner", tableName: "ClubRoleAssignment")
        case "CLUB_OPERATOR": return Text("roleAssign.role.operator", tableName: "ClubRoleAssignment")
        case "EVENT_LEAD": return Text("roleAssign.role.eventLead", tableName: "ClubRoleAssignment")
        case "EVENT_CHECKIN": return Text("roleAssign.role.eventCheckin", tableName: "ClubRoleAssignment")
        default: return Text("roleAssign.role.other", tableName: "ClubRoleAssignment")
        }
    }
    static func reference(_ requestID: String) -> some View {
        let short = String(requestID.prefix(8))
        return Text("roleAssign.reference \(short)", tableName: "ClubRoleAssignment").cyText(.meta).foregroundStyle(.secondary)
    }
}
