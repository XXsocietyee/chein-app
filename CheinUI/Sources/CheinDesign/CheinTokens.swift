import SwiftUI

public enum CheinLang: String, Sendable, CaseIterable {
    case zh
    case en
}

public struct CheinCopy: Sendable, Hashable {
    public let zh: String
    public let en: String

    public init(zh: String, en: String) {
        self.zh = zh
        self.en = en
    }

    public func text(_ lang: CheinLang) -> String {
        lang == .en ? en : zh
    }
}

private struct CheinLangKey: EnvironmentKey {
    static let defaultValue = CheinLang.zh
}

/// A nested stack owns edge-back while it has a local destination to pop.
public struct CheinInnerNavigation: PreferenceKey {
    public static let defaultValue = false

    public static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

/// A chat (DM, group or club chat) is on screen: the shell's tab dock steps aside so the composer docks to the
/// bottom edge / keyboard instead of sitting under the dock (QA-168).
public struct CheinHidesDock: PreferenceKey {
    public static let defaultValue = false

    public static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

private enum CheinLocalBackKey: EnvironmentKey {
    static let defaultValue: (@MainActor @Sendable () -> Void)? = nil
}

private enum CheinSetLangKey: EnvironmentKey {
    static let defaultValue: (@MainActor @Sendable (CheinLang) -> Void)? = nil
}

private enum CheinRootTabKey: EnvironmentKey {
    static let defaultValue: (@MainActor @Sendable (String, String?, CheinCopy?) -> Void)? = nil
}

extension EnvironmentValues {
    /// Return from a routed page to the nested stack that presented it.
    public var cheinLocalBack: (@MainActor @Sendable () -> Void)? {
        get { self[CheinLocalBackKey.self] }
        set { self[CheinLocalBackKey.self] = newValue }
    }

    /// Only for explicit tab changes. Detail pushes keep their own navigation stack.
    public var cheinRootTab: (@MainActor @Sendable (String, String?, CheinCopy?) -> Void)? {
        get { self[CheinRootTabKey.self] }
        set { self[CheinRootTabKey.self] = newValue }
    }

    public var cheinLang: CheinLang {
        get { self[CheinLangKey.self] }
        set { self[CheinLangKey.self] = newValue }
    }

    /// Persists an in-app language choice at the host root, so every lane (not just the page that asked) re-renders in it.
    public var cheinSetLang: (@MainActor @Sendable (CheinLang) -> Void)? {
        get { self[CheinSetLangKey.self] }
        set { self[CheinSetLangKey.self] = newValue }
    }
}

/// One palette app-wide (owner 12-19, FORMS-REVOLUT-1219 §1 + OWNER-DECISIONS #12; proto `zzzzz-forms-1219g/00-kit.js`
/// DARK / LIGHT). U10 neutral pass (owner 12-22): the interface is black, white and grey only — photos, map artwork
/// and the games keep their colour, and red is for errors and destructive actions only (`destructive`, `fieldError`).
/// The player side is always the dark set, the merchant side is always the light set with the same roles.
/// Because `accent` and `success` are white on dark (black on light), anything drawn ON an accent or success fill uses
/// `primaryText`, and a state is never told apart by hue alone (use a symbol, weight or fill). No page or section defines its own ground or surface shades — read
/// these roles (or `@Environment(\.cheinPalette)` where a view can sit on either side).
public struct CheinPalette: Sendable, Equatable {
    public enum Side: String, Sendable { case player, merchant }

