import SwiftUI
import CheinDesign

struct TopicMerchantInfoScreen: View {
    var state: String
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var toast: CheinCopy?
    @State private var opened: String?
    @State private var sheet: Sheet?
    @State private var navMenu = false
    @State private var qaMenu = false
    @State private var ask: L18Ask<Ask>?
    @State private var tab = 0
    @State private var share: CheinCopy?
    @State private var pickChapter = 1
    @State private var pickGame: String?
    @State private var salesPaused = false

    enum Sheet: String, Identifiable {
        case rules, qr, progress, chapter, pick
        var id: String { rawValue }
    }

    enum Ask: Equatable { case accept, decline, leave, support }

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
    }

    private var statusTitle: CheinCopy {
        switch live {
        case "done": CheinCopy(zh: "承接中", en: "Being taken")
        case "closed": CheinCopy(zh: "已拒绝邀请", en: "Invite declined")
        case "rejected": CheinCopy(zh: "未通过", en: "Didn't pass")
        default: CheinCopy(zh: "待接受邀请", en: "Awaiting invite acceptance")
        }
    }

    private var statusSub: CheinCopy {
        switch live {
        case "done": CheinCopy(zh: "玩家可到店核销", en: "Players can redeem in store")
        case "closed": CheinCopy(zh: "可随时重新申请承接其他章节", en: "You can apply to host other chapters anytime")
        case "rejected": CheinCopy(zh: "门店照片与承接说明不一致，请补充现场照片后重新提交", en: "The shop photos don't match the hosting note. Add on-site photos and submit again")
        default: CheinCopy(zh: "主办方邀请你承接「第二章 · 消失的钟楼」", en: "The host invited you to take “Chapter 2 · The vanished bell tower”")
        }
    }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                nav
                content
            }
            if let ask { L18PopCard { dialog(ask) } }
            if share != nil || navMenu || qaMenu || sheet != nil {
                L18MotionSheet(pop: share == nil && sheet == nil, showsBehind: share != nil && (sheet != nil || navMenu || qaMenu), onDismiss: dismissCover) {
                    if navMenu { navMore } else if qaMenu { qaMore } else if let kind = sheet { sheetContent(kind) }
                } front: {
                    if let message = share {
                        L18ShareSheet(message: message)
                    } else if navMenu {
                        navMore
                    } else if qaMenu {
                        qaMore
                    } else if let kind = sheet {
                        sheetContent(kind)
                    }
                }
            }
        }
        .animation(CheinMotion.push, value: opened)
        .modifier(L18SwipeBack { report(CheinCopy(zh: "已返回", en: "Went back")) })
        .overlay(alignment: .bottom) { if let toast { L18Toast(copy: toast).padding(.bottom, CheinSpace.cta) } }
        .onChange(of: state) { _, _ in live = state }
        .accessibilityIdentifier(opened ?? "topic-merchant-info")
    }

    private var showsChrome: Bool {
        ["normal", "done", "closed", "rejected", "loading"].contains(live)
    }

    private var nav: some View {
        HStack {
            CheinBackButton { report(CheinCopy(zh: "已返回", en: "Went back")) }
            Spacer(minLength: CheinSpace.side)
            if showsChrome {
                L18IconButton(system: "ellipsis", label: L18Copy.more) { navMenu = true }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var content: some View {
        switch live {
        case "loading":
            ScrollView { L18Skeleton(rows: 4) }
        case "error":
            block(
                CheinCopy(zh: "加载失败", en: "Couldn't load"),
                CheinCopy(zh: "主题信息暂时没取到，请稍后重试", en: "Couldn't load theme info. Try again in a moment."),
                L18Copy.retry
            ) {
                live = "normal"
                report(CheinCopy(zh: "正在重新加载主题", en: "The theme is loading again"))
            }
        case "missing-param":
            block(
                CheinCopy(zh: "链接已失效", en: "Link has expired"),
                CheinCopy(zh: "缺少主题参数", en: "Theme parameter is missing"),
                CheinCopy(zh: "返回上一页", en: "Back to previous page")
            ) { report(CheinCopy(zh: "已返回上一页", en: "Went back")) }
        case "signed-out":
            block(
                CheinCopy(zh: "登录后查看主题", en: "Log in to view themes"),
                CheinCopy(zh: "登录后查看主办方发给你的承接邀请", en: "Log in to view hosting invitations from organizers"),
                CheinCopy(zh: "登录", en: "Log in")
            ) {
                opened = CheinLink.to("login")
                report(CheinCopy(zh: "已打开登录", en: "Opened log in"))
            }
        case "no-permission":
            block(
                CheinCopy(zh: "当前身份不能查看", en: "Your current role can't view this"),
                CheinCopy(zh: "这条承接邀请只对受邀商家开放", en: "This hosting invite is only open to invited merchants"),
                CheinCopy(zh: "返回上一页", en: "Back to previous page")
            ) { report(CheinCopy(zh: "已返回上一页", en: "Went back")) }
        default:
            loaded
        }
    }

    private var loaded: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Group {
                ZStack(alignment: .topLeading) {
                    CheinColor.surface
                        .aspectRatio(1.6, contentMode: .fit)
                    L18Label(copy: statusTitle, style: .footnote, weight: .semibold, color: statusInk)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.ground, in: Capsule())
                        .padding(CheinSpace.side)
                }
                HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                    Circle().fill(CheinColor.secondaryFill).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    VStack(alignment: .leading) {
                        L18Label(copy: CheinCopy(zh: "老建筑年份线索", en: "Years on the old buildings"), style: .title3, weight: .bold)
                        L18Label(copy: CheinCopy(zh: "12月13日 – 12月31日", en: "13 Dec – 31 Dec"), style: .footnote, color: CheinColor.textSecondary)
                        L18Label(copy: statusSub, style: .footnote, color: CheinColor.textSecondary)
                        L18Label(
                            copy: live == "done"
                                ? CheinCopy(zh: "第 3 步 / 共 4 步 · 本场 42 人", en: "Step 3 of 4 · 42 people this session")
                                : CheinCopy(zh: "第 2 步 / 共 4 步 · 本场 0 人", en: "Step 2 of 4 · 0 people this session"),
                            style: .footnote,
                            color: CheinColor.textTertiary
                        )
                    }
                }
                .padding(.horizontal, CheinSpace.side)

                if live == "rejected" {
                    L18Banner(title: CheinCopy(zh: "未通过原因", en: "Reason for rejection"), message: statusSub, tone: .bad)
                }

                HStack(spacing: CheinSpace.cardGap) {
                    qa("bubble.left", CheinCopy(zh: "联系主办", en: "Contact organizer")) {
                        opened = CheinLink.to("im-chat")
                        report(CheinCopy(zh: "已打开和城瘾官方的对话", en: "Opened the chat with Chein Official"))
                    }
                    qa("doc.text", CheinCopy(zh: "玩法规则", en: "Gameplay rules")) { sheet = .rules }
                    qa(live == "done" ? "camera.viewfinder" : "qrcode", live == "done" ? CheinCopy(zh: "扫码核销", en: "Scan to redeem") : CheinCopy(zh: "打卡码", en: "Check-in code")) {
                        if live == "done" {
                            report(CheinCopy(zh: "已打开扫码核销", en: "Scan-to-redeem opened"))
                        } else {
                            sheet = .qr
                        }
                    }
                    qa("ellipsis", L18Copy.more) { qaMenu = true }
                }
                .padding(.horizontal, CheinSpace.side)

                L18SectionTitle(copy: CheinCopy(zh: "我的章节供给", en: "My chapter supply"))
                }
                Group {
                L18Card {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L18Label(copy: CheinCopy(zh: "第二章 · 消失的钟楼 · \(statusTitle.zh)", en: "Chapter 2 · The vanished bell tower · \(statusTitle.en)"), style: .body, weight: .semibold)
                        L18Label(copy: CheinCopy(zh: "章节供给 · ¥8/核销人次", en: "Chapter supply · ¥8 per redemption"), style: .footnote, color: CheinColor.textSecondary)
                        if live == "normal" {
                            L18Label(copy: CheinCopy(zh: "票款由主办方收取；店铺如需结算，请联系主办方线下处理", en: "The host collects ticket money. Settle with the host offline if the shop needs a payout."), style: .footnote, color: CheinColor.textSecondary)
                        }
                        if live == "done" {
                            L18Label(copy: CheinCopy(zh: "实际供给已生效 · 本期剩余 32 人次 · 最近确认 12月10日", en: "Supply is live · 32 visits left this round · last confirmed 10 Dec"), style: .footnote, color: CheinColor.textSecondary)
                        }
                        supplyActions
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                .padding(.horizontal, CheinSpace.side)

                HStack {
                    L18Label(copy: CheinCopy(zh: "核销", en: "Redeem"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                    Spacer(minLength: CheinSpace.side)
                    Button {
                        opened = CheinLink.to("income-detail")
                        report(CheinCopy(zh: "已打开核销台账", en: "Opened the redemption ledger"))
                    } label: {
                        L18Label(copy: CheinCopy(zh: "台账", en: "Ledger"), style: .footnote, color: CheinColor.textTertiary)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L18TopicEditorPressStyle())
                }
                .padding(.top, CheinSpace.sectionTop)
                .padding(.horizontal, CheinSpace.side)
                HStack {
                    metric(live == "done" ? "6" : "0", CheinCopy(zh: "待我核销", en: "Awaiting my redemption"))
                    metric(live == "done" ? "14" : "0", CheinCopy(zh: "我已核销", en: "I've redeemed"))
                    metric(live == "done" ? "42" : "0", CheinCopy(zh: "本场总人数", en: "Total people this session"))
                }
                .padding(.horizontal, CheinSpace.side)

                L18SectionTitle(copy: live == "done" ? CheinCopy(zh: "我承接的", en: "Taken by me") : CheinCopy(zh: "邀请你承接", en: "You're invited to host"))
                Button { sheet = .chapter } label: {
                    L18Card {
                        HStack(alignment: .top) {
                            CheinColor.secondaryFill
                                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                                .clipShape(CheinRadius.continuous(CheinRadius.m))
                            VStack(alignment: .leading) {
                                L18Label(copy: CheinCopy(zh: "当前承接章节", en: "Chapter currently taken"), style: .caption, color: CheinColor.textTertiary)
                                L18Label(copy: CheinCopy(zh: "第二章 · 消失的钟楼", en: "Chapter 2 · The vanished bell tower"), style: .body, weight: .semibold)
                                L18Label(copy: CheinCopy(zh: "上海音乐厅 · 延安东路 523 号", en: "Shanghai Concert Hall · 523 Yan'an East Road"), style: .footnote, color: CheinColor.textSecondary)
                                L18Label(copy: CheinCopy(zh: "分润比例  ¥8 / 核销人次", en: "Payout  ¥8 / redemption"), style: .footnote, color: CheinColor.textSecondary)
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                }
                .buttonStyle(L18TopicEditorPressStyle())
                .padding(.horizontal, CheinSpace.side)
                }

                L18SectionTitle(copy: CheinCopy(zh: "主题内容", en: "Theme content"))
                HStack(spacing: CheinSpace.cardGap) {
                    CheinChip(CheinCopy(zh: "详情", en: "Details").text(lang), isOn: tab == 0) { tab = 0 }
                    CheinChip(CheinCopy(zh: "任务向导", en: "Task guide").text(lang), isOn: tab == 1) { tab = 1 }
                }
                .padding(.horizontal, CheinSpace.side)
                .cheinHaptic(.selection, trigger: tab)
                if tab == 0 { detailPane } else { guidePane }

                primaryBar
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    @ViewBuilder
    private var supplyActions: some View {
        if live == "normal" {
            CheinButton(CheinCopy(zh: "接受邀请", en: "Accept invitation").text(lang)) {
                ask = L18Ask(title: CheinCopy(zh: "接受合作邀请？", en: "Accept collaboration invite?"), message: CheinCopy(zh: "接受后按「章节供给 · ¥8/核销人次」结算，开售后条款锁定。", en: #"After acceptance, settled at "chapter supply · ¥8 per redeemed visitor." Terms lock once sales open."#), confirm: CheinCopy(zh: "接受邀请", en: "Accept invitation"), cancel: L18Copy.cancel, danger: false, action: .accept)
            }
            CheinButton(CheinCopy(zh: "拒绝邀请", en: "Decline invitation").text(lang), kind: .secondary) {
                ask = L18Ask(title: CheinCopy(zh: "拒绝这条邀请？", en: "Decline this invitation?"), message: CheinCopy(zh: "拒绝后主办方会邀请其他商家承接本章。", en: "If declined, the organizer will invite other merchants to take this chapter."), confirm: CheinCopy(zh: "拒绝邀请", en: "Decline invitation"), cancel: L18Copy.cancel, danger: true, action: .decline)
            }
        } else if live == "done" {
            CheinButton(CheinCopy(zh: "填写实际供给", en: "Enter actual supply").text(lang), kind: .secondary) {
                ApplyEdit.requested = true
                opened = CheinLink.to("topic-merchant-apply")
                report(CheinCopy(zh: "已打开报名，可以改供给", en: "Opened sign-up so you can edit the supply"))
            }
            CheinButton(CheinCopy(zh: "暂停新售", en: "Pause new sales").text(lang), kind: .secondary) {
                salesPaused.toggle()
                report(salesPaused
                    ? CheinCopy(zh: "已暂停新售", en: "New sales paused")
                    : CheinCopy(zh: "已关闭暂停新售", en: "Pause on new sales is off"))
            }
            CheinButton(CheinCopy(zh: "退出供给", en: "Leave supply").text(lang), kind: .secondary) {
                ask = L18Ask(title: CheinCopy(zh: "退出供给？", en: "Leave supply?"), message: CheinCopy(zh: "退出后玩家将不能在本站核销权益。", en: "After leaving, players can no longer redeem benefits at this stop."), confirm: CheinCopy(zh: "退出供给", en: "Leave supply"), cancel: L18Copy.cancel, danger: true, action: .leave)
            }
        } else if live == "rejected" {
            CheinButton(CheinCopy(zh: "修改并重新提交", en: "Edit and resubmit").text(lang)) {
                ApplyEdit.requested = true
                opened = CheinLink.to("topic-merchant-apply")
                report(CheinCopy(zh: "已打开报名，可以修改后重交", en: "Opened sign-up so you can edit and resubmit"))
            }
        } else {
            CheinButton(CheinCopy(zh: "申请承接其他章节", en: "Apply to host other chapters").text(lang), kind: .secondary) {
                sheet = .pick
            }
        }
    }

    private var detailPane: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: CheinCopy(zh: "老建筑年份线索", en: "Years on the old buildings"), style: .title3, weight: .bold)
            L18Label(copy: CheinCopy(zh: "沿着城市年轮，找到建筑细节与街区故事", en: "Follow the city's rings and find the details and street stories"), style: .body)
            L18SectionTitle(copy: CheinCopy(zh: "节点介绍", en: "Stop intro"))
            ForEach(Self.stops) { stop in
                nodeRow(stop.game, stop.people, stop.mins, stop.id)
            }
            L18SectionTitle(copy: CheinCopy(zh: "主题介绍", en: "Theme intro"))
            L18Label(copy: Self.themeStory, style: .body)
                .padding(.horizontal, CheinSpace.side)
            L18Card {
                VStack(alignment: .leading) {
                    L18Label(copy: CheinCopy(zh: "活动内容", en: "Event content"), style: .body, weight: .semibold)
                    L18Label(copy: CheinCopy(zh: "3 章 · 6 个站点 · 6 个玩法", en: "3 chapters · 6 stops · 6 games"), style: .footnote, color: CheinColor.textSecondary)
                    L18Label(copy: CheinCopy(zh: "语音导览", en: "Audio guide"), style: .footnote, color: CheinColor.textSecondary)
                    L18Label(copy: CheinCopy(zh: "通关勋章", en: "Clear badge"), style: .footnote, color: CheinColor.textSecondary)
                    L18Label(copy: CheinCopy(zh: "通关后可领一张优惠券", en: "A coupon after you clear it"), style: .footnote, color: CheinColor.textSecondary)
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var guidePane: some View {
        VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
            ForEach(Array(Self.guide.enumerated()), id: \.offset) { index, chapter in
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L18Label(copy: chapter.title, style: .title3, weight: .bold)
                    L18Label(
                        copy: CheinCopy(
                            zh: "约 \(chapter.minutes) 分钟 · \(chapter.stops.count) 个节点 · \(chapter.stops.count) 个玩法",
                            en: "About \(chapter.minutes) minutes · \(chapter.stops.count) stops · \(chapter.stops.count) games"
                        ),
                        style: .footnote,
                        color: CheinColor.textSecondary
                    )
                    L18Label(copy: chapter.story, style: .body)
                    ForEach(Array(chapter.stops.enumerated()), id: \.offset) { offset, stop in
                        Button {
                            opened = CheinLink.to("poi-detail")
                            report(CheinCopy(zh: "已打开\(stop.name.zh)", en: "Opened \(stop.name.en)"))
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                L18Label(copy: CheinCopy(zh: "第 \(index * 2 + offset + 1) 站", en: "Stop \(index * 2 + offset + 1)"), style: .caption, color: CheinColor.textTertiary)
                                CheinColor.secondaryFill
                                    .frame(maxWidth: .infinity)
                                    .frame(height: CheinSpace.rowHeight)
                                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                                L18Label(
                                    copy: CheinCopy(zh: "\(stop.name.zh) · \(stop.addr.zh)", en: "\(stop.name.en) · \(stop.addr.en)"),
                                    style: .body,
                                    weight: .semibold
                                )
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L18TopicEditorPressStyle())
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func nodeRow(_ title: CheinCopy, _ people: CheinCopy, _ mins: Int, _ id: String) -> some View {
        Button {
            opened = CheinLink.to("template-detail")
            report(CheinCopy(zh: "已打开玩法", en: "Opened the game"))
        } label: {
            HStack {
                CheinColor.secondaryFill.frame(width: CheinHit.minimum, height: CheinHit.minimum).clipShape(CheinRadius.continuous(CheinRadius.s))
                VStack(alignment: .leading) {
                    L18Label(copy: title, style: .body, weight: .semibold)
                    L18Label(copy: people, style: .footnote, color: CheinColor.textSecondary)
                    L18Label(copy: CheinCopy(zh: "\(mins)分钟", en: "\(mins) min"), style: .footnote, color: CheinColor.textSecondary)
                }
                Spacer(minLength: CheinSpace.side)
                Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
            }
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(L18TopicEditorPressStyle())
        .accessibilityIdentifier(id)
    }

    private var primaryBar: some View {
        Group {
            if live == "normal" {
                CheinButton(CheinCopy(zh: "承接进度", en: "Taker progress").text(lang)) { sheet = .progress }
            } else if live == "closed" {
                CheinButton(CheinCopy(zh: "申请承接", en: "Apply to host").text(lang)) { sheet = .pick }
            } else if live == "rejected" {
                CheinButton(CheinCopy(zh: "修改并重新提交", en: "Edit and resubmit").text(lang)) {
                    ApplyEdit.requested = true
                    opened = CheinLink.to("topic-merchant-apply")
                    report(CheinCopy(zh: "已打开报名，可以修改后重交", en: "Opened sign-up so you can edit and resubmit"))
                }
            } else {
                CheinButton(CheinCopy(zh: "去核销", en: "Redeem").text(lang)) {
                    report(CheinCopy(zh: "已打开扫码核销", en: "Scan-to-redeem opened"))
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var statusInk: Color {
        switch live {
        case "done": CheinColor.success
        case "rejected": CheinColor.destructive
        case "closed": CheinColor.textTertiary
        default: CheinColor.warning
        }
    }

    private func qa(_ icon: String, _ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack {
                Image(systemName: icon)
                    .font(.chein(.body, weight: .semibold))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                L18Label(copy: title, style: .caption, align: .center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L18TopicEditorPressStyle())
        .foregroundStyle(CheinColor.textPrimary)
    }

    private func metric(_ value: String, _ title: CheinCopy) -> some View {
        VStack {
            Text(value).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            L18Label(copy: title, style: .caption, color: CheinColor.textSecondary, align: .center)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
    }

    private func block(_ title: CheinCopy, _ message: CheinCopy, _ button: CheinCopy, go: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: title, style: .title3, weight: .semibold)
            L18Label(copy: message, style: .body, color: CheinColor.textSecondary)
            CheinButton(button.text(lang), action: go)
        }
        .padding(CheinSpace.side)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var navMore: some View {
        L18MenuSheet(title: L18Copy.more, items: [
            L18MenuItem(id: "share", title: CheinCopy(zh: "分享主题", en: "Share theme")),
            L18MenuItem(id: "host", title: CheinCopy(zh: "联系主办", en: "Contact organizer")),
            L18MenuItem(id: "player", title: CheinCopy(zh: "查看玩家主题页", en: "View player theme page")),
            L18MenuItem(id: "report", title: CheinCopy(zh: "举报", en: "Report"), destructive: true)
        ]) { item in
            switch item.id {
            case "share":
                share = CheinCopy(zh: "老建筑年份线索", en: "Years on the old buildings")
            case "host":
                opened = CheinLink.to("im-chat")
                report(CheinCopy(zh: "已打开和主办的对话", en: "Opened the chat with the host"))
            case "player":
                opened = CheinLink.to("topic-detail")
                report(CheinCopy(zh: "已打开玩家看到的主题", en: "Opened the theme players see"))
            default:
                opened = CheinLink.to("report")
                report(CheinCopy(zh: "已打开举报", en: "Opened report"))
            }
        }
    }

    private var qaMore: some View {
        L18MenuSheet(title: L18Copy.more, items: [
            L18MenuItem(id: "progress", title: CheinCopy(zh: "承接进度", en: "Taker progress")),
            L18MenuItem(id: "ledger", title: CheinCopy(zh: "分润明细", en: "Payout details")),
            L18MenuItem(id: "earn", title: CheinCopy(zh: "全部收益", en: "All earnings")),
            L18MenuItem(id: "leave", title: CheinCopy(zh: "退出承接", en: "Leave hosting"), destructive: true)
        ]) { item in
            switch item.id {
            case "progress": sheet = .progress
            case "ledger":
                opened = CheinLink.to("income-detail")
                report(CheinCopy(zh: "已打开分润明细", en: "Opened payout detail"))
            case "earn":
                opened = CheinLink.to("earnings")
                report(CheinCopy(zh: "已打开收益", en: "Opened earnings"))
            default:
                ask = L18Ask(
                    title: CheinCopy(zh: "联系客服申请退出？", en: "Contact support to request leaving?"),
                    message: CheinCopy(zh: "场次开始前 3 天可申请退出，开始后不能退出或暂停。", en: "You can request to leave until 3 days before the session starts. After it starts, you can't leave or pause."),
                    confirm: CheinCopy(zh: "联系客服", en: "Contact support"),
                    cancel: L18Copy.cancel,
                    danger: true,
                    action: .support
                )
            }
        }
    }

    @ViewBuilder
    private func sheetContent(_ kind: Sheet) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                switch kind {
                case .rules:
                    L18SheetHeader(title: CheinCopy(zh: "玩法规则", en: "Gameplay rules"), onClose: { sheet = nil })
                    L18Label(copy: CheinCopy(zh: "玩家到店出示通行证，你在「扫码核销」里扫一下即可完成核销。每核销 1 人次，按合作条款结算。", en: "Players show their pass in store, and you just scan it in “Scan to redeem” to complete redemption. Each redeemed visit is settled under the partnership terms."), style: .body)
                        .padding(.horizontal, CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "退出与暂停规则", en: "Leave and pause rules"), style: .body, weight: .semibold)
                        .padding(.horizontal, CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "场次开始前 3 天可申请退出", en: "You can request to leave until 3 days before the session starts"), style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "开始后不能退出或暂停", en: "Can't exit or pause after starting"), style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "紧急情况请联系客服", en: "In an emergency, contact support"), style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                    CheinButton(L18Copy.gotIt.text(lang), kind: .secondary) { sheet = nil }
                        .padding(CheinSpace.side)
                case .qr:
                    L18SheetHeader(title: CheinCopy(zh: "本站打卡码", en: "This stop's check-in code"), onClose: { sheet = nil })
                    Image(systemName: "qrcode")
                        .font(.chein(.largeTitle))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                    L18Label(copy: CheinCopy(zh: "长期有效，可保存后张贴", en: "Valid long term. Save it to post"), style: .footnote, color: CheinColor.textSecondary, align: .center)
                        .frame(maxWidth: .infinity)
                    CheinButton(CheinCopy(zh: "保存到相册", en: "Save to Photos").text(lang)) {
                        sheet = nil
                        report(L18Copy.savedPhotos)
                    }
                    .padding(CheinSpace.side)
                case .progress:
                    L18SheetHeader(title: CheinCopy(zh: "承接进度", en: "Taker progress"), onClose: { sheet = nil })
                    progressRows
                    CheinButton(L18Copy.close.text(lang), kind: .secondary) { sheet = nil }
                        .padding(CheinSpace.side)
                case .chapter:
                    L18SheetHeader(title: CheinCopy(zh: "第二章 · 消失的钟楼", en: "Chapter 2 · The vanished bell tower"), onClose: { sheet = nil })
                    L18Label(copy: CheinCopy(zh: "本章剧情", en: "This chapter"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "钟楼在 1937 年停摆。沿着钟声曾经传到的街道，找到它留下的痕迹。", en: "The bell tower stopped in 1937. Follow the streets the bells once reached and find what they left."), style: .body)
                        .padding(.horizontal, CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "这一站玩什么", en: "What you play here"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "音乐角落", en: "Music Corner"), style: .body, weight: .semibold)
                        .padding(.horizontal, CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "玩家在上海音乐厅门口听一段旋律，说出曲名换线索卡", en: "At the concert hall door, players hear a melody and name the tune for a clue card"), style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "玩家可获得：探索值 +20", en: "Players receive: exploration +20"), style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                    CheinButton(CheinCopy(zh: "打开剧情与玩法", en: "Open story & gameplay").text(lang)) {
                        opened = CheinLink.to("template-detail")
                        sheet = nil
                        report(CheinCopy(zh: "已打开剧情与玩法", en: "Opened the story and the game"))
                    }
                    .padding(CheinSpace.side)
                case .pick:
                    L18SheetHeader(title: CheinCopy(zh: "申请承接章节", en: "Apply to host chapter"), onClose: { sheet = nil })
                    L18Label(copy: CheinCopy(zh: "选择章节", en: "Choose a chapter"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                    ForEach(Array(Self.pickChapters.enumerated()), id: \.offset) { index, chapter in
                        pickChoice(on: pickChapter == index) {
                            pickChapter = index
                        } content: {
                            L18Label(copy: chapter.title, style: .body, weight: .semibold)
                            L18Label(copy: chapter.fit, style: .footnote, color: CheinColor.textSecondary)
                            L18Label(copy: chapter.perk, style: .footnote, color: CheinColor.textSecondary)
                            L18Label(copy: chapter.floor, style: .footnote, color: CheinColor.textSecondary)
                        }
                    }
                    L18Label(copy: CheinCopy(zh: "选择玩法模板", en: "Choose a game mode template"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                    ForEach(Self.pickGames) { game in
                        pickChoice(on: pickGame == game.id) {
                            pickGame = game.id
                        } content: {
                            L18Label(copy: game.title, style: .body, weight: .semibold)
                            L18Label(copy: game.sub, style: .footnote, color: CheinColor.textSecondary)
                        }
                    }
                    CheinButton(
                        CheinCopy(zh: "下一步 · 填报名", en: "Next · Fill in sign-up").text(lang),
                        enabled: pickGame != nil,
                        disabledReason: pickGame == nil ? CheinCopy(zh: "请选择玩法模板", en: "Choose a game mode template").text(lang) : nil
                    ) {
                        opened = CheinLink.to("topic-merchant-apply")
                        sheet = nil
                        report(CheinCopy(zh: "已打开报名", en: "Opened sign-up"))
                    }
                    .padding(CheinSpace.side)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationBackground(CheinColor.ground)
    }

    private var progressRows: some View {
        let rows: [(CheinCopy, CheinCopy)] = live == "done"
            ? [(CheinCopy(zh: "报名已提交", en: "Sign-up submitted"), CheinCopy(zh: "12月1日", en: "1 Dec")),
               (CheinCopy(zh: "审核通过", en: "Approved"), CheinCopy(zh: "12月3日", en: "3 Dec")),
               (CheinCopy(zh: "开始接待", en: "Start hosting"), CheinCopy(zh: "12月13日", en: "13 Dec")),
               (CheinCopy(zh: "结束", en: "Ends"), CheinCopy(zh: "12月31日", en: "31 Dec"))]
            : live == "rejected"
            ? [(CheinCopy(zh: "报名已提交", en: "Sign-up submitted"), CheinCopy(zh: "12月1日", en: "1 Dec")),
               (CheinCopy(zh: "审核未通过", en: "Not approved"), CheinCopy(zh: "12月2日", en: "2 Dec")),
               (CheinCopy(zh: "开始接待", en: "Start hosting"), CheinCopy(zh: "—", en: "—"))]
            : [(CheinCopy(zh: "主办方发出邀请", en: "Host sent an invitation"), CheinCopy(zh: "12月9日", en: "9 Dec")),
               (CheinCopy(zh: "等你接受", en: "Waiting for you to accept"), CheinCopy(zh: "进行中", en: "In progress")),
               (CheinCopy(zh: "开始接待", en: "Start hosting"), CheinCopy(zh: "待定", en: "TBD")),
               (CheinCopy(zh: "结束", en: "Ends"), CheinCopy(zh: "待定", en: "TBD"))]
        return VStack(alignment: .leading) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack {
                    L18Label(copy: row.0, style: .body, weight: .semibold)
                    Spacer(minLength: CheinSpace.side)
                    L18Label(copy: row.1, style: .footnote, color: CheinColor.textSecondary)
                }
                .frame(minHeight: CheinHit.minimum)
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private func pickChoice<Content: View>(on: Bool, action: @escaping () -> Void, @ViewBuilder content: () -> Content) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(CheinSpace.side)
            .background(on ? CheinColor.secondaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L18TopicEditorPressStyle())
        .padding(.horizontal, CheinSpace.side)
    }

    private func dialog(_ box: L18Ask<Ask>) -> some View {
        ZStack {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
            L18DialogCard(title: box.title, message: box.message, confirm: box.confirm, cancel: box.cancel, danger: box.danger, onConfirm: {
                switch box.action {
                case .accept:
                    live = "done"
                    report(CheinCopy(zh: "已接受邀请，开始承接", en: "Invite accepted. Hosting is on"))
                case .decline:
                    live = "closed"
                    report(CheinCopy(zh: "已拒绝邀请", en: "Invite declined"))
                case .leave:
                    report(CheinCopy(zh: "已提交退出申请", en: "Exit request submitted"))
                case .support:
                    opened = CheinLink.to("im-chat")
                    report(CheinCopy(zh: "已为你接入客服", en: "Connected you to support"))
                }
                ask = nil
            }, onCancel: { ask = nil })
        }
    }

    private func dismissCover() {
        if share != nil { share = nil; return }
        if navMenu { navMenu = false; return }
        if qaMenu { qaMenu = false; return }
        sheet = nil
    }

    private func report(_ copy: CheinCopy) { toast = copy }

    struct Stop: Identifiable {
        var id: String
        var game: CheinCopy
        var people: CheinCopy
        var mins: Int
    }

    struct GuideStop {
        var name: CheinCopy
        var addr: CheinCopy
    }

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
        en: "One morning in 1937, the city's bell tower stopped overnight. Seventy years later, someone left a string of years on old doorplates, window lattices, and foundation stones.\n\nYou get the first clue card: start on Sinan Road and read the year each house is willing to say."
    )

    static let stops: [Stop] = [
        Stop(id: "n1", game: CheinCopy(zh: "细节观察", en: "Detail Watch"), people: CheinCopy(zh: "1-4 人", en: "1–4 people"), mins: 30),
        Stop(id: "n2", game: CheinCopy(zh: "秘密问答", en: "Secret Question"), people: CheinCopy(zh: "1-6 人", en: "1–6 people"), mins: 25),
        Stop(id: "n3", game: CheinCopy(zh: "细节观察", en: "Detail Watch"), people: CheinCopy(zh: "1-4 人", en: "1–4 people"), mins: 30),
        Stop(id: "n4", game: CheinCopy(zh: "街头拼图", en: "Street Puzzle"), people: CheinCopy(zh: "1-4 人", en: "1–4 people"), mins: 35),
        Stop(id: "n5", game: CheinCopy(zh: "暗号接头", en: "Code Drop"), people: CheinCopy(zh: "2-6 人", en: "2–6 people"), mins: 30),
        Stop(id: "n6", game: CheinCopy(zh: "拍照时刻", en: "Photo Moment"), people: CheinCopy(zh: "1-8 人", en: "1–8 people"), mins: 20)
    ]

    static let guide: [GuideChapter] = [
        GuideChapter(
            title: CheinCopy(zh: "第一章 · 门牌上的年份", en: "Chapter 1 · The year on the doorplate"),
            story: CheinCopy(zh: "老城厢的门牌藏着建筑落成的年份。找到它们，拼出第一条线索。", en: "The old town's doorplates hide the year each building was finished. Find them and piece together the first clue."),
            minutes: 55,
            stops: [
                GuideStop(name: CheinCopy(zh: "思南公馆", en: "Sinan Mansions"), addr: CheinCopy(zh: "复兴中路 505 号", en: "505 Fuxing Middle Road")),
                GuideStop(name: CheinCopy(zh: "周公馆", en: "Zhou Residence"), addr: CheinCopy(zh: "思南路 73 号", en: "73 Sinan Road"))
            ]
        ),
        GuideChapter(
            title: CheinCopy(zh: "第二章 · 消失的钟楼", en: "Chapter 2 · The vanished bell tower"),
            story: CheinCopy(zh: "钟楼在 1937 年停摆。沿着钟声曾经传到的街道，找到它留下的痕迹。", en: "The bell tower stopped in 1937. Follow the streets the bells once reached and find what they left."),
            minutes: 65,
            stops: [
                GuideStop(name: CheinCopy(zh: "上海音乐厅", en: "Shanghai Concert Hall"), addr: CheinCopy(zh: "延安东路 523 号", en: "523 Yan'an East Road")),
                GuideStop(name: CheinCopy(zh: "大世界", en: "Great World"), addr: CheinCopy(zh: "西藏南路 1 号", en: "1 Xizang South Road"))
            ]
        ),
        GuideChapter(
            title: CheinCopy(zh: "第三章 · 年轮的终点", en: "Chapter 3 · End of the rings"),
            story: CheinCopy(zh: "最后一组数字指向外滩。把所有年份相加，就是答案。", en: "The last set of numbers points to the Bund. Add every year together. That is the answer."),
            minutes: 50,
            stops: [
                GuideStop(name: CheinCopy(zh: "和平饭店", en: "Peace Hotel"), addr: CheinCopy(zh: "南京东路 20 号", en: "20 East Nanjing Road")),
                GuideStop(name: CheinCopy(zh: "外滩信号塔", en: "The Bund Signal Tower"), addr: CheinCopy(zh: "中山东二路 1 号", en: "1 Zhongshan East 2nd Road"))
            ]
        )
    ]

    static let pickChapters: [PickChapter] = [
        PickChapter(
            title: CheinCopy(zh: "第一章 · 门牌上的年份", en: "Chapter 1 · The year on the doorplate"),
            fit: CheinCopy(zh: "适合店铺：书店 · 文创", en: "Fits: books · design goods"),
            perk: CheinCopy(zh: "权益示例：到店送书签", en: "Perk example: a bookmark in store"),
            floor: CheinCopy(zh: "最低交付要求：每日可接待 6 人次", en: "Minimum: 6 visits a day")
        ),
        PickChapter(
            title: CheinCopy(zh: "第二章 · 消失的钟楼", en: "Chapter 2 · The vanished bell tower"),
            fit: CheinCopy(zh: "适合店铺：茶室 · 咖啡", en: "Fits: tea · coffee"),
            perk: CheinCopy(zh: "权益示例：免费续一壶茶", en: "Perk example: one free tea refill"),
            floor: CheinCopy(zh: "最低交付要求：每日可接待 10 人次", en: "Minimum: 10 visits a day")
        ),
        PickChapter(
            title: CheinCopy(zh: "第三章 · 年轮的终点", en: "Chapter 3 · End of the rings"),
            fit: CheinCopy(zh: "适合店铺：餐饮 · 酒店", en: "Fits: dining · hotels"),
            perk: CheinCopy(zh: "权益示例：甜品 8 折", en: "Perk example: 20% off dessert"),
            floor: CheinCopy(zh: "最低交付要求：每日可接待 8 人次", en: "Minimum: 8 visits a day")
        )
    ]

    static let pickGames: [PickGame] = [
        PickGame(id: "g1", title: CheinCopy(zh: "细节观察", en: "Detail Watch"), sub: CheinCopy(zh: "在建筑上找到指定细节并拍照 · 20 分钟", en: "Find a detail on the building and photograph it · 20 min")),
        PickGame(id: "g2", title: CheinCopy(zh: "秘密问答", en: "Secret Question"), sub: CheinCopy(zh: "回答与地点有关的问题解锁下一站 · 15 分钟", en: "Answer a question about the place to unlock the next stop · 15 min")),
        PickGame(id: "g3", title: CheinCopy(zh: "暗号接头", en: "Code Drop"), sub: CheinCopy(zh: "向店员说出暗号，换取线索卡 · 10 分钟", en: "Tell the staff the code and trade it for a clue card · 10 min")),
        PickGame(id: "g4", title: CheinCopy(zh: "街头拼图", en: "Street Puzzle"), sub: CheinCopy(zh: "收集碎片，拼出完整的街区地图 · 30 分钟", en: "Collect pieces and assemble the neighborhood map · 30 min"))
    ]
}

private enum ApplyEdit {
    static var requested = false
}

extension CheinCopy: Identifiable {
    public var id: String { zh + "|" + en }
}

struct TopicMerchantApplyScreen: View {
    var state: String
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var address = ""
    @State private var rule = ""
    @State private var photos = 0
    @State private var startDay: Int?
    @State private var endDay: Int?
    @State private var slot = ""
    @State private var limit = ""
    @State private var touched = false
    @State private var toast: CheinCopy?
    @State private var opened: String?
    @State private var sheet: Sheet?
    @State private var calA: Int?
    @State private var calB: Int?
    @State private var editing = false

    enum Sheet: String, Identifiable { case poi, cal, time; var id: String { rawValue } }

    private let places: [(CheinCopy, CheinCopy)] = [
        (CheinCopy(zh: "上海音乐厅", en: "Shanghai Concert Hall"), CheinCopy(zh: "延安东路 523 号", en: "523 Yan'an East Road")),
        (CheinCopy(zh: "音乐厅南广场", en: "South plaza of the concert hall"), CheinCopy(zh: "延安东路 523 号南侧", en: "South of 523 Yan'an East Road")),
        (CheinCopy(zh: "大世界茶室", en: "Great World tea room"), CheinCopy(zh: "西藏南路 1 号 2 楼", en: "1 Xizang South Road, 2nd floor"))
    ]
    private let slots: [(CheinCopy, CheinCopy)] = [
        (CheinCopy(zh: "全天", en: "All day"), CheinCopy(zh: "营业时间内均可接待", en: "Available throughout business hours")),
        (CheinCopy(zh: "10:00 至 18:00", en: "10:00 to 18:00"), CheinCopy(zh: "每日固定时段", en: "Fixed daily window")),
        (CheinCopy(zh: "14:00 至 22:00", en: "14:00 to 22:00"), CheinCopy(zh: "每日固定时段", en: "Fixed daily window")),
        (CheinCopy(zh: "18:00 至 23:00", en: "18:00 to 23:00"), CheinCopy(zh: "每日固定时段", en: "Fixed daily window"))
    ]

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
        let edit = ApplyEdit.requested && (state == "normal" || state == "submitting")
        _editing = State(initialValue: edit)
        if edit { ApplyEdit.requested = false }
    }

    private var missing: CheinCopy? {
        if address.isEmpty { return CheinCopy(zh: "请选择承接地点", en: "Choose a hosting location") }
        if rule.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return CheinCopy(zh: "请填写承接说明", en: "Enter a hosting note") }
        if photos < 1 { return CheinCopy(zh: "请上传至少 1 张现场照片", en: "Upload at least 1 on-site photo") }
        if startDay == nil || endDay == nil { return CheinCopy(zh: "请选择可配合日期", en: "Choose your available dates") }
        return nil
    }

    private var navTitle: CheinCopy {
        switch live {
        case "success": CheinCopy(zh: "提交成功", en: "Submitted")
        case "review": CheinCopy(zh: "修改已保存", en: "Changes saved")
        default: editing
            ? CheinCopy(zh: "修改报名", en: "Edit sign-up")
            : CheinCopy(zh: "商家报名", en: "Merchant sign-up")
        }
    }

    private var submitTitle: CheinCopy {
        editing
            ? CheinCopy(zh: "保存修改", en: "Save changes")
            : CheinCopy(zh: "提交报名", en: "Submit sign-up")
    }

    private func takeEditRequest() {
        if ApplyEdit.requested {
            editing = true
            ApplyEdit.requested = false
        }
    }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    CheinBackButton { report(CheinCopy(zh: "已返回", en: "Went back")) }
                    Spacer(minLength: CheinSpace.side)
                    L18Label(copy: navTitle, style: .body, weight: .semibold)
                    Spacer(minLength: CheinHit.minimum)
                }
                .padding(.horizontal, CheinSpace.side)
                content
            }
            if let kind = sheet {
                L18MotionSheet(pop: false, showsBehind: false, onDismiss: { sheet = nil }) {
                    EmptyView()
                } front: {
                    sheetContent(kind)
                }
            }
        }
        .animation(CheinMotion.push, value: photos)
        .modifier(L18SwipeBack { report(CheinCopy(zh: "已返回", en: "Went back")) })
        .overlay(alignment: .bottom) { if let toast { L18Toast(copy: toast).padding(.bottom, CheinSpace.sectionTop) } }
        .onChange(of: state) { _, next in
            live = next
            takeEditRequest()
        }
        .task(id: live) {
            guard live == "submitting" else { return }
            try? await Task.sleep(for: .milliseconds(1300))
            guard !Task.isCancelled, live == "submitting" else { return }
            live = editing ? "review" : "success"
        }
        .accessibilityIdentifier(opened ?? "topic-merchant-apply")
    }

    @ViewBuilder
    private var content: some View {
        switch live {
        case "loading":
            ScrollView { L18Skeleton(rows: 4) }
        case "error":
            message(CheinCopy(zh: "报名信息加载失败", en: "Couldn't load sign-up info"), CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."), L18Copy.retry) {
                live = "normal"
                report(CheinCopy(zh: "正在重新加载报名", en: "Sign-up is loading again"))
            }
        case "signed-out":
            message(CheinCopy(zh: "登录后填写报名", en: "Log in to fill out sign-up"), CheinCopy(zh: "登录商家账号后即可报名承接章节", en: "Log in with a merchant account to sign up to host chapters"), CheinCopy(zh: "登录", en: "Log in")) {
                opened = CheinLink.to("login")
                report(CheinCopy(zh: "已打开登录", en: "Opened log in"))
            }
        case "missing-param":
            message(CheinCopy(zh: "链接已失效", en: "Link has expired"), CheinCopy(zh: "缺少承接章节参数", en: "Host chapter parameter is missing"), L18Copy.back) {
                report(CheinCopy(zh: "已返回", en: "Went back"))
            }
        case "not-merchant":
            message(CheinCopy(zh: "当前身份不能提交商家报名", en: "Your current role can't submit merchant sign-ups"), CheinCopy(zh: "成为城瘾商家后，才能承接主题章节、接待玩家到店", en: "Only Chein merchants can take theme chapters and host players in store"), CheinCopy(zh: "了解成为商家", en: "Learn about becoming a merchant")) {
                opened = CheinLink.to("merchant-intro")
                report(CheinCopy(zh: "已打开成为商家的说明", en: "Opened how to become a merchant"))
            }
        case "success", "review":
            success
        default:
            form
        }
    }

    private var success: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: live == "review" ? CheinCopy(zh: "修改已保存", en: "Changes saved") : CheinCopy(zh: "报名已提交", en: "Sign-up submitted"), style: .title1, weight: .bold)
            L18Label(copy: live == "review" ? CheinCopy(zh: "已重新提交审核", en: "Resubmitted for review") : CheinCopy(zh: "主理人确认后生效，预计 1–3 天", en: "Takes effect after the club manager confirms, usually 1–3 days"), style: .body, color: CheinColor.textSecondary)
            L18Card {
                VStack(alignment: .leading) {
                    L18Label(copy: CheinCopy(zh: "老建筑年份线索", en: "Years on the old buildings"), style: .body, weight: .semibold)
                    L18Label(copy: CheinCopy(zh: "第二章 · 消失的钟楼", en: "Chapter 2 · The vanished bell tower"), style: .footnote, color: CheinColor.textSecondary)
                    L18Label(copy: CheinCopy(zh: "上海音乐厅", en: "Shanghai Concert Hall"), style: .footnote, color: CheinColor.textSecondary)
                }
                .padding(.horizontal, CheinSpace.side)
            }
            CheinButton(CheinCopy(zh: "查看承接进度", en: "View hosting progress").text(lang)) {
                opened = CheinLink.to("topic-merchant-info")
                report(CheinCopy(zh: "已打开承接进度", en: "Opened hosting progress"))
            }
            if live == "review" {
                CheinButton(CheinCopy(zh: "返回商家首页", en: "Back to merchant home").text(lang), kind: .secondary) {
                    opened = CheinLink.to("my-projects")
                    report(CheinCopy(zh: "已回到商家首页", en: "Back to merchant home"))
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18Card {
                    VStack(alignment: .leading) {
                        L18Label(copy: CheinCopy(zh: "承接标的", en: "Taker subject"), style: .caption, color: CheinColor.textTertiary)
                        L18Label(copy: CheinCopy(zh: "上海音乐厅", en: "Shanghai Concert Hall"), style: .title3, weight: .bold)
                        L18Label(copy: CheinCopy(zh: "老建筑年份线索 · 第二章 · 消失的钟楼", en: "Years on the old buildings · Chapter 2 · The vanished bell tower"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                .padding(.horizontal, CheinSpace.side)
                L18SectionTitle(copy: CheinCopy(zh: "你的门店", en: "Your store"))
                Button {
                    opened = CheinLink.to("poi-detail")
                    report(CheinCopy(zh: "已打开门店", en: "Opened the shop"))
                } label: {
                    L18Card {
                        HStack {
                            CheinColor.secondaryFill.frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight).clipShape(CheinRadius.continuous(CheinRadius.m))
                            VStack(alignment: .leading) {
                                L18Label(copy: CheinCopy(zh: "营业时间 10:00–22:00", en: "Business hours 10:00–22:00"), style: .caption, color: CheinColor.textTertiary)
                                L18Label(copy: CheinCopy(zh: "大世界茶室", en: "Great World tea room"), style: .body, weight: .semibold)
                                L18Label(copy: CheinCopy(zh: "西藏南路 1 号 2 楼", en: "1 Xizang South Road, 2nd floor"), style: .footnote, color: CheinColor.textSecondary)
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                }
                .buttonStyle(L18TopicEditorPressStyle())
                .padding(.horizontal, CheinSpace.side)

                fieldButton(
                    CheinCopy(zh: "承接地点", en: "Hosting place"),
                    address.isEmpty ? CheinCopy(zh: "点击选择承接地点", en: "Tap to choose a hosting place") : CheinCopy(zh: address, en: address),
                    error: touched && address.isEmpty ? CheinCopy(zh: "请选择承接地点", en: "Choose a hosting place") : nil,
                    required: true
                ) { sheet = .poi }
                L18Card {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L18Req(copy: CheinCopy(zh: "承接说明", en: "Hosting note"))
                            .padding(.horizontal, CheinSpace.side)
                        L18Multiline(title: CheinCopy(zh: "填写可用空间、接待安全条件、拍摄许可、现场可配置物料", en: "Space you can offer, safety, photo permission, and what you can set up"), text: $rule)
                        L18Label(copy: CheinCopy(zh: "\(min(rule.count, 500))/500", en: "\(min(rule.count, 500))/500"), style: .caption, color: CheinColor.textTertiary)
                            .padding(.horizontal, CheinSpace.side)
                        if touched && rule.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            L18Label(copy: CheinCopy(zh: "请填写承接说明", en: "Enter a hosting note"), style: .footnote, color: CheinColor.destructive)
                                .padding(.horizontal, CheinSpace.side)
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                photoBlock
                L18SectionTitle(copy: CheinCopy(zh: "可配合的时间", en: "Times you can host"))
                L18Card {
                    fieldButton(
                        CheinCopy(zh: "可配合日期", en: "Dates you can host"),
                        dateLabel,
                        error: touched && (startDay == nil || endDay == nil) ? CheinCopy(zh: "请选择可配合日期", en: "Choose the dates you can host") : nil,
                        required: true,
                        icon: "calendar",
                        framed: false
                    ) { sheet = .cal }
                    .accessibilityLabel(CheinCopy(zh: "选择可配合日期区间", en: "Choose the date range you can host").text(lang))
                    fieldButton(
                        CheinCopy(zh: "每日可接待时段", en: "Daily hosting window"),
                        slot.isEmpty ? CheinCopy(zh: "点击选择时段", en: "Tap to choose a time") : CheinCopy(zh: slot, en: slot),
                        error: nil,
                        optional: CheinCopy(zh: "选填", en: "Optional"),
                        framed: false
                    ) { sheet = .time }
                    VStack(alignment: .leading, spacing: 4) {
                        L18Label(copy: CheinCopy(zh: "限定人数", en: "Guest limit"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                        CheinField(CheinCopy(zh: "不填则不限", en: "Leave blank for no limit").text(lang), text: $limit)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.side)
                }
                .padding(.horizontal, CheinSpace.side)
                if live == "submitting" {
                    ProgressView()
                        .tint(CheinColor.primaryText)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .padding(.horizontal, CheinSpace.side)
                        .accessibilityLabel(submitTitle.text(lang))
                } else {
                    L18GateButton(
                        title: submitTitle,
                        ready: missing == nil,
                        missing: missing ?? CheinCopy(zh: "请先填完必填项", en: "Fill in the required fields first"),
                        action: { live = "submitting" },
                        onMissing: {
                            touched = true
                            report($0)
                        }
                    )
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .onChange(of: rule) { _, next in
            if next.count > 500 { rule = String(next.prefix(500)) }
        }
    }

    private var dateLabel: CheinCopy {
        guard let startDay, let endDay else {
            return CheinCopy(zh: "点击选择日期区间", en: "Tap to choose a date range")
        }
        let start = String(format: "2026-12-%02d", startDay)
        let end = String(format: "2026-12-%02d", endDay)
        return CheinCopy(zh: "\(start)  至  \(end)", en: "\(start) to \(end)")
    }

    private var photoBlock: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Req(copy: CheinCopy(zh: "承接图片", en: "Hosting photos"))
            if photos == 0 {
                Button {
                    photos = 1
                    report(CheinCopy(zh: "已添加现场照片", en: "On-site photo added"))
                } label: {
                    VStack {
                        Image(systemName: "plus").font(.chein(.title3, weight: .semibold))
                        L18Label(copy: CheinCopy(zh: "上传现场照片", en: "Upload on-site photos"), style: .body, weight: .semibold, align: .center)
                        L18Label(copy: CheinCopy(zh: "5:3 横图，1–9 张", en: "5:3 landscape, 1–9 photos"), style: .footnote, color: CheinColor.textSecondary, align: .center)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(L18TopicEditorPressStyle())
                .foregroundStyle(CheinColor.textPrimary)
            } else {
                HStack {
                    ForEach(0..<photos, id: \.self) { index in
                        ZStack(alignment: .topTrailing) {
                            CheinColor.secondaryFill
                                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                                .clipShape(CheinRadius.continuous(CheinRadius.s))
                            Button {
                                photos = max(0, photos - 1)
                                report(CheinCopy(zh: "已删除现场照片", en: "On-site photo removed"))
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.chein(.caption, weight: .bold))
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            }
                            .buttonStyle(L18TopicEditorPressStyle())
                            .accessibilityLabel(Text(lang == .en ? "Remove photo \(index + 1)" : "删除场地照片 \(index + 1)"))
                        }
                    }
                    if photos < 9 {
                        Button {
                            photos += 1
                            report(CheinCopy(zh: "已添加现场照片", en: "On-site photo added"))
                        } label: {
                            VStack {
                                Image(systemName: "plus").font(.chein(.body, weight: .semibold))
                                L18Label(copy: CheinCopy(zh: "添加照片", en: "Add photo"), style: .caption, align: .center)
                            }
                            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                        }
                        .buttonStyle(L18TopicEditorPressStyle())
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityLabel(CheinCopy(zh: "添加场地照片", en: "Add a venue photo").text(lang))
                    }
                }
            }
            if touched && photos < 1 {
                L18Label(copy: CheinCopy(zh: "请上传至少 1 张现场照片", en: "Upload at least 1 on-site photo"), style: .footnote, color: CheinColor.destructive)
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private func fieldButton(
        _ title: CheinCopy,
        _ value: CheinCopy,
        error: CheinCopy?,
        required: Bool = false,
        optional: CheinCopy? = nil,
        icon: String = "chevron.right",
        framed: Bool = true,
        go: @escaping () -> Void
    ) -> some View {
        let button = Button(action: go) {
            VStack(alignment: .leading) {
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.cardGap) {
                    if required {
                        L18Req(copy: title)
                    } else {
                        L18Label(copy: title, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                    }
                    if let optional {
                        L18Label(copy: optional, style: .caption, color: CheinColor.textTertiary)
                    }
                }
                HStack {
                    L18Label(copy: value, style: .body, color: value.zh.hasPrefix("点击") || value.en.hasPrefix("Tap") ? CheinColor.textTertiary : CheinColor.textPrimary)
                    Spacer(minLength: CheinSpace.side)
                    Image(systemName: icon).font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
                }
                .frame(minHeight: CheinSpace.fieldHeight)
                if let error {
                    L18Label(copy: error, style: .footnote, color: CheinColor.destructive)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(L18TopicEditorPressStyle())
        return Group {
            if framed {
                button
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    .padding(.horizontal, CheinSpace.side)
            } else {
                button
            }
        }
    }

    @ViewBuilder
    private func sheetContent(_ kind: Sheet) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                switch kind {
                case .poi:
                    L18SheetHeader(title: CheinCopy(zh: "选择承接地点", en: "Choose a hosting location"), onClose: { sheet = nil })
                    ForEach(places.indices, id: \.self) { index in
                        Button {
                            address = places[index].0.zh
                            sheet = nil
                            report(CheinCopy(zh: "已选择\(places[index].0.zh)", en: "Selected \(places[index].0.en)"))
                        } label: {
                            HStack {
                                Image(systemName: "mappin").font(.chein(.body)).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                VStack(alignment: .leading) {
                                    L18Label(copy: places[index].0, style: .body, weight: .semibold)
                                    L18Label(copy: places[index].1, style: .footnote, color: CheinColor.textSecondary)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                        }
                        .buttonStyle(L18TopicEditorPressStyle())
                        .foregroundStyle(CheinColor.textPrimary)
                    }
                case .time:
                    L18SheetHeader(title: CheinCopy(zh: "可配合时间", en: "Available times"), onClose: { sheet = nil })
                    ForEach(slots.indices, id: \.self) { index in
                        Button {
                            slot = slots[index].0.zh
                            sheet = nil
                            report(CheinCopy(zh: "可配合时间：\(slots[index].0.zh)", en: "Available time: \(slots[index].0.en)"))
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    L18Label(copy: slots[index].0, style: .body, weight: .semibold)
                                    L18Label(copy: slots[index].1, style: .footnote, color: CheinColor.textSecondary)
                                }
                                Spacer(minLength: CheinSpace.side)
                                if slot == slots[index].0.zh {
                                    Image(systemName: "checkmark").font(.chein(.body, weight: .bold))
                                }
                            }
                            .frame(minHeight: CheinSpace.rowHeight)
                            .padding(.horizontal, CheinSpace.side)
                        }
                        .buttonStyle(L18TopicEditorPressStyle())
                        .foregroundStyle(CheinColor.textPrimary)
                    }
                case .cal:
                    L18SheetHeader(title: CheinCopy(zh: "选择可配合日期", en: "Choose the dates you can host"), onClose: { sheet = nil })
                    HStack {
                        L18Label(copy: CheinCopy(zh: "2026年12月", en: "December 2026"), style: .body, weight: .semibold)
                        Spacer(minLength: CheinSpace.side)
                        L18Label(copy: calSummary, style: .footnote, color: CheinColor.textSecondary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    let weeks = lang == .en ? ["S", "M", "T", "W", "T", "F", "S"] : ["日", "一", "二", "三", "四", "五", "六"]
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7)) {
                        ForEach(weeks.indices, id: \.self) { index in
                            Text(weeks[index]).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary).frame(minHeight: CheinHit.minimum)
                        }
                        ForEach(0..<2, id: \.self) { _ in Color.clear.frame(minHeight: CheinHit.minimum) }
                        ForEach(1...31, id: \.self) { day in
                            let disabled = day < 11
                            let on = day == calA || day == calB
                            let inside = calA != nil && calB != nil && day > min(calA ?? day, calB ?? day) && day < max(calA ?? day, calB ?? day)
                            Button {
                                guard !disabled else { return }
                                if calA == nil || calB != nil {
                                    calA = day
                                    calB = nil
                                } else if let calA, day < calA {
                                    self.calA = day
                                } else {
                                    calB = day
                                }
                            } label: {
                                Text("\(day)")
                                    .font(.chein(.body, weight: on ? .bold : .regular))
                                    .foregroundStyle(disabled ? CheinColor.textTertiary : on ? CheinColor.primaryText : CheinColor.textPrimary)
                                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                                    .background(on ? CheinColor.primaryFill : inside ? CheinColor.secondaryFill : Color.clear, in: Circle())
                            }
                            .buttonStyle(L18TopicEditorPressStyle())
                            .disabled(disabled)
                            .accessibilityLabel(Text(lang == .en ? "\(day) December" : "12月\(day)日"))
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L18GateButton(
                        title: CheinCopy(zh: "确定", en: "OK"),
                        ready: calA != nil && calB != nil,
                        missing: CheinCopy(zh: "先选开始日期", en: "Pick a start date first"),
                        action: {
                            startDay = calA
                            endDay = calB
                            sheet = nil
                            report(CheinCopy(zh: "已选好可配合日期", en: "Available dates selected"))
                        },
                        onMissing: { report($0) }
                    )
                    .padding(CheinSpace.side)
                }
            }
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationBackground(CheinColor.ground)
    }

    private var calSummary: CheinCopy {
        if let calA, let calB {
            return CheinCopy(zh: "12月\(calA)日 至 12月\(calB)日", en: "\(calA) Dec to \(calB) Dec")
        }
        if let calA {
            return CheinCopy(zh: "12月\(calA)日起", en: "From \(calA) Dec")
        }
        return CheinCopy(zh: "先选开始日期", en: "Pick a start date first")
    }

    private func message(_ title: CheinCopy, _ detail: CheinCopy, _ button: CheinCopy, go: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: title, style: .title3, weight: .semibold)
            L18Label(copy: detail, style: .body, color: CheinColor.textSecondary)
            CheinButton(button.text(lang), action: go)
            if live == "not-merchant" {
                CheinButton(L18Copy.back.text(lang), kind: .secondary) { report(CheinCopy(zh: "已返回", en: "Went back")) }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func report(_ copy: CheinCopy) { toast = copy }
}

#Preview("topic-merchant-info") {
    TopicMerchantInfoScreen(state: "normal")
}
