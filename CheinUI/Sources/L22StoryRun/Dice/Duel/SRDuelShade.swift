import SwiftUI

/// 末世那几格天色亮，字背后压一层暗。压多少在 `SRDuelInk` 里，不用压的是 0。
private struct SRDuelShade: View {
    let from: Double, to: Double
    /// 过渡多长，后面一直是 to；nil 就铺满整段。
    var fade: CGFloat?

    var body: some View {
        if from + to > 0 {
            GeometryReader { g in
                LinearGradient(stops: [.init(color: Self.ink.opacity(from), location: 0), .init(color: Self.ink.opacity(to), location: fade.map { min(1, $0 / max(1, g.size.height)) } ?? 1)], startPoint: .top, endPoint: .bottom)
            }
            .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
    static let ink = Color(red: 8.0 / 255, green: 14.0 / 255, blue: 24.0 / 255)
}

extension View {
    /// 顶栏那一行后面：从上面 60 点到下面 14 点，越往下越淡，横着铺满。side 是这一行离屏幕边多远。
    func duelTopShade(_ ink: SRDuelInk, side: CGFloat) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .background {
                // 刘海高的手机上这一行更低，60 点够不到屏幕顶：上面再接一截一样暗的
                VStack(spacing: 0) {
                    SRDuelShade(from: ink.top, to: ink.top).frame(height: 60)
                    SRDuelShade(from: ink.top, to: 0)
                }
                .padding(EdgeInsets(top: -120, leading: -side, bottom: -14, trailing: -side))
            }
    }
    /// 下面那几行字后面：从上面 90 点开始压，一直压过屏幕底。这几行离屏幕边 24 点。
    func duelLowShade(_ ink: SRDuelInk) -> some View {
        background { SRDuelShade(from: 0, to: ink.low, fade: 90).padding(EdgeInsets(top: -90, leading: -24, bottom: -140, trailing: -24)) }
    }
    /// 顶栏题目的字影，三层，只有压了顶的那几格有。
    @ViewBuilder func duelTitleShadow(_ ink: SRDuelInk) -> some View {
        if ink.top > 0 {
            let c = Color(red: 6.0 / 255, green: 12.0 / 255, blue: 22.0 / 255)
            shadow(color: c.opacity(0.85), radius: 1, y: 1).shadow(color: c.opacity(0.75), radius: 5).shadow(color: c.opacity(0.5), radius: 12)
        } else { self }
    }
}
