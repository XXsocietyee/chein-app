import CheinRoute
import SwiftUI
import CheinAssets
import CheinDesign

/// Merchant side, always light (OWNER-DECISIONS #12): `CheinColor` is the light merchant palette in this file.
private typealias CheinColor = L18TpmInk

// Prototype: proto/pages/topic-template/topic.js · topic-merchant-info (MI_STATE, sheets pick/rules/qr/progress/chapter,
// nav + quick-action menus) and topic-merchant-apply (maErrors, maCal, maPics, sheets poi/cal/time).

fileprivate enum L18TpmInfoSheet: String, Identifiable {
    case rules, qr, progress, chapter, pick, share, navMenu, qaMenu
    var id: String { rawValue }
    var kind: L18SheetKind { self == .navMenu || self == .qaMenu ? .menu : .sheet }
}

fileprivate enum L18TpmInfoAsk: Equatable { case accept, decline, leave, support }

fileprivate struct L18TpmQuick: Identifiable {
    var id: String
    var icon: String
    var title: CheinCopy
}

struct TopicMerchantInfoScreen: View {
    var state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @State private var live: String
    @State private var toast: L18TpmToastItem?
    @State private var opened: String?
    @State private var sheet: L18TpmInfoSheet?
    @State private var ask: L18Ask<L18TpmInfoAsk>?
    @State private var tab = 0
    @State private var pickChapter = 1
    @State private var pickGame: String?
    @State private var pickTaps = 0
    @State private var salesPaused = false
    @State private var pastHero = false
    @State private var acceptedTick = 0
    @State private var pushed: L18Route?
    /// Live: the merchant's side of the topic (`L18PublishData.l18MerchantTopic`); nil keeps the sample topic.
    @State private var liveInfo: L18MerchantTopicInfo?
    private let params: [String: String]

    // v36 --ink3 on the elevated card surface.
    private static let cardDetail = CheinColor.textPrimary.opacity(0.63)

    private static let space = "tp-merchant-info-scroll"
    private static let heroHeight: CGFloat = CheinSpace.sectionTop * 10
    private static let topicTitle = CheinCopy(zh: "老建筑年份线索", en: "Old Building Date Hunt")
    private static let chapterTitle = CheinCopy(zh: "第二章 · 消失的钟楼", en: "Chapter 2 · The vanished clock tower")

    init(state: String, params: [String: String] = [:]) {
        #if DEBUG
        // `@live` (host-states.txt): the signed-in app's own view with scripted answers.
        let start: (state: String, params: [String: String]) = L18LiveSample.install(pageID: "topic-merchant-info", state: state, params: params) ?? (state, params)
        #else
        let start: (state: String, params: [String: String]) = (state, params)
        #endif
        self.state = start.state
        self.params = start.params
        _live = State(initialValue: start.state == "normal" && CheinData.resolve(L18PublishData.self) != nil ? "loading" : start.state)
    }

    private var topicTitleCopy: CheinCopy {
        guard let liveInfo, !liveInfo.title.isEmpty else { return Self.topicTitle }
        return CheinCopy(zh: liveInfo.title, en: liveInfo.title)
    }

    private var chapterTitleCopy: CheinCopy {
        guard let liveInfo else { return Self.chapterTitle }
        let text: String = liveInfo.chapterTitle.isEmpty ? liveInfo.nodeName : liveInfo.chapterTitle
        return text.isEmpty ? CheinCopy(zh: "本站", en: "This stop") : CheinCopy(zh: text, en: text)
    }

    /// The theme's window as the project page writes it (`12月13日 – 1月31日`); nil leaves the line out.
    private var liveDates: CheinCopy? {
        guard let liveInfo else { return CheinCopy(zh: "12月13日 – 12月31日", en: "Dec 13 – Dec 31") }
        return L18MerchantDates.range(start: liveInfo.start, end: liveInfo.end)
    }

    /// 邀请你承接 while the invitation is open; once it is accepted (承接中) the approved page's 我承接的.
    private var kicker: CheinCopy {
        live == "done"
            ? CheinCopy(zh: "我承接的 · \(chapterTitleCopy.zh)", en: "You're hosting · \(chapterTitleCopy.en)")
            : CheinCopy(zh: "邀请你承接 · \(chapterTitleCopy.zh)", en: "You're invited to host · \(chapterTitleCopy.en)")
    }

    private var showsChrome: Bool { ["normal", "done", "closed", "rejected", "loading"].contains(live) }
    private var hasBar: Bool { ["normal", "done", "closed", "rejected"].contains(live) }

    private var moreAction: (() -> Void)? {
        guard showsChrome else { return nil }
        return { sheet = .navMenu }
    }

    private var statusTitle: CheinCopy {
        if liveInfo != nil {
            switch live {
            case "done": return CheinCopy(zh: "承接中", en: "Hosting")
            case "closed": return CheinCopy(zh: "已结束", en: "Ended")
            case "rejected": return CheinCopy(zh: "未通过", en: "Not approved")
            default: return CheinCopy(zh: "待主办确认", en: "Awaiting organizer confirmation")
            }
        }
        return switch live {
        case "done": CheinCopy(zh: "承接中", en: "Being taken")
        case "closed": CheinCopy(zh: "已拒绝邀请", en: "Invite declined")
        case "rejected": CheinCopy(zh: "未通过", en: "Didn't pass")
        default: CheinCopy(zh: "待接受邀请", en: "Awaiting invite acceptance")
        }
    }

    private var statusSub: CheinCopy {
        if let liveInfo {
            switch live {
            case "done": return CheinCopy(zh: "玩家可到店核销", en: "Players can redeem in store")
            case "closed": return CheinCopy(zh: "本期承接已结束", en: "This hosting period has ended")
            case "rejected":
                let reason: String = liveInfo.reason.isEmpty ? "主办方未填写原因" : liveInfo.reason
                return CheinCopy(zh: reason, en: liveInfo.reason.isEmpty ? "The organizer gave no reason" : reason)
            default: return CheinCopy(zh: "报名已提交，等待主办方确认", en: "Sign-up sent. Waiting for the organizer to confirm")
            }
        }
        return switch live {
        case "done": CheinCopy(zh: "玩家可到店核销", en: "Players can redeem in store")
        case "closed": CheinCopy(zh: "可随时重新申请承接其他章节", en: "You can reapply to take on other chapters anytime")
        case "rejected": CheinCopy(zh: "门店照片与承接说明不一致，请补充现场照片后重新提交", en: "The store photo doesn't match the hosting note. Add on-site photos and resubmit")
        default: CheinCopy(zh: "主办方邀请你承接「第二章 · 消失的钟楼」", en: "The organizer invites you to take on \"Chapter 2 · The Vanished Clock Tower\"")
        }
    }

    private var statusDot: Color {
        switch live {
        case "done": CheinColor.success
        case "rejected": CheinColor.destructive
        case "closed": CheinColor.textSecondary
        default: CheinColor.warning
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            CheinColor.ground.ignoresSafeArea()
            content
            if let box = ask {
                L18TpmDialog(
                    title: box.title,
                    message: box.message,
                    confirm: box.confirm,
                    danger: box.danger,
                    onConfirm: { confirm(box.action) },
                    onCancel: { ask = nil }
                )
                .zIndex(2)
            }
        }
        .l18TpmNav(nil, onBack: goBack, onMore: moreAction)
        .l18Stage(item: $sheet, kind: { $0.kind }) { sheetBody($0) }
        .l18TpmToast($toast, bottom: hasBar ? CheinSpace.cta + CheinSpace.sectionTop : CheinSpace.sectionTop)
        .l18SwipeGuard(sheet == nil && ask == nil && pushed == nil)
        .onChange(of: state) { _, next in withAnimation(CheinMotion.pop) { live = next } }
        .cheinHaptic(.success, trigger: acceptedTick)
        .accessibilityIdentifier(opened ?? "topic-merchant-info")
        .task {
            // Live: the page's own gate (L18MerchantGate), then the topic's merchant side.
            guard state == "normal", CheinData.resolve(L18PublishData.self) != nil else { return }
            await loadLive()
        }
        .l18Push($pushed)
        .l18TpmMerchant()
    }

    // MARK: states

