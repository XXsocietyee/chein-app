import CheinAssets
import CheinRoute
import CheinDesign
import Combine
import SwiftUI

func C(_ zh: String, _ en: String) -> CheinCopy {
    CheinCopy(zh: zh, en: en)
}

/// Layout stand-ins where CheinDesign has no token at the prototype's size.
/// Hero band uses eight section gaps (the prototype hero is taller than one token).
/// Tight stacks use the 12 pt radius. Icon wells use the 44 pt hit target (prototype wells are slightly smaller).
/// Crop zoom, pan and the 1 pt frame rule are the prototype's crop stage, not spacing tokens.
/// The tab indicator width is the prototype's 36 pt fill thumb (24 + 12).
enum AccountMetrics {
    static let hero = CheinSpace.sectionTop * 8
    static let tight = CheinRadius.s
    static let hair = CheinRadius.xs
    static let profilePhoto = CheinSpace.rowHeight + CheinSpace.fieldHeight
    static let personPhoto = CheinSpace.rowHeight + CheinRadius.l
    static let listPhoto = CheinSpace.cta
    /// proto .member-urow img: 46 pt.
    static let rowPhoto: CGFloat = 46
    /// `.r5a .member-urow`: 70 pt person rows.
    static let personRow: CGFloat = 70
    /// `.r5-ini`: 42 pt seal initial on participant rows.
    static let initial: CGFloat = 42
    /// `.group`: 20 pt corners (measured in the HTML: settings, about, marketing, privacy, deregister, address-list, profile-edit).
    static let groupRadius: CGFloat = CheinRadius.card
    /// `.sd1-gl` (登录的设备) and `.dc-gl` (我的资料副本): the glass lists, 18 pt corners.
    static let glassListRadius: CGFloat = 18
    /// `.r5a .cell .ic`: 40 pt icon tile, 9 pt corners.
    static let tile: CGFloat = 40
    static let tileRadius: CGFloat = 9
    /// proto .member-about img: 80 pt tile.
    static let aboutLogo: CGFloat = 80
    static let dim = 0.35
    static let scrim = 0.72
    static let cropMin: CGFloat = 1
    static let cropMax: CGFloat = 3
    static let cropStep: CGFloat = 0.25
    static let cropSide = CheinSpace.sectionTop * 10
    static let cropPan: CGFloat = 110
    /// proto .member-crop .stage img width.
    static let cropImage: CGFloat = 520
    static let cropScrim = 0.6
    static let cropEdge = 0.8
    static let cropGrid = 0.3
    static let rule: CGFloat = 1
    static let tabMark = CheinSpace.titleToContent + CheinRadius.s
    /// Prototype save, crop, and avatar waits. The 4s undo window is only for swipe-delete.
    static let settle: TimeInterval = 1.3
    /// Prototype large title: collapses into the nav title over 56 pt of scroll (bindLargeTitle in proto.js).
    static let collapse: CGFloat = 56
    /// Prototype stagger: cards and groups rise 14 pt, 40 ms apart, at most ten.
    static let riseLift: CGFloat = 14
    static let riseStep: TimeInterval = 0.04
    /// cy-tabs fill bar: 36 × 3 pt thumb over a 1 pt rule at 8 % white.
    static let thumb: CGFloat = 3
    static let ruleAlpha = 0.08
    /// `.r5a .seg`: 36 pt track, 2 pt inset, 10 pt corners; 32 pt buttons on an 8 pt thumb.
    static let segInset: CGFloat = 2
    static let segRadius: CGFloat = 10
    static let segThumbRadius: CGFloat = 8
    static let segButton: CGFloat = 32
    /// M.busy default wait.
    static let busy: TimeInterval = 0.9
    /// proto .member-hero img.bg filter: blur(2px) brightness(.62) saturate(1.1).
    static let heroBlur: CGFloat = 2
    /// brightness(.62) as a 38 % black wash (multiplicative, like the CSS filter).
    static let heroShade: Double = 0.38
    static let heroSaturation: Double = 1.1
    /// proto .member-thumbs img: 30 pt, 4 pt gap.
    static let thumbSide: CGFloat = 30
    static let thumbGap: CGFloat = 4
    /// proto .member-ptop ring (2 pt) and .pcard::after bottom scrim (.78).
    static let ring: CGFloat = 2
    static let cardScrim: Double = 0.78
    /// proto .member-ptop gap and .stat number/label rhythm: 6 pt.
    static let stackGap: CGFloat = 6
    /// proto .member-doc 15 pt at line-height 1.75: ≈ 11 pt of extra leading.
    static let docLeading: CGFloat = 11
    /// `.state-box .ico` 64 pt tile and `.state-box .btn` 140 pt minimum capsule.
    static let stateTile: CGFloat = 64
    static let stateButton: CGFloat = 140
    /// ui.skeleton: 112 × 70 list thumb, 74 pt profile disc, 120 pt detail block, 260 pt detail cover.
    static let skeletonThumb: CGFloat = 112
    static let skeletonThumbHeight: CGFloat = 70
    static let skeletonDisc: CGFloat = 74
    static let skeletonBlock: CGFloat = 120
    static let skeletonCover: CGFloat = 260
}

/// Scroll position of one account screen, read by the nav bar (scroll edge, inline title) and the large title.
final class AccountScrollModel: ObservableObject {
    static let space = "account.screen"
    @Published var collapse: CGFloat = 0
    @Published var scrolled = false
    @Published var heroPast = false
    @Published var title: CheinCopy?
    var width: CGFloat = 0
    private var base: CGFloat?
    private var heroBase: CGFloat?
    private(set) var titleMinX: CGFloat = 0
    private(set) var titleWidth: CGFloat = 0

    /// How far the page scrolls until the large title has become the inline one. A title taller than the prototype's
    /// 56 pt (accessibility sizes) takes its own height, so no empty gap scrolls by after it is gone.
    static func collapseDistance(titleHeight: CGFloat) -> CGFloat {
        max(AccountMetrics.collapse, titleHeight)
    }

    /// `height`: the title's height at accessibility sizes; 0 keeps the prototype's distance.
    func adoptTitle(_ copy: CheinCopy, frame: CGRect, height: CGFloat) {
        if title != copy { title = copy }
        if base == nil {
            base = frame.minY
            titleMinX = frame.minX
            titleWidth = frame.width
        }
        track(frame.minY, height: height)
    }

    func track(_ minY: CGFloat, height: CGFloat) {
        let travel = (base ?? minY) - minY
        let next = min(1, max(0, travel / Self.collapseDistance(titleHeight: height)))
        if next != collapse { collapse = next }
        let edge = travel > 4
        if edge != scrolled { scrolled = edge }
    }

    func adoptHero(_ copy: CheinCopy, minY: CGFloat) {
        if title != copy { title = copy }
        if heroBase == nil { heroBase = minY }
        trackHero(minY)
    }

    /// proto: hero-past once scrollTop passes max(80, offsetTop − 70).
    func trackHero(_ minY: CGFloat) {
        let start = heroBase ?? minY
        let travel = start - minY
        let past = travel > max(80, start - 70)
        if past != heroPast { heroPast = past }
        let edge = travel > 4
        if edge != scrolled { scrolled = edge }
    }

    func reset() {
        base = nil
        heroBase = nil
        collapse = 0
        scrolled = false
        heroPast = false
    }
}

/// Reports the hero name's position so a clear nav bar fills in and shows it once it scrolls away.
struct AccountHeroTitle: ViewModifier {
    @EnvironmentObject private var scroll: AccountScrollModel
    let title: CheinCopy

    func body(content: Content) -> some View {
        content.background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { scroll.adoptHero(title, minY: proxy.frame(in: .named(AccountScrollModel.space)).minY) }
                    .onChange(of: proxy.frame(in: .named(AccountScrollModel.space)).minY) { _, next in
                        scroll.trackHero(next)
                    }
            }
        }
    }
}

