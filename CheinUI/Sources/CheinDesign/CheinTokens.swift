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

extension EnvironmentValues {
    public var cheinLang: CheinLang {
        get { self[CheinLangKey.self] }
        set { self[CheinLangKey.self] = newValue }
    }
}

public enum CheinColor {
    public static let ground = Color(red: 10 / 255, green: 10 / 255, blue: 11 / 255)
    public static let settingsGround = Color.black
    public static let surface = Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255)
    public static let primaryFill = Color(red: 248 / 255, green: 248 / 255, blue: 248 / 255)
    public static let primaryText = Color.black
    public static let secondaryFill = Color(white: 120 / 255, opacity: 0.28)
    public static let destructive = Color(red: 255 / 255, green: 90 / 255, blue: 95 / 255)
    public static let accent = Color(red: 10 / 255, green: 132 / 255, blue: 255 / 255)
    public static let success = Color(red: 48 / 255, green: 209 / 255, blue: 88 / 255)
    public static let warning = Color(red: 255 / 255, green: 159 / 255, blue: 10 / 255)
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
    public static let side: CGFloat = 16
    public static let cardGap: CGFloat = 16
    public static let sectionTop: CGFloat = 30
    public static let rowHeight: CGFloat = 62
    public static let fieldHeight: CGFloat = 58
    public static let cta: CGFloat = 52
    public static let hit: CGFloat = 44
    public static let titleToContent: CGFloat = 24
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
        switch haptic {
        case .selection:
            sensoryFeedback(.selection, trigger: trigger)
        case .light:
            sensoryFeedback(.impact(weight: .light), trigger: trigger)
        case .medium:
            sensoryFeedback(.impact(weight: .medium), trigger: trigger)
        case .rigid:
            sensoryFeedback(.impact(flexibility: .rigid), trigger: trigger)
        case .heavy:
            sensoryFeedback(.impact(weight: .heavy), trigger: trigger)
        case .success:
            sensoryFeedback(.success, trigger: trigger)
        case .warning:
            sensoryFeedback(.warning, trigger: trigger)
        case .error:
            sensoryFeedback(.error, trigger: trigger)
        }
        #else
        self
        #endif
    }
}
