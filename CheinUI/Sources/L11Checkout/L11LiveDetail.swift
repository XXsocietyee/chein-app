import CheinRoute
import SwiftUI
import CheinDesign
import CheinAssets

// QA-201: `activity-detail` and `official-detail` in the live app. The same paper layout as `ActivityDetailView` /
// `OfficialDetailView` (stamp hero, kicker, stats, `.r2-list` rows, one primary in the bottom dock), filled only from
// the server read. A section whose fields the server did not send is left out.

/// The https cover over a paper stamp; nothing until it loads (the stamp keeps its own fill).
struct L11LiveCover: View {
    let url: String?

    static func remote(_ raw: String?) -> URL? {
        guard let raw else { return nil }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.lowercased().hasPrefix("https://"), let url = URL(string: text) else { return nil }
        return url
    }

    /// A cover that is missing, still loads or failed is the dark card with the symbol in ink2 (as 我的模板 draws
    /// it), never a light block on the black page.
    var body: some View {
        #if DEBUG
        if let bundled = L11LiveSample.bundledCover(url) {
            // CheinHost pictures only: the scripted answers name a bundled picture (`L11LiveSample`).
            CheinPicture(bundled)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        } else {
            network
        }
        #else
        network
        #endif
    }

    private var network: some View {
        CheinRemotePicture(url: Self.remote(url), fill: CheinPaper.card, ink: CheinPaper.ink2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Page state of one live detail read. `loading` until the first answer; `missingParam` when the link has no usable id
/// (no request is sent).
enum L11LivePhase<Value: Sendable & Equatable>: Equatable {
    case missingParam
    case loading
    case read(L11LiveRead<Value>)

    /// The `activityState` / `officialState` word the shell states of the preview pages use.
    var stateWord: String {
        switch self {
        case .missingParam: "missing-param"
        case .loading: "loading"
        case .read(.failed): "error"
        case .read(.notFound): "empty"
        case .read(.clubOnly): "gate"
        case .read(.cancelled), .read(.cancelledWithOrder): "cancelled"
        case .read(.loaded): "normal"
        }
    }
}

struct L11LiveDetailRoot: View {
    static let registrationPage = "l11-live-registration"

    let pageID: String
    let rawID: String?
    let data: any L11CheckoutData
    /// 我的项目 › 取消活动: the host's cancel form is open once the event is read. It only opens; the host still sends it.
    var asksCancel = false
    @State private var path: [L11Dest] = []
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinLaneStack(path: $path) {
            L11LiveDetailPage(pageID: pageID, id: L11LiveIDs.valid(rawID), data: data, asksCancel: asksCancel) { path.append($0) }
        } destination: { dest in
            destination(dest)
        }
    }

    @ViewBuilder
    private func destination(_ dest: L11Dest) -> some View {
        if dest.id == Self.registrationPage, let flow = data.registration(activityID: dest.params["id"] ?? "") {
            flow
        } else {
            CheinRoutedPage(id: dest.id, state: dest.state, params: dest.params) {
                L11Scroll {
                    L11Status(systemImage: "doc.text", title: CheinCopy(zh: "页面暂时无法打开", en: "This page can’t be opened right now").text(lang))
                }
                .l11Nav(title: "", showsTitle: false, back: { if !path.isEmpty { path.removeLast() } }, trailing: { EmptyView() })
            }
        }
    }
}

struct L11LiveDetailPage: View {
    let pageID: String
    let id: String?
    let data: any L11CheckoutData
    let asksCancel: Bool
    let go: (L11Dest) -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinLocalBack) private var localBack
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented
    @State private var activity: L11LivePhase<L11LiveActivity> = .loading
    @State private var official: L11LivePhase<L11LiveOfficialEvent> = .loading
    @State private var loads = 0
    /// Pull-to-refresh reads that came back, so the official page's 榜单 · 奖励 · 全城点亮 read again too.
    @State private var pulls = 0
    @State private var reloading = false
    /// Sign-in state of the last read; coming back signed in (or out) reads the event again for the new viewer.
    @State private var readAsSignedIn: Bool?
    @State private var tool: L11LiveTool?
    @State private var placeOpen = false
    /// 写评价 opened the review sheet.
    @State private var reviewOpen = false
    /// 取消活动并退款 of the host opened its reason form.
    @State private var cancelOpen = false
    /// `asksCancel` opened the form already; 收起 keeps it closed.
    @State private var cancelAsked = false
    /// QA-521: the sign-up or waitlist form was opened from here; coming back reads the event again (joined, left, or
    /// signed up), so a finished sign-up shows 查看报名 and the new count instead of a second 报名.
    @State private var waitlistOpened = false
    /// Native audit 1224 #21: the sentence after a failed pull, in the L11 banner; cleared after two seconds.
    @State private var refreshNote: String?
    /// The official event whose publish-check answered yes for this account: 主办控制台 is offered (MP official-detail
    /// `od-organizer-entry`, index.js:341-361).
    @State private var organizes: String?
    @Environment(\.cheinRootTab) private var rootTab

    private var isOfficial: Bool { pageID == "official-detail" }

    /// The loaded official event of a signed-in account, the key of the publish-check read.
    private var organizerProbe: String? {
        guard isOfficial, data.isSignedIn, case .read(.loaded(let value)) = official else { return nil }
        return value.id
    }

    /// 主办控制台 of this event, only after its publish-check said yes.
    private func organizeAction(_ eventID: String) -> (() -> Void)? {
        guard organizes == eventID else { return nil }
        let open = go
        return { open(L11Dest("official-organizer", params: ["id": eventID])) }
    }

    /// One publish-check per event and account; anything but a yes leaves the row out.
    @MainActor private func probeOrganizer() async {
        guard let eventID = organizerProbe else { organizes = nil; return }
        guard organizes != eventID else { return }
        guard let number = Int(eventID), number > 0, let organizer = CheinData.resolve(L11OrganizerData.self) else { return }
        let allowed = await organizer.canOrganize(eventID: number)
        guard organizerProbe == eventID else { return }
        organizes = allowed ? eventID : nil
    }
    private var stateWord: String { isOfficial ? official.stateWord : activity.stateWord }
    private var hidesTools: Bool { stateWord != "normal" }
    private var offersHostCancel: Bool {
        if !isOfficial, case .read(.loaded(let value)) = activity { return value.action == .hostCancel }
        return false
    }

    var body: some View {
        L11Scroll(scrollTo: cancelOpen ? L11LiveHostCancelForm.anchor : nil) {
            content
        }
        // #21: pulling down reads the event again; what is shown stays while it reads and after a failed read.
        .refreshable { await pullRefresh() }
        .overlay(alignment: .bottom) {
            if let refreshNote { L11ToastBanner(text: refreshNote) }
        }
        .task(id: refreshNote) {
            guard let note = refreshNote else { return }
            AccessibilityNotification.Announcement(note).post()
            try? await Task.sleep(for: .seconds(2))
            if refreshNote == note { refreshNote = nil }
        }
        // K3 (#1035): every dock is the kit bar `L11Dock` (padding, then `cheinBottomFade(overlapping: 14)`); a
        // VStack(spacing: 0) holds a bar that can be absent.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if !hidesTools { dock }
            }
        }
        .l11Nav(title: hidesTools ? (isOfficial ? t("官方活动", "Official event") : t("活动", "Event")) : "", showsTitle: hidesTools, back: back) {
            if !hidesTools, shareRequest != nil { L11LiveToolButton(official: isOfficial, tool: $tool) }
        }
        .modifier(L11LiveTools(request: shareRequest, tool: $tool, topic: topicOpener, signIn: { go(L11Dest("login")) }))
        // HTML zzz-r2-1219f.js :101: the meeting point opens its sheet. ui-3 (#1030): the shared map rows
        // (CheinMapApp: 苹果地图, 高德地图 / 腾讯地图 when installed, 复制地址) instead of an own Apple Maps link.
        .cheinSheet(isPresented: $placeOpen, kind: .medium) {
            if let event = placedActivity, let place = event.place {
                L11LiveAddressSheet(name: place, address: event.address ?? place, point: event.point, onClose: { placeOpen = false })
            }
        }
        .cheinSheet(isPresented: $reviewOpen, kind: .tall) {
            if let event = placedActivity {
                L11LiveReviewSheet(activityID: event.id, data: data, reread: { Task { await pullRefresh() } },
                                   close: { reviewOpen = false })
            }
        }
        .task(id: loads) { await load() }
        .task(id: organizerProbe) { await probeOrganizer() }
        .onChange(of: offersHostCancel) { _, offers in
            guard asksCancel, offers, !cancelAsked else { return }
            cancelAsked = true
            cancelOpen = true
        }
        .onAppear {
            if let readAsSignedIn, readAsSignedIn != data.isSignedIn { loads += 1 }
            else if waitlistOpened { Task { await pullRefresh() } }
            waitlistOpened = false
        }
    }

    /// The loaded event as the share sheet hands it on; nil until the server answered.
    private var shareRequest: CheinSendToChatRequest? {
        if isOfficial, case .read(.loaded(let value)) = official { return L11SendToChat.request(value) }
        if !isOfficial, case .read(.loaded(let value)) = activity { return L11SendToChat.request(value) }
        return nil
    }

    /// 查看主题路线: the theme's server id (`id`, the parameter `topic-detail` reads a server topic by); nil hides the row.
    private var topicOpener: (() -> Void)? {
        guard !isOfficial, case .read(.loaded(let value)) = activity, let topicID = L11LiveIDs.valid(value.topicID) else { return nil }
        return { go(L11Dest("topic-detail", params: ["id": topicID])) }
    }

    /// 主理人 / 主办方: the host's own page (`member-profile`, MP `goUserInfo` with `collaboratorsList[0].memberId`). The
    /// server sends no shop id, so a shop host also opens its member's page; without a member id the row stays a label.
    private func hostOpener(_ value: L11LiveActivity) -> (() -> Void)? {
        guard let member = L11LiveIDs.valid(value.hostMemberID) else { return nil }
        let open = go
        return { open(L11Dest("member-profile", params: ["id": member])) }
    }

    /// 退款进度 for a viewer who signed up to the cancelled event; nil for anyone else.
    private func ordersOpener(_ value: L11LiveActivity) -> (() -> Void)? {
        guard value.hasOwnOrder else { return nil }
        let open = go
        return { open(L11Dest("order-list")) }
    }

    /// 写评价 (MP `openComment`): signed out it signs in first; nil while the app offers no writer for this route.
    private func reviewOpener(_ value: L11LiveActivity) -> (() -> Void)? {
        guard data.reviewWriteOpen(activityID: value.id) else { return nil }
        let open = go
        let signedIn = data.isSignedIn
        return { if signedIn { reviewOpen = true } else { open(L11Dest("login")) } }
    }

    private func back() {
        if let localBack { localBack() }
        else if isPresented { dismiss() }
        else if !CheinRoute.exitRoute() { dismiss() }
    }

    private func load() async {
        guard let id else {
            activity = .missingParam
            official = .missingParam
            return
        }
        let signedIn = data.isSignedIn
        if isOfficial {
            let result = await data.officialEvent(id: id)
            guard !Task.isCancelled else { return }
            official = .read(result)
        } else {
            let result = await data.activity(id: id)
            guard !Task.isCancelled else { return }
            // QA-521: the event shows at once; a slow waitlist answer only changes its button later.
            if case .read(.loaded) = activity {} else { activity = .read(result) }
            let answered = await withWaitlist(result)
            guard !Task.isCancelled else { return }
            activity = .read(answered)
        }
        readAsSignedIn = signedIn
        reloading = false
    }

    private func withWaitlist(_ result: L11LiveRead<L11LiveActivity>) async -> L11LiveRead<L11LiveActivity> {
        guard case .loaded(let event) = result, let place = await data.waitlist(for: event) else { return result }
        return .loaded(event.with(action: .waitlist(place)))
    }

    /// #21: what a pull leaves on the page. A failed read keeps what is shown (nil); any answer replaces it.
    static func pulled<V: Sendable & Equatable>(_ result: L11LiveRead<V>) -> L11LivePhase<V>? {
        if case .failed = result { return nil }
        return .read(result)
    }

    static let refreshFailed = CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")

    /// #21: the pull's read, the same one the page opens with (`data.activity` / `data.officialEvent`).
    private func pullRefresh() async {
        guard let id, stateWord != "loading" else { return }
        let signedIn = data.isSignedIn
        let next: Bool
        if isOfficial {
            let result = await data.officialEvent(id: id)
            guard !Task.isCancelled else { return }
            if let phase = Self.pulled(result) { official = phase; next = true } else { next = false }
        } else {
            let result = await withWaitlist(await data.activity(id: id))
            guard !Task.isCancelled else { return }
            if let phase = Self.pulled(result) { activity = phase; next = true } else { next = false }
        }
        if next { readAsSignedIn = signedIn; pulls += 1 } else { refreshNote = Self.refreshFailed.text(lang) }
    }

    /// Reads the official event again without leaving the page: after a sign-in and after a settled sign-up.
    private func refreshOfficial() async -> Bool {
        guard let id else { return false }
        let signedIn = data.isSignedIn
        let result = await data.officialEvent(id: id)
        guard case .loaded = result else { return false }
        official = .read(result)
        readAsSignedIn = signedIn
        return true
    }

    private var officialSignup: L11LiveOfficialSignup? {
        guard isOfficial, let id else { return nil }
        return data.officialSignup(eventID: id) { await refreshOfficial() }
    }

    private var placedActivity: L11LiveActivity? {
        guard !isOfficial, case .read(.loaded(let value)) = activity else { return nil }
        return value
    }

    private var browseTitle: String { t("看看其他活动", "Browse events") }

    /// 看看其他活动: the 官方活动 list (`activity-list`), as the HTML pushes it.
    private func browse() { go(L11Dest("activity-list")) }

    /// 查看我的订单 / 退款进度: the order list (MP subpackageMember/order/order); the read names no order id.
    private func openOrders() { go(L11Dest("order-list")) }

    private func retry() {
        guard !reloading else { return }
        reloading = true
        loads += 1
    }

    // MARK: states

    @ViewBuilder
    private var content: some View {
        switch stateWord {
        case "loading":
            L11Skeleton()
        case "error":
            L11Status(
                systemImage: "wifi.slash",
                // HTML zzz-r2-1219f.js :84 (activity) and :184 (official): the official page says what failed.
                title: isOfficial ? t("活动详情加载失败", "Couldn’t load this event") : t("活动没能打开", "Couldn’t open this event"),
                detail: t("检查网络后重试", "Check your connection and try again"),
                actionTitle: t("重试", "Try again"),
                busy: reloading,
                action: retry
            )
        // HTML zzz-r2-1219f.js :85-86 (activity) and :185-186 (official): one title, one line, 看看其他活动.
        case "empty" where isOfficial:
            L11Status(
                systemImage: "tray",
                title: t("活动内容不可用", "Event unavailable"),
                detail: t("活动可能已下线", "It may have been taken down"),
                actionTitle: browseTitle,
                action: browse
            )
        case "missing-param" where isOfficial:
            L11Status(
                systemImage: "link",
                title: t("链接已失效", "This link has expired"),
                actionTitle: browseTitle,
                action: browse
            )
        case "empty":
            L11Status(
                systemImage: "calendar",
                title: t("活动不存在", "Event not found"),
                detail: t("可能已被主办方删除", "The organizer may have removed it"),
                actionTitle: browseTitle,
                action: browse
            )
        case "missing-param":
            L11Status(
                systemImage: "link",
                title: t("链接不完整", "Incomplete link"),
                detail: t("换个入口再试", "Try opening it another way"),
                actionTitle: browseTitle,
                action: browse
            )
        case "cancelled":
            // u3-allin 1226: the server sends no body. MP `onCancelledAction`: a viewer with an order goes to 我的订单, where
            // the refund shows; anyone else 看看其他活动.
            if case .read(.cancelledWithOrder) = activity {
                L11Status(
                    systemImage: "xmark.circle",
                    title: t("主办方已取消", "Canceled by the organizer"),
                    detail: t("退款进度见订单", "See the refund in your order"),
                    actionTitle: t("查看我的订单", "View my orders"),
                    action: openOrders
                )
            } else {
                L11Status(
                    systemImage: "xmark.circle",
                    title: t("主办方已取消", "Canceled by the organizer"),
                    detail: t("这场活动不再开放报名", "This event is no longer open for sign-up"),
                    actionTitle: browseTitle,
                    action: browse
                )
            }
        case "gate":
            // HTML zzz-r2-1219f.js :87: 查看俱乐部 opens the club; without its id, 看看其他活动.
            if let club = gateClub {
                L11Status(
                    systemImage: "lock.fill",
                    title: t("俱乐部成员活动", "Members-only event"),
                    detail: gateDetail,
                    actionTitle: t("查看俱乐部", "View club"),
                    action: { go(L11Dest("club-detail", params: ["id": club])) }
                )
            } else {
                L11Status(
                    systemImage: "lock.fill",
                    title: t("俱乐部成员活动", "Members-only event"),
                    detail: gateDetail,
                    actionTitle: browseTitle,
                    action: browse
                )
            }
        default:
            if case .read(.loaded(let value)) = official, isOfficial {
                let signup = officialSignup
                L11LiveOfficialBody(event: value, recovery: signup?.recovery, safety: signup?.safety,
                                    attendance: value.hasAttendance && data.isSignedIn
                                        ? L11LiveAttendanceSection(eventID: value.id, signedUp: value.signedUp, data: data, note: { refreshNote = $0 },
                                                                   signIn: { go(L11Dest("login")) })
                                        : nil,
                                    openTask: { openTask($0, in: value) },
                                    organize: organizeAction(value.id), refreshes: pulls)
            } else if case .read(.loaded(let value)) = activity {
                L11LiveActivityBody(activity: value, openPlace: { placeOpen = true }, topic: topicOpener)
                    .hostOpens(hostOpener(value))
                    .ordersOpen(ordersOpener(value))
                    .playsOpen({ (templateID: String) -> Void in go(L11Dest("template-detail", params: ["id": "live-" + templateID])) })
                    .reviewWrites(reviewOpener(value))
                if cancelOpen, value.action == .hostCancel {
                    L11LiveHostCancelForm(id: value.id, free: value.isFree, data: data, close: { cancelOpen = false }, reread: { await load() })
                        .id(L11LiveHostCancelForm.anchor)
                }
            }
        }
    }

    /// The server's gate sentence on the Chinese page (`L11ServerSentence`), else our own line.
    private var gateDetail: String {
        var server: String?
        if case .read(.clubOnly(let message, _)) = activity { server = message }
        return L11ServerSentence.shown(server, lang, zh: "加入俱乐部后查看", en: "Join the club to see it")
    }

    private var gateClub: String? {
        guard case .read(.clubOnly(_, let club)) = activity else { return nil }
        return L11LiveIDs.valid(club)
    }

    // MARK: dock

    private var action: L11LiveAction? {
        if isOfficial, case .read(.loaded(let value)) = official { return value.action }
        if !isOfficial, case .read(.loaded(let value)) = activity { return value.action }
        return nil
    }

    @ViewBuilder
    private var dock: some View {
        if isOfficial, case .read(.loaded(let value)) = official, let next = value.next {
            L11Dock {
                L11DockButton(title: Self.nextTitle(next).text(lang)) { runNext(next, in: value) }
                    .accessibilityIdentifier("official.next")
            }
        } else if isOfficial, action == L11LiveAction.signIn || action == L11LiveAction.signUp {
            // The app draws this button: it signs in, sends the request and shows its progress in place.
            if let signup = officialSignup {
                L11Dock { signup.button }
            }
        } else {
            actionDock
        }
    }

    // MARK: official tasks

    static func nextTitle(_ next: L11LiveOfficialNext) -> CheinCopy {
        switch next {
        case .roam(let light): return light ? CheinCopy(zh: "去点亮 · 点亮城市", en: "Light up the city") : CheinCopy(zh: "去漫游 · 验证到达", en: "Roam to verify arrival")
        case .theme: return CheinCopy(zh: "完成绑定主题后自动同步", en: "Finish the linked theme")
        }
    }

    /// MP official-detail `onMissionTap` (index.js:548-562): the state first, then the task's own way.
    private func openTask(_ mission: L11LiveMission, in event: L11LiveOfficialEvent) {
        switch event.stage {
        case .paused: refreshNote = t("活动已暂停", "Event paused"); return
        case .ended: refreshNote = t("活动已结束", "Event ended"); return
        default: break
        }
        if case .unsupported = mission.kind { refreshNote = t("该任务类型暂不支持核验", "This task type can’t be verified yet"); return }
        guard event.signedUp else { refreshNote = t("报名后才能完成任务", "Sign up to complete tasks"); return }
        switch mission.kind {
        case .arrival(let code): openRoam(event, missionCode: code)
        case .theme(let topicID): go(L11Dest("topic-detail", params: ["id": topicID]))
        case .automatic: refreshNote = t("完成绑定主题后会自动同步本活动", "Finishing the linked theme syncs this event")
        case .plain, .unsupported: break
        }
    }

    private func openRoam(_ event: L11LiveOfficialEvent, missionCode: String?) {
        data.handOfficialEventToRoam(eventID: event.id, missionCode: missionCode)
        if let rootTab { rootTab("roam", nil, nil) } else { go(L11Dest("roam")) }
    }

    private func runNext(_ next: L11LiveOfficialNext, in event: L11LiveOfficialEvent) {
        switch next {
        case .roam: openRoam(event, missionCode: nil)
        case .theme(let topicID): go(L11Dest("topic-detail", params: ["id": topicID]))
        }
    }

    private var signUpTitle: String {
        guard case .read(.loaded(let value)) = activity else { return t("报名", "Sign up") }
        return L11LiveSignUpTitle.text(value.tickets).text(lang)
    }

    /// QA-508: nobody has paid for a free event, so its button names no refund, like the form it opens.
    private var hostCancelTitle: String {
        if case .read(.loaded(let value)) = activity, value.isFree { return t("取消活动", "Cancel event") }
        return t("取消活动并退款", "Cancel event and refund")
    }

    @ViewBuilder
    private var actionDock: some View {
        switch action {
        case .signIn?:
            L11Dock {
                L11DockButton(title: t("登录后报名", "Sign in to sign up")) { go(L11Dest("login")) }
                    .accessibilityIdentifier("activity.signin")
            }
        case .signUp?:
            L11Dock {
                L11DockButton(title: signUpTitle) {
                    guard let id else { return }
                    waitlistOpened = true
                    go(L11Dest(L11LiveDetailRoot.registrationPage, params: ["id": id]))
                }
                .accessibilityIdentifier("activity.signup")
            }
        case .waitlist(let place)?:
            L11Dock {
                L11DockButton(title: place.title.text(lang)) {
                    guard let id else { return }
                    waitlistOpened = true
                    go(L11Dest(L11LiveDetailRoot.registrationPage, params: ["id": id]))
                }
                .accessibilityIdentifier("activity.waitlist")
            }
        case .signedUp?:
            L11Dock {
                L11DockButton(title: t("查看报名", "View my ticket")) { go(L11Dest("ticket-wallet", params: L11LiveIDs.walletParams(event: id))) }
            }
        case .hostCancel?:
            // The form has its own button.
            if !cancelOpen {
                L11Dock {
                    L11Pill(title: hostCancelTitle, kind: .destructive, haptic: .light) { cancelOpen = true }
                        .accessibilityIdentifier("activity.hostCancel.footer")
                }
            }
        case .unavailable(let reason)?:
            L11Dock {
                L11DockButton(title: reason.text(lang), enabled: false) {}
                    .accessibilityIdentifier("activity.signup.unavailable")
            }
        case .notice(let sentence)?:
            L11Dock {
                Text(sentence.text(lang))
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinPaper.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .accessibilityIdentifier("activity.signup.notice")
            }
        case nil:
            EmptyView()
        }
    }

    private func t(_ zh: String, _ en: String) -> String { L11TextPair.text(lang, zh: zh, en: en) }
}

