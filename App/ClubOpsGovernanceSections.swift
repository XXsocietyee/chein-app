import SwiftUI

/// Mini-program pages/club/governance + pages/club/roles presentation. Every action is an
/// existing `edit` route handed in by the read view; nothing here reads, writes or authorizes.
enum ClubOpsGovernanceCopy {
    static func text(_ key: String) -> Text { Text(LocalizedStringKey(key), tableName: "ClubOpsGovernance") }
    static func source(_ source: ClubOpsBanSource) -> Text { text(source == .platform ? "clubOpsGov.source.platform" : "clubOpsGov.source.club") }
    /// mp-club r3 pass 111: server wall time (`2026-10-01 09:00`) reads in the reader's locale
    /// (en "Oct 1, 2026 at 9:00 AM"); Chinese keeps the MP digits.
    static func time(_ value: String?, locale: Locale) -> Text {
        if let value { return Text(verbatim: LocaleDisplay.civil(value, locale: locale)) }
        return text("clubOpsGov.timeUnknown")
    }
    static func expiry(_ expiry: ClubOpsBanExpiry, locale: Locale) -> Text {
        switch expiry {
        case .until(let value): return Text("clubOpsGov.until \(LocaleDisplay.civil(value, locale: locale))", tableName: "ClubOpsGovernance")
        case .platformPermanent: return text("clubOpsGov.platformPermanent")
        case .unknown: return text("clubOpsGov.timeUnknown")
        }
    }
    static func member(_ name: String?, id: Int) -> Text {
        if let name { return Text(verbatim: name) }
        return Text("clubOpsGov.memberNumber \(id.description)", tableName: "ClubOpsGovernance")
    }
    static let separator = Text(verbatim: " · ")
    /// `{来源} · {时间} · {至…|平台永久封禁}[ · 仅平台可解封]`, one description line as in the mini-program row.
    static func banLine(source: ClubOpsBanSource, bannedAt: String?, expiry: ClubOpsBanExpiry, platformOnly: Bool = false, locale: Locale) -> Text {
        var line: Text = self.source(source)
        line = line + separator + time(bannedAt, locale: locale)
        line = line + separator + self.expiry(expiry, locale: locale)
        if platformOnly { line = line + separator + text("clubOpsGov.platformOnly") }
        return line
    }
}

/// CLB-governance-16 (MP governance wxss:7,17-22): ban and case status are plain coloured text, not pills.
/// Active bans read red, pending cases amber, everything else secondary.
/// vf 12-11 (MP governance wxss:22-24 `.row-value`): label 24 rpx, tabular digits, `--cy-text-tertiary`; ACTIVE
/// `--cy-color-status-danger`, PENDING `--cy-color-status-warning`.
private struct ClubOpsStatusText: View {
    enum Tone { case danger, warning, neutral }
    let label: Text
    var tone: Tone = .neutral
    var body: some View {
        label.cyText(.meta, monospacedDigit: true)
            .multilineTextAlignment(.trailing)
            .foregroundStyle(tone == .danger ? CYDS.Tone.danger : (tone == .warning ? CYDS.Tone.warning : CYDS.Tone.text3))
    }
}

/// vf 12-11 (MP governance / roles wxss `.section` + `.section-title`): a section at the page margin, its title body
/// 28 rpx 700 in the title colour, and its content 32 rpx under it (`.ds-card { margin-top: --cy-space-4 }`).
struct ClubOpsGovMPSection<Content: View>: View {
    private let title: Text
    private let content: Content
    init(_ title: Text, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            title
                .cyText(.body, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CYDS.Space.pageX)
    }
}

/// vf 12-11 (MP governance / roles wxss `.ds-card`): `--cy-comp-card-bg`, `--cy-comp-card-radius`, 28 rpx side padding;
/// rows carry their own 26 rpx vertical padding and hairline (`clubOpsGovMPRow`).
struct ClubOpsGovMPCard<Content: View>: View {
    private let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(.horizontal, ClubMP.rpx(28))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }
}

