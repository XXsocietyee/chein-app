import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(CoreImage)
import CoreImage
import CoreImage.CIFilterBuiltins
#endif
#if canImport(VisionKit) && os(iOS)
import AVFoundation
import VisionKit
#endif

// MARK: - pickup-teams (找队友) — proto zz-bets-clubs/pickup.js · reference parity-ref-1220/all/pickup-teams.jpg
// ui2-1222 round 5: the list, the card and the banner are now round tables (L10Tables*.swift, spec r5-phones.html #tm).
//
// Open teams of 2–4 on one game session; join / leave; the team dissolves when the game ends. Live: the account's
// nearby recruiting teams (`L10TeamsData.nearbyTeams`), apply (`applyToNearbyTeam`), join by code (`lookUpInvite` +
// `joinTeam`) and 发起一队 through the existing team-create page. The review host shows the prototype fixtures.

struct L10PickupTeam: Identifiable, Equatable {
    let id: Int
    var name: CheinCopy
    var lead: CheinCopy
    var leadFace: String?
    var size: Int
    var have: Int
    /// False: the server sent no count or no size; no 剩余 N 位 is said.
    var countKnown = true
    var tags: [CheinCopy]
    /// Nil when the server does not say (live): the badge is then hidden, never guessed.
    var verified: Bool?
    var applied = false
    var canApply = true
    var needsTicket = false
    var distance: String?
    /// The team's session (nil when the server sent no `activityId`) and its line.
    var activityID: Int?
    var sessionLine: String?

    var full: Bool { have >= size }
}

enum L10PickupFixture {
    static let game = (title: CheinCopy(zh: "外滩夜行档案", en: "Bund Night Files"),
                       sub: CheinCopy(zh: "城市定向 · 5 站 · 12月20日 19:30 场", en: "City orienteering · 5 stops · Dec 20, 19:30"),
                       cover: "fe-night.jpg")

    static let teams: [L10PickupTeam] = [
        L10PickupTeam(id: 1, name: CheinCopy(zh: "慢慢走拍照队", en: "Slow photo walk"), lead: CheinCopy(zh: "小鹿", en: "Xiaolu"),
                      leadFace: L10Faces.all[1], size: 4, have: 2,
                      tags: [CheinCopy(zh: "新手友好", en: "Beginner friendly"), CheinCopy(zh: "拍照党", en: "Photo lovers")], verified: true),
        L10PickupTeam(id: 2, name: CheinCopy(zh: "冲榜小分队", en: "Leaderboard squad"), lead: CheinCopy(zh: "Leo", en: "Leo"),
                      leadFace: L10Faces.all[2], size: 4, have: 3,
                      tags: [CheinCopy(zh: "想冲排名", en: "Going for rank")], verified: true),
        L10PickupTeam(id: 3, name: CheinCopy(zh: "下班顺路组", en: "After-work crew"), lead: CheinCopy(zh: "豆豆", en: "Doudou"),
                      leadFace: L10Faces.all[0], size: 3, have: 2,
                      tags: [CheinCopy(zh: "慢慢走", en: "Easy pace")], verified: false),
        L10PickupTeam(id: 4, name: CheinCopy(zh: "老码头集合", en: "Old Dock meetup"), lead: CheinCopy(zh: "Momo", en: "Momo"),
                      leadFace: L10Faces.all[1], size: 4, have: 4, tags: [], verified: true)
    ]

    static let mates: [String] = ["小鹿", "阿哲", "林夏"]
}

private enum L10PickupSheet: String, Identifiable {
    case create, code, safety, share
    var id: String { rawValue }
    /// zzz-pickup-teams.js: 输入加入码 and 创建队伍 are full pages, the rest are sheets.
    var isPage: Bool { self == .create || self == .code }
}

struct PickupTeamsView: View {
    let state: String
    var live: L10TeamsData?
    /// The app hosts this page (a provider may still be missing): never fixtures.
    var hosted = false