    public let side: Side
    /// `--bg` page ground.
    public let ground: Color
    /// `--elev` / `--fk-fill` cards, grouped rows and form fields at rest.
    public let surface: Color
    /// `--surface2` tall sheets (picker search sheet) and inset grounds.
    public let sheet: Color
    /// `--raised` / `--fk-fill-f` focused field, secondary capsule, raised card.
    public let raised: Color
    /// `--strong` pressed state on a raised element.
    public let strong: Color
    /// `--fk-fill-e` field in the error state.
    public let fieldError: Color
    /// `--ink` / `--ink2` / `--ink3` / `--ph`.
    public let textPrimary: Color
    public let textSecondary: Color
    public let textTertiary: Color
    public let placeholder: Color
    /// `--line` hairlines between rows.
    public let separator: Color
    /// `--accent` / `--link` caret, selected check, links. Neutral: the same value as `textPrimary`.
    public let accent: Color
    /// `--fk-err` error text and icon, and destructive actions. The only red role with `fieldError`.
    public let destructive: Color
    /// Success ink. Neutral (same as `textPrimary`): pair it with a symbol (checkmark), never hue alone.
    public let success: Color
    /// `--orange` / `--warn` pending and caution states: a lighter (dark side) / darker (light side) grey; pair with a symbol.
    public let warning: Color
    /// `--fk-pri` / `--fk-on-pri` the one primary capsule.
    public let primaryFill: Color
    public let primaryText: Color
    /// `--fk-sec` the muted secondary capsule.
    public let secondaryButton: Color
    /// `--fk-sys` / `--fk-sys2` system tracks: search pill, segmented track, sheet Close circle, switch off.
    public let systemFill: Color
    public let systemFillStrong: Color
    /// `--fk-glass` the centred confirm card.
    public let glass: Color
    /// `--r2-seal` the stamped seal tile and the full-screen flow glow: a dark grey on both sides (glyph `textPrimary`
    /// on the player side).
    public let seal: Color

