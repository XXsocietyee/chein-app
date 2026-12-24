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
    /// 队名 (zzzzz-forms-1219g `team-create`): the `error` state is the kit's field error, 「老」 under 2 characters.
    @State private var name: String
    @State private var sheet: CreateSheet?
    @State private var picking = false
    @State private var showsPoster = false
    @State private var showsHelp = false
    @State private var showsPosterShare = false
    /// Form kit `f-focused`: the 队名 field takes focus (keyboard up) when the page appears.
    @FocusState private var nameFocused: Bool
    private let focusesName: Bool
    /// Form kit `f-loading`: the primary holds its spinner (the preview does not advance to success).
    private let holdsLoading: Bool

    private let tickets: [Ticket] = [
        Ticket(
            title: L10Word.topicName,
            when: CheinCopy(zh: "12月13日 19:30", en: "Dec 13 19:30"),
            started: false
        ),
        Ticket(
            title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"),
            when: CheinCopy(zh: "12月14日 10:00", en: "Dec 14 10:00"),
            started: true
        )
    ]

    init(state: String) {
        let phase = Self.phase(for: state)
        _phase = State(initialValue: phase)
        _activity = State(initialValue: phase == "started" ? 1 : 0)
        _inviteOnly = State(initialValue: phase == "started")
        _size = State(initialValue: 4)
        _name = State(initialValue: Self.name(for: state))
        focusesName = state == "f-focused"
        holdsLoading = state == "f-loading"
    }

    /// zzzzz-forms-1219g `team-create` map: f-empty/f-focused/f-filled = the form, f-error = error, f-loading = submitting.
    private static func phase(for state: String) -> String {
        switch state {
        case "f-empty", "f-focused", "f-filled": "normal"
        case "f-error": "error"
        case "f-loading": "submitting"
        default: state
        }
    }

    /// 队名 per kit state: `st.v(st.error ? '老' : '老码头夜行队', '老码头')`.
    private static func name(for state: String) -> String {
        switch state {
        case "error", "f-error": "老"
        case "f-focused": "老码头"
        case "f-filled", "f-loading", "submitting", "success": "老码头夜行队"
        default: ""
        }
    }

    var body: some View {
        L10Scaffold(
            title: CheinCopy(zh: "发起组队", en: "Start a team"),
            collapsesTitle: true,
            teamPage: true,
            teamFooter: teamFooter,
            trailing: trailing
        ) {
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
        .l10CreateDock(showsForm) { createAction }
        .cheinInfoSheet(
            isPresented: $showsHelp,
            title: L10TeamCreateFields.helpTitle.text(lang),
            message: L10TeamCreateFields.help(sizes: L10TeamLimits.sizes).text(lang),
            button: CheinCopy(zh: "知道了", en: "Got it").text(lang)
        )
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
        .sheet(isPresented: $picking) {
            CheinSearchSheet(
                title: L10TeamCreateFields.sessionSheetTitle.text(lang),
                options: tickets.enumerated().map { index, ticket in
                    L10TeamCreateFields.sessionOption(id: String(index), title: ticket.title.text(lang), start: ticket.when.text(lang))
                },
                selectedID: String(activity),
                searchable: false
            ) { option in
                guard let index = Int(option.id), tickets.indices.contains(index) else { return }
                withAnimation(CheinMotion.push) {
                    activity = index
                    phase = tickets[index].started ? "started" : "normal"
                    if tickets[index].started { inviteOnly = true }
                }
            }
        }
        .task(id: phase) { await advanceIfNeeded() }
        .onAppear { if focusesName { nameFocused = true } }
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
        guard phase == "success" else { return nil }
        return AnyView(L10TeamCreatedFooter {
            router.to(CheinLink.to("team-detail"), state: "normal")
        })
    }

    /// The form states dock the white primary at the bottom (FORMS-REVOLUT); the others carry their own actions.
    private var showsForm: Bool {
        !["success", "no-ticket", "signed-out"].contains(phase)
    }

    private var trailing: AnyView? {
        if showsForm { return AnyView(helpButton) }
        if phase == "success", let code = sampleCode { return AnyView(L10TeamShareButton(title: name, code: code)) }
        return nil
    }

    private var helpButton: some View {
        Button { showsHelp = true } label: { Image(systemName: "questionmark") }
            .buttonStyle(CheinPaperCircleStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "组队说明", en: "About teams").text(lang)))
    }

    private var started: Bool {
        phase == "started" || tickets[activity].started
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 0) {
            L10TeamCreateFields(
                session: tickets[activity].title.text(lang),
                when: tickets[activity].when.text(lang),
                sizes: L10TeamLimits.sizes,
                size: $size,
                inviteOnly: $inviteOnly,
                started: started,
                busy: phase == "submitting",
                name: $name,
                nameError: phase == "error" ? L10TeamCreateFields.nameRule.error(for: name)?.text(lang) : nil,
                nameFocus: $nameFocused
            ) {
                picking = true
            }
        }
        .onChange(of: name) { _, _ in
            if phase == "error" { phase = "normal" }
        }
    }

    private var nameValid: Bool { L10TeamCreateFields.nameRule.error(for: name) == nil }

    private var createAction: some View {
        CheinCapsuleButton(
            L10TeamCreateFields.createCopy.text(lang),
            isLoading: phase == "submitting"
        ) {
            phase = "submitting"
        }
        // Form kit: the primary stays disabled until every required field is valid.
        .disabled(!nameValid && phase != "submitting")
    }

    private var success: some View {
        L10TeamCreated(size: size, inviteOnly: inviteOnly, code: sampleCode)
    }

    /// The `team-create@success` picture: a sample code in Debug only; Release shows the page without the card.
    private var sampleCode: String? {
        #if DEBUG
        return CheinData.samplesAllowed ? L10Word.teamCode : nil
        #else
        return nil
        #endif
    }

    private var signedOut: some View {
        L10TeamCreateSignedOut { router.to(CheinLink.to("login")) }
    }

    private var noTicket: some View {
        L10TeamCreateNoTicket { router.to(CheinLink.to("activity-list")) }
    }

    @ViewBuilder
    private func sheetView(_ item: CreateSheet) -> some View {
        switch item {
        case .invite:
            L10InviteSheet(code: CheinData.samplesAllowed ? L10Word.teamCode : "", onCopy: {}, onLeave: {
                sheet = nil
                showsPoster = false
                showsPosterShare = false
            }, showsPoster: $showsPoster)
        }
    }

    private func advanceIfNeeded() async {
        guard phase == "submitting", !holdsLoading else { return }
        try? await Task.sleep(nanoseconds: 1_100_000_000)
        guard !Task.isCancelled, phase == "submitting" else { return }
        withAnimation(CheinMotion.push) { phase = "success" }
        session.feel(.success)
    }
}

