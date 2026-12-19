import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - official inbox / mine / organizer (`proto/pages/ticketing-a/official-ops.js`)

private func l02ops(_ zh: String, _ en: String, _ lang: CheinLang) -> String {
    CheinCopy(zh: zh, en: en).text(lang)
}

private struct L02OpsAsk: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    let confirm: String
    var cancel: String?
    var danger = false
    let onConfirm: () -> Void
}

private struct L02OpsPage<Content: View>: View {
    let title: String
    let onBack: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                CheinBackButton(action: onBack)
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .padding(.horizontal, CheinSpace.side / 2)
            ScrollView {
                content()
                    .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.settingsGround.ignoresSafeArea())
    }
}

// MARK: inbox

struct L02OfficialInbox: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var ask: L02OpsAsk?

    private struct Invite: Identifiable {
        let id: String
        let title: String
        let city: String
        let role: String
        let status: String
        let scope: String
        let window: String
        let quota: String?
        let summary: String
        let note: String?
        let paused: String?
        let organizer: Bool
        let accepted: Bool
        let canLeave: Bool
    }

    var body: some View {
        if L02Live.data != nil {
            L02OpsPage(title: l02ops("官方活动邀约", "Official event invites", lang), onBack: { session.pop() }) { CheinUnavailable() }
        } else {
            sample
        }
    }

    private var sample: some View {
        L02OpsPage(title: l02ops("官方活动邀约", "Official event invites", lang), onBack: { session.pop() }) {
            content
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
        }
        .overlay {
            if let ask {
                L02ConfirmCard(
                    title: ask.title,
                    message: ask.message,
                    confirm: ask.confirm,
                    cancel: ask.cancel,
                    danger: ask.danger,
                    onConfirm: {
                        let run = ask.onConfirm
                        self.ask = nil
                        run()
                    },
                    onCancel: { self.ask = nil }
                )
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch state {
        case "loading":
            VStack(spacing: CheinRadius.s) {
                L02Skeleton(tall: true)
                L02Skeleton(tall: true)
            }
        case "error":
            L02StateBox(
                title: l02ops("邀约加载失败", "Couldn't load invites", lang),
                detail: l02ops("网络异常，请重试", "Network error. Please try again", lang),
                symbol: "exclamationmark.triangle",
                action: { session.replaceState("normal") },
                actionTitle: l02ops("重试", "Retry", lang)
            )
        case "empty":
            L02StateBox(
                title: l02ops("暂无待处理的活动职责", "No event duties waiting on you", lang),
                symbol: "tray"
            )
        case "signed-out":
            L02StateBox(
                title: l02ops("登录后查看", "Log in to view", lang),
                detail: l02ops("登录后查看官方活动邀约", "Log in to view official event invites", lang),
                symbol: "person",
                action: { session.open("login") },
                actionTitle: l02ops("登录", "Sign in", lang)
            )
        default:
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                if state == "refreshing" {
                    L02Banner(text: l02ops("正在同步最新邀约…", "Syncing the latest invites…", lang))
                }
                if state == "action-error" {
                    L02Banner(text: l02ops("这次操作没有完成", "This action didn't finish", lang), actionTitle: l02ops("重试", "Retry", lang)) {
                        session.replaceState("normal")
                    }
                    Text(l02ops("网络异常，请重试", "Network error. Please try again", lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                if state == "submitting" {
                    Text(l02ops("正在提交，请稍候", "Submitting, please wait", lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                ForEach(cards) { card in
                    inviteCard(card)
                }
            }
        }
    }

    private var cards: [Invite] {
        let all = invites
        if state == "submitting" || state == "action-error" { return Array(all.prefix(1)) }
        return all
    }

    private var invites: [Invite] {
        [
            Invite(
                id: "p1",
                title: l02ops("外滩夜行档案", "Bund Night Walk archive", lang),
                city: l02ops("上海", "Shanghai", lang),
                role: l02ops("协办方", "Co-host", lang),
                status: l02ops("待你确认", "Waiting for you", lang),
                scope: l02ops("本场整体职责", "Duties for the whole event", lang),
                window: "12月1日 09:00 — 12月31日 22:00",
                quota: "2",
                summary: "沿外滩负责夜间接待与集合点签到",
                note: nil,
                paused: nil,
                organizer: false,
                accepted: false,
                canLeave: true
            ),
            Invite(
                id: "p2",
                title: l02ops("苏州河胶片计划", "Suzhou Creek Film Project", lang),
                city: l02ops("全国", "Nationwide", lang),
                role: l02ops("商家履约", "Merchant fulfillment", lang),
                status: l02ops("已接受", "Accepted", lang),
                scope: l02ops("指定节点职责", "Duties for selected nodes", lang),
                window: l02ops("未限定服务时段", "No set service hours", lang),
                quota: nil,
                summary: "在指定节点提供到店履约",
                note: nil,
                paused: "本场活动已暂停，恢复前以主办通知为准",
                organizer: false,
                accepted: true,
                canLeave: true
            ),
            Invite(
                id: "p3",
                title: l02ops("城市相机 · 秋日限定", "City Camera · Autumn limited", lang),
                city: l02ops("上海", "Shanghai", lang),
                role: l02ops("主办方", "Host", lang),
                status: l02ops("履约中", "Fulfilling", lang),
                scope: l02ops("本场整体职责", "Duties for the whole event", lang),
                window: "10月1日 10:00 — 11月15日 18:00",
                quota: nil,
                summary: "",
                note: l02ops("要换主办，先邀请对方接受，再由你转交", "To change the host, invite them to accept, then hand it over", lang),
                paused: nil,
                organizer: true,
                accepted: true,
                canLeave: false
            )
        ]
    }

    private func inviteCard(_ card: Invite) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Text(card.title).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            Text("\(card.city) · \(card.role) · \(card.status)")
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
            Text(roleNote(card))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
            Text(card.scope).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
            Text(card.window).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            if let quota = card.quota {
                Text("承接名额 \(quota)").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
            if !card.summary.isEmpty {
                Text(card.summary).font(.chein(.subhead)).foregroundStyle(CheinColor.textPrimary)
            }
            if let paused = card.paused {
                Text(paused).font(.chein(.footnote)).foregroundStyle(CheinColor.warning)
            }
            if let note = card.note {
                Text(note).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
            if card.canLeave || !card.accepted {
                HStack(spacing: CheinRadius.s) {
                    if !card.accepted {
                        CheinButton(l02ops("拒绝", "Decline", lang), kind: .secondary, enabled: state != "submitting") {
                            present(decline: true, card: card)
                        }
                        CheinButton(l02ops("接受职责", "Accept duties", lang), enabled: state != "submitting") {
                            present(decline: false, card: card)
                        }
                    } else if card.canLeave {
                        CheinButton(l02ops("退出本场职责", "Leave these duties", lang), kind: .secondary, enabled: state != "submitting") {
                            present(decline: true, card: card)
                        }
                    }
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func roleNote(_ card: Invite) -> String {
        if card.organizer {
            return l02ops("对整场活动负责，发布、暂停和恢复由主办操作。", "You are responsible for the whole event. The host publishes, pauses, and resumes.", lang)
        }
        if card.role == l02ops("商家履约", "Merchant fulfillment", lang) {
            return l02ops("以商家身份在指定范围和时段内提供履约服务。", "As a merchant, you fulfill the service in the given scope and time.", lang)
        }
        return l02ops("与主办方共同承办本场活动，按下方职责范围履约。", "You co-host this event and fulfill the duties listed below.", lang)
    }

    private func present(decline: Bool, card: Invite) {
        if card.organizer && decline && card.accepted {
            session.say(CheinCopy(zh: "主办需先完成转交才能退出", en: "The host must hand off before leaving"), lang)
            return
        }
        let title: String
        let message: String
        let confirm: String
        let danger: Bool
        if card.organizer && !decline {
            title = l02ops("接受主办邀约", "Accept the host invite", lang)
            message = l02ops("接受后会成为本场唯一主办，或成为已接受的候任主办等待受控转交。", "After you accept, you become the only host, or the accepted host-in-waiting until a controlled handoff.", lang)
            confirm = l02ops("确认接受", "Confirm accept", lang)
            danger = false
        } else if card.organizer && decline {
            title = l02ops("拒绝本场邀约", "Decline this invite", lang)
            message = l02ops("拒绝会保留在活动审计中。", "A decline stays in the event audit.", lang)
            confirm = l02ops("确认", "Confirm", lang)
            danger = true
        } else if !decline {
            title = l02ops("接受本场职责", "Accept these duties", lang)
            message = l02ops("接受后会计入活动履约覆盖。", "Accepting counts toward event fulfillment coverage.", lang)
            confirm = l02ops("确认接受", "Confirm accept", lang)
            danger = false
        } else {
            title = card.accepted
                ? l02ops("退出本场职责", "Leave these duties", lang)
                : l02ops("拒绝本场邀约", "Decline this invite", lang)
            message = l02ops("该决定会留在活动审计中，并重新计算履约缺口。", "This decision stays in the event audit, and the fulfillment gap is recalculated.", lang)
            confirm = l02ops("确认", "Confirm", lang)
            danger = true
        }
        ask = L02OpsAsk(title: title, message: message, confirm: confirm, cancel: l02ops("取消", "Cancel", lang), danger: danger) {
            session.replaceState("normal")
            session.say(CheinCopy(zh: decline ? "已更新" : "已接受", en: decline ? "Updated" : "Accepted"), lang)
        }
    }
}

// MARK: mine

struct L02OfficialMine: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var ask: L02OpsAsk?
    @State private var reading = false
    @State private var statsOn = false

    var body: some View {
        if L02Live.data != nil {
            L02OpsPage(title: l02ops("我发布的", "Mine", lang), onBack: { session.pop() }) { CheinUnavailable() }
        } else {
            sample
        }
    }

    private var sample: some View {
        L02OpsPage(title: l02ops("我发布的", "Mine", lang), onBack: { session.pop() }) {
            content
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
        }
        .onAppear { statsOn = state == "stats" }
        .onChange(of: state) { _, next in statsOn = next == "stats" }
        .overlay {
            if let ask {
                L02ConfirmCard(
                    title: ask.title,
                    message: ask.message,
                    confirm: ask.confirm,
                    cancel: ask.cancel,
                    danger: ask.danger,
                    onConfirm: {
                        let run = ask.onConfirm
                        self.ask = nil
                        run()
                    },
                    onCancel: { self.ask = nil }
                )
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch state {
        case "loading":
            VStack(spacing: CheinRadius.s) { L02Skeleton(tall: true); L02Skeleton() }
        case "no-permission":
            L02StateBox(
                title: l02ops("没有官方发布权限", "No permission to publish official events", lang),
                symbol: "lock.fill",
                action: { session.pop() },
                actionTitle: l02ops("返回", "Back", lang)
            )
        case "error":
            L02StateBox(
                title: l02ops("发布记录加载失败", "Couldn't load publish history", lang),
                detail: l02ops("网络异常，请重试", "Network error. Please try again", lang),
                symbol: "exclamationmark.triangle",
                action: { session.replaceState("normal") },
                actionTitle: l02ops("重试", "Retry", lang)
            )
        case "empty":
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                section(l02ops("我发起的活动", "Events I started", lang), count: 0)
                L02StateBox(title: l02ops("还没发过活动", "No events published yet", lang), symbol: "calendar")
                section(l02ops("我发的通知", "Notices I sent", lang), count: 0)
                L02StateBox(title: l02ops("还没发过通知", "No notices sent yet", lang), symbol: "bell")
            }
        default:
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if state == "refreshing" {
                    L02Banner(text: l02ops("正在更新发布记录…", "Updating publish history…", lang))
                }
                section(l02ops("我发起的活动", "Events I started", lang), count: 2)
                eventRow(
                    title: l02ops("外滩夜行档案", "Bund Night Walk archive", lang),
                    meta: l02ops("上海 · 城市探索 · 报名中", "Shanghai · City exploration · Open for sign-ups", lang) + " · v2",
                    console: true
                )
                eventRow(
                    title: l02ops("苏州河胶片计划", "Suzhou Creek Film Project", lang),
                    meta: l02ops("全国 · 草稿", "Nationwide · Drafts", lang),
                    console: false
                )
                section(l02ops("我发的通知", "Notices I sent", lang), count: 2)
                castRow(
                    title: l02ops("夜行集合提醒", "Night-walk meetup reminder", lang),
                    meta: l02ops("立即发送 · 发给 已报名玩家 · 上海 · 已发送", "Send now · Send to Signed-up players · Shanghai · Sent", lang),
                    reach: statsOn
                        ? l02ops("站内触达 128 人 · 点击 40 人", "Reached 128 people in-app · 40 taps", lang)
                        : l02ops("站内已入库 128 · 订阅渠道受理 40 · 明确拒绝 3 · 未提交 12 · 可恢复 6 · 结果不明 1 · 历史待核 0 · 频控未发 2；不代表已读", "Stored in-app 128 · channel accepted 40 · rejected 3 · not submitted 12 · recoverable 6 · unknown 1 · legacy unchecked 0 · rate-limited 2; not the same as read", lang),
                    recover: true
                )
                castRow(
                    title: l02ops("胶片计划开场", "Film-plan opening", lang),
                    meta: l02ops("定时发送 · 发给 关注用户 · 上海 · 待发送", "Scheduled send · Send to Followers · Shanghai · Waiting to send", lang),
                    reach: l02ops("站内触达 0 人", "Reached 0 people in-app", lang),
                    recover: false
                )
            }
        }
    }

    private func section(_ title: String, count: Int) -> some View {
        Text("\(title) · \(count)")
            .font(.chein(.subhead, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
    }

    private func eventRow(title: String, meta: String, console: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Button {
                session.open("official-detail", item: "oe1")
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    Text(meta).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            if console {
                Button(l02ops("主办控制台 · 发布 / 暂停 / 恢复", "Host console · publish / pause / resume", lang)) {
                    session.open("official-organizer")
                }
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func castRow(title: String, meta: String, reach: String, recover: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Button {
                reading = true
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 400_000_000)
                    reading = false
                    statsOn = true
                    session.replaceState("stats")
                }
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    Text(meta).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                    if reading && recover {
                        Text(l02ops("正在读取复盘…", "Reading the recap…", lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    Text(reach).font(.chein(.footnote)).foregroundStyle(CheinColor.textPrimary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            if recover {
                CheinButton(l02ops("安全恢复原投递", "Safely restore the original delivery", lang), kind: .secondary) {
                    ask = L02OpsAsk(
                        title: l02ops("安全恢复原投递", "Safely restore the original delivery", lang),
                        message: l02ops("只会按原收件人恢复，结果不明或历史待核的不会重发。", "Restores only the original recipients. Unknown or legacy-unchecked sends are not resent.", lang),
                        confirm: l02ops("确定", "OK", lang),
                        cancel: l02ops("取消", "Cancel", lang)
                    ) {
                        session.replaceState("stats")
                        statsOn = true
                    }
                }
                if state == "recover-error" {
                    Text(l02ops("这次恢复没有完成", "This restore didn't finish", lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.destructive)
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}

// MARK: organizer

struct L02OfficialOrganizer: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var ask: L02OpsAsk?
    @State private var privacy = false
    @State private var picks: [Int?] = [nil, nil, nil, nil]
    @State private var notes = ["", "", "", ""]
    @State private var resumeNote = ""

    private var shell: Bool {
        ["loading", "missing", "denied", "error", "account"].contains(state)
    }

    var body: some View {
        if L02Live.data != nil {
            L02OpsPage(title: l02ops("主办控制台", "Host console", lang), onBack: { session.pop() }) { CheinUnavailable() }
        } else {
            sample
        }
    }

    private var sample: some View {
        L02OpsPage(title: l02ops("主办控制台", "Host console", lang), onBack: { session.pop() }) {
            Group {
                if shell { shellBody } else { console }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
        }
        .sheet(isPresented: $privacy) { privacySheet }
        .overlay {
            if let ask {
                L02ConfirmCard(
                    title: ask.title,
                    message: ask.message,
                    confirm: ask.confirm,
                    cancel: ask.cancel,
                    danger: ask.danger,
                    onConfirm: {
                        let run = ask.onConfirm
                        self.ask = nil
                        run()
                    },
                    onCancel: { self.ask = nil }
                )
            }
        }
    }

    @ViewBuilder
    private var shellBody: some View {
        switch state {
        case "loading":
            L02StateBox(title: l02ops("正在确认主办身份", "Checking that you are the host", lang), symbol: "clock")
        case "missing":
            L02StateBox(
                title: l02ops("链接已失效", "Link has expired", lang),
                symbol: "link",
                action: { session.pop() },
                actionTitle: l02ops("返回", "Back", lang)
            )
        case "denied":
            L02StateBox(
                title: l02ops("只有本场主办方可以使用控制台", "Only this event's host can use the console", lang),
                detail: l02ops("当前身份不能管理这场活动", "This account cannot manage this event", lang),
                symbol: "lock.fill",
                action: { session.pop() },
                actionTitle: l02ops("返回", "Back", lang)
            )
        case "account":
            L02StateBox(
                title: l02ops("控制台加载失败", "Couldn't load the console", lang),
                detail: l02ops("账号状态已变化，请重新加载", "The account status changed. Load again.", lang),
                symbol: "exclamationmark.triangle",
                action: { session.replaceState("ready") },
                actionTitle: l02ops("重试", "Retry", lang)
            )
        default:
            L02StateBox(
                title: l02ops("控制台加载失败", "Couldn't load the console", lang),
                detail: l02ops("网络异常，请重试", "Network error. Please try again", lang),
                symbol: "exclamationmark.triangle",
                action: { session.replaceState("ready") },
                actionTitle: l02ops("重试", "Retry", lang)
            )
        }
    }

    private var lifecycle: String {
        if state == "paused" { return l02ops("已暂停", "Event paused", lang) }
        if state == "success" { return l02ops("已排期", "Scheduled", lang) }
        return l02ops("草稿", "Drafts", lang)
    }

    private var console: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(l02ops("外滩夜行档案", "Bund Night Walk archive", lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text("Lifecycle: \(lifecycle)")
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                Text(state == "paused" ? l02ops("已暂停", "Event paused", lang) : l02ops("正常运行", "Running", lang))
                    .font(.chein(.caption, weight: .semibold))
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.vertical, 4)
                    .background(CheinColor.secondaryFill, in: Capsule())
                if state == "paused" {
                    Text(l02ops("暂停原因：天气或安全原因", "Pause reason: weather or safety", lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))

            if state == "success" {
                L02Banner(text: l02ops("活动已发布", "Event published", lang))
                Text(l02ops("已按平台最新记录刷新。", "Refreshed from the latest platform record.", lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            if state == "recovery" { recoveryCard }
            if state == "form-error" {
                L02Banner(text: l02ops("还不能提交", "Can't submit yet", lang))
                Text(l02ops("暂停的原因、影响范围、替代方案和通知策略都要选一项或写几句", "Choose or write a pause reason, who is affected, an alternative, and a notice plan", lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.destructive)
            }
            publishBlock
            if state == "paused" || state == "success" {
                Text(l02ops("活动已发布，只有草稿需要发布", "The event is published. Only a draft needs publishing.", lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            if state == "paused" { resumeForm } else { pauseForm }
            attend
        }
    }

    private var publishBlock: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(checkCopy)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
            if state == "blocked" {
                L02Banner(text: l02ops("缺少任务", "Missing tasks", lang))
            }
            CheinButton(
                l02ops("发布活动", "Publish event", lang),
                enabled: canPublish,
                disabledReason: l02ops("发布活动", "Publish event", lang)
            ) { publishTapped() }
        }
    }

    private var canPublish: Bool {
        state != "blocked" && state != "paused" && state != "success" && state != "submitting" && state != "unknown"
    }

    private var checkCopy: String {
        switch state {
        case "blocked":
            return l02ops("发布检查未通过，需先处理：", "Publish check failed. Handle this first:", lang)
        case "unknown":
            return l02ops("发布检查结果没读到，下拉刷新后再试。", "The publish check result didn't load. Pull to refresh and try again.", lang) + " " + l02ops("活动状态没读到，刷新后再操作", "The event status didn't load. Refresh before acting.", lang)
        case "paused", "success":
            return l02ops("活动已发布，只有草稿需要发布", "The event is published. Only a draft needs publishing.", lang)
        default:
            return l02ops("通过发布检查后对报名可见。", "Visible for sign-up after the publish check passes.", lang) + " " + l02ops("发布检查已通过。", "Publish check passed.", lang)
        }
    }

    private func publishTapped() {
        if state == "blocked" {
            session.say(CheinCopy(zh: "发布检查未通过，先处理阻塞项", en: "Publish check failed. Handle the blockers first."), lang)
            return
        }
        if state == "unknown" {
            session.say(CheinCopy(zh: "发布检查没读到，请先刷新", en: "The publish check didn't load. Refresh first."), lang)
            return
        }
        ask = L02OpsAsk(
            title: l02ops("发布「外滩夜行档案」？", "Publish “Bund Night Walk Archive”?", lang),
            message: l02ops(
                "通过发布检查后对报名可见，按设定的报名与开始时间自动推进。任务、绑定点位与履约需求一并生效。排期后活动详情对玩家可见；之后需要停下只能用暂停。此操作不可撤销，发布后无法退回草稿。",
                "Once the publish check passes, it is open for sign-up and moves on the times you set. Tasks, linked places, and fulfillment needs all take effect. After scheduling, players can see the event. Stopping it later requires a pause. This cannot be undone, and a published event cannot return to draft.",
                lang
            ),
            confirm: l02ops("发布活动", "Publish event", lang),
            cancel: l02ops("取消", "Cancel", lang),
            danger: true
        ) {
            session.replaceState("success")
            session.say(CheinCopy(zh: "活动已发布", en: "Event published"), lang)
        }
    }

    private var pauseGroups: [(String, [String])] {
        [
            (l02ops("暂停原因", "Pause reason", lang), [
                l02ops("天气或安全原因", "Weather or safety", lang),
                l02ops("场地或合作商家临时不可用", "Venue or partner merchant temporarily unavailable", lang),
                l02ops("活动内容或任务需要修正", "Event content or tasks need a fix", lang)
            ]),
            (l02ops("影响范围", "Who is affected", lang), [
                l02ops("全部已报名玩家", "Everyone already signed up", lang),
                l02ops("部分节点或任务", "Some nodes or tasks", lang),
                l02ops("尚未报名的玩家", "Players who have not signed up", lang)
            ]),
            (l02ops("替代方案", "Alternative", lang), [
                l02ops("恢复后按原计划继续", "Continue the original plan after resume", lang),
                l02ops("改期，时间另行通知", "Reschedule; time to be announced", lang),
                l02ops("暂无替代方案，恢复前不开放", "No alternative; closed until resume", lang)
            ]),
            (l02ops("通知策略", "Notice plan", lang), [
                l02ops("站内通知全部已报名玩家", "Notify everyone signed up, in the app", lang),
                l02ops("主办方另行发布公告", "The host will post a separate notice", lang),
                l02ops("影响较小，暂不单独通知", "Small impact; no separate notice for now", lang)
            ])
        ]
    }

    private var pauseForm: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            ForEach(pauseGroups.indices, id: \.self) { index in
                let group = pauseGroups[index]
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(group.0).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    ForEach(group.1.indices, id: \.self) { option in
                        Button(group.1[option]) { picks[index] = option }
                            .font(.chein(.footnote, weight: picks[index] == option ? .bold : .regular))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, CheinRadius.s)
                            .frame(minHeight: 36)
                            .background(picks[index] == option ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                            .foregroundStyle(picks[index] == option ? CheinColor.primaryText : CheinColor.textPrimary)
                    }
                    TextField(l02ops("补充说明（没有合适选项时必填）", "Extra note (required if none of the options fit)", lang), text: $notes[index], axis: .vertical)
                        .font(.chein(.footnote))
                        .padding(CheinRadius.s)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                }
            }
            CheinButton(l02ops("暂停活动", "Pause event", lang)) { pauseTapped() }
        }
    }

    private func pauseTapped() {
        let missing = pauseGroups.indices.contains { index in
            picks[index] == nil && notes[index].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        if missing || state == "form-error" {
            session.say(CheinCopy(
                zh: "暂停的原因、影响范围、替代方案和通知策略都要选一项或写几句",
                en: "Choose or write a pause reason, who is affected, an alternative, and a notice plan"
            ), lang)
            return
        }
        ask = L02OpsAsk(
            title: l02ops("暂停「外滩夜行档案」？", "Pause “Bund Night Walk Archive”?", lang),
            message: l02ops(
                "暂停后玩家侧显示活动已暂停，通知策略记为待执行。暂停期间不能报名、到达证据不计入、承接方不能变更履约；原定结束时间不变。填写的通知策略不会自动群发，状态记为「待执行」，需要按策略另行通知。",
                "Players will see the event as paused, and the notice plan is marked pending. While paused, sign-up is closed, arrival evidence does not count, and fulfillment partners cannot change their duties. The original end time stays. The notice plan is not sent automatically; it is marked pending and you notify people separately.",
                lang
            ),
            confirm: l02ops("暂停活动", "Pause event", lang),
            cancel: l02ops("取消", "Cancel", lang),
            danger: true
        ) {
            session.replaceState("paused")
            session.say(CheinCopy(zh: "活动已暂停", en: "Event paused"), lang)
        }
    }

    private var resumeForm: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Text(l02ops("风险处理说明", "Risk handling note", lang) + " *")
                .font(.chein(.subhead, weight: .semibold))
            TextField(l02ops("说明暂停原因已如何处理", "Explain how the pause reason was handled", lang), text: $resumeNote, axis: .vertical)
                .font(.chein(.footnote))
                .padding(CheinRadius.s)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
            CheinButton(l02ops("恢复活动", "Resume event", lang)) {
                if resumeNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    session.say(CheinCopy(zh: "恢复必须填写风险处理说明", en: "A resume must include a risk handling note"), lang)
                    return
                }
                ask = L02OpsAsk(
                    title: l02ops("恢复「外滩夜行档案」？", "Resume “Bund Night Walk Archive”?", lang),
                    message: l02ops(
                        "平台会先重新做发布检查，不通过会拒绝恢复并给出原因。恢复后活动按当前时间回到对应阶段。如果活动已过结束时间，会转入待结算而不是恢复运行。",
                        "The platform runs the publish check again and refuses the resume, with a reason, if it fails. After resume, the event returns to the stage that matches the current time. If the end time has passed, it moves to settlement instead of running again.",
                        lang
                    ),
                    confirm: l02ops("恢复活动", "Resume event", lang),
                    cancel: l02ops("取消", "Cancel", lang)
                ) {
                    session.replaceState("ready")
                    session.say(CheinCopy(zh: "活动已恢复", en: "Event resumed"), lang)
                }
            }
        }
    }

    private var recoveryCard: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Text(l02ops("发布活动", "Publish event", lang)).font(.chein(.subhead, weight: .bold))
            Text(l02ops("原请求结果待确认；输入已保留，请查询或按原请求重试", "The original request result is unconfirmed. Your input is kept. Look it up or retry the original request.", lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
            CheinButton(l02ops("复制请求号", "Copy request number", lang), kind: .secondary) {
                session.say(CheinCopy(zh: "请求号已复制", en: "Request number copied"), lang)
            }
            CheinButton(l02ops("查询原请求", "Look up the original request", lang), kind: .secondary) {
                session.say(CheinCopy(zh: "已查询原请求", en: "Looked up the original request"), lang)
            }
            CheinButton(l02ops("按原输入重试", "Retry with the original input", lang), kind: .secondary) {
                session.say(CheinCopy(zh: "已按原输入重试", en: "Retried with the original input"), lang)
            }
            CheinButton(l02ops("终止尚未执行的请求", "Stop the request that has not run", lang), kind: .secondary) {
                session.say(CheinCopy(zh: "已终止尚未执行的请求", en: "Stopped the request that had not run"), lang)
            }
            Text(l02ops("终止只针对未执行的原请求；已经提交的业务不会撤销。", "Stopping applies only to the original request that has not run. Work already submitted is not undone.", lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private var attend: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Text(l02ops("赛事联络与到场签到", "Event contact and arrival check-in", lang))
                .font(.chein(.subhead, weight: .bold))
            CheinButton(l02ops("扫描候选码", "Scan a candidate code", lang), kind: .secondary) { privacy = true }
            VStack(alignment: .leading, spacing: 4) {
                Text(l02ops("核验到场签到", "Verify arrival check-in", lang)).font(.chein(.body, weight: .semibold))
                Text(l02ops("核验到场签到，不核销任何权益。", "Verifies arrival check-in. It does not redeem any benefit.", lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            CheinButton(l02ops("核验到场签到", "Verify arrival check-in", lang)) {
                session.say(CheinCopy(zh: "请使用完整的本场签到码，不是号码布或核销码", en: "Use this event's full check-in code, not a bib or redeem code"), lang)
            }
        }
    }

    private var privacySheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(l02ops("隐私保护", "Privacy protection", lang)).font(.chein(.title3, weight: .bold))
            Text(l02ops("仅在你使用对应功能时收集必要信息", "Collects only the necessary information when you use the related feature", lang))
            Text(l02ops("可随时在「设置 · 隐私与定位」中撤回授权", "You can withdraw permission anytime in Settings · Privacy & Location", lang))
            Text(l02ops("继续即表示同意《用户服务协议》《隐私保护指引》", "Continuing means you agree to the Terms of Service and the Privacy Guide", lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
            CheinButton(l02ops("同意并继续", "Agree and continue", lang)) {
                privacy = false
                session.say(CheinCopy(zh: "已同意并继续", en: "Agreed and continued"), lang)
            }
            CheinButton(l02ops("暂不同意", "Don't agree yet", lang), kind: .secondary) { privacy = false }
        }
        .padding(CheinSpace.side)
        .presentationDetents([.medium])
    }
}