    private static func rgb(_ hex: UInt32, _ alpha: Double = 1) -> Color {
        Color(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }

    /// Player side (always dark): black ground, grey surfaces, white ink and a white primary capsule.
    public static let player = CheinPalette(
        side: .player,
        ground: rgb(0x000000), surface: rgb(0x1C1C1E), sheet: rgb(0x161618), raised: rgb(0x2C2C2E),
        strong: rgb(0x3A3A3C), fieldError: rgb(0x3A1614),
        textPrimary: rgb(0xFFFFFF), textSecondary: rgb(0xBABABF), textTertiary: rgb(0xA6A6AB),
        placeholder: rgb(0xA6A6AB), separator: rgb(0xFFFFFF, 0.12),
        accent: rgb(0xFFFFFF), destructive: rgb(0xFF7B73), success: rgb(0xFFFFFF), warning: rgb(0xD1D1D6),
        primaryFill: rgb(0xFFFFFF), primaryText: rgb(0x000000), secondaryButton: rgb(0x2C2C2E),
        systemFill: rgb(0x787880, 0.24), systemFillStrong: rgb(0x787880, 0.32),
        glass: rgb(0x2C2C2E, 0.72), seal: rgb(0x3A3A3C)
    )

    /// Merchant side (always light), same roles: system grey ground, white cards, black ink and a black primary capsule.
    public static let merchant = CheinPalette(
        side: .merchant,
        ground: rgb(0xF2F2F7), surface: rgb(0xFFFFFF), sheet: rgb(0xF2F2F7), raised: rgb(0xE9E9EB),
        strong: rgb(0xD8D8DC), fieldError: rgb(0xFBE4E2),
        textPrimary: rgb(0x000000), textSecondary: rgb(0x4A4A4E), textTertiary: rgb(0x5C5C61),
        placeholder: rgb(0x5C5C61), separator: rgb(0x000000, 0.12),
        accent: rgb(0x000000), destructive: rgb(0xBF0019), success: rgb(0x000000), warning: rgb(0x3A3A3C),
        primaryFill: rgb(0x000000), primaryText: rgb(0xFFFFFF), secondaryButton: rgb(0xE9E9EB),
        systemFill: rgb(0x787880, 0.14), systemFillStrong: rgb(0x787880, 0.24),
        glass: rgb(0xFFFFFF, 0.82), seal: rgb(0x3A3A3C)
    )

    /// The on-track colour of a switch. `success` is white on the player side, and a white track under the white knob
    /// would hide the knob, so the player track is a mid grey (white knob 3.3:1); the merchant track is black.
    public var switchOn: Color { side == .player ? Self.rgb(0x8E8E93) : primaryFill }

    /// Focused-field fill: one step lighter than the resting field on either side.
    public var fieldFocus: Color { side == .player ? raised : Self.rgb(0xFFFFFF) }
    public var colorScheme: ColorScheme { side == .player ? .dark : .light }
}

extension EnvironmentValues {
    /// The side the current page sits on. Player pages never set it; merchant pages use `.cheinMerchantSide()`.
    @Entry public var cheinPalette: CheinPalette = .player
}

extension View {
    /// Merchant pages: the light palette for every kit component below, light system chrome, light ground.
    /// U10d: the page root is also a role boundary (`CheinRoleAppearance`): while it is on screen its presentation is
    /// light — status bar, bar titles and items, menus, alerts, keyboard — and its navigation bar takes the paper ground.
    /// The window's own `.preferredColorScheme` used to win over this page's, which kept a white status bar (QA-193).
    public func cheinMerchantSide() -> some View {
        environment(\.cheinPalette, .merchant)
            .environment(\.colorScheme, .light)
            .tint(CheinPalette.merchant.accent)
            .cheinPageColorScheme(.light)
            .cheinRoleBoundary(fixed: .light)
            // Sets the scheme of a presentation that has no role root of its own (a plain sheet).
            .preferredColorScheme(.light)
    }
}

/// Player-side roles as statics (most pages are player pages). All values come from `CheinPalette.player`.
public enum CheinColor {
    private static let p = CheinPalette.player
    public static let bannerOpacity = 0.14
    public static let ground = p.ground
    /// Same ground as every other page (one palette); kept as a name for existing call sites.
    public static let settingsGround = p.ground
    public static let surface = p.surface
    public static let sheet = p.sheet
    public static let raised = p.raised
    public static let strong = p.strong
    public static let fieldError = p.fieldError
    public static let separator = p.separator
    public static let placeholder = p.placeholder
    public static let primaryFill = p.primaryFill
    public static let primaryText = p.primaryText
    public static let secondaryFill = p.systemFillStrong
    public static let destructive = p.destructive
    public static let swipePin = Color(red: 99 / 255, green: 99 / 255, blue: 102 / 255)
    /// Neutral grey under a white label (9.1:1).
    public static let swipeMute = Color(red: 0x48 / 255, green: 0x48 / 255, blue: 0x4A / 255)
    /// Red stays: a destructive action.
    public static let swipeDelete = Color(red: 255 / 255, green: 59 / 255, blue: 48 / 255)
    public static let accent = p.accent
    public static let success = p.success
    public static let warning = p.warning
    // v36 zz-replay.js, shared by the route and its moving head. Interface colours, neutral since U10: the walked
    // route is solid white over the faint dashed full route (told apart by dash and weight, not hue).
    public static let replayRoute = p.textPrimary
    /// The light replay card under `primaryText` at 55 % (4.8:1).
    public static let replayPaper = CheinPalette.merchant.ground
    /// Queue / owner / waiting ink: the `warning` grey (text, 4.5:1 on its 18 % tint).
    public static let exploreQueue = p.warning
    /// Note tint and the rarity dot (shape, 3:1 on the grounds); its title reads in `exploreNoteTitle`.
    public static let exploreNote = Color(red: 0x8E / 255, green: 0x8E / 255, blue: 0x93 / 255)
    public static let exploreNoteTitle = p.textSecondary
    // Game die and printed-stamp tokens below (d20*, collectionPaper, collectionInk): neutral (owner 12-22), shading kept.
    // gameplay/_common.js · GP.d20
    public static let d20Light = Color(red: 229 / 255, green: 229 / 255, blue: 234 / 255)
    public static let d20Gold = Color(red: 174 / 255, green: 174 / 255, blue: 178 / 255)
    public static let d20Ink = Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255)
    public static let d20Rim = Color.white.opacity(0.35)
    public static let d20Shadow = d20Gold.opacity(0.35)
    public static let d20Seam = Color.black.opacity(0.22)
    public static let d20Facet = Color.black.opacity(0.12)
    public static let d20Lost = Color(white: 0.7)
    public static let collectionPaper = Color(red: 229 / 255, green: 229 / 255, blue: 234 / 255)
    public static let collectionInk = Color(red: 58 / 255, green: 58 / 255, blue: 60 / 255)
    public static let textPrimary = p.textPrimary
    public static let textSecondary = p.textSecondary
    public static let textTertiary = p.textTertiary
}

public enum CheinTextStyle {
    case caption
    case footnote
    case subhead
    case body
    case title3
    case title2
    case title1
    case largeTitle
}

extension Font {
    public static func chein(_ style: CheinTextStyle, weight: Font.Weight? = nil) -> Font {
        let base: Font
        switch style {
        case .caption: base = .caption
        case .footnote: base = .footnote
        case .subhead: base = .subheadline
        case .body: base = .body
        case .title3: base = .title3
        case .title2: base = .title2
        case .title1: base = .title
        case .largeTitle: base = .largeTitle
        }
        guard let weight else { return base }
        return base.weight(weight)
    }
}

public enum CheinSpace {
    public static let bannerInset: CGFloat = 14
    // proto.css .dock-plus and .fan button
    public static let postLauncher: CGFloat = 60
    public static let postLauncherSide: CGFloat = 20
    public static let postShortcut: CGFloat = 66
    public static let postShortcutAX: CGFloat = 94
    public static let postScrollDelta: CGFloat = 6
    public static let side: CGFloat = 16
    public static let cardGap: CGFloat = 16
    public static let sectionTop: CGFloat = 30
    public static let rowHeight: CGFloat = 62
    public static let fieldHeight: CGFloat = 58
    public static let cta: CGFloat = 52
    public static let hit: CGFloat = 44
    public static let titleToContent: CGFloat = 24
}

/// Station detail geometry in v36 zz-fe-hero.js.
public enum CheinStation {
    public static let cardTop: CGFloat = 110
    public static let floatDelay = Duration.milliseconds(1050)
    public static let floatY: CGFloat = -6
    public static let floatTilt = Angle.degrees(-0.6)
    public static let floatMotion = Animation.easeInOut(duration: 2.1).repeatForever(autoreverses: true)
    public static let chapterGap: CGFloat = 28 // 10 below the card, then an 18 pt margin.
    public static let side: CGFloat = 18
    public static let titleGap: CGFloat = 6
    public static let noteTop: CGFloat = 12
    public static let noteInset: CGFloat = 14
    public static let noteGap: CGFloat = 4
    public static let noteLeading: CGFloat = 6
    public static let queueInset: CGFloat = 5
    public static let queueSide: CGFloat = 12
}

/// v36 roam-journey/_base.js .paperwrap, .cam, .shutter and roam.js scratch canvas.
public enum CheinCityStamp {
    public static let windowHeight: CGFloat = 470
    public static let finderTop: CGFloat = 120
    public static let shutterBottom: CGFloat = 110
    public static let paperInset: CGFloat = 40
    public static let photoHeight: CGFloat = 150
    public static let inset: CGFloat = 14
    public static let perforation: CGFloat = 10
    public static let paper = Color.white
    public static let ink = Color(white: 26 / 255)
    public static let scratch = Color(white: 185 / 255)
    public static let printerTop = Color(red: 232 / 255, green: 232 / 255, blue: 234 / 255)
    public static let printerBottom = Color(red: 169 / 255, green: 171 / 255, blue: 176 / 255)
    public static let sky = Color(red: 27 / 255, green: 36 / 255, blue: 51 / 255)
    public static let ground = Color(red: 5 / 255, green: 7 / 255, blue: 10 / 255)
    public static let feed = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.6)
}

/// v36 member/00-base.js, account.js and channel/_shared.js.
public enum CheinProfile {
    public static let avatarSize: CGFloat = 96
    public static let statSize: CGFloat = 24
    public static let mediaHeight: CGFloat = 150

