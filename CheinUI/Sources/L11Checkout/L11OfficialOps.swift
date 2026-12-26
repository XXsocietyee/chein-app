import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(AVFoundation)
import AVFoundation
#endif
#if canImport(UIKit)
import UIKit
#endif
#if canImport(VisionKit) && os(iOS)
import VisionKit
#endif

// MARK: - official-inbox (官方活动邀约) · official-mine (我发布的) · official-organizer (主办控制台)
//
// Prototype: proto/pages/ticketing-a/official-ops.js (copy verbatim from the mini-program pages/activity/official-*).
// References: parity-ref-1220/all/official-{inbox,mine,organizer}.jpg. The app's data layer has no route for official
// duties, broadcasts or the organiser commands yet, so outside the review host these pages show the honest unavailable
// state (`L11OfficialUnavailable`). Every confirm is a system alert (owner: organizer bulk actions are confirmations).

enum L11Official {
    static let ids: Set<String> = ["official-inbox", "official-mine", "official-organizer"]

    static func title(_ id: String) -> CheinCopy {
        switch id {
        case "official-inbox": CheinCopy(zh: "官方活动邀约", en: "Official event invites")
        case "official-mine": CheinCopy(zh: "我发布的", en: "Published by me")
        default: CheinCopy(zh: "主办控制台", en: "Organizer console")
        }
    }
}

/// A system confirmation (title, message, one action), shown with `.alert`.
struct L11Confirm: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let message: CheinCopy
    let action: CheinCopy
    var destructive = false
    let run: () -> Void
}

extension View {
    func l11Confirm(_ item: Binding<L11Confirm?>, lang: CheinLang) -> some View {
        alert(item.wrappedValue?.title.text(lang) ?? "", isPresented: Binding(
            get: { item.wrappedValue != nil },
            set: { if !$0 { item.wrappedValue = nil } }
        ), presenting: item.wrappedValue) { ask in
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
            Button(ask.action.text(lang), role: ask.destructive ? .destructive : nil) { ask.run() }
        } message: { ask in
            Text(ask.message.text(lang))
        }
    }

    /// System large title; the system back on a pushed page, the lane back only on a root that can leave.
    func l11OpsNav(_ title: CheinCopy, lang: CheinLang, isRoot: Bool, back: @escaping () -> Void) -> some View {
        modifier(L11OpsNav(title: title, lang: lang, isRoot: isRoot, back: back))
    }
}

enum L11OpsBack {
    /// QA-416: the lane back only on a root that can leave and that no other lane pushed (`cheinPushedPage`: 我发布的 /
    /// 邀约 pushed from the discover lane already have the system back in the bar).
    static func draws(isRoot: Bool, pushed: Bool, hasExit: Bool) -> Bool { isRoot && !pushed && hasExit }
}

private struct L11OpsNav: ViewModifier {
    let title: CheinCopy
    let lang: CheinLang
    let isRoot: Bool
    let back: () -> Void
    @Environment(\.cheinPushedPage) private var pushed

    func body(content: Content) -> some View {
        content
            .navigationTitle(title.text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.large)
            #endif
            .toolbar {
                if L11OpsBack.draws(isRoot: isRoot, pushed: pushed, hasExit: CheinRoute.hasExit) {
                    ToolbarItem(placement: .topBarLeading) { CheinBackButton(action: back) }
                }
            }
    }
}

/// The app without an official-ops route: never sample duties or broadcasts.
struct L11OfficialUnavailable: View {
    let pageID: String
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinNavigationRoot {
            ScrollView { CheinUnavailable() }
                .background(CheinPaper.ground.ignoresSafeArea())
                .l11OpsNav(L11Official.title(pageID), lang: lang, isRoot: true) { CheinRoute.exitRoute() }
        }
    }
}

// MARK: - Shared pieces

private struct L11OpsCard<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }
}

private struct L11OpsHeader: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var trailing: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CheinSpace.side)
            if let trailing {
                Text(verbatim: trailing).font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.titleToContent)
        .padding(.bottom, CheinRadius.s)
    }
}

/// A full-width text action at the bottom of a card (`退出本场职责`, `安全恢复原投递`, `发布活动`): hairline above.
/// Ink by default; only an action that gives something up (退出本场职责) passes `CheinPaper.danger`.
private struct L11OpsCardAction: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var symbol: String?
    var tint: Color = CheinPaper.ink
    var enabled = true
    var busy = false
    let run: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            CheinPaperHairline(inset: 0)
            Button(action: run) {
                HStack(spacing: 10) {
                    if busy {
                        ProgressView().tint(tint)
                    } else if let symbol {
                        Image(systemName: symbol).font(.chein(.body, weight: .semibold)).accessibilityHidden(true)
                    }
                    Text(title.text(lang)).font(.chein(.body, weight: .semibold))
                }
                .foregroundStyle(enabled ? tint : CheinPaper.ink3)
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .contentShape(Rectangle())
            }
            .buttonStyle(CheinPaperRowPress())
            .disabled(!enabled || busy)
        }
    }
}

private struct L11OpsBanner: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var detail: CheinCopy?
    var retry: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.danger)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title.text(lang)).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinPaper.ink)
                if let detail {
                    Text(detail.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinPaper.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let retry {
                Button(CheinCopy(zh: "重试", en: "Retry").text(lang), action: retry)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(minHeight: CheinHit.minimum)
            }
        }
        .padding(CheinRadius.s)
        .background(CheinPaper.danger.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .combine)
    }
}

private struct L11OpsSync: View {
    @Environment(\.cheinLang) private var lang
    let copy: CheinCopy
    var body: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small).tint(CheinPaper.ink2)
            Text(copy.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinPaper.ink2)
        }
        .frame(minHeight: CheinHit.minimum)
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// `R2.error`: wifi.slash, 检查网络后重试, one 重试 pill.
private struct L11OpsError: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    /// The live page's line (the server's short Chinese sentence or our own); the pictures keep 检查网络后重试.
    var detail: CheinCopy? = nil
    let retry: () -> Void

    var body: some View {
        L11Status(
            systemImage: "wifi.slash",
            title: title.text(lang),
            detail: (detail ?? CheinCopy(zh: "检查网络后重试", en: "Check your connection and try again")).text(lang),
            actionTitle: CheinCopy(zh: "重试", en: "Try again").text(lang),
            action: retry
        )
    }
}

/// `R2.noPerm(t)`: lock, the page's title, 请联系管理员开通, no action.
private struct L11OpsNoAccess: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy

    var body: some View {
        L11Status(
            systemImage: "lock.fill",
            title: title.text(lang),
            detail: CheinCopy(zh: "请联系管理员开通", en: "Ask an admin for access").text(lang)
        )
    }
}

// MARK: - official-inbox

struct L11Duty: Identifiable {
    enum Role { case organizer, coOrganizer, fulfillment, club, sponsor, promotion, unknown }
    enum Status { case invited, accepted, active, unknown }

    let id: String
    let title: CheinCopy
    let city: CheinCopy
    let role: Role
    let status: Status
    let scope: CheinCopy
    let window: CheinCopy
    let capacity: String?
    let summary: CheinCopy?
    let paused: Bool
    /// The server row of a live card; nil on the pictures.
    var live: L11OpsInvite? = nil

    var roleLabel: CheinCopy? {
        switch role {
        case .organizer: return CheinCopy(zh: "主办方", en: "Organizer")
        case .coOrganizer: return CheinCopy(zh: "协办方", en: "Co-organizer")
        case .fulfillment: return CheinCopy(zh: "商家履约", en: "Merchant fulfilment")
        case .club: return CheinCopy(zh: "俱乐部履约", en: "Club fulfilment")
        case .sponsor: return CheinCopy(zh: "支持方", en: "Sponsor")
        case .promotion: return CheinCopy(zh: "推广伙伴", en: "Promotion partner")
        case .unknown: return nil
        }
    }

    var glyph: String {
        switch role {
        case .organizer: "主"
        case .coOrganizer: "协"
        case .fulfillment: "商"
        case .club: "俱"
        case .sponsor: "支"
        case .promotion: "推"
        case .unknown: "约"
        }
    }

    var statusLabel: (CheinCopy, Color) {
        switch status {
        case .invited: (CheinCopy(zh: "待你确认", en: "Needs you"), CheinPaper.warn)
        case .accepted: (CheinCopy(zh: "已接受", en: "Accepted"), CheinPaper.jade)
        case .active: (CheinCopy(zh: "履约中", en: "Active"), CheinPaper.roamGreen)
        case .unknown: (CheinCopy(zh: "状态待确认", en: "Status pending"), CheinPaper.ink3)
        }
    }

    /// The replies this card offers: the server's for a live row, the picture rule otherwise.
    func offers(_ action: L11OpsResponse) -> Bool {
        if let live { return live.actions.contains(action) }
        switch action {
        case .accept, .decline: return status == .invited
        case .withdraw: return status != .invited && role != .organizer
        }
    }

    /// 转交主办需先邀请对方接受: the server's accepted organizer, or the organizer of a picture.
    var transferNotice: Bool { live.map(\.transferNotice) ?? (role == .organizer) }

    static let fixtures: [L11Duty] = [
        L11Duty(id: "p1", title: CheinCopy(zh: "外滩夜行档案", en: "Bund Night Files"), city: CheinCopy(zh: "上海", en: "Shanghai"),
                role: .coOrganizer, status: .invited, scope: CheinCopy(zh: "本场整体职责", en: "Whole-event duty"),
                window: CheinCopy(zh: "12月1日 09:00 — 12月31日 22:00", en: "Dec 1 09:00 — Dec 31 22:00"), capacity: "2",
                summary: CheinCopy(zh: "沿外滩负责夜间接待与集合点签到。", en: "Night reception along the Bund and meeting-point check-in."), paused: false),
        L11Duty(id: "p2", title: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), city: CheinCopy(zh: "全国", en: "Nationwide"),
                role: .fulfillment, status: .accepted, scope: CheinCopy(zh: "指定节点职责", en: "Assigned stops"),
                window: CheinCopy(zh: "未限定服务时段", en: "No service window"), capacity: nil,
                summary: CheinCopy(zh: "在指定节点提供到店履约。", en: "In-store fulfilment at assigned stops."), paused: true),
        L11Duty(id: "p3", title: CheinCopy(zh: "城市相机 · 秋日限定", en: "City Camera · Autumn"), city: CheinCopy(zh: "上海", en: "Shanghai"),
                role: .organizer, status: .active, scope: CheinCopy(zh: "本场整体职责", en: "Whole-event duty"),
                window: CheinCopy(zh: "10月1日 10:00 — 11月15日 18:00", en: "Oct 1 10:00 — Nov 15 18:00"), capacity: nil,
                summary: nil, paused: false)
    ]
}

extension L11Duty {
    /// A live card from the server row (mini-program official-inbox `fetch`: 未命名官方活动, 全国, the scope labels).
    init(live row: L11OpsInvite) {
        let role: Role
        switch row.role {
        case .organizer: role = .organizer
        case .coOrganizer: role = .coOrganizer
        case .fulfillmentMerchant: role = .fulfillment
        case .fulfillmentClub: role = .club
        case .sponsor: role = .sponsor
        case .promotion: role = .promotion
        case .unknown: role = .unknown
        }
        let status: Status
        switch row.status {
        case .invited: status = .invited
        case .accepted: status = .accepted
        case .active: status = .active
        case .unknown: status = .unknown
        }
        let scope: CheinCopy
        switch row.scope {
        case .event: scope = CheinCopy(zh: "本场整体职责", en: "Whole-event duty")
        case .node: scope = CheinCopy(zh: "指定节点职责", en: "Assigned stops")
        case .route: scope = CheinCopy(zh: "指定路线职责", en: "Assigned route")
        case .chapter: scope = CheinCopy(zh: "指定章节职责", en: "Assigned chapter")
        case .other: scope = CheinCopy(zh: "指定范围职责", en: "Assigned scope")
        }
        let title = row.eventTitle.map { CheinCopy(zh: $0, en: $0) } ?? CheinCopy(zh: "未命名官方活动", en: "Untitled official event")
        let city = row.city.map { CheinCopy(zh: $0, en: $0) } ?? CheinCopy(zh: "全国", en: "Nationwide")
        self.init(id: String(row.id), title: title, city: city, role: role, status: status, scope: scope,
                  window: CheinCopy(zh: row.window.zh, en: row.window.en), capacity: row.capacity.map { String($0) },
                  summary: row.summary.map { CheinCopy(zh: $0, en: $0) }, paused: row.paused, live: row)
    }
}

