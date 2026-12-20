import SwiftUI
import CheinDesign
import CheinAssets

struct ActivityDetailView: View {
    var store: L11Store
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var compactTitle = false
    @State private var reloading = false

    private var pageTitle: String { pair("活动详情", "Event details") }
    private var state: String { store.activityState }
    private var activity: L11Activity { store.activity }
    private var hidesTools: Bool {
        ["loading", "error", "empty", "missing-param", "gate"].contains(state)
    }

    var body: some View {
        L11Scroll(
            scrollTo: store.ownerForm ? "owner-form" : (store.ticketAttention ? "tickets" : nil),
            scrollToken: store.ticketScroll,
            ambient: true
        ) {
            VStack(alignment: .leading, spacing: 0) {
                Text(pageTitle)
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 6)
                    .onGeometryChange(for: Bool.self) {
                        $0.frame(in: .scrollView).maxY < CheinHit.minimum
                    } action: { compactTitle = $0 }
                content.padding(.top, 22)
                if typeSize.isAccessibilitySize && !hidesTools { bar }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                CheinBackButton { store.pop() }
                Spacer(minLength: 0)
                tools
            }
            .overlay {
                if compactTitle && !typeSize.isAccessibilitySize {
                    Text(pageTitle)
                        .font(.chein(.body, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, CheinHit.minimum * 2 + CheinRadius.s)
                        .allowsHitTesting(false)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, -6)
            .background {
                if compactTitle { Rectangle().fill(.ultraThinMaterial).ignoresSafeArea(edges: .top) }
            }
            .animation(reduceMotion ? nil : CheinMotion.glass, value: compactTitle)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !typeSize.isAccessibilitySize && !hidesTools { bar }
        }
    }

    @ViewBuilder
    private var content: some View {
        if state == "loading" {
            L11Skeleton()
        } else if state == "error" {
            L11Status(
                outlined: true,
                systemImage: "exclamationmark.triangle",
                title: pair("活动详情无法打开", "Couldn’t open event details"),
                detail: pair("网络开小差了，请稍后重试", "Connection hiccup. Try again in a moment."),
                actionTitle: pair("重新读取", "Reload"),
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
                outlined: true,
                systemImage: "calendar",
                title: pair("活动不存在", "Event doesn't exist"),
                actionTitle: pair("返回活动列表", "Back to events"),
                action: { store.go(CheinLink.to("activity-list")) }
            )
        } else if state == "missing-param" {
            L11Status(
                outlined: true,
                systemImage: "exclamationmark.triangle",
                title: pair("链接缺少活动信息", "Link is missing event info"),
                detail: pair("这条链接不完整，换个入口再试", "This link is incomplete. Try another entry point"),
                actionTitle: pair("返回", "Back"),
                action: { store.pop() }
            )
        } else if state == "gate" {
            L11Status(
                outlined: true,
                systemImage: "lock",
                title: pair("来自俱乐部的活动，加入后查看", "An event from a club. Join to view"),
                detail: pair("这是外滩夜行俱乐部的成员活动", "This is a Bund Night Walk club member event"),
                actionTitle: pair("去加入俱乐部", "Join a club"),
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
            if state == "review-failed" {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(pair("评价没有发布", "Review was not published")).font(.chein(.subhead, weight: .semibold))
                    Text(pair("网络异常，评分和文案已保留，请重试", "Network error. The score and text are kept. Try again.")).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                    CheinButton(pair("重试", "Retry"), kind: .secondary) { store.sheet = .review }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            if state == "cancel-blocked" {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(pair("取消活动", "Cancel event")).font(.chein(.subhead, weight: .bold))
                    Text(pair("暂不能取消这场活动", "This event can't be cancelled right now")).font(.chein(.footnote))
                    Text(pair("当前不能取消这场活动", "This event can't be cancelled right now")).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                    CheinButton(pair("重新检查", "Recheck"), kind: .secondary) { store.ownerForm = true }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            reviews
            if store.ownerForm {
                ownerForm
                    .id("owner-form")
            }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(badgeText)
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(badgeTone)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(badgeFill, in: Capsule())
            Text(activity.name.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(activity.date.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.86))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: 200, alignment: .bottomLeading)
        .background {
            CheinPicture(activity.img).l11CoverZoom()
            LinearGradient(
                stops: [
                    .init(color: CheinColor.primaryText.opacity(0.05), location: 0.2),
                    .init(color: CheinColor.primaryText.opacity(0.78), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .background(CheinColor.surface)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var badgeText: String {
        switch state {
        case "joined": pair("已报名", "Signed up")
        case "ended": pair("已结束", "Ended")
        case "cancelled": pair("已取消", "Canceled")
        case "sold-out": pair("已满员", "Full")
        default: activity.status.text(lang)
        }
    }

    private var badgeTone: Color {
        switch state {
        case "joined": CheinColor.accent
        case "ended": CheinColor.textPrimary
        case "cancelled": CheinColor.destructive
        case "sold-out": CheinColor.warning
        default: CheinColor.success
        }
    }

    private var badgeFill: Color {
        state == "ended" ? CheinColor.secondaryFill : badgeTone.opacity(0.2)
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
                .foregroundStyle(CheinColor.textPrimary.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.destructive.opacity(0.12), in: CheinRadius.continuous(CheinRadius.m))
        .overlay {
            CheinRadius.continuous(CheinRadius.m)
                .strokeBorder(CheinColor.destructive.opacity(0.6))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    private var facts: some View {
        VStack(spacing: 0) {
            L11ValueRow(title: pair("分类", "Category"), value: activity.category.text(lang))
            factLine
            L11ValueRow(title: pair("集合点", "Meeting point"), value: activity.address.text(lang), underlinesValue: true) {
                store.dialog = .address(full: true)
                store.pulse(.selection)
            }
            .accessibilityLabel(pair("导航到集合点", "Navigate to meeting point"))
            factLine
            L11ValueRow(title: pair("已报名", "Signed up"), value: signedCount) {
                store.toast(signedToast)
            }
            factLine
            L11ValueRow(title: pair("主题路线", "Theme route"), value: pair("查看路线", "View route"), showsChevron: true) {
                store.go(CheinLink.to("topic-detail"), params: ["id": activity.topic])
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 22)
    }

    private var factLine: some View {
        Rectangle()
            .fill(CheinColor.textTertiary.opacity(0.35))
            .frame(height: 0.5)
            .padding(.leading, CheinSpace.side)
    }

    private var about: some View {
        L11Section(title: pair("关于这场活动", "About this event"), eventSpacing: true) {
            // Prototype `.ticketing-a-copy`: 15 pt, line-height 1.6, secondary ink.
            Text(activity.about.text(lang))
                .font(.chein(.subhead))
                .lineSpacing(6)
                .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var host: some View {
        L11Section(title: activity.shop ? pair("主办方", "Host") : pair("主理人", "Host"), eventSpacing: true) {
            Button {
                if activity.shop { store.go(CheinLink.to("merchant-intro")) } else { store.go(CheinLink.to("friend-profile"), params: ["id": "u1"]) }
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
                    Spacer(minLength: CheinRadius.xs)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .frame(minHeight: CheinSpace.rowHeight)
            }
            .buttonStyle(L11PressStyle())
        }
    }

    private var roster: some View {
        let extra = activity.joined - L11Fixtures.people.count
        return L11Section(title: rosterTitle, eventSpacing: true) {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: CheinHit.minimum), spacing: CheinRadius.xs)],
                alignment: .leading,
                spacing: CheinRadius.xs
            ) {
                ForEach(Array(L11Fixtures.people.enumerated()), id: \.element.id) { index, person in
                    Button {
                        store.go(CheinLink.to("friend-profile"), params: ["id": person.id])
                    } label: {
                        L11Avatar(name: person.name.text(lang), index: index)
                    }
                    .buttonStyle(L11PressStyle(scale: 0.92))
                    .l11Stagger(index, step: 0.04, fromX: true)
                    .accessibilityLabel(profileLabel(person))
                }
                if extra > 0 {
                    Button {
                        store.toast(extra == 10 ? pair("还有 10 位玩家", "Another 10 players") : pair("还有 \(extra) 位玩家", extra == 1 ? "Another 1 player" : "Another \(extra) players"))
                    } label: {
                        Text("+\(extra)")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Circle())
                    }
                    .buttonStyle(L11PressStyle(scale: 0.92))
                    .l11Stagger(L11Fixtures.people.count, step: 0.04, fromX: true)
                }
            }
        }
    }

    private var templates: some View {
        L11Section(title: pair("关联玩法模板", "Linked game template"), eventSpacing: true) {
            ForEach(activity.templates, id: \.id) { template in
                Button {
                    store.go(CheinLink.to("template-detail"), params: ["id": template.id])
                } label: {
                    HStack(spacing: CheinRadius.s) {
                        CheinPicture(template.img)
                            .frame(width: 47, height: 47)
                            .clipShape(CheinRadius.continuous(CheinRadius.xs))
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
                        Spacer(minLength: CheinRadius.xs)
                        Image(systemName: "chevron.right")
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .padding(CheinRadius.s)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(L11PressStyle())
                .l11Settle()
            }
        }
    }

    private var tickets: some View {
        L11Section(title: pair("票种", "Ticket type"), eventSpacing: true) {
            if state == "no-tickets" {
                Text(pair("暂无票种", "No ticket types"))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
            } else {
                ForEach(Array(activity.tickets.enumerated()), id: \.element.id) { index, ticket in
                    ticketCard(ticket)
                        .l11Stagger(index, step: 0.06)
                }
            }
        }
        .id("tickets")
    }

    private func ticketCard(_ ticket: L11Ticket) -> some View {
        let off = ticket.left <= 0 || ticket.passed || state == "sold-out"
        let selected = store.selectedTicket == ticket.id && off == false
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Button {
                store.pickActivityTicket(ticket, lang: lang)
            } label: {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(ticket.name.text(lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: CheinRadius.xs)
                        Text(ticket.priceText(lang: lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .monospacedDigit()
                    }
                    Text(ticket.meta(forceSoldOut: state == "sold-out", lang: lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L11PressStyle())
            Button {
                store.openTicket = store.openTicket == ticket.id ? nil : ticket.id
                store.pulse(.selection)
            } label: {
                HStack(alignment: .center, spacing: CheinRadius.xs) {
                    Text(store.openTicket == ticket.id ? pair("收起阵容", "Collapse lineup") : pair("查看阵容与截止时间", "View lineup and deadline"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinRadius.xs)
                    Image(systemName: "chevron.down")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .rotationEffect(.degrees(store.openTicket == ticket.id ? 180 : 0))
                        .animation(CheinMotion.push, value: store.openTicket == ticket.id)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L11PressStyle())
            .accessibilityAddTraits(store.openTicket == ticket.id ? .isSelected : [])
            if store.openTicket == ticket.id {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    Text(ticket.detail.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(ticket.deadlineLine(lang: lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    lineup(ticket)
                }
                .padding(.top, CheinRadius.s)
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(CheinColor.textTertiary.opacity(0.35))
                        .frame(height: 0.5)
                }
                .transition(.opacity.combined(with: .offset(y: 14)))
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .overlay {
            CheinRadius.continuous(CheinRadius.m)
                .strokeBorder(selected ? CheinColor.primaryFill : (store.ticketAttention && off == false ? CheinColor.destructive : Color.clear), lineWidth: selected || store.ticketAttention ? 1.5 : 0)
        }
        .opacity(off ? 0.52 : 1)
        .l11Shake(off ? 0 : store.ticketScroll)
        .animation(CheinMotion.push, value: store.openTicket)
        .animation(CheinMotion.press, value: store.ticketAttention)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func lineup(_ ticket: L11Ticket) -> some View {
        let names = ticket.people.compactMap { index -> (Int, L11Person)? in
            L11Fixtures.people.indices.contains(index) ? (index, L11Fixtures.people[index]) : nil
        }
        if names.isEmpty {
            Text(pair("这个票种还没有人报名", "No one has signed up for this ticket type yet"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.vertical, CheinSpace.side)
                .overlay {
                    CheinRadius.continuous(CheinRadius.s)
                        .strokeBorder(CheinColor.textTertiary.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [CheinRadius.xs / 2, CheinRadius.xs / 2]))
                }
        } else {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                ForEach(names, id: \.1.id) { item in
                    let person = item.1
                    Button {
                        store.go(CheinLink.to("friend-profile"), params: ["id": person.id])
                    } label: {
                        VStack(spacing: CheinRadius.xs) {
                            L11Avatar(name: person.name.text(lang), index: item.0)
                            Text(person.name.text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textSecondary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(minWidth: CheinHit.minimum)
                    }
                    .buttonStyle(L11PressStyle())
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var reviews: some View {
        let comments = store.extraComments + activity.comments
        return L11Section(title: "", eventSpacing: true) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                        Text(activity.rating)
                            .font(.chein(.title1, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .monospacedDigit()
                        Text(reviewCount(comments.count))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: CheinRadius.s)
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
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CheinSpace.side)
                    .overlay {
                        CheinRadius.continuous(CheinRadius.s)
                            .strokeBorder(CheinColor.textTertiary.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [CheinRadius.xs / 2, CheinRadius.xs / 2]))
                    }
            } else {
                ForEach(comments, id: \.id) { comment in
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(comment.name.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: CheinRadius.xs)
                            Text(comment.time.text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        HStack(spacing: CheinRadius.xs) {
                            ForEach(0..<comment.rating, id: \.self) { _ in
                                Image(systemName: "star.fill")
                                    .font(.chein(.caption))
                                    .foregroundStyle(CheinColor.warning)
                            }
                        }
                        .accessibilityLabel(starLabel(comment.rating))
                        Text(comment.text.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .l11Settle()
                }
            }
        }
    }

    private var ownerForm: some View {
        let empty = store.cancelReason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack(alignment: .firstTextBaseline) {
                Text(pair("取消活动", "Cancel event"))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinRadius.s)
                Button {
                    store.ownerForm = false
                    store.pulse(.selection)
                } label: {
                    Text(pair("关闭", "Close"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L11PressStyle())
            }
            Text(pair("未核销报名全额退款并下架，不可撤销", "Unredeemed sign-ups will be fully refunded and taken down. This can't be undone"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            TextField(
                pair("填写取消原因（会展示给已报名用户）", "Enter cancellation reason (shown to registered users)"),
                text: Binding(get: { store.cancelReason }, set: { store.cancelReason = String($0.prefix(100)) }),
                axis: .vertical
            )
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .lineLimit(nil)
            .frame(minHeight: CheinSpace.fieldHeight + CheinSpace.cardGap, alignment: .topLeading)
            .padding(CheinRadius.s)
            .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.s))
            .accessibilityLabel(pair("取消原因", "Cancellation reason"))
            L11Pill(
                title: pair("确认取消并退款", "Confirm cancellation and refund"),
                kind: .destructive,
                dimmed: empty && store.ownerBusy == false,
                busy: store.ownerBusy,
                haptic: .light
            ) {
                guard store.ownerBusy == false else { return }
                store.submitOwnerCancel(lang: lang)
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .overlay {
            CheinRadius.continuous(CheinRadius.m)
                .strokeBorder(CheinColor.destructive.opacity(0.6))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
        .l11Settle()
    }

    private var bar: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(spacing: CheinRadius.s))
        return layout {
            L11Pill(title: pair("分享", "Share"), systemImage: "square.and.arrow.up", kind: .secondary, fills: typeSize.isAccessibilitySize) {
                store.openShare()
            }
            mainAction
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .background(
            LinearGradient(colors: [Color.clear, CheinColor.ground], startPoint: .top, endPoint: .center)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    @ViewBuilder
    private var mainAction: some View {
        switch state {
        case "cancelled":
            disabledAction(
                pair("活动已取消", "Event canceled"),
                reason: pair("主办方已取消本场，已报名的人会自动全额退款", "The host cancelled this session. Everyone signed up gets a full refund automatically.")
            )
        case "owner":
            L11Pill(title: pair("取消活动并退款", "Cancel event and refund"), kind: .destructive, haptic: .light) {
                store.ownerForm = true
                store.pulse(.warning)
            }
        case "joined":
            CheinButton(pair("查看报名", "View sign-up")) {
                store.go(CheinLink.to("ticket-wallet"))
            }
        case "ended":
            CheinButton(pair("查看足迹", "View footprints")) {
                store.go(CheinLink.to("participation-detail"), params: ["id": store.activity.id])
            }
        case "sold-out":
            L11Pill(title: pair("暂无可报名票种", "No ticket types open for sign-up"), dimmed: true) {
                store.toast(pair("暂无可报名票种，点票种可加入候补", "No ticket types open for sign-up. Tap a ticket type to join the waitlist"), haptic: .warning)
            }
        default:
            if store.selectedTicket.isEmpty {
                L11Pill(title: pair("立即报名", "Sign up now"), dimmed: true) {
                    store.openCheckoutFromActivity(lang: lang)
                }
            } else {
                CheinButton(pair("立即报名", "Sign up now")) {
                    store.openCheckoutFromActivity(lang: lang)
                }
            }
        }
    }

    private func disabledAction(_ title: String, reason: String) -> some View {
        VStack(alignment: .center, spacing: CheinRadius.xs) {
            CheinButton(title, enabled: false) {}
                .opacity(0.4)
            Text(reason)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        }
    }

    private var signedCount: String {
        activity.joined == 18 ? pair("18 人", "18 people") : pair("\(activity.joined) 人", "\(activity.joined) people")
    }

    private var signedToast: String {
        activity.joined == 18 ? pair("已报名 18 人", "Signed up 18 people") : pair("已报名 \(activity.joined) 人", "Signed up \(activity.joined) people")
    }

    private var rosterTitle: String {
        activity.joined == 18 ? pair("18 人已报名", "18 signed up") : pair("\(activity.joined) 人已报名", "\(activity.joined) signed up")
    }

    private func reviewCount(_ count: Int) -> String {
        if count == 2 { return pair("2 条评价", "2 reviews") }
        return pair("\(count) 条评价", count == 1 ? "1 review" : "\(count) reviews")
    }

    private func starLabel(_ star: Int) -> String {
        switch star {
        case 1: pair("1 星", "1 star")
        case 2: pair("2 星", "2 stars")
        case 3: pair("3 星", "3 stars")
        case 4: pair("4 星", "4 stars")
        case 5: pair("5 星", "5 stars")
        default: pair("\(star) 星", "\(star) stars")
        }
    }

    private func profileLabel(_ person: L11Person) -> String {
        switch person.id {
        case "u1": pair("查看阿柚主页", "View A-You Profile")
        case "u2": pair("查看林野主页", "View Lin Ye Profile")
        case "u3": pair("查看小满主页", "View Xiao Man Profile")
        case "u4": pair("查看北岛主页", "View Bei Dao Profile")
        case "u5": pair("查看橘子主页", "View Tangerine Profile")
        case "u6": pair("查看木木主页", "View Mu Mu Profile")
        case "u8": pair("查看老周主页", "View Lao Zhou Profile")
        default: pair("查看\(person.name.text(.zh))主页", "View \(person.name.text(.en)) Profile")
        }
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
                HStack(alignment: .center) {
                    Text(t("评价场次", "Rate this session"))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinRadius.s)
                    CheinRoundButton(systemName: "xmark", label: t("关闭", "Close")) { store.sheet = nil }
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
