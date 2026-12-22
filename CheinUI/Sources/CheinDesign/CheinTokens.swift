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
/// DARK / LIGHT and `a1-skin-1219f.js`): the player side is always the A 朱印 warm paper-dark set, the merchant side is
/// always the light paper set with the same roles. No page or section defines its own ground or surface shades — read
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
    /// `--accent` / `--link` caret, selected check, links.
    public let accent: Color
    /// `--fk-err` error text and icon.
    public let destructive: Color
    public let success: Color
    /// `--orange` / `--warn` pending and caution states.
    public let warning: Color
    /// `--fk-pri` / `--fk-on-pri` the one primary capsule.
    public let primaryFill: Color
    public let primaryText: Color
    /// `--fk-sec` the muted secondary capsule.
    public let secondaryButton: Color
    /// `--fk-dis` / `--fk-on-dis` disabled primary.
    public let disabledFill: Color
    public let disabledText: Color
    /// `--fk-sys` / `--fk-sys2` system tracks: search pill, segmented track, sheet Close circle, switch off.
    public let systemFill: Color
    public let systemFillStrong: Color
    /// `--fk-glass` the centred confirm card.
    public let glass: Color
    /// `--r2-seal` vermilion seal (full-screen flow glow).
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

    /// Player side (always dark).
    public static let player = CheinPalette(
        side: .player,
        ground: rgb(0x15110D), surface: rgb(0x231D17), sheet: rgb(0x1B1611), raised: rgb(0x2E261F),
        strong: rgb(0x3A3128), fieldError: rgb(0x3A1714),
        textPrimary: rgb(0xF2EBDF), textSecondary: rgb(0xB3A797), textTertiary: rgb(0x9C9081),
        placeholder: rgb(0x998C7A), separator: rgb(0xF2EBDF, 0.10),
        accent: rgb(0xFF6F61), destructive: rgb(0xFF6961), success: rgb(0x5FC2A4), warning: rgb(0xFF9F0A),
        primaryFill: rgb(0xF2EBDF), primaryText: rgb(0x15110D), secondaryButton: rgb(0x2E261F),
        disabledFill: rgb(0x2E261F), disabledText: rgb(0x7A6F62),
        systemFill: rgb(0x766858, 0.24), systemFillStrong: rgb(0x766858, 0.32),
        glass: rgb(0x2E261F, 0.72), seal: rgb(0xB8281F)
    )

    /// Merchant side (always light), same roles.
    public static let merchant = CheinPalette(
        side: .merchant,
        ground: rgb(0xF5F0E6), surface: rgb(0xFFFDF8), sheet: rgb(0xF5F0E6), raised: rgb(0xEDE6D8),
        strong: rgb(0xE2D9C8), fieldError: rgb(0xF8E1DD),
        textPrimary: rgb(0x1F1A15), textSecondary: rgb(0x6A5F53), textTertiary: rgb(0x6F655A),
        placeholder: rgb(0x6F665C), separator: rgb(0x1F1A15, 0.12),
        accent: rgb(0xB3202C), destructive: rgb(0xB3202C), success: rgb(0x1F6E5A), warning: rgb(0x895100),
        primaryFill: rgb(0x1F1A15), primaryText: rgb(0xFFF7EE), secondaryButton: rgb(0xEDE6D8),
        disabledFill: rgb(0xE2D9C8), disabledText: rgb(0x8A7F72),
        systemFill: rgb(0x766858, 0.14), systemFillStrong: rgb(0x766858, 0.24),
        glass: rgb(0xFFFDF8, 0.82), seal: rgb(0xB3202C)
    )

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
    public static let swipeMute = Color(red: 94 / 255, green: 92 / 255, blue: 230 / 255)
    public static let swipeDelete = Color(red: 255 / 255, green: 59 / 255, blue: 48 / 255)
    public static let accent = p.accent
    public static let success = p.success
    public static let warning = p.warning
    // v36 zz-replay.js, shared by the route and its moving head.
    public static let replayRoute = Color(red: 127 / 255, green: 212 / 255, blue: 198 / 255)
    public static let replayPaper = Color(red: 239 / 255, green: 230 / 255, blue: 210 / 255)
    public static let exploreQueue = Color(red: 255 / 255, green: 179 / 255, blue: 64 / 255)
    public static let exploreNote = Color(red: 176 / 255, green: 124 / 255, blue: 255 / 255)
    public static let exploreNoteTitle = Color(red: 201 / 255, green: 164 / 255, blue: 255 / 255)
    // gameplay/_common.js · GP.d20
    public static let d20Light = Color(red: 246 / 255, green: 197 / 255, blue: 68 / 255)
    public static let d20Gold = Color(red: 219 / 255, green: 140 / 255, blue: 26 / 255)
    public static let d20Ink = Color(red: 58 / 255, green: 35 / 255, blue: 0 / 255)
    public static let d20Rim = Color.white.opacity(0.35)
    public static let d20Shadow = d20Gold.opacity(0.35)
    public static let d20Seam = Color.black.opacity(0.22)
    public static let d20Facet = Color.black.opacity(0.12)
    public static let d20Lost = Color(white: 0.7)
    public static let collectionPaper = Color(red: 244 / 255, green: 238 / 255, blue: 226 / 255)
    public static let collectionInk = Color(red: 200 / 255, green: 16 / 255, blue: 46 / 255)
    public static let sealInk = Color(red: 255 / 255, green: 69 / 255, blue: 58 / 255)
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
    public static let mapGround = Color(red: 13 / 255, green: 18 / 255, blue: 32 / 255)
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
        let feedback: SensoryFeedback = switch haptic {
        case .selection: .selection
        case .light: .impact(weight: .light)
        case .medium: .impact(weight: .medium)
        case .rigid: .impact(flexibility: .rigid)
        case .heavy: .impact(weight: .heavy)
        case .success: .success
        case .warning: .warning
        case .error: .error
        }
        sensoryFeedback(feedback, trigger: trigger)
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