struct OfficialInboxView: View {
    let store: L11Store
    let state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.l11OfficialOps) private var live
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var shown = ""
    @State private var confirm: L11Confirm?
    @State private var busy: String?
    // Live page (`L11OfficialOpsData`): the server rows, the page phase and each card's last reply.
    @State private var liveRows: [L11OpsInvite] = []
    @State private var livePhase = "loading"
    @State private var liveError: String?
    @State private var reading = false
    @State private var replies: [Int: L11OpsReplyState] = [:]
    @State private var expected: L11OpsExpected?
    @State private var lastAction: [Int: L11OpsResponse] = [:]

    private var current: String {
        if live != nil { return reading && !liveRows.isEmpty ? "refreshing" : livePhase }
        return shown.isEmpty ? state : shown
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                switch current {
                case "loading":
                    L11Skeleton(kind: .list)
                case "error":
                    L11OpsError(title: CheinCopy(zh: "邀约加载失败", en: "Couldn’t load invites"), detail: errorDetail) { retryLoad() }
                case "empty":
                    L11Status(seal: "约", title: CheinCopy(zh: "暂无待处理的活动职责", en: "No event roles to handle").text(lang))
                case "no-access":
                    L11OpsNoAccess(title: L11Official.title("official-inbox"))
                case "signed-out":
                    L11Status(systemImage: "person.fill", title: CheinCopy(zh: "登录后查看", en: "Sign in to continue").text(lang),
                              actionTitle: CheinCopy(zh: "登录", en: "Sign in").text(lang)) { store.go("login") }
                default:
                    if current == "refreshing" { L11OpsSync(copy: CheinCopy(zh: "正在同步最新邀约…", en: "Syncing the latest invites…")) }
                    ForEach(duties) { duty in card(duty) }
                }
            }
            .padding(.top, 4)
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .refreshable {
            if live != nil { await load() } else { shown = "normal" }
        }
        .task { await load() }
        .onAppear {
            // Back from 登录: the page reads again (mini-program onShow).
            if live != nil, livePhase == "signed-out", live?.isSignedIn == true { Task { await load() } }
        }
        .background(CheinPaper.ground.ignoresSafeArea())
        .l11OpsNav(L11Official.title("official-inbox"), lang: lang, isRoot: store.path.isEmpty) { store.pop() }
        .l11Confirm($confirm, lang: lang)
    }

    private var errorDetail: CheinCopy? {
        guard live != nil else { return nil }
        let line = L11ServerSentence.shown(liveError, lang, zh: "网络异常，请重试", en: "Network error. Please try again")
        return CheinCopy(zh: line, en: line)
    }

    private var duties: [L11Duty] {
        if live != nil { return liveRows.map { L11Duty(live: $0) } }
        return current == "submitting" || current == "action-error" ? Array(L11Duty.fixtures.prefix(1)) : L11Duty.fixtures
    }

    private func retryLoad() {
        if live != nil { Task { await load() } } else { shown = "normal" }
    }

    /// `GET api/official/v2/party-inbox`. A failed read keeps the rows already shown (mini-program `hasSnapshot`).
    @MainActor private func load() async {
        guard let live, !reading else { return }
        guard live.isSignedIn else { livePhase = "signed-out"; return }
        if liveRows.isEmpty { livePhase = "loading" }
        reading = true
        let read = await live.invites()
        reading = false
        switch read {
        case .loaded(let rows):
            liveRows = rows
            livePhase = rows.isEmpty ? "empty" : "normal"
            let ids = Set(rows.map(\.id))
            // A reply that was not confirmed stays on its card until a read shows its effect.
            replies = replies.filter { entry in
                guard ids.contains(entry.key), entry.value == .unconfirmed, let action = lastAction[entry.key] else { return false }
                return !L11OpsReplyRule.settled(rows, id: entry.key, action: action)
            }
            if let wanted = expected {
                expected = nil
                if !L11OpsReplyRule.settled(rows, id: wanted.id, action: wanted.action) {
                    store.toast(CheinCopy(zh: "已提交，稍后下拉刷新查看状态", en: "Sent. Pull to refresh for the latest status").text(lang))
                }
            }
        case .signedOut:
            livePhase = "signed-out"
        case .noAccess:
            livePhase = "no-access"
        case .failed(let sentence):
            if liveRows.isEmpty {
                liveError = sentence
                livePhase = "error"
            } else {
                store.toast(L11ServerSentence.shown(sentence, lang, zh: "邀约加载失败", en: "Couldn’t load invites"), haptic: .warning)
            }
        }
    }

    private func card(_ duty: L11Duty) -> some View {
        let submitting = (current == "submitting" && duty.id == "p1") || busy == duty.id
        let reply = duty.live.flatMap { replies[$0.id] }
        let failed = (current == "action-error" && duty.id == "p1") || reply != nil
        // While a reply runs or the list is read again no other reply starts (mini-program `actionBusyPartyKey || refreshing`).
        let locked = submitting || busy != nil || reading || reply == .unconfirmed
        return L11OpsCard {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: CheinRadius.s) {
                    CheinSeal(duty.glyph, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(duty.title.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinPaper.ink)
                        Text(verbatim: metaLine(duty))
                            .font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2)
                        // Largest text: the one-line status word goes under the title, so neither is cut.
                        if typeSize.isAccessibilitySize {
                            CheinPaperDot(duty.statusLabel.0.text(lang), tint: duty.statusLabel.1, font: .chein(.footnote, weight: .medium))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !typeSize.isAccessibilitySize {
                        CheinPaperDot(duty.statusLabel.0.text(lang), color: duty.statusLabel.1)
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    kv(CheinCopy(zh: "职责", en: "Duty"), duty.scope.text(lang))
                    kv(CheinCopy(zh: "时段", en: "Window"), duty.window.text(lang))
                    if let capacity = duty.capacity { kv(CheinCopy(zh: "承接名额", en: "Capacity"), capacity) }
                    if duty.paused {
                        CheinPaperDot(CheinCopy(zh: "本场已暂停 · 以主办通知为准", en: "Event paused · follow the organizer's notice").text(lang), color: CheinPaper.warn)
                    }
                    if let summary = duty.summary {
                        Text(summary.text(lang)).font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    if duty.transferNotice {
                        Text(CheinCopy(zh: "转交主办需先邀请对方接受", en: "To hand over, invite the new host first").text(lang))
                            .font(.chein(.footnote)).foregroundStyle(CheinPaper.ink3)
                    }
                    if failed {
                        replyBanner(duty, reply)
                    }
                }
                .padding(.leading, 52)
                .padding(.top, CheinRadius.s)
                if duty.offers(.accept) || duty.offers(.decline) {
                    // Two pills side by side; at the largest text sizes one above the other, so "Accept duty" stays whole.
                    pillLayout {
                        if duty.offers(.decline) {
                            pill(submitting ? CheinCopy(zh: "正在拒绝…", en: "Declining…") : CheinCopy(zh: "拒绝", en: "Decline"),
                                 fill: CheinPaper.danger.opacity(0.22), ink: CheinPaper.danger, enabled: !locked) { ask(.decline, duty) }
                        }
                        if duty.offers(.accept) {
                            pill(submitting ? CheinCopy(zh: "正在接受…", en: "Accepting…") : CheinCopy(zh: "接受职责", en: "Accept duty"),
                                 fill: CheinPaper.primary, ink: CheinPaper.onPrimary, enabled: !locked) { ask(.accept, duty) }
                        }
                    }
                    .padding(.top, CheinSpace.side)
                    if submitting {
                        Text(CheinCopy(zh: "正在提交，请稍候", en: "Submitting, please wait").text(lang))
                            .font(.chein(.footnote)).foregroundStyle(CheinPaper.ink2)
                            .frame(maxWidth: .infinity).padding(.top, 6)
                    }
                }
            }
            .padding(CheinSpace.side)
            if duty.offers(.withdraw) {
                L11OpsCardAction(title: CheinCopy(zh: "退出本场职责", en: "Leave this duty"), tint: CheinPaper.danger,
                                 enabled: !locked, busy: submitting) { ask(.withdraw, duty) }
            }
        }
        .contextMenu {
            if duty.offers(.withdraw) && !locked {
                Button(role: .destructive) { ask(.withdraw, duty) } label: {
                    Label(CheinCopy(zh: "退出本场职责", en: "Leave this duty").text(lang), systemImage: "rectangle.portrait.and.arrow.right")
                }
            }
        }
    }

    private func metaLine(_ duty: L11Duty) -> String {
        guard let role = duty.roleLabel else { return duty.city.text(lang) }
        return "\(duty.city.text(lang)) · \(role.text(lang))"
    }

    /// The line under a card after its reply: not sent (重试), refused (the server's sentence, 重试), or not confirmed.
    @ViewBuilder
    private func replyBanner(_ duty: L11Duty, _ reply: L11OpsReplyState?) -> some View {
        switch reply {
        case .unconfirmed?:
            L11OpsBanner(title: CheinCopy(zh: "结果待确认", en: "Not confirmed yet"),
                         detail: CheinCopy(zh: "已提交，稍后下拉刷新查看状态", en: "Sent. Pull to refresh for the latest status"))
        case .refused(let sentence)?:
            let line = L11ServerSentence.shown(sentence, lang, zh: "操作未完成", en: "The server didn't accept this")
            // The card's own buttons stay, so the player may try again; no 重试 that repeats a refused request blindly.
            L11OpsBanner(title: CheinCopy(zh: "这次操作没有完成", en: "That didn't go through"),
                         detail: CheinCopy(zh: line, en: line))
        case .failed(let action)?:
            L11OpsBanner(title: CheinCopy(zh: "这次操作没有完成", en: "That didn't go through"),
                         detail: CheinCopy(zh: "网络异常，请重试", en: "Network error. Please try again")) { send(action, duty) }
        case nil:
            L11OpsBanner(title: CheinCopy(zh: "这次操作没有完成", en: "That didn't go through"),
                         detail: CheinCopy(zh: "网络异常，请重试", en: "Network error. Please try again")) { ask(.accept, duty) }
        }
    }


    private var pillLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinRadius.s))
            : AnyLayout(HStackLayout(spacing: CheinRadius.s))
    }

    /// Label and value on one line; at the largest text sizes the value goes under its label (no squeezed column).
    @ViewBuilder
    private func kv(_ label: CheinCopy, _ value: String) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2) {
                Text(label.text(lang)).foregroundStyle(CheinPaper.ink2)
                Text(verbatim: value).foregroundStyle(CheinPaper.ink).fixedSize(horizontal: false, vertical: true)
            }
            .font(.chein(.subhead))
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        } else {
            HStack(alignment: .firstTextBaseline) {
                Text(label.text(lang)).foregroundStyle(CheinPaper.ink2)
                Spacer(minLength: CheinRadius.s)
                Text(verbatim: value).foregroundStyle(CheinPaper.ink).multilineTextAlignment(.trailing)
            }
            .font(.chein(.subhead))
            .accessibilityElement(children: .combine)
        }
    }

    private func pill(_ title: CheinCopy, fill: Color, ink: Color, enabled: Bool, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(ink)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(fill, in: Capsule())
        }
        .buttonStyle(CheinPressStyle(.pill))
        .disabled(!enabled)
        // Switched off: the finished pill fades once, as one picture, to the kit's disabled opacity (CheinPressStyle adds none).
        .compositingGroup()
        .opacity(enabled ? 1 : CheinButton.disabledOpacity)
    }

    private enum Action {
        case accept, decline, withdraw

        var response: L11OpsResponse {
            switch self {
            case .accept: .accept
            case .decline: .decline
            case .withdraw: .withdraw
            }
        }
    }

    private func ask(_ action: Action, _ duty: L11Duty) {
        let organizer = duty.role == .organizer
        let title: CheinCopy
        let message: CheinCopy
        switch action {
        case .accept:
            title = organizer ? CheinCopy(zh: "接受主办邀约", en: "Accept the organizer invite") : CheinCopy(zh: "接受本场职责", en: "Accept this duty")
            message = organizer
                ? CheinCopy(zh: "接受后会成为本场唯一主办，或成为已接受的候任主办等待受控转交。", en: "You become the event's only organizer, or the accepted successor awaiting a controlled handover.")
                : CheinCopy(zh: "接受后会计入活动履约覆盖。", en: "Accepting counts toward the event's fulfilment coverage.")
        case .decline:
            title = CheinCopy(zh: "拒绝本场邀约", en: "Decline this invite")
            message = organizer ? CheinCopy(zh: "拒绝会保留在活动审计中。", en: "Declining is kept in the event audit.")
                : CheinCopy(zh: "该决定会留在活动审计中，并重新计算履约缺口。", en: "This stays in the event audit and the fulfilment gap is recalculated.")
        case .withdraw:
            title = CheinCopy(zh: "退出本场职责", en: "Leave this duty")
            message = CheinCopy(zh: "该决定会留在活动审计中，并重新计算履约缺口。", en: "This stays in the event audit and the fulfilment gap is recalculated.")
        }
        let accept = action == .accept
        confirm = L11Confirm(title: title, message: message,
                             action: accept ? CheinCopy(zh: "确认接受", en: "Accept") : CheinCopy(zh: "确认", en: "Confirm"),
                             destructive: !accept) {
            if live != nil {
                send(action.response, duty)
                return
            }
            busy = duty.id
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(700))
                busy = nil
                shown = "normal"
                store.toast(accept ? CheinCopy(zh: "已接受", en: "Accepted").text(lang) : CheinCopy(zh: "已更新", en: "Updated").text(lang), haptic: .success)
            }
        }
    }

    /// One reply, one request. Applied: 已接受 / 已更新 and the inbox is read again; the next read must show the change.
    private func send(_ action: L11OpsResponse, _ duty: L11Duty) {
        guard let live, let row = duty.live, busy == nil, !reading, replies[row.id] != .unconfirmed else { return }
        busy = duty.id
        replies[row.id] = nil
        lastAction[row.id] = action
        Task { @MainActor in
            let write = await live.respond(row, action)
            busy = nil
            switch write {
            case .done:
                let accepted = action == .accept
                store.toast(accepted ? CheinCopy(zh: "已接受", en: "Accepted").text(lang) : CheinCopy(zh: "已更新", en: "Updated").text(lang), haptic: .success)
                expected = L11OpsExpected(id: row.id, action: action)
                await load()
            case .signedOut:
                livePhase = "signed-out"
            case .refused, .notSent, .unconfirmed:
                replies[row.id] = L11OpsReplyRule.state(after: write, action: action)
                store.pulse(.warning)
            }
        }
    }
}

