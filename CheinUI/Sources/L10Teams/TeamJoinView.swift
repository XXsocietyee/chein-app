import SwiftUI
import CheinDesign
import CheinRoute
#if canImport(UIKit)
import UIKit
#endif

struct TeamJoinView: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.l10Router) private var router
    @EnvironmentObject private var session: L10Session

    @State private var phase: String
    @State private var code = ""
    @State private var lookupTask: Task<Void, Never>?
    @State private var reloading = false
    /// Live mode: the team the typed code resolved to.
    @State private var invite: L10InvitePreviewData?
    /// Live mode: the server's reason for a refused code, shown under the field.
    @State private var codeMessage: String?
    /// Live mode: the server's reason for a refused join.
    @State private var joinMessage: String?
    /// Live mode: the code of the last lookup, for 重新加载.
    @State private var lastCode = ""
    /// Nil in previews, CheinHost and tests: the prototype sample stays.
    private let live: L10TeamsData?

    init(state: String, live: L10TeamsData? = nil) {
        self.live = live
        _phase = State(initialValue: state)
        if state == "code-error" && live == nil {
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
        case "invite-expired":
            gate(
                CheinCopy(zh: "邀请已过期", en: "Invite expired"),
                CheinCopy(zh: "请让队长重新分享", en: "Ask the captain to share again"),
                "clock"
            )
        case "legacy-link":
            gate(
                CheinCopy(zh: "邀请链接已升级", en: "Invite link has been upgraded"),
                CheinCopy(zh: "请从队长分享的邀请重新进入", en: "Re-enter from the invite your captain shared"),
                "exclamationmark.triangle"
            )
        case "denied":
            L10Status(
                title: CheinCopy(zh: "当前邀请无法查看", en: "This invite can't be viewed"),
                systemImage: "lock",
                primary: L10Word.backPrevious,
                boxed: true,
                onPrimary: { router.back() }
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
                        ? codeFailureCopy
                        : CheinCopy(zh: "加入码在队长分享的邀请卡片上", en: "The join code is on the invite card shared by the team leader"),
                    style: .footnote,
                    color: failed ? CheinColor.destructive : CheinColor.textTertiary
                )
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.top, CheinRadius.s)

            L10MiniButton(title: CheinCopy(zh: "粘贴", en: "Paste").text(lang)) {
                if live != nil {
                    pasteFromClipboard()
                    return
                }
                guard CheinData.samplesAllowed else {
                    pasteFromClipboard()
                    return
                }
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

    private var codeFailureCopy: CheinCopy {
        if let codeMessage, !codeMessage.isEmpty {
            return CheinCopy(zh: codeMessage, en: codeMessage)
        }
        return CheinCopy(zh: "加入码不对，检查一下再输", en: "Wrong join code. Check and try again.")
    }

    private func pasteFromClipboard() {
        #if canImport(UIKit)
        let pasted: String = UIPasteboard.general.string ?? ""
        #else
        let pasted: String = ""
        #endif
        let trimmed = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            session.say(CheinCopy(zh: "剪贴板里没有加入码", en: "No join code on the clipboard"), lang)
            return
        }
        code = String(trimmed.prefix(40))
        session.say(CheinCopy(zh: "已从剪贴板粘贴", en: "Pasted from clipboard"), lang)
    }

    /// Seat circles: the live team size (2…8), otherwise the prototype's 4.
    private var seatTotal: Int {
        guard live != nil, let max = invite?.maxMembers else { return 4 }
        return min(8, Swift.max(2, max))
    }

    private var teamTitle: CheinCopy {
        if live != nil, let invite, !invite.title.isEmpty {
            return CheinCopy(zh: invite.title, en: invite.title)
        }
        return CheinCopy(zh: "探索者的队伍", en: "Explorer's team")
    }

    private var seatsText: CheinCopy {
        if live != nil {
            guard let joined = invite?.joinedCount else { return CheinCopy(zh: "—", en: "—") }
            if let max = invite?.maxMembers { return CheinCopy(zh: "\(joined)/\(max)", en: "\(joined)/\(max)") }
            return CheinCopy(zh: "\(joined)", en: "\(joined)")
        }
        return CheinCopy(zh: "\(seats)/4", en: "\(seats)/4")
    }

    private var modeText: CheinCopy {
        if live != nil {
            switch invite?.publicRecruitment {
            case .some(true): return CheinCopy(zh: "公开招募", en: "Open recruitment")
            case .some(false): return CheinCopy(zh: "仅邀请", en: "Invite only")
            case .none: return CheinCopy(zh: "—", en: "—")
            }
        }
        return CheinCopy(zh: "公开招募", en: "Open recruitment")
    }

    private var expiryText: CheinCopy? {
        if live != nil {
            guard let text = invite?.inviteExpiresText, !text.isEmpty else { return nil }
            return CheinCopy(zh: "邀请 \(text) 失效", en: "Invite expires \(text)")
        }
        return CheinCopy(zh: "邀请 3 天后失效", en: "Invite expires in 3 days")
    }

    private var seats: Int {
        if live != nil {
            let joined: Int = invite?.joinedCount ?? 0
            return phase == "joined" && invite?.status != .member ? min(seatTotal, joined + 1) : min(seatTotal, joined)
        }
        switch phase {
        case "full": return 4
        case "joined": return 3
        default: return 2
        }
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 0) {
            L10Text(copy: teamTitle, style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs)
            L10Card {
                VStack(spacing: CheinSpace.side) {
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        HStack(spacing: CheinRadius.s) {
                            ForEach(0..<seatTotal, id: \.self) { index in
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
                        stat(seatsText, CheinCopy(zh: "当前成员", en: "Current members"))
                        stat(
                            modeText,
                            CheinCopy(zh: "加入方式", en: "How to join")
                        )
                    }
                    if let expiryText {
                        HStack(spacing: 0) {
                            Spacer(minLength: 0)
                            HStack(spacing: CheinRadius.xs) {
                                Image(systemName: "clock")
                                    .font(.chein(.footnote))
                                L10Text(copy: expiryText, style: .footnote, color: CheinColor.textSecondary)
                            }
                            .foregroundStyle(CheinColor.textSecondary)
                            Spacer(minLength: 0)
                        }
                    }
                }
                .padding(CheinSpace.side)
            }
            .padding(.top, CheinSpace.side)

            if phase == "stale" {
                L10InlineError(
                    title: CheinCopy(zh: "邀请状态暂未更新", en: "Invite status not updated"),
                    detail: CheinCopy(zh: "已保留上次确认的邀请信息", en: "Showing the last confirmed invite"),
                    action: L10Word.retry
                ) { phase = "normal" }
                .padding(.top, CheinSpace.side)
            }
            if let blocker = joinBlocker {
                L10Foot(copy: blocker, tone: .warn, align: .center)
            }
            if phase == "join-error" {
                L10InlineError(
                    title: CheinCopy(zh: "暂时不能加入这支队伍", en: "Can't join this team right now"),
                    detail: joinFailureCopy,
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
                if live != nil {
                    // The invitation read carries no verified activity id; the activity lane asks for its own.
                    router.to(CheinLink.to("activity-detail"))
                } else {
                    router.to(CheinLink.to("activity-detail"), params: ["id": "a1"])
                }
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
                disabledReason: joinFailureCopy.text(lang)
            ) {}
        case "under-review", "not-public", "applied":
            CheinButton(
                (joinBlocker ?? CheinCopy(zh: "暂时不能加入", en: "Can't join right now")).text(lang),
                kind: .secondary,
                enabled: false,
                disabledReason: (joinBlocker ?? CheinCopy(zh: "暂时不能加入", en: "Can't join right now")).text(lang)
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

    private var joinBlocker: CheinCopy? {
        switch phase {
        case "under-review": CheinCopy(zh: "队伍审核中", en: "Team under review")
        case "not-public": CheinCopy(zh: "队伍不公开招募", en: "Team isn't recruiting publicly")
        case "applied": CheinCopy(zh: "申请审核中", en: "Application under review")
        default: nil
        }
    }

    private var joinFailureCopy: CheinCopy {
        if let joinMessage, !joinMessage.isEmpty {
            return CheinCopy(zh: joinMessage, en: joinMessage)
        }
        return CheinCopy(zh: "你的申请已被拒绝", en: "Your request was declined")
    }

    private func reload() {
        guard !reloading else { return }
        reloading = true
        Task { @MainActor in
            if live != nil {
                let again = lastCode
                if again.isEmpty {
                    reloading = false
                    withAnimation(CheinMotion.push) { phase = "code-entry" }
                    return
                }
                await liveLookUp(again)
                reloading = false
                return
            }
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
        if live != nil {
            lookupTask = Task { @MainActor in
                await liveLookUp(submittedCode)
                lookupTask = nil
            }
            return
        }
        lookupTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard !Task.isCancelled else { return }
            lookupTask = nil
            guard code == submittedCode, phase == "code-entry" || phase == "code-error" else { return }
            withAnimation(CheinMotion.push) {
                phase = CheinData.samplesAllowed && typed == L10Word.teamCode ? "normal" : "code-error"
            }
            if phase == "code-error" { session.feel(.error) }
        }
    }

    // MARK: Live data

    private func liveLookUp(_ submitted: String) async {
        guard let live else { return }
        lastCode = submitted
        let result: L10InviteLookupResult = await live.lookUpInvite(code: submitted)
        guard !Task.isCancelled else { return }
        // A newer edit of the field wins over this answer.
        if phase == "code-entry" || phase == "code-error" {
            guard code == submitted else { return }
        }
        switch result {
        case .found(let found):
            codeMessage = nil
            joinMessage = nil
            invite = found
            withAnimation(CheinMotion.push) { phase = Self.livePhase(found) }
        case .wrongCode(let message):
            codeMessage = message
            withAnimation(CheinMotion.push) { phase = "code-error" }
            session.feel(.error)
        case .signedOut:
            session.say(CheinCopy(zh: "登录后才能加入队伍", en: "Sign in to join a team"), lang)
            router.to(CheinLink.to("login"))
        case .failed(let message):
            if phase == "code-entry" || phase == "code-error" {
                codeMessage = message ?? CheinCopy(zh: "网络没连上，检查网络后重试", en: "Not connected. Check your network and retry.").text(lang)
                withAnimation(CheinMotion.push) { phase = "code-error" }
                session.feel(.error)
            } else {
                withAnimation(CheinMotion.push) { phase = "error" }
            }
        }
    }

    private static func livePhase(_ found: L10InvitePreviewData) -> String {
        if found.status == .member { return "joined" }
        if found.expired { return "expired" }
        switch found.status {
        case .full: return "full"
        case .ended: return "ended"
        default: break
        }
        return found.ticketRequired ? "ticket-required" : "normal"
    }

    private func liveJoin() async {
        guard let live, let invite else {
            withAnimation(CheinMotion.push) { phase = "code-entry" }
            return
        }
        let result: L10TeamJoinResult = await live.joinTeam(teamID: invite.teamID, code: invite.code)
        guard !Task.isCancelled, phase == "joining" else { return }
        switch result {
        case .joined:
            withAnimation(CheinMotion.pop) { phase = "joined" }
            session.feel(.success)
            session.say(CheinCopy(zh: "已加入队伍", en: "Joined the team"), lang)
        case .ticketRequired:
            withAnimation(CheinMotion.push) { phase = "ticket-required" }
            session.feel(.warning)
        case .full:
            withAnimation(CheinMotion.push) { phase = "full" }
            session.feel(.warning)
        case .ended:
            withAnimation(CheinMotion.push) { phase = "ended" }
            session.feel(.warning)
        case .rejected(let message):
            joinMessage = message
            withAnimation(CheinMotion.push) { phase = "join-error" }
            session.feel(.error)
        case .notSent:
            joinMessage = CheinCopy(zh: "暂时不能加入，请稍后再试", en: "Can't join right now. Try again later.").text(lang)
            withAnimation(CheinMotion.push) { phase = "join-error" }
            session.feel(.error)
        case .unknown:
            joinMessage = CheinCopy(zh: "结果还没确认，稍后在我的队伍里看看", en: "Result not confirmed yet. Check My teams later.").text(lang)
            withAnimation(CheinMotion.push) { phase = "join-error" }
            session.feel(.warning)
        case .signedOut:
            withAnimation(CheinMotion.push) { phase = "normal" }
            router.to(CheinLink.to("login"))
        }
    }

    private func advanceIfNeeded() async {
        guard phase == "joining" else { return }
        if live != nil {
            await liveJoin()
            return
        }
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
