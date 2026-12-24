import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 我的状态：五角的图、三条、走过几站和一次答对几题、最近几次变化。
struct StoryStatusCard: View {
    let status: StoryStatusView
    /// 几个数叫什么，作者起过名字的照作者的。
    var names = StoryStatNames()
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1

    var body: some View {
        VStack(spacing: 0) {
            StoryRadar(parts: status.radar, names: names).frame(width: 170, height: 170).padding(.bottom, 6)
            ForEach(status.bars) { row($0) }
            HStack(alignment: .top, spacing: 8) {
                StoryToolsFact(value: "\(status.done)/\(status.all)", name: StoryToolsCopy.walked.text(lang), size: 19, side: 6)
                StoryToolsFact(value: "\(status.first)", name: StoryToolsCopy.firstTry.text(lang), size: 19, side: 6)
            }
            .padding(.top, 12)
            if !status.changes.isEmpty {
                StoryToolsFlow(spacing: 6) {
                    ForEach(Array(status.changes.enumerated()), id: \.offset) { _, text in
                        Text(verbatim: text).font(StorySkin.ui(12.5 * unit, .medium)).foregroundStyle(Color(skin.base.mute)).frame(minHeight: 16 * unit)
                            .padding(.horizontal, 9).padding(.vertical, 5).background(Color(StoryToolsFace.panel), in: RoundedRectangle(cornerRadius: 10))
                    }
                }
                .padding(.top, 10)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func row(_ bar: StoryStatusView.Bar) -> some View {
        let tint = Color(StoryToolsFace.tint(bar.kind)), name = StoryToolsCopy.stat(bar.kind, names).text(lang)
        return HStack(spacing: 10) {
            StoryVitalGlyph(vital: bar.kind).fill(tint).frame(width: 18, height: 18)
            Text(verbatim: name).font(StorySkin.ui(14 * unit, .semibold)).foregroundStyle(skin.ink).lineLimit(1).minimumScaleFactor(0.7).frame(width: 52 * unit, alignment: .leading)
            Capsule().fill(Color(StoryToolsFace.gray(0.22))).frame(height: 8)
                .overlay(alignment: .leading) { GeometryReader { box in Capsule().fill(tint).frame(width: box.size.width * bar.part) } }
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(verbatim: "\(bar.value)").font(StorySkin.ui(15 * unit, .bold).monospacedDigit()).foregroundStyle(skin.ink)
                Text(verbatim: " / \(bar.max)").font(StorySkin.ui(12 * unit, .medium).monospacedDigit()).foregroundStyle(Color(skin.base.mute))
            }
            .frame(minWidth: 50 * unit, alignment: .trailing)
        }
        .frame(minHeight: 38)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: name)).accessibilityValue(Text(verbatim: "\(bar.value) / \(bar.max)"))
    }
}

/// 一格数：上面粗的，下面小字。「我的状态」和「这一趟」共用。
struct StoryToolsFact: View {
    let value: String, name: String, size: CGFloat, side: CGFloat
    @Environment(\.storySkin) private var skin
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    var body: some View {
        VStack(spacing: 0) {
            Text(verbatim: value).font(StorySkin.ui(size * unit, .bold).monospacedDigit()).foregroundStyle(skin.ink).lineLimit(1).minimumScaleFactor(0.6).frame(minHeight: size * 1.2 * unit)
            Text(verbatim: name).font(StorySkin.ui(12 * unit, .medium)).foregroundStyle(Color(skin.base.mute)).multilineTextAlignment(.center).frame(minHeight: 15.6 * unit)
        }
        .padding(.vertical, 10).padding(.horizontal, side).frame(maxWidth: .infinity)
        .background(Color(StoryToolsFace.panel), in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}

/// 五角的图。三圈灰线，一块重点色。
private struct StoryRadar: View {
    let parts: [Double], names: StoryStatNames
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack {
            ForEach([1, 0.66, 0.33], id: \.self) { ring in
                StoryPentagon(parts: Array(repeating: ring, count: 5)).stroke(Color(StoryToolsFace.gray(0.35)), lineWidth: 1)
            }
            StoryPentagon(parts: parts).fill(skin.accent.opacity(0.28))
            StoryPentagon(parts: parts).stroke(skin.accent, style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))
            GeometryReader { box in
                ForEach(Array(StoryStatusView.Axis.allCases.enumerated()), id: \.offset) { i, axis in
                    let at = StoryStatusView.corner(i, 1.22)
                    Text(StoryToolsCopy.axis(axis, names).text(lang)).font(StorySkin.ui(11.9, .semibold)).foregroundStyle(Color(skin.base.mute)).lineLimit(1).fixedSize()
                        .position(x: box.size.width * at.x / 100, y: box.size.height * at.y / 100)
                }
            }
        }
        .accessibilityHidden(true) // 下面三条和两格数念得到
    }
}

private struct StoryPentagon: Shape {
    let parts: [Double]
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.addLines(parts.enumerated().map { i, part in
                let at = StoryStatusView.corner(i, part)
                return CGPoint(x: rect.minX + rect.width * at.x / 100, y: rect.minY + rect.height * at.y / 100)
            })
            p.closeSubpath()
        }
    }
}

/// 设置里的一行：大字、小字、右边的开关。整行都能点。
struct StoryToolsSwitch: View {
    let setting: StoryToolsSetting, action: () -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1

    var body: some View {
        let copy = StoryToolsCopy.setting(setting.kind), isOn = setting.isOn
        Button(action: action) {  // 验收放行 S16：设置里的开关，没有必须做的一步
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(copy.name.text(lang)).font(StorySkin.ui(15 * unit, .medium)).foregroundStyle(skin.ink)
                    Text(copy.note.text(lang)).font(StorySkin.ui(12.5 * unit)).foregroundStyle(Color(skin.base.mute))
                }
                .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                Capsule().fill(Color(isOn ? StoryToolsFace.done : StoryToolsFace.pip)).animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: isOn)
                    .frame(width: 46, height: 28)
                    .overlay(alignment: .leading) {
                        Circle().fill(StoryPaint.light).frame(width: 24, height: 24).shadow(color: .black.opacity(0.25), radius: 3, y: 2)
                            .offset(x: isOn ? 20 : 2).animation(reduceMotion ? nil : .timingCurve(0.3, 1.4, 0.5, 1, duration: 0.25), value: isOn)
                    }
            }
            .padding(.vertical, 14).frame(minHeight: 68).contentShape(Rectangle())
        }
        .buttonStyle(.storyRow)
        .accessibilityElement(children: .combine).accessibilityAddTraits(isOn ? [.isToggle, .isSelected] : .isToggle)
    }
}