    public static func statFont(size: CGFloat) -> Font {
        .system(size: size, weight: .bold)
    }
}

/// v36 topic-template/native.js welcome header and topic.js route pane.
public enum CheinTopic {
    public static let welcomeTop: CGFloat = 108
    public static let routeTop: CGFloat = 300
    public static let mapGround = Color(red: 18 / 255, green: 18 / 255, blue: 20 / 255)
}

/// Letter circles of people, clubs and roles (owner 12-22): like icons, they keep their own colours. Each one carries a
/// white letter at 3:1 or more (`test_letter_circle_contrast.py`). A page lists them by name in its own order.
public enum CheinLetterColor {
    public static let green = Color(red: 47 / 255, green: 94 / 255, blue: 58 / 255)
    public static let blue = Color(red: 58 / 255, green: 76 / 255, blue: 122 / 255)
    public static let wine = Color(red: 122 / 255, green: 58 / 255, blue: 58 / 255)
    public static let brown = Color(red: 141 / 255, green: 90 / 255, blue: 43 / 255)
    public static let violet = Color(red: 94 / 255, green: 92 / 255, blue: 230 / 255)
    public static let pink = Color(red: 194 / 255, green: 24 / 255, blue: 91 / 255)
    public static let grey = Color(red: 85 / 255, green: 85 / 255, blue: 85 / 255)

