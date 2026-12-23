import CheinAssets
import CheinDesign
import CoreText
import SRCore
import SwiftUI

/// 一局里的字体。全部跟系统字号走；字体文件缺了就退到下一种，不会空着。
enum SkinFont {
    /// 手写标题：马善政楷书 → 霞鹜文楷 → 思源宋体
    static func title(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        if hasBrush { return .custom(brush, size: size, relativeTo: style) }
        return kai(size, relativeTo: style)
    }

    /// 正文：纸本是霞鹜文楷，其余三套和网页一样用系统字。
    static func body(_ look: Look, _ size: CGFloat = 18, weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        look == .paper ? kai(size, relativeTo: style).weight(weight) : .cheinFigure(size, weight: weight, relativeTo: style)
    }

    /// 题里的大字直接按名字取毛笔字体，取之前先登记。
    static func prepare() { _ = hasBrush }

    private static let brush = "MaShanZheng-Regular"
    private static let wenKai = "CYWenKai-Regular"

    private static let hasBrush: Bool = {
        // 文件名由资源那边定，整个目录都登记，再按名字认
        if !installed(brush), let folder = CheinVendorFile.url("story-run/fonts"),
           let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
            for file in files where ["ttf", "otf"].contains(file.pathExtension.lowercased()) {
                _ = CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
            }
        }
        return installed(brush)
    }()

    private static let hasWenKai: Bool = {
        // App 的 UIAppFonts 已登记；CheinHost 只打包了文件，要自己登记
        if !installed(wenKai), let file = Bundle.main.url(forResource: wenKai, withExtension: "ttf") {
            _ = CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
        }
        return installed(wenKai)
    }()

    private static func kai(_ size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        .custom(hasWenKai ? wenKai : "NotoSerifSC-Regular", size: size, relativeTo: style)
    }

    /// 没有这个字体时系统会悄悄给别的，所以要核对名字。
    private static func installed(_ name: String) -> Bool {
        CTFontCopyPostScriptName(CTFontCreateWithName(name as CFString, 12, nil)) as String == name
    }
}