/// The reply whose effect the next inbox read must show.
struct L11OpsExpected: Equatable {
    let id: Int
    let action: L11OpsResponse
}

// MARK: - official-mine

private struct L11Broadcast: Identifiable {
    let id: String
    let title: CheinCopy
    let line: CheinCopy
    let sent: Bool
    let stats: [(String, CheinCopy)]
    let reach: CheinCopy
    let recover: Bool

    static let fixtures: [L11Broadcast] = [
        L11Broadcast(id: "b1", title: CheinCopy(zh: "夜行集合提醒", en: "Night walk meeting reminder"),
                     line: CheinCopy(zh: "立即发送 · 发给 已报名玩家", en: "Sent now · to signed-up players"), sent: true,
                     stats: [("128", CheinCopy(zh: "站内入库", en: "In-app stored")), ("40", CheinCopy(zh: "渠道受理", en: "Channel accepted")),
                             ("3", CheinCopy(zh: "明确拒绝", en: "Refused"))],
                     reach: CheinCopy(zh: "站内已入库 128 · 订阅渠道受理 40 · 明确拒绝 3 · 未提交 12 · 可恢复 6 · 结果不明 1 · 历史待核 0 · 频控未发 2；不代表已读",
                                      en: "In-app stored 128 · subscription accepted 40 · refused 3 · not submitted 12 · recoverable 6 · unknown 1 · pending audit 0 · rate-limited 2; not read receipts"),
                     recover: true),
        L11Broadcast(id: "b2", title: CheinCopy(zh: "胶片计划开场", en: "Film project opening"),
                     line: CheinCopy(zh: "定时发送 · 发给 关注用户", en: "Scheduled · to followers"), sent: false,
                     stats: [("0", CheinCopy(zh: "站内触达", en: "In-app reach"))],
                     reach: CheinCopy(zh: "站内触达 0 人", en: "In-app reach 0"), recover: false)
    ]
}

struct OfficialMineView: View {
    let store: L11Store
    let state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var shown = ""
    @State private var confirm: L11Confirm?
    @State private var reach: L11Broadcast.ID?
    // Live page (`L11OfficialOpsData.published`): the server's record and each notice's reach read.
    @Environment(\.l11OfficialOps) private var live
    /// The live console, set beside `live`: a contract-2 event offers 主办控制台.
    @Environment(\.l11Organizer) private var organizer
    @State private var livePhase = "loading"
    @State private var record: L11OpsPublished?
    @State private var liveError: String?
    @State private var reading = false
    @State private var reachLines: [Int: L11LiveCopy] = [:]
    @State private var reachFailures: [Int: String] = [:]
    @State private var reachReading: Set<Int> = []

