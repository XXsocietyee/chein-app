import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 开场的两行大字：一个字一个字从糊到清。放在掷骰那一屏的最上层，自己贴着底。
/// `skipped` 给 true 就直接全在（玩家点了一下）；`leaving` 给 true 就淡掉往下落（骰子出手了）。不吃点按。
public struct StoryOpeningTitle: View {
    private let lines: [String]
    private let skipped: Bool, leaving: Bool

    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var fontSize: CGFloat = 34
    @State private var start = Date.now
    @State private var done = false

    /// `text` 一行一句，用换行分开。空的就什么都不画。
    public init(_ text: String, skipped: Bool = false, leaving: Bool = false) {
        lines = text.split(separator: "\n").map { StoryFrontText.clean(String($0)) }.filter { !$0.isEmpty }
        self.skipped = skipped; self.leaving = leaving
    }

    private var still: Bool { reduceMotion || skipped || done }

    public var body: some View {
        if !lines.isEmpty {
            TimelineView(.animation(minimumInterval: nil, paused: still)) { frame in
                let time = still ? Double.infinity : max(0, frame.date.timeIntervalSince(start))
                VStack(spacing: 0) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { row, line in
                        // 放不下（大字号、英文）就整行一起来，让它自己换行。
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 0) {
                                ForEach(Array(line.enumerated()), id: \.offset) { index, letter in
                                    word(String(letter), StoryOpeningMove.pose(time, line: row, index: index))
                                }
                            }
                            .fixedSize()
                            word(line, StoryOpeningMove.pose(time, line: row, index: 0))
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .opacity(leaving ? 0 : 1)
            .animation(reduceMotion ? nil : .timingCurve(0.25, 0.1, 0.25, 1, duration: StoryOpeningMove.leaveFade), value: leaving)
            .offset(y: leaving && !reduceMotion ? StoryOpeningMove.leaveBy : 0)
            .animation(reduceMotion ? nil : .timingCurve(0.42, 0, 1, 1, duration: StoryOpeningMove.leaveDrop), value: leaving)
            .padding(.horizontal, StoryOpeningMove.side)
            .padding(.bottom, StoryOpeningMove.bottom)
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(lines.joined(separator: " ")))
            .accessibilityHidden(leaving)
            .accessibilityIdentifier("story.opening")
            .onAppear { start = .now }
            .task {
                do { try await Task.sleep(for: .seconds(StoryOpeningMove.end(lines))) } catch { return }
                done = true
            }
        }
    }

    private func word(_ text: String, _ pose: StoryOpeningMove.Pose) -> some View {
        Text(text)
            .font(.system(size: fontSize, weight: .bold))
            .foregroundStyle(skin.ink)
            .frame(minHeight: fontSize * CGFloat(StoryOpeningMove.lineHeight))
            .modifier(StoryOpeningBend(pose: pose, unit: fontSize))
            .blur(radius: pose.blur)
            .opacity(pose.opacity)
    }
}

/// 绕着字的底边中点：先竖着拉，再斜，再上下挪。
private struct StoryOpeningBend: GeometryEffect {
    let pose: StoryOpeningMove.Pose, unit: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        let middle = size.width / 2, foot = size.height, lean = CGFloat(tan(pose.skew * Double.pi / 180))
        let move = CGAffineTransform(translationX: -middle, y: -foot)
            .concatenating(CGAffineTransform(scaleX: 1, y: CGFloat(pose.stretch)))
            .concatenating(CGAffineTransform(a: 1, b: lean, c: 0, d: 1, tx: 0, ty: 0))
            .concatenating(CGAffineTransform(translationX: middle, y: foot + CGFloat(pose.rise) * unit))
        return ProjectionTransform(move)
    }
}