    @EnvironmentObject private var session: L10Session
    @Environment(\.l10Router) private var router
    @Environment(\.openURL) private var openURL
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPushedPage) private var pushed
    @Environment(\.scenePhase) private var scenePhase

    @State private var shown = ""
    /// 打开定位 sent the player to Settings: the list is read again when the app comes back.
    @State private var awayInSettings = false
    @State private var liveTeams: [L10PickupTeam] = []
    @State private var sheet: L10PickupSheet?
    /// The server says I lead a team: the page shows it (`L10TablesLeader`).
    @State private var leading: Int?

    private var current: String { shown.isEmpty ? state : shown }
    private var sample: Bool { live == nil && !hosted }

    var body: some View {
        page
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle(CheinCopy(zh: "找队友", en: "Find teammates").text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.large)
            #endif
            .toolbar {
                if !pushed && CheinRoute.hasExit {
                    ToolbarItem(placement: .topBarLeading) { CheinBackButton { router.back() } }
                }
                if !["ended", "no-ticket", "unavailable"].contains(current) {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { sheet = .code } label: {
                            Image(systemName: "ellipsis.rectangle")
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                        }
                        .accessibilityLabel(Text(CheinCopy(zh: "输入加入码", en: "Enter join code").text(lang)))
                    }
                }
            }
            .task { await load() }
            .refreshable { await load() }
            .onChange(of: scenePhase) { (_: ScenePhase, next: ScenePhase) in
                guard next == .active, awayInSettings else { return }
                awayInSettings = false
                Task { await load() }
            }
            .sheet(item: Binding<L10PickupSheet?>(get: { sheet?.isPage == false ? sheet : nil }, set: { sheet = $0 })) { item in
                sheetBody(item).environmentObject(session)
            }
            #if os(iOS)
            .fullScreenCover(item: Binding<L10PickupSheet?>(get: { sheet?.isPage == true ? sheet : nil }, set: { sheet = $0 })) { item in
                sheetBody(item)
                    .environmentObject(session)
                    .environment(\.colorScheme, .dark)
                    .cheinOwnsNavigation()
            }
            #endif
            .environment(\.colorScheme, .dark)
            .cheinPageColorScheme(.dark)
            .cheinRoleBoundary(fixed: .dark)
            .preferredColorScheme(.dark)
    }

    // MARK: data

    private func load() async {
        guard !sample else {
            if sheet == nil {
                switch state {
                case "start": sheet = .create
                case "code", "wrong-code": sheet = .code
                default: break
                }
            }
            return
        }
        guard let live else {
            shown = "unavailable"
            return
        }
        guard live.isSignedIn else {
            shown = "signed-out"
            return
        }
        if liveTeams.isEmpty { shown = "loading" }
        switch await live.nearbyTeams() {
        case .loaded(let rows):
            liveTeams = rows.map { (row: L10NearbyTeamData) -> L10PickupTeam in Self.team(row, lang: lang) }
            shown = liveTeams.contains(where: { !$0.full }) ? "normal" : "all-full"
        case .empty:
            liveTeams = []
            shown = "empty"
        case .failed(let message):
            shown = Self.failedState(message)
        case .loading:
            shown = "loading"
        }
    }

    /// A failed nearby read: no area → 无法获取位置, signed out (the server refused the session) → the sign-in lock, never
    /// 加载失败 with a 重试 that cannot succeed; anything else → 加载失败.
    static func failedState(_ message: String?) -> String {
        if message == L10TeamsDataMessage.locationNeeded { return "no-area" }
        return L10TeamsDataMessage.isSignedOut(message) ? "signed-out" : "error"
    }

    private static func team(_ row: L10NearbyTeamData, lang: CheinLang) -> L10PickupTeam {
        let size = row.maxMembers ?? L10TeamLimits.maxMembers
        return L10PickupTeam(
            id: row.id,
            name: CheinCopy(zh: row.title, en: row.title),
            // A leader without a name is 城瘾玩家.
            lead: L10LiveCopy.person(row.leaderName),
            leadFace: nil,
            size: size,
            // An unknown count is not 0: the leader is drawn, and `countKnown` keeps 剩余 N 位 out.
            have: row.joinedCount ?? 1,
            countKnown: row.joinedCount != nil && row.maxMembers != nil,
            tags: [],
            verified: nil,
            applied: row.applied,
            canApply: row.canApply,
            needsTicket: row.needsTicket,
            distance: L10LiveCopy.distance(row.distanceMeters, lang: lang),
            activityID: row.activityID,
            sessionLine: row.activityID == nil ? nil : L10LiveCopy.sessionLine(name: row.activityName, start: row.start, lang: lang, place: row.placeZone)
        )
    }

    // MARK: layout

    @ViewBuilder private var page: some View {
        switch current {
        case "ended":
            L10TablesEnded(title: endedTitle, size: 4, mates: endedMates, summary: endedSummary, sample: sample)
        case "leader":
            L10TablesLeader(teamID: nil, live: live, sample: sample)
        case "unavailable", "signed-out", "error", "no-area", "no-ticket":
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    switch current {
                    case "unavailable":
                        CheinUnavailable()
                    case "signed-out":
                        stateBox(symbol: "person.crop.circle", CheinCopy(zh: "登录后找队友", en: "Sign in to find teammates"), nil,
                              action: CheinCopy(zh: "登录", en: "Sign in")) { router.to("login") }
                    case "error":
                        stateBox(symbol: "exclamationmark.triangle", CheinCopy(zh: "加载失败", en: "Couldn't load"), nil,
                              action: CheinCopy(zh: "重试", en: "Retry")) { Task { await load() } }
                    case "no-area":
                        // zzz-pickup-teams.js:119 — 无法获取位置: 打开定位 (the system settings) and 输入加入码.
                        stateBox(symbol: "location", CheinCopy(zh: "无法获取位置", en: "Location unavailable"), nil,
                              action: CheinCopy(zh: "打开定位", en: "Turn on location")) { openSettings() }
                        Button { sheet = .code } label: {
                            Text(CheinCopy(zh: "输入加入码", en: "Enter join code").text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                                .frame(minHeight: CheinHit.minimum)
                                .padding(.horizontal, CheinSpace.side)
                        }
                        .buttonStyle(L10Press())
                        .frame(maxWidth: .infinity)
                    default:
                        if sample { game }
                        // 去报名 needs the session's topic id; the live nearby read carries none, so live has no button
                        // (never topic-detail without its id). The review host keeps the sample link.
                        stateBox(symbol: "ticket", CheinCopy(zh: "先报名这一场", en: "Sign up for this session first"),
                              CheinCopy(zh: "持本场票才能找队友", en: "Hold a ticket for this session to find teammates"),
                              action: sample ? CheinCopy(zh: "去报名", en: "Sign up") : nil,
                              run: signUpAction)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        default:
            if let leading {
                L10TablesLeader(teamID: leading, live: live, sample: false, onAccountChange: { restart() })
            } else {
                tables
            }
        }
    }

    /// The floor of round tables: normal, unverified, all-full, empty, loading, and one table open (table, asking,
    /// refused, joined).
    private var tables: some View {
        L10TablesFloor(teams: tableTeams,
                       subtitle: sample ? CheinCopy(zh: "外滩夜行 · 周五 19:30", en: "Bund Night Walk · Fri 19:30") : liveGameLine,
                       live: live, sample: sample, state: current, verified: current != "unverified",
                       loading: current == "loading", onStart: { createTeam() }, onLeading: { leading = $0 },
                       onReload: { await load() }, onAccountChange: { restart() })
    }

    /// The head's game line (live): the one session every listed team with an `activityId` plays; none when the
    /// teams play different sessions or none sent one.
    private var liveGameLine: CheinCopy? {
        let sessions: Set<Int> = Set(liveTeams.compactMap(\.activityID))
        guard sessions.count == 1, let line = liveTeams.first(where: { $0.activityID != nil })?.sessionLine else { return nil }
        return CheinCopy(zh: line, en: line)
    }

    private var tableTeams: [L10TablesTeam] {
        if sample { return current == "empty" ? [] : L10TablesSample.teams(lang, allFull: current == "all-full") }
        return liveTeams.map { team in
            L10TablesTeam(id: team.id, title: team.name.text(lang), leader: team.lead.text(lang), taken: team.have, size: team.size,
                          distance: team.distance, applied: team.applied, canApply: team.canApply, needsTicket: team.needsTicket,
                          countKnown: team.countKnown)
        }
    }

    // After the game: the server sends no summary or teammates for this page yet, so only the review host fills it.
    private var endedTitle: String { CheinCopy(zh: "慢慢走拍照队", en: "Slow photo walk").text(lang) }
    private var endedMates: [L10TablesMember] {
        #if DEBUG
        if sample { return L10PickupFixture.mates.enumerated().map { L10TablesMember(name: $0.element, picture: L10Faces.all[$0.offset]) } }
        #endif
        return []
    }
    private var endedSummary: String? {
        #if DEBUG
        if sample { return "1:46 · 3.2 km" }
        #endif
        return nil
    }

    private func openSettings() {
        #if canImport(UIKit)
        if let url = URL(string: UIApplication.openSettingsURLString) {
            awayInSettings = true
            openURL(url)
        }
        #endif
    }

    /// Samples only: the review host's 去报名 (live has no topic id to open).
    private var signUpAction: (() -> Void)? {
        guard sample else { return nil }
        let router = router
        return { router.to("topic-detail", state: "club-session", params: ["via": "session"]) }
    }

    private func stateBox(symbol: String, _ title: CheinCopy, _ detail: CheinCopy?, action: CheinCopy?, run: (() -> Void)?) -> some View {
        CheinPaperUnavailable(symbol: symbol, title: title.text(lang), detail: detail?.text(lang),
                              actionTitle: action?.text(lang), action: run)
    }

    private var game: some View {
        Button { router.to("topic-detail", state: "club-session", params: ["via": "session"]) } label: {
            HStack(spacing: 14) {
                CheinPicture(L10PickupFixture.game.cover)
                    .frame(width: 52, height: 52)
                    .clipShape(CheinRadius.continuous(14))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10PickupFixture.game.title.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinPaper.ink)
                    Text(L10PickupFixture.game.sub.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, 14)
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinPressStyle(.card))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 4)
    }

    private func createTeam() {
        sheet = .create
    }

    /// Another account signed in: drop the team I led, the tables and any open sheet, and read again.
    private func restart() {
        leading = nil
        liveTeams = []
        sheet = nil
        shown = ""
        Task { await load() }
    }

    @ViewBuilder private func sheetBody(_ item: L10PickupSheet) -> some View {
        switch item {
        case .create:
            L10TablesStartSheet(sample: sample, onClose: { sheet = nil }) { draft in
                sheet = nil
                if sample {
                    shown = "leader"
                    session.feel(.success)
                    session.say(CheinCopy(zh: "队伍已创建", en: "Team created"), lang)
                } else {
                    // The create call needs the registration and takes no name: the existing page finishes it.
                    router.to("team-create", params: ["size": String(draft.size), "inviteOnly": draft.visible ? "0" : "1"])
                }
            }
        case .code:
            L10PickupCodeSheet(live: live, onClose: { sheet = nil }, onJoined: { joinedID in
                sheet = nil
                session.feel(.success)
                if let joinedID {
                    router.to("team-detail", state: "member", params: ["teamId": String(joinedID)])
                } else {
                    shown = "joined"
                }
                session.say(CheinCopy(zh: "已加入队伍", en: "Joined the team"), lang)
            }, initialError: state == "wrong-code" ? CheinCopy(zh: "加入码错误", en: "Wrong join code").text(lang) : nil,
               onSignIn: { sheet = nil; router.to("login") })
        case .safety:
            L10PickupSafetySheet { sheet = nil }
        case .share:
            L10PickupShareSheet(code: "7K3Q9M") { sheet = nil }
        }
    }
}