/// vf 12-11 (MP governance wxss:11 `.action-section`): the report / appeal block is itself a card (`--cy-comp-card-bg`,
/// `--cy-comp-card-radius`, 32 rpx padding) with the section title inside; children set their own top spacing.
struct ClubOpsGovMPActionSection<Content: View>: View {
    private let title: Text
    private let content: Content
    init(_ title: Text, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            title
                .cyText(.body, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .padding(CYDS.Space.x4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .padding(.horizontal, CYDS.Space.pageX)
    }
}

/// vf 12-11 (MP cy-empty size="sm", no kind): one centred caption 22 rpx 500 line in text tertiary (+ an optional
/// caption sub), 16/24 rpx padding, no glyph.
struct ClubOpsGovMPEmpty: View {
    let title: Text
    var sub: Text? = nil
    /// Kept on the title text, where the UI tests read it.
    var identifier: String? = nil
    var body: some View {
        VStack(spacing: CYDS.Space.x1) {
            title.cyText(.caption, weight: .medium).foregroundStyle(CYDS.Tone.text3)
                .modifier(CYOptionalAccessibilityIdentifier(identifier: identifier))
            if let sub { sub.cyText(.caption).foregroundStyle(CYDS.Tone.text3) }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(.vertical, CYDS.Space.x2)
        .padding(.horizontal, CYDS.Space.x3)
    }
}

extension View {
    /// vf 12-11 (MP `.row` / `.row + .row`): 26 rpx above and below, a 1 rpx `--cy-color-border-subtle` line on top of
    /// every row after the first.
    func clubOpsGovMPRow(divider: Bool) -> some View {
        padding(.vertical, ClubMP.rpx(26))
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) {
                if divider { Rectangle().fill(CYDS.Tone.hairline).frame(height: CYDS.Size.hairline) }
            }
    }
}

/// vf 12-11 (MP `.row-title` body 28 rpx title colour; `.row-desc` caption 22 rpx text tertiary).
private extension View {
    func clubOpsGovRowTitle() -> some View { cyText(.body).foregroundStyle(CYDS.Tone.text) }
    func clubOpsGovRowDesc() -> some View {
        cyText(.caption).foregroundStyle(CYDS.Tone.text3).fixedSize(horizontal: false, vertical: true)
    }
}

struct ClubOpsBanSection: View {
    @Environment(\.locale) private var locale
    let list: ClubOpsBanList
    var scope: ClubGovernanceScope? = nil
    var capability: ClubOpsGovernanceCapability? = nil
    var document: ClubGovernanceValue? = nil
    let unban: (ClubOpsBanRow) -> AnyView
    private var page: ClubOpsGovernancePage? {
        guard let scope, let capability else { return nil }
        return ClubOpsGovernancePage.project(bans: document, scope: scope, capability: capability)
    }
    private var countText: String? {
        guard page?.hidden == false, capability?.manageMembers == true, let count = page?.counts?.bans else { return nil }
        if count.literal == 0 { return "0" }
        return count.literal == nil ? "—" : count.displayText
    }
    var body: some View {
        let list = (page?.hidden == false ? page?.bans : nil) ?? self.list
        if page?.hidden != true, capability?.manageMembers != false {
        // vf 12-11 (MP governance wxml:61-86): section 治理记录, one ds-card of rows, or cy-empty sm 暂无治理记录.
        ClubOpsGovMPSection(Text("club.gov.bans")) {
            // CLB-governance-07 (parity r2): the count carries its label, never a lone number.
            if let text = countText { Text("clubOpsGov.count.bans \(text)", tableName: "ClubOpsGovernance").clubOpsGovRowDesc().monospacedDigit()
                .accessibilityLabel(Text("clubOpsGov.count.bans \(clubOpsGovSpokenCount(text))", tableName: "ClubOpsGovernance")) }
            if list.rows.isEmpty {
                ClubOpsGovMPEmpty(title: ClubOpsGovernanceCopy.text("clubOpsGov.bans.empty"), identifier: "clubOpsGov.bans.empty")
            } else {
                ClubOpsGovMPCard {
                    ForEach(Array(list.rows.enumerated()), id: \.element.id) { index, row in
                        // MP governance wxml:66-84: the description stays on the left; status and 解封 stack on the right.
                        HStack(alignment: .center, spacing: ClubMP.rpx(20)) {
                            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                Text("clubOpsGov.banTarget \(ClubOpsGovernanceCopy.member(row.nickname, id: row.targetMemberID))", tableName: "ClubOpsGovernance").clubOpsGovRowTitle()
                                ClubOpsGovernanceCopy.banLine(source: row.source, bannedAt: row.bannedAt, expiry: row.expiry, platformOnly: row.platformOnly, locale: locale)
                                    .clubOpsGovRowDesc()
                                if let note = row.unbanReason {
                                    Text("clubOpsGov.unbanNote \(note)", tableName: "ClubOpsGovernance").clubOpsGovRowDesc()
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            VStack(alignment: .trailing, spacing: CYDS.Space.x1) {
                                ClubOpsStatusText(label: ClubOpsGovernanceCopy.text("clubOpsGov.banStatus." + row.status.rawValue), tone: row.status == .active ? .danger : .neutral)
                                // CLB-governance-18: VoiceOver names the member on 解封.
                                if row.unbanSeed != nil {
                                    unban(row).accessibilityLabel(Text("club.gov.a11y.unban \(row.nickname ?? "#\(row.targetMemberID)")"))
                                }
                            }
                            .fixedSize()
                        }
                        .clubOpsGovMPRow(divider: index > 0)
                        .accessibilityIdentifier("clubOpsGov.ban.\(row.id)")
                    }
                }
            }
        }
        }
    }
}

struct ClubOpsGovernanceMembersSection: View {
    let roster: ClubOpsGovernanceMembers
    let ban: (ClubOpsGovernanceMember) -> AnyView
    let transfer: (ClubOpsGovernanceMember) -> AnyView
    var scope: ClubGovernanceScope? = nil
    var capability: ClubOpsGovernanceCapability? = nil
    var document: ClubGovernanceValue? = nil
    var showsBan = true
    var memberGovernanceDenial: String? = nil
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.clubFocusMemberID) private var focusMemberID
    private var page: ClubOpsGovernancePage? {
        guard let scope, let capability else { return nil }
        return ClubOpsGovernancePage.project(members: document, scope: scope, capability: capability, includeBans: false, includeMembers: true, includeCases: false)
    }
    private var countText: String? {
        guard page?.hidden == false, let count = page?.counts?.members else { return nil }
        return count.displayText
    }
    var body: some View {
        // vf 12-11: the MP has no separate member list; this route keeps the governance section look (MP governance
        // wxss `.section` / `.ds-card` / `.row`) with its rows in one card.
        ClubOpsGovMPSection(ClubOpsGovernanceCopy.text("clubOpsGov.members.title")) {
            if let text = countText {
                Text("clubOpsGov.count.members \(text)", tableName: "ClubOpsGovernance").clubOpsGovRowDesc().monospacedDigit()
                .accessibilityLabel(Text("clubOpsGov.count.members \(clubOpsGovSpokenCount(text))", tableName: "ClubOpsGovernance")).accessibilityIdentifier(ClubOpsGovernancePage.Accessibility.memberCount)
            }
            if let memberGovernanceDenial {
                Text(verbatim: memberGovernanceDenial)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text3)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("club.memberGovernance.denied")
            }
            if roster.members.isEmpty {
                ClubOpsGovMPEmpty(title: ClubOpsGovernanceCopy.text("clubOpsGov.members.empty"), identifier: "clubOpsGov.members.empty")
            } else {
            ClubOpsGovMPCard {
            // One row per member: name, then its actions side by side (ban, and transfer for the owner).
            // CLB-G16: a `memberId` link lists that member first and marks it (MP preselects it).
            ForEach(Array(ClubFocusMember.ordered(roster.members, focus: focusMemberID).enumerated()), id: \.element.id) { index, member in
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    HStack(spacing: CYDS.Space.x3) {
                        // Round 2 MP asset: governance wxml:149 `item.avatar || d_profile.png` (the read has no avatar yet).
                        ClubMPAvatar(url: nil, name: member.nickname ?? "", size: .md)
                        ClubOpsGovernanceCopy.member(member.nickname, id: member.id).clubOpsGovRowTitle()
                        if member.id == focusMemberID {
                            Spacer(minLength: 0)
                            Image(systemName: "checkmark")
                                .foregroundStyle(CYDS.Tone.success)
                                .accessibilityHidden(true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(member.id == focusMemberID ? .isSelected : [])
                    // At accessibility sizes 封禁 / 转让 stack so the member's name is not squeezed.
                    (dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                        : AnyLayout(HStackLayout(spacing: 8))) {
                        // CLB-governance-18: VoiceOver names the member on 封禁 / 转让.
                        // vf 12-11 (MP `.row-act--danger` / `--warning`): label 24 rpx 600 in the status colour.
                        if showsBan {
                            ban(member)
                                .cyText(.label, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.danger)
                                .frame(minHeight: CYDS.Size.touch)
                                .accessibilityLabel(Text("club.gov.a11y.ban \(member.nickname ?? "#\(member.id)")"))
                        }
                        if roster.viewerIsOwner {
                            transfer(member)
                                .cyText(.label, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.warning)
                                .frame(minHeight: CYDS.Size.touch)
                                .accessibilityLabel(Text("club.gov.a11y.transfer \(member.nickname ?? "#\(member.id)")"))
                        }
                    }
                }
                .clubOpsGovMPRow(divider: index > 0)
                .accessibilityIdentifier("clubOpsGov.member.\(member.id)")
            }
            }
            }
            // Mini-program 转让主理人 card: its one consequence line (`.row-desc`), shown once rather than under every member.
            if roster.viewerIsOwner, !roster.members.isEmpty { ClubOpsGovernanceCopy.text("clubOpsGov.transfer.hint").clubOpsGovRowDesc() }
        }
    }
}

struct ClubOpsCaseSection: View {
    @Environment(\.locale) private var locale
    let list: ClubOpsCaseList
    let report: AnyView?
    let appeal: AnyView?
    var scope: ClubGovernanceScope? = nil
    var capability: ClubOpsGovernanceCapability? = nil
    var document: ClubGovernanceValue? = nil
    private var page: ClubOpsGovernancePage? {
        guard let scope, let capability else { return nil }
        return ClubOpsGovernancePage.project(cases: document, scope: scope, capability: capability, includeBans: false, includeMembers: false, includeCases: true)
    }
    private var countText: String? {
        guard page?.hidden == false, let count = page?.counts?.cases else { return nil }
        return count.displayText
    }
    var body: some View {
        Group {
        // Mini governance `mode=appeal` page title 封禁申诉 is the inline bar title (ClubGovernanceReadView.pageTitleKey).
        if list.canReport, let report {
            // MP governance wxml (1121): the page does not repeat 「请提交可核实的事实」; the button says 填写事实.
            // vf 12-11 (MP wxml:21-35, wxss `.action-section` / `.platform-cta`): one card with the title and the primary.
            ClubOpsGovMPActionSection(ClubOpsGovernanceCopy.text("clubOpsGov.report.title")) {
                report.buttonStyle(.cy(.primary)).padding(.top, CYDS.Space.x3)
            }
        }
        switch list.appeal {
        case .none:
            // vf 12-11 (MP wxml:39-42): action-section with cy-empty sm 当前没有可申诉的封禁 / 仅限期封禁可申诉.
            ClubOpsGovMPActionSection(ClubOpsGovernanceCopy.text("clubOpsGov.appeal.title")) {
                // CLB-governance-10: MP sub 仅限期封禁可申诉.
                ClubOpsGovMPEmpty(title: ClubOpsGovernanceCopy.text("clubOpsGov.appeal.empty"),
                                  sub: ClubOpsGovernanceCopy.text("clubOpsGov.appeal.emptyBody"),
                                  identifier: "clubOpsGov.appeal.empty")
            }
        case .ban(let ban):
            // vf 12-11 (MP wxml:44-58): the ban in a ds-card row, the action-note, then the primary.
            ClubOpsGovMPActionSection(ClubOpsGovernanceCopy.text("clubOpsGov.appeal.title")) {
                ClubOpsGovMPCard {
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        ClubOpsGovernanceCopy.text("clubOpsGov.appeal.current").clubOpsGovRowTitle()
                        ClubOpsGovernanceCopy.banLine(source: ban.source, bannedAt: ban.bannedAt, expiry: ban.expiry, locale: locale).clubOpsGovRowDesc()
                        if let reason = ban.reason {
                            Text("clubOpsGov.banReason \(reason)", tableName: "ClubOpsGovernance").clubOpsGovRowDesc()
                        }
                    }
                    .clubOpsGovMPRow(divider: false)
                    .accessibilityIdentifier("clubOpsGov.appeal.ban")
                }
                .padding(.top, CYDS.Space.x4)
                // MP wxml:54 `.action-note`: caption 22 rpx, text tertiary, 16 rpx above.
                Text("club.vf.governance.appealNote")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, CYDS.Space.x2)
                if let appeal { appeal.buttonStyle(.cy(.secondary)).padding(.top, CYDS.Space.x3) }
            }
        case .unknown: EmptyView()
        }
        // vf 12-11 (MP wxml:123-139): section 我的平台工单, one ds-card of cases, or cy-empty sm 暂无已提交工单.
        ClubOpsGovMPSection(Text("club.gov.cases")) {
            if let text = countText {
                Text("clubOpsGov.count.cases \(text)", tableName: "ClubOpsGovernance").clubOpsGovRowDesc().monospacedDigit()
                .accessibilityLabel(Text("clubOpsGov.count.cases \(clubOpsGovSpokenCount(text))", tableName: "ClubOpsGovernance")).accessibilityIdentifier(ClubOpsGovernancePage.Accessibility.caseCount)
            }
            if list.rows.isEmpty {
                ClubOpsGovMPEmpty(title: ClubOpsGovernanceCopy.text("clubOpsGov.cases.empty"), identifier: "clubOpsGov.cases.empty")
            } else {
                ClubOpsGovMPCard {
                    ForEach(Array(list.rows.enumerated()), id: \.element.id) { index, row in
                        HStack(alignment: .center, spacing: ClubMP.rpx(20)) {
                            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                Self.type(row.kind).clubOpsGovRowTitle()
                                if let reason = row.reason { Text(verbatim: reason).clubOpsGovRowDesc() }
                                Text("clubOpsGov.submittedAt \(ClubOpsGovernanceCopy.time(row.submittedAt, locale: locale))", tableName: "ClubOpsGovernance").clubOpsGovRowDesc()
                                if let decision = row.decisionReason {
                                    Text("clubOpsGov.decision \(decision)", tableName: "ClubOpsGovernance").clubOpsGovRowDesc()
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            ClubOpsStatusText(label: ClubOpsGovernanceCopy.text("clubOpsGov.caseStatus." + row.status.rawValue), tone: row.status == .pending ? .warning : .neutral)
                                .fixedSize()
                        }
                        .clubOpsGovMPRow(divider: index > 0)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("clubOpsGov.case.\(row.id)")
                    }
                }
            }
        }
        }
    }
    static func type(_ kind: ClubOpsCaseKind) -> Text {
        switch kind {
        case .appeal: return ClubOpsGovernanceCopy.text("clubOpsGov.caseType.APPEAL")
        case .report(let target): return ClubOpsGovernanceCopy.text("clubOpsGov.caseType.REPORT_" + target)
        }
    }
}

/// Display-only names for the roles page. A failed or stale member read only loses names.
@MainActor final class ClubOpsRoleMemberNames: ObservableObject {
    @Published private(set) var snapshot: ClubGovernanceSnapshot?
    private var context: ClubGovernanceReadContext?
    func accepted(_ expected: ClubGovernanceReadContext) -> ClubGovernanceSnapshot? { context == expected ? snapshot : nil }
    func load(context expected: ClubGovernanceReadContext, access: any ClubGovernanceAccess) async {
        guard context != expected || snapshot == nil else { return }
        context = expected; snapshot = nil
        guard expected.identity?.isSignedIn == true, expected.identity == access.identity, access.isConfigured else { return }
        func check() throws {
            guard context == expected, expected.identity == access.identity,
                  expected.authorizationGeneration == access.authorizationGeneration, !Task.isCancelled else { throw CancellationError() }
        }
        guard let result = try? await access.read(.members, scope: expected.scope, options: [:], check: check),
              (try? check()) != nil, result.operation == .members, result.scope == expected.scope else { return }
        snapshot = result
    }
}

struct ClubOpsRoleSection: View {
    @Environment(\.locale) private var locale
    let roles: ClubGovernanceSnapshot
    let context: ClubGovernanceReadContext
    let access: any ClubGovernanceAccess
    let assign: AnyView
    let revoke: (ClubOpsRoleAssignmentRow) -> AnyView
    @StateObject private var names = ClubOpsRoleMemberNames()
    var body: some View {
        Group {
            if let roster = try? ClubOpsRoleRoster(roles: roles, members: names.accepted(context)) {
                content(roster)
            } else { Text("club.gov.malformed").padding(.horizontal, CYDS.Space.pageX).accessibilityIdentifier("clubOpsGov.roles.malformed") }
        }
        .task(id: context) { await names.load(context: context, access: access) }
    }
    /// `{角色说明}[ · 可见客户手机号][ · 至 MM-DD]`. MP roles js finishLoad appends the phone phrase only when the assignment says so.
    static func summary(_ row: ClubOpsRoleAssignmentRow, showsCustomerPhone: Bool, locale: Locale) -> Text {
        var line = Text(LocalizedStringKey(row.summaryKey))
        if showsCustomerPhone {
            line = line + ClubOpsGovernanceCopy.separator + Text("club.gov.field.customerPhoneVisible")
        }
        guard let day = row.expiresMonthDay else { return line }
        return line + Text("clubOpsGov.roles.until \(Self.monthDayText(day, locale: locale))", tableName: "ClubOpsGovernance")
    }
    /// The role list carries `customerPhoneVisible`; the joined roster does not.
    private func showsCustomerPhone(_ assignmentID: Int) -> Bool {
        roles.value["assignments"].array?.contains { row in
            row["id"].int == assignmentID && row["customerPhoneVisible"] == .bool(true)
        } == true
    }
    /// mp-club r3 pass 111: the MP `MM-DD` expiry stays as sent in Chinese; English reads "Oct 31".
    static func monthDayText(_ day: String, locale: Locale) -> String {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2, let text = LocaleDisplay.monthDay(month: parts[0], day: parts[1], locale: locale) else { return day }
        return LocaleDisplay.isChinese(locale) ? day : text
    }
    /// MP roles js finishLoad: no non-owner member means the page is 暂无成员, even when older assignments are still on the read.
    @ViewBuilder private func content(_ roster: ClubOpsRoleRoster) -> some View {
        if roster.delegableMemberCount == 0 {
            // vf 12-11 (MP roles wxml:18 cy-empty fill lg, no kind): the title only, section title 36 rpx 600, centred.
            Text("club.gov.roles.noMembers")
                .cyText(.sectionTitle, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: ClubMP.rpx(640))
                .padding(.horizontal, CYDS.Space.pageX)
                .accessibilityIdentifier("clubOpsGov.roles.empty")
        } else {
            rosterContent(roster)
        }
    }
    @ViewBuilder private func rosterContent(_ roster: ClubOpsRoleRoster) -> some View {
        // vf 12-11 (MP roles wxml:22-45, wxss `.section` / `.ds-card` / `.row`): 当前委派 is one card, the owner first.
        ClubOpsGovMPSection(Text("club.gov.assignments")) {
            ClubOpsGovMPCard {
                HStack(alignment: .center, spacing: ClubMP.rpx(20)) {
                    Group {
                        if let owner = roster.ownerName { Text(verbatim: owner) }
                        else { Text("club.gov.role.CLUB_OWNER") }
                    }
                    .clubOpsGovRowTitle()
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // MP roles wxml:30 `row-value--primary`: 主理人 is title colour, not a secondary tag.
                    Text("club.gov.role.CLUB_OWNER").cyText(.meta).foregroundStyle(CYDS.Tone.text).fixedSize()
                }
                .clubOpsGovMPRow(divider: false)
                .accessibilityIdentifier("clubOpsGov.roles.owner")
                ForEach(roster.assignments) { row in
                    // MP roles wxml:32-42: name, then summary · 撤销 on the description, role name on the right. No avatar on this list.
                    HStack(alignment: .center, spacing: ClubMP.rpx(20)) {
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            ClubOpsGovernanceCopy.member(row.memberName, id: row.targetMemberID).clubOpsGovRowTitle().lineLimit(1)
                            HStack(alignment: .firstTextBaseline, spacing: 0) {
                                Self.summary(row, showsCustomerPhone: showsCustomerPhone(row.id), locale: locale)
                                    .clubOpsGovRowDesc()
                                Text(verbatim: " · ").cyText(.caption).foregroundStyle(CYDS.Tone.text3)
                                // MP roles wxss:31 `.row-link`: 撤销 in `--cy-danger`, caption size like the line it ends.
                                revoke(row)
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.danger)
                                    .accessibilityLabel(Text("club.gov.a11y.revoke \(row.memberName ?? "#\(row.targetMemberID)")"))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        (row.roleName.map { Text(verbatim: $0) } ?? ClubOpsGovernanceCopy.text("clubOpsGov.roles.roleFallback"))
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .clubOpsGovMPRow(divider: true)
                    .accessibilityIdentifier("clubOpsGov.roles.assignment.\(row.id)")
                }
            }
        }
        // mp-club r3 (MP roles wxml:23-45): the owner row is name + 主理人 only, and the list has no footer line.
        // vf 12-11 (MP roles wxml:49-78): 分配固定角色 then its primary 分配 (the member / role pickers open in the form).
        ClubOpsGovMPSection(ClubOpsGovernanceCopy.text("clubOpsGov.roles.assign.title")) {
            assign.buttonStyle(.cy(.primary))
        }
    }
}

/// Page-specific denial copy shown beside the generic failure; `.access` offers the own-case read a banned member keeps.
struct ClubOpsGovernanceDeniedNote: View {
    let operation: ClubGovernanceRead
    let cases: AnyView?
    @Environment(\.dismiss) private var dismiss
    /// Reads whose denial is this page's own note, so the generic 当前权限不允许访问此内容 is not stacked on it (X3).
    static func covers(_ operation: ClubGovernanceRead) -> Bool {
        switch operation {
        case .bans, .members, .roles, .audienceCounts, .topicSettings: return true
        default: return false
        }
    }
    var body: some View {
        switch operation {
        case .bans, .members:
            // cursor/core-club hand-off (CLB-r7-A-07 / C-02): member governance is owner or co-owner only; the body is
            // `ClubGovernancePermissions.memberGovernanceDenial` (仅主理人与联合主理人可进行成员治理), catalogued.
            note("clubOpsGov.denied.title", Text("club.memberGovernance.denied"))
        case .roles:
            note("clubOpsGov.roles.denied.title", ClubOpsGovernanceCopy.text("clubOpsGov.roles.denied.body"))
        case .audienceCounts:
            Section { ClubOpsNotifyDeniedText() }
        case .topicSettings:
            // K50 club/topic-detail wxml:475: cy-empty 暂时不能查看主题设置 with the denial reason under it.
            note("clubOpsGov.topicSettings.denied.title", Text(LocalizedStringKey(ClubGovernanceFailure.forbidden.localizationKey)))
        case .access:
            if let cases { Section { ClubOpsGovernanceCopy.text("clubOpsGov.appeal.entry").font(.footnote); cases } }
        default: EmptyView()
        }
    }
    /// vf 12-11 (MP governance / roles wxml cy-empty kind="no-permission" fill size="lg" cta="返回", components/cy/empty
    /// wxss): lock glyph in a 240×180 rpx box (text tertiary), title section 36 rpx 600, the reason body 28 rpx text
    /// tertiary 16 rpx under it, then the solid 88 rpx pill 返回 24 rpx below. Centred in the page, no card.
    private func note(_ title: String, _ message: Text) -> some View {
        VStack(spacing: 0) {
            Image(systemName: "lock")
                .cyText(.dataXL)
                .foregroundStyle(CYDS.Tone.text3)
                .frame(width: ClubMP.rpx(240), height: ClubMP.rpx(180))
                .accessibilityHidden(true)
                .padding(.bottom, CYDS.Space.x3)
            ClubOpsGovernanceCopy.text(title)
                .cyText(.sectionTitle, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityAddTraits(.isHeader)
            message
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text3)
                .padding(.top, CYDS.Space.x2)
            // CLB-governance-08 / CLB-roles-06 (parity r2): the MP denial offers 返回 (cta="返回").
            Button { dismiss() } label: {
                ClubOpsGovernanceCopy.text("clubOpsGov.back")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.onAccent)
                    .padding(.horizontal, CYDS.Space.x4)
                    .frame(minHeight: ClubMP.rpx(88))
                    .background(CYDS.Tone.accent, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.cyPressable)
            .padding(.top, CYDS.Space.x3)
            .accessibilityIdentifier("clubOpsGov.denied.back")
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, minHeight: ClubMP.rpx(640))
        .padding(.vertical, CYDS.Space.x5)
        .padding(.horizontal, CYDS.Space.x4 + CYDS.Space.pageX)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("clubOpsGov.denied." + operation.rawValue)
    }
}

/// Copy that frames the existing review form; it never changes fields, anchors or gates.
struct ClubOpsGovernanceFormNotes: View {
    let operation: ClubGovernanceMutation
    let seed: [String: ClubGovernanceValue]
    static func applies(_ operation: ClubGovernanceMutation) -> Bool { [.ban, .unban, .transferOwner, .report, .appeal, .revokeRole].contains(operation) }
    var body: some View {
        let nickname = seed["targetNickname"]?.string
        switch operation {
        case .ban:
            if let nickname { Text("clubOpsGov.ban.title \(nickname)", tableName: "ClubOpsGovernance").font(.headline) }
            ClubOpsGovernanceCopy.text("clubOpsGov.ban.consequence")
            ClubOpsGovernanceCopy.text("clubOpsGov.ban.reasonHint").font(.footnote).foregroundStyle(.secondary)
        case .unban:
            ClubOpsGovernanceCopy.text("clubOpsGov.unban.reasonHint").font(.footnote).foregroundStyle(.secondary)
        case .transferOwner:
            if let nickname { Text("clubOpsGov.transfer.title \(nickname)", tableName: "ClubOpsGovernance").font(.headline) }
            ClubOpsGovernanceCopy.text("clubOpsGov.transfer.hint")
            ClubOpsGovernanceCopy.text("clubOpsGov.transfer.reasonHint").font(.footnote).foregroundStyle(.secondary)
        case .report:
            // Mini 举报目标 card: type plus the optional entry-supplied name, never an internal id.
            // MP governance wxml drops 「请提交可核实的事实」; the button already says 填写事实.
            LabeledContent {
                if let name = ClubGovernanceReportPort.quotedName(seed["targetName"]?.string) {
                    Text(verbatim: name)
                }
            } label: {
                ClubOpsGovernanceCopy.text("clubOpsGov.report.targetType." + ClubGovernanceReportPort.typeKey(seed["targetType"]?.string))
            }.accessibilityIdentifier("clubOpsGov.report.target")
        case .appeal:
            ClubOpsGovernanceCopy.text("clubOpsGov.appeal.note")
        case .revokeRole:
            // CLB-roles-07: the three consequences live in the one confirm sheet (`ClubGovernanceConsequence.revokeRole`);
            // the form keeps only the title and the one-line effect.
            if let role = seed["roleName"]?.string { Text("clubOpsGov.roles.revoke.title \(role)", tableName: "ClubOpsGovernance").font(.headline) }
            ClubOpsGovernanceCopy.text("clubOpsGov.roles.revoke.body")
        default: EmptyView()
        }
    }
}

/// 7/30/90-day ban term. The draft turns the selection into an absolute epoch only when a review is prepared.
struct ClubOpsBanDurationPicker: View {
    @Binding var days: String
    var body: some View {
        Picker(selection: $days) {
            ForEach(ClubGovernanceFormDraft.banDayChoices, id: \.self) { value in
                Text("clubOpsGov.days \(value)", tableName: "ClubOpsGovernance").tag(String(value))
            }
        } label: { ClubOpsGovernanceCopy.text("clubOpsGov.duration") }
        .accessibilityIdentifier("club.gov.input.banDays")
    }
}

struct ClubOpsBanExpiryReview: View {
    let fields: [String: ClubGovernanceValue]
    var body: some View {
        if let days = fields["durationDays"]?.int, ClubGovernanceFormDraft.banDayChoices.contains(days) {
            LabeledContent {
                Text("clubOpsGov.days \(days)", tableName: "ClubOpsGovernance")
            } label: { ClubOpsGovernanceCopy.text("clubOpsGov.duration") }
            .accessibilityIdentifier("clubOpsGov.review.expiry")
        }
    }
}

/// Shown only inside the acknowledged receipt section, i.e. after a confirmed server acknowledgement.
struct ClubOpsGovernanceSuccess: View {
    let operation: ClubGovernanceMutation
    var body: some View {
        if let key = Self.key(operation) {
            ClubOpsGovernanceCopy.text(key).font(.headline).accessibilityIdentifier("clubOpsGov.success")
        }
    }
    static func key(_ operation: ClubGovernanceMutation) -> String? {
        switch operation {
        case .ban: return "clubOpsGov.success.ban"
        case .unban: return "clubOpsGov.success.unban"
        case .transferOwner: return "clubOpsGov.success.transfer"
        case .dissolve: return "clubOpsGov.success.dissolve"
        case .report, .appeal: return "clubOpsGov.success.case"
        case .assignRole: return "clubOpsGov.roles.success.assign"
        case .revokeRole: return "clubOpsGov.roles.success.revoke"
        default: return nil
        }
    }
}

/// VoiceOver says "Unknown" / "未知" for an unknown count instead of "dash".
func clubOpsGovSpokenCount(_ text: String) -> Text {
    text == "—" ? Text("growth.unknownValue") : Text(verbatim: text)
}
