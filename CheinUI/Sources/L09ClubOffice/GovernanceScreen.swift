import CheinDesign
import Foundation
import SwiftUI

struct GovernanceScreen: View {
    private struct Member: Identifiable {
        let id: Int
        let name: CheinCopy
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
    }

    private enum PendingKind: Equatable {
        case ban, unban, transfer, report, appeal
    }

    private let durations: [CheinCopy] = [
        CheinCopy(zh: "7 天", en: "7 天"),
        CheinCopy(zh: "30 天", en: "30 天"),
        CheinCopy(zh: "90 天", en: "90 天")
    ]
    private let banEnds = [
        CheinCopy(zh: "至 12月18日", en: "至 Dec 18"),
        CheinCopy(zh: "至 1月10日", en: "至 Jan 10"),
        CheinCopy(zh: "至 3月11日", en: "至 Mar 11")
    ]

    @State private var mode: String
    @State private var members: [Member]
    @State private var bans: [Ban]
    @State private var cases: [Ticket]
    @State private var member = -1
    @State private var duration = 1
    @State private var transferTo = -1
    @State private var unbanID: Int?
    @State private var sheet: ActiveSheet?
    @State private var behind: ActiveSheet?
    @State private var draft = ""
    @State private var pendingKind: PendingKind?
    @State private var pendingText = ""
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    init(state: String) {
        _mode = State(initialValue: state)
        _members = State(initialValue: [
            Member(id: 11, name: CheinCopy(zh: "林夏", en: "Lin Xia")),
            Member(id: 12, name: CheinCopy(zh: "阿柚", en: "Ayou")),
            Member(id: 13, name: CheinCopy(zh: "周一一", en: "Mon Mon")),
            Member(id: 14, name: CheinCopy(zh: "Momo", en: "Momo")),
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
        OfficePage(title: pageTitle) {
            switch mode {
            case "loading":
                OfficeLoading(label: CheinCopy(zh: "正在加载治理记录", en: "Loading moderation records"))
            case "missing-param":
                OfficeStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "缺少俱乐部信息", en: "Club info is missing"), detail: CheinCopy(zh: "请从俱乐部页面重新进入", en: "Re-enter from the club page"), actionTitle: CheinCopy(zh: "返回", en: "Back"), primary: false, action: { office.back() })
            case "no-permission":
                OfficeStatus(symbol: "lock", title: CheinCopy(zh: "当前身份不能管理成员", en: "Your current role can't manage members"), detail: CheinCopy(zh: "仅主理人与管理员可进行成员治理", en: "Only the club manager and admins can manage members"), actionTitle: CheinCopy(zh: "返回", en: "Back"), primary: false, action: { office.back() })
            case "error":
                OfficeStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "治理功能暂时不可用", en: "Moderation is temporarily unavailable"), detail: CheinCopy(zh: "治理权限暂时不可用", en: "Moderation permissions are temporarily unavailable"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), action: { mode = "normal" })
            case "offline":
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    OfficeBanner(copy: CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "No connection; showing content cached last time"))
                    OfficeStatus(symbol: "wifi.slash", title: CheinCopy(zh: "网络连接失败", en: "Network connection failed"), detail: CheinCopy(zh: "网络没有连上", en: "Couldn’t connect to the network"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), action: { mode = "normal" })
                }
            case "empty":
                OfficeStatus(symbol: "person.2", title: CheinCopy(zh: "暂无可治理成员", en: "No members to moderate"), detail: CheinCopy(zh: "俱乐部有成员加入后，可以在这里处理封禁与转让", en: "Once members join the club, you can handle bans and transfers here"))
            case "report":
                reportBody
            case "appeal", "appeal-none":
                appealBody
            default:
                manageBody
            }
        }
        .clubSwipeBack { office.back() }
        .clubSheetStack(back: $behind, front: $sheet, clearsBack: true) { sheetBody($0) }
        .task(id: pendingKind) {
            guard let kind = pendingKind else { return }
            let text = pendingText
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

    private var manageBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            OfficeSection(CheinCopy(zh: "治理记录", en: "Moderation records"))
            if bans.isEmpty {
                OfficeCard {
                    OfficeText(copy: CheinCopy(zh: "暂无治理记录", en: "No moderation records"), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                        .frame(maxWidth: .infinity)
                        .padding(CheinSpace.side)
                }
            } else {
                OfficeCard {
                    ForEach(bans) { ban in
                        HStack(alignment: .top, spacing: CheinSpace.side) {
                            VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                                OfficeText(copy: memberTitle(ban.name), style: .body, weight: .semibold)
                                OfficeText(copy: banLine(ban), style: .footnote, color: CheinColor.textTertiary)
                                if let note = ban.note {
                                    OfficeText(copy: noteLine(note), style: .footnote, color: CheinColor.textTertiary)
                                }
                            }
                            Spacer(minLength: CheinSpace.side)
                            VStack(alignment: .trailing, spacing: CheinSpace.xsSpace) {
                                Text(statusCopy(ban.status).text(lang))
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(ban.status == "active" ? CheinColor.destructive : CheinColor.textTertiary)
                                    .fixedSize(horizontal: false, vertical: true)
                                if ban.status == "active", ban.canUnban {
                                    Button {
                                        unbanID = ban.id
                                        draft = ""
                                        sheet = .unban
                                    } label: {
                                        OfficeText(copy: CheinCopy(zh: "解封", en: "Unban"), style: .footnote, weight: .semibold)
                                            .frame(minHeight: CheinHit.minimum)
                                    }
                                    .buttonStyle(ClubPressStyle())
                                }
                            }
                        }
                        .padding(CheinSpace.side)
                    }
                }
            }

            OfficeSection(CheinCopy(zh: "对成员执行", en: "Apply to members"))
            OfficeCard {
                let chosen = members.indices.contains(member) ? members[member] : nil
                OfficeLine(
                    title: CheinCopy(zh: "选择成员", en: "Choose members").text(lang),
                    value: chosen?.name.text(lang) ?? CheinCopy(zh: "未选择", en: "Not selected").text(lang),
                    showsChevron: true
                ) { draft = ""; sheet = .member }
                OfficeLine(
                    title: CheinCopy(zh: "选择期限", en: "Choose a duration").text(lang),
                    value: durations[duration].text(lang),
                    showsChevron: true
                ) { sheet = .duration }
                Button {
                    if chosen == nil {
                        office.report(CheinCopy(zh: "先选择一位成员", en: "Select a member first"), .warning)
                    } else {
                        draft = ""
                        sheet = .ban
                    }
                } label: {
                    HStack(alignment: .center, spacing: CheinSpace.side) {
                        Text(CheinCopy(zh: "封禁原因", en: "Ban reason").text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: CheinSpace.side)
                        Text(CheinCopy(zh: "填写原因并封禁", en: "Enter reason and ban").text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.destructive)
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(ClubPressStyle())
                .opacity(chosen == nil ? 0.45 : 1)
                if owner {
                    OfficeLine(
                        title: CheinCopy(zh: "转让主理人", en: "Transfer club manager").text(lang),
                        subtitle: CheinCopy(zh: "转让后你将失去主理人权限", en: "After transferring, you lose club manager permissions").text(lang),
                        value: CheinCopy(zh: "选择成员", en: "Choose members").text(lang),
                        valueColor: CheinColor.warning,
                        showsChevron: true
                    ) { sheet = .transfer }
                }
            }

            OfficeSection(CheinCopy(zh: "平台", en: "Platform"))
            OfficeCard {
                OfficeLine(title: CheinCopy(zh: "向平台举报成员", en: "Report member to platform").text(lang), showsChevron: true) { mode = "report" }
                OfficeLine(title: CheinCopy(zh: "对封禁提出申诉", en: "Appeal the ban").text(lang), showsChevron: true) { mode = "appeal" }
            }
        }
        .animation(CheinMotion.push, value: bans.count)
    }

    private func closeSheets() {
        sheet = nil
        behind = nil
    }

    private var reportBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            OfficeSection(CheinCopy(zh: "向平台提交治理举报", en: "Submit a governance report to the platform"))
            OfficeCard {
                OfficeLine(
                    title: CheinCopy(zh: "举报目标", en: "Report target").text(lang),
                    subtitle: CheinCopy(zh: "成员「夜猫子」", en: "Member “Night Owl”").text(lang),
                    showsChevron: true
                ) { sheet = .member }
            }
            CheinButton(CheinCopy(zh: "填写事实并提交平台", en: "Fill in the facts and submit to the platform").text(lang)) {
                draft = ""
                sheet = .report
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            casesBlock
        }
    }

    private var appealBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            OfficeSection(CheinCopy(zh: "对当前有效封禁提出申诉", en: "Appeal the current active ban"))
            if mode == "appeal-none" {
                OfficeCard {
                    VStack(spacing: CheinSpace.xsSpace) {
                        OfficeText(copy: CheinCopy(zh: "当前没有可申诉的封禁", en: "No bans to appeal right now"), style: .subhead, weight: .semibold, alignment: .center)
                        OfficeText(copy: CheinCopy(zh: "仅限期封禁可申诉", en: "Only time-limited bans can be appealed"), style: .caption, color: CheinColor.textTertiary, alignment: .center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(CheinSpace.side)
                }
            } else {
                OfficeCard {
                    OfficeLine(
                        title: CheinCopy(zh: "封禁中的这条", en: "This active ban").text(lang),
                        subtitle: CheinCopy(zh: "俱乐部治理 · 11月20日 · 至 12月20日", en: "Club governance · Nov 20 · to Dec 20").text(lang)
                    )
                    OfficeText(copy: CheinCopy(zh: "封禁原因：活动中多次无故缺席", en: "Ban reason: Repeatedly no-showed at events without cause"), style: .footnote, color: CheinColor.textTertiary)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinSpace.side)
                }
                OfficeText(copy: CheinCopy(zh: "申诉通过后解封，需重新入会", en: "Unbanned once the appeal passes; you’ll need to rejoin"), style: .caption, color: CheinColor.textTertiary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.side)
                CheinButton(CheinCopy(zh: "填写理由并提交申诉", en: "Enter reason and submit appeal").text(lang)) {
                    draft = ""
                    sheet = .appeal
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
            }
            casesBlock
        }
    }

    private var casesBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            OfficeSection(CheinCopy(zh: "我的平台工单", en: "My platform tickets"))
            if cases.isEmpty {
                OfficeCard {
                    OfficeText(copy: CheinCopy(zh: "暂无已提交工单", en: "No tickets submitted"), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                        .frame(maxWidth: .infinity)
                        .padding(CheinSpace.side)
                }
            } else {
                OfficeCard {
                    ForEach(cases) { item in
                        Button {
                            office.report(caseToast(item), .selection)
                        } label: {
                            HStack(alignment: .top, spacing: CheinSpace.side) {
                                VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                                    OfficeText(copy: item.type, style: .body, weight: .semibold)
                                    OfficeText(copy: CheinCopy(zh: item.reason, en: item.reasonEn), style: .footnote, color: CheinColor.textTertiary)
                                    OfficeText(copy: submittedLine(item), style: .footnote, color: CheinColor.textTertiary)
                                    if let decision = item.decision {
                                        OfficeText(copy: decisionLine(decision), style: .footnote, color: CheinColor.textTertiary)
                                    }
                                }
                                Spacer(minLength: CheinSpace.side)
                                Text(statusCopy(item.status).text(lang))
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(statusTint(item.status))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(CheinSpace.side)
                            .frame(minHeight: CheinSpace.rowHeight)
                        }
                        .buttonStyle(ClubPressStyle())
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func sheetBody(_ item: ActiveSheet) -> some View {
        switch item {
        case .member:
            OfficeSheet(title: CheinCopy(zh: "选择成员", en: "Choose members"), onClose: { closeSheets() }) {
                ForEach(Array(members.enumerated()), id: \.offset) { index, person in
                    personPick(person, selected: index == member) {
                        member = index
                        closeSheets()
                    }
                }
            }
        case .transfer:
            OfficeSheet(title: CheinCopy(zh: "转让主理人给…", en: "Transfer club manager to…"), onClose: { closeSheets() }) {
                ForEach(Array(members.enumerated()), id: \.offset) { index, person in
                    personPick(person, selected: index == transferTo) {
                        transferTo = index
                        draft = ""
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 340_000_000)
                            guard sheet == .transfer else { return }
                            behind = .transfer
                            sheet = .transferReason
                        }
                    }
                }
            }
        case .duration:
            OfficeSheet(title: CheinCopy(zh: "选择期限", en: "Choose a duration"), onClose: { closeSheets() }) {
                ForEach(Array(durations.enumerated()), id: \.offset) { index, item in
                    durationRow(item.text(lang), selected: index == duration) {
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
                    en: "Transfer club manager to \(members.indices.contains(transferTo) ? members[transferTo].name.en : "")"
                ),
                message: CheinCopy(zh: "转让后你将失去主理人权限。", en: "After transferring, you lose club manager permissions."),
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
        return OfficeSheet(
            title: title,
            isComplete: ready,
            missing: missing,
            showsConfirm: true,
            onConfirm: {
                guard ready else {
                    office.report(missing, .warning)
                    return
                }
                onConfirm()
            },
            onClose: { closeSheets() }
        ) {
            OfficeText(copy: message, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            TextField(placeholder.text(lang), text: $draft, axis: .vertical)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinSpace.fieldHeight)
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .onChange(of: draft) { _, new in
                    if new.count > max { draft = String(new.prefix(max)) }
                }
            HStack(alignment: .top, spacing: CheinSpace.side) {
                CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary) { closeSheets() }
                if danger {
                    OfficeDangerButton(title: confirm.text(lang)) {
                        guard ready else {
                            office.report(missing, .warning)
                            return
                        }
                        onConfirm()
                    }
                } else {
                    CheinButton(confirm.text(lang)) {
                        guard ready else {
                            office.report(missing, .warning)
                            return
                        }
                        onConfirm()
                    }
                }
            }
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
        bans.insert(Ban(id: Int(Date().timeIntervalSince1970), name: person.name, source: CheinCopy(zh: "俱乐部治理", en: "Club governance"), at: CheinCopy(zh: "12月11日", en: "Dec 11"), exp: banEnds[duration], status: "active", canUnban: true, platform: false, note: nil), at: 0)
        members.remove(at: member)
        member = -1
        _ = reason
        office.report(CheinCopy(zh: "已封禁并移出俱乐部", en: "Banned and removed from the club"), .warning)
    }

    private func applyUnban() {
        closeSheets()
        pendingText = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        pendingKind = .unban
    }

    private func commitUnban(_ note: String) {
        if let index = bans.firstIndex(where: { $0.id == unbanID }) {
            bans[index].status = "lifted"
            bans[index].canUnban = false
            if !note.isEmpty { bans[index].note = CheinCopy(zh: note, en: note) }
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
        mode = "admin"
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
        cases.insert(Ticket(
            id: UUID().uuidString,
            type: appeal ? CheinCopy(zh: "封禁申诉", en: "Ban appeal") : CheinCopy(zh: "成员举报", en: "Report member"),
            reason: reason,
            reasonEn: reason,
            at: CheinCopy(zh: "12月11日", en: "Dec 11"),
            status: "pending",
            decision: nil
        ), at: 0)
        office.report(CheinCopy(zh: "已提交平台处理", en: "Submitted to the platform"), .success)
    }

    private func banLine(_ ban: Ban) -> CheinCopy {
        let platform = ban.status == "active" && ban.platform
        let zh = "\(ban.source.zh) · \(ban.at.zh) · \(ban.exp.zh)" + (platform ? " · 仅平台可解封" : "")
        let en: String
        switch zh {
        case "俱乐部治理 · 11月20日 · 至 12月20日":
            en = "Club governance · Nov 20 · to Dec 20"
        case "平台治理 · 10月02日 · 平台永久封禁 · 仅平台可解封":
            en = "Platform governance· Oct 2· Permanently banned by the platform· Only the platform can unban"
        case "俱乐部治理 · 9月11日 · 至 10月11日":
            en = "Club governance· Sep 11· 至 Oct 11"
        case "俱乐部治理 · 12月11日 · 至 12月18日":
            en = "Club governance· Dec 11· 至 Dec 18"
        case "俱乐部治理 · 12月11日 · 至 1月10日":
            en = "Club governance· Dec 11· 至 Jan 10"
        case "俱乐部治理 · 12月11日 · 至 3月11日":
            en = "Club governance· Dec 11· 至 Mar 11"
        default:
            en = "\(ban.source.en)· \(ban.at.en)· \(ban.exp.en)" + (platform ? "· Only the platform can unban" : "")
        }
        return CheinCopy(zh: zh, en: en)
    }

    private func noteLine(_ note: CheinCopy) -> CheinCopy {
        if note.zh == "已当面道歉，同意解封" {
            return CheinCopy(zh: "解封说明：已当面道歉，同意解封", en: "Unban note: Apologized in person; agreed to unban")
        }
        return CheinCopy(zh: "解封说明：\(note.zh)", en: "Unban note: \(note.en)")
    }

    private func caseToast(_ item: Ticket) -> CheinCopy {
        switch (item.type.zh, item.status) {
        case ("成员举报", "pending"):
            return CheinCopy(zh: "成员举报 · 平台处理中", en: "Report member· Platform processing")
        case ("封禁申诉", "rejected"):
            return CheinCopy(zh: "封禁申诉 · 未支持", en: "Ban appeal· Not supported")
        default:
            return CheinCopy(zh: "\(item.type.zh) · \(statusCopy(item.status).zh)", en: "\(item.type.en)· \(statusCopy(item.status).en)")
        }
    }

    private func submittedLine(_ item: Ticket) -> CheinCopy {
        switch item.at.zh {
        case "12月02日": return CheinCopy(zh: "提交于 12月02日", en: "Submitted Dec 2")
        case "11月18日": return CheinCopy(zh: "提交于 11月18日", en: "Submitted Nov 18")
        default: return CheinCopy(zh: "提交于 \(item.at.zh)", en: "Submitted \(item.at.en)")
        }
    }

    private func decisionLine(_ decision: CheinCopy) -> CheinCopy {
        if decision.zh == "证据不足，维持原封禁" {
            return CheinCopy(zh: "平台说明：证据不足，维持原封禁", en: "Platform note: Not enough evidence; the ban stands")
        }
        return CheinCopy(zh: "平台说明：\(decision.zh)", en: "Platform note: \(decision.en)")
    }

    private var unbanTitle: CheinCopy {
        let name = bans.first { $0.id == unbanID }?.name
        if name?.zh == "夜猫子" {
            return CheinCopy(zh: "解除 夜猫子 的封禁", en: "Remove Night owl ’s ban")
        }
        return CheinCopy(zh: "解除 \(name?.zh ?? "") 的封禁", en: "Remove \(name?.en ?? "") ’s ban")
    }

    private func transferToast(_ name: CheinCopy) -> CheinCopy {
        switch name.zh {
        case "林夏": return CheinCopy(zh: "主理人已转让给 林夏", en: "Club manager transferred to Lin Xia")
        case "阿柚": return CheinCopy(zh: "主理人已转让给 阿柚", en: "Club manager transferred to Ayou")
        case "周一一": return CheinCopy(zh: "主理人已转让给 周一一", en: "Club manager transferred to Mon Mon")
        case "Momo": return CheinCopy(zh: "主理人已转让给 Momo", en: "Club manager transferred to Momo")
        case "老陈": return CheinCopy(zh: "主理人已转让给 老陈", en: "Club manager transferred to Lao Chen")
        case "这位成员": return CheinCopy(zh: "主理人已转让给 这位成员", en: "Club manager transferred to This member")
        default: return CheinCopy(zh: "主理人已转让给 \(name.zh)", en: "Club manager transferred to \(name.en)")
        }
    }

    private func memberTitle(_ name: CheinCopy) -> CheinCopy {
        switch name.zh {
        case "夜猫子": return CheinCopy(zh: "成员「夜猫子」", en: "Member “Night Owl”")
        case "不准时的人": return CheinCopy(zh: "成员「不准时的人」", en: "Member “ The one who's never on time 」")
        case "小番茄": return CheinCopy(zh: "成员「小番茄」", en: "Member “ Little Tomato 」")
        default: return CheinCopy(zh: "成员「\(name.zh)」", en: "Member “ \(name.en) 」")
        }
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
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(ClubPressStyle())
    }

    private func personPick(_ person: Member, selected: Bool, action: @escaping () -> Void) -> some View {
        let choice = selected ? CheinCopy(zh: "已选", en: "Selected") : CheinCopy(zh: "选择", en: "Select")
        return Button(action: action) {
            HStack(spacing: CheinSpace.side) {
                OfficeMark(name: person.name.text(lang))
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
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(ClubPressStyle())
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
