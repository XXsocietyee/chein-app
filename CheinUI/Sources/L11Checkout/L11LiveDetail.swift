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
        case .read(.cancelled): "cancelled"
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
    @State private var reloading = false
    /// Sign-in state of the last read; coming back signed in (or out) reads the event again for the new viewer.
    @State private var readAsSignedIn: Bool?
    @State private var tool: L11LiveTool?
    @State private var placeOpen = false
    /// 取消活动并退款 of the host opened its reason form.
    @State private var cancelOpen = false
    /// `asksCancel` opened the form already; 收起 keeps it closed.
    @State private var cancelAsked = false
    /// QA-521: the waitlist form was opened from here; coming back reads the event again (joined, left, or signed up).
    @State private var waitlistOpened = false
    /// Native audit 1224 #21: the sentence after a failed pull, in the L11 banner; cleared after two seconds.
    @State private var refreshNote: String?

    private var isOfficial: Bool { pageID == "official-detail" }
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
        .task(id: loads) { await load() }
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
        if next { readAsSignedIn = signedIn } else { refreshNote = Self.refreshFailed.text(lang) }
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
            // u3-allin 1226: the server sends no body, so the page has nothing else to offer; 看看其他活动 leads on.
            L11Status(
                systemImage: "xmark.circle",
                title: t("主办方已取消", "Canceled by the organizer"),
                detail: t("这场活动不再开放报名", "This event is no longer open for sign-up"),
                actionTitle: browseTitle,
                action: browse
            )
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
                L11LiveOfficialBody(event: value, recovery: signup?.recovery, safety: signup?.safety)
            } else if case .read(.loaded(let value)) = activity {
                L11LiveActivityBody(activity: value, openPlace: { placeOpen = true }, topic: topicOpener)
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
        if isOfficial, action == L11LiveAction.signIn || action == L11LiveAction.signUp {
            // The app draws this button: it signs in, sends the request and shows its progress in place.
            if let signup = officialSignup {
                L11Dock { signup.button }
            }
        } else {
            actionDock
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
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            L11PaperHero(picture: "", seal: L11LiveStageWord.seal(activity.name), title: activity.name, sub: activity.dateText,
                         coverURL: activity.coverURL) {
                L11Kicker(status: L11LiveStageWord.word(activity.stage, server: activity.statusText, lang: lang),
                          tone: L11LiveStageWord.tone(activity.stage), words: [activity.category].compactMap { $0 },
                          stacksAtAccessibilitySize: true)
            } meta: {
                EmptyView()
            }
            if activity.stage == .cancelled {
                L11StatusRow(symbol: "exclamationmark.triangle", tint: CheinPaper.danger, title: t("主办方已取消", "Canceled by the organizer"))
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
                    CheinPaperRow(host, subtitle: activity.hostIsShop ? t("商家", "Merchant") : nil, chevron: false, titleWeight: .semibold) {
                        L11Avatar(name: host, index: 0)
                            .scaleEffect(40 / CheinHit.minimum)
                            .frame(width: 40, height: 40)
                            // The row reads the name; the letter is decoration.
                            .accessibilityHidden(true)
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
                    CheinPaperRow(date, chevron: false, titleWeight: .semibold) { CheinPaperLeadIcon("calendar") }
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

    private func ticketMeta(_ ticket: L11LiveTicket) -> String? {
        var parts: [String] = []
        if let when = ticket.when { parts.append(when) }
        if ticket.soldOut { parts.append(t("已售罄", "Sold out")) }
        else if let left = ticket.left { parts.append(t("剩余 \(left) 张", "Remaining \(left)")) }
        if ticket.closed && !ticket.soldOut { parts.append(t("报名已截止", "Sign-up closed")) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func t(_ zh: String, _ en: String) -> String { L11TextPair.text(lang, zh: zh, en: en) }
}

// MARK: - Official event

struct L11LiveOfficialBody: View {
    let event: L11LiveOfficialEvent
    var recovery: AnyView?
    var safety: AnyView?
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
                          words: [t("城瘾官方", "Chein official")] + [event.category].compactMap { $0 },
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
                                      titleWeight: .semibold) {
                            CheinPaperLeadIcon(mission.done == true ? "checkmark.seal.fill" : "flag")
                        }
                    }
                }
            }
            if let safety { safety }
        }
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