private struct Ticket {
    let title: CheinCopy
    /// Start time shown trailing in the 场次 field.
    let when: CheinCopy
    let started: Bool
}

private enum CreateSheet: String, Identifiable {
    case invite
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
                        .init(color: CheinPaper.ground.opacity(0), location: 0),
                        .init(color: CheinPaper.ground, location: 0.4)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea(edges: .bottom)
            }
    }
}

/// team.js `team-create` `success`, for the sample and the live page: the round check, 队伍已创建, size and mode,
/// and the invite-code card with 复制 when there is a code.
struct L10TeamCreated: View {
    let size: Int
    let inviteOnly: Bool
    let code: String?

    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L10Session
    @State private var appeared = false

    /// `${createMax} 人队伍 · ${inviteOnly ? '仅邀请' : '公开招募'}`.
    static func detail(size: Int, inviteOnly: Bool) -> CheinCopy {
        let modeZH: String = inviteOnly ? "仅邀请" : "公开招募"
        let modeEN: String = inviteOnly ? "Invite only" : "Open recruitment"
        return CheinCopy(zh: "\(size) 人队伍 · \(modeZH)", en: "\(size)-person team · \(modeEN)")
    }

    /// An empty code from the server counts as none.
    static func shownCode(_ code: String?) -> String? {
        guard let code else { return nil }
        let clean: String = code.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.isEmpty ? nil : clean
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            VStack(spacing: CheinRadius.s) {
                Image(systemName: "checkmark")
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.success)
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .background(CheinColor.success.opacity(0.18), in: Circle())
                    .symbolEffect(.bounce, value: appeared)
                L10Text(copy: CheinCopy(zh: "队伍已创建", en: "Team created"), style: .title3, weight: .bold, alignment: .center)
                L10Text(copy: Self.detail(size: size, inviteOnly: inviteOnly), style: .subhead, color: CheinPaper.ink2, alignment: .center)
            }
            .frame(maxWidth: .infinity)
            .padding(CheinSpace.sectionTop)
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs)
            .padding(.top, CheinSpace.side)
            .l10Settle()

            if let code = Self.shownCode(code) {
                codeCard(code)
            }
        }
        .onAppear { appeared = true }
    }

    private func codeCard(_ code: String) -> some View {
        L10Card(radius: CheinRadius.m) {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L10Text(copy: CheinCopy(zh: "你的队伍邀请码", en: "Your team invite code"), style: .footnote, color: CheinPaper.ink3)
                HStack(spacing: CheinRadius.s) {
                    Text(verbatim: code)
                        .font(.chein(.title2, weight: .bold))
                        .monospaced()
                        .tracking(1)
                        .foregroundStyle(CheinPaper.ink)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinRadius.xs)
                    L10CopyChip(title: L10Word.copy, done: L10Word.copied) {
                        L10Pasteboard.copy(code)
                        session.say(L10Word.codeCopied, lang)
                    }
                    .accessibilityLabel(Text(CheinCopy(zh: "复制邀请码", en: "Copy invite code").text(lang)))
                }
            }
            .padding(CheinSpace.side)
        }
    }
}