/// QA-570: the server names an event's type in Chinese only. The English page shows the types it has a word for and
/// leaves out the others; the Chinese page shows them as sent.
enum L11LiveCategory {
    static let english: [String: String] = [
        "城市漫步": "City walk", "城市定向": "City Orienteering", "自由探索": "Free Explore", "展览": "Exhibition",
        "咖啡": "Coffee", "餐饮": "Dining", "书店": "Bookstore", "文创": "Creative goods", "酒吧": "Bar",
    ]

    static func text(_ category: String?, _ lang: CheinLang) -> String? {
        guard let category, lang == .en else { return category }
        let words: [String] = category.components(separatedBy: " · ").compactMap { (word: String) -> String? in
            if let known = english[word] { return known }
            let han: Bool = word.unicodeScalars.contains { (0x3400...0x9FFF).contains($0.value) }
            return han || word.isEmpty ? nil : word
        }
        return words.isEmpty ? nil : words.joined(separator: " · ")
    }
}

enum L11LiveStageWord {
    static func word(_ stage: L11LiveStage, server: String?, lang: CheinLang) -> String {
        switch stage {
        case .open:
            if let server, !server.isEmpty { return server }
            return L11TextPair.text(lang, zh: "报名中", en: "Open")
        case .upcoming: return L11TextPair.text(lang, zh: "即将开始", en: "Starting soon")
        case .full: return L11TextPair.text(lang, zh: "已满员", en: "Full")
        case .ended: return L11TextPair.text(lang, zh: "已结束", en: "Ended")
        case .cancelled: return L11TextPair.text(lang, zh: "已取消", en: "Canceled")
        case .paused: return L11TextPair.text(lang, zh: "已暂停", en: "Paused")
        }
    }

