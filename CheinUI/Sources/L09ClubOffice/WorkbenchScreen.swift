import CheinDesign
import CheinRoute
import SwiftUI

/// `club-workbench` is the mini-program's legacy redirect shell: it shows a skeleton and, after 1.6 s,
/// pushes the club detail "manage" tab. The error state offers a busy retry and a way back to the club.
/// With a registered `L09ClubOfficeData` it reads the account's owned clubs (as the old route did): exactly one opens
/// that club's 管理 tab, several show a picker, none shows the prototype's `no-permission` box (你还没有可管理的俱乐部),
/// a failed read shows the error state.
/// State-gap conditions (no-permission, pick-club, offline, gone, admin-removed) each show one forward action,
/// matching `proto/pages/clubs-b/club-ops.js`; live `signed-out` / `clubs` take precedence.
struct WorkbenchScreen: View {
    @State private var state: String
    /// Set once the automatic 1.6 s redirect has fired (or the page was left), so it never fires twice.
    @State private var redirected = false
    @State private var retrying = false
    @State private var backTaps = 0
    @State private var arrived = 0
    @State private var skeletonShown = false
    @State private var liveOwned: [L09OwnedClub] = []
    @State private var liveSingle: Int?
    @State private var liveRun = 0
    @State private var signingIn = false
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    init(state: String) {
        _state = State(initialValue: state)
    }

    @MainActor private var live: L09ClubOfficeData? { L09Live.data }

