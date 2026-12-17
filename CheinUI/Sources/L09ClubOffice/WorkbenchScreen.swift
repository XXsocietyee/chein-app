import CheinDesign
import CheinRoute
import SwiftUI

/// `club-workbench` is the mini-program's legacy redirect shell: it shows a skeleton and, after 1.6 s,
/// pushes the club detail "manage" tab. The error state offers a busy retry and a way back to the club.
/// With a registered `L09ClubOfficeData` it reads the account's owned clubs (as the old route did): exactly one opens
/// that club's 管理 tab, several show a picker, none shows 还没有可管理的俱乐部, a failed read shows the error state.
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
                L09SignedOutStatus(
                    detail: CheinCopy(zh: "登录后管理你的俱乐部", en: "Sign in to manage your club"),
                    onSignIn: { signingIn = true }
                )
            default:
                redirectBody
            }
        }
        .task(id: liveRun) { await loadLive() }
        .sheet(isPresented: $signingIn, onDismiss: { liveRun += 1 }) {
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
            enterClub()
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
            state = "no-club"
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
                state = clubs.isEmpty ? "no-club" : "clubs"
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

#Preview("club-workbench") {
    OfficeStateGallery(states: ["normal", "error"]) { WorkbenchScreen(state: $0) }
}
