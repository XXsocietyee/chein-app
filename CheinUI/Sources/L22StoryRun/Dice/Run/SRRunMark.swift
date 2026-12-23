#if canImport(UIKit)
import SwiftUI

/// 故事里段尾那颗小骰子，从等人点到带着总数，一处管完。
struct SRRunMark: View {
    let skin: SRDieSkin, state: SRRunMarkState
    /// 念给读屏听的：这一掷在问什么。
    let ask: String
    let onTap: (_ from: CGRect) -> Void

    var body: some View {
        switch state {
        case .waiting: SRDieMarkButton(skin: skin, ask: ask, onTap: onTap)
        case .away: SRDieMarkButton(skin: skin, ask: ask, isEnabled: false, onTap: onTap)
        case .returning(let mark): SRDieMarkView(skin: skin, state: mark).opacity(0).accessibilityHidden(true)
        case .result(let mark): SRDieMarkView(skin: skin, state: mark)
        }
    }
}
#endif
