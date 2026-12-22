import CoreText
import Foundation
import SwiftUI

/// The display serif of the 朱印 skin. The prototype draws every serif title, seal glyph and moment at **900**:
/// `a1-skin-1219f.js` `.a1-serif{font-family:var(--a1-serif);font-weight:900}` with
/// `--a1-serif:"A1 Serif","Noto Serif SC","Songti SC",…` and `@font-face{font-family:"A1 Serif";
/// src:url(assets/design-direction/dd-serif.woff2);font-weight:900}` (dd-serif = Noto Serif SC Black).
/// The kit bundles the same Black face (OFL, subset to the glyphs of the app's Noto Serif SC Bold) as a package
/// resource and registers it for the process on first use, so previews and package tests see it too. When it cannot
/// be registered the bundled Bold (app `UIAppFonts`) stands in.
enum CheinSerifFace {
    static let black = "NotoSerifSC-Black"
    static let bold = "NotoSerifSC-Bold"

    /// Registered once, thread-safe (`static let`).
    static let blackAvailable: Bool = {
        if installed(black) { return true }
        guard let url = Bundle.module.url(forResource: black, withExtension: "otf", subdirectory: "Fonts")
            ?? Bundle.module.url(forResource: black, withExtension: "otf") else { return false }
        _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        return installed(black)
    }()

    /// The face name every display serif uses.
    static var display: String { blackAvailable ? black : bold }

    private static func installed(_ name: String) -> Bool {
        let font = CTFontCreateWithName(name as CFString, 12, nil)
        return (CTFontCopyPostScriptName(font) as String) == name
    }
}

/// PERF-1224: lets the app register the bundled serif face off the main thread at launch (same `static let`, so a
/// title drawn meanwhile waits for the one registration instead of doing it again). No visual change.
public enum CheinFontWarmup {
    public static func prewarm() {
        _ = CheinSerifFace.blackAvailable
    }
}

#Preview("Display serif · 900") {
    VStack(alignment: .leading, spacing: 12) {
        Text("城市护照").font(.cheinSerif(32, relativeTo: .largeTitle))
        Text("老建筑年份线索").font(.cheinSerif(30, relativeTo: .title))
        Text("城市定向 · 自由探索").font(.cheinSerif(24, relativeTo: .title2))
        HStack(spacing: 8) {
            CheinPaperSeal("源", size: 38)
            CheinSeal("邮", size: 38)
            CheinPlaySeal("湾", size: 38)
        }
        Text("正文保持系统字体").font(.chein(.body)).foregroundStyle(CheinPaper.ink2)
    }
    .foregroundStyle(CheinPaper.ink)
    .padding(16)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(CheinPaper.ground)
}
