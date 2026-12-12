import CheinDesign
import SwiftUI

/// Prototype timings that CheinMotion does not tokenise.
enum L01Time {
    /// Template carousel in `proto/pages/core/roots.js`.
    static let carousel: TimeInterval = 3
    /// Seal hold in `proto/pages/onboarding/onboarding.js`.
    static let stampHold: TimeInterval = 0.9
    /// Avatar long-press in `proto/proto.js`.
    static let statusHold: TimeInterval = 0.45
    /// After a location grant, the prototype moves on by itself.
    static let allowAdvance: TimeInterval = 1.3
    static let allowAdvanceReduced: TimeInterval = 0.9
}

enum L01Presence: String, CaseIterable, Identifiable {
    case online, idle, dnd, invisible
    var id: String { rawValue }
    var title: CheinCopy {
        switch self {
        case .online: CheinCopy(zh: "在线", en: "Online")
        case .idle: CheinCopy(zh: "闲置", en: "Idle")
        case .dnd: CheinCopy(zh: "请勿打扰", en: "Do not disturb")
        case .invisible: CheinCopy(zh: "隐身", en: "Invisible")
        }
    }
}

enum L01Sheet: Identifiable, Equatable {
    case qr
    case share
    case impactCard
    case account(String)
    case playerCode
    case shareProfile
    case widgetEdit
    case standby

    var id: String {
        switch self {
        case .qr: "qr"
        case .share: "share"
        case .impactCard: "impact-card"
        case .account(let key): "account-\(key)"
        case .playerCode: "player-code"
        case .shareProfile: "share-profile"
        case .widgetEdit: "wg-edit"
        case .standby: "standby"
        }
    }
}

struct L01MenuItem: Identifiable {
    let id = UUID()
    let title: CheinCopy
    var destructive = false
    let action: () -> Void
}

struct L01Menu: Identifiable {
    let id = UUID()
    var title: CheinCopy? = nil
    var message: CheinCopy? = nil
    let items: [L01MenuItem]
}

struct L01Ask: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let message: CheinCopy
    let confirm: CheinCopy
    var destructive = false
    let action: () -> Void
}

struct L01Undo: Identifiable {
    let id = UUID()
    let message: CheinCopy
    let restore: () -> Void
}

final class L01Session: ObservableObject {
    @Published var rootID = "home"
    @Published var stack: [String] = []
    @Published var states: [String: String] = [:]
    @Published var tab: CheinTab = .home
    @Published var menuExpanded = false
    @Published var dockCollapsed = false
    @Published var contentScrolled = false
    @Published var homeInFeed = false
    @Published var plusVisible = false
    @Published var outcome: CheinCopy?
    @Published var sheet: L01Sheet?
    @Published var menu: L01Menu?
    @Published var ask: L01Ask?
    @Published var undo: L01Undo?
    @Published var presence: L01Presence = .online
    @Published var statusOpen = false
    @Published var playing = false
    @Published var formNote: String?

    @Published var clubsTab = 0
    @Published var postTab = 0
    @Published var meTab = 0
    @Published var roamTab = 0
    @Published var templateTab = 0
    @Published var templateChip = 0
    @Published var carousel = 0
    @Published var channelQuery = ""
    @Published var hiddenChannels: Set<String> = []
    @Published var liked: Set<String> = []
    @Published var followed: Set<String> = []
    @Published var reposted: Set<String> = []
    @Published var loginPhone = ""
    @Published var loginCode = ""
    @Published var preciseOn = true
    @Published var locationOnce = false
    @Published var autoAdvance = false
    @Published var districtIndex = 0
    @Published var holdHint: CheinCopy?
    @Published var safetyPick = 0
    @Published var safetyDur = 0
    @Published var seeBattery = true
    @Published var seeETA = true
    @Published var sharing = false
    @Published var shareMinutes = 58
    @Published var nearbyWho = 0
    @Published var hideNight = true
    @Published var hideRoam = false
    @Published var memoryEra = 0
    @Published var memoryID: String?
    @Published var creditAnonymous = false
    @Published var withdrawn = false
    @Published var widgetSky = "day"
    @Published var widgetLook = "default"
    @Published var widgetNotes = false
    @Published var interested = false
    @Published var widgetRoaming = false
    @Published var removedWidgets: Set<String> = []
    @Published var jiggling = false
    @Published var widgetEditKey = "city"
    @Published var lockRect = 0
    @Published var standbyNight = true
    @Published var booted = false
    private var undoToken = UUID()
    private var carouselToken = 0