    private var current: String {
        if live != nil { return reading && record != nil ? "refreshing" : livePhase }
        return shown.isEmpty ? state : shown
    }
    private var emptyLists: Bool { current == "empty" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                switch current {
                case "loading":
                    L11Skeleton(kind: .list)
                case "no-permission":
                    L11OpsNoAccess(title: CheinCopy(zh: "无官方发布权限", en: "No official publishing access"))
                case "error":
                    L11OpsError(title: CheinCopy(zh: "发布记录加载失败", en: "Couldn’t load what you published"), detail: errorDetail) {
                        if live != nil { Task { await load() } } else { shown = "normal" }
                    }
                case "signed-out":
                    L11Status(systemImage: "person.fill", title: CheinCopy(zh: "登录后查看", en: "Sign in to continue").text(lang),
                              actionTitle: CheinCopy(zh: "登录", en: "Sign in").text(lang)) { store.go("login") }
                case "empty":
                    L11Status(seal: "发", title: CheinCopy(zh: "还没有发布记录", en: "Nothing published yet").text(lang),
                              actionTitle: CheinCopy(zh: "发布活动", en: "Publish an event").text(lang)) { store.go("publish-activity") }
                default:
                    if current == "refreshing" { L11OpsSync(copy: CheinCopy(zh: "正在更新发布记录…", en: "Updating your publishing…")) }
                    if let record, live != nil {
                        liveEvents(record.events)
                        liveNotices(record.notices)
                    } else {
                        events
                        broadcasts
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .refreshable {
            if live != nil { await load() } else { shown = "normal" }
        }
        .task { await load() }
        .onAppear {
            // Back from 登录: the page reads again (mini-program onShow).
            if live != nil, livePhase == "signed-out", live?.isSignedIn == true { Task { await load() } }
        }
        .background(CheinPaper.ground.ignoresSafeArea())
        .l11OpsNav(L11Official.title("official-mine"), lang: lang, isRoot: store.path.isEmpty) { store.pop() }
        .l11Confirm($confirm, lang: lang)
        .sheet(item: Binding(get: { reach.map { L11ReachID(id: $0) } }, set: { reach = $0?.id })) { item in
            reachSheet(L11Broadcast.fixtures.first { $0.id == item.id } ?? L11Broadcast.fixtures[0])
        }
    }

    private var errorDetail: CheinCopy? {
        guard live != nil else { return nil }
        let line = L11ServerSentence.shown(liveError, lang, zh: "网络异常，请重试", en: "Network error. Please try again")
        return CheinCopy(zh: line, en: line)
    }

    /// `GET api/official/my-published`. A failed read keeps what is shown (mini-program `hasLoaded`); the server's
    /// refusal (无官方发布权限) is its own state.
    @MainActor private func load() async {
        guard let live, !reading else { return }
        guard live.isSignedIn else { livePhase = "signed-out"; return }
        if record == nil { livePhase = "loading" }
        reading = true
        let read = await live.published()
        reading = false
        switch read {
        case .loaded(let value):
            record = value
            livePhase = "normal"
            reachLines = [:]
            reachFailures = [:]
        case .signedOut:
            livePhase = "signed-out"
        case .noAccess:
            livePhase = "no-permission"
        case .failed(let sentence):
            if record == nil {
                liveError = sentence
                livePhase = "error"
            } else {
                store.toast(L11ServerSentence.shown(sentence, lang, zh: "发布记录加载失败", en: "Couldn’t load what you published"), haptic: .warning)
            }
        }
    }

    /// 我发起的活动: a row opens the event's live page (mini-program `openEvent`).
    @ViewBuilder private func liveEvents(_ rows: [L11OpsPublished.Event]) -> some View {
        L11OpsHeader(title: CheinCopy(zh: "我发起的活动", en: "Events I started"), trailing: String(rows.count))
        if rows.isEmpty {
            CheinPaperUnavailable(symbol: "calendar", title: CheinCopy(zh: "还没发过活动", en: "No events yet").text(lang))
        } else {
            L11OpsCard {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, event in
                    // Largest text: the one-line status word joins the meta line instead of being cut at the trailing edge.
                    CheinPaperRow(event.title, subtitle: rowLine(event.meta.text(lang), event.status.text(lang)),
                                  separator: index == 0 ? nil : 72,
                                  action: { store.go("official-detail", params: ["id": String(event.id)]) },
                                  lead: { CheinPaperLeadIcon("calendar", tint: CheinPaper.ink, size: 44) }) {
                        if !typeSize.isAccessibilitySize {
                            CheinPaperDot(event.status.text(lang), color: CheinPaper.ink3)
                        }
                    }
                    // MP official-mine `_isV2`: the console entry under a contract-2 event; its publish-check decides.
                    if event.console, organizer != nil {
                        CheinPaperRow(CheinCopy(zh: "主办控制台", en: "Organizer console").text(lang),
                                      subtitle: CheinCopy(zh: "发布 · 暂停 · 恢复", en: "Publish · pause · resume").text(lang),
                                      separator: 72,
                                      action: { store.go("official-organizer", params: ["id": String(event.id)]) }) {
                            CheinPaperLeadIcon("gearshape", tint: CheinPaper.ink, size: 44)
                        }
                        .accessibilityLabel(Text(CheinCopy(zh: "打开\(event.title)的主办控制台", en: "Open the organizer console of \(event.title)").text(lang)))
                    }
                }
            }
        }
    }

    /// 我发的通知: the list's reach line; 全部触达数据 reads the notice's stats and shows them in place (`openBroadcastStats`).
    @ViewBuilder private func liveNotices(_ rows: [L11OpsPublished.Notice]) -> some View {
        L11OpsHeader(title: CheinCopy(zh: "我发的通知", en: "Notices I sent"), trailing: String(rows.count))
        if rows.isEmpty {
            CheinPaperUnavailable(symbol: "bell", title: CheinCopy(zh: "还没发过通知", en: "No notices yet").text(lang))
        } else {
            VStack(spacing: CheinRadius.s) {
                ForEach(rows) { notice in liveNoticeCard(notice) }
            }
        }
    }

    private func liveNoticeCard(_ notice: L11OpsPublished.Notice) -> some View {
        let busy = reachReading.contains(notice.id)
        return L11OpsCard {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack(alignment: .top, spacing: CheinRadius.s) {
                    CheinPaperLeadIcon("megaphone.fill", tint: CheinPaper.ink, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: notice.title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinPaper.ink)
                        Text(notice.line.text(lang)).font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2)
                        if typeSize.isAccessibilitySize {
                            CheinPaperDot(notice.status.text(lang), tint: notice.sent ? CheinPaper.jade : CheinPaper.warn,
                                          font: .chein(.footnote, weight: .medium))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !typeSize.isAccessibilitySize {
                        CheinPaperDot(notice.status.text(lang), color: notice.sent ? CheinPaper.jade : CheinPaper.warn)
                    }
                }
                Text(verbatim: reachLine(notice, busy: busy)).font(.chein(.footnote)).foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                Button { readReach(notice.id) } label: {
                    Label(CheinCopy(zh: "全部触达数据", en: "All reach data").text(lang), systemImage: "info.circle")
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .frame(minHeight: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(CheinPressStyle(.row))
                .disabled(busy)
            }
            .padding(CheinSpace.side)
        }
    }

    /// The row's second line; at the largest text sizes it also carries the status word (see `liveEvents`).
    private func rowLine(_ meta: String, _ status: String) -> String {
        typeSize.isAccessibilitySize ? meta + "\n" + status : meta
    }

    private func reachLine(_ notice: L11OpsPublished.Notice, busy: Bool) -> String {
        if busy { return CheinCopy(zh: "正在读取复盘…", en: "Reading the reach…").text(lang) }
        if let failure = reachFailures[notice.id] { return failure }
        return (reachLines[notice.id] ?? notice.reach).text(lang)
    }

    /// One read per tap; a failed read says so with the server's sentence when it may be shown, and a tap reads again.
    private func readReach(_ id: Int) {
        guard let live, !reachReading.contains(id) else { return }
        reachReading.insert(id)
        reachFailures[id] = nil
        Task { @MainActor in
            let read = await live.noticeReach(id: id)
            reachReading.remove(id)
            switch read {
            case .loaded(let line):
                reachLines[id] = line
            case .signedOut:
                livePhase = "signed-out"
            case .noAccess:
                reachFailures[id] = CheinCopy(zh: "复盘没读到，点一下重试", en: "Couldn’t read the reach. Tap to try again").text(lang)
            case .failed(let sentence):
                let head = L11ServerSentence.shown(sentence, lang, zh: "复盘没读到", en: "Couldn’t read the reach")
                reachFailures[id] = head + CheinCopy(zh: "，点一下重试", en: ". Tap to try again").text(lang)
            }
        }
    }

    @ViewBuilder private var events: some View {
        L11OpsHeader(title: CheinCopy(zh: "我发起的活动", en: "Events I started"), trailing: emptyLists ? "0" : "2")
        if emptyLists {
            CheinPaperUnavailable(symbol: "calendar", title: CheinCopy(zh: "还没发过活动", en: "No events yet").text(lang))
        } else {
            L11OpsCard {
                CheinPaperRow(CheinCopy(zh: "外滩夜行档案", en: "Bund Night Files").text(lang),
                              subtitle: CheinCopy(zh: "上海 · 城市探索", en: "Shanghai · City exploration").text(lang),
                              action: { store.go("official-detail", params: ["id": "oe1"]) }, lead: { thumb("fe-night.jpg") }) {
                    CheinPaperDot(CheinCopy(zh: "报名中", en: "Open").text(lang), color: CheinPaper.roamGreen)
                }
                CheinPaperRow(CheinCopy(zh: "主办控制台", en: "Organizer console").text(lang),
                              subtitle: CheinCopy(zh: "发布 · 暂停 · 恢复", en: "Publish · pause · resume").text(lang),
                              separator: 72,
                              action: { store.go("official-organizer", params: ["id": "oe1"]) }) {
                    CheinPaperLeadIcon("gearshape", tint: CheinPaper.ink, size: 44)
                }
                CheinPaperRow(CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project").text(lang),
                              subtitle: CheinCopy(zh: "全国", en: "Nationwide").text(lang), separator: 72,
                              action: { store.go("official-detail", params: ["id": "oe2"]) }, lead: { thumb("city-camera.jpg") }) {
                    CheinPaperDot(CheinCopy(zh: "草稿", en: "Draft").text(lang), color: CheinPaper.ink3)
                }
            }
        }
    }

    private func thumb(_ path: String) -> some View {
        CheinPicture(path)
            .frame(width: 44, height: 44)
            .clipShape(CheinRadius.continuous(10))
            .accessibilityHidden(true)
    }

    @ViewBuilder private var broadcasts: some View {
        L11OpsHeader(title: CheinCopy(zh: "我发的通知", en: "Notices I sent"), trailing: emptyLists ? "0" : "2")
        if emptyLists {
            CheinPaperUnavailable(symbol: "bell", title: CheinCopy(zh: "还没发过通知", en: "No notices yet").text(lang))
        } else {
            VStack(spacing: CheinRadius.s) {
                ForEach(L11Broadcast.fixtures) { item in broadcastCard(item) }
            }
        }
    }

    private func broadcastCard(_ item: L11Broadcast) -> some View {
        L11OpsCard {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack(alignment: .top, spacing: CheinRadius.s) {
                    CheinPaperLeadIcon("megaphone.fill", tint: CheinPaper.ink, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinPaper.ink)
                        Text(item.line.text(lang)).font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    CheinPaperDot(item.sent ? CheinCopy(zh: "已发送", en: "Sent").text(lang) : CheinCopy(zh: "待发送", en: "Scheduled").text(lang),
                                  color: item.sent ? CheinPaper.jade : CheinPaper.warn)
                }
                HStack(alignment: .top, spacing: 0) {
                    ForEach(Array(item.stats.enumerated()), id: \.offset) { _, stat in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: stat.0).font(.cheinNumber(24, relativeTo: .title2)).monospacedDigit().foregroundStyle(CheinPaper.ink)
                            Text(stat.1.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinPaper.ink2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                    if item.stats.count < 3 { Spacer() }
                }
                if item.recover {
                    if current == "stats" {
                        Text(item.reach.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinPaper.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Button { reach = item.id } label: {
                            Label(CheinCopy(zh: "全部触达数据", en: "All reach data").text(lang), systemImage: "info.circle")
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinPaper.ink2)
                                .frame(minHeight: 32)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(CheinPressStyle(.row))
                    }
                    if current == "recover-error" {
                        L11OpsBanner(title: CheinCopy(zh: "这次恢复没有完成", en: "The recovery didn't finish"))
                    }
                }
            }
            .padding(CheinSpace.side)
            if item.recover {
                L11OpsCardAction(title: CheinCopy(zh: "安全恢复原投递", en: "Safely restore original delivery"), symbol: "arrow.clockwise") {
                    confirm = L11Confirm(
                        title: CheinCopy(zh: "安全恢复原投递", en: "Safely restore original delivery"),
                        message: CheinCopy(zh: "只会按原收件人恢复，结果不明或历史待核的不会重发。", en: "Restores to the original recipients only; unknown or pending-audit results are not resent."),
                        action: CheinCopy(zh: "确定", en: "OK")
                    ) {
                        shown = "stats"
                        store.toast(CheinCopy(zh: "已提交恢复", en: "Recovery submitted").text(lang), haptic: .success)
                    }
                }
            }
        }
    }

    private func reachSheet(_ item: L11Broadcast) -> some View {
        NavigationStack {
            ScrollView {
                Text(item.reach.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinPaper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CheinSpace.side)
            }
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle(item.title.text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(CheinCopy(zh: "关闭", en: "Close").text(lang)) { reach = nil }.foregroundStyle(CheinPaper.ink)
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinPaper.ground)
    }
}

private struct L11ReachID: Identifiable { let id: String }

// MARK: - official-organizer

struct OfficialOrganizerView: View {
    let store: L11Store
    let state: String
    @Environment(\.cheinLang) private var lang
    @State private var shown = ""
    @State private var confirm: L11Confirm?
    @State private var picks: [String: String] = [:]
    @State private var extras: [String: String] = [:]
    @State private var resumeNote = ""
    @State private var checkinCode = ""
    @State private var formError = false
    @State private var privacyShown = false

    private var current: String {
        let value = shown.isEmpty ? state : shown
        return value == "normal" ? "ready" : value
    }

    static let pauseFields: [(key: String, label: CheinCopy, presets: [CheinCopy])] = [
        ("reason", CheinCopy(zh: "暂停原因", en: "Reason"), [
            CheinCopy(zh: "天气或安全原因", en: "Weather or safety"), CheinCopy(zh: "场地或合作商家临时不可用", en: "Venue or partner unavailable"),
            CheinCopy(zh: "活动内容或任务需要修正", en: "Content or tasks need fixing")]),
        ("impactScope", CheinCopy(zh: "影响范围", en: "Impact"), [
            CheinCopy(zh: "全部已报名玩家", en: "All signed-up players"), CheinCopy(zh: "部分节点或任务", en: "Some stops or tasks"),
            CheinCopy(zh: "尚未报名的玩家", en: "Players not yet signed up")]),
        ("alternativePlan", CheinCopy(zh: "替代方案", en: "Alternative"), [
            CheinCopy(zh: "恢复后按原计划继续", en: "Continue as planned after resuming"), CheinCopy(zh: "改期，时间另行通知", en: "Reschedule, time to follow"),
            CheinCopy(zh: "暂无替代方案，恢复前不开放", en: "None; closed until resumed")]),
        ("notificationPlan", CheinCopy(zh: "通知策略", en: "Notification"), [
            CheinCopy(zh: "站内通知全部已报名玩家", en: "Notify all signed-up players in app"), CheinCopy(zh: "主办方另行发布公告", en: "Organizer posts a notice"),
            CheinCopy(zh: "影响较小，暂不单独通知", en: "Minor; no separate notice")])
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                switch current {
                case "loading":
                    L11Skeleton(kind: .list)
                case "missing":
                    gate("link", CheinCopy(zh: "链接已失效", en: "This link has expired"), nil, CheinCopy(zh: "看看我发布的", en: "My published events")) { store.pop() }
                case "denied":
                    L11OpsNoAccess(title: CheinCopy(zh: "只有本场主办方可以使用控制台", en: "Only this event’s organizer can use the console"))
                case "error":
                    L11OpsError(title: CheinCopy(zh: "控制台加载失败", en: "Console didn’t load")) { shown = "ready" }
                case "account":
                    gate("person.fill", CheinCopy(zh: "账号状态已变化", en: "Your account changed"),
                         CheinCopy(zh: "重新加载后再操作", en: "Reload to continue"), CheinCopy(zh: "重新加载", en: "Reload")) { shown = "ready" }
                default:
                    console
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .scrollDismissesKeyboard(.interactively)
        .refreshable { if current == "unknown" { shown = "ready" } }
        .background(CheinPaper.ground.ignoresSafeArea())
        .l11OpsNav(L11Official.title("official-organizer"), lang: lang, isRoot: store.path.isEmpty) { store.pop() }
        .l11Confirm($confirm, lang: lang)
        .sheet(isPresented: $privacyShown) { privacySheet }
    }

    private func gate(_ symbol: String, _ title: CheinCopy, _ detail: CheinCopy?, _ action: CheinCopy, run: @escaping () -> Void) -> some View {
        L11Status(systemImage: symbol, title: title.text(lang), detail: detail?.text(lang), actionTitle: action.text(lang), action: run)
    }

    private var paused: Bool { current == "paused" }
    private var published: Bool { paused || current == "success" }

    @ViewBuilder private var console: some View {
        if current == "recovery" { recoveryCard.padding(.top, 4) }
        header.padding(.top, 4)
        if current == "success" {
            L11OpsCard {
                VStack(alignment: .leading, spacing: 2) {
                    Text(CheinCopy(zh: "活动已发布", en: "Event published").text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinPaper.ink)
                    Text(CheinCopy(zh: "已按平台最新记录刷新。", en: "Refreshed from the latest platform record.").text(lang)).font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2)
                }
                .padding(CheinSpace.side)
            }
            .padding(.top, CheinRadius.s)
            .accessibilityAddTraits(.updatesFrequently)
        }
        L11OpsHeader(title: CheinCopy(zh: "发布", en: "Publish"))
        publishCard
        L11OpsHeader(title: paused ? CheinCopy(zh: "恢复", en: "Resume") : CheinCopy(zh: "暂停", en: "Pause"))
        if paused { resumeCard } else { pauseCards }
        L11OpsHeader(title: CheinCopy(zh: "赛事联络与到场签到", en: "Contacts and on-site check-in"))
        attendCard
    }

    private var header: some View {
        L11OpsCard {
            CheinPaperRow(CheinCopy(zh: "外滩夜行档案", en: "Bund Night Files").text(lang),
                          subtitle: lifecycle.text(lang), titleWeight: .semibold,
                          action: { store.go("official-detail", params: ["id": "oe1"]) },
                          lead: {
                              CheinPicture("fe-night.jpg").frame(width: 44, height: 44).clipShape(CheinRadius.continuous(10)).accessibilityHidden(true)
                          }) {
                CheinPaperDot(paused ? CheinCopy(zh: "已暂停", en: "Paused").text(lang) : CheinCopy(zh: "正常运行", en: "Running").text(lang),
                              color: paused ? CheinPaper.warn : CheinPaper.jade)
            }
        }
    }

    private var lifecycle: CheinCopy {
        if paused { return CheinCopy(zh: "已暂停 · 暂停原因：天气或安全原因", en: "Paused · reason: weather or safety") }
        if published { return CheinCopy(zh: "已排期", en: "Scheduled") }
        return CheinCopy(zh: "草稿", en: "Draft")
    }

    private var publishCard: some View {
        let check: (symbol: String, tint: Color, title: CheinCopy, detail: CheinCopy) = {
            switch current {
            case "blocked":
                return ("xmark", CheinPaper.danger, CheinCopy(zh: "发布检查未通过", en: "Publish check failed"), CheinCopy(zh: "需先处理：缺少任务", en: "Fix first: tasks missing"))
            case "unknown":
                return ("questionmark", CheinPaper.ink2, CheinCopy(zh: "发布检查结果加载失败", en: "Couldn't load the publish check"), CheinCopy(zh: "下拉刷新后再试", en: "Pull to refresh and try again"))
            default:
                return ("checkmark", CheinPaper.jade, CheinCopy(zh: "发布检查已通过", en: "Publish check passed"), CheinCopy(zh: "发布后对报名可见", en: "Visible for sign-up once published"))
            }
        }()
        let enabled = !(current == "blocked" || current == "unknown" || published)
        let hint: CheinCopy? = current == "unknown" ? CheinCopy(zh: "活动状态加载失败，请刷新后再操作", en: "Couldn't load the status. Refresh before acting.")
            : (published ? CheinCopy(zh: "活动已发布，只有草稿需要发布", en: "Already published; only drafts need publishing") : nil)
        return L11OpsCard {
            HStack(spacing: CheinRadius.s) {
                CheinPaperLeadIcon(check.symbol, tint: check.tint, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(check.title.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinPaper.ink)
                    Text(check.detail.text(lang)).font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(CheinSpace.side)
            .accessibilityElement(children: .combine)
            L11OpsCardAction(title: CheinCopy(zh: "发布活动", en: "Publish event"), symbol: "arrow.up", enabled: enabled, busy: current == "submitting") {
                confirm = L11Confirm(
                    title: CheinCopy(zh: "发布「外滩夜行档案」？", en: "Publish “Bund Night Files”?"),
                    message: CheinCopy(zh: "通过发布检查后对报名可见，按设定的报名与开始时间自动推进。任务、绑定点位与履约需求一并生效。排期后活动详情对玩家可见；之后需要停下只能用暂停。此操作不可撤销，发布后无法退回草稿。",
                                       en: "Once the check passes it opens for sign-up and advances on the set sign-up and start times. Tasks, bound spots and fulfilment needs take effect together. After scheduling players can see the event; to stop it later you can only pause. This can't be undone or returned to draft."),
                    action: CheinCopy(zh: "发布活动", en: "Publish")
                ) { finish("success", CheinCopy(zh: "活动已发布", en: "Event published")) }
            }
            if let hint {
                Text(hint.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinPaper.ink3)
                    .padding(.horizontal, CheinSpace.side).padding(.bottom, CheinRadius.s)
            }
        }
    }

    @ViewBuilder private var pauseCards: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(Array(Self.pauseFields.enumerated()), id: \.offset) { _, field in
                L11OpsCard {
                    // HTML zzz-r2-1219f.js :807, :1091-1093, :1023: label, chips 8 apart, the filled note 10 below.
                    VStack(alignment: .leading, spacing: 10) {
                        Text(field.label.text(lang)).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinPaper.ink)
                        L11OpsWrap(rowSpacing: L11OpsWrap.chipRowSpacing) {
                            ForEach(Array(field.presets.enumerated()), id: \.offset) { _, preset in
                                let on = picks[field.key] == preset.zh
                                CheinPaperChip(preset.text(lang), isOn: on) {
                                    picks[field.key] = on ? nil : preset.zh
                                    formError = false
                                }
                            }
                        }
                        L11OpsNote(placeholder: CheinCopy(zh: "补充说明", en: "Add a note").text(lang), label: field.label.text(lang),
                                   text: Binding(get: { extras[field.key] ?? "" }, set: { extras[field.key] = $0; formError = false }))
                    }
                    .padding(CheinSpace.side)
                }
            }
            if formError || current == "form-error" {
                L11OpsBanner(title: CheinCopy(zh: "还不能提交", en: "Can't submit yet"),
                             detail: CheinCopy(zh: "暂停的原因、影响范围、替代方案和通知策略都要选一项或写几句", en: "Pick or write something for the reason, impact, alternative and notification"))
                    .padding(.horizontal, CheinSpace.side)
            }
            L11OpsDanger(title: CheinCopy(zh: "暂停活动", en: "Pause event")) { askPause() }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 4)
        }
    }

    private var resumeCard: some View {
        VStack(spacing: CheinRadius.s) {
            L11OpsCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text(CheinCopy(zh: "风险处理说明", en: "Risk handling note").text(lang)).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinPaper.ink)
                    CheinTextField(CheinCopy(zh: "说明暂停原因已如何处理", en: "How the pause reason was handled").text(lang),
                                   text: $resumeNote, limit: 200, multiline: true)
                }
                .padding(CheinSpace.side)
            }
            CheinButton(CheinCopy(zh: "恢复活动", en: "Resume event").text(lang)) {
                guard !resumeNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    store.toast(CheinCopy(zh: "恢复必须填写风险处理说明", en: "Resuming needs a risk handling note").text(lang), haptic: .warning)
                    return
                }
                confirm = L11Confirm(
                    title: CheinCopy(zh: "恢复「外滩夜行档案」？", en: "Resume “Bund Night Files”?"),
                    message: CheinCopy(zh: "平台会先重新做发布检查，不通过会拒绝恢复并给出原因。恢复后活动按当前时间回到对应阶段。如果活动已过结束时间，会转入待结算而不是恢复运行。",
                                       en: "The platform re-runs the publish check first and refuses with a reason if it fails. The event returns to the stage for the current time; past its end it moves to pending results instead."),
                    action: CheinCopy(zh: "恢复活动", en: "Resume")
                ) { finish("ready", CheinCopy(zh: "活动已恢复", en: "Event resumed")) }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var attendCard: some View {
        L11OpsCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(CheinCopy(zh: "主办值班 · 活动当天", en: "Organizer on duty · event day").text(lang)).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinPaper.ink)
                Text(CheinCopy(zh: "签到窗口：尚未配置（北京时间）", en: "Check-in window: not set (Beijing time)").text(lang)).font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2)
                Text(CheinCopy(zh: "拨号不代表已接听或救援已受理；不上传你的位置。保险不是参与必要条件。", en: "Dialling doesn't mean answered or rescue accepted; your location isn't uploaded. Insurance isn't required to take part.").text(lang))
                    .font(.chein(.footnote)).foregroundStyle(CheinPaper.ink3).fixedSize(horizontal: false, vertical: true)
                Text(CheinCopy(zh: "我已确认以上岗位电话可公开，并负责其有效性", en: "I confirm these duty phones may be public and are valid").text(lang))
                    .font(.chein(.footnote)).foregroundStyle(CheinPaper.ink2).fixedSize(horizontal: false, vertical: true)
                CheinButton(CheinCopy(zh: "保存联系与签到配置", en: "Save contacts and check-in").text(lang), kind: .secondary, haptic: .light) {
                    store.toast(CheinCopy(zh: "已保存联系与签到配置", en: "Contacts and check-in saved").text(lang))
                }
                CheinTextField(CheinCopy(zh: "完整签到码（不是号码布）", en: "Full check-in code (not the bib)").text(lang), text: $checkinCode, keyboard: .capitals, submitLabel: .done)
                HStack(spacing: CheinRadius.s) {
                    CheinButton(CheinCopy(zh: "扫描候选码", en: "Scan a code").text(lang), kind: .secondary, haptic: .light) { privacyShown = true }
                    CheinButton(CheinCopy(zh: "核验到场签到", en: "Verify check-in").text(lang), kind: .secondary, haptic: .light) {
                        store.toast(CheinCopy(zh: "请使用完整的本场签到码，不是号码布或核销码", en: "Use this event's full check-in code, not the bib or redemption code").text(lang))
                    }
                }
            }
            .padding(CheinSpace.side)
        }
    }

    private var recoveryCard: some View {
        L11OpsCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(CheinCopy(zh: "发布活动", en: "Publish event").text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinPaper.ink)
                Text(CheinCopy(zh: "结果待确认，填写的内容已保留", en: "Not confirmed yet. Your input is saved.").text(lang))
                    .font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2).fixedSize(horizontal: false, vertical: true)
                // The sample request has no number to copy: previews only.
                if CheinData.samplesAllowed {
                    Button(CheinCopy(zh: "复制编号", en: "Copy reference number").text(lang)) {
                        store.toast(CheinCopy(zh: "编号已复制", en: "Reference number copied").text(lang))
                    }
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.coral)
                    .frame(minHeight: CheinHit.minimum)
                }
                CheinButton(CheinCopy(zh: "查询发布结果", en: "Check publish result").text(lang), kind: .secondary, haptic: .light) {
                    store.toast(CheinCopy(zh: "已查询发布结果", en: "Publish result checked").text(lang))
                }
                CheinButton(CheinCopy(zh: "重新提交", en: "Submit again").text(lang), kind: .secondary, haptic: .light) {
                    store.toast(CheinCopy(zh: "已重新提交", en: "Submitted again").text(lang))
                }
                CheinButton(CheinCopy(zh: "取消请求", en: "Cancel request").text(lang), kind: .secondary, haptic: .warning) {
                    store.toast(CheinCopy(zh: "请求已取消", en: "Request canceled").text(lang))
                }
                Text(CheinCopy(zh: "已生效的内容不会撤销", en: "Changes already made are not undone").text(lang))
                    .font(.chein(.footnote)).foregroundStyle(CheinPaper.ink3).fixedSize(horizontal: false, vertical: true)
            }
            .padding(CheinSpace.side)
        }
    }

    private var privacySheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                Text(CheinCopy(zh: "仅在你使用对应功能时收集必要信息", en: "We collect only what a feature needs, when you use it").text(lang))
                    .font(.chein(.body)).foregroundStyle(CheinPaper.ink)
                Text(CheinCopy(zh: "可随时在「设置 · 隐私与定位」中撤回授权", en: "Withdraw any time in Settings · Privacy & location").text(lang))
                    .font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2)
                Spacer(minLength: CheinSpace.side)
                Text(CheinCopy(zh: "继续即表示同意《用户服务协议》《隐私保护指引》", en: "By continuing you agree to the Terms of Service and Privacy Guidelines").text(lang))
                    .font(.chein(.footnote)).foregroundStyle(CheinPaper.ink3).frame(maxWidth: .infinity)
                CheinButton(CheinCopy(zh: "同意并继续", en: "Agree and continue").text(lang)) {
                    privacyShown = false
                    store.go("scan-entry")
                }
                CheinButton(CheinCopy(zh: "暂不同意", en: "Not now").text(lang), kind: .secondary, haptic: .light) { privacyShown = false }
            }
            .padding(CheinSpace.side)
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle(CheinCopy(zh: "隐私保护", en: "Privacy").text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(CheinCopy(zh: "关闭", en: "Close").text(lang)) { privacyShown = false }.foregroundStyle(CheinPaper.ink)
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinPaper.ground)
    }

    private func askPause() {
        let missing = Self.pauseFields.contains { field in
            (picks[field.key] ?? "").isEmpty && (extras[field.key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        if missing {
            formError = true
            store.toast(CheinCopy(zh: "暂停的原因、影响范围、替代方案和通知策略都要选一项或写几句", en: "Pick or write something for the reason, impact, alternative and notification").text(lang), haptic: .warning)
            return
        }
        confirm = L11Confirm(
            title: CheinCopy(zh: "暂停「外滩夜行档案」？", en: "Pause “Bund Night Files”?"),
            message: CheinCopy(zh: "暂停后玩家侧显示活动已暂停，通知策略记为待执行。暂停期间不能报名、到达证据不计入、承接方不能变更履约；原定结束时间不变。填写的通知策略不会自动群发，状态记为「待执行」，需要按策略另行通知。",
                               en: "Players see the event as paused and the notification plan is marked pending. While paused: no sign-ups, arrival evidence doesn't count, partners can't change fulfilment; the end time stays. The plan isn't sent automatically — notify per the plan yourself."),
            action: CheinCopy(zh: "暂停活动", en: "Pause"), destructive: true
        ) { finish("paused", CheinCopy(zh: "活动已暂停", en: "Event paused")) }
    }

    private func finish(_ next: String, _ toast: CheinCopy) {
        shown = "submitting"
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            shown = next
            store.toast(toast.text(lang), haptic: .success)
        }
    }
}

/// The destructive capsule (`btn danger`), the kit's look: red at 16 % under a red label, system press.
private struct L11OpsDanger: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    let run: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            run()
        } label: {
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.danger)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinPaper.danger.opacity(0.16), in: Capsule())
        }
        .buttonStyle(CheinPressStyle(.pill))
        .cheinHaptic(.warning, trigger: taps)
    }
}

