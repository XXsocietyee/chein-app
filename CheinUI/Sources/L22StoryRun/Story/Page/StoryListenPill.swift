import CheinDesign
import SRStory
import SwiftUI

/// 「边走边听」。往下读时收成右下角的小圆，停下来再展开；宠物的话太长时让开。尺寸和曲线照网页 `.walkpill`。
struct StoryListenPill: View {
    let model: StoryPageModel
    let away: Bool
    let action: () -> Void

    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduced
    @ScaledMetric(relativeTo: .subheadline) private var ring = 18.0
    @State private var isHere = false

    var body: some View {
        // 下一章的名字升起来，它就让开（网页 .ec-far）。
        let away = self.away || model.progress > 0.12
        let small = model.isReadingDown, words = CheinCopy(zh: "边走边听", en: "Listen as you walk").text(lang)
        HStack(spacing: 0) {
            if !small { Spacer(minLength: 0) }
            Button(action: action) {  // 验收放行 S11：里面最矮 48，收成小圆也是 48 见方  // 验收放行 S16：听不听都行，不是必须做的一步
                HStack(spacing: small ? 0 : 9) {
                    Circle().strokeBorder(lineWidth: 2.5).overlay { Circle().padding(5.5) }.frame(width: ring, height: ring)
                    if !small { Text(words).font(.chein(.subhead, weight: .bold)).lineLimit(1).fixedSize().transition(.opacity) }
                }
                .foregroundStyle(skin.ground)
                .padding(.leading, small ? 15 : 16)
                .padding(.trailing, small ? 15 : 20)
                .frame(minHeight: 48)
                .background(skin.ink, in: Capsule())
                .shadow(color: .black.opacity(small ? 0.3 : 0.35), radius: small ? 9 : 15, y: small ? 6 : 10)
            }
            .buttonStyle(.storyPress)
            .accessibilityLabel(words)
            if !small { Spacer(minLength: 0) }
        }
        .frame(maxWidth: .infinity, alignment: small ? .trailing : .center)
        .padding(.trailing, small ? 22 : 0)
        .padding(.bottom, 26)
        .offset(y: isHere || reduced ? 0 : 80)
        .opacity(isHere && !away ? 1 : 0)
        .allowsHitTesting(isHere && !away)
        .accessibilityHidden(away)
        .animation(reduced ? .easeInOut(duration: 0.2) : .timingCurve(0.3, 1.25, 0.4, 1, duration: 0.55), value: small)
        .animation(.easeInOut(duration: 0.25), value: away)
        .task {
            guard !isHere, (try? await Task.sleep(for: .milliseconds(reduced ? 0 : 3200))) != nil else { return }
            withAnimation(reduced ? .easeInOut(duration: 0.2) : .timingCurve(0.2, 0.9, 0.25, 1.1, duration: 0.7)) { isHere = true }
        }
    }
}