    var currentID: String { stack.last ?? rootID }

    func state(for id: String) -> String { states[id] ?? "normal" }

    func setState(_ id: String, _ value: String) { states[id] = value }

    var showsMiniPlayer: Bool {
        guard stack.isEmpty else { return false }
        if rootID == "roam" { return roamTab == 0 }
        if rootID == "home" { return homeInFeed }
        return false
    }

    var hidesDock: Bool {
        if !stack.isEmpty { return true }
        if rootID.hasPrefix("onb-") { return true }
        if (rootID == "post-feed" || rootID == "template") && plusVisible { return true }
        return false
    }

    var loginDigits: String { loginPhone.filter(\.isNumber) }
    var codeDigits: String { loginCode.filter(\.isNumber) }

    var loginReady: Bool {
        state(for: "login") != "submitting" && loginDigits.count >= 11 && codeDigits.count == 6
    }

    var loginMissing: CheinCopy {
        if state(for: "login") == "submitting" { return CheinCopy(zh: "正在登录", en: "Signing in") }
        if loginDigits.count < 11 { return CheinCopy(zh: "还差手机号", en: "Need a phone number") }
        return CheinCopy(zh: "还差验证码", en: "Need the verification code")
    }

    var district: L01Fixtures.District { L01Fixtures.districts[districtIndex] }

    func boot(page: String, state: String) {
        guard !booted else { return }
        booted = true
        states[page] = state
        if L01Frame.rootIDs.contains(page) {
            rootID = page
            stack = []
            syncTab(page)
        } else {
            rootID = "home"
            stack = [page]
        }
        applyPageState(page, state)
    }

    func applyPageState(_ page: String, _ state: String) {
        switch page {
        case "login":
            if state == "error" || state == "submitting" { loginPhone = "138 0000 0000" }
        case "widgets-gallery":
            switch state {
            case "dawn", "dusk", "night": widgetSky = state
            case "clear", "tinted": widgetLook = state
            case "annotated": widgetNotes = true
            case "normal":
                widgetSky = "day"
                widgetLook = "default"
                widgetNotes = false
            default: break
            }
        case "safety-share":
            sharing = state == "sharing"
        case "privacy-nearby":
            nearbyWho = state == "visible" ? 1 : 0
        case "onb-account":
            let key = state == "normal" ? "save" : String(state.dropFirst(5))
            sheet = .account(key)
        case "impact-memory":
            memoryID = state == "mine-empty" ? nil : "m8"
        default: break
        }
    }

    func open(_ id: String) {
        let dest = CheinLink.to(id)
        statusOpen = false
        if L01Frame.rootIDs.contains(dest) {
            if ["home", "roam", "clubs", "post-feed"].contains(dest) { menuExpanded = false }
            rootID = dest
            stack = []
            syncTab(dest)
            dockCollapsed = false
            return
        }
        stack.append(dest)
        if states[dest] == nil { states[dest] = "normal" }
        applyPageState(dest, state(for: dest))
    }

    func back() {
        guard !stack.isEmpty else { return }
        stack.removeLast()
    }

    func select(tab next: CheinTab) {
        if dockCollapsed {
            dockCollapsed = false
            return
        }
        let id: String
        switch next {
        case .home: id = "home"
        case .roam: id = "roam"
        case .clubs: id = "clubs"
        case .posts: id = "post-feed"
        }
        open(id)
    }

    func tapAvatar() {
        if rootID != "me" || !stack.isEmpty {
            open("me")
            menuExpanded = true
        } else if !menuExpanded {
            menuExpanded = true
        } else {
            statusOpen.toggle()
        }
    }

    func syncTab(_ id: String) {
        switch id {
        case "home": tab = .home
        case "roam": tab = .roam
        case "clubs": tab = .clubs
        case "post-feed": tab = .posts
        default: break
        }
    }

