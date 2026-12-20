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

    func adoptTitle(_ copy: CheinCopy, frame: CGRect) {
        if title != copy { title = copy }
        if base == nil {
            base = frame.minY
            titleMinX = frame.minX
            titleWidth = frame.width
        }
        track(frame.minY)
    }

    func track(_ minY: CGFloat) {
        let travel = (base ?? minY) - minY
        let next = min(1, max(0, travel / AccountMetrics.collapse))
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

/// proto `.rise`: cards and groups float up 14 pt and fade in, 40 ms apart.
struct AccountRise: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : AccountMetrics.riseLift)
            .scaleEffect(shown || reduceMotion ? 1 : 0.985)
            .onAppear {
                guard !shown else { return }
                withAnimation(CheinMotion.pop.delay(AccountMetrics.riseStep * Double(min(max(index, 0), 9)))) {
                    shown = true
                }
            }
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
    static let addresses = [
        AccountAddress(id: "a1", name: "林野", phone: "13800008001"),
        AccountAddress(id: "a2", name: "周小满", phone: "13912345678")
    ]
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
    static let devicePhone = "13800008001"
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
            return C("这个昵称已被占用，换一个试试", "That nickname is taken, try another")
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

    func share() {
        present(AccountShareSheet(), full: false)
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
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var dragOrigin: CGFloat = 0
    @State private var dismissArmed = false
    @State private var closeToken = 0

    func body(content: Content) -> some View {
        content
            .accessibilityHidden(hub.sheet != nil)
            .overlay { sheetLayer }
            .overlay { dialogLayer }
            .overlay { actionLayer }
            .overlay(alignment: .top) { toastLayer }
            .cheinHaptic(hub.haptic, trigger: hub.hapticTick)
            .animation(CheinMotion.sheet, value: hub.sheet?.id)
            .animation(CheinMotion.sheet, value: hub.buried.count)
            .animation(CheinMotion.pop, value: hub.dialog?.id)
            .animation(CheinMotion.pop, value: hub.actions.map(\.id))
            .animation(CheinMotion.sheet, value: hub.toast)
            .onChange(of: hub.sheet?.id) { _, id in
                if id == nil {
                    drag = 0
                    dragging = false
                    dismissArmed = false
                }
            }
            .task(id: hub.toast) {
                guard hub.toast != nil else { return }
                try? await Task.sleep(for: .seconds(1.6))
                hub.toast = nil
            }
    }

    private var stack: [AccountSheetBox] {
        hub.buried + (hub.sheet.map { [$0] } ?? [])
    }

    @ViewBuilder private var sheetLayer: some View {
        GeometryReader { geo in
            let height = geo.size.height
            ZStack(alignment: .bottom) {
                if !stack.isEmpty {
                    CheinColor.settingsGround
                        .opacity(AccountMetrics.scrim * max(0, 1 - drag / max(height, 1)))
                        .ignoresSafeArea()
                        .onTapGesture { dismissTop(height: height) }
                        .accessibilityHidden(true)
                }
                ForEach(Array(stack.enumerated()), id: \.element.id) { index, box in
                    let top = index == stack.count - 1
                    sheetCard(box, height: height)
                        .scaleEffect(top ? 1 : 0.92)
                        .offset(y: top ? drag : CheinRadius.xs)
                        .brightness(top ? 0 : -0.2)
                        .allowsHitTesting(top)
                        .accessibilityElement(children: .contain)
                        .accessibilityAddTraits(.isModal)
                        .accessibilityHidden(!top)
                        .accessibilityAction(.escape) { hub.closeSheet() }
                        .zIndex(Double(index))
                }
            }
            .animation(dragging ? nil : CheinMotion.sheet, value: drag)
        }
        .ignoresSafeArea(hub.sheet?.form == true ? .container : .all)
    }

    private func sheetCard(_ box: AccountSheetBox, height: CGFloat) -> some View {
        let inset = CheinSpace.sectionTop + (box.form ? CheinSpace.titleToContent : 0)
        let limit = box.full ? max(0, height - inset) : height * 0.62
        return VStack(spacing: 0) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: CheinSpace.titleToContent + CheinRadius.s, height: AccountMetrics.hair)
                .frame(maxWidth: .infinity)
                .frame(height: CheinHit.minimum)
                .contentShape(Rectangle())
            box.content
        }
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        .padding(.horizontal, box.full ? 0 : CheinRadius.xs)
        .padding(.bottom, box.full ? 0 : CheinRadius.xs)
        .simultaneousGesture(headerDrag(height: limit))
        .frame(maxHeight: limit, alignment: .bottom)
        .transition(.move(edge: .bottom))
    }

    private func headerDrag(height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .local)
            .onChanged { value in
                guard value.startLocation.y < CheinHit.minimum + CheinSpace.rowHeight else { return }
                if dragging == false {
                    dragging = true
                    closeToken += 1
                    dragOrigin = drag
                }
                let raw = dragOrigin + value.translation.height
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = raw < 0 ? -pow(-raw, 0.7) : raw
                }
                let inZone = raw > height * 0.5
                if inZone, dismissArmed == false {
                    dismissArmed = true
                    hub.pulse(.light)
                } else if inZone == false {
                    dismissArmed = false
                }
            }
            .onEnded { value in
                guard value.startLocation.y < CheinHit.minimum + CheinSpace.rowHeight else { return }
                if dragging == false { dragOrigin = drag }
                finishDrag(
                    dragOrigin + value.predictedEndTranslation.height,
                    height: height,
                    velocity: value.velocity.height
                )
            }
    }

    private func finishDrag(_ projected: CGFloat, height: CGFloat, velocity: CGFloat) {
        dragging = false
        if projected > height * 0.5 {
            let armed = dismissArmed
            dismissArmed = false
            dismissTop(height: height, haptic: !armed, velocity: velocity)
        } else {
            dismissArmed = false
            let motion = velocity == 0 ? CheinMotion.sheet : L15Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity)
            withAnimation(motion) { drag = 0 }
        }
    }

    private func dismissTop(height: CGFloat, haptic: Bool = true, velocity: CGFloat = 0) {
        if haptic { hub.pulse(.light) }
        closeToken += 1
        let token = closeToken
        let motion = velocity == 0 ? CheinMotion.sheet : L15Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity)
        withAnimation(motion, completionCriteria: .logicallyComplete) {
            drag = height
        } completion: {
            guard token == closeToken else { return }
            hub.closeSheet()
            drag = 0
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
            ZStack {
                CheinColor.settingsGround.opacity(AccountMetrics.scrim)
                    .ignoresSafeArea()
                    .onTapGesture { hub.dialog = nil }
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    Text(hub.text(dialog.title))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let message = dialog.message {
                        Text(hub.text(message))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    pill(
                        dialog.confirmTitle,
                        primary: !dialog.destructive,
                        destructive: dialog.destructive
                    ) {
                        hub.dialog = nil
                        dialog.onConfirm()
                    }
                    if let cancel = dialog.cancelTitle {
                        pill(cancel, primary: false, destructive: false) {
                            hub.dialog = nil
                        }
                    }
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
                .padding(CheinSpace.side)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
    }

    @ViewBuilder private var actionLayer: some View {
        if !hub.actions.isEmpty {
            ZStack(alignment: .bottom) {
                CheinColor.settingsGround.opacity(AccountMetrics.scrim)
                    .ignoresSafeArea()
                    .onTapGesture { hub.dismissOverlays() }
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    Capsule()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinSpace.cta, height: AccountMetrics.hair)
                        .frame(maxWidth: .infinity)
                    if let title = hub.actionTitle {
                        Text(hub.text(title))
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if let message = hub.actionMessage {
                        Text(hub.text(message))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(hub.actions) { item in
                        let solo = hub.actions.count == 1 && !item.destructive
                        pill(item.title, primary: solo || item.primary, destructive: item.destructive) {
                            hub.dismissOverlays()
                            item.onTap()
                        }
                    }
                    pill(C("取消", "Cancel"), primary: false, destructive: false) {
                        hub.dismissOverlays()
                    }
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
                .padding(CheinSpace.side)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
    }

    private func pill(_ title: CheinCopy, primary: Bool, destructive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(hub.text(title))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(destructive ? CheinColor.destructive : (primary ? CheinColor.primaryText : CheinColor.textPrimary))
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(primary && !destructive ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(AccountPressStyle())
    }
}

/// Prototype colours with no CheinDesign token.
enum AccountTint {
    /// proto --purple #7B5BD6: the 2 pt ring around a user-profile photo.
    static let ring = Color(red: 123 / 255, green: 91 / 255, blue: 214 / 255)
    /// proto .member-ptop img background #F5D9A8 behind transparent avatars.
    static let photoGround = Color(red: 245 / 255, green: 217 / 255, blue: 168 / 255)
}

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
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                // proto .glass-btn: 44 pt glass circle with a 0.5 pt edge (bare only for the back chevron).
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(CheinColor.textPrimary.opacity(0.12), lineWidth: 0.5))
                .contentShape(Circle())
        }
        .buttonStyle(AccountPressStyle())
        .accessibilityLabel(Text(hub.text(label)))
        .cheinHaptic(.light, trigger: taps)
    }
}

struct AccountNav: View {
    @EnvironmentObject private var hub: AccountHub
    @EnvironmentObject private var scroll: AccountScrollModel
    var showsBack: Bool = true
    var title: CheinCopy? = nil
    var trailing: AnyView? = nil
    /// Clear bar over a hero: the band and the inline title appear once the hero name scrolls past.
    var hero: Bool = false

    private var inlineTitle: CheinCopy? { title ?? scroll.title }

    private var titleShown: Bool {
        if title != nil { return true }
        return hero ? scroll.heroPast : scroll.collapse >= 0.92
    }

    private var edge: Bool { hero ? scroll.heroPast : scroll.scrolled }

    var body: some View {
        ZStack {
            if let inlineTitle {
                Text(hub.text(inlineTitle))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinHit.minimum * 2 + CheinSpace.side)
                    .frame(maxWidth: .infinity)
                    .opacity(titleShown ? 1 : 0)
                    .offset(y: titleShown || title != nil ? 0 : AccountMetrics.hair)
                    .accessibilityHidden(!titleShown)
            }
            HStack(spacing: CheinSpace.side) {
                if showsBack {
                    CheinBackButton { hub.back() }
                        .accessibilityLabel(Text(hub.text(C("返回", "Back"))))
                } else {
                    Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                Spacer(minLength: 0)
                if let trailing {
                    trailing
                }
            }
        }
        .padding(.horizontal, AccountMetrics.tight)
        .frame(minHeight: CheinSpace.rowHeight)
        .background(alignment: .top) {
            AccountEdgeBand()
                .opacity(edge ? 1 : 0)
        }
        .zIndex(1)
        .animation(CheinMotion.glass, value: edge)
        .animation(CheinMotion.glass, value: titleShown)
    }
}

/// proto `.screen.scrolled > .nav::before`: blurred band that fades out 30 pt below the bar.
struct AccountEdgeBand: View {
    var body: some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.settingsGround, location: 0),
                        .init(color: CheinColor.settingsGround, location: 0.62),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .padding(.bottom, -CheinSpace.sectionTop)
            .ignoresSafeArea(edges: .top)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct AccountScreen<Content: View>: View {
    var ground: CheinGround = .settings
    @ViewBuilder var content: () -> Content
    @EnvironmentObject private var hub: AccountHub
    @StateObject private var scroll = AccountScrollModel()
    @State private var dragX: CGFloat = 0
    @State private var dragOrigin: CGFloat = 0
    @State private var trackingBack = false
    @State private var snapArmed = false
    @State private var width: CGFloat = 1

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .coordinateSpace(.named(AccountScrollModel.space))
        .environmentObject(scroll)
        .offset(x: dragX)
        .cheinGround(ground)
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .tint(CheinColor.textPrimary)
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear {
                        width = proxy.size.width
                        scroll.width = proxy.size.width
                    }
                    .onChange(of: proxy.size.width) { _, next in
                        width = next
                        scroll.width = next
                    }
            }
        }
        .simultaneousGesture(edgeSwipe)
    }

    private var edgeSwipe: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
            .onChanged { value in
                guard !hub.stack.isEmpty, value.startLocation.x < CheinSpace.titleToContent else { return }
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                if trackingBack == false {
                    trackingBack = true
                    dragOrigin = dragX
                }
                let raw = dragOrigin + value.translation.width
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    dragX = L15Feel.resist(raw, range: 0...CGFloat.greatestFiniteMagnitude)
                }
                let inZone = raw > width * 0.5
                if inZone, snapArmed == false {
                    snapArmed = true
                    hub.pulse(.selection)
                } else if inZone == false {
                    snapArmed = false
                }
            }
            .onEnded { value in
                guard trackingBack else { return }
                trackingBack = false
                let projected = dragOrigin + value.predictedEndTranslation.width
                let velocity = value.velocity.width
                if projected > width * 0.5 {
                    let armed = snapArmed
                    snapArmed = false
                    let motion = velocity == 0 ? CheinMotion.swipeBackFinish : L15Feel.spring(response: 0.32, dampingFraction: 1, velocity: velocity)
                    withAnimation(motion, completionCriteria: .logicallyComplete) {
                        dragX = width
                    } completion: {
                        dragX = 0
                        hub.back(haptic: !armed)
                    }
                } else {
                    snapArmed = false
                    let motion = velocity == 0 ? CheinMotion.swipeBackCancel : L15Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity)
                    withAnimation(motion) { dragX = 0 }
                }
            }
    }
}