/// When the proto `.rise` entrance runs and when it must be over. Rows are never left hidden: Reduce Motion shows
/// them at once, and an entrance that did not end (the page left, or another presentation took the frame) ends
/// shown without animation.
enum AccountRiseTiming {
    /// The stagger counts at most ten groups.
    static let lastStep = 9
    /// `CheinMotion.pop` (0.36 s response) has settled well within this after its delay.
    static let springSettle: TimeInterval = 0.8

    static func delay(_ index: Int) -> TimeInterval {
        AccountMetrics.riseStep * Double(min(max(index, 0), lastStep))
    }

    /// By then every group of a page has finished its entrance.
    static var settled: TimeInterval { delay(lastStep) + springSettle }

    /// Reduce Motion: no entrance, the group is there from the first frame.
    static func startsShown(reduceMotion: Bool) -> Bool { reduceMotion }
}

/// proto `.rise`: cards and groups float up 14 pt and fade in, 40 ms apart.
struct AccountRise: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let visible = shown || AccountRiseTiming.startsShown(reduceMotion: reduceMotion)
        content
            .opacity(visible ? 1 : 0)
            .offset(y: visible || reduceMotion ? 0 : AccountMetrics.riseLift)
            .scaleEffect(visible || reduceMotion ? 1 : 0.985)
            .onAppear {
                guard !shown else { return }
                guard !reduceMotion else { show(); return }
                withAnimation(CheinMotion.pop.delay(AccountRiseTiming.delay(index))) {
                    shown = true
                }
            }
            // An interrupted entrance (the page went away before it ran) ends with the group shown.
            .onDisappear { show() }
            .task {
                // Safety net: whatever happened to the animated change, the group is shown once the entrance is over.
                try? await Task.sleep(for: .seconds(AccountRiseTiming.settled))
                guard !Task.isCancelled else { return }
                show()
            }
    }

    /// Shows the group at once, without animation.
    private func show() {
        guard !shown else { return }
        var plain = Transaction()
        plain.disablesAnimations = true
        withTransaction(plain) { shown = true }
    }
}

extension View {
    func accountRise(_ index: Int) -> some View {
        modifier(AccountRise(index: index))
    }
}

struct L15Route: Hashable {
    var pageID: String
    var state: String
    var params: [String: String]
}

struct AccountProfile {
    var name: String
    var intro: String
    var phone: String
    var pics: [String]
    var wechat: Bool
    var prefs: [String]
    var avatarReview: Bool
    var uploading: Bool = false
    /// proto 00-base store.profile: avatar 'assets/avatar.jpg', hero img('profile-hero.jpg').
    var avatar: String = "avatar.jpg"
    var hero: String = "member/profile-hero.jpg"
    /// Live only: uploads staged for the next 保存 (the avatar's JPEG preview, the number of new 探索作品, a new QR).
    var stagedAvatar: Data? = nil
    var stagedWorkCount: Int = 0
    var stagedQR: Bool = false
    /// A support case for joining two accounts is open (this session only; the server has no field for it yet).
    var phoneJoining: Bool = false
    /// 常驻城市 (proto forms-1219g profile-edit picker). The live provider has no field for it yet, so it stays on
    /// this device for the session.
    var city: String = ""

    static let sample = AccountProfile(
        name: "城瘾玩家",
        intro: "",
        phone: "",
        pics: [],
        wechat: false,
        prefs: ["城市探索"],
        avatarReview: false
    )

    static let empty = AccountProfile(
        name: "",
        intro: "",
        phone: "",
        pics: [],
        wechat: false,
        prefs: [],
        avatarReview: false,
        avatar: "member/avatar-default.webp"
    )

    var maskedPhone: String {
        let digits = phone.filter(\.isNumber)
        guard digits.count >= 7 else { return phone }
        return "\(digits.prefix(3))****\(digits.suffix(4))"
    }
}

struct AccountAddress: Identifiable, Equatable {
    var id: String
    var name: String
    var phone: String
    /// 与我的关系 / 设为默认参与人 (proto forms-1219g address-edit). The live provider saves name and phone only.
    var relation: String = ""
    var isDefault: Bool = false
}

struct AccountPerson: Identifiable {
    var id: String
    var name: CheinCopy
    var sub: CheinCopy
    var mutual: Bool
    /// proto M.people[].a
    var avatar: String = "member/avatar-default.webp"
}

enum AccountSample {
    static let takenNicknames = ["城瘾玩家", "探索者", "城市漫游者", "admin"]
    static let prefOptions = ["城市探索", "美食寻味", "夜游", "摄影", "历史人文", "解谜推理", "亲子", "户外徒步", "约会"]
    #if DEBUG
    static let addresses = [
        AccountAddress(id: "a1", name: "林野", phone: "13800008001"),
        AccountAddress(id: "a2", name: "周小满", phone: "13912345678")
    ]
    #else
    static let addresses: [AccountAddress] = []
    #endif
    static let people = [
        AccountPerson(id: "u2", name: C("阿柚", "A-You"), sub: C("Lv.4 · 苏州河摄影社", "Lv.4 · Suzhou Creek Photo Society"), mutual: true, avatar: "member/memoji-1.webp"),
        AccountPerson(id: "u3", name: C("老周", "Lao Zhou"), sub: C("Lv.3 · 外滩夜行俱乐部", "Lv.3 · Bund Night Walk Club"), mutual: false, avatar: "member/memoji-2.webp"),
        AccountPerson(id: "u4", name: C("一颗橙", "An orange"), sub: C("Lv.2 · 上海", "Lv.2 · Shanghai"), mutual: true, avatar: "member/memoji-3.webp"),
        AccountPerson(id: "u5", name: C("河岸记录者", "Riverbank recorder"), sub: C("Lv.6 · 本周 +320 EXP", "Lv.6 · +320 XP this week"), mutual: false, avatar: "avatar.jpg"),
        AccountPerson(id: "u6", name: C("夜行地图册", "Night Walk atlas"), sub: C("Lv.5 · 上海", "Lv.5 · Shanghai"), mutual: false, avatar: "member/avatar-default.webp")
    ]
    static let posts: [(id: String, whereWhen: CheinCopy, text: CheinCopy, picture: String)] = [
        ("p1", C("外滩夜行俱乐部 · 2 小时前", "Bund Night Walk Club · 2h ago"), C("昨晚的外滩夜行路线太好玩了，第三个线索在老码头。", "Last night's Bund Night Walk route was so much fun. The third clue was at Old Dock."), "fe-night.jpg"),
        ("p2", C("苏州河摄影社 · 昨天", "Suzhou Creek Photo Club · Yesterday"), C("胶片计划第二站，光线刚刚好。", "Film plan stop 2, the light is just right."), "shanghai-slice.jpg")
    ]
    /// proto account.js picPool — each 上传 adds the next picture in this order.
    static let picPool = ["fe-night.jpg", "shanghai-slice.jpg", "city-camera.jpg", "flavor-tour.jpg", "treasure-hunter.jpg", "midlife-day.jpg", "heat-escape.jpg", "home-bg.jpg", "club_apply_hero.jpg"]
    /// proto addWx: the uploaded contact QR stands in as the brand mark.
    static let wechatPicture = "member/logo.webp"
    #if DEBUG
    static let devicePhone = "13800008001"
    #else
    static let devicePhone = ""
    #endif
    static let cheinID = "CY208816"

    static func nicknameIssue(_ raw: String, current: String) -> CheinCopy? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.count < 2 {
            return C("昵称至少 2 个字", "Nickname must be at least 2 characters")
        }
        if value.contains(where: { "<>{}\\".contains($0) }) {
            return C("昵称只能用文字、数字和 _ # - . · 空格", "Nicknames can only use letters, numbers, _ # - . · and spaces")
        }
        if takenNicknames.contains(value), value != current {
            return C("这个昵称已被占用，换一个试试", "That nickname is taken. Try another")
        }
        return nil
    }

    static func suggestions(for raw: String) -> [String] {
        let base = String((raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "城瘾玩家" : raw).prefix(8))
        return ["\(base)_沪", "\(base)2026", "夜行\(base)", "\(base)·漫游"]
    }

    static func validMobile(_ raw: String) -> Bool {
        let digits = raw.filter(\.isNumber)
        return digits.count == 11 && digits.first == "1"
    }
}

