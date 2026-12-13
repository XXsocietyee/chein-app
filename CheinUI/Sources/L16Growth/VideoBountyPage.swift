import SwiftUI
import CheinDesign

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

private enum BountyAsk: Identifiable {
    case appeal(String)
    case cancel(String)
    var id: String {
        switch self {
        case .appeal(let sub): "appeal-\(sub)"
        case .cancel(let sub): "cancel-\(sub)"
        }
    }
}

struct VideoBountyPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var platform = "tiktok"
    @State private var url = ""
    @State private var group = ""
    @State private var tab = 0
    @State private var rules = false
    @State private var rulesClose = 0
    @State private var ask: BountyAsk?
    @State private var didFinish = false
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

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var title: CheinCopy { CheinCopy(zh: "视频悬赏", en: "Video bounty") }
    private var check: BountyCheck { evaluate(url) }
    private var networkDetail: CheinCopy { CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment.") }

    var body: some View {
        L16Page(title: title, trail: {
            L16IconButton(systemName: "info.circle", label: CheinCopy(zh: "规则", en: "Rules")) { rules = true }
        }) {
            switch phase {
            case "signed-out":
                L16Status(
                    symbol: "person",
                    title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                    detail: CheinCopy(zh: "登录后投稿并查看应计奖励", en: "Sign in to submit entries and view accrued rewards"),
                    actionTitle: CheinCopy(zh: "登录", en: "Sign in")
                ) { bus.push(CheinLink.to("login"), lang: lang) }
            case "loading", "error", "empty", "missing-param", "submitting", "normal":
                if phase != "missing-param" { form }
                L16FillTabs(titles: [
                    CheinCopy(zh: "我的投稿", en: "My submissions"),
                    CheinCopy(zh: "播放与应计", en: "Plays and accruals"),
                ], index: $tab)
                if tab == 0 { submissions } else { accruals }
            default:
                EmptyView()
            }
        }
        .l16EdgeBack(enabled: !rules && ask == nil)
        .overlay {
            ZStack {
                if rules {
                    L16MotionSheet(dismissSignal: rulesClose, onDismiss: { rules = false }) {
                        L16HeadedSheet(title: CheinCopy(zh: "视频悬赏规则", en: "Video bounty rules")) {
                            Text(CheinCopy(zh: "拍摄主题路线的短视频并公开发布，提交视频页链接。审核通过后，按统计窗口内的有效播放量计算应计奖励。同一原视频在多个平台发布时，请填写同一个分组。", en: "Shoot a short video of the theme route and post it publicly, then submit the video page link. After approval, rewards are calculated from valid views in the stats window. If the same original video is posted on several platforms, enter the same group.").text(lang))
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                            CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang)) { rulesClose += 1 }
                        }
                    }
                }
                if let ask {
                    bountyDialog(ask)
                }
            }
        }
        .task(id: phase) {
            guard phase == "submitting", !didFinish else { return }
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            guard !Task.isCancelled else { return }
            didFinish = true
            let name = platforms.first { $0.id == platform }?.name ?? "TikTok"
            let link = url.trimmingCharacters(in: .whitespacesAndNewlines)
            subs.insert(BountySub(id: "v\(subs.count + 1)", platform: name, status: CheinCopy(zh: "已提交", en: "Submitted"), url: link.isEmpty ? "https://www.tiktok.com/@me/video/1" : link, win: nil, note: nil, canAppeal: false, canCancel: true), at: 0)
            phase = "normal"
            bus.say(CheinCopy(zh: "投稿已提交，等待审核", en: "Submission sent, awaiting review"), lang: lang)
        }
    }

    private var form: some View {
        L16Card {
            HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                Text(CheinCopy(zh: "外滩夜行 · 12 月视频征集", en: "Bund Night Walk · December video call-out").text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                L16Tag(text: CheinCopy(zh: "进行中", en: "In progress").text(lang), tone: .success)
            }
            Text(CheinCopy(zh: "每 1,000 有效播放 ¥8 · 单条上限 ¥400", en: "¥8 per 1,000 valid plays · ¥400 cap per video").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            L16Wrap(spacing: CheinRadius.s) {
                ForEach(platforms) { item in
                    CheinChip(item.name, isOn: platform == item.id) {
                        platform = item.id
                    }
                }
            }
            entryField(CheinCopy(zh: "视频页链接", en: "Video page link"), text: $url, limit: 512, errored: check.isError)
            Text(check.message.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(check.isError ? CheinColor.destructive : (check.ok ? CheinColor.success : CheinColor.textTertiary))
                .fixedSize(horizontal: false, vertical: true)
            entryField(CheinCopy(zh: "原视频分组（选填）", en: "Original video group (optional)"), text: $group, limit: 64, errored: false)
            if phase == "submitting" {
                ProgressView()
                    .tint(CheinColor.primaryText)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Capsule())
            } else {
                CheinButton(CheinCopy(zh: "提交投稿", en: "Submit entry").text(lang), enabled: check.ok) {
                    didFinish = false
                    phase = "submitting"
                }
                .opacity(check.ok ? 1 : 0.38)
                if !check.ok {
                    Text(check.message.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func entryField(_ placeholder: CheinCopy, text: Binding<String>, limit: Int, errored: Bool) -> some View {
        TextField(placeholder.text(lang), text: text)
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            #if os(iOS)
            .textInputAutocapitalization(.never)
            #endif
            .autocorrectionDisabled()
            .frame(minHeight: CheinSpace.fieldHeight)
            .padding(.horizontal, CheinSpace.side)
            .background(errored ? CheinColor.sealInk.opacity(0.18) : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
            .onChange(of: text.wrappedValue) { _, newValue in
                if newValue.count > limit {
                    text.wrappedValue = String(newValue.prefix(limit))
                }
            }
    }

    @ViewBuilder
    private var submissions: some View {
        switch phase {
        case "loading":
            L16Skeleton()
        case "error":
            L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "读取失败", en: "Couldn't load"), detail: networkDetail, actionTitle: CheinCopy(zh: "重试", en: "Retry")) { phase = "normal" }
        case "empty":
            L16Status(symbol: "video", title: CheinCopy(zh: "还没有投稿", en: "No submissions yet"))
        case "normal", "submitting", "missing-param":
            if subs.isEmpty {
                L16Status(symbol: "video", title: CheinCopy(zh: "还没有投稿", en: "No submissions yet"))
            } else {
                L16Group {
                    ForEach(subs) { sub in
                        submissionRow(sub)
                    }
                }
            }
        default:
            EmptyView()
        }
    }

    private func submissionRow(_ sub: BountySub) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text("\(sub.platform) · \(sub.status.text(lang))")
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                L16HitButton {
                    bus.say(CheinCopy(zh: "已复制链接", en: "Link copied"), lang: lang)
                } label: {
                    Text(sub.url)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                }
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
            if sub.canAppeal || sub.canCancel {
                VStack(alignment: .trailing, spacing: CheinRadius.s) {
                    if sub.canAppeal {
                        compactButton(CheinCopy(zh: "申诉", en: "Appeal"), danger: false) {
                            ask = .appeal(sub.id)
                        }
                    }
                    if sub.canCancel {
                        compactButton(CheinCopy(zh: "取消投稿", en: "Withdraw submission"), danger: true) {
                            ask = .cancel(sub.id)
                        }
                    }
                }
            }
        }
        .padding(CheinSpace.side)
        .l16Settle()
    }

    @ViewBuilder
    private func bountyDialog(_ ask: BountyAsk) -> some View {
        switch ask {
        case .appeal(let id):
            L16MotionDialog(
                title: CheinCopy(zh: "申诉审核结果？", en: "Appeal review result?"),
                message: CheinCopy(zh: "平台会重新审核这条投稿，结果以站内消息通知", en: "The platform will re-review this submission and notify you of the result by in-app message"),
                confirm: CheinCopy(zh: "提交申诉", en: "Submit appeal"),
                onConfirm: {
                    if let i = subs.firstIndex(where: { $0.id == id }) {
                        subs[i].status = CheinCopy(zh: "申诉中", en: "Appeal in progress")
                        subs[i].canAppeal = false
                    }
                    bus.say(CheinCopy(zh: "已提交申诉", en: "Appeal submitted"), lang: lang)
                },
                onDismiss: { self.ask = nil }
            )
        case .cancel(let id):
            L16MotionDialog(
                title: CheinCopy(zh: "取消这条投稿？", en: "Withdraw this submission?"),
                message: CheinCopy(zh: "取消后不再统计播放，也不能恢复", en: "Plays will no longer be counted after canceling, and it can't be restored"),
                confirm: CheinCopy(zh: "取消投稿", en: "Withdraw submission"),
                destructive: true,
                onConfirm: {
                    if let i = subs.firstIndex(where: { $0.id == id }) {
                        subs[i].status = CheinCopy(zh: "已取消", en: "Canceled")
                        subs[i].canCancel = false
                    }
                    bus.say(CheinCopy(zh: "已取消投稿", en: "Submission canceled"), lang: lang)
                },
                onDismiss: { self.ask = nil }
            )
        }
    }

    private func compactButton(_ title: CheinCopy, danger: Bool, action: @escaping () -> Void) -> some View {
        L16HitButton(haptic: danger ? .warning : .selection, action: action) {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(danger ? CheinColor.destructive : CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(danger ? CheinColor.sealInk.opacity(0.16) : CheinColor.secondaryFill, in: Capsule())
        }
    }

    @ViewBuilder
    private var accruals: some View {
        switch phase {
        case "loading":
            L16Skeleton()
        case "error":
            L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "读取失败", en: "Couldn't load"), detail: networkDetail, actionTitle: CheinCopy(zh: "重试", en: "Retry")) { phase = "normal" }
        case "empty":
            L16Status(symbol: "tray", title: CheinCopy(zh: "还没有应计记录", en: "No accrual records yet"))
        case "normal", "submitting", "missing-param":
            L16Group {
                accrual("¥96.00", "12,040", "12,040", CheinCopy(zh: "已入账", en: "Credited"))
                accrual("¥18.40", "2,300", "5,120", CheinCopy(zh: "统计中", en: "Calculating"))
            }
        default:
            EmptyView()
        }
    }

    private func accrual(_ amount: String, _ plays: String, _ groupTotal: String, _ status: CheinCopy) -> some View {
        L16HitButton {
            bus.push(CheinLink.to("points-history"), lang: lang)
        } label: {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(amount)
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(CheinCopy(zh: "有效播放 \(plays) · 同组合计 \(groupTotal)", en: "Valid plays \(plays) · Group total \(groupTotal)").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: CheinSpace.side)
                Text(status.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
        }
        .l16Settle()
    }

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