struct AccountLargeTitle: View {
    @EnvironmentObject private var hub: AccountHub
    @EnvironmentObject private var scroll: AccountScrollModel
    let title: CheinCopy
    var subtitle: CheinCopy?
    /// The marketing title is set at 28 pt in the prototype.
    var style: CheinTextStyle = .largeTitle

    var body: some View {
        VStack(alignment: .leading, spacing: AccountMetrics.tight) {
            Text(hub.text(title))
                .font(.chein(style, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .background {
                    GeometryReader { proxy in
                        Color.clear
                            .onAppear { scroll.adoptTitle(title, frame: proxy.frame(in: .named(AccountScrollModel.space))) }
                            .onChange(of: proxy.frame(in: .named(AccountScrollModel.space)).minY) { _, next in
                                scroll.track(next)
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
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(1 - scroll.collapse)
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
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .accountRise(rise)
    }
}

struct AccountSectionTitle: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy

    var body: some View {
        Text(hub.text(title))
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            // proto .group-title (zz override): margin var(--sec-top) 20 12, 600 15 pt --ink2.
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, AccountMetrics.tight)
    }
}

struct AccountFoot: View {
    @EnvironmentObject private var hub: AccountHub
    let text: CheinCopy

    var body: some View {
        Text(hub.text(text))
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, AccountMetrics.tight)
    }
}

struct AccountRow: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var subtitle: CheinCopy?
    var value: CheinCopy?
    var systemImage: String?
    var showsChevron: Bool = true
    var destructive: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: AccountMetrics.tight) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Circle())
                }
                VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                    Text(hub.text(title))
                        .font(.chein(.body))
                        .foregroundStyle(destructive ? CheinColor.destructive : CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                    if let subtitle {
                        Text(hub.text(subtitle))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let value {
                    Text(hub.text(value))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.trailing)
                }
                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
        }
        .buttonStyle(AccountPressStyle())
    }
}

