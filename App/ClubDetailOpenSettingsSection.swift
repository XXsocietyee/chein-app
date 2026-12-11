import SwiftUI

/// pq-last (MP club/detail wxml:815-863, cy-sheet 俱乐部设置 · 开放设置): the owner's three openness switches
/// (俱乐部公开可见 · 开放商家承接 · 允许成员发帖) and the 入会欢迎语 row sit in the club settings sheet, between
/// 成员与权限 and 经营, as in the mini-program. Each switch runs the same reviewed `ClubOperationsCommand.openSetting`
/// the edit page uses (prepare → confirm through the shared `ClubOperationsCoordinator`), so the edit page keeps its
/// rows and both read the same server value. MP saves on tap and shows 保存中…; a failed save shows 开关没有保存成功
/// with 重试 under the row. A live adapter that is not approved stays gated: the switches show the current value but
/// cannot change it (club.ops.writeGated), exactly like the edit page.
@MainActor struct ClubDetailOpenSettingsSection: View {
    let clubID: Int
    let identity: ClubReadIdentity?
    let access: any ClubOperationsAccess
    let coordinator: ClubOperationsCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @State private var profile: ClubOperationsProfile?
    @State private var loading = false
    @State private var readFailed = false
    @State private var saving: ClubOpenSetting?
    @State private var failure: SaveFailure?
    @State private var generation: UInt64 = 0
    @State private var ownerID = UUID()

    private struct SaveFailure: Equatable {
        let setting: ClubOpenSetting
        let requested: Bool
        let previous: Bool
        let detailKey: String
        let serverMessage: String?
        /// UNKNOWN outcomes must not be resent (club.ops.outcomeUnknown); the coordinator keeps the target locked.
        var retryable: Bool { detailKey != "club.ops.outcomeUnknown" }
    }

    private var target: ClubOperationsTarget { .club(clubID) }
    private var writable: Bool { coordinator.writeAvailability != .unverified }
    private var loadKey: String { "\(clubID)|\(identity?.accountID ?? 0)|\(access.isConfigured)" }

    var body: some View {
        Section {
            if let profile, profile.club.isOwner {
                ForEach(ClubOpenSetting.allCases, id: \.rawValue) { setting in
                    settingRow(setting, profile: profile)
                }
            } else if readFailed {
                Button("club.ops.retryRead") { Task { await load() } }
                    .frame(minHeight: CYSpacing.minTouchTarget)
                    .accessibilityIdentifier("club.settings.open.retryRead")
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
            }
        } header: {
            // The header is the one view that stays mounted across loading → loaded, so the read hangs off it.
            Text("club.ops.openSettings")
                .task(id: loadKey) { await load() }
        } footer: {
            if profile?.club.isOwner == true, !writable { Text("club.ops.writeGated") }
        }
        if let profile, profile.club.isOwner {
            ClubWelcomeNoteEntry(club: profile.club, identity: identity, access: access,
                                 enabled: scenePhase == .active && saving == nil,
                                 onConfirmed: { _ in Task { await load() } })
        }
    }

    @ViewBuilder private func settingRow(_ setting: ClubOpenSetting, profile: ClubOperationsProfile) -> some View {
        if let enabled = profile.value(setting) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Toggle(isOn: Binding(get: { enabled }, set: { next in
                    guard next != enabled else { return }
                    Task { await save(setting, enabled: next, previous: enabled) }
                })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(LocalizedStringKey("club.ops." + setting.rawValue))
                        if saving == setting {
                            Text("club.settings.open.saving")
                                .font(.footnote)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                }
                .disabled(!writable || saving != nil || loading || scenePhase != .active)
                .accessibilityIdentifier("club.settings.open." + setting.rawValue)
                if let failure, failure.setting == setting {
                    // MP cy-inline-error kind=data: 开关没有保存成功 · reason · 重试.
                    HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                        Image(systemName: "exclamationmark.circle")
                            .foregroundStyle(CYColor.dangerText)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("club.settings.open.saveFailed")
                                .font(.footnote)
                                .foregroundStyle(CYColor.dangerText)
                            if let message = failure.serverMessage, !message.isEmpty {
                                Text(verbatim: message)
                                    .font(.footnote)
                                    .foregroundStyle(CYDS.Tone.text2)
                            } else {
                                Text(LocalizedStringKey(failure.detailKey))
                                    .font(.footnote)
                                    .foregroundStyle(CYDS.Tone.text2)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if failure.retryable {
                        Button("club.settings.open.retry") {
                            Task { await save(failure.setting, enabled: failure.requested, previous: failure.previous) }
                        }
                        .buttonStyle(.cy(.link, fullWidth: false))
                        .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                        .disabled(saving != nil || !writable)
                        .accessibilityIdentifier("club.settings.open.retry." + setting.rawValue)
                        }
                    }
                }
            }
        } else {
            LabeledContent(LocalizedStringKey("club.ops." + setting.rawValue)) { Text("club.ops.unknownValue") }
        }
    }

    @MainActor private func load() async {
        guard let identity, access.isConfigured, access.identity == identity, !loading, saving == nil else { return }
        generation &+= 1
        let run = generation
        loading = true
        readFailed = false
        defer { if run == generation { loading = false } }
        do {
            let result = try await access.snapshot(target: target)
            guard run == generation, access.identity == identity, !Task.isCancelled else { return }
            guard result.target == target else { readFailed = true; return }
            profile = result.profile
        } catch {
            guard run == generation, !Task.isCancelled else { return }
            readFailed = profile == nil
        }
    }

    /// Same pipeline as the edit page's 开放设置 rows; the review step is confirmed in place because the MP switch
    /// saves on tap. The coordinator still validates the fresh snapshot before sending and refuses unverified writers.
    @MainActor private func save(_ setting: ClubOpenSetting, enabled: Bool, previous: Bool) async {
        guard saving == nil, writable, scenePhase == .active, let identity, access.identity == identity else { return }
        saving = setting
        failure = nil
        generation &+= 1
        do {
            let pending = try await coordinator.prepare(.openSetting(setting, enabled: enabled, previous: previous),
                                                        target: target, expectedIdentity: identity, ownerID: ownerID)
            guard !Task.isCancelled else { coordinator.cancel(pending); saving = nil; return }
            await coordinator.confirm(pending)
        } catch {
            saving = nil
            failure = .init(setting: setting, requested: enabled, previous: previous,
                            detailKey: (error as? ClubOperationsBlock) == .changed ? "club.ops.settingsHint" : "club.ops.notSent",
                            serverMessage: nil)
            return
        }
        let state = coordinator.state(target: target)
        let readback = coordinator.readback(target: target)
        saving = nil
        switch state {
        case .acknowledged:
            if case .received(let value) = readback, value.target == target, let fresh = value.profile {
                profile = fresh
            } else {
                await load()
            }
        case .rejected(let rejection):
            failure = .init(setting: setting, requested: enabled, previous: previous,
                            detailKey: "club.ops.rejected", serverMessage: rejection.message)
        case .outcomeUnknown:
            failure = .init(setting: setting, requested: enabled, previous: previous,
                            detailKey: "club.ops.outcomeUnknown", serverMessage: nil)
        default:
            failure = .init(setting: setting, requested: enabled, previous: previous,
                            detailKey: "club.ops.notSent", serverMessage: nil)
        }
    }
}
