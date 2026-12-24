import SwiftUI
import CheinDesign
import CheinRoute

private struct BountyPlatform: Identifiable {
    let id: String
    let name: String
    let pattern: String
}

private struct BountySub: Identifiable {
    let id: String
    var platform: String
    var status: CheinCopy
    var url: String
    var win: CheinCopy?
    var note: CheinCopy?
    var canAppeal: Bool
    var canCancel: Bool
}

private struct BountyCheck {
    var message: CheinCopy
    var ok: Bool
    var isError: Bool
}

private enum BountyField: Hashable {
    case url, group
}

/// `ui.seg(items, 0, 'vb')` fill variant: equal-width labels, a 36 × 3pt bar that slides with an overshoot spring
/// (proto.css .cyt-fill .thumb), hairline underneath, selection haptic.
private struct L16BountyTabs: View {
    @Environment(\.cheinLang) private var lang
    let titles: [CheinCopy]
    @Binding var index: Int
    @Namespace private var bar
    @State private var taps = 0

    var body: some View {
        // 12-20 parity: the `.r5a .seg` segmented control (L16PillTabs), same selection and haptic.
        L16PillTabs(titles: titles, index: $index)
    }
}

/// Ops-link campaign for the live page: `campaignKey` + `topicId` (the app's `subpackageA/pages/video-bounty/index`
/// query). Arrives as the page param, either `campaignKey=…&topicId=…` or `<campaignKey>:<topicId>`.
struct L16BountyCampaignLink: Equatable {
    let campaignKey: String
    let topicID: String

    init?(param: String?) {
        guard let raw = param?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        var key: String?
        var topic: String?
        if raw.contains("=") {
            let query = raw.hasPrefix("?") ? String(raw.dropFirst()) : raw
            for pair in query.split(separator: "&") {
                let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
                guard parts.count == 2 else { continue }
                let value = parts[1].removingPercentEncoding ?? parts[1]
                if parts[0] == "campaignKey" { key = value }
                if parts[0] == "topicId" || parts[0] == "topicID" { topic = value }
            }
        } else {
            let parts = raw.split(whereSeparator: { $0 == ":" || $0 == "|" }).map(String.init)
            if parts.count == 2 { key = parts[0]; topic = parts[1] }
        }
        guard let key, let topic else { return nil }
        // Same guards as the app link parser: a safe identifier and a positive numeric topic id.
        guard key.count <= 64, key.range(of: "^[A-Za-z0-9_-]+$", options: .regularExpression) != nil else { return nil }
        guard let number = Int64(topic), number > 0 else { return nil }
        campaignKey = key
        topicID = String(number)
    }
}