    /// The seven in one fixed order: the one list every page with a letter-circle palette takes (index = colour).
    public static let all: [Color] = [green, blue, wine, brown, violet, pink, grey]
}

/// The red of the Christmas drawings (圣诞寻树). Theme artwork only, never a state or a control.
public enum CheinChristmas {
    public static let red = Color(red: 255 / 255, green: 69 / 255, blue: 58 / 255)
}

/// Colours of the drawn city map. They belong to the picture, not to the app's own colours.
public enum CheinRoamMap {
    public static let street = rgb(0x171717)
    public static let block = rgb(0x1F1F1F)
    public static let blockEdge = rgb(0x262628)
    public static let river = rgb(0x0E0E10)
    public static let riverLine = rgb(0x2A2A2C)
    public static let glow = rgb(0xFFFFFF).opacity(0.05)
    public static let fog = rgb(0x18181A)
    public static let fogDot = rgb(0x3E3E42)
    public static let fogDotFaint = rgb(0x353538)
    public static let fogEdge = rgb(0x2E2E31)
    public static let litName = rgb(0xFFFFFF).opacity(0.85)
    public static let fogName = rgb(0xFFFFFF).opacity(0.22)
    public static let routeBase = rgb(0xFFFFFF).opacity(0.35)
    public static let route = rgb(0xFFFFFF)
    public static let pinHalo = rgb(0xFFFFFF).opacity(0.12)

    public static func pin(_ id: String) -> Color {
        switch id {
        case "p1": rgb(0xFFFFFF)
        case "p2": rgb(0xD1D1D6)
        default: rgb(0xAEAEB2)
        }
    }

    private static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

public enum CheinRadius {
    public static let xs: CGFloat = 8
    public static let s: CGFloat = 12
    public static let m: CGFloat = 16
    /// `.card` / `.group` (one radius for every card and grouped list, proto `00-kit.js` §2).
    public static let card: CGFloat = 20
    /// Single-line form fields and capsule buttons are capsules; multi-line fields use this.
    public static let fieldArea: CGFloat = 24
    /// One-time-code boxes.
    public static let codeBox: CGFloat = 18
    /// Centred confirm card.
    public static let confirmCard: CGFloat = 40
    public static let l: CGFloat = 28
    public static let sheet: CGFloat = 38

    public static func continuous(_ value: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: value, style: .continuous)
    }
}

public enum CheinMotion {
    public static func postShortcut(_ index: Int) -> Animation {
        .timingCurve(0.3, 1.3, 0.5, 1, duration: 0.42).delay(Double(index) * 0.04)
    }

