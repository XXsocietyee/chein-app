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

private enum CheinLocalBackKey: EnvironmentKey {
    static let defaultValue: (@MainActor @Sendable () -> Void)? = nil
}

private enum CheinInScreenBackKey: EnvironmentKey {
    static let defaultValue = false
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

    /// `cheinLocalBack` pops a page its container draws in its own in-screen stack (see `cheinInScreenBack`).
    public var cheinLocalBackIsInScreen: Bool {
        get { self[CheinInScreenBackKey.self] }
        set { self[CheinInScreenBackKey.self] = newValue }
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

public enum CheinColor {
    public static let bannerOpacity = 0.14
    public static let ground = Color(red: 10 / 255, green: 10 / 255, blue: 11 / 255)
    public static let settingsGround = Color.black
    public static let surface = Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255)
    public static let primaryFill = Color(red: 248 / 255, green: 248 / 255, blue: 248 / 255)
    public static let primaryText = Color.black
    public static let secondaryFill = Color(white: 120 / 255, opacity: 0.28)
    public static let destructive = Color(red: 255 / 255, green: 90 / 255, blue: 95 / 255)
    public static let swipePin = Color(red: 99 / 255, green: 99 / 255, blue: 102 / 255)
    public static let swipeMute = Color(red: 94 / 255, green: 92 / 255, blue: 230 / 255)
    public static let swipeDelete = Color(red: 255 / 255, green: 59 / 255, blue: 48 / 255)
    public static let accent = Color(red: 10 / 255, green: 132 / 255, blue: 255 / 255)
    public static let success = Color(red: 48 / 255, green: 209 / 255, blue: 88 / 255)
    public static let warning = Color(red: 255 / 255, green: 159 / 255, blue: 10 / 255)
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
    public static let textPrimary = Color(red: 248 / 255, green: 248 / 255, blue: 248 / 255)
    public static let textSecondary = Color(white: 235 / 255, opacity: 0.6)
    public static let textTertiary = Color(white: 235 / 255, opacity: 0.3)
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
    public static let card: CGFloat = 22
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

/// `.amb > i` with no picture (proto.css:99): the default wash behind every non-photo screen — a cool blue glow
/// from the top-left, a warm one top-right and a faint one from below, on #0A0A0B.
public struct CheinAmbientGround: View {
    public init() {}

    public var body: some View {
        GeometryReader { geo in
            let w: CGFloat = geo.size.width
            let h: CGFloat = geo.size.height
            ZStack {
                CheinColor.ground
                RadialGradient(
                    colors: [Color(red: 92 / 255, green: 104 / 255, blue: 150 / 255).opacity(0.30), Color.clear],
                    center: .topLeading,
                    startRadius: 0,
                    endRadius: max(w * 1.2, h * 0.55) * 0.62
                )
                RadialGradient(
                    colors: [Color(red: 160 / 255, green: 118 / 255, blue: 84 / 255).opacity(0.24), Color.clear],
                    center: UnitPoint(x: 1, y: 0.06),
                    startRadius: 0,
                    endRadius: max(w * 0.9, h * 0.45) * 0.6
                )
                RadialGradient(
                    colors: [Color(red: 70 / 255, green: 80 / 255, blue: 104 / 255).opacity(0.22), Color.clear],
                    center: UnitPoint(x: 0.5, y: 1.05),
                    startRadius: 0,
                    endRadius: max(w * 1.1, h * 0.5) * 0.7
                )
            }
        }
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
        background(ground == .settings ? CheinColor.settingsGround : CheinColor.ground)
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

extension View {
    /// Back for a page a container draws in its own in-screen stack (not a navigation push). A lane root shown there
    /// uses it, instead of popping the navigation page that holds the whole container.
    public func cheinInScreenBack(_ back: (@MainActor @Sendable () -> Void)?) -> some View {
        environment(\.cheinLocalBack, back)
            .environment(\.cheinLocalBackIsInScreen, back != nil)
    }
}