struct AccountDialog: Identifiable {
    let id = UUID()
    var title: CheinCopy
    var message: CheinCopy?
    var confirmTitle: CheinCopy
    var cancelTitle: CheinCopy?
    var destructive: Bool
    var onConfirm: () -> Void
}

struct AccountAction: Identifiable {
    let id = UUID()
    var title: CheinCopy
    var destructive: Bool = false
    var primary: Bool = false
    var onTap: () -> Void
}

struct AccountSheetBox: Identifiable {
    let id = UUID()
    var full: Bool = true
    var form: Bool = false
    let content: AnyView
}

enum L15Feel {
    static func spring(response: Double, dampingFraction: Double, velocity: CGFloat) -> Animation {
        let omega = 2 * Double.pi / response
        let stiffness = omega * omega
        let damping = dampingFraction * 2 * omega
        return .interpolatingSpring(mass: 1, stiffness: stiffness, damping: damping, initialVelocity: Double(velocity))
    }

    /// 1:1 inside range. Past either end, resistance. Live finger only — the settled target stays inside the legal range.
    static func resist(_ raw: CGFloat, range: ClosedRange<CGFloat>) -> CGFloat {
        if raw < range.lowerBound {
            let past = range.lowerBound - raw
            return range.lowerBound - pow(past, 0.7)
        }
        if raw > range.upperBound {
            let past = raw - range.upperBound
            return range.upperBound + pow(past, 0.7)
        }
        return raw
    }
}

struct AccountPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .brightness(configuration.isPressed ? 0.12 : 0)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

final class AccountHub: ObservableObject {
    @Published var lang: CheinLang
    @Published var stack: [L15Route] = []
    /// Set when another lane pushed this one: back at the root pops that page.
    var lanePop: (() -> Void)?
    /// Opens a page of the app shell on the shell's own stack (`cheinFrameOpen`); nil in previews and lane hosts.
    var frameOpen: ((String) -> Void)?
    @Published var toast: String?
    @Published var dialog: AccountDialog?
    @Published var actionTitle: CheinCopy?
    @Published var actionMessage: CheinCopy?
    @Published var actions: [AccountAction] = []
    @Published var sheet: AccountSheetBox?
    @Published var buried: [AccountSheetBox] = []
    @Published var cardZoom: String?
    @Published var hapticTick = 0
    var haptic: CheinHaptic = .selection
    @Published var profile = AccountProfile.sample
    @Published var addresses = AccountSample.addresses
    @Published var following: [String: Bool] = [:]
    @Published var notifyActivity = true
    @Published var notifyClub = true
    @Published var notifyOrder = true
    @Published var notifySystem = false
    @Published var notifySound = true
    @Published var homeCity = true
    @Published var nearby = false
    @Published var roamWithdrawn = false
    @Published var mediaMore = false
    @Published var cacheCleared = false
    @Published var aiCleared = false
    @Published var marketing: [String: Bool] = [
        "m0-event": true, "m0-coupon": true,
        "m1-event": false, "m1-coupon": false,
        "m2-event": true, "m2-coupon": false
    ]

    @MainActor init(lang: CheinLang = .zh) {
        self.lang = lang
        if L15ALive.data != nil {
            profile = .empty
            addresses = []
        }
    }

    func text(_ copy: CheinCopy) -> String {
        copy.text(lang)
    }

    func pulse(_ kind: CheinHaptic) {
        haptic = kind
        hapticTick += 1
    }

    func say(_ copy: CheinCopy, haptic kind: CheinHaptic = .success) {
        toast = text(copy)
        pulse(kind)
    }

    func go(_ pageID: String, params: [String: String] = [:], state: String = "normal") {
        dismissOverlays()
        pulse(.selection)
        // QA-195: 登录 is the shell's page. Pushed here it built a second shell inside this stack, and a successful
        // sign-in did not come back to the page that asked for it.
        if let frameOpen, CheinLink.to(pageID) == CheinLink.to("login") {
            frameOpen(CheinLink.to("login"))
            return
        }
        stack.append(L15Route(pageID: CheinLink.to(pageID), state: state, params: params))
    }

    func back(haptic: Bool = true) {
        dismissOverlays()
        if haptic { pulse(.selection) }
        if !stack.isEmpty {
            stack.removeLast()
        } else if let lanePop {
            lanePop()
        } else {
            CheinRoute.exitRoute()
        }
    }

    func dismissOverlays() {
        dialog = nil
        actions = []
        actionTitle = nil
        actionMessage = nil
        buried.removeAll()
        sheet = nil
    }

    func ask(
        _ title: CheinCopy,
        message: CheinCopy? = nil,
        confirm: CheinCopy,
        cancel: CheinCopy? = C("取消", "Cancel"),
        destructive: Bool = false,
        onConfirm: @escaping () -> Void
    ) {
        actions = []
        buried.removeAll()
        sheet = nil
        dialog = AccountDialog(
            title: title,
            message: message,
            confirmTitle: confirm,
            cancelTitle: cancel,
            destructive: destructive,
            onConfirm: onConfirm
        )
        pulse(.warning)
    }

    func choose(_ title: CheinCopy? = nil, message: CheinCopy? = nil, _ items: [AccountAction]) {
        dialog = nil
        buried.removeAll()
        sheet = nil
        actionTitle = title
        actionMessage = message
        actions = items
        pulse(.light)
    }

    func present<V: View>(_ view: V, full: Bool = true, form: Bool = false) {
        dialog = nil
        actions = []
        actionTitle = nil
        actionMessage = nil
        if let current = sheet {
            buried.append(current)
        }
        sheet = AccountSheetBox(full: full, form: form, content: AnyView(AccountSheetWrap(full: full) { view }))
        pulse(.light)
    }

    func closeSheet() {
        if buried.isEmpty {
            sheet = nil
        } else {
            sheet = buried.removeLast()
        }
    }

    /// The app by default; a post or another item passes its own title, text and link.
    func share(title: CheinCopy? = nil, text: String? = nil, link: String? = nil) {
        present(AccountShareSheet(title: title, text: text, link: link), full: false)
    }
}

struct AccountSheetWrap<Content: View>: View {
    let full: Bool
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .frame(maxWidth: .infinity, maxHeight: full ? .infinity : nil, alignment: .top)
    }
}

struct AccountChromeModifier: ViewModifier {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.cheinFrameOpen) private var frameOpen

    func body(content: Content) -> some View {
        content
            .overlay { AccountSheetLevel() }
            .overlay { dialogLayer }
            .overlay { actionLayer }
            .overlay(alignment: .top) { toastLayer }
            .onAppear { hub.frameOpen = frameOpen.map { open in { (id: String) in MainActor.assumeIsolated { open(id) } } } }
            .cheinHaptic(hub.haptic, trigger: hub.hapticTick)
            .animation(CheinMotion.sheet, value: hub.toast)
            .task(id: hub.toast) {
                guard hub.toast != nil else { return }
                try? await Task.sleep(for: .seconds(1.6))
                hub.toast = nil
            }
    }

    @ViewBuilder private var toastLayer: some View {
        if let toast = hub.toast {
            Text(toast)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.center)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, AccountMetrics.tight)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.sectionTop)
                .transition(.move(edge: .top).combined(with: .opacity))
                .accessibilityAddTraits(.isStaticText)
        }
    }

    @ViewBuilder private var dialogLayer: some View {
        if let dialog = hub.dialog {
            CheinAlertHost(
                hub.text(dialog.title),
                message: dialog.message.map(hub.text),
                actions: [
                    CheinPopupAction(hub.text(dialog.confirmTitle), role: dialog.destructive ? .destructive : .standard) {
                        hub.dialog = nil
                        dialog.onConfirm()
                    }
                ],
                cancel: dialog.cancelTitle.map(hub.text),
                showsCancel: dialog.cancelTitle != nil,
                onClose: { hub.dialog = nil }
            )
            .id(dialog.id)
        }
    }

    @ViewBuilder private var actionLayer: some View {
        if !hub.actions.isEmpty {
            CheinActionsHost(
                hub.actionTitle.map(hub.text),
                message: hub.actionMessage.map(hub.text),
                actions: hub.actions.map { item in
                    CheinPopupAction(hub.text(item.title), role: item.destructive ? .destructive : .standard) {
                        hub.dismissOverlays()
                        item.onTap()
                    }
                },
                cancel: hub.text(C("取消", "Cancel")),
                onClose: hub.dismissOverlays
            )
        }
    }
}