// MARK: - Sheets (system sheets, Close leading)

private struct L10PickupSheetFrame<Content: View>: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    let onClose: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinRadius.s) { content() }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 8)
                    .padding(.bottom, CheinSpace.side)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle(title.text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(CheinCopy(zh: "关闭", en: "Close").text(lang), action: onClose)
                        .foregroundStyle(CheinPaper.ink)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinPaper.ground)
    }
}

private struct L10PickupCodeSheet: View {
    @Environment(\.cheinLang) private var lang
    let live: L10TeamsData?
    let onClose: () -> Void
    /// The joined team id (live), or nil for the review host.
    let onJoined: (Int?) -> Void
    /// Review state wrong-code: the sheet opens with the server's answer to a wrong code.
    var initialError: String? = nil
    /// Signed out: the 登录 button.
    var onSignIn: (() -> Void)? = nil
    @State private var code = ""
    @State private var error: String?
    @State private var busy = false
    @State private var scanning = false
    /// The last scanned QR code was not a join code: 无法识别, and the scanner keeps looking.
    @State private var scanMiss = false
    @State private var signedOut = false
    /// The system's camera question is on screen.
    @State private var askingCamera = false
    /// Camera access is refused: the way to Settings.
    @State private var cameraOff = false
    @Environment(\.openURL) private var openURL