    var body: some View {
        OfficePage(
            title: CheinCopy(zh: "俱乐部管理", en: "Club management"),
            onBack: leave
        ) {
            switch state {
            case "error":
                errorBody
            case "clubs":
                clubPicker
            case "no-club":
                noClubBody
            case "signed-out":
                if live != nil {
                    // Live: the prototype's signed-out copy, opening the app's deferred sign-in sheet.
                    OfficeStatus(
                        symbol: "person",
                        title: CheinCopy(zh: "登录后管理俱乐部", en: "Sign in to manage your club"),
                        detail: CheinCopy(zh: "主理人和管理员登录后，从这里进入俱乐部管理", en: "Hosts and admins sign in to open club management here"),
                        actionTitle: CheinCopy(zh: "登录", en: "Sign in"),
                        hugAction: true,
                        action: { signingIn = true }
                    )
                } else {
                    // Fixture: the prototype's signed-out box (no sign-in sheet without a provider).
                    WorkbenchGapBody(state: state, retrying: retrying, onRetry: {})
                }
            case _ where WorkbenchGap.states.contains(state):
                WorkbenchGapBody(state: state, retrying: retrying, onRetry: {
                    guard !retrying else { return }
                    retrying = true
                })
            default:
                redirectBody
            }
        }
        .task(id: liveRun) { await loadLive() }
        .officeSheet(isPresented: $signingIn, kind: .tall, onDismiss: { liveRun += 1 }) {
            signInSheet
        }
        .task(id: state) {
            // Live pages redirect from the owned-clubs read, never from the sample timer.
            guard live == nil, state == "normal" else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.redirect)
            guard !Task.isCancelled, state == "normal", !redirected else { return }
            redirected = true
            enterClub()
        }
        .task(id: retrying) {
            guard retrying else { return }
            if live != nil {
                retrying = false
                liveRun += 1
                return
            }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, retrying else { return }
            retrying = false
            arrived += 1
            if state == "offline" {
                // The offline box retries into the normal redirect shell, as the prototype's busy-then state.
                state = "normal"
            } else {
                enterClub()
            }
        }
        .cheinHaptic(.success, trigger: arrived)
    }

    @MainActor @ViewBuilder private var signInSheet: some View {
        if let live {
            live.l09SignInView()
        }
    }

    @MainActor private func loadLive() async {
        guard let live else { return }
        guard live.l09SignedIn else {
            state = "signed-out"
            return
        }
        state = "loading"
        liveSingle = nil
        let result: CheinLoad<[L09OwnedClub]> = await live.l09OwnedClubs()
        guard !Task.isCancelled else { return }
        switch result {
        case .loading:
            return
        case .empty:
            liveOwned = []
            // No owned club: the prototype's `no-permission` box (成为主理人 → club-apply).
            state = "no-permission"
        case .failed:
            state = "error"
        case .loaded(let clubs):
            liveOwned = clubs
            if clubs.count == 1, let only = clubs.first {
                liveSingle = only.id
                guard !redirected else { return }
                redirected = true
                arrived += 1
                enterClub()
            } else {
                state = clubs.isEmpty ? "no-permission" : "clubs"
            }
        }
    }

    /// Several owned clubs: pick the one to manage (the old route's owned-clubs list).
    private var clubPicker: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            OfficeText(copy: CheinCopy(zh: "选择要管理的俱乐部", en: "Choose a club to manage"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            L09SettlementCard {
                ForEach(Array(liveOwned.enumerated()), id: \.offset) { index, club in
                    L09SettlementRow(title: L09Live.server(club.name), divided: index > 0) {
                        open(club.id)
                    }
                }
            }
            // The prototype's `pick-club` group footer.
            OfficeText(
                copy: CheinCopy(zh: "你在多个俱乐部担任主理人或管理员。选一个进入它的「管理」。", en: "You host or help run more than one club. Pick one to open its Manage tab."),
                style: .footnote,
                color: CheinColor.textTertiary
            )
            .padding(.horizontal, CheinSpace.side)
        }
    }

    /// No owned club: one forward action, 创建俱乐部.
    private var noClubBody: some View {
        OfficeStatus(
            symbol: "person.3",
            title: CheinCopy(zh: "还没有可管理的俱乐部", en: "No club to manage yet"),
            detail: CheinCopy(zh: "成为俱乐部主理人后，可在这里管理俱乐部", en: "Once you host a club, you can manage it here"),
            actionTitle: CheinCopy(zh: "创建俱乐部", en: "Create a club"),
            hugAction: true,
            action: { office.open(CheinLink.to("club-create")) }
        )
    }

    private var redirectBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The prototype's skeleton blocks fade in after 0.3 s (`skIn .2s ease .3s`), so a fast redirect never flashes them.
            OfficeLoading(label: CheinCopy(
                zh: "正在进入俱乐部管理…（站内管理已统一进俱乐部详情）",
                en: "Opening club management… (In-app management now lives in club details)"
            ))
            .opacity(skeletonShown ? 1 : 0)
            .onAppear {
                withAnimation(CheinMotion.glass.delay(0.3)) { skeletonShown = true }
            }
            .accessibilityAddTraits(.updatesFrequently)
            if live == nil {
                // club-ops.js: the primary 活动导演台 (club-director, live session) above the club-detail shortcut.
                // Fixtures only — the console has no live provider yet, and a live read redirects on its own.
                CheinButton(CheinCopy(zh: "活动导演台", en: "Event director desk").text(lang)) {
                    redirected = true
                    office.open(CheinLink.to("club-director") + "?clubId=c1&topicId=a3&activityId=s1&state=live")
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
            }
            CheinButton(CheinCopy(zh: "立即进入俱乐部详情 · 管理", en: "Go to club details now · Manage").text(lang), kind: .secondary) {
                redirected = true
                enterClub()
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
        }
    }

    private var errorBody: some View {
        VStack(spacing: 0) {
            OfficeStatus(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "没能进入俱乐部管理", en: "Couldn't open club management"),
                detail: CheinCopy(zh: "暂时无法进入俱乐部管理，请重试或返回俱乐部", en: "Can't open club management right now. Retry or go back to the club"),
                actionTitle: CheinCopy(zh: "重试进入", en: "Retry joining"),
                busy: retrying,
                hugAction: true,
                action: {
                    guard !retrying else { return }
                    retrying = true
                }
            )
            HStack {
                Spacer(minLength: 0)
                Button(action: {
                    backTaps += 1
                    leave()
                }) {
                    HStack(spacing: CheinSpace.xsSpace) {
                        Image(systemName: "chevron.left")
                            .font(.chein(.footnote, weight: .semibold))
                        Text(CheinCopy(zh: "返回俱乐部", en: "Back to club").text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(OfficePressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "返回俱乐部", en: "Back to club").text(lang)))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .cheinHaptic(.selection, trigger: backTaps)
        }
    }

    private func leave() {
        redirected = true
        retrying = false
        office.back()
    }

    private func enterClub() {
        if let id = liveSingle {
            open(id)
        } else if liveOwned.isEmpty, live == nil {
            office.open(CheinLink.to("club-detail") + "?id=c1&tab=manage")
        } else if !liveOwned.isEmpty {
            state = "clubs"
        }
    }

    private func open(_ clubID: Int) {
        office.open(CheinLink.to("club-detail") + "?id=\(clubID)&tab=manage")
    }
}

enum WorkbenchGap {
    static let states: [String] = ["signed-out", "no-permission", "pick-club", "offline", "gone", "admin-removed"]
}

/// One managed club in the `pick-club` list.
struct WorkbenchClub: Identifiable {
    let id: String
    let name: CheinCopy
    let detail: CheinCopy
    let roleState: String