/// `.clubs-b-cta` with the one primary 进入队伍 (inviting lives on the toolbar's share).
struct L10TeamCreatedFooter: View {
    let onOpen: () -> Void

    @Environment(\.cheinLang) private var lang

    var body: some View {
        TeamCreateCTABar {
            CheinButton(CheinCopy(zh: "进入队伍", en: "Open team").text(lang)) { onOpen() }
                .accessibilityIdentifier("l10.team-create.open")
        }
    }
}

/// The team's join code as text for the system share sheet (created page and 队伍详情).
enum L10TeamShare {
    static func text(title: String, code: String) -> CheinCopy {
        let name: String = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty {
            return CheinCopy(zh: "加入我的队伍，加入码 \(code)", en: "Join my team — code \(code)")
        }
        return CheinCopy(zh: "加入我的队伍「\(name)」，加入码 \(code)", en: "Join my team \(name) — code \(code)")
    }
}

/// zz-invite-1219d `team-detail` nav: ＋ 邀请队友 while people can still join (and on the created page), otherwise the
/// share icon 分享. Both share `L10TeamShare.text` through the system share sheet.
struct L10TeamShareButton: View {
    let title: String
    let code: String
    var recruiting = true

    @Environment(\.cheinLang) private var lang

    var body: some View {
        ShareLink(item: L10TeamShare.text(title: title, code: code).text(lang)) {
            Image(systemName: Self.symbol(recruiting: recruiting))
        }
        .buttonStyle(CheinPaperCircleStyle())
        .accessibilityLabel(Text(Self.label(recruiting: recruiting).text(lang)))
    }

    static func symbol(recruiting: Bool) -> String {
        recruiting ? "plus" : "square.and.arrow.up"
    }

    static func label(recruiting: Bool) -> CheinCopy {
        recruiting ? L10Word.invite : L10Word.share
    }
}

/// 发起组队 on the form kit (FORMS-REVOLUT, parity 12-20): large title + one-line subtitle, the 场次 picker field,
/// 队伍人数 as a segmented choice and the 仅邀请可加入 switch field. The page docks 创建队伍 at the bottom.
/// team.js `ui.signedOut({ detail: '登录后和朋友组队出发' })`: the preview and the live page's signed-out read.
struct L10TeamCreateSignedOut: View {
    let onLogin: () -> Void

    var body: some View {
        L10Status(
            title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
            detail: CheinCopy(zh: "登录后和朋友组队出发", en: "Sign in to team up with friends"),
            systemImage: "person.fill",
            primary: L10Word.login,
            onPrimary: onLogin
        )
    }
}

struct L10TeamCreateFields: View {
    static let createCopy = CheinCopy(zh: "创建队伍", en: "Create team")
    static let helpTitle = CheinCopy(zh: "组队规则", en: "Team rules")
    static let sessionSheetTitle = CheinCopy(zh: "选择场次", en: "Choose a session")

    /// forms 1219g help, kept to what the server does: sizes from the server, each member on their own ticket, and
    /// refunds never touch the team (the team ending when the game ends is left out: the server ends it at other times).
    static func help(sizes: [Int]) -> CheinCopy {
        let allowed: [Int] = sizes.isEmpty ? L10TeamLimits.sizes : sizes
        let low: Int = allowed.min() ?? 2
        let high: Int = allowed.max() ?? low
        let rangeZH: String = low == high ? "\(low)" : "\(low)–\(high)"
        let rangeEN: String = low == high ? "\(low) people" : "\(low)–\(high) people"
        return CheinCopy(
            zh: "一支队伍 \(rangeZH) 人；队员各自持票，退款互不影响。",
            en: "A team has \(rangeEN). Each member holds their own ticket; one refund doesn't affect the others."
        )
    }