    @FocusState private var focused: Bool

    /// zzz-pickup-teams.js:177 `codeHTML`: a full page — back, the big line (输入加入码 / 加入码错误), six cells,
    /// then 加入 and 扫码 at the bottom.
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                CheinBackButton { onClose() }
                    .environment(\.cheinSystemBack, false)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text((error == nil ? CheinCopy(zh: "输入加入码", en: "Enter join code") : CheinCopy(zh: "加入码错误", en: "Wrong join code")).text(lang))
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    cells
                    if let error {
                        Text(error)
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.destructive)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            VStack(spacing: 10) {
                if signedOut, let onSignIn {
                    CheinButton(CheinCopy(zh: "登录", en: "Sign in").text(lang), action: onSignIn)
                } else {
                    CheinButton(busy ? CheinCopy(zh: "加入中…", en: "Joining…").text(lang) : CheinCopy(zh: "加入", en: "Join").text(lang),
                                enabled: !busy && L10TablesCode.exact(code) != nil, action: submit)
                }
                if L10PickupScanner.isSupported {
                    CheinButton(CheinCopy(zh: "扫码", en: "Scan").text(lang), kind: .secondary, haptic: .light) {
                        guard !askingCamera else { return }
                        askingCamera = true
                        Task { @MainActor in
                            let allowed: Bool = await L10PickupScanner.cameraAllowed()
                            askingCamera = false
                            scanMiss = false
                            if allowed { scanning = true } else { cameraOff = true }
                        }
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, 12)
        }
        .background(CheinPaper.ground.ignoresSafeArea())
        .onAppear {
            if error == nil, let initialError { error = initialError }
            focused = true
        }
        #if os(iOS)
        .alert(CheinCopy(zh: "相机未开启", en: "Camera is off").text(lang), isPresented: $cameraOff) {
            Button(CheinCopy(zh: "去设置", en: "Open Settings").text(lang)) {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
        }
        .fullScreenCover(isPresented: $scanning) {
            NavigationStack {
                L10PickupScannerView { value in
                    // Exactly six characters, or our own join link. Any other QR code is not taken.
                    guard let found = L10TablesCode.fromScan(value) else {
                        scanMiss = true
                        return false
                    }
                    scanMiss = false
                    scanning = false
                    code = found
                    submit()
                    return true
                }
                .ignoresSafeArea()
                .overlay(alignment: .bottom) {
                    if scanMiss {
                        Text(CheinCopy(zh: "无法识别", en: "Not recognized").text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Color.black.opacity(0.72), in: Capsule())
                            .padding(.bottom, 40)
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                }
                .onChange(of: scanMiss) { _, now in
                    if now { AccessibilityNotification.Announcement(CheinCopy(zh: "无法识别", en: "Not recognized").text(lang)).post() }
                }
                .navigationTitle(CheinCopy(zh: "扫码", en: "Scan").text(lang))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(CheinCopy(zh: "关闭", en: "Close").text(lang)) { scanning = false }
                    }
                }
            }
        }
        #endif
    }

