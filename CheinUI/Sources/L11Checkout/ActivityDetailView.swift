import SwiftUI
import CheinDesign
import CheinAssets

/// proto ticketing-a/zzz-r2-1219f.js `activity-detail` (H): stamp hero + seal, serif title, stats, `.r2-list` rows,
/// ticket pick rows, reviews and one primary in the bottom dock. System back and toolbar; ♡ / ··· trailing.
struct ActivityDetailView: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var reloading = false
    @State private var peopleOpen = false
    @Environment(\.l11LiveMenu) private var liveMenu

    private var state: String { store.activityState }
    private var activity: L11Activity { store.activity }
    private var hidesTools: Bool {
        ["loading", "error", "empty", "missing-param", "gate"].contains(state)
    }

    var body: some View {
        L11Scroll(
            scrollTo: store.ownerForm ? "owner-form" : (store.ticketAttention ? "tickets" : nil),
            scrollToken: store.ticketScroll
        ) {
            VStack(alignment: .leading, spacing: 0) {
                content
                if typeSize.isAccessibilitySize && !hidesTools { dock }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if !typeSize.isAccessibilitySize && !hidesTools { dock }
            }
        }
        // proto `ad.nav`: the shell states keep the plain 活动 large title; the loaded page is a clear bar.
        .l11Nav(title: hidesTools ? pair("活动", "Event") : "", showsTitle: hidesTools, back: { store.pop() }) { tools }
        .sheet(isPresented: $peopleOpen) { peopleSheet }
    }

    @ViewBuilder
    private var content: some View {
        if state == "loading" {
            L11Skeleton()
        } else if state == "error" {
            L11Status(
                systemImage: "wifi.slash",
                title: pair("活动没能打开", "Couldn’t open this event"),
                detail: pair("检查网络后重试", "Check your connection and try again"),
                actionTitle: pair("重试", "Try again"),
                busy: reloading,
                action: {
                    guard reloading == false else { return }
                    reloading = true
                    Task {
                        try? await Task.sleep(for: .milliseconds(900))
                        reloading = false
                        store.applyActivity("normal")
                    }
                }
            )
        } else if state == "empty" {
            L11Status(
                systemImage: "calendar",
                title: pair("活动不存在", "Event not found"),
                detail: pair("可能已被主办方删除", "The host may have removed it"),
                actionTitle: pair("看看其他活动", "Browse events"),
                action: { store.go(CheinLink.to("activity-list")) }
            )
        } else if state == "missing-param" {
            L11Status(
                systemImage: "link",
                title: pair("链接不完整", "Incomplete link"),
                detail: pair("换个入口再试", "Try opening it another way"),
                actionTitle: pair("看看其他活动", "Browse events"),
                action: { store.go(CheinLink.to("activity-list")) }
            )
        } else if state == "gate" {
            L11Status(
                systemImage: "lock.fill",
                title: pair("俱乐部成员活动", "Members-only event"),
                detail: pair("加入外滩夜行俱乐部后查看", "Join Bund Night Club to see it"),
                actionTitle: pair("查看俱乐部", "View club"),
                action: { store.go(CheinLink.to("club-detail"), params: ["id": "c1"]) }
            )
        } else {
            loaded
        }
    }

    @ViewBuilder
    private var tools: some View {
        if hidesTools == false {
            HStack(spacing: CheinRadius.xs) {
                L11GlassIcon(systemImage: "heart.fill", label: pair("收藏", "Save")) {
                    store.toast(pair("已收藏活动", "Event saved"))
                }
                L11GlassIcon(systemImage: "ellipsis", label: pair("更多", "More")) {
                    // CheinHost `menu` picture (`L11ShareSample`): the live menu opens from this same ⋯.
                    if let liveMenu {
                        liveMenu.tool.wrappedValue = .menu
                    } else {
                        store.dialog = .more
                        store.pulse(.light)
                    }
                }
                .modifier(L11LiveMenuAnchor())
                .cheinMenuSource()
            }
        }
    }

    private var loaded: some View {
        VStack(alignment: .leading, spacing: 0) {
            hero
            if state == "cancelled" {
                L11StatusRow(
                    symbol: "exclamationmark.triangle",
                    tint: CheinPaper.danger,
                    title: pair("主办方已取消", "Cancelled by the host"),
                    sub: pair("原因：场地临时封闭", "Reason: venue closed"),
                    value: pair("退款进度", "Refund"),
                    action: { store.go(CheinLink.to("order-list")) }
                )
                .padding(.top, 22)
            }
            if state == "cancel-blocked" {
                L11StatusRow(
                    symbol: "exclamationmark.triangle",
                    tint: CheinPaper.warn,
                    title: pair("暂不能取消这场活动", "Can’t cancel this event yet"),
                    sub: pair("稍后重新检查", "Check again later"),
                    value: pair("重新检查", "Check"),
                    action: { store.ownerForm = true }
                )
                .padding(.top, 22)
            }
            stats
            if state == "joined" || state == "ended" { trip }
            whenWhere
            about
            host
            roster
            templates
            tickets
            reviews
            if store.ownerForm {
                ownerForm
                    .id("owner-form")
            }
        }
    }

    // MARK: hero + stats

    private var seal: String {
        switch activity.id {
        case "a2": "影"
        case "a3": "宝"
        default: "夜"
        }
    }

    private var hero: some View {
        L11PaperHero(picture: activity.img, seal: seal, title: activity.name.text(lang), sub: activity.date.text(lang)) {
            L11Kicker(status: badgeText, tone: badgeTone, words: [activity.category.text(lang)])
        } meta: {
            EmptyView()
        }
    }

    private var badgeText: String {
        switch state {
        case "joined": pair("已报名", "Signed up")
        case "ended": pair("已结束", "Ended")
        case "cancelled": pair("已取消", "Cancelled")
        case "sold-out": pair("已满员", "Full")
        default: activity.status.text(lang)
        }
    }

    private var badgeTone: Color {
        switch state {
        case "joined": CheinPaper.coral
        case "ended": CheinPaper.ink3
        case "cancelled": CheinPaper.danger
        case "sold-out": CheinPaper.warn
        default: CheinPaper.jade
        }
    }

    /// `R2.stats`: 已报名 / 评分 / 起价 (the lowest price of sessions not yet passed).
    private var stats: some View {
        let prices = activity.tickets.filter { !$0.passed }.map(\.price)
        let from = prices.min() ?? 0
        return CheinPaperStats([
            CheinPaperStat(pair("已报名", "Going"), value: "\(activity.joined)") {
                store.toast(pair("已报名 \(activity.joined) 人", "\(activity.joined) going"))
            },
            CheinPaperStat(pair("评分", "Rating"), value: activity.rating),
            CheinPaperStat(pair("起价", "From"), value: from > 0 ? L11Money.plain(from) : pair("免费", "Free"))
        ])
        .padding(.top, 22)
    }

    private var trip: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(pair("我的行程", "My trip"))
            L11SealSteps(done: state == "ended" ? 4 : 1, items: [
                (glyph: "报", label: pair("报名", "Signed up")),
                (glyph: "验", label: pair("核验", "Check-in")),
                (glyph: seal, label: pair("出发", "Go")),
                (glyph: "终", label: pair("终点", "Finish"))
            ])
        }
    }

    // MARK: sections

    private var whenWhere: some View {
        let first = activity.tickets.first { $0.id == store.selectedTicket } ?? activity.tickets[0]
        return VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(pair("时间与地点", "When and where"))
            CheinPaperList {
                CheinPaperRow(
                    activity.date.text(lang),
                    subtitle: pair("报名截止 \(first.deadline.zh)", "Sign-up closes \(first.deadline.en)"),
                    chevron: false,
                    titleWeight: .semibold
                ) {
                    CheinPaperLeadIcon("calendar")
                }
                CheinPaperRow(
                    activity.address.text(lang),
                    subtitle: pair("集合点", "Meeting point"),
                    separator: 70,
                    titleWeight: .semibold,
                    action: {
                        store.dialog = .address(full: true)
                        store.pulse(.selection)
                    }
                ) {
                    CheinPaperLeadIcon("mappin")
                }
                .accessibilityLabel(pair("集合点 \(activity.address.zh)", "Meeting point \(activity.address.en)"))
                .cheinMenuSource()
                CheinPaperRow(
                    pair("主题路线", "Topic route"),
                    subtitle: activity.templates.first?.name.text(lang),
                    separator: 70,
                    titleWeight: .semibold,
                    action: { store.go(CheinLink.to("topic-detail"), params: ["id": activity.topic]) }
                ) {
                    CheinPaperLeadIcon("point.topleft.down.to.point.bottomright.curvepath")
                }
            }
        }
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(pair("关于", "About"))
            Text(activity.about.text(lang))
                .font(.chein(.body))
                .lineSpacing(5)
                .foregroundStyle(CheinPaper.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinPaperMetric.side)
        }
    }

    private var host: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(activity.shop ? pair("主办方", "Host") : pair("主理人", "Organizer"))
            CheinPaperList {
                CheinPaperRow(
                    activity.host.text(lang),
                    subtitle: activity.shop ? pair("商家", "Merchant") : activity.hostRole.text(lang),
                    titleWeight: .semibold,
                    action: {
                        if activity.shop { store.go(CheinLink.to("merchant-intro")) } else { store.go(CheinLink.to("friend-profile"), params: ["id": "u1"]) }
                    }
                ) {
                    L11Avatar(name: activity.host.text(lang), index: 0)
                        .scaleEffect(40 / CheinHit.minimum)
                        .frame(width: 40, height: 40)
                }
            }
        }
    }

    private var roster: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(pair("\(activity.joined) 人已报名", "\(activity.joined) going"))
            CheinPaperList {
                CheinPaperRow("", action: {
                    peopleOpen = true
                    store.pulse(.selection)
                }) {
                    L11AvatarStack(names: L11Fixtures.people.map { $0.name.text(lang) }, total: activity.joined)
                } trailing: {
                    Text(pair("全部", "All"))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                }
                .accessibilityLabel(pair("查看已报名的人", "See who’s going"))
            }
        }
    }

    private var peopleSheet: some View {
        NavigationStack {
            ScrollView {
                CheinPaperList {
                    ForEach(Array(L11Fixtures.people.enumerated()), id: \.element.id) { index, person in
                        CheinPaperRow(
                            person.name.text(lang),
                            separator: index == 0 ? nil : 70,
                            titleWeight: .semibold,
                            action: {
                                peopleOpen = false
                                store.go(CheinLink.to("friend-profile"), params: ["id": person.id])
                            }
                        ) {
                            L11Avatar(name: person.name.text(lang), index: index)
                                .scaleEffect(40 / CheinHit.minimum)
                                .frame(width: 40, height: 40)
                        }
                    }
                }
                .padding(.vertical, 8)
            }
            .background(CheinPaper.ground)
            .navigationTitle(pair("已报名", "Going"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        peopleOpen = false
                    } label: {
                        Image(systemName: "xmark")
                            .font(.chein(.body, weight: .semibold))
                    }
                    .foregroundStyle(CheinPaper.ink)
                    .accessibilityLabel(pair("关闭", "Close"))
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var templates: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(pair("玩法", "Play"))
            CheinPaperList {
                ForEach(Array(activity.templates.enumerated()), id: \.element.id) { index, template in
                    CheinPaperRow(
                        template.name.text(lang),
                        subtitle: template.meta.text(lang),
                        separator: index == 0 ? nil : 70,
                        titleWeight: .semibold,
                        action: { store.go(CheinLink.to("template-detail"), params: ["id": template.id]) }
                    ) {
                        CheinPicture(template.img)
                            .frame(width: 48, height: 48)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
        }
    }

    private var tickets: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(pair("票种", "Tickets"))
            if state == "no-tickets" {
                L11StatusRow(
                    symbol: "ticket",
                    title: pair("暂无票种", "No tickets yet"),
                    sub: pair("主办方还没开放报名", "Sign-up isn’t open yet")
                )
            } else {
                CheinPaperList {
                    ForEach(Array(activity.tickets.enumerated()), id: \.element.id) { index, ticket in
                        ticketRow(ticket, separator: index > 0)
                    }
                }
                .overlay {
                    RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous)
                        .strokeBorder(CheinPaper.danger, lineWidth: store.ticketAttention ? 1.5 : 0)
                        .padding(.horizontal, CheinPaperMetric.side)
                        .allowsHitTesting(false)
                }
                .l11Shake(store.ticketScroll)
                .animation(CheinMotion.press, value: store.ticketAttention)
            }
        }
        .id("tickets")
    }

    private func ticketRow(_ ticket: L11Ticket, separator: Bool) -> some View {
        let off = ticket.left <= 0 || ticket.passed || state == "sold-out"
        let canPick = !["joined", "ended", "cancelled", "sold-out"].contains(state)
        return L11PickRow(
            title: ticket.name.text(lang),
            sub: ticket.meta(forceSoldOut: state == "sold-out", lang: lang),
            isOn: canPick && !off && store.selectedTicket == ticket.id,
            off: off,
            separator: separator,
            action: { store.pickActivityTicket(ticket, lang: lang) }
        ) {
            Text(ticket.priceText(lang: lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .monospacedDigit()
        }
    }

    private var reviews: some View {
        let comments = store.extraComments + activity.comments
        let score = Int((Double(activity.rating) ?? 0).rounded())
        return VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(pair("评价", "Reviews")) {
                Button {
                    store.reviewRating = 0
                    store.reviewText = ""
                    store.reviewImages = 0
                    store.sheet = .review
                } label: {
                    Text(pair("写评价", "Write a review"))
                        .foregroundStyle(CheinPaper.coral)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L11PressStyle())
            }
            HStack(alignment: .center, spacing: 12) {
                Text(activity.rating)
                    .font(.cheinNumber(40, relativeTo: .largeTitle))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink)
                VStack(alignment: .leading, spacing: 4) {
                    CheinPaperStars(score, size: 13)
                    Text(pair("\(comments.count) 条评价", comments.count == 1 ? "1 review" : "\(comments.count) reviews"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                }
            }
            .padding(.horizontal, CheinPaperMetric.side)
            .padding(.bottom, 12)
            .accessibilityElement(children: .combine)
            if state == "review-failed" {
                L11StatusRow(
                    symbol: "exclamationmark.triangle",
                    tint: CheinPaper.danger,
                    title: pair("评价没有发布", "Review not posted"),
                    sub: pair("评分和文字已保留", "Your rating and text are kept"),
                    value: pair("重试", "Retry"),
                    action: { store.sheet = .review }
                )
                .padding(.bottom, 12)
            }
            if comments.isEmpty {
                L11StatusRow(
                    symbol: "star",
                    title: pair("还没有评价", "No reviews yet"),
                    sub: pair("参加后来写第一条", "Be the first after you go")
                )
            } else {
                CheinPaperList {
                    ForEach(Array(comments.enumerated()), id: \.element.id) { index, comment in
                        commentRow(comment, index: index)
                    }
                }
            }
        }
    }

    private func commentRow(_ comment: L11Comment, index: Int) -> some View {
        HStack(alignment: .top, spacing: 14) {
            L11Avatar(name: comment.name.text(lang), index: index + 2)
                .scaleEffect(40 / CheinHit.minimum)
                .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(comment.name.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                    CheinPaperStars(comment.rating, size: 11)
                        .accessibilityLabel(pair("\(comment.rating) 星", "\(comment.rating) stars"))
                    Spacer(minLength: 6)
                    Text(comment.time.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinPaper.ink3)
                }
                Text(comment.text.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) {
            if index > 0 { CheinPaperHairline(inset: 70) }
        }
        .accessibilityElement(children: .combine)
    }

    private var ownerForm: some View {
        let empty = store.cancelReason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(pair("取消活动", "Cancel event")) {
                Button {
                    store.ownerForm = false
                    store.pulse(.selection)
                } label: {
                    Text(pair("收起", "Hide"))
                        .foregroundStyle(CheinPaper.ink2)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L11PressStyle())
            }
            VStack(alignment: .leading, spacing: 12) {
                TextField(
                    pair("取消原因（会展示给已报名的人）", "Reason (shown to people going)"),
                    text: Binding(get: { store.cancelReason }, set: { store.cancelReason = String($0.prefix(100)) }),
                    axis: .vertical
                )
                .font(.chein(.body))
                .foregroundStyle(CheinPaper.ink)
                .lineLimit(3...6)
                .padding(16)
                .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
                .accessibilityLabel(pair("取消原因", "Reason"))
                Text(pair("未核销的报名全额退款并下架，不可撤销。", "Every unused sign-up is fully refunded and the event is taken down. This can’t be undone."))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink3)
                    .fixedSize(horizontal: false, vertical: true)
                L11Pill(
                    title: pair("确认取消并退款", "Cancel and refund"),
                    kind: .destructive,
                    dimmed: empty && store.ownerBusy == false,
                    busy: store.ownerBusy,
                    haptic: .light
                ) {
                    guard store.ownerBusy == false else { return }
                    store.submitOwnerCancel(lang: lang)
                }
            }
            .padding(.horizontal, CheinPaperMetric.side)
        }
        .l11Settle()
    }

    // MARK: dock

    @ViewBuilder
    private var dock: some View {
        switch state {
        case "cancelled":
            EmptyView()
        case "owner", "cancel-blocked":
            L11Dock {
                L11Pill(title: pair("取消活动并退款", "Cancel event and refund"), kind: .destructive, haptic: .light) {
                    store.ownerForm = true
                    store.pulse(.warning)
                }
            }
        case "joined":
            L11Dock {
                L11DockButton(title: pair("查看报名", "View my ticket")) {
                    store.go(CheinLink.to("ticket-wallet"))
                }
            }
        case "ended":
            L11Dock {
                L11DockButton(title: pair("查看足迹", "View my trip")) {
                    store.go(CheinLink.to("participation-detail"), params: ["id": store.activity.id])
                }
            }
        case "sold-out":
            L11Dock {
                L11DockButton(title: pair("加入候补", "Join waitlist")) {
                    store.joinWaitlistFromActivity()
                }
            }
        case "no-tickets":
            L11Dock {
                L11DockButton(title: pair("暂无票种", "No tickets"), enabled: false) {}
            }
        default:
            L11Dock {
                L11DockButton(title: signUpTitle) {
                    store.openCheckoutFromActivity(lang: lang)
                }
                .accessibilityIdentifier("activity.signup")
            }
        }
    }

    private var signUpTitle: String {
        guard let ticket = activity.tickets.first(where: { $0.id == store.selectedTicket }) else {
            return pair("选择票种", "Pick a ticket")
        }
        if ticket.price > 0 {
            return pair("报名 · \(L11Money.plain(ticket.price))", "Sign up · \(L11Money.plain(ticket.price))")
        }
        return pair("免费报名", "Sign up free")
    }

    private func pair(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}

struct L11ReviewSheet: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L11Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                // Sheet Close is leading (owner 12-19).
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    CheinGlassClose { store.sheet = nil }
                    Text(t("评价场次", "Rate this session"))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                }
                Text(t("未参与本次活动的评价不计首评积分", "Reviews for events you didn't attend don't earn first-review points"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                HStack(spacing: CheinRadius.xs) {
                    ForEach(1...5, id: \.self) { star in
                        Button {
                            store.reviewRating = star
                            store.pulse(.selection)
                        } label: {
                            Image(systemName: star <= store.reviewRating ? "star.fill" : "star")
                                .font(.chein(.title2))
                                .foregroundStyle(star <= store.reviewRating ? CheinColor.warning : CheinColor.textTertiary)
                                .frame(width: 46, height: 46)
                                .scaleEffect(star <= store.reviewRating ? 1.12 : 1)
                                .animation(CheinMotion.pop, value: store.reviewRating)
                        }
                        .buttonStyle(L11PressStyle())
                        .accessibilityLabel(starName(star))
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(t("选择评分", "Choose a rating"))
                TextField(
                    t("写下你的真实体验", "Write about your real experience"),
                    text: Binding(
                        get: { store.reviewText },
                        set: { store.reviewText = String($0.prefix(300)) }
                    ),
                    axis: .vertical
                )
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(nil)
                .frame(minHeight: 96, alignment: .topLeading)
                .padding(CheinRadius.s)
                .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.s))
                .accessibilityLabel(t("评价内容", "Review content"))
                photos
                L11Pill(
                    title: t("发布评价", "Post review"),
                    dimmed: (store.reviewRating == 0 || store.reviewText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) && store.reviewBusy == false,
                    busy: store.reviewBusy
                ) {
                    store.submitReview(lang: lang)
                }
            }
            .padding(CheinSpace.side)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var photos: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: CheinRadius.s)], alignment: .leading, spacing: CheinRadius.s) {
            ForEach(0..<store.reviewImages, id: \.self) { index in
                ZStack(alignment: .topTrailing) {
                    Button {
                        store.toast(t("查看大图", "View full-size image"))
                    } label: {
                        CheinPicture(L11Fixtures.reviewImage(index))
                            .frame(width: 64, height: 64)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(L11PressStyle())
                    .accessibilityLabel(t("查看评论大图", "View comment image"))
                    Button {
                        store.reviewImages = max(0, store.reviewImages - 1)
                        store.pulse(.selection)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: 20, height: 20)
                            .background(CheinColor.primaryText.opacity(0.6), in: Circle())
                            .padding(3)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum, alignment: .topTrailing)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L11PressStyle())
                    .accessibilityLabel(t("删除这张评论图", "Delete this comment image"))
                }
                .frame(width: 64, height: 64, alignment: .topTrailing)
            }
            if store.reviewImages < 9 {
                Button {
                    store.reviewImages += 1
                    store.pulse(.selection)
                } label: {
                    VStack(spacing: CheinRadius.xs) {
                        Image(systemName: "camera")
                            .font(.chein(.body))
                        Text(t("添加图片", "Add image"))
                            .font(.chein(.caption))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(width: 64, height: 64)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                }
                .buttonStyle(L11PressStyle())
            }
        }
    }

    private func starName(_ star: Int) -> String {
        switch star {
        case 1: t("1 星", "1 star")
        case 2: t("2 星", "2 stars")
        case 3: t("3 星", "3 stars")
        case 4: t("4 星", "4 stars")
        case 5: t("5 星", "5 stars")
        default: t("\(star) 星", "\(star) stars")
        }
    }

    private func t(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}

#Preview("Activity") {
    L11CheckoutRoot(pageID: "activity-detail", state: "normal")
        .l11CheckoutPreview(true)
}

#Preview("Activity sold out") {
    L11CheckoutRoot(pageID: "activity-detail", state: "sold-out")
        .l11CheckoutPreview(true)
        .environment(\.cheinLang, .en)
}

#Preview("Activity owner") {
    L11CheckoutRoot(pageID: "activity-detail", state: "owner")
        .l11CheckoutPreview(true)
}