    func updateScroll(_ y: CGFloat) {
        guard stack.isEmpty else { return }
        let scrolled = y < -CheinSpace.hit
        contentScrolled = scrolled
        if rootID == "home" {
            homeInFeed = y < -(CheinSpace.rowHeight * 6)
        }
        if rootID == "post-feed" || rootID == "template" {
            plusVisible = scrolled
        } else {
            dockCollapsed = scrolled
            plusVisible = false
        }
    }

    func toast(_ copy: CheinCopy) { outcome = copy }

    func presentShare() { sheet = .share }

    func askConfirm(_ ask: L01Ask) { self.ask = ask }

    func offerUndo(_ message: CheinCopy, restore: @escaping () -> Void) {
        let box = L01Undo(message: message, restore: restore)
        undo = box
        undoToken = box.id
        let token = box.id
        DispatchQueue.main.asyncAfter(deadline: .now() + CheinUndo.window) { [weak self] in
            guard let self, self.undoToken == token else { return }
            self.undo = nil
        }
    }

    func performUndo() {
        undo?.restore()
        undoToken = UUID()
        undo = nil
        toast(CheinCopy(zh: "已撤销", en: "Undone"))
    }

    func startCarousel() {
        carouselToken += 1
        let token = carouselToken
        func tick() {
            DispatchQueue.main.asyncAfter(deadline: .now() + L01Time.carousel) { [weak self] in
                guard let self, self.carouselToken == token, self.currentID == "template" else { return }
                let count = min(3, L01Fixtures.topics.count)
                guard count > 0 else { return }
                self.carousel = (self.carousel + 1) % count
                tick()
            }
        }
        tick()
    }

    func finishLogin() {
        guard loginReady else { return }
        toast(CheinCopy(zh: "已登录", en: "Signed in"))
        open("me")
    }

    func sendCode() {
        if loginDigits.count < 11 {
            toast(CheinCopy(zh: "还差手机号", en: "Need a phone number"))
            return
        }
        toast(CheinCopy(zh: "验证码已发送", en: "Verification code sent"))
    }

    func deleteChannel(_ id: String) {
        hiddenChannels.insert(id)
        hiddenChannels = hiddenChannels
        offerUndo(CheinCopy(zh: "已删除，4 秒内可撤销", en: "Deleted. Undo for 4 seconds")) { [weak self] in
            self?.hiddenChannels.remove(id)
            self?.hiddenChannels = self?.hiddenChannels ?? []
        }
    }

    func toggleLike(_ id: String) {
        if liked.contains(id) {
            liked.remove(id)
            toast(CheinCopy(zh: "已取消赞", en: "Like removed"))
        } else {
            liked.insert(id)
            toast(CheinCopy(zh: "已赞", en: "Liked"))
        }
        liked = liked
    }

    func toggleFollow(_ id: String) {
        if followed.contains(id) {
            followed.remove(id)
            toast(CheinCopy(zh: "已取消关注", en: "Unfollowed"))
        } else {
            followed.insert(id)
            toast(CheinCopy(zh: "已关注", en: "Following"))
        }
        followed = followed
    }

    func toggleRepost(_ id: String) {
        if reposted.contains(id) {
            reposted.remove(id)
            toast(CheinCopy(zh: "已取消转发", en: "Repost canceled"))
        } else {
            reposted.insert(id)
            toast(CheinCopy(zh: "已转发", en: "Reposted"))
        }
        reposted = reposted
    }

    func shareOutcome(_ index: Int) {
        let copies = [
            CheinCopy(zh: "已发送给微信好友", en: "Sent to a WeChat friend"),
            CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments"),
            CheinCopy(zh: "已复制链接", en: "Link copied"),
            CheinCopy(zh: "海报已生成，长按可保存", en: "Poster is ready. Long-press to save"),
            CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
        ]
        toast(copies[index])
        sheet = nil
    }

    func removeWidget(_ key: String) {
        removedWidgets.insert(key)
        removedWidgets = removedWidgets
        jiggling = false
        offerUndo(CheinCopy(zh: "已移除 · 轻点空位可重新添加", en: "Removed. Tap the empty slot to add it back")) { [weak self] in
            self?.removedWidgets.remove(key)
            self?.removedWidgets = self?.removedWidgets ?? []
        }
    }
}