/// Wrapping chip row (`.xm-oo-chip`), leading aligned. Kit request: a shared flow layout in CheinDesign.
private struct L11OpsWrap: Layout {
    var spacing: CGFloat = 8
    /// Between lines; nil is `spacing`.
    var rowSpacing: CGFloat?

    /// A kit chip draws a 34 pt face in its 44 pt target (5 pt above and below): lines of chips stand 8 pt apart
    /// face to face, as the HTML's `gap:8px`, when their targets overlap by 2 pt.
    static let chipRowSpacing: CGFloat = 8 - 2 * 5

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var line: CGFloat = 0
        var widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                y += line + (rowSpacing ?? spacing)
                x = 0
                line = 0
            }
            x += size.width + spacing
            line = max(line, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + line)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var line: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                y += line + (rowSpacing ?? spacing)
                x = bounds.minX
                line = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            line = max(line, size.height)
        }
    }
}

// MARK: - Previews (one per prototype state)

#Preview("official-inbox normal") { L11CheckoutRoot(pageID: "official-inbox", state: "normal").l11CheckoutPreview(true) }
#Preview("official-inbox loading") { L11CheckoutRoot(pageID: "official-inbox", state: "loading").l11CheckoutPreview(true) }
#Preview("official-inbox error") { L11CheckoutRoot(pageID: "official-inbox", state: "error").l11CheckoutPreview(true) }
#Preview("official-inbox empty") { L11CheckoutRoot(pageID: "official-inbox", state: "empty").l11CheckoutPreview(true) }
#Preview("official-inbox signed-out") { L11CheckoutRoot(pageID: "official-inbox", state: "signed-out").l11CheckoutPreview(true) }
#Preview("official-inbox refreshing") { L11CheckoutRoot(pageID: "official-inbox", state: "refreshing").l11CheckoutPreview(true) }
#Preview("official-inbox submitting") { L11CheckoutRoot(pageID: "official-inbox", state: "submitting").l11CheckoutPreview(true) }
#Preview("official-inbox action-error") { L11CheckoutRoot(pageID: "official-inbox", state: "action-error").l11CheckoutPreview(true) }