    static func tone(_ stage: L11LiveStage) -> Color {
        switch stage {
        case .open: CheinPaper.jade
        case .upcoming, .full, .paused: CheinPaper.warn
        case .ended: CheinPaper.ink3
        case .cancelled: CheinPaper.danger
        }
    }

    static func seal(_ title: String) -> String {
        title.trimmingCharacters(in: .whitespacesAndNewlines).first.map(String.init) ?? "城"
    }
}

// MARK: - Activity

struct L11LiveActivityBody: View {
    let activity: L11LiveActivity
    /// Opens the meeting-point sheet; the row has no chevron without it.
    var openPlace: (() -> Void)?
    /// Opens the event's theme route (`topic-detail`); nil hides the 主题路线 row.
    var topic: (() -> Void)?
    /// Opens the host's page; nil leaves the host row without a chevron.
    var openHost: (() -> Void)?
    @Environment(\.cheinLang) private var lang

    func hostOpens(_ open: (() -> Void)?) -> L11LiveActivityBody {
        var copy = self
        copy.openHost = open
        return copy
    }

    /// 玩法: opens the template (`template-detail`, library id `live-<id>`, MP `goTemplateDetail`); nil: plain rows.
    var openPlay: ((String) -> Void)?

    func playsOpen(_ open: ((String) -> Void)?) -> L11LiveActivityBody {
        var copy = self
        copy.openPlay = open
        return copy
    }