struct L01Text: View {
    @Environment(\.cheinLang) private var lang
    let copy: CheinCopy
    init(_ copy: CheinCopy) { self.copy = copy }
    var body: some View {
        Text(copy.text(lang))
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct L01Button: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var kind: CheinButton.Kind = .primary
    var enabled: Bool = true
    var disabledReason: CheinCopy? = nil
    var haptic: CheinHaptic = .medium
    let action: () -> Void

    var body: some View {
        CheinButton(
            title.text(lang),
            kind: kind,
            enabled: enabled,
            disabledReason: disabledReason?.text(lang),
            haptic: haptic,
            action: action
        )
    }
}

struct L01IconButton: View {
    let system: String
    var label: CheinCopy
    var haptic: CheinHaptic = .selection
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(CheinColor.textPrimary)
        .accessibilityLabel(Text(label.text(lang)))
        .cheinHaptic(haptic, trigger: taps)
    }
}

struct L01Segments: View {
    @Environment(\.cheinLang) private var lang
    let titles: [CheinCopy]
    @Binding var index: Int

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(titles.indices, id: \.self) { i in
                    CheinChip(titles[i].text(lang), isOn: index == i) { index = i }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .cheinHaptic(.selection, trigger: index)
    }
}

struct L01Empty: View {
    let title: CheinCopy
    let detail: CheinCopy
    var actionTitle: CheinCopy? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Image(systemName: "sparkles")
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
            L01Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(detail)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
            if let actionTitle, let action {
                L01Button(title: actionTitle, action: action)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
    }
}

struct L01Skeleton: View {
    var rows: Int = 4
    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            ForEach(0..<rows, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.rowHeight)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(Text("Loading"))
    }
}

struct L01Banner: View {
    let text: CheinCopy
    var actionTitle: CheinCopy? = nil
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.warning)
            L01Text(text)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textPrimary)
            Spacer(minLength: CheinSpace.side)
            if let actionTitle, let action {
                Button {
                    taps += 1
                    action()
                } label: {
                    Text(actionTitle.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                .cheinHaptic(.light, trigger: taps)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L01SignedOut: View {
    var detail: CheinCopy = CheinCopy(zh: "登录城瘾，同步你的票夹、俱乐部和城市印记", en: "Log in to Chein to sync your tickets, clubs, and city stamps")
    @EnvironmentObject private var session: L01Session

    var body: some View {
        L01Empty(
            title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
            detail: detail,
            actionTitle: CheinCopy(zh: "登录", en: "Log in")
        ) { session.open("login") }
    }
}

struct L01SectionHead: View {
    let title: CheinCopy
    var actionTitle: CheinCopy? = nil
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            L01Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Spacer(minLength: CheinSpace.side)
            if let actionTitle, let action {
                Button {
                    taps += 1
                    action()
                } label: {
                    Text(actionTitle.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                .cheinHaptic(.selection, trigger: taps)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }
}

struct L01PushedHeader<Trailing: View>: View {
    let title: CheinCopy
    @ViewBuilder var trailing: () -> Trailing
    @EnvironmentObject private var session: L01Session

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.titleToContent) {
            HStack {
                CheinBackButton { session.back() }
                Spacer(minLength: CheinSpace.side)
                trailing()
            }
            L01Text(title)
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

extension L01PushedHeader where Trailing == EmptyView {
    init(title: CheinCopy) {
        self.title = title
        self.trailing = { EmptyView() }
    }
}

struct L01Card<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }
}

struct L01Scroll<Content: View>: View {
    @EnvironmentObject private var session: L01Session
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            content()
                .background(alignment: .top) {
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: L01OffsetKey.self,
                            value: geo.frame(in: .named("l01scroll")).minY
                        )
                    }
                }
                .padding(.bottom, CheinSpace.rowHeight * 2)
        }
        .coordinateSpace(name: "l01scroll")
        .onPreferenceChange(L01OffsetKey.self) { session.updateScroll($0) }
    }
}

struct L01OffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct L01LinkedPage: View {
    let id: String
    @EnvironmentObject private var session: L01Session

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.titleToContent) {
            L01PushedHeader(title: L01Copy.title(id))
            L01Text(CheinCopy(zh: "打开了 \(id)", en: "Opened \(id)"))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