    static let samples: [WorkbenchClub] = [
        WorkbenchClub(
            id: "c1",
            name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"),
            detail: CheinCopy(zh: "主理人 · 26 名成员 · 3 条入会申请", en: "Host · 26 members · 3 join requests"),
            roleState: "owner"
        ),
        WorkbenchClub(
            id: "c2",
            name: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"),
            detail: CheinCopy(zh: "管理员 · 58 名成员", en: "Admin · 58 members"),
            roleState: "admin"
        )
    ]
}

/// The workbench's state-gap boxes. Each has exactly one forward action.
struct WorkbenchGapBody: View {
    let state: String
    let retrying: Bool
    let onRetry: () -> Void
    @Environment(\.office) private var office

    var body: some View {
        switch state {
        case "signed-out":
            OfficeStatus(
                symbol: "person",
                title: CheinCopy(zh: "登录后管理俱乐部", en: "Sign in to manage your club"),
                detail: CheinCopy(zh: "主理人和管理员登录后，从这里进入俱乐部管理", en: "Hosts and admins sign in to open club management here"),
                actionTitle: CheinCopy(zh: "登录", en: "Sign in"),
                hugAction: true,
                action: { office.open(CheinLink.to("login")) }
            )
        case "no-permission":
            OfficeStatus(
                symbol: "lock",
                title: CheinCopy(zh: "你还没有可管理的俱乐部", en: "You don't manage a club yet"),
                detail: CheinCopy(zh: "成为主理人，或被主理人任命为管理员后，就能在这里管理俱乐部", en: "Become a host, or be made an admin by a host, to manage a club here"),
                actionTitle: CheinCopy(zh: "成为主理人", en: "Become a host"),
                hugAction: true,
                action: { office.open(CheinLink.to("club-apply")) }
            )
        case "admin-removed":
            OfficeStatus(
                symbol: "lock",
                title: CheinCopy(zh: "你已不是这个俱乐部的管理员", en: "You're no longer an admin of this club"),
                detail: CheinCopy(zh: "主理人调整了管理员名单，管理入口已关闭。你仍是俱乐部成员。", en: "The host changed the admin list, so management is closed to you. You're still a member."),
                actionTitle: CheinCopy(zh: "回到俱乐部", en: "Back to the club"),
                hugAction: true,
                action: { office.open(CheinLink.to("club-detail") + "?id=c1&state=admin-removed") }
            )
        case "gone":
            OfficeStatus(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "俱乐部已解散", en: "This club has been disbanded"),
                detail: CheinCopy(zh: "这个俱乐部已解散或已被下架，不能再进入管理", en: "This club was disbanded or taken down, so it can't be managed anymore"),
                actionTitle: CheinCopy(zh: "返回", en: "Back"),
                hugAction: true,
                action: { office.back() }
            )
        case "offline":
            OfficeStatus(
                symbol: "wifi.slash",
                title: CheinCopy(zh: "网络未连接", en: "You're offline"),
                detail: CheinCopy(zh: "进入俱乐部管理需要联网，连上网络后重试", en: "Club management needs a connection. Reconnect and try again"),
                actionTitle: CheinCopy(zh: "重试进入", en: "Try again"),
                busy: retrying,
                hugAction: true,
                action: onRetry
            )
        default:
            pickClub
        }
    }

    private var pickClub: some View {
        VStack(alignment: .leading, spacing: 0) {
            OfficeText(copy: CheinCopy(zh: "选择要管理的俱乐部", en: "Choose a club to manage"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side + CheinSpace.side)
                .padding(.bottom, CheinRadius.xs)
            OfficeCard {
                ForEach(WorkbenchClub.samples) { club in
                    OfficeLine(title: club.name.text(lang), subtitle: club.detail.text(lang), showsChevron: true) {
                        office.open(CheinLink.to("club-detail") + "?id=\(club.id)&tab=manage&state=\(club.roleState)")
                    }
                }
            }
            OfficeText(
                copy: CheinCopy(zh: "你在多个俱乐部担任主理人或管理员。选一个进入它的「管理」。", en: "You host or help run more than one club. Pick one to open its Manage tab."),
                style: .footnote,
                color: CheinColor.textTertiary
            )
            .padding(.horizontal, CheinSpace.side + CheinSpace.side)
            .padding(.top, CheinRadius.xs)
        }
    }

    @Environment(\.cheinLang) private var lang
}

#Preview("club-workbench") {
    OfficeStateGallery(states: ["normal", "error"] + WorkbenchGap.states) { WorkbenchScreen(state: $0) }
}
