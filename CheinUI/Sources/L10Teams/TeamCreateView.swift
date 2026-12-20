import SwiftUI
import CheinDesign
import CheinRoute

struct TeamCreateView: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.l10Router) private var router
    @EnvironmentObject private var session: L10Session

    @State private var phase: String
    @State private var activity: Int
    @State private var inviteOnly: Bool
    @State private var size: Int
    @State private var sheet: CreateSheet?
    @State private var showsPoster = false
    @State private var showsPosterShare = false

    private let tickets: [Ticket] = [
        Ticket(
            title: L10Word.topicName,
            subtitle: CheinCopy(zh: "12月13日 周六 19:30 · 标准单人票", en: "Sat, Dec 13 19:30 · Standard single ticket"),
            started: false
        ),
        Ticket(
            title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"),
            subtitle: CheinCopy(zh: "12月14日 10:00 · 已开场", en: "Dec 14 10:00 · started"),
            started: true
        )
    ]

    init(state: String) {
        _phase = State(initialValue: state)
        _activity = State(initialValue: state == "started" ? 1 : 0)
        _inviteOnly = State(initialValue: false)
        _size = State(initialValue: 4)
    }

    var body: some View {
        L10Scaffold(title: CheinCopy(zh: "发起组队", en: "Start a team"), collapsesTitle: true, teamPage: true, teamFooter: teamFooter) {
            VStack(alignment: .leading, spacing: 0) {
                if ["success", "no-ticket", "signed-out"].contains(phase) {
                    L10Text(copy: CheinCopy(zh: "发起组队", en: "Start a team"), style: .largeTitle, weight: .bold)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinSpace.side + CheinRadius.xs)
                }
                if phase == "signed-out" {
                    signedOut
                } else if phase == "no-ticket" {
                    noTicket
                } else if phase == "success" {
                    success
                } else {
                    form
                }
            }
            .padding(.bottom, 18)
        }
        .overlay {
            if let item = sheet {
                L10SheetChrome(onDismiss: {
                    sheet = nil
                    showsPoster = false
                    showsPosterShare = false
                }) {
                    sheetView(item)
                } above: {
                    posterLayers
                }
            } else {
                posterLayers
            }
        }
        .task(id: phase) { await advanceIfNeeded() }
    }

    @ViewBuilder
    private var posterLayers: some View {
        if showsPoster {
            L10SheetChrome(kind: .cover, onDismiss: {
                showsPoster = false
                showsPosterShare = false
            }) {
                L10PosterSheet(onLeave: {
                    sheet = nil
                    showsPoster = false
                    showsPosterShare = false
                }, showsShare: $showsPosterShare)
            } above: {
                if showsPosterShare {
                    L10SheetChrome(onDismiss: { showsPosterShare = false }) {
                        L10PosterShareSheet()
                    }
                }
            }
        }
    }

    private var teamFooter: AnyView? {
        switch phase {
        case "signed-out", "no-ticket": nil
        case "success": AnyView(TeamCreateCTABar { successActions })
        default: AnyView(TeamCreateCTABar { createAction })
        }
    }

    private var started: Bool {
        phase == "started" || tickets[activity].started
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 0) {
            L10Text(copy: CheinCopy(zh: "和队友一起出发", en: "Set out with your teammates"), style: .title1, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
            L10Text(
                copy: CheinCopy(
                    zh: "组队与否不影响活动举行，也不改变订单与退款规则。",
                    en: "Teaming up or not doesn’t affect whether the event goes ahead, or order and refund rules."
                ),
                style: .subhead,
                color: CheinColor.textSecondary
            )
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)

            L10SectionTitle(title: CheinCopy(zh: "场次", en: "Sessions"), compact: true)
            L10Card(radius: CheinRadius.m) {
                Button {
                    sheet = .activity
                } label: {
                    row(tickets[activity].title, tickets[activity].subtitle, chevron: true)
                }
                .buttonStyle(L10Press())
                .accessibilityLabel(Text(tickets[activity].title.text(lang)))
                .accessibilityValue(Text(tickets[activity].subtitle.text(lang)))
            }

            L10SectionTitle(title: CheinCopy(zh: "加入方式", en: "How to join"), compact: true)
            L10Card(radius: CheinRadius.m) {
                VStack(spacing: 0) {
                    if started {
                        HStack(alignment: .center, spacing: CheinRadius.s) {
                            VStack(alignment: .leading, spacing: L10TeamRow.labelSpacing) {
                                L10Text(copy: CheinCopy(zh: "仅邀请可加入", en: "Join by invite only"), style: .subhead, weight: .medium)
                                L10Text(
                                    copy: CheinCopy(zh: "场次已开始，只能建仅邀请队伍。", en: "The session has started, so you can only create invite-only teams."),
                                    style: .footnote,
                                    color: CheinColor.textSecondary
                                )
                            }
                            .padding(.vertical, L10TeamRow.verticalPadding)
                            Spacer(minLength: CheinRadius.xs)
                            L10Text(copy: CheinCopy(zh: "已锁定", en: "Locked"), style: .subhead, color: CheinColor.textSecondary)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: L10TeamRow.minimumHeight)
                    } else {
                        L10ToggleRow(
                            title: CheinCopy(zh: "仅邀请可加入", en: "Join by invite only"),
                            subtitle: inviteOnly
                                ? CheinCopy(zh: "只有拿到邀请码的人能加入", en: "Only people with the invite code can join")
                                : CheinCopy(zh: "默认公开：附近持本场票的玩家可以申请", en: "Public by default: nearby players with a ticket for this session can apply"),
                            isOn: $inviteOnly,
                            teamStyle: true
                        )
                    }
                    Divider().overlay(CheinColor.textTertiary)
                    Button {
                        sheet = .size
                    } label: {
                        HStack {
                            L10Text(copy: CheinCopy(zh: "叫上队友", en: "Invite teammates"), style: .subhead, weight: .medium)
                            Spacer(minLength: CheinRadius.xs)
                            L10Text(copy: sizeCopy(size), style: .subhead, color: CheinColor.textSecondary)
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: L10TeamRow.minimumHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L10Press())
                }
            }
            L10Foot(
                copy: CheinCopy(
                    zh: "建队这一刻选的公开 / 仅邀请，之后队长可以在队伍详情里随时切换。",
                    en: "The public/invite-only choice you make when creating the team can be changed anytime by the captain in team details."
                ),
                wide: true
            )
            .lineSpacing(2)

            if phase == "error" {
                L10InlineError(
                    title: CheinCopy(zh: "创建队伍失败，请稍后重试", en: "Couldn't create team. Try again later."),
                    detail: CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later"),
                    action: L10Word.retry
                ) {
                    phase = "submitting"
                }
                .padding(.top, CheinSpace.side)
            }
        }
    }

    @ViewBuilder private var createAction: some View {
        if phase == "submitting" {
            ProgressView()
                .tint(CheinColor.primaryText)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Capsule())
                .accessibilityLabel(Text(CheinCopy(zh: "正在创建队伍", en: "Creating the team").text(lang)))
        } else {
            CheinButton(createTitle.text(lang)) { phase = "submitting" }
        }
    }

    private var successActions: some View {
        HStack(spacing: CheinRadius.xs + CheinRadius.xs / 4) {
            L10IconPrimaryButton(title: L10Word.invite.text(lang), systemImage: "square.and.arrow.up") {
                sheet = .invite
            }
            .frame(maxWidth: .infinity)
            CheinButton(CheinCopy(zh: "进入队伍", en: "Join team").text(lang), kind: .secondary) {
                router.to(CheinLink.to("team-detail"), state: "normal")
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var success: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            VStack(spacing: CheinRadius.s) {
                Image(systemName: "checkmark")
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.success)
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .background(CheinColor.success.opacity(0.18), in: Circle())
                    .symbolEffect(.bounce, value: phase == "success")
                L10Text(copy: CheinCopy(zh: "队伍已创建", en: "Team created"), style: .title3, weight: .bold, alignment: .center)
                L10Text(copy: successDetail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            }
            .frame(maxWidth: .infinity)
            .padding(CheinSpace.sectionTop)
            .background {
                CheinRadius.continuous(CheinRadius.card)
                    .strokeBorder(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs)
            .padding(.top, CheinSpace.side)
            .l10Settle()

            if CheinData.samplesAllowed {
            L10Card(radius: CheinRadius.m) {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    L10Text(copy: CheinCopy(zh: "你的队伍邀请码", en: "Your team invite code"), style: .footnote, color: CheinColor.textSecondary)
                    HStack(spacing: CheinRadius.s) {
                        Text(L10Word.teamCode)
                            .font(.chein(.title2, weight: .bold))
                            .monospaced()
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: CheinRadius.xs)
                        L10CopyChip(title: L10Word.copy, done: L10Word.copied) {
                            L10Pasteboard.copy(L10Word.teamCode)
                            session.say(L10Word.codeCopied, lang)
                        }
                        .accessibilityLabel(Text(CheinCopy(zh: "复制邀请码", en: "Copy invite code").text(lang)))
                    }
                }
                .padding(CheinSpace.side)
            }
            }
        }
    }

    private var signedOut: some View {
        L10Status(
            title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
            detail: CheinCopy(zh: "登录后和朋友组队出发", en: "Sign in to team up with friends"),
            systemImage: "person",
            primary: L10Word.login,
            boxed: true,
            onPrimary: { router.to(CheinLink.to("login")) }
        )
    }

    private var noTicket: some View {
        L10Status(
            title: CheinCopy(zh: "还没有可以组队的场次", en: "No sessions to team up for yet"),
            detail: CheinCopy(zh: "买好一场活动的票，再叫上队友", en: "Buy tickets to an event first, then invite your teammates"),
            systemImage: "ticket",
            primary: CheinCopy(zh: "去看看活动", en: "See events"),
            boxed: true,
            onPrimary: { router.to(CheinLink.to("activity-list")) }
        )
    }

    private var createTitle: CheinCopy {
        CheinCopy(zh: "创建 \(size) 人队伍", en: "Create a \(size)-person team")
    }

    private var successDetail: CheinCopy {
        // Prototype: `${createMax} 人队伍 · ${inviteOnly ? '仅邀请' : '公开招募'}。…`; zz-en joins "4-person".
        let modeZH: String = inviteOnly ? "仅邀请" : "公开招募"
        let modeEN: String = inviteOnly ? "Invite only" : "Open recruitment"
        return CheinCopy(
            zh: "\(size) 人队伍 · \(modeZH)。把邀请码发给队友，他们就能加入。",
            en: "\(size)-person team · \(modeEN). Send the invite code to teammates so they can join."
        )
    }

    private func sizeCopy(_ count: Int) -> CheinCopy {
        CheinCopy(zh: "\(count) 人队伍", en: "\(count)-person team")
    }

    @ViewBuilder
    private func sheetView(_ item: CreateSheet) -> some View {
        switch item {
        case .activity:
            L10PickSheet(
                title: CheinCopy(zh: "为哪一场组队", en: "Which session to team up for"),
                rows: tickets.enumerated().map { index, ticket in
                    L10Pick(id: index, title: ticket.title, subtitle: ticket.subtitle)
                },
                selected: activity
            ) { index in
                withAnimation(CheinMotion.push) {
                    activity = index
                    phase = tickets[index].started ? "started" : "normal"
                }
            }
        case .size:
            L10PickSheet(
                title: CheinCopy(zh: "叫上队友", en: "Invite teammates"),
                rows: L10TeamLimits.sizes.map { count in
                    L10Pick(id: count, title: sizeCopy(count))
                },
                selected: size,
                hint: CheinCopy(zh: "选好人数后立即建队", en: "The team is created as soon as you pick a size")
            ) { count in
                size = count
                session.say(CheinCopy(zh: "\(count) 人队伍 · 准备创建", en: "\(count)-person team · Ready to create"), lang)
            }
        case .invite:
            L10InviteSheet(code: CheinData.samplesAllowed ? L10Word.teamCode : "", onCopy: {}, onLeave: {
                sheet = nil
                showsPoster = false
                showsPosterShare = false
            }, showsPoster: $showsPoster)
        }
    }

    private func row(_ title: CheinCopy, _ subtitle: CheinCopy, chevron: Bool) -> some View {
        HStack(spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: L10TeamRow.labelSpacing) {
                L10Text(copy: title, style: .subhead, weight: .medium)
                L10Text(copy: subtitle, style: .footnote, color: CheinColor.textSecondary)
            }
            .padding(.vertical, L10TeamRow.verticalPadding)
            Spacer(minLength: CheinRadius.xs)
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: L10TeamRow.minimumHeight)
        .contentShape(Rectangle())
    }

    private func advanceIfNeeded() async {
        guard phase == "submitting" else { return }
        try? await Task.sleep(nanoseconds: 1_100_000_000)
        guard !Task.isCancelled, phase == "submitting" else { return }
        withAnimation(CheinMotion.push) { phase = "success" }
        session.feel(.success)
    }
}

private struct Ticket {
    let title: CheinCopy
    let subtitle: CheinCopy
    let started: Bool
}

private enum CreateSheet: String, Identifiable {
    case activity, size, invite
    var id: String { rawValue }
}

/// Prototype `.clubs-b-cta`: sticky bottom action bar over a fade to the page ground.
fileprivate struct TeamCreateCTABar<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinRadius.xs)
            .frame(maxWidth: .infinity)
            .background {
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.ground.opacity(0), location: 0),
                        .init(color: CheinColor.ground, location: 0.4)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea(edges: .bottom)
            }
    }
}
