import SwiftUI
import CheinDesign

struct ActivityDetailView: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang

    private var state: String { store.activityState }
    private var activity: L11Activity { L11Fixtures.night }
    private var hidesTools: Bool {
        ["loading", "error", "empty", "missing-param", "gate"].contains(state)
    }

    var body: some View {
        L11Scroll {
            if state == "loading" {
                L11Skeleton()
            } else if state == "error" {
                L11Status(
                    systemImage: "wifi.exclamationmark",
                    title: pair("活动详情无法打开", "Couldn’t open event details"),
                    detail: pair("网络开小差了，请稍后重试", "Connection hiccup. Try again in a moment."),
                    actionTitle: pair("重新读取", "Reload"),
                    action: { store.applyActivity("normal") }
                )
            } else if state == "empty" {
                L11Status(
                    systemImage: "calendar",
                    title: pair("活动不存在", "Event doesn't exist"),
                    actionTitle: pair("返回活动列表", "Back to events"),
                    action: { store.go("activity-list") }
                )
            } else if state == "missing-param" {
                L11Status(
                    systemImage: "exclamationmark.triangle",
                    title: pair("链接缺少活动信息", "Link is missing event info"),
                    detail: pair("这条链接不完整，换个入口再试", "This link is incomplete. Try another entry point"),
                    actionTitle: pair("返回", "Back"),
                    action: { store.pop() }
                )
            } else if state == "gate" {
                L11Status(
                    systemImage: "lock",
                    title: pair("来自俱乐部的活动，加入后查看", "An event from a club. Join to view"),
                    detail: pair("这是外滩夜行俱乐部的成员活动", "This is a Bund Night Walk club member event"),
                    actionTitle: pair("去加入俱乐部", "Join a club"),
                    action: { store.go("club-detail") }
                )
            } else {
                loaded
            }
        }
        .safeAreaInset(edge: .bottom) {
            if hidesTools == false { bar }
        }
        .l11Nav(
            title: pair("活动详情", "Event details"),
            back: { store.pop() },
            trailing: { tools }
        )
    }

    @ViewBuilder
    private var tools: some View {
        if hidesTools == false {
            HStack(spacing: CheinRadius.xs) {
                L11GlassIcon(systemImage: store.favorite ? "heart.fill" : "heart", label: pair("收藏", "Save")) {
                    store.favorite.toggle()
                    store.toast(pair("已收藏活动", "Event saved"))
                }
                L11GlassIcon(systemImage: "ellipsis", label: pair("更多", "More")) {
                    store.dialog = .more
                    store.pulse(.light)
                }
            }
        }
    }

    private var loaded: some View {
        VStack(alignment: .leading, spacing: 0) {
            hero
            if state == "cancelled" { cancelled }
            facts
            about
            host
            roster
            templates
            tickets
            reviews
            if store.ownerForm { ownerForm }
        }
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            CheinColor.surface
            LinearGradient(colors: [Color.clear, CheinColor.ground], startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L11Badge(text: badgeText, tone: badgeTone)
                Text(activity.name.text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(activity.date.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(CheinSpace.side)
        }
        .frame(height: CheinSpace.rowHeight * 3)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    private var badgeText: String {
        switch state {
        case "joined": pair("已报名", "Signed up")
        case "ended": pair("已结束", "Event ended")
        case "cancelled": pair("已取消", "Event canceled")
        case "sold-out": pair("已满员", "Full")
        default: activity.status.text(lang)
        }
    }

    private var badgeTone: Color {
        switch state {
        case "joined": CheinColor.accent
        case "ended": CheinColor.textSecondary
        case "cancelled": CheinColor.destructive
        case "sold-out": CheinColor.warning
        default: CheinColor.success
        }
    }

    private var cancelled: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(pair("该活动已被主办方取消", "This event was canceled by the organizer"))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.destructive)
                .fixedSize(horizontal: false, vertical: true)
            Text(pair("原因：场地临时封闭", "Reason: Venue temporarily closed"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(pair("退款进度见对应订单详情", "See the order details for refund progress"))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    private var facts: some View {
        L11Card {
            L11ValueRow(title: pair("分类", "Category"), value: activity.category.text(lang))
            L11ValueRow(title: pair("集合点", "Meeting point"), value: activity.address.text(lang), showsChevron: true) {
                store.dialog = .address(full: true)
                store.pulse(.selection)
            }
            L11ValueRow(title: pair("已报名", "Signed up"), value: pair("\(activity.joined) 人", "\(activity.joined) people")) {
                store.toast(pair("已报名 \(activity.joined) 人", "\(activity.joined) people have signed up"))
            }
            L11ValueRow(title: pair("主题路线", "Theme route"), value: pair("查看路线", "View route"), showsChevron: true) {
                store.go("topic-detail")
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private var about: some View {
        L11Section(title: pair("关于这场活动", "About this event")) {
            Text(activity.about.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var host: some View {
        L11Section(title: activity.shop ? pair("主办方", "Host") : pair("主理人", "Host")) {
            Button {
                store.go(activity.shop ? "merchant-intro" : "friend-profile")
            } label: {
                HStack(spacing: CheinRadius.s) {
                    L11Avatar(name: activity.host.text(lang), index: 0)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        Text(activity.host.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(activity.shop ? pair("商家", "Merchant") : activity.hostRole.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .frame(minHeight: CheinSpace.rowHeight)
            }
            .buttonStyle(.plain)
        }
    }

    private var roster: some View {
        L11Section(title: pair("\(activity.joined) 人已报名", "\(activity.joined) people signed up")) {
            HStack(spacing: CheinRadius.xs) {
                ForEach(Array(L11Fixtures.people.enumerated()), id: \.element.id) { index, person in
                    Button {
                        store.go("friend-profile")
                    } label: {
                        L11Avatar(name: person.name.text(lang), index: index)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(pair("查看\(person.name.text(lang))主页", "View \(person.name.text(lang))"))
                }
                Button {
                    let extra = activity.joined - L11Fixtures.people.count
                    store.toast(pair("还有 \(extra) 位玩家", "Another \(extra) players"))
                } label: {
                    Text("+\(activity.joined - L11Fixtures.people.count)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var templates: some View {
        L11Section(title: pair("关联玩法模板", "Linked game template")) {
            ForEach(activity.templates, id: \.id) { template in
                Button {
                    store.go("template-detail")
                } label: {
                    HStack(spacing: CheinRadius.s) {
                        CheinRadius.continuous(CheinRadius.xs)
                            .fill(CheinColor.secondaryFill)
                            .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            Text(template.name.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(template.meta.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .padding(CheinRadius.s)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var tickets: some View {
        L11Section(title: pair("票种", "Ticket type")) {
            ForEach(activity.tickets, id: \.id) { ticket in
                ticketCard(ticket)
            }
        }
    }

    private func ticketCard(_ ticket: L11Ticket) -> some View {
        let off = ticket.left <= 0 || ticket.passed || state == "sold-out"
        let selected = store.selectedTicket == ticket.id && off == false
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Button {
                store.pickActivityTicket(ticket, lang: lang)
            } label: {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    HStack {
                        Text(ticket.name.text(lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(off ? CheinColor.textTertiary : CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        Text(ticket.priceText(lang: lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(off ? CheinColor.textTertiary : CheinColor.textPrimary)
                            .monospacedDigit()
                    }
                    Text(ticket.meta(forceSoldOut: state == "sold-out", lang: lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .buttonStyle(.plain)
            Button {
                store.openTicket = store.openTicket == ticket.id ? nil : ticket.id
                store.pulse(.selection)
            } label: {
                HStack {
                    Text(store.openTicket == ticket.id ? pair("收起阵容", "Collapse lineup") : pair("查看阵容与截止时间", "View lineup and deadline"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Image(systemName: store.openTicket == ticket.id ? "chevron.up" : "chevron.down")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            if store.openTicket == ticket.id {
                Text(ticket.detail.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(pair("报名截止 \(ticket.deadline.text(lang))", "Sign-up deadline \(ticket.deadline.text(lang))"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                lineup(ticket)
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .overlay {
            CheinRadius.continuous(CheinRadius.card)
                .strokeBorder(selected ? CheinColor.primaryFill : (store.ticketAttention && off == false ? CheinColor.destructive : Color.clear))
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(selected ? .isSelected : .isButton)
    }

    @ViewBuilder
    private func lineup(_ ticket: L11Ticket) -> some View {
        let names = ticket.people.compactMap { index in
            L11Fixtures.people.indices.contains(index) ? L11Fixtures.people[index] : nil
        }
        if names.isEmpty {
            Text(pair("这个票种还没有人报名", "No one has signed up for this ticket type yet"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            HStack(spacing: CheinRadius.s) {
                ForEach(Array(names.enumerated()), id: \.element.id) { offset, person in
                    Button {
                        store.go("friend-profile")
                    } label: {
                        VStack(spacing: CheinRadius.xs) {
                            L11Avatar(name: person.name.text(lang), index: offset)
                            Text(person.name.text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var reviews: some View {
        let comments = store.extraComments + activity.comments
        return L11Section(title: "") {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(activity.rating)
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .monospacedDigit()
                    Text(pair("\(comments.count) 条评价", "\(comments.count) reviews"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                L11Pill(title: pair("写评价", "Write a review"), kind: .secondary, fills: false) {
                    store.reviewRating = 0
                    store.reviewText = ""
                    store.reviewImages = 0
                    store.sheet = .review
                }
            }
            if comments.isEmpty {
                Text(pair("还没有评价", "No reviews yet"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CheinSpace.side)
            } else {
                ForEach(comments, id: \.id) { comment in
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        HStack {
                            Text(comment.name.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                            Spacer()
                            Text(comment.time.text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        HStack(spacing: CheinRadius.xs) {
                            ForEach(0..<comment.rating, id: \.self) { _ in
                                Image(systemName: "star.fill")
                                    .font(.chein(.caption))
                                    .foregroundStyle(CheinColor.warning)
                            }
                        }
                        Text(comment.text.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
            }
        }
    }

    private var ownerForm: some View {
        L11Section(title: pair("取消活动", "Cancel event")) {
            Text(pair("未核销报名全额退款并下架，不可撤销", "Unredeemed sign-ups will be fully refunded and taken down. This can't be undone"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            TextField(pair("填写取消原因（会展示给已报名用户）", "Enter cancellation reason (shown to registered users)"), text: Binding(get: { store.cancelReason }, set: { store.cancelReason = $0 }), axis: .vertical)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(nil)
                .frame(minHeight: CheinSpace.fieldHeight)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            L11Pill(
                title: pair("确认取消并退款", "Confirm cancellation and refund"),
                kind: .destructive,
                dimmed: store.cancelReason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                haptic: .warning
            ) {
                store.submitOwnerCancel(lang: lang)
            }
            Button {
                store.ownerForm = false
            } label: {
                Text(pair("关闭", "Close"))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var bar: some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            L11Pill(title: pair("分享", "Share"), systemImage: "square.and.arrow.up", kind: .secondary, fills: false) {
                store.openShare()
            }
            mainAction
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .padding(.bottom, CheinSpace.side)
        .background(.ultraThinMaterial)
    }

    @ViewBuilder
    private var mainAction: some View {
        switch state {
        case "cancelled":
            CheinButton(pair("活动已取消", "Event canceled"), enabled: false, disabledReason: pair("主办方已取消本场，已报名的人会自动全额退款", "The host cancelled this session. Everyone signed up gets a full refund automatically.")) {}
        case "owner":
            L11Pill(title: pair("取消活动并退款", "Cancel event and refund"), kind: .destructive, haptic: .warning) {
                store.ownerForm = true
            }
        case "joined":
            L11Pill(title: pair("查看报名", "View sign-up")) { store.go("ticket-detail") }
        case "ended":
            L11Pill(title: pair("查看足迹", "View footprints")) { store.go("participation-detail") }
        case "sold-out":
            CheinButton(
                pair("暂无可报名票种", "No ticket types open for sign-up"),
                enabled: false,
                disabledReason: pair("暂无可报名票种，点票种可加入候补", "No ticket types open for sign-up. Tap a ticket type to join the waitlist")
            ) {}
        default:
            L11Pill(
                title: pair("立即报名", "Sign up now"),
                dimmed: store.selectedTicket.isEmpty
            ) {
                store.openCheckoutFromActivity(lang: lang)
            }
        }
    }

    private func pair(_ zh: String, _ en: String) -> String {
        L11TextPair.text(lang, zh: zh, en: en)
    }
}

