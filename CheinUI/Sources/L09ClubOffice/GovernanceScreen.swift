import CheinRoute
import CheinDesign
import Foundation
import SwiftUI

struct GovernanceScreen: View {
    private struct Member: Identifiable {
        let id: Int
        let name: CheinCopy
        /// `B.members[].avatar` — 老陈 has none and shows his initial.
        var avatar: String = ""
    }

    private struct Ban: Identifiable {
        let id: Int
        var name: CheinCopy
        let source: CheinCopy
        let at: CheinCopy
        var exp: CheinCopy
        var status: String
        var canUnban: Bool
        var platform: Bool
        var note: CheinCopy?
        /// Live: the unban review's version anchor (an ACTIVE CLUB ban only).
        var version: Int? = nil
    }

    private struct Ticket: Identifiable {
        let id: String
        let type: CheinCopy
        let reason: String
        let reasonEn: String
        let at: CheinCopy
        var status: String
        var decision: CheinCopy?
    }

    private enum ActiveSheet: String, Identifiable {
        case member, transfer, duration, ban, unban, transferReason, report, appeal
        var id: String { rawValue }
        var isForm: Bool { ![.member, .transfer, .duration].contains(self) }
    }

    private enum PendingKind: Equatable {
        case ban, unban, transfer, report, appeal
    }

    private let durations: [CheinCopy] = [
        CheinCopy(zh: "7 天", en: "7 days"),
        CheinCopy(zh: "30 天", en: "30 days"),
        CheinCopy(zh: "90 天", en: "90 days")
    ]
    private let banEnds = [
        CheinCopy(zh: "至 12月18日", en: "until Dec 18"),
        CheinCopy(zh: "至 1月10日", en: "until Jan 10"),
        CheinCopy(zh: "至 3月11日", en: "until Mar 11")
    ]

    @State private var mode: String
    /// The sub-view this page was pushed for (成员举报 / 封禁申诉 are their own pages, so back and the edge swipe
    /// return to 成员治理).
    private let entry: String
    @State private var members: [Member]
    @State private var bans: [Ban]
    @State private var cases: [Ticket]
    @State private var member = -1
    @State private var duration = 1
    @State private var transferTo = -1
    @State private var unbanID: Int?
    /// List pickers (member / transfer / duration) are C sheets.
    @State private var pick: ActiveSheet?
    /// Prompt sheets hold a textarea, so they are D sheets (prototype `openSheet` formy rule).
    @State private var form: ActiveSheet?
    @State private var pickTick = 0
    @State private var draft = ""
    @State private var pendingKind: PendingKind?
    @State private var pendingText = ""
    /// A ban, unban or appeal without a clear answer, and 查看结果 reading it.
    @State private var unconfirmed: L09GovernanceWrite?
    @State private var checking = false
    /// Live (`L09GovernanceData` registered): the last read, the club it was read for, and a reload counter.
    @State private var snapshot: L09GovernanceSnapshot?
    @State private var liveClubID: Int?
    @State private var liveRun = 0
    @State private var signingIn = false
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang
    @Environment(\.officeParams) private var params
    @Environment(\.dynamicTypeSize) private var typeSize

    @MainActor private var live: L09GovernanceData? { L09GovernanceLiveMap.data }

    /// Live pages never flash the sample records before the first read lands.
    @MainActor private var shownMode: String {
        if live != nil, snapshot == nil, ["normal", "report", "appeal", "appeal-none"].contains(mode) { return "loading" }
        return mode
    }

    init(state: String) {
        _mode = State(initialValue: state)
        entry = state
        _members = State(initialValue: [
            Member(id: 11, name: CheinCopy(zh: "林夏", en: "Lin Xia"), avatar: OfficeAvatar.all[0]),
            Member(id: 12, name: CheinCopy(zh: "阿柚", en: "A-You"), avatar: OfficeAvatar.all[1]),
            Member(id: 13, name: CheinCopy(zh: "周一一", en: "Mon Mon"), avatar: OfficeAvatar.all[2]),
            Member(id: 14, name: CheinCopy(zh: "Momo", en: "Momo"), avatar: OfficeAvatar.all[3]),
            Member(id: 15, name: CheinCopy(zh: "老陈", en: "Lao Chen"))
        ])
        _bans = State(initialValue: [
            Ban(id: 1, name: CheinCopy(zh: "夜猫子", en: "Night owl"), source: CheinCopy(zh: "俱乐部治理", en: "Club governance"), at: CheinCopy(zh: "11月20日", en: "Nov 20"), exp: CheinCopy(zh: "至 12月20日", en: "until Dec 20"), status: "active", canUnban: true, platform: false, note: nil),
            Ban(id: 2, name: CheinCopy(zh: "不准时的人", en: "The one who's never on time"), source: CheinCopy(zh: "平台治理", en: "Platform governance"), at: CheinCopy(zh: "10月02日", en: "Oct 2"), exp: CheinCopy(zh: "平台永久封禁", en: "Permanently banned by the platform"), status: "active", canUnban: false, platform: true, note: nil),
            Ban(id: 3, name: CheinCopy(zh: "小番茄", en: "Little Tomato"), source: CheinCopy(zh: "俱乐部治理", en: "Club governance"), at: CheinCopy(zh: "9月11日", en: "Sep 11"), exp: CheinCopy(zh: "至 10月11日", en: "until Oct 11"), status: "lifted", canUnban: false, platform: false, note: CheinCopy(zh: "已当面道歉，同意解封", en: "Apologized in person; agreed to unban"))
        ])
        _cases = State(initialValue: [
            Ticket(id: "c1", type: CheinCopy(zh: "成员举报", en: "Report member"), reason: "活动现场多次辱骂其他队员，有群聊截图。", reasonEn: "Repeatedly insulted other teammates at the event. Group chat screenshots available.", at: CheinCopy(zh: "12月02日", en: "Dec 2"), status: "pending", decision: nil),
            Ticket(id: "c2", type: CheinCopy(zh: "封禁申诉", en: "Ban appeal"), reason: "封禁期间未有违规，希望提前解封。", reasonEn: "No violations during the ban; hoping for an early unban.", at: CheinCopy(zh: "11月18日", en: "Nov 18"), status: "rejected", decision: CheinCopy(zh: "证据不足，维持原封禁", en: "Not enough evidence; the ban stands"))
        ])
    }

