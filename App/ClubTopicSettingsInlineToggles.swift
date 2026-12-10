import SwiftUI

/// CLB-topic-detail-06 (MP pages/club/topic-detail/index.wxml:503-530, index.js:1253-1281 `onSettingToggle`):
/// 开放商家承接 / 置顶在俱乐部主页 / 只对成员可见 are inline switches. Each change sends all three values to
/// `api/club/topic-setting/save` (the server rejects a missing one), the switches lock while saving, and a failed
/// save flips the switch back and shows the server sentence.
@MainActor struct ClubTopicSettingsInlineToggles: View {
    let value: ClubGovernanceValue
    let scope: ClubGovernanceScope
    let coordinator: ClubGovernanceCoordinator
    @Environment(\.locale) private var locale
    @State private var flags: [String: Bool] = [:]
    @State private var saving = false
    @State private var failureText: String?
    @State private var failureKey: LocalizedStringKey?

    private static let keys = ["coopOpen", "pinned", "memberOnly"]

    var body: some View {
        Section {
            toggle("coopOpen", "club.topicSetting.coopOpen")
            // MP topic-detail wxml:515: the two display switches sit under 在俱乐部页的展示.
            Text(verbatim: locale.pick("在俱乐部页的展示", "On the club page"))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            toggle("pinned", "club.topicSetting.pinned")
            toggle("memberOnly", "club.topicSetting.memberOnly")
        } footer: { footer }
        .onAppear { if !saving { flags = Self.flags(from: value) } }
        .onChange(of: value) { _, next in if !saving { flags = Self.flags(from: next) } }
    }

    @ViewBuilder private var footer: some View {
        if let failureText { Text(verbatim: failureText).foregroundStyle(CYColor.dangerText) }
        else if let failureKey { Text(failureKey).foregroundStyle(CYColor.dangerText) }
    }

    private func toggle(_ key: String, _ title: LocalizedStringKey) -> some View {
        Toggle(title, isOn: Binding(
            get: { flags[key] ?? false },
            set: { next in save(key, next) }))
            .disabled(saving)
            .accessibilityIdentifier("club.topicSetting." + key)
    }

    private static func flags(from value: ClubGovernanceValue) -> [String: Bool] {
        var result: [String: Bool] = [:]
        for key in keys { result[key] = value[key].bool ?? false }
        return result
    }

    private func save(_ key: String, _ next: Bool) {
        guard !saving, flags[key] != next else { return }
        let before = flags
        var updated = flags
        updated[key] = next
        flags = updated
        saving = true; failureText = nil; failureKey = nil
        Task {
            defer { saving = false }
            do {
                var values: [String: ClubGovernanceValue] = [:]
                for name in Self.keys { values[name] = .bool(updated[name] ?? false) }
                let command = try ClubGovernanceCommand(operation: .saveTopicSettings, scope: scope, values: values)
                let review = try await coordinator.prepare(command)
                let result = try await coordinator.confirm(review)
                flags = Self.flags(from: result)
            } catch {
                // MP index.js:1271-1279: roll back; the server sentence, or 没能保存，请重试.
                flags = before
                if let failure = error as? ClubGovernanceFailure, let message = failure.message, !message.isEmpty {
                    failureText = message
                } else {
                    failureKey = "club.topicSetting.saveFailed"
                }
            }
        }
    }
}

/// pq-club 12-10 (MP topic-detail wxml:426-540, Figma J9 「更多」): the half sheet carries the topic settings inline —
/// skeleton while `api/club/topic-setting` loads, 暂时不能查看主题设置 when denied, 主题设置获取失败 + 重试 on failure,
/// otherwise the topic name / lifecycle head and the 开放商家承接 · 置顶在俱乐部主页 · 只对成员可见 switches, so the
/// host no longer pushes a page to flip them. Chapter rows and 结束主题 stay on the 活动设置 page linked below it.
@MainActor struct ClubTopicMoreSettingsBlock: View {
    let scope: ClubGovernanceScope
    let access: any ClubGovernanceAccess
    let coordinator: ClubGovernanceCoordinator
    private enum Phase: Equatable { case loading, denied(String?), failed(String?), ready(ClubGovernanceValue) }
    @State private var phase: Phase = .loading
    @State private var attempt = 0

    var body: some View {
        Group {
            switch phase {
            case .loading:
                CYSkeleton(variant: .row, label: "club.pqClub.topicSettings.loading")
            case .denied(let reason):
                CYGroupedSectionCard {
                    Text("club.pqClub.topicSettings.denied").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                    if let reason, !reason.isEmpty { Text(verbatim: reason).cyText(.label).foregroundStyle(CYDS.Tone.text2) }
                }
            case .failed(let reason):
                CYGroupedSectionCard {
                    Text("club.pqClub.topicSettings.failed").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                    if let reason, !reason.isEmpty { Text(verbatim: reason).cyText(.label).foregroundStyle(CYDS.Tone.text2) }
                    Button("club.ops.retryRead") { attempt &+= 1 }
                        .buttonStyle(.cy(.text, fullWidth: false))
                        .accessibilityIdentifier("club.topic.more.settingsRetry")
                }
            case .ready(let value):
                CYGroupedSectionCard {
                    if let name = value["topicName"].string, !name.isEmpty {
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            Text(verbatim: name).cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                            if let stage = value["lifecycleText"].string, !stage.isEmpty {
                                Text(verbatim: stage).cyText(.label).foregroundStyle(CYDS.Tone.text2)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                    if value["canManage"] == .bool(true) {
                        Text("club.pqClub.topicSettings.coopLabel").cyText(.label).foregroundStyle(CYDS.Tone.text2)
                            .accessibilityAddTraits(.isHeader)
                        ClubTopicSettingsInlineToggles(value: value, scope: scope, coordinator: coordinator)
                    }
                }
                .accessibilityIdentifier("club.topic.more.settingsInline")
            }
        }
        .task(id: attempt) { await load() }
    }

    private func load() async {
        phase = .loading
        do {
            let snapshot = try await access.read(.topicSettings, scope: scope, options: [:])
            guard !Task.isCancelled else { return }
            phase = .ready(snapshot.value)
        } catch {
            guard !Task.isCancelled, !(error is CancellationError) else { return }
            let failure = error as? ClubGovernanceFailure
            if failure == .forbidden { phase = .denied(failure?.message) } else { phase = .failed(failure?.message) }
        }
    }
}
