import CheinDesign
import SRCore
import SRSkins
import SRStory
import SwiftUI

/// 第一句后面那张站点列表，尺寸照网页 `.cr`。四套主题都是系统字，纸本也是。
struct StoryPageRoute: View {
    private let marks: [StoryRouteMark], minutes: Int?
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1

    init(stops: [StoryStop], firstStopNumber: Int = 1, minutes: Int? = nil) {
        marks = StoryRouteMark.marks(stops, firstNumber: firstStopNumber); self.minutes = minutes
    }

    var body: some View {
        if let line = StoryFrontText.route(stops: marks.count, minutes: minutes) {
            VStack(alignment: .leading, spacing: 6) {
                Text(line.text(lang))
                    .font(StorySkin.ui(12 * unit, .bold))
                    .tracking(1.92 * unit)
                    .foregroundStyle(quiet)
                    .fixedSize(horizontal: false, vertical: true)
                    // 网页这一行高 12，系统字自己高 14.3。
                    .padding(.vertical, -1.15 * unit)
                    .padding(.bottom, 4)
                ForEach(marks) { row($0) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var quiet: Color { Color(skin.base.mute) }

    private func row(_ mark: StoryRouteMark) -> some View {
        HStack(spacing: 10) {
            Group {
                if mark.state == .done { Image(systemName: "checkmark").font(StorySkin.ui(10 * unit, .heavy)) }
                else { Text(verbatim: "\(mark.number)").font(StorySkin.ui(12 * unit, .heavy)) }
            }
            .foregroundStyle(number(mark.state))
            .frame(minWidth: 22 * unit, minHeight: 22 * unit)
            .background(disc(mark.state), in: Circle())
            Text(mark.name)
                .font(StorySkin.ui(13.5 * unit, .semibold))
                .foregroundStyle(mark.state == .now ? skin.ink : quiet)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken(mark)))
    }

    private func number(_ state: StoryRouteMark.State) -> Color {
        switch state {
        case .ahead: skin.ink
        case .done: skin.ground
        case .now where skin.look == .paper && skin.pal != .standard: StoryPaint.light
        case .now where skin.look == .survival && skin.pal == .white: Color(RGBA(0x1A1008))
        case .now: skin.ground
        }
    }

    private func disc(_ state: StoryRouteMark.State) -> Color {
        switch state {
        case .done: Color(skin.base.accent2)
        case .now: skin.accent
        case .ahead: Color(skin.base.glass)
        }
    }

    private func spoken(_ mark: StoryRouteMark) -> String {
        let state: CheinCopy? = switch mark.state {
        case .done: CheinCopy(zh: "，已完成", en: ", done")
        case .now: CheinCopy(zh: "，现在去这里", en: ", go here now")
        case .ahead: nil
        }
        return CheinCopy(zh: "第 \(mark.number) 站，\(mark.name)", en: "Stop \(mark.number), \(mark.name)").text(lang) + (state?.text(lang) ?? "")
    }
}