    /// The session picker's rows: the title, and the start time at the trailing edge when there is one.
    static func sessionOption(id: String, title: String, start: String?) -> CheinPickerOption {
        let time: String = (start ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return CheinPickerOption(id: id, title: title, code: time.isEmpty ? nil : time)
    }

    let session: String?
    var when: String?
    let sizes: [Int]
    @Binding var size: Int
    @Binding var inviteOnly: Bool
    var started = false
    var busy = false
    /// 队名 field; nil on the live page (/api/team/create takes no name yet).
    var name: Binding<String>?
    var nameError: String?
    /// Focus of the 队名 field (form kit `f-focused`); nil lets the field own its focus.
    var nameFocus: FocusState<Bool>.Binding?
    let onPickSession: () -> Void

    static let nameLimit = 12
    static let nameRule = CheinFieldRule(
        minLength: 2,
        maxLength: nameLimit,
        message: CheinCopy(zh: "至少 2 个字", en: "At least 2 characters")
    )

    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
            CheinFormHeader(
                CheinCopy(zh: "发起组队", en: "Start a team").text(lang),
                subtitle: CheinCopy(zh: "和队友一起出发 · 不影响订单与退款", en: "Set out together · orders and refunds unchanged").text(lang)
            )
            .padding(.bottom, CheinFormMetrics.titleToFirstField - CheinFormMetrics.fieldGap)

            CheinPickerField(
                CheinCopy(zh: "场次", en: "Session").text(lang),
                value: session,
                code: when,
                action: onPickSession
            )
            .disabled(busy)

            if let name {
                CheinTextField(
                    CheinCopy(zh: "队名", en: "Team name").text(lang),
                    text: name,
                    limit: Self.nameLimit,
                    rule: Self.nameRule,
                    error: nameError,
                    submitLabel: .done,
                    focus: nameFocus
                )
                .disabled(busy)
            }

            if sizes.count > 1 {
                CheinFormGroupTitle(sizeTitle)
                CheinSegmentedChoice(sizeTitle, selection: $size, options: sizeOptions)
                    .disabled(busy)
            }

            if started {
                L10TeamLockedField(
                    title: Self.inviteTitle.text(lang),
                    subtitle: Self.startedDetail.text(lang),
                    value: Self.lockedValue.text(lang)
                )
            } else {
                CheinToggleField(
                    Self.inviteTitle.text(lang),
                    subtitle: Self.toggleDetail.text(lang),
                    isOn: $inviteOnly
                )
                .disabled(busy)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    static let inviteTitle = CheinCopy(zh: "仅邀请可加入", en: "Join by invite only")
    static let toggleDetail = CheinCopy(zh: "关闭后，附近持票玩家可申请", en: "When off, nearby ticket holders can apply")
    static let startedDetail = CheinCopy(zh: "场次已开始", en: "Session has started")
    static let lockedValue = CheinCopy(zh: "已锁定", en: "Locked")

    private var sizeTitle: String {
        CheinCopy(zh: "队伍人数", en: "Team size").text(lang)
    }

    private var sizeOptions: [(Int, String)] {
        sizes.map { count in
            (count, CheinCopy(zh: "\(count) 人", en: "\(count)").text(lang))
        }
    }
}

/// team.js `started`: 仅邀请可加入 as a static row, 场次已开始 under it and 已锁定 at the trailing edge (no switch).
struct L10TeamLockedField: View {
    let title: String
    let subtitle: String
    let value: String

    @Environment(\.cheinPalette) private var palette
    @Environment(\.cheinSheetDepth) private var depth
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Accessibility sizes: 已锁定 goes under the lines and the capsule becomes a rounded field, so its ends do not
        // crowd tall text. The normal size is unchanged.
        let stacked: Bool = typeSize.isAccessibilitySize
        let layout: AnyLayout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 10))
        let shape: AnyShape = stacked
            ? AnyShape(RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
            : AnyShape(Capsule(style: .continuous))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.chein(.body)).foregroundStyle(palette.textPrimary)
                Text(subtitle).font(.chein(.footnote)).foregroundStyle(palette.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(value)
                .font(.chein(.subhead))
                .foregroundStyle(palette.textSecondary)
        }
        .padding(.leading, CheinFormMetrics.fieldInset)
        .padding(.trailing, CheinFormMetrics.fieldInset)
        .padding(.vertical, stacked ? 12 : 8)
        .frame(minHeight: CheinFormMetrics.fieldHeight)
        .background(palette.fieldRest(inSheet: depth > 0), in: shape)
        .accessibilityElement(children: .combine)
    }
}

/// team.js `no-ticket`: the preview and both empty cases of the live page.
struct L10TeamCreateNoTicket: View {
    let onEvents: () -> Void

    var body: some View {
        L10Status(
            title: CheinCopy(zh: "还没有可以组队的场次", en: "No sessions to team up for yet"),
            detail: CheinCopy(zh: "买好一场活动的票，再叫上队友", en: "Buy a ticket to an event, then bring your teammates"),
            systemImage: "ticket.fill",
            primary: CheinCopy(zh: "去看看活动", en: "See events"),
            onPrimary: onEvents
        )
    }
}

extension View {
    /// Docks the form kit's bottom actions only while the page shows its form.
    @ViewBuilder
    func l10CreateDock<Dock: View>(_ shown: Bool, @ViewBuilder _ dock: () -> Dock) -> some View {
        if shown {
            cheinFormDock(dock)
        } else {
            self
        }
    }
}