    private var pageTitle: CheinCopy {
        switch mode {
        case "report": CheinCopy(zh: "成员举报", en: "Report member")
        case "appeal", "appeal-none": CheinCopy(zh: "封禁申诉", en: "Ban appeal")
        default: CheinCopy(zh: "成员治理", en: "Member governance")
        }
    }

    private var owner: Bool { mode != "admin" }

    var body: some View {
        OfficePage(title: pageTitle, onRefresh: refreshAction) {
            switch shownMode {
            case "signed-out":
                L09SignedOutStatus(
                    detail: CheinCopy(zh: "登录后管理俱乐部成员", en: "Sign in to manage club members"),
                    onSignIn: { signingIn = true }
                )
            case "loading":
                OfficeLoading(label: CheinCopy(zh: "正在加载治理记录", en: "Loading moderation records"))
            case "missing-param":
                OfficeStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back"), primary: false, action: { office.back() })
            case "no-permission":
                OfficeStatus(symbol: "lock", title: CheinCopy(zh: "仅主理人与管理员可用", en: "Hosts and admins only"), detail: CheinCopy(zh: "这个页面只对成员开放", en: "This page is open to members only"), actionTitle: CheinCopy(zh: "返回", en: "Back"), action: { office.back() })
            case "error":
                OfficeStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "治理功能暂时不可用", en: "Moderation is temporarily unavailable"), detail: CheinCopy(zh: "治理权限暂时不可用", en: "Moderation permissions are temporarily unavailable"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), action: { reload() })
            case "offline":
                VStack(alignment: .leading, spacing: 0) {
                    // Live keeps no cached records, so the cached-content line is the review host's only.
                    if live == nil {
                        OfficeBanner(copy: CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "No connection; showing content cached last time"))
                    }
                    OfficeStatus(symbol: "wifi.slash", title: CheinCopy(zh: "网络连接失败", en: "Network connection failed"), detail: CheinCopy(zh: "网络没有连上", en: "Couldn’t connect to the network"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), action: { reload() })
                }
            case "empty":
                OfficeStatus(symbol: "person.2", title: CheinCopy(zh: "暂无可治理成员", en: "No members to moderate"))
            case "report":
                reportBody
            case "appeal", "appeal-none":
                appealBody
            default:
                manageBody
            }
        }
        .clubSheet(item: shownSheet, kind: { $0.isForm ? .tall : .medium }) { sheetBody($0) }
        .cheinHaptic(.selection, trigger: pickTick)
        .task(id: liveRun) { await loadLive() }
        .officeSheet(isPresented: $signingIn, kind: .tall, onDismiss: { liveRun += 1 }) {
            if let officeData = L09Live.data {
                officeData.l09SignInView()
            }
        }
        .task(id: checking) {
            guard checking else { return }
            guard let write = unconfirmed, let live, let clubID = liveClubID else {
                checking = false
                return
            }
            let settled: Bool = await live.l09GovernanceCheck(write, clubID: clubID)
            checking = false
            guard settled else { return }
            unconfirmed = nil
            liveRun += 1
        }
        .task(id: pendingKind) {
            guard let kind = pendingKind else { return }
            let text = pendingText
            if let live, let clubID = liveClubID {
                await sendLive(kind, text: text, data: live, clubID: clubID)
                pendingKind = nil
                return
            }
            // Hosted without a club to write to: never fake the write locally.
            guard CheinData.samplesAllowed else {
                office.report(CheinCopy(zh: "此功能暂不可用", en: "This feature is currently unavailable"), .warning)
                pendingKind = nil
                return
            }
            try? await Task.sleep(nanoseconds: OfficeWait.settle)
            guard !Task.isCancelled else { return }
            switch kind {
            case .ban: commitBan(text)
            case .unban: commitUnban(text)
            case .transfer: commitTransfer()
            case .report: commitCase(text, appeal: false)
            case .appeal: commitCase(text, appeal: true)
            }
            pendingKind = nil
        }
    }

    /// 未确认 with 查看结果 after a ban, unban or appeal without a clear answer.
    @ViewBuilder private var unconfirmedNote: some View {
        if unconfirmed != nil {
            OfficeInlineError(
                title: CheinCopy(zh: "未确认", en: "Not confirmed"),
                actionTitle: CheinCopy(zh: "查看结果", en: "Check result"),
                busy: checking,
                action: { checking = true }
            )
        }
    }

    private var manageBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            unconfirmedNote
            OfficeSection(CheinCopy(zh: "治理记录", en: "Moderation records"))
            if bans.isEmpty {
                emptyCard(CheinCopy(zh: "暂无治理记录", en: "No moderation records"))
            } else {
                OfficeCard {
                    ForEach(Array(bans.enumerated()), id: \.element.id) { index, ban in
                        if index > 0 { L09GovernanceHairline() }
                        banRow(ban)
                            .l09GovernanceRise()
                    }
                }
            }

            if opens("ban") || (owner && opens("transfer")) {
            OfficeSection(CheinCopy(zh: "对成员执行", en: "Apply to members"))
            OfficeCard {
                let chosen = members.indices.contains(member) ? members[member] : nil
                if opens("ban") {
                L09GovernanceRow(
                    title: CheinCopy(zh: "选择成员", en: "Choose members"),
                    value: chosen?.name ?? CheinCopy(zh: "未选择", en: "Not selected")
                ) { pick = .member }
                L09GovernanceHairline()
                L09GovernanceRow(
                    title: CheinCopy(zh: "选择期限", en: "Choose a duration"),
                    value: durations[duration]
                ) { pick = .duration }
                L09GovernanceHairline()
                L09GovernanceRow(
                    title: CheinCopy(zh: "封禁原因", en: "Ban reason"),
                    value: CheinCopy(zh: "填写原因并封禁", en: "Enter reason and ban"),
                    valueColor: CheinColor.destructive,
                    chevron: false,
                    dimmed: chosen == nil
                ) {
                    if chosen == nil {
                        office.report(CheinCopy(zh: "先选择一位成员", en: "Select a member first"), .warning)
                    } else {
                        draft = ""
                        form = .ban
                    }
                }
                .accessibilityHint(chosen == nil ? Text(CheinCopy(zh: "先选择一位成员", en: "Select a member first").text(lang)) : Text(""))
                }
                if owner && opens("transfer") {
                    if opens("ban") { L09GovernanceHairline() }
                    L09GovernanceRow(
                        title: CheinCopy(zh: "转让主理人", en: "Transfer club host"),
                        value: CheinCopy(zh: "选择成员", en: "Choose members"),
                        valueColor: CheinColor.warning,
                        chevron: false
                    ) { pick = .transfer }
                    .transition(.opacity)
                }
            }
            }

            if opens("report") || opens("appeal") {
            OfficeSection(CheinCopy(zh: "平台", en: "Platform"))
            OfficeCard {
                if opens("report") {
                    L09GovernanceRow(title: CheinCopy(zh: "向平台举报成员", en: "Report member to platform")) {
                        office.open("club-governance?state=report")
                    }
                }
                if opens("report") && opens("appeal") { L09GovernanceHairline() }
                if opens("appeal") {
                    L09GovernanceRow(title: CheinCopy(zh: "对封禁提出申诉", en: "Appeal the ban")) {
                        let next: String = (snapshot != nil && snapshot?.activeBan == nil) ? "appeal-none" : "appeal"
                        office.open("club-governance?state=\(next)")
                    }
                }
            }
            }
        }
    }

    /// Live: whether this build may send the write (`L09GovernanceSnapshot.writable`); the review host shows every row.
    private func opens(_ key: String) -> Bool {
        guard let writable = snapshot?.writable else { return true }
        if key == "report", snapshot?.canReport == false { return false }
        return writable.contains(key)
    }

    /// The record row (`club-ops2.js` bans): 40 pt mark, name (16 medium), one ellipsed fact line (14 faint) and the
    /// unban note; on the right the `.clubs-b-badge` (7 pt dot + 13 pt word) and 解封 under it.
    private func banRow(_ ban: Ban) -> some View {
        let active = ban.status == "active"
        // At accessibility sizes the status and 解封 go under the text instead of squeezing it.
        let large: Bool = typeSize.isAccessibilitySize
        let layout: AnyLayout = large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CheinRadius.s + 2))
        let lines: Int? = large ? nil : 1
        return layout {
            OfficeMark(name: ban.name.zh, diameter: 40)
                .padding(.top, CheinRadius.s)
            VStack(alignment: .leading, spacing: 3) {
                Text(ban.name.text(lang))
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(lines)
                Text(banLine(ban).text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textTertiary)
                    .lineLimit(lines)
                if let note = ban.note {
                    Text(noteLine(note).text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textTertiary)
                        .lineLimit(lines)
                        .transition(.opacity)
                }
            }
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: CheinRadius.xs * 3 / 4) {
                HStack(spacing: CheinRadius.xs * 3 / 4) {
                    Circle()
                        .fill(active ? CheinColor.destructive : CheinColor.textTertiary)
                        .frame(width: 7, height: 7)
                    Text(statusCopy(ban.status).text(lang))
                        .font(.chein(.footnote, weight: .medium))
                        .foregroundStyle(CheinColor.textSecondary)
                        .lineLimit(1)
                        .contentTransition(.opacity)
                }
                .fixedSize()
                if active, ban.canUnban, opens("unban") {
                    Button {
                        pickTick += 1
                        unbanID = ban.id
                        draft = ""
                        form = .unban
                    } label: {
                        OfficeText(copy: CheinCopy(zh: "解封", en: "Unban"), style: .subhead, weight: .semibold)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .topTrailing)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(OfficePressStyle())
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
            .padding(.top, CheinRadius.s)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func emptyCard(_ copy: CheinCopy) -> some View {
        OfficeCard {
            OfficeText(copy: copy, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                .frame(maxWidth: .infinity)
                .padding(CheinSpace.side + CheinSpace.xsSpace / 2)
        }
    }

    /// Pickers (C) and prompt forms (D) share one native sheet, so 转让 → 转让原因 swaps instead of stacking.
    private var shownSheet: Binding<ActiveSheet?> {
        Binding(get: { form ?? pick }, set: { if $0 == nil { closeSheets() } })
    }

    private func closeSheets() {
        pick = nil
        form = nil
    }

    private var reportBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            OfficeSection(CheinCopy(zh: "举报对象", en: "Reported member"))
            OfficeCard {
                L09GovernanceRow(
                    title: CheinCopy(zh: "举报目标", en: "Report target"),
                    subtitle: reportTarget
                ) { pick = .member }
            }
            if opens("report") {
                CheinButton(CheinCopy(zh: "填写事实并提交平台", en: "Fill in the facts and submit to the platform").text(lang)) {
                    draft = ""
                    form = .report
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.sectionTop)
            }
            casesBlock
        }
    }

    private var appealBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            unconfirmedNote
            OfficeSection(CheinCopy(zh: "当前封禁", en: "Current ban"))
            if mode == "appeal-none" {
                OfficeCard {
                    VStack(spacing: CheinSpace.xsSpace / 2) {
                        OfficeText(copy: CheinCopy(zh: "没有可申诉的封禁", en: "No ban to appeal"), style: .footnote, weight: .semibold, alignment: .center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(CheinSpace.side + CheinSpace.xsSpace / 2)
                }
            } else {
                OfficeCard {
                    // The prototype's row: the ban reason, then source · dates, and 封禁中.
                    HStack(alignment: .center, spacing: CheinRadius.s) {
                        VStack(alignment: .leading, spacing: CheinSpace.xsSpace / 4) {
                            OfficeText(copy: appealReason, style: .body, weight: .medium)
                            OfficeText(copy: appealLine, style: .footnote, color: CheinColor.textTertiary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        L09Dot(tone: CheinColor.destructive, word: CheinCopy(zh: "封禁中", en: "Banned"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinRadius.s)
                }
                .accessibilityElement(children: .combine)
                OfficeText(copy: CheinCopy(zh: "申诉通过后解封，需重新入会", en: "Unbanned once the appeal passes; you’ll need to rejoin"), style: .caption, color: CheinColor.textTertiary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.xsSpace)
                if opens("appeal") {
                    CheinButton(CheinCopy(zh: "填写理由并提交申诉", en: "Enter reason and submit appeal").text(lang)) {
                        draft = ""
                        form = .appeal
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.sectionTop)
                }
            }
            casesBlock
        }
    }

    private var casesBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            OfficeSection(CheinCopy(zh: "我的平台工单", en: "My platform tickets"))
            if cases.isEmpty {
                emptyCard(CheinCopy(zh: "暂无工单", en: "No tickets"))
            } else {
                OfficeCard {
                    ForEach(Array(cases.enumerated()), id: \.element.id) { index, item in
                        if index > 0 { L09GovernanceHairline() }
                        caseRow(item)
                            .transition(.asymmetric(
                                insertion: .opacity.combined(with: .offset(y: -CheinRadius.xs)),
                                removal: .opacity
                            ))
                    }
                }
            }
        }
    }

    /// A plain row: the ticket's type, text and status are all there is to show.
    private func caseRow(_ item: Ticket) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: CheinSpace.xsSpace / 4) {
                OfficeText(copy: item.type, style: .body, weight: .medium)
                OfficeText(copy: caseLine(item), style: .footnote, color: CheinColor.textTertiary)
            }
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(statusCopy(item.status).text(lang))
                .font(.chein(.body))
                .foregroundStyle(statusTint(item.status))
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, CheinRadius.s)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func sheetBody(_ item: ActiveSheet) -> some View {
        switch item {
        case .member:
            OfficeSheet(title: CheinCopy(zh: "选择成员", en: "Choose members"), fitsContent: true, onClose: { closeSheets() }) {
                ForEach(Array(members.enumerated()), id: \.element.id) { index, person in
                    personPick(person, selected: index == member) {
                        pickTick += 1
                        member = index
                        closeSheets()
                    }
                }
            }
        case .transfer:
            OfficeSheet(title: CheinCopy(zh: "转让主理人给…", en: "Transfer club host to…"), fitsContent: true, onClose: { closeSheets() }) {
                ForEach(Array(members.enumerated()), id: \.element.id) { index, person in
                    personPick(person, selected: index == transferTo) {
                        pickTick += 1
                        transferTo = index
                        draft = ""
                        // Prototype gvTransferPick: the picker closes (data-close), the reason sheet opens 340 ms later.
                        pick = nil
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 340_000_000)
                            guard pick == nil, form == nil else { return }
                            form = .transferReason
                        }
                    }
                }
            }
        case .duration:
            OfficeSheet(title: CheinCopy(zh: "选择期限", en: "Choose a duration"), fitsContent: true, onClose: { closeSheets() }) {
                ForEach(Array(durations.enumerated()), id: \.offset) { index, item in
                    durationRow(item.text(lang), selected: index == duration) {
                        pickTick += 1
                        duration = index
                        closeSheets()
                    }
                }
            }
        case .ban:
            prompt(
                title: CheinCopy(
                    zh: "确认封禁 \(members.indices.contains(member) ? members[member].name.zh : "")",
                    en: "Confirm ban \(members.indices.contains(member) ? members[member].name.en : "")"
                ),
                message: CheinCopy(zh: "封禁后对方立即失去成员身份与群聊入口；解封只恢复申请资格，成员身份不会自动恢复。", en: "After a ban, the member immediately loses membership and group chat access; unbanning only restores eligibility to apply, not membership."),
                placeholder: CheinCopy(zh: "填写封禁原因（必填）", en: "Enter ban reason (required)"),
                confirm: CheinCopy(zh: "确认封禁", en: "Confirm ban"),
                missing: CheinCopy(zh: "请填写封禁原因", en: "Enter a ban reason"),
                required: true,
                danger: true,
                max: 200,
                onConfirm: applyBan
            )
        case .unban:
            prompt(
                title: unbanTitle,
                message: CheinCopy(zh: "解封后对方可以重新申请加入，成员身份不会自动恢复。", en: "After unbanning, they can apply to join again. Membership is not restored automatically."),
                placeholder: CheinCopy(zh: "填写复核说明（可选）", en: "Enter review note (optional)"),
                confirm: CheinCopy(zh: "解除封禁", en: "Lift ban"),
                missing: CheinCopy(zh: "", en: ""),
                required: false,
                danger: false,
                max: 200,
                onConfirm: applyUnban
            )
        case .transferReason:
            prompt(
                title: CheinCopy(
                    zh: "转让主理人给 \(members.indices.contains(transferTo) ? members[transferTo].name.zh : "")",
                    en: "Transfer club host to \(members.indices.contains(transferTo) ? members[transferTo].name.en : "")"
                ),
                message: CheinCopy(zh: "转让后你将失去主理人权限。", en: "After transferring, you lose club host permissions."),
                placeholder: CheinCopy(zh: "填写交接原因（必填）", en: "Enter handover reason (required)"),
                confirm: CheinCopy(zh: "确认转让", en: "Confirm transfer"),
                missing: CheinCopy(zh: "请填写交接原因", en: "Enter a reason for the handover"),
                required: true,
                danger: true,
                max: 200,
                onConfirm: applyTransfer
            )
        case .report:
            prompt(
                title: CheinCopy(zh: "举报这位成员", en: "Report this member"),
                message: CheinCopy(zh: "说明可核实的具体事实，平台会在 3 个工作日内处理。", en: "Describe verifiable facts. The platform will handle it within 3 business days."),
                placeholder: CheinCopy(zh: "说明具体事实（必填）", en: "Describe the specific facts (required)"),
                confirm: CheinCopy(zh: "提交平台", en: "Submit to platform"),
                missing: CheinCopy(zh: "请填写事实说明", en: "Describe what happened"),
                required: true,
                danger: false,
                max: 500,
                onConfirm: { submitCase(appeal: false) }
            )
        case .appeal:
            prompt(
                title: CheinCopy(zh: "提交封禁申诉", en: "Submit ban appeal"),
                message: CheinCopy(zh: "申诉通过后解封，需重新入会。", en: "Unbanned once the appeal passes; you’ll need to rejoin."),
                placeholder: CheinCopy(zh: "说明申诉理由与事实（必填）", en: "Explain your appeal reason and facts (required)"),
                confirm: CheinCopy(zh: "提交平台", en: "Submit to platform"),
                missing: CheinCopy(zh: "请填写事实说明", en: "Describe what happened"),
                required: true,
                danger: false,
                max: 500,
                onConfirm: { submitCase(appeal: true) }
            )
        }
    }

    private func prompt(
        title: CheinCopy,
        message: CheinCopy,
        placeholder: CheinCopy,
        confirm: CheinCopy,
        missing: CheinCopy,
        required: Bool,
        danger: Bool,
        max: Int,
        onConfirm: @escaping () -> Void
    ) -> some View {
        let ready = !required || !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let attempt: () -> Void = {
            guard ready else {
                office.report(missing, .warning)
                return
            }
            onConfirm()
        }
        return OfficeTallSheet(title: title) {
            OfficeText(copy: message, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                .frame(maxWidth: .infinity)
            TextField(placeholder.text(lang), text: $draft, axis: .vertical)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(4...12)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.fieldHeight * 2 - CheinSpace.side * 2, alignment: .topLeading)
                .padding(.vertical, CheinRadius.s)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.primaryFill.opacity(0.08), in: CheinRadius.continuous(CheinRadius.s))
                .accessibilityLabel(Text(placeholder.text(lang)))
                .onChange(of: draft) { _, new in
                    if new.count > max { draft = String(new.prefix(max)) }
                }
        } dock: {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary) { closeSheets() }
                if danger {
                    OfficeDangerButton(title: confirm.text(lang), action: attempt)
                } else {
                    CheinButton(confirm.text(lang), action: attempt)
                }
            }
        }
        .cheinDirtyGuard(Binding(get: { !draft.isEmpty }, set: { if !$0 { draft = "" } }))
    }

    // MARK: live

    private var reportTarget: CheinCopy {
        guard snapshot != nil else { return CheinCopy(zh: "成员「夜猫子」", en: "Member “Night Owl”") }
        guard members.indices.contains(member) else { return CheinCopy(zh: "未选择", en: "Not selected") }
        return memberTitle(members[member].name)
    }

    private var appealLine: CheinCopy {
        guard let ban = snapshot?.activeBan else {
            return CheinCopy(zh: "俱乐部治理 · 11月20日 · 至 12月20日", en: "Club governance · Nov 20 · to Dec 20")
        }
        let source: CheinCopy = L09GovernanceLiveMap.source(ban.platform)
        let end: CheinCopy = L09GovernanceLiveMap.expiry(until: ban.until, platformPermanent: ban.platformPermanent)
        return CheinCopy(zh: "\(source.zh) · \(ban.bannedAt) · \(end.zh)", en: "\(source.en) · \(ban.bannedAt) · \(end.en)")
    }

    private var appealReason: CheinCopy {
        guard let snapshot else {
            return CheinCopy(zh: "活动中多次无故缺席", en: "Repeatedly absent from events without notice")
        }
        guard let reason = snapshot.activeBan?.reason, !reason.isEmpty else {
            return CheinCopy(zh: "未填写原因", en: "No reason given")
        }
        return CheinCopy(zh: reason, en: reason)
    }

    private func reload() {
        if live != nil {
            liveRun += 1
        } else {
            withAnimation(CheinMotion.push) { mode = "normal" }
        }
    }

    /// Pull to refresh for the whole life of a live page (never switched by a mode, which would rebuild the page).
    @MainActor private var refreshAction: (@MainActor () async -> Void)? {
        guard live != nil else { return nil }
        return { await loadLive() }
    }

    /// Live: signed out → the deferred sign-in; the club from `clubId` (or the single owned club); then the
    /// members / bans / cases reads. A viewer who can't govern members sees the appeal view.
    @MainActor private func loadLive() async {
        guard let live, let officeData = L09Live.data else { return }
        guard officeData.l09SignedIn else {
            mode = "signed-out"
            return
        }
        if snapshot == nil { mode = "loading" }
        let club: CheinLoad<Int> = await L09ClubResolve.clubID(params, live: officeData)
        guard !Task.isCancelled else { return }
        let clubID: Int
        switch club {
        case .loaded(let id):
            clubID = id
        case .failed(let message):
            if L09RefreshKeep.keepsPage(message, shown: snapshot != nil) {
                office.report(L09RefreshKeep.failed, .error)
                return
            }
            mode = L09ClubResolve.state(for: message)
            return
        case .loading, .empty:
            mode = "missing-param"
            return
        }
        liveClubID = clubID
        let result: CheinLoad<L09GovernanceSnapshot> = await live.l09Governance(clubID: clubID)
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let value):
            apply(value)
        case .failed(let message):
            if L09RefreshKeep.keepsPage(message, shown: snapshot != nil) {
                office.report(L09RefreshKeep.failed, .error)
                return
            }
            mode = L09ClubResolve.state(for: message)
        case .empty:
            mode = "empty"
        case .loading:
            return
        }
    }

    private func apply(_ value: L09GovernanceSnapshot) {
        let wasLoaded: Bool = snapshot != nil
        // The choices are kept by id: a read in another order, or without the chosen person, never hands 封禁 or 转让
        // to someone the owner did not choose.
        let oldIDs: [Int] = members.map { (person: Member) -> Int in person.id }
        let chosenMember: Int? = L09RefreshKeep.id(at: member, in: oldIDs)
        let chosenTransfer: Int? = L09RefreshKeep.id(at: transferTo, in: oldIDs)
        snapshot = value
        members = value.members.map { (person: L09GovMember) -> Member in
            Member(id: person.id, name: Self.nickname(person.name))
        }
        bans = value.bans.map { (row: L09GovBan) -> Ban in
            Ban(
                id: row.id,
                name: Self.nickname(row.name),
                source: L09GovernanceLiveMap.source(row.platform),
                at: L09Live.server(row.bannedAt),
                exp: L09GovernanceLiveMap.expiry(until: row.until, platformPermanent: row.platformPermanent),
                status: row.status,
                canUnban: row.status == "active" && row.unbanVersion != nil,
                platform: row.platform,
                note: row.note.map { (text: String) -> CheinCopy in L09Live.server(text) },
                version: row.unbanVersion
            )
        }
        cases = value.cases.map { (row: L09GovCase) -> Ticket in
            Ticket(
                id: String(row.id),
                type: L09GovernanceLiveMap.caseType(row.kind),
                reason: row.reason,
                reasonEn: row.reason,
                at: L09Live.server(row.submittedAt),
                status: row.status,
                decision: row.decision.map { (text: String) -> CheinCopy in L09Live.server(text) }
            )
        }
        let newIDs: [Int] = members.map { (person: Member) -> Int in person.id }
        member = L09RefreshKeep.index(of: chosenMember, in: newIDs)
        transferTo = L09RefreshKeep.index(of: chosenTransfer, in: newIDs)
        // A form for someone who left the list closes: its reason must not go to another person.
        if chosenMember != nil, member < 0, form == .ban || form == .report { form = nil }
        if chosenTransfer != nil, transferTo < 0, form == .transferReason { form = nil }
        if let unbanID, !bans.contains(where: { (row: Ban) -> Bool in row.id == unbanID && row.canUnban }) {
            self.unbanID = nil
            if form == .unban { form = nil }
        }
        let next: String
        if !value.canManage {
            next = value.activeBan == nil ? "appeal-none" : "appeal"
        } else if value.members.isEmpty && value.bans.isEmpty {
            next = "empty"
        } else {
            next = value.isOwner ? "normal" : "admin"
        }
        // A reload keeps the report / appeal sub-view the owner is on.
        if wasLoaded, mode == "report" || mode == "appeal" || mode == "appeal-none", value.canManage {
            if mode != "report" { mode = value.activeBan == nil ? "appeal-none" : "appeal" }
            return
        }
        // A page pushed for 成员举报 / 封禁申诉 opens on that sub-view once the club is read.
        if !wasLoaded, value.canManage, ["report", "appeal", "appeal-none"].contains(entry) {
            mode = entry == "report" ? "report" : (value.activeBan == nil ? "appeal-none" : "appeal")
            return
        }
        withAnimation(CheinMotion.push) { mode = next }
    }

    /// Sends one write through the app's existing review + confirm, then re-reads the club.
    @MainActor private func sendLive(_ kind: PendingKind, text: String, data: L09GovernanceData, clubID: Int) async {
        let write: L09GovernanceWrite
        switch kind {
        case .ban:
            guard members.indices.contains(member), L09GovernanceLiveMap.days.indices.contains(duration) else { return }
            write = .ban(memberID: members[member].id, days: L09GovernanceLiveMap.days[duration], reason: text)
        case .unban:
            guard let ban = bans.first(where: { (row: Ban) -> Bool in row.id == unbanID }), let version = ban.version else { return }
            write = .unban(banID: ban.id, version: version, note: text)
        case .transfer:
            guard members.indices.contains(transferTo) else { return }
            write = .transfer(memberID: members[transferTo].id, reason: text)
        case .report:
            guard members.indices.contains(member) else {
                office.report(CheinCopy(zh: "先选择一位成员", en: "Select a member first"), .warning)
                return
            }
            write = .report(memberID: members[member].id, reason: text)
        case .appeal:
            write = .appeal(reason: text)
        }
        let transferName: CheinCopy = members.indices.contains(transferTo) ? members[transferTo].name : CheinCopy(zh: "这位成员", en: "This member")
        let result: L09GovernanceWriteResult = await data.l09GovernanceSend(write, clubID: clubID)
        switch result {
        case .done:
            switch kind {
            case .ban:
                member = -1
                office.report(CheinCopy(zh: "已封禁并移出俱乐部", en: "Banned and removed from the club"), .success)
            case .unban:
                office.report(CheinCopy(zh: "已解除封禁", en: "Ban lifted"), .success)
            case .transfer:
                transferTo = -1
                office.report(transferToast(transferName), .success)
            case .report, .appeal:
                office.report(CheinCopy(zh: "已提交平台处理", en: "Submitted to the platform"), .success)
            }
            liveRun += 1
        case .unavailable:
            office.report(CheinCopy(zh: "此功能暂不可用", en: "This feature is currently unavailable"), .warning)
        case .failed(let message):
            // A server sentence in English only when it has no Chinese characters.
            let refusal: CheinCopy = CheinCopy(zh: message, en: L09EventOpsText.hasChinese(message) ? "That didn't go through" : message)
            office.report(
                message.isEmpty ? CheinCopy(zh: "没有完成，请稍后重试", en: "That didn't go through. Try again later") : refusal,
                .warning
            )
            // A refused ban, unban or appeal: the form opens again with what was typed.
            switch kind {
            case .ban: draft = text; form = .ban
            case .unban: draft = text; form = .unban
            case .appeal: draft = text; form = .appeal
            case .transfer, .report: break
            }
        case .unconfirmed:
            unconfirmed = write
        }
    }

    private func applyBan() {
        guard members.indices.contains(member) else { return }
        let reason = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !reason.isEmpty else {
            office.report(CheinCopy(zh: "请填写封禁原因", en: "Enter a ban reason"), .warning)
            return
        }
        closeSheets()
        pendingText = reason
        pendingKind = .ban
    }

    private func commitBan(_ reason: String) {
        guard members.indices.contains(member), !reason.isEmpty else { return }
        let person = members[member]
        let nextID = (bans.map(\.id).max() ?? 0) + 1
        withAnimation(CheinMotion.push) {
            bans.insert(Ban(id: nextID, name: person.name, source: CheinCopy(zh: "俱乐部治理", en: "Club governance"), at: CheinCopy(zh: "12月11日", en: "Dec 11"), exp: banEnds[duration], status: "active", canUnban: true, platform: false, note: nil), at: 0)
            members.remove(at: member)
            member = -1
        }
        office.report(CheinCopy(zh: "已封禁并移出俱乐部", en: "Banned and removed from the club"), .success)
    }

    private func applyUnban() {
        closeSheets()
        pendingText = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        pendingKind = .unban
    }

    private func commitUnban(_ note: String) {
        if let index = bans.firstIndex(where: { $0.id == unbanID }) {
            withAnimation(CheinMotion.push) {
                bans[index].status = "lifted"
                bans[index].canUnban = false
                if !note.isEmpty { bans[index].note = CheinCopy(zh: note, en: note) }
            }
        }
        office.report(CheinCopy(zh: "已解除封禁", en: "Ban lifted"), .success)
    }

    private func applyTransfer() {
        let reason = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !reason.isEmpty else {
            office.report(CheinCopy(zh: "请填写交接原因", en: "Enter a reason for the handover"), .warning)
            return
        }
        closeSheets()
        pendingText = reason
        pendingKind = .transfer
    }

    private func commitTransfer() {
        let name = members.indices.contains(transferTo) ? members[transferTo].name : CheinCopy(zh: "这位成员", en: "This member")
        withAnimation(CheinMotion.push) { mode = "admin" }
        office.report(transferToast(name), .success)
    }

    private func submitCase(appeal: Bool) {
        let reason = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !reason.isEmpty else {
            office.report(CheinCopy(zh: "请填写事实说明", en: "Describe what happened"), .warning)
            return
        }
        closeSheets()
        pendingText = reason
        pendingKind = appeal ? .appeal : .report
    }

    private func commitCase(_ reason: String, appeal: Bool) {
        guard !reason.isEmpty else { return }
        let ticket = Ticket(
            id: UUID().uuidString,
            type: appeal ? CheinCopy(zh: "封禁申诉", en: "Ban appeal") : CheinCopy(zh: "成员举报", en: "Report member"),
            reason: reason,
            reasonEn: reason,
            at: CheinCopy(zh: "12月11日", en: "Dec 11"),
            status: "pending",
            decision: nil
        )
        withAnimation(CheinMotion.push) { cases.insert(ticket, at: 0) }
        office.report(CheinCopy(zh: "已提交平台处理", en: "Submitted to the platform"), .success)
    }

    /// Prototype en mode swaps the leading 至 for "until" before translating (`b.exp.replace(/^至\s*/, 'until ')`).
    private func banLine(_ ban: Ban) -> CheinCopy {
        let platform = ban.status == "active" && ban.platform
        let zh = "\(ban.source.zh) · \(ban.at.zh) · \(ban.exp.zh)" + (platform ? " · 仅平台可解封" : "")
        let en = "\(ban.source.en) · \(ban.at.en) · \(ban.exp.en)" + (platform ? " · Only the platform can unban" : "")
        return CheinCopy(zh: zh, en: en)
    }

    private func noteLine(_ note: CheinCopy) -> CheinCopy {
        if note.zh == "已当面道歉，同意解封" {
            return CheinCopy(zh: "解封说明：已当面道歉，同意解封", en: "Unban note: Apologized in person; agreed to unban")
        }
        return CheinCopy(zh: "解封说明：\(note.zh)", en: "Unban note: \(note.en)")
    }

    /// `at · (decision || reason)`, as the prototype's ticket row.
    private func caseLine(_ item: Ticket) -> CheinCopy {
        let zh: String = item.decision?.zh ?? item.reason
        let en: String = item.decision?.en ?? item.reasonEn
        return CheinCopy(zh: "\(item.at.zh) · \(zh)", en: "\(item.at.en) · \(en)")
    }

    /// A member without a nickname: never the server id.
    private static func nickname(_ text: String) -> CheinCopy {
        text.isEmpty ? CheinCopy(zh: "未设置昵称", en: "No nickname") : L09Live.server(text)
    }

    private var unbanTitle: CheinCopy {
        let name = bans.first { $0.id == unbanID }?.name ?? CheinCopy(zh: "", en: "")
        return CheinCopy(zh: "解除 \(name.zh) 的封禁", en: "Lift \(name.en)’s ban")
    }

    private func transferToast(_ name: CheinCopy) -> CheinCopy {
        CheinCopy(zh: "主理人已转让给 \(name.zh)", en: "Club host transferred to \(name.en)")
    }

    private func memberTitle(_ name: CheinCopy) -> CheinCopy {
        if name.zh == "夜猫子" {
            return CheinCopy(zh: "成员「夜猫子」", en: "Member “Night Owl”")
        }
        return CheinCopy(zh: "成员「\(name.zh)」", en: "Member “\(name.en)”")
    }

    private func durationRow(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        let mark = selected ? CheinCopy(zh: "已选", en: "Selected") : CheinCopy(zh: "选择", en: "Select")
        return Button(action: action) {
            HStack(spacing: CheinSpace.side) {
                Text(title)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                Text(mark.text(lang))
                    .font(.chein(.footnote, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? CheinColor.textPrimary : CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L09GovernanceRowPress(radius: CheinRadius.s))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func personPick(_ person: Member, selected: Bool, action: @escaping () -> Void) -> some View {
        let choice = selected ? CheinCopy(zh: "已选", en: "Selected") : CheinCopy(zh: "选择", en: "Select")
        return Button(action: action) {
            HStack(spacing: CheinRadius.s) {
                OfficeMark(name: person.name.text(lang), avatar: person.avatar)
                Text(person.name.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                Text(choice.text(lang))
                    .font(.chein(.footnote, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? CheinColor.textPrimary : CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L09GovernanceRowPress(radius: CheinRadius.s))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func statusCopy(_ status: String) -> CheinCopy {
        switch status {
        case "active": CheinCopy(zh: "封禁中", en: "Banned")
        case "expired": CheinCopy(zh: "已到期", en: "Expired")
        case "lifted": CheinCopy(zh: "已解封", en: "Unbanned")
        case "pending": CheinCopy(zh: "平台处理中", en: "Platform processing")
        case "approved": CheinCopy(zh: "已支持", en: "Supported")
        case "rejected": CheinCopy(zh: "未支持", en: "Not supported")
        default: CheinCopy(zh: status, en: status)
        }
    }

    private func statusTint(_ status: String) -> Color {
        switch status {
        case "active", "rejected": CheinColor.destructive
        case "pending": CheinColor.warning
        case "approved": CheinColor.success
        default: CheinColor.textTertiary
        }
    }
}

#Preview("club-governance") {
    OfficeStateGallery(states: ["normal", "admin", "report", "appeal", "appeal-none", "empty", "loading", "error", "offline", "no-permission", "missing-param"]) {
        GovernanceScreen(state: $0)
    }
}
