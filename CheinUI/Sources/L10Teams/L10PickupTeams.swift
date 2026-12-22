import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(CoreImage)
import CoreImage
import CoreImage.CIFilterBuiltins
#endif
#if canImport(VisionKit) && os(iOS)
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
    var tags: [CheinCopy]
    /// Nil when the server does not say (live): the badge is then hidden, never guessed.
    var verified: Bool?
    var applied = false
    var canApply = true
    var distance: String?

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
}

struct PickupTeamsView: View {
    let state: String
    var live: L10TeamsData?
    /// The app hosts this page (a provider may still be missing): never fixtures.
    var hosted = false

    @EnvironmentObject private var session: L10Session
    @Environment(\.l10Router) private var router
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPushedPage) private var pushed

    @State private var shown = ""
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
                            Image(systemName: "keyboard")
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                        }
                        .accessibilityLabel(Text(CheinCopy(zh: "输入加入码", en: "Enter join code").text(lang)))
                    }
                }
            }
            .task { await load() }
            .refreshable { await load() }
            .sheet(item: $sheet) { item in sheetBody(item).environmentObject(session) }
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
            liveTeams = rows.map(Self.team)
            shown = liveTeams.contains(where: { !$0.full }) ? "normal" : "all-full"
        case .empty:
            liveTeams = []
            shown = "empty"
        case .failed(let message):
            shown = message == L10TeamsDataMessage.locationNeeded ? "no-area" : "error"
        case .loading:
            shown = "loading"
        }
    }

    private static func team(_ row: L10NearbyTeamData) -> L10PickupTeam {
        let size = row.maxMembers ?? L10TeamLimits.maxMembers
        return L10PickupTeam(
            id: row.id,
            name: CheinCopy(zh: row.title, en: row.title),
            lead: CheinCopy(zh: row.leaderName, en: row.leaderName),
            leadFace: nil,
            size: size,
            have: row.joinedCount ?? 0,
            tags: [],
            verified: nil,
            applied: row.applied,
            canApply: row.canApply,
            distance: L10LiveCopy.distance(row.distanceMeters)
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
                        stateBox(symbol: "person.crop.circle", CheinCopy(zh: "登录后找队友", en: "Log in to find teammates"), nil,
                              action: CheinCopy(zh: "登录", en: "Log in")) { router.to("login") }
                    case "error":
                        stateBox(symbol: "exclamationmark.triangle", CheinCopy(zh: "队伍没能加载", en: "Couldn't load teams"), nil,
                              action: CheinCopy(zh: "重试", en: "Retry")) { Task { await load() } }
                    case "no-area":
                        stateBox(symbol: "location", CheinCopy(zh: "先开始漫游", en: "Start a roam first"),
                              CheinCopy(zh: "附近的公开队伍按你的漫游区域查找", en: "Open teams are found around your roam area"),
                              action: CheinCopy(zh: "去漫游", en: "Go roam")) { router.to("roam") }
                    default:
                        if sample { game }
                        stateBox(symbol: "ticket", CheinCopy(zh: "先报名这一场", en: "Sign up for this session first"),
                              CheinCopy(zh: "持本场票才能找队友", en: "Hold a ticket for this session to find teammates"),
                              action: CheinCopy(zh: "去报名", en: "Sign up")) {
                            router.to("topic-detail", state: "club-session", params: ["via": "session"])
                        }
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        default:
            if let leading {
                L10TablesLeader(teamID: leading, live: live, sample: false)
            } else {
                tables
            }
        }
    }

    /// The floor of round tables: normal, unverified, all-full, empty, loading, and one table open (table, asking,
    /// refused, joined).
    private var tables: some View {
        L10TablesFloor(teams: tableTeams,
                       subtitle: sample ? CheinCopy(zh: "外滩夜行 · 周五 19:30", en: "Bund Night Walk · Fri 19:30") : nil,
                       live: live, sample: sample, state: current, verified: current != "unverified",
                       loading: current == "loading", onStart: { createTeam() }, onLeading: { leading = $0 })
    }

    private var tableTeams: [L10TablesTeam] {
        if sample { return current == "empty" ? [] : L10TablesSample.teams(lang, allFull: current == "all-full") }
        return liveTeams.map { team in
            L10TablesTeam(id: team.id, title: team.name.text(lang), leader: team.lead.text(lang), taken: team.have, size: team.size,
                          distance: team.distance, applied: team.applied, canApply: team.canApply)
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

    @ViewBuilder private func sheetBody(_ item: L10PickupSheet) -> some View {
        switch item {
        case .create:
            L10TablesStartSheet(sample: sample, onClose: { sheet = nil }) { draft in
                sheet = nil
                if sample {
                    shown = "leader"
                    session.feel(.success)
                    session.say(draft.visible ? CheinCopy(zh: "已发起 · 附近持票的人能看到", en: "Started · ticket holders nearby can see it")
                                              : CheinCopy(zh: "已发起 · 用加入码叫朋友", en: "Started · invite friends with the code"), lang)
                } else {
                    // The create call needs the registration and takes no name: the existing page finishes it.
                    router.to("team-create", params: ["size": String(draft.size), "inviteOnly": draft.visible ? "0" : "1"])
                }
            }
        case .code:
            L10PickupCodeSheet(live: live, onClose: { sheet = nil }, onJoined: { joinedID in
                sheet = nil
                if let joinedID {
                    router.to("team-detail", state: "member", params: ["teamId": String(joinedID)])
                } else {
                    shown = "joined"
                }
                session.say(CheinCopy(zh: "已加入队伍", en: "Joined the team"), lang)
            }, initialError: state == "wrong-code" ? CheinCopy(zh: "加入码不对", en: "That code doesn't match").text(lang) : nil)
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
    @State private var code = ""
    @State private var error: String?
    @State private var busy = false
    @State private var scanning = false

    var body: some View {
        L10PickupSheetFrame(title: CheinCopy(zh: "输入加入码", en: "Enter join code"), onClose: onClose) {
            CheinTextField(CheinCopy(zh: "队长给你的 6 位加入码", en: "6-character code from the lead").text(lang),
                           text: $code, error: error, keyboard: .capitals, submitLabel: .join, onSubmit: submit)
            CheinButton(busy ? CheinCopy(zh: "正在加入…", en: "Joining…").text(lang) : CheinCopy(zh: "加入", en: "Join").text(lang),
                        enabled: !busy && code.trimmingCharacters(in: .whitespaces).count >= 4, action: submit)
                .onAppear { if error == nil, let initialError { error = initialError } }
            if L10PickupScanner.isReady {
                CheinButton(CheinCopy(zh: "扫队长的二维码", en: "Scan the lead's QR code").text(lang), kind: .secondary, haptic: .light) {
                    scanning = true
                }
            }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $scanning) {
            NavigationStack {
                L10PickupScannerView { value in
                    scanning = false
                    code = String(value.suffix(6)).uppercased()
                    submit()
                }
                .ignoresSafeArea()
                .navigationTitle(CheinCopy(zh: "扫队长的二维码", en: "Scan the lead's QR code").text(lang))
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

    private func submit() {
        let value = code.trimmingCharacters(in: .whitespaces).uppercased()
        guard !value.isEmpty, !busy else { return }
        guard let live else {
            onJoined(nil)
            return
        }
        busy = true
        error = nil
        Task { @MainActor in
            defer { busy = false }
            switch await live.lookUpInvite(code: value) {
            case .found(let preview):
                switch await live.joinTeam(teamID: preview.teamID, code: preview.code) {
                case .joined(let id): onJoined(id)
                case .ticketRequired: error = CheinCopy(zh: "先报名这一场才能加入", en: "Sign up for this session first").text(lang)
                case .full: error = CheinCopy(zh: "这支队伍已满", en: "This team is full").text(lang)
                case .ended: error = CheinCopy(zh: "这场已经结束", en: "This session has ended").text(lang)
                case .rejected(let message): error = message ?? CheinCopy(zh: "没能加入", en: "Couldn't join").text(lang)
                default: error = CheinCopy(zh: "网络开小差了，请重试", en: "Network hiccup, try again").text(lang)
                }
            case .wrongCode(let message):
                error = message ?? CheinCopy(zh: "加入码不对", en: "That code doesn't match").text(lang)
            default:
                error = CheinCopy(zh: "网络开小差了，请重试", en: "Network hiccup, try again").text(lang)
            }
        }
    }
}

struct L10PickupSafetySheet: View {
    @Environment(\.cheinLang) private var lang
    let onClose: () -> Void
    private static let rows: [(String, CheinCopy)] = [
        ("person.2", CheinCopy(zh: "第一次见面，约在集合点等人多的公共场所", en: "Meet first at the meeting point or another busy public place")),
        ("ticket", CheinCopy(zh: "不要转账、代买票或私下交易", en: "No transfers, proxy ticket buying or private deals")),
        ("exclamationmark.triangle", CheinCopy(zh: "感觉不对就点「举报」，城瘾安全团队 24 小时处理", en: "If something feels off, tap Report — the safety team responds 24/7")),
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
    @MainActor static var isReady: Bool {
        #if canImport(VisionKit) && os(iOS)
        return DataScannerViewController.isSupported && DataScannerViewController.isAvailable
        #else
        return false
        #endif
    }
}

#if canImport(VisionKit) && os(iOS)
private struct L10PickupScannerView: UIViewControllerRepresentable {
    let onCode: (String) -> Void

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
        let onCode: (String) -> Void
        var started = false
        private var delivered = false
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !delivered else { return }
            for item in addedItems {
                if case .barcode(let code) = item, let value = code.payloadStringValue, !value.isEmpty {
                    delivered = true
                    onCode(value)
                    return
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
