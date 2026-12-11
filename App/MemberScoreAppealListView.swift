import SwiftUI

func memberScoreText(_ key: String) -> Text { Text(LocalizedStringKey(key), tableName: "MemberScoreAppealList") }

/// Blank server text is unknown. A real value, including a real zero, is left as written.
func playerFactOrDash(_ raw: String?) -> String {
    let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return trimmed.isEmpty ? "—" : trimmed
}

@MainActor struct MemberScoreAppealSettingsEntry: View {
    @ObservedObject var session: AppSession
    var body: some View {
        SettingsEntrySection {
            NavigationLink { MemberScoreAppealListView(session: session) } label: {
                // MP shezhi 我的申诉 = icon_privacy.
                HStack(spacing: CYDS.Space.x2) {
                    Label { memberScoreText("score.mine.title") } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconPrivacy) }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text3)
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
                .contentShape(Rectangle())
            }.accessibilityIdentifier("settings.scoreAppeals")
        }
    }
}

/// A row tap lands on the play scoring screen only when the topic id is a positive integer.
private struct MemberScorePlayLayer: Hashable, Identifiable {
    let topicID: Int
    let sessionID: Int?
    var id: String { "\(topicID):\(sessionID.map(String.init) ?? "")" }
}

@MainActor struct MemberScoreAppealListView: View {
    @ObservedObject var session: AppSession
    @Environment(\.scenePhase) private var scene
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flow: MemberScoreAppealReadCoordinator?
    @State private var owner: MemberScoreReadPresentation?
    @State private var filter: MemberScoreAppealFilter = .all
    @State private var visible = false
    @State private var playLayer: MemberScorePlayLayer?
    @State private var showsSignIn = false
    @State private var showsReputation = false
    var body: some View {
        let rendered = readIntent()
        ScrollView {
            // vf 12-11: MP index.wxss:3 `.rp__body` (same page as report-mine): flex column, gap space-3.
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                if let flow, flow.isCurrent {
                    // mp-mine r3: MP appeal-mine keeps 账号信誉 above every list state (loading, error, empty) with an arrow.
                    if let reputation = flow.reputation {
                        // MP index.wxml:13 `.rp-row` straight on the page (no card), arrow at the end.
                        Button { showsReputation = true } label: {
                            HStack(spacing: CYDS.Space.x3) {
                                MemberScoreReputationRow(reputation: reputation)
                                Image(systemName: "chevron.right").cyText(.meta, weight: .semibold)
                                    .foregroundStyle(CYDS.Tone.text3).accessibilityHidden(true)
                            }
                            .memberScoreRowChrome()
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("score.mine.reputation")
                    }
                    Group {
                        if flow.failure != nil {
                            // The read did not return rows. Do not keep or invent any.
                            failedState { load(rendered) }
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        } else if !flow.loaded {
                            listSkeleton
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        } else if flow.rows.isEmpty {
                            emptyState("score.mine.empty.all")
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        } else {
                            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                                // Chips narrow the rows this read already returned. They do not ask again.
                                // vf 12-11: MP `cy-tabs variant="chip"` — one pill per filter, not a segmented control.
                                filterChips
                                .sensoryFeedback(.selection, trigger: filter)
                                .accessibilityIdentifier("score.mine.filter")
                                let shown = visibleRows(flow.rows)
                                Group {
                                    if shown.isEmpty {
                                        emptyState(filter == .decided ? "score.mine.empty.decided" : "score.mine.empty.active")
                                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                                    } else {
                                        // MP `.rp-row` rows straight on the page, a bottom hairline each (no card).
                                        VStack(spacing: 0) {
                                            ForEach(shown, id: \.id) { row in
                                                if let layer = MemberScorePlayLayer.opening(row) {
                                                    Button { playLayer = layer } label: {
                                                        MemberScoreAppealMineRow(row: row)
                                                    }
                                                    .buttonStyle(.plain)
                                                    .accessibilityIdentifier("score.mine.row.\(row.id)")
                                                } else {
                                                    // openAppeal returns without navigating when topicId is missing; the arrow still paints.
                                                    MemberScoreAppealMineRow(row: row)
                                                        .accessibilityIdentifier("score.mine.row.\(row.id)")
                                                }
                                            }
                                        }
                                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                                        if !flow.busy {
                                            // MP index.wxss:11 `.rp__more` min-height 88rpx, body, text secondary.
                                            Text("u9cde.report.end").cyText(.body, weight: .regular).foregroundStyle(CYDS.Tone.text2)
                                                .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch)
                                                .accessibilityIdentifier("score.mine.end")
                                        }
                                    }
                                }
                                .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: filter)
                            }
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                    }
                    .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: flow.loaded)
                    .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: flow.failure != nil)
                } else if session.account == nil {
                    // Signed out: 登录后查看申诉, primary 登录 (the app sign-in; WeChat sign-in is not offered in the app).
                    ContentUnavailableView {
                        Label { memberScoreText("score.mine.signIn") } icon: { Image(systemName: "person.crop.circle") }
                    } actions: { CYStateActions {
                        Button { showsSignIn = true } label: { Text("mp.common.signIn") }
                            .buttonStyle(.cy(.primary))
                            .accessibilityIdentifier("score.mine.signIn")
                    } }
                } else {
                    failedState { start() }
                }
            }
            // MP index.wxss:3 `.rp__body` padding space-3 page-x calc(space-6 + safe-bottom).
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        // vf 12-11: MP index.wxss:1 flat `--cy-color-bg-page` (no ambient glow); cy-page-title 我的申诉 large title.
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyPushedChrome(domain: .player)
        .cyLargeTitle("vfMember.appealMine.title")
        .privacySensitive()
        .cySheet(isPresented: $showsSignIn, onDismiss: { retire(); start() }) { Group { LoginView(intent: .player).environmentObject(session) }.presentationDetents([.large]).presentationDragIndicator(.visible) }
        // 账号信誉 explainer (正常 / 受限): the compact "Got it" info card, not a list sheet.
        .cyRevolutBottomInfoCard(
            isPresented: $showsReputation,
            title: memberScoreString("score.reputation.sheet.title"),
            message: [MemberScoreReputation.normal, .restricted].map { value in
                memberScoreString("score.reputation.sheet.\(value.rawValue)") + "\n"
                    + memberScoreString("score.reputation.sheet.\(value.rawValue).detail")
            }.joined(separator: "\n\n")
        )
        .accessibilityIdentifier("score.mine.list")
        .navigationDestination(item: $playLayer) { layer in
            OrientScoreDeepLinkScreen(session: session, topicID: layer.topicID, sessionID: layer.sessionID)
        }
        .onAppear { visible = true; start() }
        .onDisappear { visible = false; retire() }
        .onChange(of: scene) { _, phase in retire(); if phase == .active { start() } }
        .onChange(of: session.memberScoreReadIdentity) { _, _ in playLayer = nil; retire(); start() }
        .refreshable { guard let (original, intent) = rendered else { return }; await original.loadList(intent: intent) }
        .cyDomainScreen(.player)
    }

    private var listSkeleton: some View {
        CYSkeleton(variant: .row, label: "cy.state.loading")
            .accessibilityIdentifier("score.mine.loading")
    }

    private func emptyState(_ key: String) -> some View {
        CYEmptyState(systemImage: "tray", LocalizedStringKey(key), tableName: "MemberScoreAppealList")
    }

    private func memberScoreString(_ key: String) -> String {
        MemberPopupCopy.table(String.LocalizationValue(key), table: "MemberScoreAppealList", locale: locale)
    }

    private func failedState(_ retry: @escaping () -> Void) -> some View {
        ContentUnavailableView {
            Label {
                memberScoreText("score.mine.failed").accessibilityIdentifier("score.mine.status")
            } icon: { Image(systemName: "exclamationmark.triangle") }
        } actions: { CYStateActions {
            // MP index.wxml:23 cy-state-shell `primary="重试"`; kept secondary here (v3 one-primary-per-file baseline:
            // the signed-out 登录 holds this file's primary).
            Button(action: retry) { memberScoreText("score.mine.retry") }
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("score.mine.retry")
        } }
    }

    /// MP `cy-tabs variant="chip"` (components/cy/tabs/index.wxss:156-206): pills 14rpx × space-3-5, gap space-2,
    /// unselected bg-elevated / label regular, selected action-primary / medium.
    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYDS.Space.x2) {
                ForEach([MemberScoreAppealFilter.all, .active, .decided], id: \.self) { value in
                    let on = value == filter
                    Button { filter = value } label: {
                        memberScoreText("score.filter.\(value.rawValue)")
                            .cyText(.label, weight: on ? .medium : .regular)
                            .foregroundStyle(on ? CYDS.Tone.onAccent : CYDS.Tone.text)
                            .padding(.vertical, MemberVF.rpx(14))
                            .padding(.horizontal, MemberVF.rpx(28))
                            .background(on ? CYDS.Tone.accent : CYDS.Tone.card, in: Capsule())
                            .frame(minHeight: CYDS.Size.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(memberScoreText("score.mine.title"))
    }

    /// Same split as the mini program: open stays in 处理中, accepted and rejected are 已有结论.
    private func visibleRows(_ rows: [MemberScoreAppealRow]) -> [MemberScoreAppealRow] {
        switch filter {
        case .all: return rows
        case .active: return rows.filter { $0.status == .open }
        case .decided: return rows.filter { $0.status != .open }
        }
    }

    private func start() {
        guard visible, scene == .active else { return }
        retire()
        guard let client = session.makeMemberScoreAppealListClient() else { return }
        let value = client.makeCoordinator()
        flow = value
        owner = value.beginList(filter: .all)
        load(readIntent())
    }
    private func readIntent() -> (MemberScoreAppealReadCoordinator, MemberScoreReadIntent)? {
        guard visible, scene == .active, let flow, let owner, let intent = flow.capture(owner) else { return nil }
        return (flow, intent)
    }
    private func load(_ read: (MemberScoreAppealReadCoordinator, MemberScoreReadIntent)?) {
        guard let (original, intent) = read, original.accepts(intent) else { return }
        Task { await original.loadList(intent: intent) }
    }
    private func retire() { if let owner { flow?.end(owner) }; flow = nil; owner = nil }
}

private struct MemberScoreReputationRow: View {
    let reputation: MemberScoreReputation

    var body: some View {
        // MP appeal-mine rp-row: 账号信誉 + cy-tag (正常 green / 受限 mono).
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
            memberScoreText("score.reputation.sheet.title")
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
            // MP index.wxss:7 `.rp-row__head` space-between: the tag sits at the end of the line.
            Spacer(minLength: CYDS.Space.x2)
            CYStatusChip(LocalizedStringKey(reputation == .normal ? "score.reputation.sheet.normal" : "score.reputation.sheet.restricted"),
                         tone: reputation == .normal ? .success : .neutral, tableName: "MemberScoreAppealList")
                .singleLine()
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// List row from appeal-mine view.js: kind title, status tag, and topic · day when either exists.
/// index.wxml paints `rp-row__arrow` on every row, with no condition.
private struct MemberScoreAppealMineRow: View {
    let row: MemberScoreAppealRow
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale

    var body: some View {
        // MP index.wxss:4-6 `.rp-row` gap space-3; `.rp-row__main` gap 4rpx.
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            VStack(alignment: .leading, spacing: MemberVF.rpx(4)) {
                if typeSize.isAccessibilitySize {
                    title
                    tag
                } else {
                    HStack(alignment: .center, spacing: CYDS.Space.x2) {
                        title
                        Spacer(minLength: CYDS.Space.x2)
                        tag
                    }
                }
                if let sub = memberScoreAppealSub(topicName: row.title, createTime: row.createTime, chinese: AppLanguage.interfaceIsChinese(locale)) {
                    Text(verbatim: sub)
                        .cyText(.label, weight: .regular)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Image(systemName: "chevron.right")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text3)
                .accessibilityHidden(true)
        }
        .memberScoreRowChrome()
        .accessibilityElement(children: .combine)
    }

    private var title: some View {
        // MP wave2 dbbb159f (appeal-mine/view.js:33): an appeal with a node reads 计分申诉 · 第 N 个节点.
        Group {
            if row.kind == .appeal, let node = row.nodeID, node > 0 {
                Text("score.kind.appeal.node \(node)", tableName: "MemberScoreAppealList")
            } else {
                memberScoreText("score.kind.\(row.kind.rawValue)")
            }
        }
            .cyText(.bodyCompact)
            .foregroundStyle(CYDS.Tone.text)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// view.js tagTone: 处理中 blue, accepted 已有结论 green, rejected 已有结论 mono — the shared status chip tones.
    private var tag: some View {
        let tone: CYStatusTone
        let key: LocalizedStringKey
        switch row.status {
        case .open:
            tone = .info
            key = "score.status.open"
        case .accepted:
            tone = .success
            key = "score.status.accepted"
        case .rejected:
            tone = .neutral
            key = "score.status.rejected"
        }
        return CYStatusChip(key, tone: tone, tableName: "MemberScoreAppealList").singleLine()
    }
}

private extension View {
    /// MP appeal-mine index.wxss:4 `.rp-row`: min-height 88rpx, padding space-3 0, 1rpx border-subtle at the bottom.
    func memberScoreRowChrome() -> some View {
        padding(.vertical, CYDS.Space.x3)
            .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
            .overlay(alignment: .bottom) {
                Rectangle().fill(CYDS.Tone.hairline).frame(height: CYDS.Size.hairline)
            }
            .contentShape(Rectangle())
    }
}

extension MemberScorePlayLayer {
    /// topicId must be > 0. sessionId is passed only when it is also > 0.
    static func opening(_ row: MemberScoreAppealRow) -> MemberScorePlayLayer? {
        guard let topic = row.topicID, topic > 0, let topicID = Int(exactly: topic) else { return nil }
        let sessionID = row.sessionID.flatMap { value -> Int? in
            guard value > 0 else { return nil }
            return Int(exactly: value)
        }
        return MemberScorePlayLayer(topicID: topicID, sessionID: sessionID)
    }
}

/// `view.js` `dateText(timeText(createTime))`: month and day, or nothing when the value is not a date.
private func memberScoreAppealSub(topicName: String?, createTime: String?, chinese: Bool) -> String? {
    let topic = topicName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let day = memberScoreAppealDay(createTime, chinese: chinese)
    let parts = [topic, day].filter { !$0.isEmpty }
    guard !parts.isEmpty else { return nil }
    return parts.joined(separator: " · ")
}

private func memberScoreAppealDay(_ raw: String?, chinese: Bool) -> String {
    guard let clock = memberScoreAppealClock(raw) else { return "" }
    guard let match = clock.range(of: #"^(\d{4})-(\d{2})-(\d{2})"#, options: .regularExpression) else { return "" }
    let head = String(clock[match])
    let pieces = head.split(separator: "-")
    guard pieces.count == 3, let month = Int(pieces[1]), let day = Int(pieces[2]),
          (1...12).contains(month), (1...31).contains(day) else { return "" }
    // Chinese reads 「1月5日」 through the shared formatter (no hard-coded CJK pattern here).
    if chinese { return LocaleDisplay.monthDay(month: month, day: day, locale: Locale(identifier: "zh-Hans")) ?? "" }
    return "\(memberScoreAppealEnglishMonth(month)) \(day)"
}

private func memberScoreAppealEnglishMonth(_ month: Int) -> String {
    let names = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    guard names.indices.contains(month - 1) else { return "" }
    return names[month - 1]
}

/// `report-common/view.js` `timeText`, enough to recover the calendar day the list prints.
private func memberScoreAppealClock(_ raw: String?) -> String? {
    guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
    if trimmed.range(of: #"[zZ]$|[+-]\d{2}:?\d{2}$"#, options: .regularExpression) != nil {
        return memberScoreAppealZonedClock(trimmed)
    }
    if let range = trimmed.range(of: #"^\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}"#, options: .regularExpression) {
        let matched = String(trimmed[range])
        return String(matched.prefix(10)) + " " + String(matched.suffix(5))
    }
    return trimmed
}

private func memberScoreAppealZonedClock(_ raw: String) -> String? {
    var normalized = raw
    if let range = raw.range(of: #"([+-])(\d{2})(\d{2})$"#, options: .regularExpression) {
        let piece = String(raw[range])
        if !piece.contains(":") {
            normalized.replaceSubrange(range, with: "\(piece.prefix(3)):\(piece.suffix(2))")
        }
    }
    let withFraction = ISO8601DateFormatter()
    withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    let plain = ISO8601DateFormatter()
    plain.formatOptions = [.withInternetDateTime]
    guard let date = withFraction.date(from: normalized) ?? plain.date(from: normalized) else { return nil }
    let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    guard let year = parts.year, let month = parts.month, let day = parts.day, let hour = parts.hour, let minute = parts.minute else { return nil }
    return String(format: "%04d-%02d-%02d %02d:%02d", year, month, day, hour, minute)
}

struct MemberScoreStatusChip: View {
    let status: MemberScoreAppealStatus
    private var tone: CYStatusTone {
        switch status {
        case .open: return .warning
        case .accepted: return .success
        case .rejected: return .danger
        }
    }
    private var symbol: String {
        switch status {
        case .open: return "clock"
        case .accepted: return "checkmark"
        case .rejected: return "xmark"
        }
    }
    var body: some View {
        MemberScoreChipChrome(tone: tone, symbol: symbol) {
            memberScoreText("score.status.\(status.rawValue)")
        }
    }
}

struct MemberScoreChipChrome<Label: View>: View {
    let tone: CYStatusTone
    let symbol: String
    @ViewBuilder var label: () -> Label
    @Environment(\.cyPalette) private var palette

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).accessibilityHidden(true)
            label()
        }
        .font(.footnote)
        .foregroundStyle(CYStatusChip.systemStyle(for: tone))
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}