/// `buried` + `sheet` as native sheets, each presented from inside the one below.
private struct AccountSheetLevel: View {
    var depth = 0
    @EnvironmentObject private var hub: AccountHub

    var body: some View {
        let stack = hub.buried + (hub.sheet.map { [$0] } ?? [])
        if depth < stack.count {
            let box = stack[depth]
            let top = depth == stack.count - 1
            CheinSheetHost(kind: box.full || box.form ? .tall : .medium, onClose: { if top { hub.closeSheet() } }) {
                box.content
                    .overlay { AccountSheetLevel(depth: depth + 1) }
                    .environmentObject(hub)
            }
            .id(box.id)
        }
    }
}

/// Prototype colours with no CheinDesign token.
enum AccountTint {
    /// proto --purple #7B5BD6: the 2 pt ring around a user-profile photo.
    static let ring = CheinColor.textPrimary
    /// proto .member-ptop img background #F5D9A8 behind transparent avatars.
    static let photoGround = Color(red: 229 / 255, green: 229 / 255, blue: 234 / 255)
}

/// A bar button: every caller puts it in a `ToolbarItem` (through `AccountNav`), where the system draws the glass
/// button around it. A plain symbol, as `L04Header` does it; a disc of its own would be a second ring (pictures 27).
struct AccountIconButton: View {
    @EnvironmentObject private var hub: AccountHub
    let systemImage: String
    let label: CheinCopy
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: systemImage)
                .foregroundStyle(CheinColor.textPrimary)
        }
        .accessibilityLabel(Text(hub.text(label)))
        .cheinHaptic(.light, trigger: taps)
    }
}

struct AccountNav: View {
    @EnvironmentObject private var hub: AccountHub
    @EnvironmentObject private var scroll: AccountScrollModel
    @Environment(\.cheinPushedPage) private var pushed
    var showsBack: Bool = true
    var title: CheinCopy? = nil
    var trailing: AnyView? = nil
    /// `trailing` is a status, not a button (support request 处理中): no system glass behind it.
    var trailingIsStatus: Bool = false
    /// Clear bar over a hero: the inline title appears once the hero name scrolls past.
    var hero: Bool = false

    private var inlineTitle: CheinCopy? { title ?? scroll.title }

    private var titleShown: Bool {
        if title != nil { return true }
        return hero ? scroll.heroPast : scroll.collapse >= 0.92
    }

    /// UI-STANDARD §4.1: the items live in the system navigation bar. A pushed page keeps the system back and its
    /// edge swipe; only the lane root (nothing below it in this stack) draws the back that leaves the lane.
    var body: some View {
        Color.clear
            .frame(height: 0)
            .accessibilityHidden(true)
            .toolbar {
                if showsBack && !pushed {
                    ToolbarItem(placement: .l15Lead) {
                        CheinBackButton { hub.back() }
                            .accessibilityLabel(Text(hub.text(C("返回", "Back"))))
                    }
                }
                if let inlineTitle {
                    ToolbarItem(placement: .principal) {
                        Text(hub.text(inlineTitle))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .lineLimit(1)
                            .opacity(titleShown ? 1 : 0)
                            .accessibilityHidden(!titleShown)
                            .animation(CheinMotion.glass, value: titleShown)
                    }
                }
                if let trailing {
                    ToolbarItem(placement: .l15Trail) { trailing }
                        .l15BareStatus(trailingIsStatus)
                }
            }
            .modifier(AccountBackVisibility(hidden: !showsBack))
    }
}

extension ToolbarContent {
    /// A status in the bar is no button: iOS 26 draws no glass behind it (as `l13OwnGlass` in L13Orders).
    @ToolbarContentBuilder
    func l15BareStatus(_ bare: Bool) -> some ToolbarContent {
        if #available(iOS 26.0, macOS 26.0, *) {
            if bare {
                self.sharedBackgroundVisibility(.hidden)
            } else {
                self
            }
        } else {
            self
        }
    }
}

/// A consent step that must be answered hides the system back too.
private struct AccountBackVisibility: ViewModifier {
    let hidden: Bool

    func body(content: Content) -> some View {
        if hidden {
            content.navigationBarBackButtonHidden(true)
        } else {
            content
        }
    }
}

extension ToolbarItemPlacement {
    static var l15Lead: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .navigation
        #endif
    }

    static var l15Trail: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}

struct AccountScreen<Content: View>: View {
    var ground: CheinGround = .settings
    @ViewBuilder var content: () -> Content
    @EnvironmentObject private var hub: AccountHub
    @StateObject private var scroll = AccountScrollModel()

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .coordinateSpace(.named(AccountScrollModel.space))
        .environmentObject(scroll)
        // R5 · direction A (proto member/zzz-r5a-apply.js + bets-passport/00-r5a-kit.js): every account page sits on
        // the 朱印 paper ground (`--paper` #15110D); `ground` is kept for callers.
        .background(CheinPaper.ground.ignoresSafeArea())
        // System bar (UI-STANDARD §4.1/§4.3): transparent over our ground, inline title only; the page draws its
        // own large title (AccountLargeTitle) and the system back + edge swipe pop the lane stack.
        .accountInlineBar()
        .tint(CheinColor.textPrimary)
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { scroll.width = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, next in scroll.width = next }
            }
        }
    }
}

extension View {
    /// The crop editor is full screen like the system photo crop: no bar, its own 取消 / 选取 leave it.
    func accountBarHidden() -> some View {
        toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder
    func accountInlineBar() -> some View {
        #if os(iOS)
        self
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
        #else
        self
        #endif
    }
}

struct AccountLargeTitle: View {
    @EnvironmentObject private var hub: AccountHub
    @EnvironmentObject private var scroll: AccountScrollModel
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: CheinCopy
    var subtitle: CheinCopy?
    /// What VoiceOver says for a subtitle that reads badly, such as a masked number.
    var subtitleSpoken: String? = nil
    /// The marketing title is set at 28 pt in the prototype.
    var style: CheinTextStyle = .largeTitle

    var body: some View {
        // Form-kit rhythm (FORMS-REVOLUT §2): title → subtitle 8 pt → first field 24 pt.
        VStack(alignment: .leading, spacing: CheinFormMetrics.titleToSubtitle) {
            Text(hub.text(title))
                .font(.chein(style, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .background {
                    GeometryReader { proxy in
                        // The size of the layout: the frame below also carries the shrinking of the title.
                        let height = typeSize.isAccessibilitySize ? proxy.size.height : 0
                        Color.clear
                            .onAppear { scroll.adoptTitle(title, frame: proxy.frame(in: .named(AccountScrollModel.space)), height: height) }
                            .onChange(of: proxy.frame(in: .named(AccountScrollModel.space)).minY) { _, next in
                                scroll.track(next, height: height)
                            }
                    }
                }
                .scaleEffect(1 - 0.5 * scroll.collapse, anchor: .leading)
                .offset(x: drift)
                .opacity(scroll.collapse < 0.92 ? 1 : max(0, (1 - scroll.collapse) / 0.08))
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(hub.text(subtitle))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(1 - scroll.collapse)
                    .accessibilityLabel(Text(subtitleSpoken ?? hub.text(subtitle)))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.titleToContent)
    }

    /// Moves the shrinking title toward the centre of the bar, as the prototype's translate does.
    private var drift: CGFloat {
        let p = scroll.collapse
        guard p > 0, scroll.width > 0 else { return 0 }
        let scale = 1 - 0.5 * p
        return p * (scroll.width / 2 - scroll.titleMinX - scroll.titleWidth * scale / 2)
    }
}

struct AccountGroup<Content: View>: View {
    /// Position in the page's entrance stagger (proto `.rise`, 40 ms apart).
    var rise: Int = 0
    /// `.group{padding:6px 0}`: the room above the first row and below the last.
    var inset: CGFloat = 6
    /// `.group` as the HTML renders it: 20 pt corners on every page of this module (measured, 402 pt viewport).
    var corner: CGFloat = AccountMetrics.groupRadius
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .padding(.vertical, inset)
        // `.r5a .group`: --card, 20 pt corners, 16 pt margins.
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: corner, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .padding(.horizontal, CheinPaper.side)
        .accountRise(rise)
    }
}

struct AccountSectionTitle: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    // `.group-title` as the page renders it: 600 15 pt --ink2, 32 pt from the edge, 30 above, 12 below.
    var top: CGFloat = 30
    var bottom: CGFloat = 12

