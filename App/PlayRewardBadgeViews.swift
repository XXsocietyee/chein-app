import SwiftUI

/// Source completion card: stable code, explicit collection readback, and Continue.
/// No timer dismisses the card and no local completion/award mutation is performed.
@MainActor struct PlayRewardBadgeRows: View {
    let targets: [PlayRewardBadgeTarget]
    var destination: ((PlayRewardBadgeTarget) -> AnyView)? = nil
    @State private var continued = false
    /// P39: one success haptic when the unlock appears. Confetti stays inside `CYConfettiBurst` (none under Reduce Motion).
    @State private var celebrated = false
    /// cloud-1205: with the app celebration queue mounted, the unlock moment is the badge cover (one hero moment, one
    /// haptic); this card stays as the quiet receipt. Without a queue (fixtures) it keeps its own medal and haptic.
    @Environment(\.cyCelebrationCenter) private var celebrations
    @Environment(\.locale) private var locale
    /// MP `newBadges.map((b) => b.name).join('、')`; a nameless badge reads as its code.
    private var badgeNames: String { LocaleDisplay.list(targets.map { $0.name ?? $0.code }, locale: locale) }
    var body: some View {
        if !targets.isEmpty && !continued {
            VStack(alignment: .leading, spacing: 12) {
                // Unlock moment: medal lands with a spring, light confetti, success haptic (Reduce Motion: still).
                if let first = targets.first, celebrations == nil {
                    CYBadgeMedal(seed: first.name ?? first.code, size: 96)
                        .frame(maxWidth: .infinity)
                        .overlay { CYConfettiBurst(fireOnAppear: true).frame(height: 160) }
                        .cyStampSlam(trigger: true)
                }
                CYSectionHeader("playBadge.receipt")
                VStack(alignment: .leading, spacing: 6) {
                    // MP pages/play/index.wxml:1110-1120 `rdrop` (index.js:8016-8020): 「解锁徽章：A、B」, then
                    // 已记在你的收藏里, then 查看收藏 (the first badge's code) · 继续.
                    Text("playBadge.unlocked \(badgeNames)").font(.headline).fixedSize(horizontal: false, vertical: true)
                    Text("playBadge.savedLine").cyText(.bodyCompact).foregroundStyle(.secondary)
                    if let destination, let target = targets.first {
                        NavigationLink { destination(target) } label: { Label("playBadge.open", systemImage: "medal") }
                            .accessibilityIdentifier("playBadge.open." + target.code)
                    } else { Text("playBadge.unavailable").cyText(.bodyCompact) }
                }
                CYPillButton("playBadge.continue") { continued = true }
                    .accessibilityIdentifier("playBadge.continue")
            }.accessibilityIdentifier("playBadge.receipt")
            .cyHaptic(.success, trigger: celebrated, where: CYHapticTransition.turnedOn)
            .onAppear { celebrated = celebrations == nil }
        }
    }
}