/// proto/pages/member/growth.js `video-bounty`.
struct VideoBountyPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var platform = "tiktok"
    @State private var url = ""
    @State private var group = ""
    @State private var tab = 0
    @State private var rules = false
    @State private var didFinish = false
    @State private var submitted = 0
    @State private var linkCopied = 0
    @State private var fresh: String?
    @FocusState private var focus: BountyField?
    @State private var subs: [BountySub] = [
        BountySub(id: "v1", platform: "TikTok", status: CheinCopy(zh: "已通过", en: "Approved"), url: "https://www.tiktok.com/@cy/video/7312", win: CheinCopy(zh: "统计窗口 2026.12.01 – 2026.12.31", en: "Stats window 2026.12.01 – 2026.12.31"), note: nil, canAppeal: false, canCancel: false),
        BountySub(id: "v2", platform: "YouTube", status: CheinCopy(zh: "未通过", en: "Didn't pass"), url: "https://youtube.com/shorts/aB3k", win: nil, note: CheinCopy(zh: "视频未出现主题打卡点", en: "Theme check-in spot not in video"), canAppeal: true, canCancel: false),
        BountySub(id: "v3", platform: "Instagram Reels", status: CheinCopy(zh: "审核中", en: "Under review"), url: "https://instagram.com/reel/Cx9", win: nil, note: nil, canAppeal: false, canCancel: true),
    ]

    private let platforms: [BountyPlatform] = [
        BountyPlatform(id: "tiktok", name: "TikTok", pattern: #"tiktok\.com\/.+\/video\/\d+"#),
        BountyPlatform(id: "reels", name: "Instagram Reels", pattern: #"instagram\.com\/reels?\/[\w-]+"#),
        BountyPlatform(id: "youtube", name: "YouTube", pattern: #"(youtube\.com\/(watch\?v=|shorts\/)|youtu\.be\/)[\w-]+"#),
    ]

    /// Live accruals (L16GrowthData); nil keeps the prototype sample.
    @State private var liveAccruals: [L16LiveAccrual]?
    @State private var live = false
    @State private var liveTick = 0
    @State private var signInResume: String?
    /// Ops-link campaign (page param). Nil on the live page → list only (`missing-param`), as the app page.
    private let link: L16BountyCampaignLink?
    /// The server's entry for the linked campaign, when it lists one.
    @State private var liveCampaign: L16LiveBountyCampaign?
    @State private var appealTarget: String?
    @State private var appealNote = ""
    @State private var appealBusy = false

    init(state: String, campaign: String? = nil) {
        self.state = state
        self.link = L16BountyCampaignLink(param: campaign)
        _phase = State(initialValue: state)
    }

    private var title: CheinCopy { CheinCopy(zh: "视频悬赏", en: "Video bounty") }

    private static func statusCopy(_ key: String) -> CheinCopy {
        switch key {
        case "SUBMITTED": return CheinCopy(zh: "已提交", en: "Submitted")
        case "UNDER_REVIEW": return CheinCopy(zh: "审核中", en: "Under review")
        case "APPROVED": return CheinCopy(zh: "已通过", en: "Approved")
        case "REJECTED": return CheinCopy(zh: "未通过", en: "Didn't pass")
        case "REVOKED": return CheinCopy(zh: "已撤销", en: "Revoked")
        case "APPEALING": return CheinCopy(zh: "申诉中", en: "Appeal in progress")
        case "CANCELLED": return CheinCopy(zh: "已取消", en: "Canceled")
        default: return CheinCopy(zh: "状态未知", en: "Unknown status")
        }
    }

    private static func sub(_ item: L16LiveBounty) -> BountySub {
        BountySub(
            id: item.id,
            platform: item.platform.isEmpty ? "—" : item.platform,
            status: statusCopy(item.statusKey),
            url: item.url,
            win: item.windowEnd.map { CheinCopy(zh: "统计窗口至 \($0)", en: "Stats window until \($0)") },
            note: item.note.map(L16LiveMap.same),
            // 申诉 asks for a written note (the app's VideoBountyAppealSheet), see `appealSheet`.
            canAppeal: item.canAppeal,
            canCancel: item.canCancel
        )
    }

    /// With an ops-link campaign the live page shows the submit form; without one it is the list only
    /// (`missing-param`, as the app page opened without a campaign).
    /// `refreshing`: pull to refresh, which keeps the shown content while reading and after a failed read.
    private func loadLive(refreshing: Bool = false) async {
        guard state == "normal", let data = L16Live.data else { return }
        live = true
        guard data.isSignedIn else { phase = "signed-out"; return }
        if !refreshing { phase = "loading" }
        let result = await data.bounties()
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let value):
            guard let rows = value.submissions else { phase = "error"; return }
            subs = rows.map(Self.sub)
            liveAccruals = value.accruals ?? []
            if let link {
                liveCampaign = (value.campaigns ?? []).first { $0.key == link.campaignKey }
                phase = "normal"
            } else {
                phase = rows.isEmpty && (value.accruals ?? []).isEmpty ? "empty" : "missing-param"
            }
        case .empty:
            subs = []
            liveAccruals = []
            phase = link == nil ? "empty" : "normal"
        case .failed(let message):
            if refreshing, message != "signed-out", message != "not-open" {
                bus.say(L16Network.loadFailed, lang: lang)
                return
            }
            phase = message == "signed-out" ? "signed-out" : "error"
        case .loading:
            break
        }
    }

    private func writeLive(_ id: String, done: CheinCopy, change: @escaping @MainActor (inout BountySub) -> Void) {
        guard let data = L16Live.data else { return }
        Task { @MainActor in
            let result: L16LiveWrite = await data.cancelBounty(id: id)
            switch result {
            case .done:
                update(id, change)
                bus.say(done, lang: lang)
                liveTick += 1
            case .rejected(let message):
                bus.say(L16LiveMap.message(message, fallback: CheinCopy(zh: "操作没有完成", en: "That didn't go through")), lang: lang)
            case .pending(let message):
                bus.say(L16LiveMap.message(message, fallback: CheinCopy(zh: "结果待确认，请稍后刷新", en: "Result pending; refresh later")), lang: lang)
            case .signedOut:
                phase = "signed-out"
            case .unavailable:
                bus.say(CheinCopy(zh: "暂时无法操作", en: "Not available right now"), lang: lang)
            }
        }
    }
    private var check: BountyCheck { evaluate(url) }
    private var formHint: CheinCopy {
        if phase == "invalid" { return CheinCopy(zh: "请填写视频链接", en: "Enter a video link") }
        if phase == "submit-error" { return CheinCopy(zh: "结果待确认，请刷新", en: "Result isn't confirmed yet. Refresh and try again") }
        return check.message
    }
    private var listPhase: Bool { ["normal", "submitting", "missing-param", "invalid", "submit-error", "appeal"].contains(phase) }

    var body: some View {
        L16Page(title: title, trail: {
            L16IconButton(systemName: "info.circle", label: CheinCopy(zh: "规则", en: "Rules")) { rules = true }
        }) {
            switch phase {
            case "signed-out":
                L16GrowStateBox(
                    symbol: "person",
                    title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                    detail: CheinCopy(zh: "登录后投稿", en: "Sign in to submit"),
                    actionTitle: CheinCopy(zh: "登录", en: "Sign in"),
                    action: { bus.push(CheinLink.to("login"), lang: lang) }
                )
            case "loading", "error", "empty", "missing-param", "submitting", "normal", "invalid", "submit-error", "appeal":
                if phase != "missing-param" && !(live && link == nil) {
                    form.l16GrowRise(0)
                        .padding(.top, -4)
                }
                L16BountyTabs(titles: [
                    CheinCopy(zh: "我的投稿", en: "My submissions"),
                    CheinCopy(zh: "播放与应计", en: "Plays and accruals"),
                ], index: $tab)
                .l16GrowRise(1)
                ZStack(alignment: .top) {
                    if tab == 0 {
                        submissions
                            .transition(.opacity)
                    } else {
                        accruals
                            .transition(.opacity)
                    }
                }
                .animation(CheinMotion.glass, value: tab)
                .padding(.top, -2)
            default:
                EmptyView()
            }
        }
        // Submissions come from the server: pull to read them again (not while one is being sent).
        .refreshable { if phase != "submitting" { await loadLive(refreshing: true) } }
        // The link and group fields: a scroll closes the keyboard.
        .scrollDismissesKeyboard(.interactively)
        .padding(.top, -6)
        .l16Sheet(isPresented: $rules) {
            L16Sheet(title: CheinCopy(zh: "视频悬赏规则", en: "Video bounty rules"), fits: true, onConfirm: { rules = false }) {
                Text(CheinCopy(zh: "拍摄主题路线的短视频并公开发布，提交视频页链接。审核通过后，按统计窗口内的有效播放量计算应计奖励。同一原视频在多个平台发布时，请填写同一个分组。", en: "Shoot a short video of the theme route and post it publicly, then submit the video page link. After approval, rewards are calculated from valid views in the stats window. If the same original video is posted on several platforms, enter the same group.").text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang)) { rules = false }
            }
        }
        .l16Sheet(isPresented: Binding<Bool>(get: { appealTarget != nil }, set: { if !$0 { appealTarget = nil } })) {
            appealSheet
        }
        .cheinResumesAfterSignIn($signInResume) { phase = $0 }
        .task(id: liveTick) { await loadLive() }
        .onAppear {
            if phase == "appeal" { appealTarget = "v2" }
        }
        .cheinHaptic(.success, trigger: submitted)
        .cheinHaptic(.light, trigger: linkCopied)
        .task(id: phase) {
            guard phase == "submitting", !didFinish, !live else { return }
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            guard !Task.isCancelled else { return }
            didFinish = true
            let name = platforms.first { $0.id == platform }?.name ?? "TikTok"
            let link = url.trimmingCharacters(in: .whitespacesAndNewlines)
            let id = "v\(subs.count + 1)-\(Int(Date().timeIntervalSince1970))"
            withAnimation(CheinMotion.push) {
                subs.insert(BountySub(id: id, platform: name, status: CheinCopy(zh: "已提交", en: "Submitted"), url: link.isEmpty ? "https://www.tiktok.com/@me/video/1" : link, win: nil, note: nil, canAppeal: false, canCancel: true), at: 0)
                fresh = id
                tab = 0
                url = ""
                group = ""
                phase = "normal"
            }
            submitted += 1
            bus.say(CheinCopy(zh: "投稿已提交，等待审核", en: "Submission sent, awaiting review"), lang: lang)
        }
    }

    // MARK: form (member-card)

    private var form: some View {
        L16Card {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
                Text(formTitle.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: CheinRadius.s)
                if !live || liveCampaign != nil {
                    L16DotStatus(word: CheinCopy(zh: "进行中", en: "In progress").text(lang), tone: CheinColor.success)
                }
            }
            if !live {
                // proto `.vb-stats`: the rate and the cap as two figures over their labels, not one sentence.
                HStack(alignment: .top, spacing: CheinRadius.s) {
                    bountyFigure("¥8", CheinCopy(zh: "每千次有效播放", en: "Per 1,000 valid plays"))
                    bountyFigure("¥400", CheinCopy(zh: "单条上限", en: "Cap per video"))
                }
                .padding(.horizontal, CheinRadius.s)
            } else if let formDetail {
                Text(formDetail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, -10)
            }
            L16Wrap(spacing: CheinRadius.xs) {
                ForEach(platforms) { item in
                    L16GrowChip(title: item.name, isOn: platform == item.id, outlined: true) {
                        withAnimation(CheinMotion.glass) { platform = item.id }
                    }
                }
            }
            .padding(.vertical, -4)
            VStack(alignment: .leading, spacing: CheinRadius.xs - 2) {
                entryField(CheinCopy(zh: "视频页链接", en: "Video page link"), text: $url, field: .url, limit: 512, errored: check.isError || phase == "invalid" || phase == "submit-error")
                Text(formHint.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle((check.isError || phase == "invalid" || phase == "submit-error") ? CheinColor.destructive : (check.ok ? CheinColor.success : CheinColor.textTertiary))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinRadius.xs / 2)
                    .contentTransition(.opacity)
                    .animation(CheinMotion.glass, value: check.message.zh)
            }
            entryField(CheinCopy(zh: "原视频分组（选填）", en: "Original video group (optional)"), text: $group, field: .group, limit: 64, errored: false)
                .padding(.top, -6)
            submit
                .padding(.top, -4)
        }
    }

    private func bountyFigure(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
            Text(value)
                .font(.cheinNumber(30, relativeTo: .title))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var formTitle: CheinCopy {
        guard live else { return CheinCopy(zh: "外滩夜行 · 12 月视频征集", en: "Bund Night Walk · December video call-out") }
        if let title = liveCampaign?.title { return L16LiveMap.same(title) }
        return CheinCopy(zh: "视频征集", en: "Video call-out")
    }

    private var formDetail: CheinCopy? {
        guard live else { return CheinCopy(zh: "每 1,000 有效播放 ¥8 · 单条上限 ¥400", en: "¥8 per 1,000 valid plays · ¥400 cap per video") }
        if let about = liveCampaign?.about { return L16LiveMap.same(about) }
        if let days = liveCampaign?.windowDays, days > 0 {
            return CheinCopy(zh: "审核通过后统计 \(days) 天播放", en: "Plays are counted for \(days) days after approval")
        }
        return nil
    }

    private func submitLive() {
        guard let data = L16Live.data, let link else { return }
        let link0 = url.trimmingCharacters(in: .whitespacesAndNewlines)
        let group0 = group.trimmingCharacters(in: .whitespacesAndNewlines)
        let platform0 = platform
        focus = nil
        phase = "submitting"
        Task { @MainActor in
            let result: L16LiveWrite = await data.submitBounty(campaignKey: link.campaignKey, topicID: link.topicID,
                                                               platform: platform0, url: link0, group: group0)
            switch result {
            case .done:
                phase = "normal"
                url = ""
                group = ""
                tab = 0
                submitted += 1
                bus.say(CheinCopy(zh: "投稿已提交，等待审核", en: "Submission sent, awaiting review"), lang: lang)
                liveTick += 1
            case .rejected(let message):
                phase = "normal"
                bus.say(L16LiveMap.message(message, fallback: CheinCopy(zh: "投稿提交失败", en: "The entry wasn't submitted")), lang: lang)
            case .pending(let message):
                phase = "normal"
                bus.say(L16LiveMap.message(message, fallback: CheinCopy(zh: "结果待确认，请稍后刷新", en: "Result pending; refresh later")), lang: lang)
                liveTick += 1
            case .signedOut:
                signInResume = "normal"
                phase = "signed-out"
            case .unavailable:
                phase = "normal"
                bus.say(CheinCopy(zh: "暂时无法投稿", en: "Submissions aren't available right now"), lang: lang)
            }
        }
    }

    @ViewBuilder
    private var submit: some View {
        if phase == "submitting" {
            ZStack {
                L16GrowSpinner(tint: CheinColor.primaryText)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.primaryFill, in: Capsule())
            .opacity(0.38)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "正在提交", en: "Submitting").text(lang)))
        } else {
            CheinButton(
                CheinCopy(zh: "提交投稿", en: "Submit entry").text(lang),
                enabled: check.ok
            ) {
                if live { submitLive(); return }
                focus = nil
                didFinish = false
                phase = "submitting"
            }
            .accessibilityValue(Text(disabledReason ?? ""))
            .animation(CheinMotion.glass, value: check.ok)
        }
    }

    private var disabledReason: String? {
        let value = url.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty {
            return CheinCopy(zh: "填写视频页链接后可以提交", en: "Enter the video page link to submit").text(lang)
        }
        if check.isError {
            return CheinCopy(zh: "先修正上面的链接", en: "Fix the link above first").text(lang)
        }
        return nil
    }

    private func entryField(_ placeholder: CheinCopy, text: Binding<String>, field: BountyField, limit: Int, errored: Bool) -> some View {
        let fill: Color = errored ? CheinColor.destructive.opacity(0.18) : (focus == field ? CheinColor.secondaryFill : CheinColor.secondaryFill.opacity(0.6))
        return TextField(placeholder.text(lang), text: text, prompt: Text.cheinPrompt(placeholder.text(lang)))
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            #if os(iOS)
            .textInputAutocapitalization(.never)
            .keyboardType(field == .url ? .URL : .default)
            .textContentType(field == .url ? .URL : nil)
            #endif
            .autocorrectionDisabled()
            .focused($focus, equals: field)
            .submitLabel(field == .url ? .next : .done)
            .onSubmit {
                if field == .url { focus = .group } else { focus = nil }
            }
            .padding(.horizontal, CheinRadius.m - 2)
            .frame(minHeight: CheinSpace.fieldHeight - CheinRadius.xs)
            .background(fill, in: CheinRadius.continuous(CheinRadius.s))
            .animation(CheinMotion.glass, value: errored)
            .animation(CheinMotion.glass, value: focus)
            .onChange(of: text.wrappedValue) { _, newValue in
                if newValue.count > limit {
                    text.wrappedValue = String(newValue.prefix(limit))
                }
            }
            .accessibilityLabel(Text(placeholder.text(lang)))
    }

    // MARK: submissions pane

    @ViewBuilder
    private var submissions: some View {
        switch phase {
        case "loading":
            L16GrowListBones()
        case "error":
            loadError
        case "empty":
            L16GrowStateBox(symbol: "video", title: CheinCopy(zh: "还没有投稿", en: "No submissions yet"))
        case "normal", "submitting", "missing-param":
            if subs.isEmpty {
                L16GrowStateBox(symbol: "video", title: CheinCopy(zh: "还没有投稿", en: "No submissions yet"))
            } else {
                L16Group {
                    ForEach(Array(subs.enumerated()), id: \.element.id) { index, sub in
                        submissionRow(sub, divider: index > 0)
                            .l16GrowSettle(delay: sub.id == fresh ? 0 : Double(index) * L16GrowMotion.riseStep)
                            .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                    }
                }
            }
        default:
            EmptyView()
        }
    }

    private var loadError: some View {
        L16GrowStateBox(
            symbol: "exclamationmark.triangle",
            title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
            detail: L16Network.detail,
            actionTitle: CheinCopy(zh: "重试", en: "Retry"),
            busy: true,
            action: {
                if live { liveTick += 1 } else { phase = "normal" }
            }
        )
    }

    private func submissionRow(_ sub: BountySub, divider: Bool) -> some View {
        // At the accessibility sizes 申诉 / 取消投稿 go under the text.
        (typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))
            : AnyLayout(HStackLayout(alignment: .center, spacing: CheinRadius.s))) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                Text("\(sub.platform) · \(sub.status.text(lang))")
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
                    .animation(CheinMotion.glass, value: sub.status.zh)
                Button {
                    L16GrowClipboard.copy(sub.url)
                    linkCopied += 1
                    bus.say(CheinCopy(zh: "已复制链接", en: "Link copied"), lang: lang)
                } label: {
                    Text(sub.url)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .underline(true, color: CheinColor.textTertiary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L16Press())
                .accessibilityLabel(Text(sub.url))
                .accessibilityHint(Text(CheinCopy(zh: "复制链接", en: "Copies the link").text(lang)))
                if let win = sub.win {
                    Text(win.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let note = sub.note {
                    Text(note.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if sub.canAppeal || sub.canCancel {
                VStack(alignment: .trailing, spacing: CheinRadius.xs) {
                    if sub.canAppeal {
                        L16GrowPill(title: CheinCopy(zh: "申诉", en: "Appeal").text(lang), kind: .secondary, haptic: .selection) {
                            askAppeal(sub.id)
                        }
                    }
                    if sub.canCancel {
                        dangerPill(CheinCopy(zh: "取消投稿", en: "Withdraw submission")) {
                            askCancel(sub.id)
                        }
                    }
                }
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.m - 2)
        .overlay(alignment: .top) {
            if divider {
                Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5).padding(.leading, CheinSpace.side)
            }
        }
        .animation(CheinMotion.pop, value: sub.canAppeal)
        .animation(CheinMotion.pop, value: sub.canCancel)
    }

    /// `.btn.danger.small`: red-tinted pill with red text; the tap carries the warning haptic.
    private func dangerPill(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        L16BountyDangerPill(title: title.text(lang), action: action)
    }

    /// 申诉 note sheet (app VideoBountyAppealSheet: required, at most 140 characters).
    private var appealSheet: some View {
        let trimmed = appealNote.trimmingCharacters(in: .whitespacesAndNewlines)
        return L16Sheet(
            title: CheinCopy(zh: "申诉", en: "Appeal"),
            fits: true,
            ready: !trimmed.isEmpty && !appealBusy,
            missing: CheinCopy(zh: "请写下申诉理由", en: "Write the reason for your appeal").text(lang),
            onConfirm: { sendAppeal() }
        ) {
            Text(CheinCopy(zh: "平台会重新审核这条投稿，结果以站内消息通知", en: "The platform will re-review this submission and notify you of the result by in-app message").text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            TextField(CheinCopy(zh: "说明理由", en: "Explain your reason").text(lang), text: $appealNote, prompt: Text.cheinPrompt(CheinCopy(zh: "说明理由", en: "Explain your reason").text(lang)), axis: .vertical)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(4...8)
                .padding(CheinRadius.m - 2)
                .background(CheinColor.secondaryFill.opacity(0.6), in: CheinRadius.continuous(CheinRadius.s))
                .onChange(of: appealNote) { _, value in
                    if value.count > 140 { appealNote = String(value.prefix(140)) }
                }
            CheinButton(CheinCopy(zh: "提交", en: "Submit").text(lang), enabled: !trimmed.isEmpty && !appealBusy) {
                sendAppeal()
            }
        }
        // No pull down while the appeal is being sent.
        .interactiveDismissDisabled(appealBusy)
    }

    private func sendAppeal() {
        guard let id = appealTarget, !appealBusy else { return }
        guard let data = L16Live.data else {
            appealTarget = nil
            appealNote = ""
            bus.say(CheinCopy(zh: "已提交申诉", en: "Appeal submitted"), lang: lang)
            return
        }
        let note = appealNote.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !note.isEmpty else { return }
        appealBusy = true
        Task { @MainActor in
            let result: L16LiveWrite = await data.appealBounty(id: id, note: note)
            appealBusy = false
            switch result {
            case .done:
                appealTarget = nil
                appealNote = ""
                update(id) { sub in
                    sub.status = CheinCopy(zh: "申诉中", en: "Appeal in progress")
                    sub.canAppeal = false
                }
                bus.say(CheinCopy(zh: "已提交申诉", en: "Appeal submitted"), lang: lang)
                liveTick += 1
            case .rejected(let message):
                bus.say(L16LiveMap.message(message, fallback: CheinCopy(zh: "申诉没有提交成功", en: "The appeal wasn't submitted")), lang: lang)
            case .pending(let message):
                appealTarget = nil
                bus.say(L16LiveMap.message(message, fallback: CheinCopy(zh: "结果待确认，请稍后刷新", en: "Result pending; refresh later")), lang: lang)
                liveTick += 1
            case .signedOut:
                appealTarget = nil
                signInResume = "normal"
                phase = "signed-out"
            case .unavailable:
                bus.say(CheinCopy(zh: "暂时无法申诉", en: "Appeals aren't available right now"), lang: lang)
            }
        }
    }

    private func askAppeal(_ id: String) {
        if live {
            appealNote = ""
            appealTarget = id
            return
        }
        bus.ask(L16DialogSpec(
            title: CheinCopy(zh: "申诉审核结果？", en: "Appeal review result?"),
            message: CheinCopy(zh: "平台会重新审核这条投稿，结果以站内消息通知", en: "The platform will re-review this submission and notify you of the result by in-app message"),
            confirm: CheinCopy(zh: "提交申诉", en: "Submit appeal"),
            onConfirm: {
                update(id) { sub in
                    sub.status = CheinCopy(zh: "申诉中", en: "Appeal in progress")
                    sub.canAppeal = false
                }
                bus.say(CheinCopy(zh: "已提交申诉", en: "Appeal submitted"), lang: lang)
            }
        ))
    }

    private func askCancel(_ id: String) {
        bus.ask(L16DialogSpec(
            title: CheinCopy(zh: "取消投稿", en: "Withdraw submission"),
            message: CheinCopy(zh: "取消后这条投稿不再参与悬赏", en: "This submission will no longer count toward the bounty"),
            confirm: CheinCopy(zh: "取消投稿", en: "Withdraw submission"),
            destructive: true,
            onConfirm: {
                if live {
                    writeLive(id, done: CheinCopy(zh: "已取消投稿", en: "Submission canceled")) { sub in
                        sub.status = CheinCopy(zh: "已取消", en: "Canceled")
                        sub.canCancel = false
                    }
                    return
                }
                update(id) { sub in
                    sub.status = CheinCopy(zh: "已取消", en: "Canceled")
                    sub.canCancel = false
                }
                bus.say(CheinCopy(zh: "已取消", en: "Canceled"), lang: lang)
            }
        ))
    }

    /// The prototype re-renders 40ms after the dialog closes; the row then changes in place.
    private func update(_ id: String, _ change: @escaping @MainActor (inout BountySub) -> Void) {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 40_000_000)
            guard let i = subs.firstIndex(where: { $0.id == id }) else { return }
            withAnimation(CheinMotion.pop) { change(&subs[i]) }
        }
    }

    // MARK: accruals pane

    @ViewBuilder
    private var accruals: some View {
        switch phase {
        case "loading":
            L16GrowListBones()
        case "error":
            loadError
        case "empty":
            L16GrowStateBox(symbol: "tray", title: CheinCopy(zh: "还没有应计记录", en: "No accrual records yet"))
        case "normal", "submitting", "missing-param":
            if let liveAccruals {
                if liveAccruals.isEmpty {
                    L16GrowStateBox(symbol: "tray", title: CheinCopy(zh: "还没有应计记录", en: "No accrual records yet"))
                } else {
                    L16Group {
                        ForEach(Array(liveAccruals.enumerated()), id: \.offset) { index, row in
                            accrual(row.amount ?? "—", row.views.map { L16Format.grouped($0) } ?? "—",
                                    row.groupViews.map { L16Format.grouped($0) } ?? "—",
                                    CheinCopy(zh: "应计", en: "Accrued"), index: index)
                        }
                    }
                }
            } else {
                L16Group {
                    accrual("¥96.00", "12,040", "12,040", CheinCopy(zh: "已入账", en: "Credited"), index: 0)
                    accrual("¥18.40", "2,300", "5,120", CheinCopy(zh: "统计中", en: "Calculating"), index: 1)
                }
            }
        default:
            EmptyView()
        }
    }

    private func accrual(_ amount: String, _ plays: String, _ groupTotal: String, _ status: CheinCopy, index: Int) -> some View {
        Button {
            bus.push(CheinLink.to("points-history"), lang: lang)
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    Text(amount)
                        .font(.chein(.body, weight: .medium).monospacedDigit())
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(CheinCopy(zh: "有效播放 \(plays) · 同组合计 \(groupTotal)", en: "Valid plays \(plays) · Group total \(groupTotal)").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(status.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
            .overlay(alignment: .top) {
                if index > 0 {
                    Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5).padding(.leading, CheinSpace.side)
                }
            }
        }
        .buttonStyle(L16Press())
        .l16GrowSettle(delay: Double(index) * L16GrowMotion.riseStep)
    }

    // MARK: validation (M.inp.vbUrl)

    private func evaluate(_ raw: String) -> BountyCheck {
        let hint = CheinCopy(zh: "只支持 https 公开链接", en: "Only public https links are supported")
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { return BountyCheck(message: hint, ok: false, isError: false) }
        if !value.hasPrefix("https://") { return BountyCheck(message: hint, ok: false, isError: true) }
        if subs.contains(where: { $0.url == value }) {
            return BountyCheck(message: CheinCopy(zh: "这条视频已经投过稿", en: "This video has already been submitted"), ok: false, isError: true)
        }
        let any = platforms.contains { value.range(of: $0.pattern, options: .regularExpression) != nil }
        if !any {
            let looksLike = value.range(of: "tiktok|instagram|youtu", options: .regularExpression) != nil
            if looksLike {
                return BountyCheck(message: CheinCopy(zh: "请填写视频页链接，不是主页链接", en: "Enter the video page link, not the profile link"), ok: false, isError: true)
            }
            return BountyCheck(message: CheinCopy(zh: "只支持 TikTok、Instagram Reels、YouTube", en: "Only TikTok, Instagram Reels, and YouTube are supported"), ok: false, isError: true)
        }
        let selected = platforms.first { $0.id == platform } ?? platforms[0]
        if value.range(of: selected.pattern, options: .regularExpression) == nil {
            return BountyCheck(message: CheinCopy(zh: "链接与所选平台不一致", en: "Link doesn't match the selected platform"), ok: false, isError: true)
        }
        return BountyCheck(message: CheinCopy(zh: "链接可以提交", en: "Link can be submitted"), ok: true, isError: false)
    }
}

private struct L16BountyDangerPill: View {
    let title: String
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinRadius.m - 2)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.destructive.opacity(0.16), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(L16Press())
        .cheinHaptic(.light, trigger: taps)
    }
}