    public static let press = Animation.easeOut(duration: 0.08)
    public static let glass = Animation.spring(response: 0.24, dampingFraction: 1)
    public static let sheet = Animation.spring(response: 0.33, dampingFraction: 1)
    public static let pop = Animation.spring(response: 0.36, dampingFraction: 0.78)
    public static let push = Animation.spring(response: 0.36, dampingFraction: 0.86)
    public static let swipeBackFinish = Animation.spring(response: 0.32, dampingFraction: 1)
    public static let swipeBackCancel = Animation.spring(response: 0.36, dampingFraction: 0.84)
}

public enum CheinHaptic: String, Sendable, CaseIterable {
    case selection
    case light
    case medium
    case rigid
    case heavy
    case success
    case warning
    case error
}

/// U10 lane: 设置 › 触感反馈, a setting of this phone (UserDefaults), on by default. Every kit haptic
/// (`cheinHaptic(_:trigger:)`) checks it once, when it would play.
public enum CheinHapticSetting {
    public static let defaultsKey = "chein.haptics.enabled"

    /// True unless the player turned 触感反馈 off on this phone.
    public static func isOn(_ defaults: UserDefaults = .standard) -> Bool {
        (defaults.object(forKey: defaultsKey) as? Bool) ?? true
    }

    public static func set(_ on: Bool, _ defaults: UserDefaults = .standard) {
        defaults.set(on, forKey: defaultsKey)
    }

    /// What `cheinHaptic(trigger:_:)` plays for one change of its trigger: nothing while 触感反馈 is off,
    /// otherwise the haptic the page's closure chose (nil = still).
    public static func resolve<T>(
        _ oldValue: T,
        _ newValue: T,
        _ haptic: (_ oldValue: T, _ newValue: T) -> CheinHaptic?,
        _ defaults: UserDefaults = .standard
    ) -> CheinHaptic? {
        guard isOn(defaults) else { return nil }
        return haptic(oldValue, newValue)
    }
}

#if os(iOS)
extension CheinHaptic {
    /// The system feedback the kit plays for this haptic.
    var systemFeedback: SensoryFeedback {
        switch self {
        case .selection: .selection
        case .light: .impact(weight: .light)
        case .medium: .impact(weight: .medium)
        case .rigid: .impact(flexibility: .rigid)
        case .heavy: .impact(weight: .heavy)
        case .success: .success
        case .warning: .warning
        case .error: .error
        }
    }
}
#endif

/// `.amb > i` with no picture: since the one-palette pass (proto `00-kit.js` §1, `.amb>i:not(.img){background:var(--bg)}`)
/// this is the flat token ground — no section-specific glows. Full-screen flows (login, onboarding) add
/// `CheinFlowGlow` instead.
public struct CheinAmbientGround: View {
    @Environment(\.cheinPalette) private var palette

    public init() {}

    public var body: some View {
        palette.ground
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

public enum CheinGround {
    case content
    case settings
}

extension View {
    public func cheinGround(_ ground: CheinGround) -> some View {
        modifier(CheinGroundFill())
    }

    @ViewBuilder
    public func cheinHaptic(_ haptic: CheinHaptic, trigger: some Equatable) -> some View {
        #if os(iOS)
        // Keep view identity stable when the feedback changes during a gesture.
        let feedback: SensoryFeedback = haptic.systemFeedback
        // U10 lane: 触感反馈 off on this phone → the kit stays still.
        sensoryFeedback(feedback, trigger: trigger) { _, _ in CheinHapticSetting.isOn() }
        #else
        self
        #endif
    }

    /// A haptic that depends on the change: `haptic(old, new)` names it, or nil for none
    /// (`{ _, new in new ? .error : nil }`). Asks 设置 › 触感反馈 like `cheinHaptic(_:trigger:)`.
    @ViewBuilder
    public func cheinHaptic<T: Equatable>(
        trigger: T,
        _ haptic: @escaping (_ oldValue: T, _ newValue: T) -> CheinHaptic?
    ) -> some View {
        #if os(iOS)
        sensoryFeedback(trigger: trigger) { oldValue, newValue in
            CheinHapticSetting.resolve(oldValue, newValue, haptic)?.systemFeedback
        }
        #else
        self
        #endif
    }
}

/// One ground for every page on the current side.
private struct CheinGroundFill: ViewModifier {
    @Environment(\.cheinPalette) private var palette

    func body(content: Content) -> some View {
        content.background(palette.ground)
    }
}