struct AccountBanner: View {
    /// proto .banner (orange), .banner.info (blue), .banner.err (red), and the green saved banner: 14 % tint, 12 pt corners.
    enum Tone { case info, success, failure, notice }
    @EnvironmentObject private var hub: AccountHub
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
        HStack(alignment: .center, spacing: AccountMetrics.hair) {
            if busy {
                AccountSpinner(color: color, size: CheinRadius.m)
            } else {
                Image(systemName: glyph ?? symbol)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(color)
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
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(AccountPressStyle())
            }
        }
        .padding(.horizontal, CheinRadius.s + 2)
        .padding(.vertical, actionTitle == nil ? CheinRadius.s : 0)
        .background(color.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .transition(.opacity.combined(with: .scale(scale: 0.98)))
    }

    private var symbol: String {
        switch tone {
        case .failure, .notice: "exclamationmark.triangle"
        case .success: "checkmark"
        case .info: "info.circle"
        }
    }

    private var color: Color {
        switch tone {
        case .info: CheinColor.accent
        case .success: CheinColor.success
        case .failure: CheinColor.destructive
        case .notice: CheinColor.warning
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
                .foregroundStyle(CheinColor.textPrimary)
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

    var body: some View {
        TimelineView(.animation) { context in
            let turn: Double = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.8) / 0.8
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(color, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(turn * 360))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct AccountStatus: View {
    @EnvironmentObject private var hub: AccountHub
    let systemImage: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: systemImage)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
            Text(hub.text(title))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail, !hub.text(detail).trimmingCharacters(in: .whitespaces).isEmpty {
                Text(hub.text(detail))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                CheinButton(hub.text(actionTitle), action: action)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }
}

struct AccountSkeleton: View {
    var rows: Int = 5

    var body: some View {
        VStack(spacing: AccountMetrics.tight) {
            ForEach(0..<rows, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.rowHeight)
            }
        }
        .padding(.horizontal, CheinSpace.side)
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

/// cy-tabs `fill`: equal-width labels, a 36 × 3 pt bar that springs under the selection, a 1 pt rule below.
struct AccountTabs: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var hub: AccountHub
    let titles: [CheinCopy]
    @Binding var selection: Int
    @Namespace private var mark

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: AccountMetrics.stackGap))
            : AnyLayout(HStackLayout(spacing: 0))
        layout {
            ForEach(titles.indices, id: \.self) { index in
                Button {
                    guard selection != index else { return }
                    withAnimation(CheinMotion.pop) { selection = index }
                    hub.pulse(.selection)
                } label: {
                    Text(hub.text(titles[index]))
                        .font(.chein(.subhead, weight: selection == index ? .bold : .semibold))
                        .foregroundStyle(selection == index ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .overlay(alignment: .bottom) {
                            if selection == index {
                                Capsule()
                                    .fill(CheinColor.textPrimary)
                                    .frame(width: AccountMetrics.tabMark, height: AccountMetrics.thumb)
                                    .matchedGeometryEffect(id: "thumb", in: mark)
                                    .offset(y: AccountMetrics.rule)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(AccountPressStyle())
                .accessibilityAddTraits(selection == index ? [.isSelected, .isButton] : .isButton)
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(AccountMetrics.ruleAlpha))
                .frame(height: AccountMetrics.rule)
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

/// M.tcell: the whole row flips a native switch (green when on) and toasts the outcome.
struct AccountToggleRow: View {
    @Environment(\.layoutDirection) private var layoutDirection
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var subtitle: CheinCopy?
    var systemImage: String?
    @Binding var isOn: Bool
    let onText: CheinCopy
    let offText: CheinCopy
    /// When set, turning the switch on asks first and does not flip until that call does.
    var requestEnable: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: AccountMetrics.tight) {
            Button(action: flip) {
                HStack(spacing: AccountMetrics.tight) {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Circle())
                    }
                    VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                        Text(hub.text(title))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                        if let subtitle {
                            Text(hub.text(subtitle))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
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
                Toggle(hub.text(title), isOn: .constant(isOn))
                    .labelsHidden()
                    .tint(CheinColor.success)
                    .allowsHitTesting(false)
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
                Toggle(hub.text(title), isOn: Binding(get: { isOn }, set: { setPreference($0) }))
                    .accessibilityHint(subtitle.map { Text(hub.text($0)) } ?? Text(""))
            }
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
    }

    private func flip() {
        setPreference(!isOn)
    }

    private func setPreference(_ next: Bool, velocity: CGFloat = 0) {
        guard next != isOn else { return }
        if next, let requestEnable {
            requestEnable()
            return
        }
        let signed = layoutDirection == .rightToLeft ? -velocity : velocity
        let scaled = signed / CheinSpace.side
        let motion = scaled == 0 ? CheinMotion.pop : L15Feel.spring(response: 0.36, dampingFraction: 0.78, velocity: scaled)
        withAnimation(motion) { isOn = next }
        hub.say(next ? onText : offText, haptic: .selection)
    }
}

struct AccountShareSheet: View {
    @EnvironmentObject private var hub: AccountHub
    @State private var glass = false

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
        HStack(spacing: AccountMetrics.tight) {
            CheinGlassClose { hub.closeSheet() }
            Text(hub.text(title))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            if let onConfirm {
                CheinFormConfirm(isComplete: isComplete, missing: missing, action: onConfirm)
                    .accessibilityLabel(Text(hub.text(C("完成", "Done"))))
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
        .padding(.horizontal, CheinSpace.side)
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
        "my-likes": C("我的收藏", "Saved"),
        "invite": C("邀请记录", "Invite history"),
        "widgets-gallery": C("小组件", "Widgets"),
        "onb-hero": C("欢迎", "Welcome"),
        "complaint": C("投诉与建议", "Complaints & suggestions"),
        "appeal": C("我的申诉", "My appeals"),
        "report-list": C("我的举报", "My reports"),
        "invoice-list": C("我的发票", "My invoices"),
        "privacy-nearby": C("附近可见", "Nearby Visibility"),
        "withdraw-history": C("提现记录", "Withdrawal history"),
        "ticket-wallet": C("票夹", "Tickets"),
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
    var pushed = false
    @Environment(\.accountZoom) private var zoom
    @Environment(\.cheinLanePop) private var lanePop

    /// Lanes whose pages keep the system navigation bar, so a pushed page already has the system back.
    static let systemBarPages: Set<String> = ["my-likes", "complaint", "appeal", "report-list"]

    var body: some View {
        CheinRoutedPage(id: pageID, state: state, params: params) { laneFallback }
            .environment(\.cheinSystemBack, Self.systemBarPages.contains(pageID) && (pushed || lanePop != nil))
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
        L15ARemotePicture(path: path)
            .frame(width: size, height: size)
            .grayscale(gray ? 1 : 0)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }
}
