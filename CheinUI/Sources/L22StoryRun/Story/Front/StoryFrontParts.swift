import CheinDesign
import SRCore
import SRStory
import SwiftUI

// 出发画面、章节封面、章节标题共用的小件。颜色只从 storySkin 取。

extension StoryFrontWords {
    var copy: CheinCopy { CheinCopy(zh: zh, en: en) }
    func text(_ lang: CheinLang) -> String { copy.text(lang) }
}

extension StoryFrontCurve {
    func animation(_ seconds: Double) -> Animation { .timingCurve(x1, y1, x2, y2, duration: seconds) }
}

public extension StoryHeadingMove {
    /// A2-a 换章时用这一条：标题从上一章末尾走过来。
    static var animation: Animation { curve.animation(seconds) }
}

extension StorySkin {
    /// 标题字。`size` 已经按系统字号放大过（ScaledMetric）。纸本用主题字体，其余用系统字。
    func title(_ size: CGFloat, weight: Font.Weight) -> Font {
        if look == .paper { return bodyFont.map { .custom($0, fixedSize: size) } ?? .system(size: size, weight: .regular, design: .serif) }  // 验收放行 S10：传进来的字号已经按系统字号放大过
        return .system(size: size, weight: weight)  // 验收放行 S10：传进来的字号已经按系统字号放大过
    }

    /// 画布里手写的字：不跟系统字号，旁白不念它。
    func brush(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        handFont.map { .custom($0, fixedSize: size) } ?? .system(size: size, weight: weight, design: .serif)  // 验收放行 S10：画布里的字，旁白不念
    }
}

/// 出发、接着上次、开始阅读。`primary` 是现在该做的那一个：实底，自己先动一下，五秒没动再动一次。
struct StoryFrontButton: View {
    enum Face { case front, gate }

    let label: String
    let primary: Bool
    var face: Face = .front
    /// 换了值就重新数五秒。
    var touched = 0
    /// 还没轮到它的时候不示范。
    var ready = true
    let action: () -> Void

    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var raised = false

    private struct Cue: Equatable { var touched: Int, on: Bool }

    private var radius: CGFloat {
        guard face == .gate else { return 25 }
        switch skin.look {
        case .paper: return 4
        case .cyber: return 8
        case .stardust, .survival: return 25
        }
    }

    /// 出发画面一律用主题的重点色；封面上星尘和末世用字的颜色（.gate__go）。
    private var fill: Color {
        face == .gate && (skin.look == .stardust || skin.look == .survival) ? skin.ink : skin.accent
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        Button(action: action) {  // 验收放行 S16：自己带示范：raised，节奏在 StoryFrontNudge
            Text(label)
                .font(.chein(.body, weight: primary ? .bold : .semibold))
                .foregroundStyle(primary ? skin.ground : skin.inkSoft)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 26)
                .padding(.vertical, 8)
                .frame(minWidth: face == .gate ? CGFloat(200) : nil, maxWidth: face == .gate ? nil : CGFloat.infinity,
                       minHeight: CGFloat(primary ? StoryFrontLayout.actionHeight : StoryFrontLayout.hit))
                .background { if primary { shape.fill(fill) } }
                // 减弱动态：不动，多一圈边，靠粗细分出来。
                .overlay { if primary && reduceMotion { shape.inset(by: -4).stroke(fill, lineWidth: 2) } }
                .contentShape(shape)
        }
        .buttonStyle(CheinPressStyle(.pill, haptic: false))
        .scaleEffect(raised ? 1.04 : 1)
        .shadow(color: fill.opacity(raised ? 0.45 : 0), radius: 16)
        .task(id: Cue(touched: touched, on: primary && ready && !reduceMotion)) {
            raised = false
            guard primary, ready, !reduceMotion else { return }
            var round = 0
            while !Task.isCancelled {
                guard await pause(StoryFrontNudge.wait(round: round)) else { return }
                withAnimation(.easeInOut(duration: StoryFrontNudge.length / 2)) { raised = true }
                guard await pause(StoryFrontNudge.length / 2) else { return }
                withAnimation(.easeInOut(duration: StoryFrontNudge.length / 2)) { raised = false }
                guard await pause(StoryFrontNudge.length / 2) else { return }
                round += 1
            }
        }
    }

    private func pause(_ seconds: Double) async -> Bool {
        do { try await Task.sleep(for: .seconds(seconds)); return true } catch { return false }
    }
}
