import CheinDesign
import SRCore
import SRStory
import SwiftUI

#if DEBUG
/// 预览用的占位，不是故事页。
private struct StoryCuePreviewWalk: View {
    let moments: [StorySample.Moment]
    @State private var index = 0
    @Environment(\.storySkin) private var skin

    var body: some View {
        let moment = moments[index]
        let target = StoryCue.current(chapter: moment.chapter, snapshot: moment.snapshot, busy: moment.busy)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(moment.chapter.blocks) { block in
                    line(block)
                        .storyCue(active: target?.points(at: block) ?? false, kind: target?.kind ?? .tap)
                        .storyCueWaiting(StoryCue.phase(chapter: moment.chapter, snapshot: moment.snapshot, busy: moment.busy) == .waiting(stopID: stopID(block)))
                }
                Capsule().fill(skin.ink).frame(width: 60, height: 6)
                    .storyCue(active: target == .nextChapter, kind: .scroll)
            }
            .padding(28)
        }
        .foregroundStyle(skin.ink)
        .background(skin.ground)
        .storyCueHost(covered: false)
        .safeAreaInset(edge: .bottom) {
            Button(moment.id) { index = (index + 1) % moments.count }.frame(minHeight: 44)
        }
    }

    private func stopID(_ block: StoryBlock) -> Int? {
        if case .stop(let stop) = block.kind { stop.id } else { -1 }
    }

    @ViewBuilder private func line(_ block: StoryBlock) -> some View {
        switch block.kind {
        case .text(let text): Text(text).font(skin.body())
        case .image: Rectangle().fill(skin.inkSoft).frame(height: 120)
        case .stop(let stop): Text(stop.name).font(.headline).frame(minHeight: 44)
        case .side(let side): Text(side.name).font(.headline).frame(minHeight: 44)
        case .roll(let roll): Text(String(roll.shown)).font(.headline)
        case .rollEntry: Image(systemName: "dice").frame(width: 44, height: 44)
        }
    }
}

private struct StoryCuePreviewKinds: View {
    @Environment(\.storySkin) private var skin

    var body: some View {
        VStack(spacing: 56) {
            ForEach(StoryCueKind.allCases, id: \.self) { kind in
                RoundedRectangle(cornerRadius: 14).stroke(skin.ink, lineWidth: 1.5)
                    .frame(width: 120, height: 56)
                    .storyCue(active: true, kind: kind)
            }
            Circle().fill(skin.ink).frame(width: 44, height: 44).storyCueWaiting(true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(skin.ground)
    }
}

#Preview("示范 · 四种动作和等待") { StoryCuePreviewKinds() }
#Preview("示范 · 一局走到底") { StoryCuePreviewWalk(moments: StorySample.walk(.won)) }
#Preview("示范 · 没有掷骰") { StoryCuePreviewWalk(moments: StorySample.walk(.noDice, pet: .mian)) }
#Preview("示范 · 浅底") {
    StoryCuePreviewKinds()
        .environment(\.storySkin, StorySkin(look: .paper, pal: .standard, ground: .white, ink: .black,
                                            inkSoft: .black.opacity(0.6), accent: .black, isLight: true))
}
#endif