    @ViewBuilder
    private var content: some View {
        switch live {
        case "loading":
            loading
        case "error":
            // Prototype r2: R.error() — 加载失败 / 检查网络后重试 / 重试.
            L18Cuv.error {
                if CheinData.resolve(L18PublishData.self) != nil, state == "normal" {
                    Task { @MainActor in await loadLive() }
                } else {
                    withAnimation(CheinMotion.pop) { live = "normal" }
                }
            }
        case "missing-param":
            L18Cuv(
                icon: "link",
                title: CheinCopy(zh: "链接已失效", en: "This link no longer works"),
                button: CheinCopy(zh: "去我的项目", en: "Go to My projects")
            ) { open("my-projects") }
        case "signed-out":
            L18Cuv.signedOut { open("login") }
        case "no-permission":
            // Prototype r2 noPerm: lock, the reason, 请联系管理员开通, 去我的.
            L18Cuv(
                icon: "lock.fill",
                title: CheinCopy(zh: "这条邀请只对受邀商家开放", en: "Only the invited merchant can open this"),
                detail: CheinCopy(zh: "请联系管理员开通", en: "Ask an admin for access"),
                button: CheinCopy(zh: "去我的", en: "Go to Me")
            ) { open("me") }
        default:
            loaded
        }
    }

    /// Prototype r2: R.skeleton('detail') — hero, title, line, three icon rows.
    private var loading: some View {
        ScrollView { L18R2Skeleton(kind: .detail) }
            .scrollDisabled(true)
    }