    var body: some View {
        Text(hub.text(title))
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinPaper.ink2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.top, top)
            .padding(.bottom, bottom)
            .accessibilityAddTraits(.isHeader)
    }
}

struct AccountFoot: View {
    @EnvironmentObject private var hub: AccountHub
    let text: CheinCopy

    var body: some View {
        Text(hub.text(text))
            .font(.chein(.footnote))
            .foregroundStyle(CheinPaper.ink3)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            // `.group-foot` as the page renders it: 32 pt from the edge, 16 above, --ink3.
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.top, CheinSpace.cardGap)
    }
}

struct AccountRow: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: CheinCopy
    var subtitle: CheinCopy?
    var value: CheinCopy?
    var systemImage: String?
    var showsChevron: Bool = true
    var destructive: Bool = false
    /// `ui.cell({ tint })`: the 30 pt rounded icon well colour (iOS Settings style); nil is the neutral well.
    var tint: Color? = nil
    /// nil: an information row (no button trait, no press look, no chevron needed).
    var action: (() -> Void)? = nil

    var body: some View {
        if let action {
            Button(action: action) { content }
                .buttonStyle(AccountPressStyle())
        } else {
            content
                .accessibilityElement(children: .combine)
        }
    }

    private var content: some View {
        // Pictures 27 (settings@en-ax5): the chevron stays at the trailing edge, centred on the row; at accessibility
        // sizes only icon, title and value stack (QA-387: the title on the whole width left of the chevron).
        HStack(alignment: .center, spacing: 12) {
            AccountRowLayout.line(typeSize, spacing: 12).callAsFunction {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.chein(.body, weight: .semibold))
                        .cheinBarText()
                        .foregroundStyle(Color.white)
                        .frame(width: AccountMetrics.tile, height: AccountMetrics.tile)
                        .background(tint ?? CheinPaper.leadWell, in: RoundedRectangle(cornerRadius: AccountMetrics.tileRadius, style: .continuous))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                    AccountRowTitle(text: hub.text(title))
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(destructive ? CheinPaper.danger : CheinPaper.ink)
                    if let subtitle {
                        Text(hub.text(subtitle))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let value {
                    Text(hub.text(value))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                }
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
        }
        // `.r5a .cell`: 56 pt rows, 12 / 18 padding (64 pt with a 40 pt tile).
        .padding(.vertical, AccountMetrics.tight)
        .frame(minHeight: 56)
        .padding(.horizontal, 18)
        .contentShape(Rectangle())
    }
}

struct AccountBanner: View {
    /// `#phone .r5a .banner`: card2 fill, ink text and 16 pt corners for every tone, also a failure; its symbol tells them
    /// apart. Only the saved banner has its own 14 % tint.
    enum Tone { case info, success, failure, notice, plain }
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.dynamicTypeSize) private var typeSize
    var tone: Tone = .info
    let text: CheinCopy
    /// Second line under the banner title (audit states that name a title and a detail).
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    /// proto .member-spin inside the banner while a save is in flight.
    var busy: Bool = false
    /// Overrides the tone glyph (proto ui.offline uses wifioff).
    var glyph: String?
    var action: (() -> Void)?

    var body: some View {
        // At accessibility sizes the symbol, the text (whole width) and the action stand under each other.
        AccountRowLayout.line(typeSize, spacing: AccountMetrics.hair).callAsFunction {
            if busy {
                AccountSpinner(color: color, size: CheinRadius.m)
            } else {
                Image(systemName: glyph ?? symbol)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(color)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(hub.text(text))
                    .font(.chein(.footnote))
                    .foregroundStyle(color)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail, !hub.text(detail).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(hub.text(detail))
                        .font(.chein(.caption))
                        .foregroundStyle(color.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(hub.text(actionTitle))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(tone == .plain ? CheinColor.accent : CheinColor.textPrimary)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(AccountPressStyle())
            }
        }
        .padding(.horizontal, CheinRadius.s + 2)
        .padding(.vertical, actionTitle == nil || typeSize.isAccessibilitySize ? CheinRadius.s : 0)
        .background(tone == .success ? color.opacity(0.14) : CheinPaper.raised, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .transition(.opacity.combined(with: .scale(scale: 0.98)))
    }

    private var symbol: String {
        switch tone {
        case .failure, .notice: "exclamationmark.triangle"
        case .success: "checkmark"
        case .info, .plain: "info.circle"
        }
    }

    private var color: Color {
        switch tone {
        case .success: CheinColor.success
        case .info, .failure, .notice, .plain: CheinColor.textPrimary
        }
    }
}

/// proto .member-cbox i: 22 pt ring at 35 % white; when on, a link-blue disc pops in with a white tick.
struct AccountCheckRing: View {
    let on: Bool

    var body: some View {
        ZStack {
            Circle()
                .stroke(CheinColor.textPrimary.opacity(on ? 0 : 0.35), lineWidth: 1.5)
            Circle()
                .fill(CheinColor.accent)
                .scaleEffect(on ? 1 : 0.4)
                .opacity(on ? 1 : 0)
            Image(systemName: "checkmark")
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .scaleEffect(on ? 1 : 0.4)
                .opacity(on ? 1 : 0)
        }
        .frame(width: CheinRadius.card, height: CheinRadius.card)
        .animation(CheinMotion.pop, value: on)
        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        .accessibilityHidden(true)
    }
}

/// proto .member-spin: a ring with one transparent quarter, turning once a second (linear).
struct AccountSpinner: View {
    var color: Color = CheinColor.textSecondary
    var size: CGFloat = CheinSpace.titleToContent + 4
    var line: CGFloat = 2
    /// PERF-1224: the spin pauses while the spinner is off screen.
    @State private var onScreen = false

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: !onScreen)) { context in
            let turn: Double = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.8) / 0.8
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(color, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(turn * 360))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .onAppear { onScreen = true }
        .onDisappear { onScreen = false }
    }
}

/// Member state box (proto core/c7-kit-1219e.js `.state-box` + member ui.empty/error/signedOut/noPermission): a 64 pt
/// tile (20 pt corners) on two faint rings, a 22 pt bold title, one grey line, one compact white capsule. `busy` swaps the
/// tile for the `.member-spin` ring (注销条件核验中). The tile top sits 56 pt under the large title (28 margin + 28 pad).
struct AccountStatus: View {
    @EnvironmentObject private var hub: AccountHub
    let systemImage: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var busy: Bool = false
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            if busy {
                AccountSpinner(color: CheinColor.textSecondary, size: CheinRadius.card + 2)
                    .padding(.bottom, CheinRadius.s + 2)
            } else {
                AccountStateTile(systemImage: systemImage)
                    .padding(.bottom, CheinRadius.card)
            }
            Text(hub.text(title))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let detail, !hub.text(detail).trimmingCharacters(in: .whitespaces).isEmpty {
                Text(hub.text(detail))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, AccountMetrics.hair)
            }
            if let actionTitle, let action {
                AccountStateButton(title: actionTitle, action: action)
                    .padding(.top, CheinRadius.card + 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side + AccountMetrics.stackGap)
        .padding(.top, CheinSpace.titleToContent + AccountMetrics.hair)
        .padding(.bottom, CheinSpace.sectionTop)
        .accessibilityElement(children: .contain)
    }
}