#Preview("official-mine normal") { L11CheckoutRoot(pageID: "official-mine", state: "normal").l11CheckoutPreview(true) }
#Preview("official-mine loading") { L11CheckoutRoot(pageID: "official-mine", state: "loading").l11CheckoutPreview(true) }
#Preview("official-mine error") { L11CheckoutRoot(pageID: "official-mine", state: "error").l11CheckoutPreview(true) }
#Preview("official-mine no-permission") { L11CheckoutRoot(pageID: "official-mine", state: "no-permission").l11CheckoutPreview(true) }
#Preview("official-mine empty") { L11CheckoutRoot(pageID: "official-mine", state: "empty").l11CheckoutPreview(true) }
#Preview("official-mine refreshing") { L11CheckoutRoot(pageID: "official-mine", state: "refreshing").l11CheckoutPreview(true) }
#Preview("official-mine recover-error") { L11CheckoutRoot(pageID: "official-mine", state: "recover-error").l11CheckoutPreview(true) }
#Preview("official-mine stats") { L11CheckoutRoot(pageID: "official-mine", state: "stats").l11CheckoutPreview(true) }

#Preview("official-organizer ready") { L11CheckoutRoot(pageID: "official-organizer", state: "ready").l11CheckoutPreview(true) }
#Preview("official-organizer loading") { L11CheckoutRoot(pageID: "official-organizer", state: "loading").l11CheckoutPreview(true) }
#Preview("official-organizer missing") { L11CheckoutRoot(pageID: "official-organizer", state: "missing").l11CheckoutPreview(true) }
#Preview("official-organizer denied") { L11CheckoutRoot(pageID: "official-organizer", state: "denied").l11CheckoutPreview(true) }
#Preview("official-organizer error") { L11CheckoutRoot(pageID: "official-organizer", state: "error").l11CheckoutPreview(true) }
#Preview("official-organizer account") { L11CheckoutRoot(pageID: "official-organizer", state: "account").l11CheckoutPreview(true) }
#Preview("official-organizer blocked") { L11CheckoutRoot(pageID: "official-organizer", state: "blocked").l11CheckoutPreview(true) }
#Preview("official-organizer unknown") { L11CheckoutRoot(pageID: "official-organizer", state: "unknown").l11CheckoutPreview(true) }
#Preview("official-organizer paused") { L11CheckoutRoot(pageID: "official-organizer", state: "paused").l11CheckoutPreview(true) }
#Preview("official-organizer form-error") { L11CheckoutRoot(pageID: "official-organizer", state: "form-error").l11CheckoutPreview(true) }
#Preview("official-organizer submitting") { L11CheckoutRoot(pageID: "official-organizer", state: "submitting").l11CheckoutPreview(true) }
#Preview("official-organizer success") { L11CheckoutRoot(pageID: "official-organizer", state: "success").l11CheckoutPreview(true) }
#Preview("official-organizer recovery") { L11CheckoutRoot(pageID: "official-organizer", state: "recovery").l11CheckoutPreview(true) }

/// `.r2ta-ta.sm` (HTML zzz-r2-1219f.js :1023): a filled rounded note inside the card, 6 % ink, radius 12, at least
/// 44 pt high, 15 pt text; at most 200 characters (`maxlength="200"`).
private struct L11OpsNote: View {
    let placeholder: String
    let label: String
    @Binding var text: String
    var limit = 200

    static let minHeight: CGFloat = 64

    var body: some View {
        TextField(placeholder, text: $text, axis: .vertical)
            .font(.chein(.subhead))
            .foregroundStyle(CheinPaper.ink)
            // `.r2ta-ta.sm` is a two-row textarea: 15 px at 1.5 line height plus 10 px above and below, 64 pt.
            .lineLimit(2...6)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: L11OpsNote.minHeight, alignment: .topLeading)
            .background(CheinPaper.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .onChange(of: text) { _, value in
                if value.count > limit { text = String(value.prefix(limit)) }
            }
            .accessibilityLabel(Text(label))
    }
}

// MARK: - official-organizer, live (`L11OrganizerData`)
//
// MP pages/activity/official-organizer: controls only after publish-check answers yes; every command is confirmed, sent
// once with a request id saved first, and believed only from the server's receipt. A command left without a proving
// answer stays on the recovery card (查询 / 重新提交 with the same input / 取消请求) until a receipt settles it.

/// What the live console says after a command, until the next one (MP `result`).
enum L11OrganizerBanner: Equatable {
    case applied(L11OrganizerAction)
    case notSeen(L11OrganizerAction)
    case refused(String?)
    case cancelled
}

enum L11OrganizerCopy {
    static func done(_ action: L11OrganizerAction) -> CheinCopy {
        switch action {
        case .schedule: return CheinCopy(zh: "活动已发布", en: "Event published")
        case .pause: return CheinCopy(zh: "活动已暂停", en: "Event paused")
        case .resume: return CheinCopy(zh: "活动已恢复", en: "Event resumed")
        }
    }

    static func name(_ action: L11OrganizerAction) -> CheinCopy {
        switch action {
        case .schedule: return CheinCopy(zh: "发布活动", en: "Publish event")
        case .pause: return CheinCopy(zh: "暂停活动", en: "Pause event")
        case .resume: return CheinCopy(zh: "恢复活动", en: "Resume event")
        }
    }

    /// MP `activityStatusText(status, 'owner')`, as 我发布的 writes it.
    static func lifecycle(_ status: Int?) -> CheinCopy {
        switch status {
        case 0?: return CheinCopy(zh: "草稿", en: "Draft")
        case 1?: return CheinCopy(zh: "待发布", en: "Pending release")
        case 2?: return CheinCopy(zh: "报名中", en: "Registration open")
        case 3?: return CheinCopy(zh: "进行中", en: "In progress")
        case 4?: return CheinCopy(zh: "结算中", en: "Settling")
        case 5?, 6?: return CheinCopy(zh: "已结束", en: "Ended")
        case 9?: return CheinCopy(zh: "已下线", en: "Taken offline")
        default: return CheinCopy(zh: "状态待确认", en: "Status to be confirmed")
        }
    }

    /// MP organizer-rules `hint`: why an action is off.
    static func hint(_ action: L11OrganizerAction, _ console: L11OrganizerConsole) -> CheinCopy? {
        if console.allowed.contains(action) { return nil }
        let unknown = CheinCopy(zh: "活动状态加载失败，请刷新后再操作", en: "Couldn't load the status. Refresh before acting.")
        switch action {
        case .schedule:
            guard let status = console.status else { return unknown }
            if status != 0 { return CheinCopy(zh: "活动已发布，只有草稿需要发布", en: "Already published; only drafts need publishing") }
            return console.checkKnown ? CheinCopy(zh: "先处理发布检查的阻塞项", en: "Fix the publish check first") : unknown
        case .pause:
            guard console.paused == false, let status = console.status else { return unknown }
            return status < 1 ? CheinCopy(zh: "发布后才能暂停", en: "Publish before pausing")
                : CheinCopy(zh: "活动已结束，不能暂停", en: "The event has ended; it can't be paused")
        case .resume:
            return console.paused == true ? unknown : CheinCopy(zh: "活动未暂停", en: "The event isn't paused")
        }
    }
}