    /// r2 topic-merchant-info (H, merchant light): stamp cover with its seal, kicker / title / status line, four round
    /// actions, 我的章节供给 key-values, 核销, the chapter, the topic, and one docked action pair.
    private var loaded: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                hero
                head
                if live == "rejected" {
                    rejectBox
                        .transition(.l18TpmInsert)
                }
                quickActions
                L18TpmSection(
                    title: CheinCopy(zh: "我的章节供给", en: "My supply"),
                    trailing: CheinCopy(zh: "进度", en: "Progress"),
                    onTrailing: { sheet = .progress }
                )
                .padding(.top, CheinRadius.s)
                supplyBox
                    .padding(.top, CheinRadius.xs)
                // Counts the server did not send are left out, never shown as 0.
                if liveInfo?.countsKnown != false {
                    L18TpmSection(
                        title: CheinCopy(zh: "核销", en: "Check-ins"),
                        trailing: CheinCopy(zh: "台账", en: "Ledger"),
                        onTrailing: { open("income-detail") }
                    )
                    .padding(.top, CheinRadius.s)
                    metrics
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinRadius.xs)
                }
                L18TpmSection(title: CheinCopy(zh: "承接章节", en: "Your chapter"))
                    .padding(.top, CheinRadius.s)
                assignedCard
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs)
                L18TpmSection(title: CheinCopy(zh: "主题内容", en: "Theme"))
                    .padding(.top, CheinRadius.s)
                if liveInfo == nil {
                    L18TpmTabs(items: [CheinCopy(zh: "站点", en: "Stops"), CheinCopy(zh: "任务向导", en: "Guide")], selection: $tab)
                        .padding(.horizontal, CheinSpace.side)
                }
                Group {
                    if tab == 0 || liveInfo != nil {
                        detailPane.transition(.opacity)
                    } else {
                        guidePane.transition(.opacity)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.xs)
                .animation(CheinMotion.glass, value: tab)
            }
            .padding(.bottom, CheinSpace.titleToContent)
            .animation(CheinMotion.pop, value: live)
        }
        // Pull to refresh (live only): the topic is read again while the page stays.
        .refreshable { await refreshLive() }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomActions
        }
    }

    /// r2 `R.cta`: 婉拒 (quiet) + 接受邀请 while the invitation waits; one primary otherwise. A live page has none (its
    /// one action was 联系主办, which has no organizer to reach).
    @ViewBuilder
    private var bottomActions: some View {
        if liveInfo == nil {
            prototypeActions
        }
    }

    private var prototypeActions: some View {
        HStack(spacing: CheinRadius.s - 2) {
            if liveInfo == nil && live == "normal" {
                CheinCapsuleButton(CheinCopy(zh: "婉拒", en: "Decline").text(lang), kind: .secondary, haptic: .light) { askDecline() }
                    .frame(maxWidth: 88)
                CheinCapsuleButton(CheinCopy(zh: "接受邀请", en: "Accept").text(lang)) { askAccept() }
            } else {
                primaryButton
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .padding(.bottom, CheinRadius.xs)
        .cheinBottomFade(overlapping: CheinRadius.s)
    }

    private func askAccept() {
        ask = L18Ask(
            title: CheinCopy(zh: "接受合作邀请？", en: "Accept this invitation?"),
            message: CheinCopy(zh: "按 ¥8/核销人次结算，开售后条款锁定。", en: "¥8 per check-in; terms lock when sales open."),
            confirm: CheinCopy(zh: "接受", en: "Accept"),
            cancel: L18Copy.cancel,
            danger: false,
            action: .accept
        )
    }

    private func askDecline() {
        ask = L18Ask(
            title: CheinCopy(zh: "婉拒这条邀请？", en: "Decline this invitation?"),
            message: CheinCopy(zh: "婉拒后主办方会邀请其他商家承接本章。", en: "The organizer will invite another merchant for this chapter."),
            confirm: CheinCopy(zh: "婉拒", en: "Decline"),
            cancel: L18Copy.cancel,
            danger: true,
            action: .decline
        )
    }

    // MARK: hero + head

    /// r2 `R.hero`: the cover as a stamp, inset from the edges, with the chapter seal over its lower right corner.
    private var hero: some View {
        // 12-20 parity: the reference shows the chapter's picture (消失的钟楼) full width, without a paper border.
        L18LivePicture(path: liveInfo.map(\.coverURL) ?? Self.chapterCover)
            .aspectRatio(5 / 4, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .clipShape(CheinRadius.continuous(2))
            .overlay(alignment: .bottomTrailing) {
                CheinSeal(sealGlyph, size: 52, rotation: -8)
                    .offset(x: CheinRadius.s, y: CheinRadius.s)
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.s)
            .padding(.top, CheinRadius.xs)
            .accessibilityHidden(true)
    }

    /// The seal carries one character of the chapter name (prototype: 钟 for 消失的钟楼).
    private var sealGlyph: String {
        guard liveInfo != nil else { return "钟" }
        let name: String = chapterTitleCopy.zh.components(separatedBy: "·").last ?? chapterTitleCopy.zh
        let trimmed: String = name.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "承" : String(trimmed.prefix(1))
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs - 2) {
            L18TpmLabel(
                copy: kicker,
                style: .footnote,
                weight: .semibold,
                color: CheinColor.textSecondary
            )
            Text(topicTitleCopy.text(lang))
                .font(L18Serif.font(30, relativeTo: .title))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: CheinRadius.xs - 2) {
                Circle()
                    .fill(statusDot)
                    .frame(width: 7, height: 7)
                    .accessibilityHidden(true)
                L18TpmLabel(copy: statusTitle, style: .subhead, weight: .medium, color: CheinColor.textSecondary)
                    .contentTransition(.opacity)
                if let dates = liveDates {
                    L18TpmLabel(copy: dates, style: .subhead, weight: .medium, color: CheinColor.textSecondary)
                        .padding(.leading, CheinRadius.s)
                }
            }
            .accessibilityElement(children: .combine)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.titleToContent + 4)
    }

    private var rejectBox: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            L18TpmLabel(copy: CheinCopy(zh: "未通过原因", en: "Reason for rejection"), style: .footnote, weight: .semibold, color: CheinColor.destructive)
            L18TpmLabel(copy: statusSub, style: .footnote, color: CheinColor.textSecondary)
        }
        .padding(CheinRadius.s + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.destructive.opacity(0.12), in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    // MARK: quick actions

    private var quick: [L18TpmQuick] {
        let all: [L18TpmQuick] = [
            L18TpmQuick(id: "host", icon: "bubble.left.fill", title: CheinCopy(zh: "联系主办", en: "Contact organizer")),
            L18TpmQuick(id: "rules", icon: "doc.text.fill", title: CheinCopy(zh: "玩法规则", en: "Gameplay rules")),
            live == "done"
                ? L18TpmQuick(id: "scan", icon: "camera.fill", title: CheinCopy(zh: "扫码核销", en: "Scan to redeem"))
                : L18TpmQuick(id: "qr", icon: "qrcode", title: CheinCopy(zh: "打卡码", en: "Check-in code")),
            L18TpmQuick(id: "more", icon: "ellipsis", title: L18Copy.more)
        ]
        // Live: no check-in code or scan-to-redeem read yet (needs contract); the sample QR and its toasts stay off.
        // No 联系主办 either: the read carries no organizer, and im-chat without a conversation is the sample chat.
        return liveInfo == nil ? all : all.filter { $0.id != "qr" && $0.id != "scan" && $0.id != "host" }
    }

    private var quickActions: some View {
        // At accessibility sizes the round actions stack instead of squeezing their labels.
        let layout: AnyLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinRadius.s))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CheinRadius.xs))
        return layout {
            ForEach(quick) { item in
                Button {
                    runQuick(item.id)
                } label: {
                    VStack(spacing: CheinRadius.xs) {
                        Image(systemName: item.icon)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: 56, height: 56)
                            .background(CheinColor.surface, in: Circle())
                        L18TpmLabel(copy: item.title, style: .footnote, weight: .semibold, align: .center)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L18PressStyle(scale: 0.92))
                .accessibilityLabel(item.title.text(lang))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.titleToContent)
    }

    private func runQuick(_ id: String) {
        switch id {
        case "host":
            if liveInfo != nil {
                open("im-chat")
            } else {
                open("im-chat", params: ["with": "城瘾官方"])
            }
        case "rules":
            sheet = .rules
        case "scan":
            report(CheinCopy(zh: "已打开扫码核销", en: "Scan-to-redeem opened"))
        case "qr":
            sheet = .qr
        default:
            sheet = .qaMenu
        }
    }

    // MARK: sections

    private func sectionHeader(_ copy: CheinCopy) -> some View {
        L18TpmLabel(copy: copy, style: .body, weight: .semibold)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.titleToContent - 2)
            .padding(.bottom, CheinRadius.xs + 2)
            .accessibilityAddTraits(.isHeader)
    }

    private var redeemHeader: some View {
        HStack(alignment: .center) {
            L18TpmLabel(copy: CheinCopy(zh: "核销", en: "Redeem"), style: .body, weight: .semibold)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CheinSpace.side)
            Button {
                open("income-detail")
            } label: {
                L18TpmLabel(copy: CheinCopy(zh: "台账", en: "Ledger"), style: .footnote, color: live == "closed" ? CheinColor.accent : CheinColor.textSecondary)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L18PressStyle(scale: 0.94))
            .accessibilityLabel(CheinCopy(zh: "打开核销台账", en: "Open redemption ledger").text(lang))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, live == "closed" ? 0 : CheinSpace.titleToContent - CheinRadius.s - 2)
    }

    /// r2 `supply` key-values; manage actions (done / rejected / closed) follow under the card.
    private var supplyBox: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L18TpmGroup {
                L18TpmKeyValue(key: CheinCopy(zh: "章节", en: "Chapter"), value: chapterTitleCopy, top: false)
                if liveInfo == nil {
                    L18TpmKeyValue(key: CheinCopy(zh: "结算", en: "Payout"), value: CheinCopy(zh: "¥8 / 核销人次", en: "¥8 per check-in"))
                }
                if live == "done", liveInfo == nil {
                    L18TpmKeyValue(key: CheinCopy(zh: "本期剩余", en: "Left this run"), value: CheinCopy(zh: "32 人次", en: "32 check-ins"))
                }
                L18TpmKeyValue(key: CheinCopy(zh: "票款", en: "Ticket money"), value: CheinCopy(zh: "主办方收取", en: "Collected by organizer"))
            }
            if live != "normal" || liveInfo != nil {
                L18TpmWrap(spacing: CheinRadius.xs) {
                    supplyActions
                }
                .padding(.horizontal, CheinSpace.side)
                .id(live)
                .transition(.l18TpmInsert)
            }
        }
    }

    @ViewBuilder
    private var supplyActions: some View {
        if let liveInfo {
            // Live: 修改并重新提交 opens the registration edit (`.updateRegistration`, the old screen's primary action
            // for a rejected sign-up). Accept / decline / pause / leave stay unwired (handoff/GROK-N3-REPORT.md);
            // nothing here pretends to write.
            if live == "rejected", liveInfo.canResubmit, liveInfo.registrationID > 0 {
                L18TpmSmallButton(title: CheinCopy(zh: "修改并重新提交", en: "Edit and resubmit"), primary: true) {
                    openApply(edit: true, params: ["registrationId": String(liveInfo.registrationID)])
                }
            }
        } else if live == "normal" {
            L18TpmSmallButton(title: CheinCopy(zh: "接受邀请", en: "Accept invitation"), primary: true) {
                ask = L18Ask(
                    title: CheinCopy(zh: "接受合作邀请？", en: "Accept collaboration invite?"),
                    message: CheinCopy(zh: "接受后按「章节供给 · ¥8/核销人次」结算，开售后条款锁定。", en: "After acceptance, settled at \"chapter supply · ¥8 per redeemed visitor.\" Terms lock once sales open."),
                    confirm: CheinCopy(zh: "接受邀请", en: "Accept invitation"),
                    cancel: L18Copy.cancel,
                    danger: false,
                    action: .accept
                )
            }
            L18TpmSmallButton(title: CheinCopy(zh: "拒绝邀请", en: "Decline invitation"), haptic: .light) {
                ask = L18Ask(
                    title: CheinCopy(zh: "拒绝这条邀请？", en: "Decline this invitation?"),
                    message: CheinCopy(zh: "拒绝后主办方会邀请其他商家承接本章。", en: "If declined, the organizer will invite other merchants to take this chapter."),
                    confirm: CheinCopy(zh: "拒绝邀请", en: "Decline invitation"),
                    cancel: L18Copy.cancel,
                    danger: true,
                    action: .decline
                )
            }
        } else if live == "done" {
            L18TpmSmallButton(title: CheinCopy(zh: "填写实际供给", en: "Enter actual supply"), haptic: .light) {
                openApply(edit: true)
            }
            L18TpmSmallButton(title: CheinCopy(zh: "暂停新售", en: "Pause new sales"), on: salesPaused, haptic: .selection) {
                salesPaused.toggle()
                report(salesPaused
                    ? CheinCopy(zh: "已暂停新售", en: "New sales paused")
                    : CheinCopy(zh: "已关闭暂停新售", en: "New sales resumed"))
            }
            L18TpmSmallButton(title: CheinCopy(zh: "退出供给", en: "Leave supply"), haptic: .light) {
                ask = L18Ask(
                    title: CheinCopy(zh: "退出供给？", en: "Leave supply?"),
                    message: CheinCopy(zh: "退出后玩家将不能在本站核销权益。", en: "After leaving, players can no longer redeem benefits at this stop."),
                    confirm: CheinCopy(zh: "退出供给", en: "Leave supply"),
                    cancel: L18Copy.cancel,
                    danger: true,
                    action: .leave
                )
            }
        } else if live == "rejected" {
            L18TpmSmallButton(title: CheinCopy(zh: "修改并重新提交", en: "Edit and resubmit"), primary: true) {
                openApply(edit: true)
            }
        } else {
            L18TpmSmallButton(title: CheinCopy(zh: "申请承接其他章节", en: "Apply to host other chapters"), haptic: .light) {
                sheet = .pick
            }
        }
    }

    private var metrics: some View {
        let done = live == "done"
        let total: Int = liveInfo?.total ?? (done ? 42 : 0)
        let verified: Int = liveInfo?.verified ?? (done ? 14 : 0)
        let waiting: Int = liveInfo.map { max(0, $0.total - $0.verified) } ?? (done ? 6 : 0)
        return HStack(spacing: 0) {
            metric(waiting, CheinCopy(zh: "待我核销", en: "Awaiting my redemption"))
            verticalLine
            metric(verified, CheinCopy(zh: "我已核销", en: "I've redeemed"))
            verticalLine
            metric(total, CheinCopy(zh: "本场总人数", en: "Total people this session"))
        }
        .padding(.vertical, CheinRadius.s + 2)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private var verticalLine: some View {
        Rectangle().fill(CheinColor.secondaryFill).frame(width: 0.5)
    }

    private func metric(_ value: Int, _ title: CheinCopy) -> some View {
        VStack(spacing: CheinRadius.xs / 4) {
            Text("\(value)")
                .font(.chein(.title2, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .contentTransition(.numericText(value: Double(value)))
            L18TpmLabel(copy: title, style: .caption, color: CheinColor.textTertiary, align: .center)
        }
        .padding(.horizontal, CheinRadius.xs / 2)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var assignedCard: some View {
        Button {
            // Live: the chapter story sheet is prototype copy; there is no chapter story read yet.
            if liveInfo == nil { sheet = .chapter }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                ZStack {
                    L18LivePicture(path: liveInfo.map(\.coverURL) ?? Self.chapterCover)
                    LinearGradient(colors: [Color.clear, CheinColor.textPrimary.opacity(0.4)], startPoint: .top, endPoint: .bottom)
                }
                .frame(height: CheinSpace.rowHeight * 2 - CheinRadius.xs / 2)
                .clipped()
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L18TpmLabel(copy: CheinCopy(zh: "当前承接章节", en: "Chapter currently taken"), style: .caption, color: CheinColor.textTertiary)
                        .tracking(1)
                    L18TpmLabel(copy: chapterTitleCopy, style: .body, weight: .semibold)
                    if let liveInfo {
                        let place: String = [liveInfo.nodeName, liveInfo.nodeAddress].filter { !$0.isEmpty }.joined(separator: " · ")
                        if !place.isEmpty {
                            L18TpmLabel(copy: CheinCopy(zh: place, en: place), style: .footnote, color: CheinColor.textSecondary)
                        }
                    } else {
                        L18TpmLabel(copy: CheinCopy(zh: "上海音乐厅 · 延安东路 523 号", en: "Shanghai Concert Hall · 523 Yan'an East Road"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    if liveInfo == nil {
                    HStack {
                        L18TpmLabel(copy: CheinCopy(zh: "分润比例", en: "Payout ratio"), style: .footnote, color: CheinColor.textTertiary)
                        Spacer(minLength: CheinSpace.side)
                        L18TpmLabel(copy: CheinCopy(zh: "¥8 / 核销人次", en: "¥8 / redeemed visit"), style: .footnote, weight: .semibold)
                    }
                    .padding(.top, CheinRadius.s - 2)
                    .overlay(alignment: .top) { Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5) }
                    .padding(.top, CheinRadius.s - 2)
                    }
                }
                .padding(.vertical, CheinRadius.s)
                .padding(.horizontal, CheinSpace.side)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L18PressStyle(scale: 0.98))
        .accessibilityHint(Text(CheinCopy(zh: "查看本章剧情与玩法", en: "See this chapter's story and game").text(lang)))
    }

    // MARK: panes

    private var detailPane: some View {
        VStack(alignment: .leading, spacing: 0) {
            paneHeading(topicTitleCopy)
                .padding(.top, CheinSpace.side - CheinSpace.titleToContent)
            if let liveInfo {
                L18TpmLabel(copy: CheinCopy(zh: liveInfo.about.isEmpty ? "主办方还没有填写主题介绍" : liveInfo.about,
                                         en: liveInfo.about.isEmpty ? "The organizer hasn't written a theme intro yet" : liveInfo.about),
                         style: .subhead, color: CheinColor.textSecondary)
                    .lineSpacing(CheinRadius.xs / 2)
            } else {
                L18TpmLabel(copy: CheinCopy(zh: "沿着城市年轮，找到建筑细节与街区故事", en: "Read the city's growth rings in building details and street stories"), style: .subhead, color: CheinColor.textSecondary)
                    .lineSpacing(CheinRadius.xs / 2)
            }
            if liveInfo == nil {
            Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5).padding(.top, CheinSpace.side + 4)
            paneHeading(CheinCopy(zh: "节点介绍", en: "Stop intro"))
            VStack(spacing: 0) {
                ForEach(Array(Self.stops.enumerated()), id: \.offset) { index, stop in
                    Button {
                        open("template-detail", params: ["id": stop.gameID])
                    } label: {
                        HStack(spacing: CheinRadius.s) {
                            CheinPicture(stop.cover)
                                .frame(width: CheinSpace.rowHeight + CheinSpace.titleToContent + 2, height: CheinSpace.rowHeight - 2)
                                .clipShape(CheinRadius.continuous(CheinRadius.xs))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                                L18TpmLabel(copy: stop.game, style: .subhead)
                                HStack(spacing: CheinRadius.xs) {
                                    L18TpmLabel(copy: stop.people, style: .caption, color: CheinColor.textTertiary)
                                    L18TpmLabel(copy: CheinCopy(zh: "\(stop.mins)分钟", en: "\(stop.mins) min"), style: .caption, color: CheinColor.textTertiary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "chevron.right")
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                                .accessibilityHidden(true)
                        }
                        .padding(.vertical, CheinRadius.xs + 2)
                        .overlay(alignment: .top) {
                            if index > 0 { Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5) }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L18PressStyle(scale: 0.98))
                    .accessibilityIdentifier(stop.id)
                }
            }
            .padding(.vertical, CheinRadius.xs / 2)
            .padding(.horizontal, CheinRadius.s + 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            paneHeading(CheinCopy(zh: "主题介绍", en: "Theme intro"))
            L18TpmLabel(copy: Self.themeStory, style: .subhead, color: CheinColor.textSecondary)
                .lineSpacing(CheinRadius.xs / 2)
            L18TpmBullets(
                title: CheinCopy(zh: "活动内容", en: "Event content"),
                items: [
                    CheinCopy(zh: "3 章 · 6 个站点 · 6 个玩法", en: "3 chapters · 6 stops · 6 games"),
                    CheinCopy(zh: "语音导览", en: "Audio guide"),
                    CheinCopy(zh: "通关勋章", en: "Clear badge"),
                    CheinCopy(zh: "通关后可领一张优惠券", en: "Get a coupon after you clear it")
                ]
            )
            .padding(.top, CheinSpace.side)
            }
        }
    }

    private func paneHeading(_ copy: CheinCopy) -> some View {
        L18TpmLabel(copy: copy, style: .body, weight: .semibold)
            .padding(.top, CheinSpace.titleToContent)
            .padding(.bottom, CheinRadius.s)
            .accessibilityAddTraits(.isHeader)
    }

    private var guidePane: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(Self.guide.enumerated()), id: \.offset) { index, chapter in
                L18TpmLabel(copy: chapter.title, style: .subhead, weight: .semibold)
                    .padding(.top, CheinSpace.side + 2)
                    .padding(.bottom, CheinRadius.xs - 2)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: CheinRadius.s) {
                    guideMeta("clock", CheinCopy(zh: "约 \(chapter.minutes) 分钟", en: "About \(chapter.minutes) min"))
                    guideMeta("mappin", CheinCopy(zh: "\(chapter.stops.count) 个节点", en: cheinCount(chapter.stops.count, "stop", "stops")))
                    guideMeta("person.2", CheinCopy(zh: "\(chapter.stops.count) 个玩法", en: "\(cheinCount(chapter.stops.count, "game", "games"))"))
                }
                .padding(.bottom, CheinRadius.xs)
                L18TpmLabel(copy: chapter.story, style: .footnote, color: CheinColor.textSecondary)
                    .lineSpacing(CheinRadius.xs / 2)
                ForEach(Array(chapter.stops.enumerated()), id: \.offset) { offset, stop in
                    HStack(spacing: CheinRadius.xs) {
                        Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5)
                        L18TpmLabel(copy: CheinCopy(zh: "第 \(index * 2 + offset + 1) 站", en: "Stop \(index * 2 + offset + 1)"), style: .caption, color: CheinColor.textTertiary)
                            .fixedSize()
                        Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5)
                    }
                    .padding(.top, CheinRadius.s)
                    .padding(.bottom, CheinRadius.xs)
                    Button {
                        open("poi-detail", params: ["id": stop.id])
                    } label: {
                        CheinPicture(stop.image)
                            .frame(maxWidth: .infinity)
                            .frame(height: CheinSpace.rowHeight * 2 + CheinSpace.titleToContent + 2)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                            .contentShape(CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(L18PressStyle(scale: 0.98))
                    .accessibilityLabel(stop.name.text(lang))
                    Text("\(Text(stop.name.text(lang)).foregroundColor(CheinColor.textPrimary).bold()) · \(stop.addr.text(lang))")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, CheinRadius.xs - 2)
                }
            }
        }
        .padding(.top, CheinRadius.xs)
    }

    private func guideMeta(_ icon: String, _ copy: CheinCopy) -> some View {
        HStack(spacing: CheinRadius.xs / 2) {
            Image(systemName: icon).font(.chein(.caption)).accessibilityHidden(true)
            L18TpmLabel(copy: copy, style: .caption, color: CheinColor.textTertiary)
        }
        .foregroundStyle(CheinColor.textTertiary)
    }

    @ViewBuilder
    private var primaryButton: some View {
        if liveInfo != nil {
            // Live: resubmit (registration edit), scan-to-redeem and the progress sheet are not wired from this
            // page yet; the one live action is reaching the organizer.
            CheinCapsuleButton(CheinCopy(zh: "联系主办", en: "Contact organizer").text(lang), haptic: .light) {
                open("im-chat")
            }
        } else {
            primaryPrototypeButton
        }
    }

    @ViewBuilder
    private var primaryPrototypeButton: some View {
        switch live {
        case "normal":
            CheinCapsuleButton(CheinCopy(zh: "承接进度", en: "Taker progress").text(lang), haptic: .light) { sheet = .progress }
        case "closed":
            CheinCapsuleButton(CheinCopy(zh: "申请承接", en: "Apply to host").text(lang), haptic: .light) { sheet = .pick }
        case "rejected":
            CheinCapsuleButton(CheinCopy(zh: "修改并重新提交", en: "Edit and resubmit").text(lang)) {
                openApply(edit: true)
            }
        default:
            CheinCapsuleButton(CheinCopy(zh: "去核销", en: "Redeem").text(lang)) {
                report(CheinCopy(zh: "已打开扫码核销", en: "Scan-to-redeem opened"))
            }
        }
    }

    // MARK: sheets

    @ViewBuilder
    private func sheetBody(_ kind: L18TpmInfoSheet) -> some View {
        switch kind {
        case .navMenu:
            L18ActionList(
                title: L18Copy.more,
                items: [
                    L18MenuItem(id: "share", title: CheinCopy(zh: "分享主题", en: "Share theme")),
                    L18MenuItem(id: "host", title: CheinCopy(zh: "联系主办", en: "Contact organizer")),
                    L18MenuItem(id: "player", title: CheinCopy(zh: "查看玩家主题页", en: "View player theme page")),
                    L18MenuItem(id: "report", title: CheinCopy(zh: "举报", en: "Report"), destructive: true)
                ]
                // Live: no 联系主办 (no organizer in the read) and no 举报 here: the report page confirms members only
                // (L16 ReportPages), and the topic is reported on its player page (查看玩家主题页 → topic-detail).
                .filter { (item: L18MenuItem) -> Bool in liveInfo == nil || (item.id != "host" && item.id != "report") },
                onPick: { pickNav($0.id) },
                onCancel: { sheet = nil }
            )
        case .qaMenu:
            L18ActionList(
                title: L18Copy.more,
                // Live: no 退出承接 (it ends in a support chat that a live app cannot open).
                items: [
                    L18MenuItem(id: "progress", title: CheinCopy(zh: "承接进度", en: "Taker progress")),
                    L18MenuItem(id: "ledger", title: CheinCopy(zh: "分润明细", en: "Payout details")),
                    L18MenuItem(id: "earn", title: CheinCopy(zh: "全部收益", en: "All earnings")),
                    L18MenuItem(id: "leave", title: CheinCopy(zh: "退出承接", en: "Leave hosting"), destructive: true)
                ].filter { (item: L18MenuItem) -> Bool in liveInfo == nil || item.id != "leave" },
                onPick: { pickQuickMenu($0.id) },
                onCancel: { sheet = nil }
            )
        case .share:
            L18ShareSheet(message: CheinCopy(zh: "\(topicTitleCopy.zh) · 城瘾", en: "\(topicTitleCopy.en) · Chein"))
                .l18Sheet(full: false)
        case .rules:
            sheetFrame(CheinCopy(zh: "玩法规则", en: "Gameplay rules")) {
                L18TpmLabel(copy: CheinCopy(zh: "玩家到店出示通行证，你在「扫码核销」里扫一下即可完成核销。每核销 1 人次，按合作条款结算。", en: "Players show their pass in store, and you just scan it in “Scan to redeem” to complete redemption. Each redeemed visit is settled under the partnership terms."), style: .footnote, color: CheinColor.textSecondary)
                    .lineSpacing(CheinRadius.xs / 2)
                L18TpmBullets(
                    title: CheinCopy(zh: "退出与暂停规则", en: "Leave and pause rules"),
                    items: [
                        CheinCopy(zh: "场次开始前 3 天可申请退出", en: "You can request to leave until 3 days before the session starts"),
                        CheinCopy(zh: "开始后不能退出或暂停", en: "Can't exit or pause after starting"),
                        CheinCopy(zh: "紧急情况请联系客服", en: "In an emergency, contact support")
                    ]
                )
                .padding(.top, CheinRadius.xs)
                CheinCapsuleButton(L18Copy.gotIt.text(lang), kind: .secondary, haptic: .light) { sheet = nil }
                    .padding(.top, CheinRadius.s + 2)
            }
        case .qr:
            sheetFrame(CheinCopy(zh: "本站打卡码", en: "This stop's check-in code")) {
                // `.topic-template-mi-qr`: 200 × 200 white tile, 150 pt code, margin 6 auto 10.
                Image(systemName: "qrcode")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinSpace.sectionTop * 5, height: CheinSpace.sectionTop * 5)
                    .padding(CheinSpace.titleToContent + 1)
                    .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.m))
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinRadius.xs - 2)
                    .padding(.bottom, CheinRadius.xs / 4)
                    .accessibilityLabel(CheinCopy(zh: "本站打卡码", en: "This stop's check-in code").text(lang))
                L18TpmLabel(copy: CheinCopy(zh: "长期有效，可保存后张贴", en: "Valid long term. Save it to post"), style: .caption, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CheinRadius.xs)
                // The code is a placeholder symbol and nothing is written to Photos: previews only.
                if CheinData.samplesAllowed {
                    CheinCapsuleButton(CheinCopy(zh: "保存到相册", en: "Save to Photos").text(lang), haptic: .success) {
                        sheet = nil
                        report(L18Copy.savedPhotos)
                    }
                }
            }
        case .progress:
            sheetFrame(CheinCopy(zh: "承接进度", en: "Taker progress")) {
                progressSteps
                CheinCapsuleButton(L18Copy.close.text(lang), kind: .secondary, haptic: .light) { sheet = nil }
            }
        case .chapter:
            sheetFrame(Self.chapterTitle) {
                subheading(CheinCopy(zh: "本章剧情", en: "This chapter's story"), top: 0)
                L18TpmLabel(copy: CheinCopy(zh: "钟楼在 1937 年停摆。沿着钟声曾经传到的街道，找到它留下的痕迹。", en: "The clock tower stopped in 1937. Follow the streets the bell once reached and find the traces it left."), style: .footnote, color: CheinColor.textSecondary)
                    .lineSpacing(CheinRadius.xs / 2)
                subheading(CheinCopy(zh: "这一站玩什么", en: "What to play at this stop"))
                L18TpmBullets(
                    title: CheinCopy(zh: "音乐角落", en: "Music corner"),
                    items: [
                        CheinCopy(zh: "玩家在上海音乐厅门口听一段旋律，说出曲名换线索卡", en: "Players listen to a melody outside Shanghai Concert Hall and name the song to get a clue card"),
                        CheinCopy(zh: "玩家可获得：探索值 +20", en: "Players earn: Exploration +20")
                    ]
                )
                CheinCapsuleButton(CheinCopy(zh: "打开剧情与玩法", en: "Open story & gameplay").text(lang)) {
                    closeThen { open("template-detail", params: ["id": "g1"]) }
                }
                .padding(.top, CheinRadius.s + 2)
            }
        case .pick:
            pickSheet
        }
    }

    private func sheetFrame<C: View>(_ title: CheinCopy, @ViewBuilder _ inner: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L18TpmSheetHeader(title: title, onClose: { sheet = nil })
                .padding(.bottom, CheinRadius.s + 2)
            // The rules and chapter text scroll when large text makes them taller than the sheet.
            ScrollView {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    inner()
                }
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                .padding(.bottom, CheinSpace.titleToContent)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .l18Sheet(full: false)
        .l18TpmSheetGround()
    }

    private func subheading(_ copy: CheinCopy, top: CGFloat = CheinRadius.s + 2) -> some View {
        L18TpmLabel(copy: copy, style: .footnote, color: CheinColor.textTertiary)
            .padding(.top, top)
            .padding(.horizontal, CheinRadius.xs / 2)
            .accessibilityAddTraits(.isHeader)
    }

    private enum StepTone { case done, now, bad, idle }

    private var progressRows: [(CheinCopy, StepTone, CheinCopy)] {
        if let liveInfo {
            // Live: only the topic's own dates are known; no invented step dates.
            // `12月13日` as the approved steps write it; never the server's `2026-12-13`.
            let start: CheinCopy = L18MerchantDates.single(liveInfo.start) ?? CheinCopy(zh: "待定", en: "TBD")
            let end: CheinCopy = L18MerchantDates.single(liveInfo.end) ?? CheinCopy(zh: "待定", en: "TBD")
            let none = CheinCopy(zh: "", en: "")
            switch live {
            case "done":
                return [
                    (CheinCopy(zh: "报名已提交", en: "Sign-up submitted"), .done, none),
                    (CheinCopy(zh: "审核通过", en: "Approved"), .done, none),
                    (CheinCopy(zh: "开始接待", en: "Start hosting"), .now, start),
                    (CheinCopy(zh: "结束", en: "End"), .idle, end)
                ]
            case "rejected":
                return [
                    (CheinCopy(zh: "报名已提交", en: "Sign-up submitted"), .done, none),
                    (CheinCopy(zh: "审核未通过", en: "Not approved"), .bad, none),
                    (CheinCopy(zh: "开始接待", en: "Start hosting"), .idle, start)
                ]
            default:
                return [
                    (CheinCopy(zh: "报名已提交", en: "Sign-up submitted"), .done, none),
                    (CheinCopy(zh: "待主办确认", en: "Awaiting organizer confirmation"), .now, CheinCopy(zh: "进行中", en: "In progress")),
                    (CheinCopy(zh: "开始接待", en: "Start hosting"), .idle, start),
                    (CheinCopy(zh: "结束", en: "End"), .idle, end)
                ]
            }
        }
        switch live {
        case "done":
            return [
                (CheinCopy(zh: "报名已提交", en: "Sign-up submitted"), .done, CheinCopy(zh: "12月1日", en: "Dec 1")),
                (CheinCopy(zh: "审核通过", en: "Approved"), .done, CheinCopy(zh: "12月3日", en: "Dec 3")),
                (CheinCopy(zh: "开始接待", en: "Start hosting"), .now, CheinCopy(zh: "12月13日", en: "Dec 13")),
                (CheinCopy(zh: "结束", en: "End"), .idle, CheinCopy(zh: "12月31日", en: "Dec 31"))
            ]
        case "rejected":
            return [
                (CheinCopy(zh: "报名已提交", en: "Sign-up submitted"), .done, CheinCopy(zh: "12月1日", en: "Dec 1")),
                (CheinCopy(zh: "审核未通过", en: "Not approved"), .bad, CheinCopy(zh: "12月2日", en: "Dec 2")),
                (CheinCopy(zh: "开始接待", en: "Start hosting"), .idle, CheinCopy(zh: "待定", en: "TBD"))
            ]
        default:
            return [
                (CheinCopy(zh: "主办方发出邀请", en: "Organizer sent an invitation"), .done, CheinCopy(zh: "12月9日", en: "Dec 9")),
                (CheinCopy(zh: "等你接受", en: "Waiting for you to accept"), .now, CheinCopy(zh: "进行中", en: "In progress")),
                (CheinCopy(zh: "开始接待", en: "Start hosting"), .idle, CheinCopy(zh: "待定", en: "TBD")),
                (CheinCopy(zh: "结束", en: "End"), .idle, CheinCopy(zh: "待定", en: "TBD"))
            ]
        }
    }

    private var progressSteps: some View {
        let rows = progressRows
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(alignment: .top, spacing: CheinRadius.s) {
                    Circle()
                        .fill(stepColor(row.1))
                        .frame(width: CheinRadius.s, height: CheinRadius.s)
                        .background {
                            if row.1 == .now {
                                Circle()
                                    .fill(CheinColor.warning.opacity(0.25))
                                    .frame(width: CheinRadius.s + CheinRadius.xs, height: CheinRadius.s + CheinRadius.xs)
                            }
                        }
                        .padding(.top, CheinRadius.xs / 2)
                        .accessibilityHidden(true)
                    L18TpmLabel(copy: row.0, style: .subhead, weight: .medium)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    L18TpmLabel(copy: row.2, style: .caption, color: CheinColor.textTertiary)
                }
                .padding(.bottom, CheinSpace.side)
                .overlay(alignment: .topLeading) {
                    if index < rows.count - 1 {
                        Rectangle()
                            .fill(CheinColor.secondaryFill)
                            .frame(width: 1)
                            .padding(.top, CheinRadius.s + CheinRadius.xs - 2)
                            .padding(.leading, CheinRadius.s / 2 - 0.5)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func stepColor(_ tone: StepTone) -> Color {
        switch tone {
        case .done: CheinColor.success
        case .now: CheinColor.warning
        case .bad: CheinColor.destructive
        case .idle: CheinColor.secondaryFill
        }
    }

    private var pickSheet: some View {
        VStack(spacing: 0) {
            L18TpmSheetHeader(title: CheinCopy(zh: "申请承接章节", en: "Apply to host chapter"), onClose: { sheet = nil })
                .padding(.bottom, CheinRadius.xs)
            ScrollView {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    subheading(CheinCopy(zh: "选择章节", en: "Choose a chapter"))
                    ForEach(Array(Self.pickChapters.enumerated()), id: \.offset) { index, chapter in
                        pickOption(on: pickChapter == index, label: chapter.title) {
                            pickChapter = index
                        } content: {
                            L18TpmLabel(copy: chapter.title, style: .subhead, weight: .semibold)
                            L18TpmLabel(copy: chapter.fit, style: .caption, color: CheinColor.textTertiary)
                            L18TpmLabel(copy: chapter.perk, style: .caption, color: CheinColor.textTertiary)
                            L18TpmLabel(copy: chapter.floor, style: .caption, color: CheinColor.textTertiary)
                        }
                    }
                    subheading(CheinCopy(zh: "选择玩法模板", en: "Choose a game mode template"))
                    ForEach(Self.pickGames) { game in
                        pickOption(on: pickGame == game.id, label: game.title) {
                            pickGame = game.id
                        } content: {
                            L18TpmLabel(copy: game.title, style: .subhead, weight: .semibold)
                            L18TpmLabel(copy: game.sub, style: .caption, color: CheinColor.textTertiary)
                        }
                    }
                    CheinCapsuleButton(CheinCopy(zh: "下一步 · 填报名", en: "Next · Fill in sign-up").text(lang)) {
                        closeThen { openApply(edit: false, params: ["chapter": String(pickChapter), "tpl": pickGame ?? ""]) }
                    }
                    .disabled(pickGame == nil)
                    .padding(.top, CheinRadius.xs)
                    if pickGame == nil {
                        L18TpmLabel(copy: CheinCopy(zh: "先选择玩法模板", en: "Choose a game mode template first"), style: .footnote, color: CheinColor.textSecondary)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.titleToContent)
                .animation(CheinMotion.glass, value: pickGame)
            }
        }
        .cheinHaptic(.selection, trigger: pickTaps)
        .l18Sheet()
        .l18TpmSheetGround()
    }

    private func pickOption<C: View>(on: Bool, label: CheinCopy, action: @escaping () -> Void, @ViewBuilder content: () -> C) -> some View {
        Button {
            pickTaps += 1
            withAnimation(CheinMotion.glass) { action() }
        } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2 - 1) {
                content()
            }
            .padding(CheinRadius.s + 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.m))
            .overlay {
                CheinRadius.continuous(CheinRadius.m)
                    .strokeBorder(on ? CheinColor.textPrimary : Color.clear, lineWidth: 1.5)
            }
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L18PressStyle(scale: 0.98))
        .accessibilityLabel(Text(lang == .en ? "Choose \(label.en)" : "选择 \(label.zh)"))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: actions

    private func pickNav(_ id: String) {
        switch id {
        case "share":
            swap(to: .share)
        case "host":
            closeThen { open("im-chat") }
        case "player":
            if let liveInfo, liveInfo.topicID > 0 {
                closeThen { open("topic-detail", params: ["id": String(liveInfo.topicID)]) }
            } else {
                closeThen { open("topic-detail") }
            }
        default:
            closeThen { open("report") }
        }
    }

    private func pickQuickMenu(_ id: String) {
        switch id {
        case "progress":
            swap(to: .progress)
        case "ledger":
            closeThen { open("income-detail") }
        case "earn":
            closeThen { open("earnings") }
        default:
            closeThen {
                ask = L18Ask(
                    title: CheinCopy(zh: "联系客服申请退出？", en: "Contact support to request leaving?"),
                    message: CheinCopy(zh: "场次开始前 3 天可申请退出，开始后不能退出或暂停。", en: "You can request to leave until 3 days before the session starts. After it starts, you can't leave or pause."),
                    confirm: CheinCopy(zh: "联系客服", en: "Contact support"),
                    cancel: L18Copy.cancel,
                    danger: false,
                    action: .support
                )
            }
        }
    }

    private func confirm(_ action: L18TpmInfoAsk) {
        ask = nil
        switch action {
        case .accept:
            withAnimation(CheinMotion.pop) { live = "done" }
            acceptedTick += 1
            report(CheinCopy(zh: "已接受邀请，开始承接", en: "Invitation accepted. Hosting is on"))
        case .decline:
            withAnimation(CheinMotion.pop) { live = "closed" }
            report(CheinCopy(zh: "已拒绝邀请", en: "Invite declined"))
        case .leave:
            report(CheinCopy(zh: "已提交退出申请", en: "Exit request submitted"))
        case .support:
            open("im-chat")
        }
    }

    /// Live: the page's own gate, then `l18MerchantTopic`. Without a topic id the page shows missing-param.
    /// Pull to refresh: only the live page (state normal, like the first read) reads again.
    private func refreshLive() async {
        guard state == "normal" else { return }
        await loadLive(quiet: true)
    }

    /// `quiet` (pull to refresh): the topic stays on screen while it is read again; a failed read keeps it.
    private func loadLive(quiet: Bool = false) async {
        guard let data = CheinData.resolve(L18PublishData.self) else { return }
        let shown: Bool = quiet && liveInfo != nil
        if !shown { live = "loading" }
        guard let gate = await L18MerchantGate.liveState(page: "topic-merchant-info", initial: state, params: params) else { return }
        guard gate == "load" else {
            live = gate
            return
        }
        let topicID: Int = L18MerchantGate.l18ID(params, "topicId", "topic", "id")
        let result: CheinLoad<L18MerchantTopicInfo> = await data.l18MerchantTopic(topicID: topicID)
        // A connection or server failure keeps the topic and says so; the gate above and .empty (no permission) still
        // change the page.
        if shown, case .failed = result {
            report(L18Refresh.failed)
            return
        }
        switch result {
        case .loaded(let info):
            liveInfo = info
            withAnimation(CheinMotion.pop) { live = info.state }
        case .empty:
            liveInfo = nil
            live = "no-permission"
        case .failed:
            liveInfo = nil
            live = "error"
        default:
            break
        }
    }

    private func openApply(edit: Bool, params: [String: String] = [:]) {
        L18TpmApplyEdit.requested = edit
        var all = params
        if let liveInfo {
            all["topicId"] = String(liveInfo.topicID)
            if liveInfo.nodeID > 0 { all["nodeId"] = String(liveInfo.nodeID) }
        }
        if edit { all["edit"] = "1" }
        open("topic-merchant-apply", params: all)
    }

    /// Pushes the page the prototype wires with `data-push` / `P.nav.push` (this lane's or another lane's).
    private func open(_ pageID: String, params: [String: String] = [:]) {
        opened = CheinLink.to(pageID)
        pushed = L18Route(pageID, params: params)
    }

    /// The prototype closes the menu, waits for it to leave (320 ms), then opens the next layer.
    private func swap(to next: L18TpmInfoSheet) {
        sheet = nil
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 360_000_000)
            sheet = next
        }
    }

    private func closeThen(_ run: @escaping () -> Void) {
        sheet = nil
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 320_000_000)
            run()
        }
    }

    private func goBack() {
        opened = "back"
        l18Leave(popAction, dismiss)
    }

    private func report(_ copy: CheinCopy) { toast = L18TpmToastItem(copy: copy) }

    // MARK: data

    struct Stop: Identifiable {
        var id: String
        var gameID: String
        var game: CheinCopy
        var people: CheinCopy
        var mins: Int
        /// The matched game's own cover (`D.games[...].cover`).
        var cover: String
    }

    struct GuideStop {
        var id: String
        var name: CheinCopy
        var addr: CheinCopy
        /// `TD.nodeImgs[n.id]`.
        var image: String
    }

    /// `D.topics[0].cover` and `TD.chapterImgs[1]`.
    static let topicCover = "topic-template/covers/topic-old-movie.jpg"
    static let chapterCover = "topic-template/covers/topic-time-pollution.jpg"

    struct GuideChapter {
        var title: CheinCopy
        var story: CheinCopy
        var minutes: Int
        var stops: [GuideStop]
    }

    struct PickChapter {
        var title: CheinCopy
        var fit: CheinCopy
        var perk: CheinCopy
        var floor: CheinCopy
    }

    struct PickGame: Identifiable {
        var id: String
        var title: CheinCopy
        var sub: CheinCopy
    }

    static let themeStory = CheinCopy(
        zh: "1937 年的一个清晨，城里的钟楼一夜之间停摆。七十年后，有人在老建筑的门牌、窗棂和奠基石上留下了一串年份。\n\n你会收到第一张线索卡：从思南路出发，读懂每一栋房子开口说的那一年。",
        en: "One morning in 1937, the city's clock tower stopped overnight. Seventy years later, someone left a string of years on old house numbers, window lattices and foundation stones.\n\nYou get the first clue card: start on Sinan Road and read the year each house is willing to tell."
    )

    static let stops: [Stop] = [
        Stop(id: "n1", gameID: "g1", game: CheinCopy(zh: "细节观察", en: "Detail spotting"), people: CheinCopy(zh: "1-4 人", en: "1–4 people"), mins: 30, cover: "topic-template/covers/game-detail-observation.jpg"),
        Stop(id: "n2", gameID: "g2", game: CheinCopy(zh: "秘密问答", en: "Secret Q&A"), people: CheinCopy(zh: "1-6 人", en: "1–6 people"), mins: 25, cover: "topic-template/covers/game-secret-question.jpg"),
        Stop(id: "n3", gameID: "g1", game: CheinCopy(zh: "细节观察", en: "Detail spotting"), people: CheinCopy(zh: "1-4 人", en: "1–4 people"), mins: 30, cover: "topic-template/covers/game-detail-observation.jpg"),
        Stop(id: "n4", gameID: "g4", game: CheinCopy(zh: "街头拼图", en: "Street puzzle"), people: CheinCopy(zh: "1-4 人", en: "1–4 people"), mins: 35, cover: "topic-template/covers/game-street-puzzle.jpg"),
        Stop(id: "n5", gameID: "g3", game: CheinCopy(zh: "暗号接头", en: "Secret code meetup"), people: CheinCopy(zh: "2-6 人", en: "2–6 people"), mins: 30, cover: "topic-template/covers/game-secret-code.jpg"),
        Stop(id: "n6", gameID: "g5", game: CheinCopy(zh: "拍照时刻", en: "Photo moment"), people: CheinCopy(zh: "1-8 人", en: "1–8 people"), mins: 20, cover: "topic-template/covers/game-photo-moment.jpg")
    ]

    static let guide: [GuideChapter] = [
        GuideChapter(
            title: CheinCopy(zh: "第一章 · 门牌上的年份", en: "Chapter 1 · The year on the house number"),
            story: CheinCopy(zh: "老城厢的门牌藏着建筑落成的年份。找到它们，拼出第一条线索。", en: "House numbers in the old city quarter hide the year each building was completed. Find them and piece together the first clue."),
            minutes: 55,
            stops: [
                GuideStop(id: "n1", name: CheinCopy(zh: "思南公馆", en: "Sinan Mansions"), addr: CheinCopy(zh: "复兴中路 505 号", en: "505 Middle Fuxing Road"), image: "topic-template/covers/game-detail-observation.jpg"),
                GuideStop(id: "n2", name: CheinCopy(zh: "周公馆", en: "Zhou Residence"), addr: CheinCopy(zh: "思南路 73 号", en: "73 Sinan Road"), image: "topic-template/covers/game-secret-question.jpg")
            ]
        ),
        GuideChapter(
            title: CheinCopy(zh: "第二章 · 消失的钟楼", en: "Chapter 2 · The vanished clock tower"),
            story: CheinCopy(zh: "钟楼在 1937 年停摆。沿着钟声曾经传到的街道，找到它留下的痕迹。", en: "The clock tower stopped in 1937. Follow the streets the bell once reached and find the traces it left."),
            minutes: 65,
            stops: [
                GuideStop(id: "n3", name: CheinCopy(zh: "上海音乐厅", en: "Shanghai Concert Hall"), addr: CheinCopy(zh: "延安东路 523 号", en: "523 Yan'an East Road"), image: "topic-template/covers/game-music-corner.jpg"),
                GuideStop(id: "n4", name: CheinCopy(zh: "大世界", en: "The Great World"), addr: CheinCopy(zh: "西藏南路 1 号", en: "1 Xizang South Road"), image: "topic-template/covers/game-street-puzzle.jpg")
            ]
        ),
        GuideChapter(
            title: CheinCopy(zh: "第三章 · 年轮的终点", en: "Chapter 3 · End of the growth rings"),
            story: CheinCopy(zh: "最后一组数字指向外滩。把所有年份相加，就是答案。", en: "The last set of digits points to the Bund. Add up all the years to get the answer."),
            minutes: 50,
            stops: [
                GuideStop(id: "n5", name: CheinCopy(zh: "和平饭店", en: "Peace Hotel"), addr: CheinCopy(zh: "南京东路 20 号", en: "20 East Nanjing Road"), image: "topic-template/covers/game-secret-code.jpg"),
                GuideStop(id: "n6", name: CheinCopy(zh: "外滩信号塔", en: "Bund Signal Tower"), addr: CheinCopy(zh: "中山东二路 1 号", en: "1 Zhongshan East 2nd Road"), image: "topic-template/covers/game-photo-moment.jpg")
            ]
        )
    ]

    static let pickChapters: [PickChapter] = [
        PickChapter(
            title: CheinCopy(zh: "第一章 · 门牌上的年份", en: "Chapter 1 · The year on the house number"),
            fit: CheinCopy(zh: "适合店铺：书店 · 文创", en: "Suits stores: Bookstores · Creative goods"),
            perk: CheinCopy(zh: "权益示例：到店送书签", en: "Benefit examples: Get a bookmark in store"),
            floor: CheinCopy(zh: "最低交付要求：每日可接待 6 人次", en: "Minimum delivery: 6 visits a day")
        ),
        PickChapter(
            title: CheinCopy(zh: "第二章 · 消失的钟楼", en: "Chapter 2 · The vanished clock tower"),
            fit: CheinCopy(zh: "适合店铺：茶室 · 咖啡", en: "Suits stores: Tea room · coffee"),
            perk: CheinCopy(zh: "权益示例：免费续一壶茶", en: "Benefit examples: Free pot of tea refill"),
            floor: CheinCopy(zh: "最低交付要求：每日可接待 10 人次", en: "Minimum delivery: 10 visits a day")
        ),
        PickChapter(
            title: CheinCopy(zh: "第三章 · 年轮的终点", en: "Chapter 3 · End of the growth rings"),
            fit: CheinCopy(zh: "适合店铺：餐饮 · 酒店", en: "Suits stores: Dining · Hotel"),
            perk: CheinCopy(zh: "权益示例：甜品 8 折", en: "Benefit examples: 20% off desserts"),
            floor: CheinCopy(zh: "最低交付要求：每日可接待 8 人次", en: "Minimum delivery: 8 visits a day")
        )
    ]

    static let pickGames: [PickGame] = [
        PickGame(id: "g1", title: CheinCopy(zh: "细节观察", en: "Detail spotting"), sub: CheinCopy(zh: "在建筑上找到指定细节并拍照 · 20 分钟", en: "Find the specified detail on the building and photograph it · 20 min")),
        PickGame(id: "g2", title: CheinCopy(zh: "秘密问答", en: "Secret Q&A"), sub: CheinCopy(zh: "回答与地点有关的问题解锁下一站 · 15 分钟", en: "Answer a question about the place to unlock the next stop · 15 min")),
        PickGame(id: "g3", title: CheinCopy(zh: "暗号接头", en: "Secret code meetup"), sub: CheinCopy(zh: "向店员说出暗号，换取线索卡 · 10 分钟", en: "Say the password to staff to get a clue card · 10 min")),
        PickGame(id: "g4", title: CheinCopy(zh: "街头拼图", en: "Street puzzle"), sub: CheinCopy(zh: "收集碎片，拼出完整的街区地图 · 30 分钟", en: "Collect fragments to piece together the full neighborhood map · 30 min"))
    ]
}