    /// 退款进度 of a cancelled event the viewer signed up for; nil leaves the row without a link.
    var openOrders: (() -> Void)?

    func ordersOpen(_ open: (() -> Void)?) -> L11LiveActivityBody {
        var copy = self
        copy.openOrders = open
        return copy
    }

    /// 写评价 of the 评价 section; nil leaves the button out.
    var writeReview: (() -> Void)?

    func reviewWrites(_ open: (() -> Void)?) -> L11LiveActivityBody {
        var copy = self
        copy.writeReview = open
        return copy
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            L11PaperHero(picture: "", seal: L11LiveStageWord.seal(activity.name), title: activity.name, sub: activity.dateText,
                         coverURL: activity.coverURL) {
                L11Kicker(status: L11LiveStageWord.word(activity.stage, server: activity.statusText, lang: lang),
                          tone: L11LiveStageWord.tone(activity.stage), words: [L11LiveCategory.text(activity.category, lang)].compactMap { $0 },
                          stacksAtAccessibilitySize: true)
            } meta: {
                EmptyView()
            }
            if activity.stage == .cancelled {
                // HTML zzz-r2-1219f.js :91: 主办方已取消, 原因：…, 退款进度 → the order (MP index.wxml:24-28).
                L11StatusRow(symbol: "exclamationmark.triangle", tint: CheinPaper.danger, title: t("主办方已取消", "Canceled by the organizer"),
                             sub: activity.cancelReason.map { (reason: String) -> String in t("原因：\(reason)", "Reason: \(reason)") },
                             value: openOrders == nil ? nil : t("退款进度", "Refund"), action: openOrders)
                    .padding(.top, 22)
            }
            if !stats.isEmpty {
                CheinPaperStats(stats).padding(.top, 22)
            }
            whenWhere
            if let about = activity.about {
                CheinPaperSection(t("关于", "About"))
                Text(about)
                    .font(.chein(.body))
                    .lineSpacing(5)
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinPaperMetric.side)
            }
            if let host = activity.host {
                CheinPaperSection(activity.hostIsShop ? t("主办方", "Organizer") : t("主理人", "Host"))
                CheinPaperList {
                    CheinPaperRow(host, subtitle: activity.hostIsShop ? t("商家", "Merchant") : t("发起人 · 主理人", "Founder · host"),
                                  chevron: openHost != nil, titleWeight: .semibold, action: openHost) {
                        L11Avatar(name: host, index: 0)
                            .scaleEffect(40 / CheinHit.minimum)
                            .frame(width: 40, height: 40)
                            // The row reads the name; the letter is decoration.
                            .accessibilityHidden(true)
                    }
                }
            }
            if !activity.plays.isEmpty {
                // HTML zzz-r2-1219f.js :107: 玩法, each row opens its template.
                CheinPaperSection(t("玩法", "Play"))
                CheinPaperList {
                    ForEach(Array(activity.plays.enumerated()), id: \.element.id) { index, play in
                        CheinPaperRow(play.title, subtitle: playMeta(play), chevron: play.templateID != nil && openPlay != nil,
                                      separator: index == 0 ? nil : 70, titleWeight: .semibold, action: playAction(play)) {
                            CheinPaperLeadIcon("square.grid.2x2")
                        }
                    }
                }
            }
            if !activity.tickets.isEmpty {
                CheinPaperSection(t("票种", "Tickets"))
                CheinPaperList {
                    ForEach(Array(activity.tickets.enumerated()), id: \.element.id) { index, ticket in
                        CheinPaperRow(ticket.name, subtitle: ticketMeta(ticket), chevron: false, separator: index == 0 ? nil : 16,
                                      titleWeight: .semibold) {
                            EmptyView()
                        } trailing: {
                            if let price = ticket.price {
                                Text(price > 0 ? L11Money.plain(price) : t("免费", "Free"))
                                    .font(.chein(.body, weight: .bold))
                                    .foregroundStyle(ticket.soldOut || ticket.closed ? CheinPaper.ink3 : CheinPaper.ink)
                                    .monospacedDigit()
                            }
                        }
                    }
                }
            }
            L11LiveReviewsSection(activity: activity, write: writeReview)
        }
    }

    /// `R2.stats`: only the numbers the server sent. 起价 is the lowest known price of a ticket still open.
    private var stats: [CheinPaperStat] {
        var items: [CheinPaperStat] = []
        if let joined = activity.joined { items.append(CheinPaperStat(t("已报名", "Going"), value: "\(joined)")) }
        if let rating = activity.rating { items.append(CheinPaperStat(t("评分", "Rating"), value: rating)) }
        let prices = activity.tickets.filter { !$0.closed }.compactMap(\.price)
        if let from = prices.min() {
            items.append(CheinPaperStat(t("起价", "From"), value: from > 0 ? L11Money.plain(from) : t("免费", "Free")))
        }
        return items
    }

    @ViewBuilder
    private var whenWhere: some View {
        // HTML zzz-r2-1219f.js :99-102: 时间, 集合点 (opens its sheet), 主题路线.
        if activity.dateText != nil || activity.place != nil || topic != nil {
            CheinPaperSection(t("时间与地点", "When and where"))
            CheinPaperList {
                if let date = activity.dateText {
                    // HTML :99: 报名截止 under the date; with several tickets each says its own in 票种.
                    CheinPaperRow(date, subtitle: soleDeadline.map { (deadline: String) -> String in t("报名截止 \(deadline)", "Sign-up closes \(deadline)") },
                                  chevron: false, titleWeight: .semibold) { CheinPaperLeadIcon("calendar") }
                }
                if let place = activity.place {
                    CheinPaperRow(place, subtitle: t("集合点", "Meeting point"), chevron: openPlace != nil,
                                  separator: activity.dateText == nil ? nil : 70, titleWeight: .semibold,
                                  action: openPlace) {
                        L11PinLeadIcon()
                    }
                    .accessibilityHint(openPlace == nil ? Text(verbatim: "") : Text(t("打开集合点", "Opens the meeting point")))
                }
                if let topic {
                    CheinPaperRow(t("主题路线", "Theme route"),
                                  separator: activity.dateText == nil && activity.place == nil ? nil : 70,
                                  titleWeight: .semibold, action: topic) {
                        CheinPaperLeadIcon("point.topleft.down.to.point.bottomright.curvepath")
                    }
                }
            }
        }
    }

    private func playAction(_ play: L11LivePlay) -> (() -> Void)? {
        guard let id = play.templateID, let openPlay else { return nil }
        return { openPlay(id) }
    }

    /// `4-6 人 · 60 分钟`; only the parts the server sent.
    private func playMeta(_ play: L11LivePlay) -> String? {
        var parts: [String] = []
        if let players = play.players { parts.append(t("\(players) 人", "\(players) players")) }
        if let minutes = play.minutes { parts.append(t("\(minutes) 分钟", "\(minutes) min")) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// The deadline of the only ticket, for the date row.
    private var soleDeadline: String? {
        activity.tickets.count == 1 ? activity.tickets.first?.deadline : nil
    }

    /// MP index.wxml:86-89: the session line, then the ticket's text and its 报名截止 (several tickets only; one ticket
    /// says it under the date).
    private func ticketMeta(_ ticket: L11LiveTicket) -> String? {
        var parts: [String] = []
        if let when = ticket.when { parts.append(when) }
        if ticket.soldOut { parts.append(t("已售罄", "Sold out")) }
        else if let left = ticket.left { parts.append(t("剩余 \(left) 张", "Remaining \(left)")) }
        if ticket.closed && !ticket.soldOut { parts.append(t("报名已截止", "Sign-up closed")) }
        else if activity.tickets.count > 1, let deadline = ticket.deadline { parts.append(t("报名截止 \(deadline)", "Sign-up closes \(deadline)")) }
        var lines: [String] = parts.isEmpty ? [] : [parts.joined(separator: " · ")]
        if let detail = ticket.detail { lines.append(detail) }
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }

    private func t(_ zh: String, _ en: String) -> String { L11TextPair.text(lang, zh: zh, en: en) }
}

// MARK: - Official event

struct L11LiveOfficialBody: View {
    let event: L11LiveOfficialEvent
    var recovery: AnyView?
    var safety: AnyView?
    /// 集合与联系 and 到场签到 of a new event, after the overview as the mini-program places them.
    var attendance: L11LiveAttendanceSection?
    /// A tap on a task (MP `onMissionTap`); nil draws the tasks as plain rows.
    var openTask: ((L11LiveMission) -> Void)?
    /// 主办控制台, only after this account's publish-check said yes (HTML zzz-r2-1219f.js :251, state `organizer`).
    var organize: (() -> Void)?
    /// Counts the page's refreshes, for the parts that read on their own.
    var refreshes = 0
    @Environment(\.cheinLang) private var lang

    @ViewBuilder private var metaLabels: some View {
        if let date = event.dateText {
            Label {
                Text(date).monospacedDigit()
            } icon: {
                Image(systemName: "calendar").foregroundStyle(CheinPaper.ink2)
            }
        }
        if let city = event.city {
            Label {
                Text(city)
            } icon: {
                CheinPin(style: .subhead).foregroundStyle(CheinPaper.ink2)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            L11PaperHero(picture: "", seal: L11LiveStageWord.seal(event.title), title: event.title, sub: event.subtitle,
                         coverURL: event.coverURL) {
                L11Kicker(status: showsSignedUp ? t("已报名", "Signed up") : L11LiveStageWord.word(event.stage, server: nil, lang: lang),
                          tone: showsSignedUp ? CheinPaper.coral : L11LiveStageWord.tone(event.stage),
                          words: [t("城瘾官方", "Chein official")] + [L11LiveCategory.text(event.category, lang)].compactMap { $0 },
                          stacksAtAccessibilitySize: true)
            } meta: {
                // HTML zzz-r2-1219f.js :196-197: kicker 状态 · 城瘾官方 · 分类; the date and the pin city in the meta row.
                if event.dateText != nil || event.city != nil {
                    // Large type: the two labels stack instead of being cut.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 16) { metaLabels }
                        VStack(alignment: .leading, spacing: 6) { metaLabels }
                    }
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(CheinPaper.ink)
                    // `.r2-hero-meta{margin-top:14px}`: 10 sat 8 pt closer to the line above than the approved page (and
                    // the sample page, whose row centres in its 44 pt tap height).
                    .padding(.top, 18)
                }
            }
            if let recovery { recovery }
            if let notice = event.notice {
                L11StatusRow(symbol: event.stage == .paused ? "pause.circle" : "exclamationmark.triangle",
                             tint: CheinPaper.warn, title: notice)
                    .padding(.top, 22)
            }
            if !stats.isEmpty {
                CheinPaperStats(stats).padding(.top, 22)
            }
            if let attendance { attendance }
            if let story = event.story {
                CheinPaperSection(t("活动介绍", "Highlights"))
                Text(story)
                    .font(.chein(.body))
                    .lineSpacing(5)
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinPaperMetric.side)
            }
            if !event.missions.isEmpty {
                CheinPaperSection(t("任务", "Tasks"))
                CheinPaperList {
                    ForEach(Array(event.missions.enumerated()), id: \.element.id) { index, mission in
                        CheinPaperRow(mission.title, subtitle: mission.detail, chevron: false, separator: index == 0 ? nil : 70,
                                      titleWeight: .semibold, action: taskAction(mission)) {
                            CheinPaperLeadIcon(mission.done == true ? "checkmark.seal.fill" : "flag")
                        } trailing: {
                            if let word = Self.taskWord(mission) {
                                CheinPaperDot(word.text(lang), color: Self.taskTone(mission))
                            }
                        }
                    }
                }
            }
            L11OfficialStandingsSection(eventID: event.id, refreshes: refreshes)
            if let organize {
                CheinPaperSection(t("主办", "Organizer"))
                CheinPaperList {
                    CheinPaperRow(t("主办控制台", "Host console"), subtitle: t("发布 · 暂停 · 恢复", "Publish · pause · resume"),
                                  titleWeight: .semibold, action: organize) {
                        CheinPaperLeadIcon("gearshape")
                    }
                }
            }
            if let safety { safety }
        }
    }

    /// A verified task and a plain row of an old event do nothing; every other task answers its tap.
    private func taskAction(_ mission: L11LiveMission) -> (() -> Void)? {
        guard let openTask, mission.done != true, mission.kind != .plain else { return nil }
        return { openTask(mission) }
    }

    /// The task's word as the approved page draws it: 已验证 · 去验证 · 自动同步 · 暂不支持.
    static func taskWord(_ mission: L11LiveMission) -> CheinCopy? {
        if mission.done == true { return CheinCopy(zh: "已验证", en: "Verified") }
        switch mission.kind {
        case .plain: return nil
        case .arrival: return CheinCopy(zh: "去验证", en: "Verify")
        case .theme, .automatic: return CheinCopy(zh: "自动同步", en: "Auto-sync")
        case .unsupported: return CheinCopy(zh: "暂不支持", en: "Not supported")
        }
    }

    static func taskTone(_ mission: L11LiveMission) -> Color {
        if mission.done == true { return CheinPaper.jade }
        if case .arrival = mission.kind { return CheinPaper.coral }
        return CheinPaper.ink3
    }

    /// 已报名 replaces 报名中 / 即将开始 only; an ended or paused event keeps its own word.
    private var showsSignedUp: Bool { event.signedUp && (event.stage == .open || event.stage == .upcoming) }

    private var stats: [CheinPaperStat] {
        var items: [CheinPaperStat] = []
        if let joined = event.participants { items.append(CheinPaperStat(t("参与", "Joined"), value: L11Count.grouped(joined))) }
        if !event.missions.isEmpty { items.append(CheinPaperStat(t("任务", "Tasks"), value: "\(event.missions.count)")) }
        return items
    }

    private func t(_ zh: String, _ en: String) -> String { L11TextPair.text(lang, zh: zh, en: en) }
}

