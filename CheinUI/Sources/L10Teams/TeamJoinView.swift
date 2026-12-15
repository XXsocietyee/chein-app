import SwiftUI
import CheinDesign

struct TeamJoinView: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.l10Router) private var router
    @EnvironmentObject private var session: L10Session

    @State private var phase: String
    @State private var code = ""
    @State private var lookupTask: Task<Void, Never>?
    @State private var reloading = false

    init(state: String) {
        _phase = State(initialValue: state)
        if state == "code-error" {
            _code = State(initialValue: "TEAM-0000")
        }
    }

    var body: some View {
        L10Scaffold {
            VStack(alignment: .leading, spacing: 0) {
                L10Text(copy: CheinCopy(zh: "加入队伍", en: "Join team"), style: .title1, weight: .bold)
                    .padding(.horizontal, CheinSpace.side)
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if phase == "code-entry" || phase == "code-error" {
                TeamJoinCTABar { nextButton }
            }
        }
        .onDisappear { cancelLookup() }
        .task(id: phase) { await advanceIfNeeded() }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case "loading":
            L10Skeleton(detail: true)
            L10Foot(copy: CheinCopy(zh: "正在读取队伍邀请", en: "Loading team invitation"), align: .center)
        case "missing-param":
            gate(
                CheinCopy(zh: "邀请链接不完整", en: "Invite link is incomplete"),
                CheinCopy(zh: "请从队长分享的邀请重新进入", en: "Re-enter from the invite your captain shared"),
                "exclamationmark.triangle"
            )
        case "expired":
            gate(
                CheinCopy(zh: "邀请已失效", en: "Invite expired"),
                CheinCopy(zh: "请让队长重新分享", en: "Ask the captain to share again"),
                "clock"
            )
        case "error":
            L10Status(
                title: CheinCopy(zh: "网络没连上", en: "Not connected to the network"),
                detail: CheinCopy(zh: "检查网络连接后重试", en: "Check your network connection and retry"),
                systemImage: "exclamationmark.triangle",
                primary: L10Word.reload,
                boxed: true,
                busy: reloading,
                onPrimary: reload
            )
        case "code-entry", "code-error":
            codeEntry
        default:
            preview
        }
    }

    private var codeEntry: some View {
        let failed = phase == "code-error"
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L10Text(copy: L10Word.joinCodeLabel, style: .footnote, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                TextField(CheinCopy(zh: "粘贴队长给的加入码", en: "Paste the join code from your captain").text(lang), text: $code)
                    .lineLimit(1)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    #if os(iOS)
                    .textInputAutocapitalization(.characters)
                    #endif
                    .autocorrectionDisabled()
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .overlay(
                        CheinRadius.continuous(CheinRadius.m)
                            .strokeBorder(failed ? CheinColor.destructive : Color.clear)
                    )
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityLabel(Text(L10Word.joinCodeLabel.text(lang)))
                    .onChange(of: code) { _, next in
                        cancelLookup()
                        if next.count > 40 { code = String(next.prefix(40)) }
                    }
                L10Text(
                    copy: failed
                        ? CheinCopy(zh: "加入码不对，检查一下再输", en: "Wrong join code. Check and try again.")
                        : CheinCopy(zh: "加入码在队长分享的邀请卡片上", en: "The join code is on the invite card shared by the team leader"),
                    style: .footnote,
                    color: failed ? CheinColor.destructive : CheinColor.textTertiary
                )
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.top, CheinRadius.s)

            L10MiniButton(title: CheinCopy(zh: "粘贴", en: "Paste").text(lang)) {
                code = L10Word.teamCode
                session.say(CheinCopy(zh: "已从剪贴板粘贴", en: "Pasted from clipboard"), lang)
            }
            .padding(.horizontal, CheinSpace.side)

        }
    }

    /// Prototype code-entry: 下一步 sits in the sticky `.clubs-b-cta` bar, disabled until a code is typed.
    private var nextButton: some View {
        let hasCode = !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return L10FormButton(
            title: CheinCopy(zh: "下一步", en: "Next"),
            isComplete: hasCode,
            missing: CheinCopy(zh: "还差加入码", en: "Need Join code")
        ) {
            lookup()
        }
        .disabled(!hasCode || lookupTask != nil)
        .accessibilityLabel(Text(CheinCopy(zh: "用加入码查找队伍", en: "Find a team with a join code").text(lang)))
    }

    private var seats: Int {
        switch phase {
        case "full": return 4
        case "joined": return 3
        default: return 2
        }
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 0) {
            L10Text(copy: CheinCopy(zh: "探索者的队伍", en: "Explorer's team"), style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs)
            L10Card {
                VStack(spacing: CheinSpace.side) {
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        HStack(spacing: CheinRadius.s) {
                            ForEach(0..<4, id: \.self) { index in
                                let filled = index < seats
                                Image(systemName: filled ? "person" : "plus")
                                    .font(.chein(.body, weight: .semibold))
                                    .foregroundStyle(filled ? CheinColor.textPrimary : CheinColor.textTertiary)
                                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                    .background(filled ? CheinColor.secondaryFill : Color.clear, in: Circle())
                                    .overlay {
                                        if !filled {
                                            Circle().strokeBorder(
                                                CheinColor.textTertiary,
                                                style: StrokeStyle(dash: [CheinRadius.xs, CheinRadius.xs])
                                            )
                                        }
                                    }
                                    .contentTransition(.symbolEffect(.replace))
                                    .l10Settle(index: index)
                                    .accessibilityLabel(Text(filled
                                        ? CheinCopy(zh: "已有队员", en: "Taken seat").text(lang)
                                        : CheinCopy(zh: "空位", en: "Open seat").text(lang)))
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    HStack {
                        stat(CheinCopy(zh: "\(seats)/4", en: "\(seats)/4"), CheinCopy(zh: "当前成员", en: "Current members"))
                        stat(
                            CheinCopy(zh: "公开招募", en: "Open recruitment"),
                            CheinCopy(zh: "加入方式", en: "How to join")
                        )
                    }
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        HStack(spacing: CheinRadius.xs) {
                            Image(systemName: "clock")
                                .font(.chein(.footnote))
                            L10Text(copy: CheinCopy(zh: "邀请 3 天后失效", en: "Invite expires in 3 days"), style: .footnote, color: CheinColor.textSecondary)
                        }
                        .foregroundStyle(CheinColor.textSecondary)
                        Spacer(minLength: 0)
                    }
                }
                .padding(CheinSpace.side)
            }
            .padding(.top, CheinSpace.side)

            if phase == "join-error" {
                L10InlineError(
                    title: CheinCopy(zh: "暂时不能加入这支队伍", en: "Can't join this team right now"),
                    detail: CheinCopy(zh: "你的申请已被拒绝", en: "Your request was declined"),
                    action: L10Word.back
                ) { router.back() }
                .padding(.top, CheinSpace.side)
            }
            if phase == "ticket-required" {
                L10Foot(
                    copy: CheinCopy(zh: "需要先买这一场的票", en: "Buy a ticket for this session first"),
                    tone: .warn,
                    align: .center
                )
            }
            cta
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
        }
    }

    @ViewBuilder
    private var cta: some View {
        switch phase {
        case "joined":
            CheinButton(CheinCopy(zh: "查看队伍", en: "View team").text(lang)) {
                router.to(CheinLink.to("team-detail"), state: "member")
            }
            .accessibilityLabel(Text(CheinCopy(zh: "查看已加入的队伍", en: "View joined teams").text(lang)))
        case "ticket-required":
            CheinButton(CheinCopy(zh: "去买这一场的票", en: "Buy tickets for this session").text(lang)) {
                router.to(CheinLink.to("activity-detail"), params: ["id": "a1"])
            }
        case "full":
            CheinButton(
                CheinCopy(zh: "队伍已满", en: "Team is full").text(lang),
                kind: .secondary,
                enabled: false,
                disabledReason: CheinCopy(zh: "队伍已满", en: "Team is full").text(lang)
            ) {}
        case "ended":
            CheinButton(
                CheinCopy(zh: "队伍已结束", en: "Team ended").text(lang),
                kind: .secondary,
                enabled: false,
                disabledReason: CheinCopy(zh: "队伍已结束", en: "Team ended").text(lang)
            ) {}
        case "joining":
            HStack(spacing: CheinRadius.s) {
                ProgressView()
                    .tint(CheinColor.primaryText)
                Text(CheinCopy(zh: "加入中…", en: "Joining…").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.primaryFill, in: Capsule())
            .opacity(0.72)
            .accessibilityElement(children: .combine)
        case "join-error":
            CheinButton(
                CheinCopy(zh: "接受邀请并加入", en: "Accept invitation and join").text(lang),
                enabled: false,
                disabledReason: CheinCopy(zh: "你的申请已被拒绝", en: "Your request was declined").text(lang)
            ) {}
        default:
            CheinButton(CheinCopy(zh: "接受邀请并加入", en: "Accept invitation and join").text(lang)) {
                phase = "joining"
            }
        }
    }

    private func gate(_ title: CheinCopy, _ detail: CheinCopy, _ symbol: String) -> some View {
        L10Status(
            title: title,
            detail: detail,
            systemImage: symbol,
            primary: L10Word.backPrevious,
            primaryKind: .secondary,
            boxed: true,
            onPrimary: { router.back() }
        )
    }

    private func reload() {
        guard !reloading else { return }
        reloading = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            reloading = false
            phase = "normal"
        }
    }

    private func stat(_ value: CheinCopy, _ label: CheinCopy) -> some View {
        VStack(spacing: CheinRadius.xs) {
            L10Text(copy: value, style: .body, weight: .bold, alignment: .center)
            L10Text(copy: label, style: .caption, color: CheinColor.textTertiary, alignment: .center)
        }
        .frame(maxWidth: .infinity)
    }

    private func cancelLookup() {
        lookupTask?.cancel()
        lookupTask = nil
    }

    private func lookup() {
        guard lookupTask == nil else { return }
        let submittedCode = code
        let typed = submittedCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !typed.isEmpty else { return }
        session.say(CheinCopy(zh: "正在查找队伍…", en: "Finding teams…"), lang)
        lookupTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard !Task.isCancelled else { return }
            lookupTask = nil
            guard code == submittedCode, phase == "code-entry" || phase == "code-error" else { return }
            withAnimation(CheinMotion.push) {
                phase = typed == L10Word.teamCode ? "normal" : "code-error"
            }
            if phase == "code-error" { session.feel(.error) }
        }
    }

    private func advanceIfNeeded() async {
        guard phase == "joining" else { return }
        try? await Task.sleep(nanoseconds: 1_100_000_000)
        guard !Task.isCancelled, phase == "joining" else { return }
        withAnimation(CheinMotion.pop) { phase = "joined" }
        session.feel(.success)
        session.say(CheinCopy(zh: "已加入队伍", en: "Joined the team"), lang)
    }
}

/// Prototype `.clubs-b-cta`: sticky bottom action bar over a fade to the page ground.
fileprivate struct TeamJoinCTABar<Content: View>: View {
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