/// Hand-off for "填写实际供给" / "修改并重新提交": the next merchant-apply screen opens in edit mode.
enum L18TpmApplyEdit {
    static var requested = false
}

extension CheinCopy: Identifiable {
    public var id: String { zh + "|" + en }
}

/// The date line of topic-merchant-info: the server's `yyyy-MM-dd[ HH:mm[:ss]]` days in the project page's form,
/// `12月13日 – 1月31日` / `Dec 13 – Jan 31` (no year, also across a year). Nil when a date is missing or broken.
enum L18MerchantDates {
    private static let months: [String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    /// Month and day of a server date; nil when it is not a real calendar day.
    static func day(_ raw: String) -> (month: Int, day: Int)? {
        let text: String = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 10 else { return nil }
        let head: String = String(text.prefix(10))
        let parts: [Substring] = head.split(separator: head.contains("/") ? "/" : "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              year > 0, (1...12).contains(month) else { return nil }
        let leap: Bool = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
        let lengths: [Int] = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        guard (1...lengths[month - 1]).contains(day) else { return nil }
        if text.count > 10 {
            let next: Character = text[text.index(text.startIndex, offsetBy: 10)]
            guard next == " " || next == "T" else { return nil }
        }
        return (month, day)
    }

    /// One day as the approved steps write it, `12月13日` / `Dec 13`; nil for a value that is not a day.
    static func single(_ raw: String) -> CheinCopy? {
        guard let value = day(raw) else { return nil }
        return CheinCopy(zh: "\(value.month)月\(value.day)日", en: "\(months[value.month - 1]) \(value.day)")
    }

    static func range(start: String, end: String) -> CheinCopy? {
        guard let from = day(start), let to = day(end) else { return nil }
        let zh: String = "\(from.month)月\(from.day)日 – \(to.month)月\(to.day)日"
        let en: String = "\(months[from.month - 1]) \(from.day) – \(months[to.month - 1]) \(to.day)"
        return CheinCopy(zh: zh, en: en)
    }
}