/// The sign-up button, as HTML zzz-r2-1219f.js :127 words it for the chosen ticket: 报名 · ¥68 for a priced ticket,
/// 免费报名 when it is free. The live page has no ticket choice, so a price shows only when one ticket is open; a
/// price the server did not send is never shown.
enum L11LiveSignUpTitle {
    static func text(_ tickets: [L11LiveTicket]) -> CheinCopy {
        let open = tickets.filter { !$0.closed && !$0.soldOut }
        let prices = open.map(\.price)
        if !prices.isEmpty, prices.allSatisfy({ $0 == 0 }) { return CheinCopy(zh: "免费报名", en: "Sign up free") }
        if open.count == 1, let price = prices[0], price > 0 {
            return CheinCopy(zh: "报名 · \(L11Money.plain(price))", en: "Sign up · \(L11Money.plain(price))")
        }
        return CheinCopy(zh: "报名", en: "Sign up")
    }
}


// MARK: - Official attendance

/// 集合与联系 and 到场签到 of a new official event (MP `cy-event-attendance`, official-detail/index.wxml:91), drawn as the
/// approved page draws them (`OfficialDetailView.checkInSections`): the meeting row opens the shared map sheet, the host
/// row asks before it dials, the check-in row shows the server's code. Nothing is drawn until the first answer.
struct L11LiveAttendanceSection: View {
    let eventID: String
    /// The sign-up the event read last; a new sign-up reads the attendance again.
    let signedUp: Bool
    let data: any L11CheckoutData
    /// The page's one-line banner.
    let note: (String) -> Void
    let signIn: () -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.openURL) private var openURL
    @State private var read: L11LiveAttendanceRead?
    @State private var busy = false
    @State private var codeOpen = false
    @State private var placeOpen = false
    @State private var dialAsk = false
    @State private var rotateAsk = false
    /// The last claim had no answer or was refused: the sheet offers 轻点重试 instead of waiting.
    @State private var codeMissing = false
    /// The answer to 轻点重试 or 更换签到码, under the code while the sheet is open.
    @State private var sheetNote: String?

    private var attendance: L11LiveAttendance? {
        if case .loaded(let value)? = read { return value }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch read {
            case nil:
                // A real view, so the read below starts (a `.task` on an empty view never runs).
                Color.clear.frame(height: 0)
            case .absent?:
                Color.clear.frame(height: 0)
            case .failed?:
                CheinPaperSection(t("集合与联系", "Meet and contact"))
                CheinPaperList {
                    CheinPaperRow(t("集合信息加载失败", "Couldn’t load the meeting details"), chevron: false, titleWeight: .semibold,
                                  action: { Task { await reload() } }) {
                        CheinPaperLeadIcon("exclamationmark.triangle")
                    } trailing: {
                        Text(t("重试", "Try again"))
                            .font(.chein(.subhead, weight: .medium))
                            .foregroundStyle(CheinPaper.coral)
                    }
                }
            case .loaded(let value)?:
                meet(value)
                if let checkIn = value.checkIn { checkInPart(value, checkIn) }
            }
        }
        .task(id: "\(eventID)|\(signedUp)") { await reload() }
        .cheinSheet(isPresented: $placeOpen, kind: .medium) {
            if let value = attendance, let name = value.meetName {
                L11LiveAddressSheet(name: name, address: value.address ?? name, point: value.point, onClose: { placeOpen = false })
            }
        }
        .sheet(isPresented: $codeOpen) { codeSheet }
        .alert("", isPresented: $dialAsk) {
            Button(t("取消", "Cancel"), role: .cancel) {}
            Button(t("拨打", "Call")) { dial() }
        } message: {
            Text(t("拨打「\(hostWord)」的电话？", "Call \(hostWord)?"))
        }
    }

    private var hostWord: String { attendance?.hostName ?? t("主办方", "the organizer") }

    @ViewBuilder
    private func meet(_ value: L11LiveAttendance) -> some View {
        if value.meetName != nil || value.dial != nil {
            CheinPaperSection(t("集合与联系", "Meet and contact"))
            CheinPaperList {
                if let name = value.meetName {
                    CheinPaperRow(name, subtitle: value.meetLine?.text(lang), chevron: false, titleWeight: .semibold,
                                  action: { placeOpen = true }) {
                        L11PinLeadIcon()
                    } trailing: {
                        Text(t("导航", "Directions"))
                            .font(.chein(.subhead, weight: .medium))
                            .foregroundStyle(CheinPaper.coral)
                    }
                }
                if value.dial != nil {
                    CheinPaperRow(value.hostName ?? t("联系主办", "Contact the organizer"), subtitle: t("主办方", "Organizer"), chevron: false,
                                  separator: value.meetName == nil ? nil : 70, titleWeight: .semibold, action: { dialAsk = true }) {
                        CheinPaperLeadIcon("phone")
                    } trailing: {
                        Text(t("拨打", "Call"))
                            .font(.chein(.subhead, weight: .medium))
                            .foregroundStyle(CheinPaper.coral)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func checkInPart(_ value: L11LiveAttendance, _ checkIn: L11LiveAttendance.CheckIn) -> some View {
        CheinPaperSection(t("到场签到", "Check-in")) {
            switch checkIn {
            case .done: CheinPaperDot(t("已签到", "Checked in"), color: CheinPaper.jade)
            case .closed: CheinPaperDot(t("已截止", "Closed"), color: CheinPaper.ink3)
            case .opensAt(let time): CheinPaperDot(t("\(time) 开放", "Opens \(time)"), color: CheinPaper.warn)
            case .open: CheinPaperDot(t("可签到", "Open"), color: CheinPaper.jade)
            }
        }
        CheinPaperList {
            switch checkIn {
            case .done(let at):
                CheinPaperRow(at.isEmpty ? t("已签到", "Checked in") : t("已签到 · \(at)", "Checked in · \(at)"), chevron: false,
                              titleWeight: .semibold) {
                    CheinPaperLeadIcon("checkmark.seal.fill", tint: CheinPaper.jade)
                }
            case .closed:
                CheinPaperRow(t("签到已截止", "Check-in has closed"), subtitle: t("不影响继续玩和领奖", "You can still play and earn rewards"),
                              chevron: false, titleWeight: .semibold) {
                    CheinPaperLeadIcon("clock")
                }
            case .opensAt(let time):
                CheinPaperRow(t("签到 \(time) 开放", "Check-in opens at \(time)"), subtitle: t("到集合点给主办扫一下", "The host scans it at the meeting point"),
                              chevron: false, titleWeight: .semibold) {
                    CheinPaperLeadIcon("clock")
                }
            case .open:
                CheinPaperRow(t("出示我的签到码", "Show my check-in code"), subtitle: t("到集合点给主办扫一下", "The host scans it at the meeting point"),
                              titleWeight: .semibold, action: showCode) {
                    CheinPaperLeadIcon("qrcode")
                }
            }
        }
    }

    // MARK: code

    private var codeSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    L11CheckInTicket(
                        kicker: t("到场签到", "Check-in"),
                        title: attendance?.bib.map { t("号码布 \($0)", "Bib \($0)") } ?? t("我的签到码", "My check-in code"),
                        sub: attendance?.meetLine?.text(lang) ?? attendance?.meetName ?? "",
                        rows: [],
                        notch: CheinPaper.ground
                    ) {
                        codePicture
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if let sheetNote {
                        Text(sheetNote)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.ink2)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.top, 14)
                            .accessibilityIdentifier("official.code-note")
                    }
                    CheinPaperList(side: CheinSpace.side) {
                        if codeMissing && attendance?.codePicture == nil {
                            CheinPaperRow(t("签到码没加载成功 · 轻点重试", "The code didn’t load · Tap to retry"), chevron: false,
                                          titleWeight: .semibold, action: claim) {
                                CheinPaperLeadIcon("arrow.clockwise")
                            }
                        }
                        if attendance?.hasCode == true, attendance?.checkIn != nil, !isDone {
                            CheinPaperRow(t("更换签到码", "Change code"), separator: codeMissing ? 70 : nil, titleWeight: .semibold,
                                          action: { rotateAsk = true }) {
                                CheinPaperLeadIcon("arrow.triangle.2.circlepath")
                            }
                        }
                        CheinPaperRow(t("刷新签到状态", "Refresh status"), separator: 70, titleWeight: .semibold,
                                      action: { Task { await reload() } }) {
                            CheinPaperLeadIcon("checkmark")
                        }
                    }
                    .padding(.top, 18)
                }
                .padding(.bottom, 24)
            }
            .background(CheinPaper.ground)
            .navigationTitle(t("我的签到码", "My check-in code"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { codeOpen = false } label: {
                        Image(systemName: "xmark").font(.chein(.body, weight: .semibold))
                    }
                    .foregroundStyle(CheinPaper.ink)
                    .accessibilityLabel(Text(t("关闭", "Close")))
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinPaper.ground)
        .alert(t("更换签到码？", "Change the check-in code?"), isPresented: $rotateAsk) {
            Button(t("取消", "Cancel"), role: .cancel) {}
            Button(t("更换", "Change")) { rotate() }
        } message: {
            Text(t("旧码会失效，签到记录保留。", "The old code stops working; your check-in record stays."))
        }
    }

    private var isDone: Bool {
        if case .done? = attendance?.checkIn { return true }
        return false
    }

    @ViewBuilder
    private var codePicture: some View {
        if let raw = attendance?.codePicture, let url = L11LiveCover.remote(raw) {
            CheinRemotePicture(url: url, mode: .fit, label: t("我的签到码", "My check-in code"), exactPixels: true) { state in
                if state == .failed {
                    Text(t("签到码没加载成功", "The code didn’t load"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                } else {
                    ProgressView().tint(CheinPaper.ink2)
                }
            }
            .frame(width: 200, height: 200)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else if busy || !codeMissing {
            ProgressView().tint(CheinPaper.ink2)
                .frame(width: 200, height: 200)
                .accessibilityLabel(Text(t("正在加载签到码", "Loading the code")))
        } else {
            Image(systemName: "qrcode")
                .font(.system(size: 64))
                .foregroundStyle(CheinPaper.ink3)
                .frame(width: 200, height: 200)
                .accessibilityHidden(true)
        }
    }

    private func showCode() {
        sheetNote = nil
        codeOpen = true
        if attendance?.hasCode != true { claim() }
    }

    private func reload() async {
        let next = await data.officialAttendance(eventID: eventID)
        guard !Task.isCancelled else { return }
        read = next
    }

    /// One request per tap; the page reads again whatever the answer, and never claims a code it did not read.
    private func claim() {
        guard !busy else { return }
        busy = true
        sheetNote = nil
        codeMissing = false
        Task {
            let result = await data.claimCheckInCode(eventID: eventID)
            await reload()
            busy = false
            switch result {
            case .done: codeMissing = attendance?.codePicture == nil
            case .refused(let sentence):
                codeMissing = true
                sheetNote = L11ServerSentence.shown(sentence, lang, zh: "暂时无法领取签到码", en: "The code isn’t available right now")
            case .unconfirmed:
                codeMissing = attendance?.codePicture == nil
            case .signedOut:
                codeOpen = false
                signIn()
            }
        }
    }

    private func rotate() {
        guard !busy else { return }
        busy = true
        sheetNote = nil
        Task {
            let result = await data.rotateCheckInCode(eventID: eventID)
            await reload()
            busy = false
            switch result {
            case .done: sheetNote = t("签到码已更换", "Code changed")
            case .refused(let sentence):
                sheetNote = L11ServerSentence.shown(sentence, lang, zh: "签到码没有更换", en: "The code wasn’t changed")
            case .unconfirmed: sheetNote = t("更换结果未确认，已刷新", "Not confirmed yet; refreshed")
            case .signedOut:
                codeOpen = false
                signIn()
            }
        }
    }

    private func dial() {
        guard let url = attendance?.dial else { return }
        openURL(url) { accepted in
            if !accepted { note(t("拨号未完成，请重试", "The call didn’t start. Try again")) }
        }
    }

    private func t(_ zh: String, _ en: String) -> String { L11TextPair.text(lang, zh: zh, en: en) }
}