/// `.state-box .ico`: 64 pt tile, 20 pt corners, top-lit dark fill, 0.5 pt edge, soft drop; rings at +20 and +42 pt
/// (7 % and 3.5 % white). The rings draw outside the tile's frame, like the CSS pseudo-elements.
struct AccountStateTile: View {
    let systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .symbolVariant(.fill)
            .font(.chein(.title1, weight: .semibold))
            .foregroundStyle(CheinColor.textTertiary)
            .frame(width: AccountMetrics.stateTile, height: AccountMetrics.stateTile)
            .background {
                CheinRadius.continuous(CheinRadius.card)
                    .fill(CheinPaper.glassTint)
                    .overlay(
                        CheinRadius.continuous(CheinRadius.card)
                            .fill(LinearGradient(colors: [Color.white.opacity(0.05), Color.clear], startPoint: .top, endPoint: .bottom))
                    )
                    .overlay(
                        CheinRadius.continuous(CheinRadius.card)
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5)
                    )
                    .shadow(color: Color.black.opacity(0.4), radius: CheinRadius.s, y: AccountMetrics.hair)
            }
            .background {
                Circle()
                    .strokeBorder(Color.white.opacity(0.07), lineWidth: 1)
                    .frame(width: AccountMetrics.stateTile + 40, height: AccountMetrics.stateTile + 40)
            }
            .background {
                Circle()
                    .strokeBorder(Color.white.opacity(0.035), lineWidth: 1)
                    .frame(width: AccountMetrics.stateTile + 84, height: AccountMetrics.stateTile + 84)
            }
            .accessibilityHidden(true)
    }
}

/// `.state-box .btn` (primary): white capsule, 44 pt tall, 22 pt side padding, at least 140 pt wide.
struct AccountStateButton: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    let action: () -> Void
    @State private var taps = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Text(hub.text(title))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                // One line as drawn; at the accessibility sizes the whole title wraps instead of being cut.
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.7)
                .multilineTextAlignment(.center)
                .padding(.horizontal, CheinRadius.card + 2)
                .frame(minWidth: AccountMetrics.stateButton, minHeight: CheinHit.minimum)
                .background(CheinColor.primaryFill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(AccountPressStyle())
        .cheinHaptic(.medium, trigger: taps)
    }
}

/// proto ui.skeleton + `.sk` (c7 kit): flat blocks a shade above the paper ground. Line widths are the prototype's
/// percentages of a 402 pt screen, held as trailing insets so the rows need no geometry reader.
struct AccountSkeleton: View {
    enum Kind {
        /// ui.skeleton('list'): five rows, a 112 × 70 thumb beside two lines (80 % / 55 %).
        case list
        /// ui.skeleton('profile'): 74 pt disc beside two lines (60 % / 40 %), a 52 pt bar, a 140 pt block.
        case profile
        /// ui.skeleton('detail'): a 260 pt full-bleed cover, two lines (70 % / 50 %), two 120 pt blocks.
        case detail
        /// `count` rounded blocks of one height, 12 pt apart (form fields, document sections).
        case blocks(Int, CGFloat)
    }

    @EnvironmentObject private var hub: AccountHub
    var kind: Kind = .list