struct OfficialOrganizerLiveView: View {
    let store: L11Store
    let data: any L11OrganizerData
    let rawID: String?
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.openURL) private var openURL
    @State private var phase = "loading"
    @State private var console: L11OrganizerConsole?
    @State private var pending: L11OrganizerPending?
    @State private var denied: String?
    @State private var accountChanged = false
    @State private var reading = false
    @State private var busy: L11OrganizerAction?
    @State private var recovering = false
    @State private var banner: L11OrganizerBanner?
    @State private var confirm: L11Confirm?
    @State private var picks: [String: String] = [:]
    @State private var extras: [String: String] = [:]
    @State private var resumeNote = ""
    @State private var formError = false
    // 联络与签到 (MP event-attendance, organizer).
    @State private var attendance: L11OrganizerAttendance?
    @State private var attendanceFailed = false
    @State private var form: [String: String] = [:]
    @State private var publicConfirmed = false
    @State private var code = ""
    @State private var notice: CheinCopy?
    @State private var attendBusy = false
    @State private var configOpen = false
    /// The scan button (MP event-attendance `scan`): the system code scanner, over the page.
    @State private var scanning = false

    private var eventID: Int? {
        guard let rawID, let value = Int(rawID), value > 0, String(value) == rawID else { return nil }
        return value
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                switch eventID == nil ? "missing" : phase {
                case "missing":
                    L11Status(systemImage: "link", title: CheinCopy(zh: "链接已失效", en: "This link has expired").text(lang),
                              actionTitle: CheinCopy(zh: "看看我发布的", en: "My published events").text(lang)) { store.go("official-mine") }
                case "loading":
                    L11Skeleton(kind: .list)
                case "signed-out":
                    L11Status(systemImage: "person.fill", title: CheinCopy(zh: "登录后查看", en: "Sign in to continue").text(lang),
                              actionTitle: CheinCopy(zh: "登录", en: "Sign in").text(lang)) { store.go("login") }
                case "denied":
                    L11Status(systemImage: "lock.fill",
                              title: CheinCopy(zh: "只有本场主办方可以使用控制台", en: "Only this event’s organizer can use the console").text(lang),
                              detail: L11ServerSentence.shown(denied, lang, zh: "请联系管理员开通", en: "Ask an admin for access"))
                case "error":
                    L11OpsError(title: CheinCopy(zh: "控制台加载失败", en: "Console didn’t load"),
                                detail: accountChanged ? CheinCopy(zh: "账号状态已变化，请重新加载", en: "Your account changed. Reload to continue.")
                                    : CheinCopy(zh: "网络异常，请重试", en: "Network error. Please try again")) { Task { await load() } }
                default:
                    if let console { content(console) }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .scrollDismissesKeyboard(.interactively)
        .refreshable { await load() }
        .task { await load() }
        .onAppear {
            // Back from 登录: the console reads again (MP onShow).
            if phase == "signed-out", data.isSignedIn { Task { await load() } }
        }
        .background(CheinPaper.ground.ignoresSafeArea())
        .l11OpsNav(L11Official.title("official-organizer"), lang: lang, isRoot: store.path.isEmpty) { store.pop() }
        .l11Confirm($confirm, lang: lang)
        #if os(iOS)
        .fullScreenCover(isPresented: $scanning) {
            L11CodeScanCover(lang: lang, onCode: { scanned($0) }, onClose: {
                scanning = false
                notice = L11CodeScanner.missedLine
            })
        }
        #endif
    }

    private var locked: Bool { busy != nil || recovering || pending != nil || reading }

    @ViewBuilder private func content(_ console: L11OrganizerConsole) -> some View {
        if reading { L11OpsSync(copy: CheinCopy(zh: "正在读取平台最新记录…", en: "Reading the latest platform record…")) }
        if let pending { recoveryCard(pending).padding(.top, 4) }
        header(console).padding(.top, 4)
        if let banner { bannerCard(banner).padding(.top, CheinRadius.s) }
        L11OpsHeader(title: CheinCopy(zh: "发布", en: "Publish"))
        publishCard(console)
        L11OpsHeader(title: console.paused == true ? CheinCopy(zh: "恢复", en: "Resume") : CheinCopy(zh: "暂停", en: "Pause"))
        if console.paused == true { resumeCard(console) } else { pauseCards(console) }
        L11OpsHeader(title: CheinCopy(zh: "赛事联络与到场签到", en: "Contacts and on-site check-in"))
        attendCard
    }

    private func header(_ console: L11OrganizerConsole) -> some View {
        let title = console.title.isEmpty ? CheinCopy(zh: "未命名官方活动", en: "Untitled official event").text(lang) : console.title
        var line = L11OrganizerCopy.lifecycle(console.status).text(lang)
        if console.paused == true, !console.pausedReason.isEmpty {
            line = CheinCopy(zh: "已暂停 · 暂停原因：", en: "Paused · reason: ").text(lang) + console.pausedReason
        } else if console.paused == false, !console.resumeNote.isEmpty {
            line += CheinCopy(zh: " · 最近恢复说明：", en: " · last resume note: ").text(lang) + console.resumeNote
        }
        let dot: CheinCopy = console.paused == true ? CheinCopy(zh: "已暂停", en: "Paused")
            : console.paused == false ? CheinCopy(zh: "正常运行", en: "Running") : CheinCopy(zh: "状态待确认", en: "Status unknown")
        // Largest text: the one-line state word goes under the lifecycle line instead of being cut at the trailing edge.
        let large = typeSize.isAccessibilitySize
        return L11OpsCard {
            CheinPaperRow(title, subtitle: large ? dot.text(lang) + "\n" + line : line, titleWeight: .semibold,
                          action: { if let eventID { store.go("official-detail", params: ["id": String(eventID)]) } },
                          lead: { CheinPaperLeadIcon("calendar", size: 44) }) {
                if !large {
                    CheinPaperDot(dot.text(lang), color: console.paused == true ? CheinPaper.warn : console.paused == false ? CheinPaper.jade : CheinPaper.ink3)
                }
            }
        }
    }

    private func bannerCard(_ banner: L11OrganizerBanner) -> some View {
        let title: CheinCopy
        let detail: String
        switch banner {
        case .applied(let action):
            title = L11OrganizerCopy.done(action)
            detail = CheinCopy(zh: "已按平台最新记录刷新。", en: "Refreshed from the latest platform record.").text(lang)
        case .notSeen(let action):
            title = L11OrganizerCopy.done(action)
            detail = CheinCopy(zh: "平台记录还没更新，稍后下拉刷新查看。", en: "The platform record hasn't caught up. Pull to refresh later.").text(lang)
        case .refused(let sentence):
            title = CheinCopy(zh: "这次操作没有完成", en: "That didn't go through")
            detail = L11ServerSentence.shown(sentence, lang, zh: "操作未完成", en: "The action wasn't completed")
        case .cancelled:
            title = CheinCopy(zh: "请求已取消", en: "Request canceled")
            detail = CheinCopy(zh: "原请求已终止，未执行。", en: "The request was stopped before it ran.").text(lang)
        }
        return L11OpsCard {
            VStack(alignment: .leading, spacing: 2) {
                Text(title.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinPaper.ink)
                Text(detail).font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
            .accessibilityElement(children: .combine)
        }
    }

    private func publishCard(_ console: L11OrganizerConsole) -> some View {
        let symbol: String
        let tint: Color
        let title: CheinCopy
        var detail: String
        if !console.checkKnown {
            symbol = "questionmark"; tint = CheinPaper.ink2
            title = CheinCopy(zh: "发布检查结果加载失败", en: "Couldn't load the publish check")
            detail = CheinCopy(zh: "下拉刷新后再试", en: "Pull to refresh and try again").text(lang)
        } else if console.blockers.isEmpty {
            symbol = "checkmark"; tint = CheinPaper.jade
            title = CheinCopy(zh: "发布检查已通过", en: "Publish check passed")
            detail = CheinCopy(zh: "发布后对报名可见", en: "Visible for sign-up once published").text(lang)
        } else {
            symbol = "xmark"; tint = CheinPaper.danger
            title = CheinCopy(zh: "发布检查未通过", en: "Publish check failed")
            detail = CheinCopy(zh: "需先处理：", en: "Fix first: ").text(lang)
                + L11OrganizerCheckWords.joined(console.blockers, english: lang == .en)
        }
        for risk in console.risks {
            let shown: String = lang == .en ? L11OrganizerCheckWords.english(risk) : risk
            detail += "\n" + CheinCopy(zh: "风险：", en: "Risk: ").text(lang) + shown
        }
        let hint = L11OrganizerCopy.hint(.schedule, console)
        return L11OpsCard {
            HStack(spacing: CheinRadius.s) {
                CheinPaperLeadIcon(symbol, tint: tint, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinPaper.ink)
                    Text(detail).font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(CheinSpace.side)
            .accessibilityElement(children: .combine)
            L11OpsCardAction(title: CheinCopy(zh: "发布活动", en: "Publish event"), symbol: "arrow.up",
                             enabled: console.allowed.contains(.schedule) && !locked, busy: busy == .schedule) {
                ask(.schedule, console,
                    message: CheinCopy(zh: "通过发布检查后对报名可见，按设定的报名与开始时间自动推进。任务、绑定点位与履约需求一并生效。排期后活动详情对玩家可见；之后需要停下只能用暂停。此操作不可撤销，发布后无法退回草稿。",
                                       en: "Once the check passes it opens for sign-up and advances on the set sign-up and start times. Tasks, bound spots and fulfilment needs take effect together. After scheduling players can see the event; to stop it later you can only pause. This can't be undone or returned to draft."))
            }
            if let hint {
                Text(hint.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinPaper.ink3).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side).padding(.bottom, CheinRadius.s)
            }
        }
    }

    @ViewBuilder private func pauseCards(_ console: L11OrganizerConsole) -> some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(Array(OfficialOrganizerView.pauseFields.enumerated()), id: \.offset) { _, field in
                L11OpsCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(field.label.text(lang)).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinPaper.ink)
                        L11OpsWrap(rowSpacing: L11OpsWrap.chipRowSpacing) {
                            ForEach(Array(field.presets.enumerated()), id: \.offset) { _, preset in
                                let on = picks[field.key] == preset.zh
                                CheinPaperChip(preset.text(lang), isOn: on) {
                                    picks[field.key] = on ? nil : preset.zh
                                    formError = false
                                }
                            }
                        }
                        L11OpsNote(placeholder: CheinCopy(zh: "补充说明", en: "Add a note").text(lang), label: field.label.text(lang),
                                   text: Binding(get: { extras[field.key] ?? "" }, set: { extras[field.key] = $0; formError = false }))
                    }
                    .padding(CheinSpace.side)
                }
                .disabled(locked)
            }
            if formError {
                L11OpsBanner(title: CheinCopy(zh: "还不能提交", en: "Can't submit yet"),
                             detail: CheinCopy(zh: "暂停的原因、影响范围、替代方案和通知策略都要选一项或写几句", en: "Pick or write something for the reason, impact, alternative and notification"))
                    .padding(.horizontal, CheinSpace.side)
            }
            if let hint = L11OrganizerCopy.hint(.pause, console) {
                Text(hint.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinPaper.ink3).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, CheinSpace.side)
            } else {
                L11OpsDanger(title: CheinCopy(zh: "暂停活动", en: "Pause event")) {
                    guard !locked else { return }
                    guard L11OrganizerRule.pauseComplete(picks: picks, extras: extras) else {
                        formError = true
                        store.toast(CheinCopy(zh: "暂停的原因、影响范围、替代方案和通知策略都要选一项或写几句", en: "Pick or write something for the reason, impact, alternative and notification").text(lang), haptic: .warning)
                        return
                    }
                    ask(.pause, console,
                        message: CheinCopy(zh: "暂停后玩家侧显示活动已暂停，通知策略记为待执行。暂停期间不能报名、到达证据不计入、承接方不能变更履约；原定结束时间不变。填写的通知策略不会自动群发，状态记为「待执行」，需要按策略另行通知。",
                                           en: "Players see the event as paused and the notification plan is marked pending. While paused: no sign-ups, arrival evidence doesn't count, partners can't change fulfilment; the end time stays. The plan isn't sent automatically — notify per the plan yourself."))
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 4)
            }
        }
    }

    private func resumeCard(_ console: L11OrganizerConsole) -> some View {
        VStack(spacing: CheinRadius.s) {
            L11OpsCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text(CheinCopy(zh: "风险处理说明", en: "Risk handling note").text(lang)).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinPaper.ink)
                    CheinTextField(CheinCopy(zh: "说明暂停原因已如何处理", en: "How the pause reason was handled").text(lang),
                                   text: $resumeNote, limit: 200, multiline: true)
                }
                .padding(CheinSpace.side)
            }
            .disabled(locked)
            if let hint = L11OrganizerCopy.hint(.resume, console) {
                Text(hint.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinPaper.ink3).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, CheinSpace.side)
            }
            CheinButton(CheinCopy(zh: "恢复活动", en: "Resume event").text(lang), enabled: console.allowed.contains(.resume) && !locked) {
                guard !resumeNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    store.toast(CheinCopy(zh: "恢复必须填写风险处理说明", en: "Resuming needs a risk handling note").text(lang), haptic: .warning)
                    return
                }
                ask(.resume, console,
                    message: CheinCopy(zh: "平台会先重新做发布检查，不通过会拒绝恢复并给出原因。恢复后活动按当前时间回到对应阶段。如果活动已过结束时间，会转入待结算而不是恢复运行。",
                                       en: "The platform re-runs the publish check first and refuses with a reason if it fails. The event returns to the stage for the current time; past its end it moves to pending results instead."))
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func recoveryCard(_ pending: L11OrganizerPending) -> some View {
        L11OpsCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(L11OrganizerCopy.name(pending.action).text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinPaper.ink)
                Text(CheinCopy(zh: "结果待确认，填写的内容已保留", en: "Not confirmed yet. Your input is saved.").text(lang))
                    .font(.chein(.subhead)).foregroundStyle(CheinPaper.ink2).fixedSize(horizontal: false, vertical: true)
                Button(CheinCopy(zh: "复制编号", en: "Copy reference number").text(lang)) {
                    #if canImport(UIKit)
                    UIPasteboard.general.string = pending.requestID
                    #endif
                    store.toast(CheinCopy(zh: "编号已复制", en: "Reference number copied").text(lang))
                }
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinPaper.coral)
                .frame(minHeight: CheinHit.minimum)
                CheinButton(CheinCopy(zh: "查询结果", en: "Check the result").text(lang), kind: .secondary, enabled: !recovering, haptic: .light) {
                    recover(.query)
                }
                CheinButton(CheinCopy(zh: "重新提交", en: "Submit again").text(lang), kind: .secondary, enabled: !recovering, haptic: .light) {
                    recover(.retry)
                }
                CheinButton(CheinCopy(zh: "取消请求", en: "Cancel request").text(lang), kind: .secondary, enabled: !recovering, haptic: .warning) {
                    recover(.cancel)
                }
                Text(CheinCopy(zh: "重新提交会按原输入再发一次同一请求；取消只针对尚未执行的请求，已生效的内容不会撤销", en: "Submit again sends the same request with the same input; cancel only stops a request that hasn't run. Changes already made are not undone").text(lang))
                    .font(.chein(.footnote)).foregroundStyle(CheinPaper.ink3).fixedSize(horizontal: false, vertical: true)
            }
            .padding(CheinSpace.side)
        }
    }

    // MARK: 联络与签到

    private var attendCard: some View {
        L11OpsCard {
            VStack(alignment: .leading, spacing: 8) {
                if let attendance {
                    L11KVRow(title: CheinCopy(zh: "主办值班", en: "On duty").text(lang),
                             value: attendance.duty.text(lang) + (attendance.dutyWindow.map { "\n" + window($0) } ?? ""))
                    L11KVRow(title: CheinCopy(zh: "签到窗口", en: "Window").text(lang),
                             value: attendance.checkinWindow.map { window($0) + CheinCopy(zh: "（北京时间）", en: " (Beijing time)").text(lang) }
                                ?? CheinCopy(zh: "尚未配置", en: "Not set").text(lang))
                    if !attendance.meetingName.isEmpty || !attendance.meetingAddress.isEmpty {
                        L11KVRow(title: CheinCopy(zh: "集合点", en: "Meeting point").text(lang),
                                 value: [attendance.meetingName, attendance.meetingAddress].filter { !$0.isEmpty }.joined(separator: " · "))
                    }
                    if !attendance.phone.isEmpty {
                        L11KVRow(title: CheinCopy(zh: "值班电话", en: "Duty phone").text(lang), value: attendance.phone) { call(attendance.phone) }
                    }
                    if !attendance.backupPhone.isEmpty {
                        L11KVRow(title: CheinCopy(zh: "备用电话", en: "Backup phone").text(lang), value: attendance.backupPhone) {
                            call(attendance.backupPhone)
                        }
                    }
                    Text(CheinCopy(zh: "拨号不代表已接听或救援已受理；不上传你的位置。保险不是参与必要条件。", en: "Dialling doesn't mean answered or rescue accepted; your location isn't uploaded. Insurance isn't required to take part.").text(lang))
                        .font(.chein(.footnote)).foregroundStyle(CheinPaper.ink3).fixedSize(horizontal: false, vertical: true)
                    configForm
                    CheinTextField(CheinCopy(zh: "完整签到码（不是号码布）", en: "Full check-in code (not the bib)").text(lang), text: $code,
                                   keyboard: .capitals, submitLabel: .done)
                        .disabled(attendBusy)
                    // MP event-attendance wxml:22: the scan button beside 核验到场签到; at the largest text the two stack.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: CheinRadius.s) { attendButtons }
                        VStack(spacing: CheinRadius.s) { attendButtons }
                    }
                    if let notice {
                        Text(notice.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinPaper.ink2).fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                } else if attendanceFailed {
                    L11OpsBanner(title: CheinCopy(zh: "联系及签到信息读取失败，请重试", en: "Couldn't load contacts and check-in"), retry: { Task { await loadAttendance() } })
                } else {
                    ProgressView().frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
            }
            .padding(CheinSpace.side)
        }
    }

    /// A Beijing-time window comes as `start 至 end` (App/CheinDataLiveRegistry.swift); the English page reads `start to end`.
    private func window(_ text: String) -> String {
        guard lang == .en else { return text }
        let joined = text.replacingOccurrences(of: " 至 ", with: " to ")
        return joined.hasSuffix(" to ") ? String(joined.dropLast(4)) : joined
    }

    /// MP event-attendance organizer form: the twelve fields, the public confirmation, one save.
    @ViewBuilder private var configForm: some View {
        ForEach(L11OrganizerRule.attendanceFields.indices, id: \.self) { index in
            let field = L11OrganizerRule.attendanceFields[index]
            CheinTextField(lang == .en ? field.en : field.zh,
                           text: Binding(get: { form[field.key] ?? "" }, set: { form[field.key] = $0; notice = nil }),
                           keyboard: Self.keyboard(field.key))
                .disabled(attendBusy || configOpen)
        }
        Toggle(isOn: $publicConfirmed) {
            Text(CheinCopy(zh: "我已确认以上岗位电话可公开，并负责其有效性", en: "I confirm these duty phones may be public and are valid").text(lang))
                .font(.chein(.footnote)).foregroundStyle(CheinPaper.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .tint(CheinPaper.jade)
        .disabled(attendBusy || configOpen)
        CheinButton((configOpen ? CheinCopy(zh: "按原输入重新保存", en: "Save again with the same input") : CheinCopy(zh: "保存联系与签到配置", en: "Save contacts and check-in")).text(lang),
                    kind: .secondary, enabled: !attendBusy, haptic: .light) { askSave() }
    }

    private static func keyboard(_ key: String) -> CheinFieldKeyboard {
        if key == "phone" || key == "backupPhone" { return .phone }
        if key == "latitude" || key == "longitude" { return .decimal }
        return .text
    }

    // MARK: Actions

    @MainActor private func load() async {
        guard let eventID, !reading else { return }
        reading = console != nil
        if console == nil { phase = "loading" }
        let read = await data.load(eventID: eventID)
        reading = false
        switch read {
        case .loaded(let value, let open):
            console = value
            pending = open
            phase = "ready"
            if attendance == nil { await loadAttendance() }
        case .signedOut:
            console = nil; phase = "signed-out"
        case .denied(let sentence):
            console = nil; denied = sentence; phase = "denied"
        case .failed(let changed):
            if changed || console == nil {
                console = nil; accountChanged = changed; phase = "error"
            } else {
                // MP: a later read that fails keeps the snapshot and says so.
                store.toast(CheinCopy(zh: "没读到平台最新记录，请稍后下拉刷新", en: "Couldn't read the latest record. Pull to refresh later.").text(lang), haptic: .warning)
            }
        }
    }

    @MainActor private func loadAttendance() async {
        guard let eventID else { return }
        attendanceFailed = false
        switch await data.attendance(eventID: eventID) {
        case .loaded(let value):
            attendance = value
            if !showOpenSave(eventID) {
                configOpen = false
                form = value.fields
                publicConfirmed = value.publicConfirmed
            }
        case .signedOut:
            phase = "signed-out"
        case .noAccess, .failed:
            if attendance == nil { attendanceFailed = true }
        }
    }

    /// An unconfirmed save, also one from an earlier visit: the form shows what was sent and offers only 按原输入重新保存.
    @MainActor private func showOpenSave(_ eventID: Int) -> Bool {
        guard let open = data.openSave(eventID: eventID) else { return false }
        form = open.fields
        publicConfirmed = open.publicConfirmed
        configOpen = true
        return true
    }

    private func ask(_ action: L11OrganizerAction, _ console: L11OrganizerConsole, message: CheinCopy) {
        guard !locked, console.allowed.contains(action) else { return }
        let name = console.title.isEmpty ? CheinCopy(zh: "未命名官方活动", en: "Untitled official event").text(lang) : console.title
        let verb = L11OrganizerCopy.name(action)
        confirm = L11Confirm(
            title: CheinCopy(zh: verb.zh.replacingOccurrences(of: "活动", with: "") + "「" + name + "」？",
                             en: verb.en.replacingOccurrences(of: " event", with: "") + " “" + name + "”?"),
            message: message,
            action: verb,
            destructive: action == .pause
        ) { run(action) }
    }

    private func run(_ action: L11OrganizerAction) {
        guard let eventID, !locked else { return }
        busy = action
        banner = nil
        Task { @MainActor in
            let result = await data.command(eventID: eventID, action, picks: picks, extras: extras, resumeNote: resumeNote)
            busy = nil
            await settle(result, action: action)
        }
    }

    private func recover(_ mode: L11OrganizerRecovery) {
        guard let eventID, let open = pending, !recovering, busy == nil else { return }
        recovering = true
        banner = nil
        Task { @MainActor in
            let result = await data.recover(eventID: eventID, mode)
            recovering = false
            if result == .unconfirmed {
                store.toast(CheinCopy(zh: "结果仍待确认，请稍后再查", en: "Still not confirmed. Check again later.").text(lang), haptic: .warning)
            }
            await settle(result, action: open.action)
        }
    }

    @MainActor private func settle(_ result: L11OrganizerResult, action: L11OrganizerAction) async {
        switch result {
        case .applied(_, let seen):
            banner = seen ? .applied(action) : .notSeen(action)
            store.toast(L11OrganizerCopy.done(action).text(lang), haptic: .success)
            if action == .pause { picks = [:]; extras = [:] }
            if action == .resume { resumeNote = "" }
        case .refused(let sentence):
            banner = .refused(sentence)
        case .cancelled:
            banner = .cancelled
        case .unconfirmed:
            break
        case .signedOut:
            phase = "signed-out"
            return
        case .notSent:
            store.toast(CheinCopy(zh: "未发送，请重试", en: "Not sent. Try again.").text(lang), haptic: .warning)
        }
        await load()
    }

    private func askSave() {
        guard !attendBusy else { return }
        if !configOpen, let problem = L11OrganizerRule.attendanceProblem(form, publicConfirmed: publicConfirmed) {
            notice = CheinCopy(zh: problem.zh, en: problem.en)
            return
        }
        confirm = L11Confirm(title: CheinCopy(zh: "确认操作", en: "Confirm"),
                             message: CheinCopy(zh: "保存并公开本场值班电话、岗位、时段和集合点；不会发送通知。",
                                                en: "Saves and publishes this event's duty phones, roles, hours and meeting point. No notice is sent."),
                             action: CheinCopy(zh: "保存", en: "Save")) { attend(save: true) }
    }

    @ViewBuilder private var attendButtons: some View {
        CheinButton(L11CodeScanner.title.text(lang), kind: .secondary, enabled: !attendBusy, haptic: .light) {
            startScan()
        }
        CheinButton(CheinCopy(zh: "核验到场签到", en: "Verify check-in").text(lang), kind: .secondary, enabled: !attendBusy, haptic: .light) {
            askVerify()
        }
    }

    /// MP event-attendance `scan` (index.js:165-168): never while a command is open; without a camera scanner the field
    /// stays for typing.
    private func startScan() {
        guard !attendBusy, !scanning else { return }
        Task { @MainActor in
            let ready: Bool = await L11CodeScanner.askReady()
            guard !attendBusy, !scanning else { return }
            if ready { scanning = true } else { notice = L11CodeScanner.missedLine }
        }
    }

    /// The scanned text fills the field as it is; nothing is sent until 核验到场签到 is tapped and confirmed.
    private func scanned(_ text: String) {
        scanning = false
        guard !attendBusy else { return }
        code = text
        notice = L11CodeScanner.checkLine
    }

    private func askVerify() {
        guard !attendBusy else { return }
        guard L11OrganizerRule.isFullCode(code) else {
            notice = CheinCopy(zh: "请使用完整的本场签到码，不是号码布或核销码", en: "Use this event's full check-in code, not the bib or redemption code")
            return
        }
        confirm = L11Confirm(title: CheinCopy(zh: "确认操作", en: "Confirm"),
                             message: CheinCopy(zh: "核验到场签到，不核销任何权益。", en: "Verifies the check-in. No benefit is redeemed."),
                             action: CheinCopy(zh: "核验", en: "Verify")) { attend(save: false) }
    }

    private func attend(save: Bool) {
        guard let eventID, !attendBusy else { return }
        attendBusy = true
        notice = nil
        let fields = form
        let confirmed = publicConfirmed
        let version = attendance?.configVersion
        let typed = code
        Task { @MainActor in
            let result: L11OrganizerResult
            if save {
                result = await data.saveAttendance(eventID: eventID, fields: fields, publicConfirmed: confirmed, configVersion: version)
            } else {
                result = await data.verify(eventID: eventID, code: typed)
            }
            attendBusy = false
            switch result {
            case .applied:
                if save { configOpen = false } else { code = "" }
                notice = save ? CheinCopy(zh: "已保存联系与签到配置", en: "Contacts and check-in saved")
                    : CheinCopy(zh: "到场签到已核验", en: "Check-in verified")
                store.toast(notice?.text(lang) ?? "", haptic: .success)
                if save { await loadAttendance() }
            case .refused(let sentence):
                if save { configOpen = false }
                let line = L11ServerSentence.shown(sentence, lang, zh: "操作未完成", en: "The action wasn't completed")
                notice = CheinCopy(zh: line, en: line)
            case .cancelled:
                if save { configOpen = false }
                notice = CheinCopy(zh: "请求已取消", en: "Request canceled")
            case .unconfirmed:
                if save, !showOpenSave(eventID) { configOpen = true }
                notice = CheinCopy(zh: "结果待确认，再点一次会按原输入查询这次请求", en: "Not confirmed yet. Tap again to check this same request.")
            case .signedOut:
                phase = "signed-out"
            case .notSent:
                notice = CheinCopy(zh: "请检查填写内容后再试", en: "Check your input and try again")
            }
        }
    }

    /// MP organizer `contact`: open the dialler; the platform can't tell whether anyone answered.
    private func call(_ phone: String) {
        let digits = phone.filter { $0.isNumber || $0 == "+" }
        guard !digits.isEmpty, let url = URL(string: "tel:" + digits) else { return }
        notice = CheinCopy(zh: "正在打开拨号；平台无法判断接听或救援是否受理。无人接听可重拨或联系备用岗位；紧急情况请按现场情况拨打110/120。",
                           en: "Opening the dialler. The platform can't tell whether anyone answers. If no one does, call again or try the backup; in an emergency call 110/120.")
        openURL(url) { accepted in
            if !accepted {
                notice = CheinCopy(zh: "拨号未完成。可重试或联系备用岗位；平台未受理救援请求。", en: "The call didn't start. Try again or call the backup. The platform hasn't taken a rescue request.")
            }
        }
    }
}

// MARK: - 扫描候选码

/// The system code scanner (VisionKit) for the organizer's check-in field. `isReady` is false without a camera scanner
/// (simulator, older iPhones) or without camera access.
enum L11CodeScanner {
    @MainActor static var isReady: Bool {
        #if canImport(VisionKit) && os(iOS)
        return DataScannerViewController.isSupported && DataScannerViewController.isAvailable
        #else
        return false
        #endif
    }

    /// Asks the system for the camera the first time (never at launch), then whether the scanner can run.
    @MainActor static func askReady() async -> Bool {
        #if canImport(VisionKit) && canImport(AVFoundation) && os(iOS)
        guard DataScannerViewController.isSupported else { return false }
        if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
            guard await AVCaptureDevice.requestAccess(for: .video) else { return false }
        }
        #endif
        return isReady
    }

    /// MP event-attendance wxml:22.
    static let title = CheinCopy(zh: "扫描候选码", en: "Scan a code")
    /// MP index.js:167 success line.
    static let checkLine = CheinCopy(zh: "请核对候选码后点击核验", en: "Check the code, then tap Verify")
    /// MP index.js:167 fail line.
    static let missedLine = CheinCopy(zh: "未取得签到码，可手动输入后核验", en: "No code was read. Type it in, then verify.")
}

#if canImport(VisionKit) && os(iOS)
struct L11CodeScannerView: UIViewControllerRepresentable {
    let onCode: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let controller = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {
        guard !context.coordinator.started else { return }
        context.coordinator.started = true
        try? controller.startScanning()
    }

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.stopScanning()
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        var started = false
        private var delivered = false
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !delivered else { return }
            for item in addedItems {
                if case .barcode(let code) = item, let value = code.payloadStringValue, !value.isEmpty {
                    delivered = true
                    onCode(value)
                    return
                }
            }
        }
    }
}
#endif

/// Full-screen scanner with 关闭 leading; one code closes it.
struct L11CodeScanCover: View {
    let lang: CheinLang
    let onCode: (String) -> Void
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            Group {
                #if canImport(VisionKit) && os(iOS)
                L11CodeScannerView(onCode: onCode).ignoresSafeArea()
                #else
                CheinPaper.ground
                #endif
            }
            .navigationTitle(L11CodeScanner.title.text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(CheinCopy(zh: "关闭", en: "Close").text(lang)) { onClose() }.foregroundStyle(CheinPaper.ink)
                }
            }
        }
    }
}