@MainActor struct PlayRewardBadgeCollectionView: View {
    let reader: any ProfileReading
    var growthReader: (any GrowthCenterReading)? = nil
    @State private var model: PlayRewardBadgeReadModel
    @State private var reads = ManualMapReadTaskOwner()
    @Environment(\.collectionAlbumHost) private var collectionAlbumHost
    init(target: PlayRewardBadgeTarget, reader: any ProfileReading, growthReader: (any GrowthCenterReading)? = nil,
         isCurrent: @escaping () -> Bool = { true }) {
        self.reader = reader; self.growthReader = growthReader
        _model = State(initialValue: PlayRewardBadgeReadModel(target: target, reader: reader, isCurrent: isCurrent))
    }
    var body: some View {
        List {
            // mp-states r3 (MP subpackageP3/pages/badge-wall/index/index.wxml:103-106): signed out = 登录后查看我的勋章 · 登录.
            if model.identity == nil { PlayRewardBadgeSignInState() }
            else if !model.isConfigured { CYEmptyState(systemImage: "medal", "playBadge.unavailable") }
            else {
                Section {
                    Text(verbatim: model.target.name ?? model.target.code).cyText(.cardTitle)
                    LabeledContent("playBadge.code", value: model.target.code)
                    Text("playBadge.readbackHint").cyText(.bodyCompact).foregroundStyle(.secondary)
                }
                // mp-states r3 (badge-wall wxml:73, :103-106): 正在加载勋章; failure = 勋章数据没有到达 · 重试 in one state.
                if model.isLoading { CYSkeleton(label: "playBadge.loading") }
                else if model.failed { failedState }
                else if let focus = model.focus { PlayRewardBadgeFocusContent(focus: focus) }
                // BWALL-1: MP 查看收藏 reads the earned badge back on the wall (badge-wall?badgeCode=); 成长中心 stays secondary.
                Section {
                    NavigationLink("playBadge.openWall") {
                        // G1-collect: MP badge-wall?badgeCode= sits inside 收集册 (album-head) when the host injects it.
                        if let collectionAlbumHost { collectionAlbumHost(.medal, model.target.code) }
                        else { ObjectBadgeWallView(reader: reader, focusBadgeCode: model.target.code) }
                    }
                        .accessibilityIdentifier("playBadge.openWall")
                    if let growthReader {
                        NavigationLink("growth.title") { GrowthCenterView(reader: growthReader).id(growthReader.scope) }
                            .accessibilityIdentifier("playBadge.growth")
                    }
                }
            }
        }.cyGroupedSurface()
        .privacySensitive().navigationTitle("playBadge.collection").navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("playBadge.collection")
        .toolbar {
            Button("profile.refresh", systemImage: "arrow.clockwise") { reads.start { await model.load() } }
                .disabled(model.isLoading || model.identity == nil || !model.isConfigured)
                .accessibilityIdentifier("playBadge.refresh")
        }
        .task(id: PlayRewardBadgeViewKey(identity: model.identity, configured: model.isConfigured)) {
            guard !Task.isCancelled else { return }
            reads.activate(); model.activate(); await reads.run { await model.load() }
        }
        .refreshable { await reads.run { await model.load() } }
        .onDisappear { reads.deactivate(); model.deactivate() }
    }

    private var failedState: some View {
        CYEmptyState(systemImage: "exclamationmark.triangle", "playBadge.failed", messageIdentifier: "playBadge.failed",
                     actionTitle: "action.retry", actionIdentifier: "playBadge.failed.retry", kind: .failure, action: retry)
    }

    private func retry() {
        reads.start { await model.load() }
    }
}

@MainActor private struct PlayRewardBadgeSignInState: View {
    @Environment(\.rootSignIn) private var rootSignIn
    var body: some View {
        ContentUnavailableView {
            Label("playBadge.signIn", systemImage: "person.crop.circle.badge.exclamationmark")
        } actions: { CYStateActions {
            if rootSignIn.isAvailable {
                Button("mp.common.signIn") { rootSignIn() }
                    .buttonStyle(.cy(.primary, fullWidth: false))
                    .accessibilityIdentifier("playBadge.signIn.action")
            }
        } }
        .accessibilityIdentifier("playBadge.signIn")
    }
}

@MainActor struct PlayRewardBadgeFocusContent: View {
    let focus: PlayRewardBadgeFocus
    var body: some View {
        Section {
            Text(LocalizedStringKey(focus.statusKey)).cyText(.cardTitle)
                .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier(focus.statusKey)
            switch focus {
            case .identity(let badge):
                Text("profile.badges.identities").cyText(.meta)
                if !badge.badgeName.isEmpty { Text(verbatim: badge.badgeName) }
                ProfileOptionalRow(key: "profile.badges.statement", value: badge.statement)
                ProfileOptionalRow(key: "profile.badges.unlockHint", value: badge.unlockHint)
                if badge.unlocked { ProfileOptionalRow(key: "profile.badges.obtained", value: badge.unlockTime) }
            case .achievement(let badge):
                Text("profile.badges.achievements").cyText(.meta)
                if !badge.medalName.isEmpty { Text(verbatim: badge.medalName) }
                ProfileOptionalRow(key: "profile.badges.obtained", value: badge.getTime)
            case .missingFromWall, .incompleteWall, .ambiguous:
                Text("playBadge.notIssuanceProof").cyText(.meta).foregroundStyle(.secondary)
            }
        }
    }
}

private struct PlayRewardBadgeViewKey: Hashable {
    let identity: ProfileReadIdentity?
    let configured: Bool
}