    /// Six cells over one hidden field: the field takes the typing (and paste), the cells show it.
    private var cells: some View {
        let chars: [Character] = Array(code.uppercased().prefix(6))
        return ZStack {
            TextField("", text: $code)
                .focused($focused)
                #if os(iOS)
                .textInputAutocapitalization(.characters)
                .keyboardType(.asciiCapable)
                #endif
                .autocorrectionDisabled()
                .submitLabel(.join)
                .onSubmit(submit)
                .onChange(of: code) { _, next in
                    // Letters and digits only, upper case, six at most; a pasted message gives its one code.
                    let kept: String = L10TablesCode.typed(next)
                    if kept != next { code = kept }
                }
                .opacity(0.02)
                .accessibilityLabel(Text(CheinCopy(zh: "六位加入码", en: "Six-character join code").text(lang)))
            HStack(spacing: 8) {
                ForEach(0..<6, id: \.self) { index in
                    Text(index < chars.count ? String(chars[index]) : "")
                        .font(.chein(.title2, weight: .bold))
                        .monospaced()
                        // Large type: one letter per cell, scaled down rather than widening the row past the page.
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(CheinPaper.ink)
                        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 56)
                        .background(CheinPaper.card, in: CheinRadius.continuous(12))
                        .overlay(
                            CheinRadius.continuous(12)
                                .strokeBorder(error != nil ? CheinColor.destructive : (index == chars.count && focused ? CheinPaper.ink3 : Color.clear), lineWidth: 1.5)
                        )
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
    }

    private func submit() {
        guard let value = L10TablesCode.exact(code), !busy else { return }
        guard let live else {
            onJoined(nil)
            return
        }
        busy = true
        error = nil
        signedOut = false
        Task { @MainActor in
            defer { busy = false }
            switch await live.lookUpInvite(code: value) {
            case .found(let preview):
                switch await live.joinTeam(teamID: preview.teamID, code: preview.code) {
                case .joined(let id): onJoined(id)
                case .ticketRequired: error = CheinCopy(zh: "请先报名本场", en: "Sign up for this session first").text(lang)
                case .full: error = CheinCopy(zh: "队伍已满", en: "Team is full").text(lang)
                case .ended: error = CheinCopy(zh: "本场已结束", en: "This session has ended").text(lang)
                case .rejected(let message, let code):
                    error = L10Refusal.words(code: code, message: message, else: CheinCopy(zh: "加入失败", en: "Couldn't join")).text(lang)
                case .signedOut: markSignedOut()
                case .unknown:
                    // Sent, answer lost: /api/team/my says whether I am in before 重试 is offered.
                    if case .loaded(let rows) = await live.myTeams(),
                       rows.contains(where: { $0.id == preview.teamID && ($0.group == .ok || $0.group == .lead) }) {
                        onJoined(preview.teamID)
                    } else {
                        error = CheinCopy(zh: "未确认", en: "Not confirmed").text(lang)
                    }
                case .notSent: error = CheinCopy(zh: "网络异常", en: "No connection").text(lang)
                }
            case .wrongCode(let message):
                error = message ?? CheinCopy(zh: "加入码错误", en: "Wrong join code").text(lang)
            case .signedOut:
                markSignedOut()
            case .failed:
                error = CheinCopy(zh: "网络异常", en: "No connection").text(lang)
            }
        }
    }

    private func markSignedOut() {
        error = CheinCopy(zh: "请先登录", en: "Sign in first").text(lang)
        signedOut = onSignIn != nil
    }
}

struct L10PickupSafetySheet: View {
    @Environment(\.cheinLang) private var lang
    let onClose: () -> Void
    private static let rows: [(String, CheinCopy)] = [
        ("person.2", CheinCopy(zh: "第一次见面，约在集合点等人多的公共场所", en: "Meet first at the meeting point or another busy public place")),
        ("ticket", CheinCopy(zh: "不要转账、代买票或私下交易", en: "No transfers, proxy ticket buying or private deals")),
        ("exclamationmark.triangle", CheinCopy(zh: "感觉不安全时，请立即离开并举报", en: "If you feel unsafe, leave at once and report it")),
        ("clock", CheinCopy(zh: "队伍只在这一场游戏里有效，结束后自动解散", en: "Teams last for this game only and dissolve when it ends"))
    ]

    var body: some View {
        L10PickupSheetFrame(title: CheinCopy(zh: "安全提示", en: "Safety"), onClose: onClose) {
            VStack(spacing: 0) {
                ForEach(Array(Self.rows.enumerated()), id: \.offset) { index, row in
                    CheinPaperRow(row.1.text(lang), chevron: false, separator: index == 0 ? nil : 70) {
                        CheinPaperLeadIcon(row.0, tint: CheinPaper.ink)
                    }
                }
            }
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        }
    }
}

struct L10PickupShareSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L10Session
    let code: String
    let onClose: () -> Void

    var body: some View {
        L10PickupSheetFrame(title: CheinCopy(zh: "加入码", en: "Join code"), onClose: onClose) {
            VStack(spacing: CheinRadius.s) {
                Text(verbatim: code)
                    .font(.cheinNumber(34, relativeTo: .largeTitle))
                    .monospaced()
                    .tracking(6)
                    .foregroundStyle(CheinPaper.ink)
                L10PickupQR(text: code)
                    .frame(width: 160, height: 160)
                CheinButton(CheinCopy(zh: "复制加入码", en: "Copy join code").text(lang)) {
                    L10Pasteboard.copy(code)
                    session.say(CheinCopy(zh: "已复制加入码", en: "Join code copied"), lang)
                }
                ShareLink(item: code) {
                    Text(CheinCopy(zh: "分享", en: "Share").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinPaper.raised, in: Capsule())
                }
                .buttonStyle(CheinPressStyle(.pill))
                #if canImport(UIKit) && canImport(CoreImage)
                // The QR picture goes through the system share sheet (it has Save Image): no photo permission here.
                if let qr = L10PickupQR.image(code) {
                    let picture = Image(uiImage: qr)
                    ShareLink(item: picture, preview: SharePreview(CheinCopy(zh: "加入二维码", en: "Join QR code").text(lang), image: picture)) {
                        Text(CheinCopy(zh: "分享二维码", en: "Share QR code").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinPaper.raised, in: Capsule())
                    }
                    .buttonStyle(CheinPressStyle(.pill))
                }
                #endif
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// A real QR code for the join code (Core Image), black on white for scanners.
private struct L10PickupQR: View {
    let text: String

    var body: some View {
        Group {
            #if canImport(UIKit) && canImport(CoreImage)
            if let image = Self.image(text) {
                Image(uiImage: image).interpolation(.none).resizable().scaledToFit().padding(14)
            } else {
                Image(systemName: "qrcode").resizable().scaledToFit().padding(20)
            }
            #else
            Image(systemName: "qrcode").resizable().scaledToFit().padding(20)
            #endif
        }
        .foregroundStyle(CheinPaper.onPrimary)
        .background(CheinPaper.stampPaper, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityLabel(Text(verbatim: "QR"))
    }

    #if canImport(UIKit) && canImport(CoreImage)
    fileprivate static func image(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
    #endif
}

// MARK: - Small private kit

/// The system code scanner (VisionKit). Kit request: one shared scanner wrapper in CheinDesign (L08 has the same).
enum L10PickupScanner {
    /// The device can scan. Not `isAvailable`: that is false until camera access is given, which only a tap on 扫码 asks for.
    @MainActor static var isSupported: Bool {
        #if canImport(VisionKit) && os(iOS)
        return DataScannerViewController.isSupported
        #else
        return false
        #endif
    }

    /// Asks the system the first time; afterwards the person's answer.
    @MainActor static func cameraAllowed() async -> Bool {
        #if canImport(VisionKit) && os(iOS)
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return true
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .video)
        default: return false
        }
        #else
        return false
        #endif
    }
}

#if canImport(VisionKit) && os(iOS)
private struct L10PickupScannerView: UIViewControllerRepresentable {
    /// Returns whether the code was taken; otherwise the scanner keeps looking.
    let onCode: (String) -> Bool

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let controller = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])], isHighlightingEnabled: true)
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {
        guard !context.coordinator.started else { return }
        context.coordinator.started = true
        try? controller.startScanning()
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Bool
        var started = false
        private var delivered = false
        init(onCode: @escaping (String) -> Bool) { self.onCode = onCode }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !delivered else { return }
            for item in addedItems {
                if case .barcode(let code) = item, let value = code.payloadStringValue, !value.isEmpty {
                    delivered = onCode(value)
                    if delivered { return }
                }
            }
        }
    }
}
#endif

// MARK: - Previews (one per prototype state)

#Preview("pickup-teams normal") { L10TeamsRoot(pageID: "pickup-teams", state: "normal") }
#Preview("pickup-teams unverified") { L10TeamsRoot(pageID: "pickup-teams", state: "unverified") }
#Preview("pickup-teams joined") { L10TeamsRoot(pageID: "pickup-teams", state: "joined") }
#Preview("pickup-teams leader") { L10TeamsRoot(pageID: "pickup-teams", state: "leader") }
#Preview("pickup-teams all-full") { L10TeamsRoot(pageID: "pickup-teams", state: "all-full") }
#Preview("pickup-teams ended") { L10TeamsRoot(pageID: "pickup-teams", state: "ended") }
#Preview("pickup-teams no-ticket") { L10TeamsRoot(pageID: "pickup-teams", state: "no-ticket") }