    static let block = CheinColor.textPrimary.opacity(0.04)
    static let line = CheinColor.textPrimary.opacity(AccountMetrics.ruleAlpha)

    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(hub.text(C("正在加载", "Loading"))))
    }

    @ViewBuilder private var content: some View {
        switch kind {
        case .list:
            VStack(spacing: AccountMetrics.tight) {
                ForEach(0..<5, id: \.self) { _ in
                    HStack(spacing: AccountMetrics.tight) {
                        bar(Self.block)
                            .frame(width: AccountMetrics.skeletonThumb, height: AccountMetrics.skeletonThumbHeight)
                        VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                            bar(Self.line)
                                .frame(height: CheinRadius.m)
                                .padding(.trailing, CheinRadius.confirmCard + AccountMetrics.hair)
                            bar(Self.line)
                                .frame(height: CheinRadius.s)
                                .padding(.trailing, CheinSpace.cta * 2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        case .profile:
            VStack(spacing: AccountMetrics.tight) {
                HStack(spacing: AccountMetrics.tight) {
                    Circle()
                        .fill(Self.block)
                        .frame(width: AccountMetrics.skeletonDisc, height: AccountMetrics.skeletonDisc)
                    VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                        bar(Self.line)
                            .frame(height: CheinRadius.card + 2)
                            .padding(.trailing, AccountMetrics.skeletonThumb)
                        bar(Self.line)
                            .frame(height: CheinRadius.s + 2)
                            .padding(.trailing, AccountMetrics.skeletonBlock + CheinSpace.titleToContent)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                bar(Self.block).frame(height: CheinSpace.cta)
                bar(Self.block).frame(height: AccountMetrics.skeletonBlock + CheinRadius.card)
            }
            .padding(.horizontal, CheinSpace.side)
        case .detail:
            VStack(spacing: 0) {
                Rectangle()
                    .fill(Self.block)
                    .frame(height: AccountMetrics.skeletonCover)
                VStack(alignment: .leading, spacing: AccountMetrics.tight) {
                    bar(Self.line)
                        .frame(height: CheinRadius.l)
                        .padding(.trailing, AccountMetrics.skeletonThumb)
                    bar(Self.line)
                        .frame(height: CheinRadius.m)
                        .padding(.trailing, AccountMetrics.skeletonBlock + CheinRadius.confirmCard + AccountMetrics.hair)
                    bar(Self.block).frame(height: AccountMetrics.skeletonBlock)
                    bar(Self.block).frame(height: AccountMetrics.skeletonBlock)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
            }
        case .blocks(let count, let height):
            VStack(spacing: AccountMetrics.tight) {
                ForEach(0..<max(count, 0), id: \.self) { _ in
                    bar(Self.block).frame(height: height)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func bar(_ fill: Color) -> some View {
        RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous).fill(fill)
    }
}

struct AccountPrimaryBar: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var enabled: Bool = true
    var missing: CheinCopy?
    var destructive: Bool = false
    let action: () -> Void
    @State private var note: String?
    @State private var taps = 0

    var body: some View {
        VStack(spacing: AccountMetrics.tight) {
            Button {
                taps += 1
                if enabled {
                    note = nil
                    action()
                } else if let missing {
                    note = hub.text(missing)
                    hub.pulse(.warning)
                }
            } label: {
                Text(hub.text(title))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(destructive ? CheinColor.destructive : CheinColor.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(destructive ? CheinColor.secondaryFill : CheinColor.primaryFill, in: Capsule())
                    .opacity(enabled ? 1 : AccountMetrics.dim)
            }
            .buttonStyle(AccountPressStyle())
            .cheinHaptic(enabled ? (destructive ? .light : .medium) : .light, trigger: taps)
            if let note {
                Text(note)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, AccountMetrics.tight)
    }
}

/// `.r5a .seg`: a full-width segmented pill — 36 pt track (8 % ink, 10 pt corners, 2 pt inset), equal columns, the
/// selected column on a raised 8 pt thumb that springs between columns. Buttons with the selected trait, so VoiceOver,
/// pressed state and the selection haptic stay native. Kit request: CheinDesign segmented pill (U10).
struct AccountTabs: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var hub: AccountHub
    let titles: [CheinCopy]
    @Binding var selection: Int
    @Namespace private var mark

    nonisolated static func isOneWord(_ title: String) -> Bool { !title.contains(" ") }

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: AccountMetrics.segInset))
            : AnyLayout(HStackLayout(spacing: 0))
        layout {
            ForEach(titles.indices, id: \.self) { index in
                Button {
                    guard selection != index else { return }
                    withAnimation(reduceMotion ? nil : CheinMotion.pop) { selection = index }
                    hub.pulse(.selection)
                } label: {
                    let oneWord: Bool = Self.isOneWord(hub.text(titles[index]))
                    Text(hub.text(titles[index]))
                        .font(.chein(.subhead, weight: .semibold))
                        // 成就 / Achievements is wider than a third of a 320 pt page: one word shrinks, it never breaks.
                        .lineLimit(oneWord ? 1 : nil)
                        .minimumScaleFactor(oneWord ? 0.6 : 1)
                        .foregroundStyle(selection == index ? CheinPaper.ink : CheinPaper.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: AccountMetrics.segButton)
                        .background {
                            if selection == index {
                                // One thumb colour with `L16PillTabs` (pictures 27): `CheinColor.strong`.
                                RoundedRectangle(cornerRadius: AccountMetrics.segThumbRadius, style: .continuous)
                                    .fill(CheinColor.strong)
                                    .shadow(color: Color.black.opacity(0.25), radius: AccountMetrics.segInset * 3, y: AccountMetrics.segInset)
                                    .matchedGeometryEffect(id: "thumb", in: mark)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(AccountPressStyle())
                .accessibilityAddTraits(selection == index ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(AccountMetrics.segInset)
        .background(CheinPaper.ink.opacity(AccountMetrics.ruleAlpha), in: RoundedRectangle(cornerRadius: AccountMetrics.segRadius, style: .continuous))
        .padding(.horizontal, CheinPaper.side)
    }
}

/// M.tcell: the whole row flips a native switch (green when on) and toasts the outcome.
struct AccountToggleRow: View {
    @Environment(\.layoutDirection) private var layoutDirection
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var subtitle: CheinCopy?
    /// VoiceOver only: what a removed visible caption used to say.
    var hint: CheinCopy?
    var systemImage: String?
    @Binding var isOn: Bool
    let onText: CheinCopy
    let offText: CheinCopy
    /// When set, turning the switch on asks first and does not flip until that call does.
    var requestEnable: (() -> Void)? = nil
    /// Live: the value is still being read. A spinner stands where the switch goes, so no position is claimed.
    var reading: Bool = false
    /// Live: a write that did not start in this row (an ask first) is still out; the row takes no new change.
    var locked: Bool = false
    /// `M.tcell({ tint })`: icon well colour; nil is the neutral well.
    var tint: Color? = nil
    /// Live switches: the write, after the binding was set. `onText` / `offText` show only once it returns true, so the
    /// row never says 已开启 / 已关闭 before the server saved it. On false the caller restores the value and shows its error.
    var save: (@MainActor (Bool) async -> Bool)? = nil
    @State private var saving = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // QA-387: at accessibility sizes the symbol, the title (whole width) and the switch stand under each other.
        AccountRowLayout.line(typeSize, spacing: 12).callAsFunction {
            Button(action: flip) {
                AccountRowLayout.line(typeSize, spacing: 12).callAsFunction {
                    if let systemImage {
                        Group {
                            // The HTML's drop pin (`ic('pin')`), not SF `mappin`.
                            if systemImage == "mappin" { CheinPin(style: .body) } else { Image(systemName: systemImage) }
                        }
                            .font(.chein(.body, weight: .semibold))
                            // The tile keeps its size, so its symbol stops growing, as in `AccountRow`.
                            .cheinBarText()
                            .foregroundStyle(Color.white)
                            .frame(width: AccountMetrics.tile, height: AccountMetrics.tile)
                            .background(tint ?? CheinPaper.leadWell, in: RoundedRectangle(cornerRadius: AccountMetrics.tileRadius, style: .continuous))
                    }
                    VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                        AccountRowTitle(text: hub.text(title))
                            .font(.chein(.body, weight: .medium))
                            .foregroundStyle(CheinPaper.ink)
                        if let subtitle {
                            Text(hub.text(subtitle))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinPaper.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(AccountPressStyle())
            .accessibilityHidden(true)
            ZStack {
                // The bare kit switch (no label): the row draws its own title.
                if reading {
                    AccountSpinner(size: CheinRadius.m + 2)
                } else {
                    CheinSwitch(isOn: .constant(isOn))
                        .allowsHitTesting(false)
                }
            }
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
            .simultaneousGesture(
                DragGesture(minimumDistance: CheinSpace.side, coordinateSpace: .global)
                    .onEnded { gesture in
                        let delta = gesture.predictedEndTranslation
                        guard abs(delta.width) >= CheinSpace.side, abs(gesture.translation.height) < CheinSpace.side else { return }
                        let towardOn = layoutDirection == .rightToLeft ? delta.width < 0 : delta.width > 0
                        setPreference(towardOn, velocity: gesture.velocity.width)
                    }
                    .exclusively(before: TapGesture().onEnded { flip() })
            )
            .accessibilityRepresentation {
                if reading {
                    Text(hub.text(title))
                        .accessibilityValue(Text(hub.text(C("正在加载", "Loading"))))
                } else {
                    Toggle(hub.text(title), isOn: Binding(get: { isOn }, set: { setPreference($0) }))
                        .toggleStyle(.chein)
                        .accessibilityHint((subtitle ?? hint).map { Text(hub.text($0)) } ?? Text(""))
                }
            }
        }
        // `.cell{min-height:62px}` for switch rows: the 44 pt switch target plus 9 pt above and below.
        .padding(.vertical, (62 - CheinHit.minimum) / 2)
        .frame(minHeight: 56)
        .padding(.horizontal, 18)
    }

    private func flip() {
        setPreference(!isOn)
    }

    private func setPreference(_ next: Bool, velocity: CGFloat = 0) {
        guard next != isOn, !reading, !locked, !saving else { return }
        if next, let requestEnable {
            requestEnable()
            return
        }
        let signed = layoutDirection == .rightToLeft ? -velocity : velocity
        let scaled = signed / CheinSpace.side
        let motion = scaled == 0 ? CheinMotion.pop : L15Feel.spring(response: 0.36, dampingFraction: 0.78, velocity: scaled)
        withAnimation(motion) { isOn = next }
        guard let save else {
            hub.say(next ? onText : offText, haptic: .selection)
            return
        }
        let receipt = next ? onText : offText
        saving = true
        Task { @MainActor in
            let done = await save(next)
            saving = false
            guard done else { return }
            hub.say(receipt, haptic: .selection)
        }
    }
}

struct AccountShareSheet: View {
    @EnvironmentObject private var hub: AccountHub
    @State private var glass = false
    /// nil: the app's own name, text and link.
    var title: CheinCopy? = nil
    var text: String? = nil
    var link: String? = nil

    private var items: [(CheinCopy, String, CheinCopy)] {
        [
            (C("微信好友", "WeChat friends"), "bubble.left", C("已发送给微信好友", "Sent to WeChat friend")),
            (C("朋友圈", "Moments"), "sparkles", C("已分享到朋友圈", "Shared to Moments")),
            (C("复制链接", "Copy link"), "link", C("已复制链接", "Link copied")),
            (C("生成海报", "Create poster"), "photo", C("海报已生成，长按可保存", "Poster ready. Long-press to save it.")),
            (C("保存图片", "Save image"), "square.and.arrow.down", C("已保存到相册", "Saved to Photos"))
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            AccountSheetHeader(title: C("分享", "Share"), onConfirm: nil)
            if !CheinData.samplesAllowed {
                // Release and live sessions: the system share sheet and a real copy; the toast-only targets stay in previews.
                CheinShareTargets(
                    title: hub.text(title ?? C("城瘾", "Chein")),
                    text: text ?? hub.text(C("城瘾", "Chein")),
                    link: title == nil && link == nil ? CheinShareLink.link() : link
                ) {
                    hub.closeSheet()
                    hub.say(CheinShareTargets.copied)
                }
                .padding(.horizontal, CheinSpace.side)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.side) {
                        ForEach(items.indices, id: \.self) { index in
                            let item = items[index]
                            Button {
                                hub.closeSheet()
                                hub.say(item.2)
                            } label: {
                                VStack(spacing: AccountMetrics.tight) {
                                    Image(systemName: item.1)
                                        .font(.chein(.title3, weight: .semibold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                                        .opacity(glass ? 1 : 0)
                                    Text(hub.text(item.0))
                                        .font(.chein(.caption))
                                        .foregroundStyle(CheinColor.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .multilineTextAlignment(.center)
                                }
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(AccountPressStyle())
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.top, CheinSpace.side)
        .onAppear { withAnimation(CheinMotion.glass) { glass = true } }
    }
}

struct AccountSheetHeader: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var isComplete: Bool = true
    var missing: String = ""
    var onConfirm: (() -> Void)?

    var body: some View {
        // The sheet bar of the HTML and of the system: × leading, the 17 pt title in the middle, ✓ trailing.
        HStack(alignment: .center, spacing: AccountMetrics.tight) {
            CheinRoundButton(systemName: "xmark", label: hub.text(C("关闭", "Close"))) { hub.closeSheet() }
            Text(hub.text(title))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .accessibilityAddTraits(.isHeader)
            if let onConfirm {
                CheinFormConfirm(isComplete: isComplete, missing: missing, action: onConfirm)
                    .accessibilityLabel(Text(hub.text(C("完成", "Done"))))
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }
}

struct AccountField: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var required: Bool = false
    @Binding var text: String
    var hint: CheinCopy
    var error: Bool = false
    var limit: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: AccountMetrics.hair) {
            HStack(spacing: AccountMetrics.hair) {
                Text(hub.text(title))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                if required {
                    Text("*")
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(CheinColor.destructive)
                }
            }
            TextField(hub.text(title), text: $text)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinSpace.fieldHeight)
                .padding(.horizontal, CheinSpace.side)
                .background(error ? CheinColor.destructive.opacity(AccountMetrics.dim) : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .onChange(of: text) { _, newValue in
                    if let limit, newValue.count > limit {
                        text = String(newValue.prefix(limit))
                    }
                }
            Text(hub.text(hint))
                .font(.chein(.footnote))
                .foregroundStyle(error ? CheinColor.destructive : CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

enum AccountLinks {
    static let titles: [String: CheinCopy] = [
        "login": C("登录", "Sign in"),
        "post-detail": C("帖文", "Posts"),
        "badges": C("收集册", "Collection"),
        "leaderboard": C("完整排行榜", "Leaderboard"),
        "topic-list": C("推荐主题", "Featured themes"),
        "club-detail": C("俱乐部", "Club"),
        "im-chat": C("聊天", "Chat"),
        "report": C("举报", "Report"),
        "club-apply": C("成为主理人", "Become a club host"),
        "merchant-intro": C("成为商家", "Partner with Chein"),
        "merchant-home": C("商家工作台", "Merchant dashboard"),
        "my-likes": C("我的收藏", "Saved"),
        "invite": C("邀请记录", "Invite history"),
        "widgets-gallery": C("小组件", "Widgets"),
        "onb-hero": C("欢迎", "Welcome"),
        "complaint": C("投诉建议", "Feedback"),
        "appeal": C("我的申诉", "My appeals"),
        "report-list": C("我的举报", "My reports"),
        "invoice-list": C("我的发票", "My invoices"),
        "privacy-nearby": C("附近可见", "Nearby visibility"),
        "withdraw-history": C("提现记录", "Withdrawal history"),
        "ticket-wallet": C("票夹", "Ticket wallet"),
        "order-list": C("我的订单", "My orders"),
        "my-teams": C("我的队伍", "My teams"),
        "roam": C("漫游", "Roam"),
        "clubs": C("俱乐部", "Clubs")
    ]
}

struct ExternalPage: View {
    let pageID: String
    let state: String
    var params: [String: String] = [:]
    @Environment(\.accountZoom) private var zoom

    var body: some View {
        CheinRoutedPage(id: pageID, state: state, params: params) { laneFallback }
    }

    @ViewBuilder private var laneFallback: some View {
        AccountScreen(ground: .content) {
            AccountNav()
            ScrollView {
                AccountLargeTitle(title: AccountLinks.titles[pageID] ?? C(pageID, pageID))
            }
        }
        .modifier(AccountCardZoom(id: pageID == "post-detail" ? params["id"].map { "post-\($0)" } : nil, namespace: zoom))
    }
}

struct AccountCardZoom: ViewModifier {
    let id: String?
    let namespace: Namespace.ID?

    @ViewBuilder func body(content: Content) -> some View {
        if let id, let namespace {
            content.matchedGeometryEffect(id: id, in: namespace)
        } else {
            content
        }
    }
}

/// A prototype avatar (`<img>` inside a round frame): aspect-fill picture clipped to a circle.
struct AccountAvatar: View {
    let path: String
    let size: CGFloat
    var gray: Bool = false

    var body: some View {
        L15ARemotePicture(path: path, symbol: "person.fill")
            .frame(width: size, height: size)
            .grayscale(gray ? 1 : 0)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }
}

// MARK: - QA-387: rows at accessibility text sizes

/// At accessibility sizes a row stacks its parts (symbol, title, value, chevron) with the whole width for the title;
/// otherwise the usual line. One switch for every L15 row (`AccountRow`, `AccountToggleRow`, `AccountDetailCell`,
/// `MinorLinkRow`, `ProfileLine`).
enum AccountRowLayout {
    static func line(_ typeSize: DynamicTypeSize, spacing: CGFloat, alignment: VerticalAlignment = .center) -> AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AccountMetrics.tight))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
    }
}

/// A row title that never breaks inside a word (QA-387: Participa/nts at AX-XXXL). Text with Latin words wraps only
/// between words; a single word wider than the line shrinks a little (to 70 %) instead. Text without spaces between
/// words (Chinese) wraps as usual. Font and colour come from the caller; VoiceOver reads the whole title once.
struct AccountRowTitle: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The width of a space in a 17 pt body face, growing with the text.
    @ScaledMetric(relativeTo: .body) private var wordGap: CGFloat = 4.5
    let text: String
    var alignment: TextAlignment = .leading

    /// How the title may break at accessibility sizes.
    enum Breaking: Equatable {
        /// Chinese (or no text): the system's line breaking.
        case system
        /// One Latin word: one line, shrinking a little when it is wider than the line.
        case word
        /// Latin words: lines break only between them.
        case words([String])
    }

    nonisolated static func breaking(_ text: String) -> Breaking {
        if text.unicodeScalars.contains(where: { $0.properties.isIdeographic }) { return .system }
        let words = text.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        switch words.count {
        case 0: return .system
        case 1: return .word
        default: return .words(words)
        }
    }

    var body: some View {
        let breaking = typeSize.isAccessibilitySize ? Self.breaking(text) : .system
        if case .words(let words) = breaking {
            AccountWordFlow(spacing: wordGap, lineSpacing: 2) {
                ForEach(Array(words.enumerated()), id: \.offset) { _, word in
                    Text(verbatim: word)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: text))
        } else if breaking == .word {
            // One Latin word (Marketing): shrink a little rather than break it.
            Text(verbatim: text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        } else {
            Text(verbatim: text)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(alignment)
        }
    }
}

/// Lays words out on lines, left to right, breaking only between them. A word wider than the line is offered the line's
/// width (its `minimumScaleFactor` shrinks it). The height grows with the lines; nothing is fixed.
struct AccountWordFlow: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .greatestFiniteMagnitude, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let laid = arrange(width: bounds.width, subviews: subviews)
        for index in subviews.indices {
            let origin = laid.origins[index]
            subviews[index].place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                                  proposal: ProposedViewSize(laid.sizes[index]))
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (size: CGSize, origins: [CGPoint], sizes: [CGSize]) {
        var origins: [CGPoint] = []
        var sizes: [CGSize] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let ideal = subview.sizeThatFits(.unspecified)
            let size = ideal.width > width ? subview.sizeThatFits(ProposedViewSize(width: width, height: ideal.height)) : ideal
            if x > 0, x + size.width > width {
                x = 0
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            sizes.append(size)
            widest = max(widest, x + size.width)
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        return (CGSize(width: min(widest, width), height: y + lineHeight), origins, sizes)
    }
}
