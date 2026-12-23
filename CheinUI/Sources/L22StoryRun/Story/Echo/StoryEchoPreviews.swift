import SRCore
import SRStory
import SwiftUI

// 只给预览用的配色和样例；产品里的颜色由 Skins/ 给。

extension StorySkin {
    static func echoPreview(_ look: Look) -> StorySkin {
        let light = look == .paper
        return StorySkin(look: look, pal: .standard, ground: Color(white: light ? 0.95 : 0.05), ink: Color(white: light ? 0.12 : 0.95),
                         inkSoft: Color(white: 0.5), accent: look == .cyber ? .pink : .orange, isLight: light, handFont: "CYWenKai-Regular")
    }
}

#Preview("手写 · 四种材料") {
    let said = StorySaid(text: "把门留着，等她自己来拿", fontSize: 30, dwell: [0, 1, 9, 2, 0, 6])
    ScrollView {
        ForEach(Look.allCases, id: \.self) { look in
            VStack(alignment: .leading, spacing: 22) {
                StoryInkView(said: said, maxSize: 30, cut: false, live: false)
                StoryInkView(said: said, maxSize: 30, cut: true, live: true)
            }
            .padding(28)
            .background(StorySkin.echoPreview(look).ground)
            .environment(\.storySkin, .echoPreview(look))
        }
    }
}

private let echoSaid = StorySaid(text: "在墨点旁边写上「阿禾」", after: "它把纸条看了三遍，然后坐得端端正正。", fontSize: 26, dwell: [0, 4, 9, 1])

private struct StoryEchoPreview: View {
    let look: Look
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                StoryStopMark(stop: StoryStop(id: 2, name: "洇开的两个字", state: .done(.text("渡口"))))
                StoryStopMark(stop: StoryStop(id: 8, name: "天亮以前", state: .done(.said([StorySaid(text: "把门留着，等她自己来拿", after: "你没有锁门。", fontSize: 26, lines: ["把门留着，", "等她自己来拿"])]))))
                StorySideRow(side: StorySide(id: "a", name: "纸条上的规矩", lines: ["纸条是上一任看店的人留的。"]), cued: true) {}
                StorySideRow(side: StorySide(id: "b", name: "纸条上的规矩", lines: [], gift: "你在登记簿上添了一行：已领走。", done: true, answer: .said([echoSaid]))) {}
            }
            .padding(.horizontal, 28).padding(.vertical, 40)
        }
        .background(StorySkin.echoPreview(look).ground)
        .environment(\.storySkin, .echoPreview(look))
    }
}

#Preview("回声与支线 · 星尘") { StoryEchoPreview(look: .stardust) }
#Preview("回声与支线 · 纸本") { StoryEchoPreview(look: .paper) }
#Preview("回声与支线 · 末世") { StoryEchoPreview(look: .survival) }
#Preview("回声与支线 · 城市") { StoryEchoPreview(look: .cyber) }
#Preview("回声与支线 · 最大字号") { StoryEchoPreview(look: .paper).environment(\.dynamicTypeSize, .accessibility5) }
