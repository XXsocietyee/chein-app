// 挂视图：在自己组那份（StoryRunStoryParts、StoryRunDiceParts、StoryRunQuestionsParts、StoryRunBaseParts）里按视图真名加一个 case，返回那一块。
// 没有 case 的就是空底和编号。清单在 `checks/shots.json`，App 要的几项在 `StoryRunShots.swift`。
// 直达某一格：`--page storyrun --state dice-ready --look paper.red`，换宠物接 `+gudu`，减弱动态接 `+still`，最大字号接 `+ax3`（放最后，由 CheinHost 处理）。
#if DEBUG
import CheinDesign
import SRCore
import SRSamples
import SRSkins
import SwiftUI

public struct StoryRunGallery: View {
    /// CheinApp 登记页面用：每个截图编号是一个状态。
    public nonisolated static let pages = [CheinPageSpec(id: "storyrun", title: "掷骰一局画廊", states: StoryRunShot.all.map(\.id))]

    /// 从启动参数直达的，不画返回，截图里只有那一块。
    private let direct: Bool
    @State private var shown: StoryRunShot?
    @State private var look: Look
    @State private var palette: Palette
    @State private var pet: Pet
    @State private var still: Bool

    public init(state: String, arguments: [String] = ProcessInfo.processInfo.arguments) {
        let words = state.split(separator: "+").map(String.init)
        let shot = StoryRunShot.all.first { $0.id == words.first }
        let at = arguments.firstIndex(of: "--look").map { $0 + 1 } ?? arguments.endIndex
        let picked = at < arguments.count ? arguments[at].split(separator: ".").map(String.init) : []
        direct = shot != nil
        _shown = State(initialValue: shot)
        _look = State(initialValue: picked.first.flatMap(Look.init) ?? shot?.looks.first ?? .stardust)
        _palette = State(initialValue: picked.dropFirst().first.flatMap(Palette.init) ?? .standard)
        _pet = State(initialValue: words.compactMap(Pet.init).first ?? .peng)
        _still = State(initialValue: words.contains("still") || shot?.still == true)
    }

    public var body: some View {
        if let shown {
            StoryRunCell(shot: shown, look: look, palette: palette, pet: pet, still: still)
                .overlay(alignment: .bottomLeading) {
                    if !direct {
                        Button("返回") { self.shown = nil }
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .padding(.horizontal, 16)
                    }
                }
        } else {
            list
        }
    }

    private var list: some View {
        List {
            Section {
                Picker("主题", selection: $look) { ForEach(Look.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                Picker("配色", selection: $palette) { ForEach(Palette.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                Picker("宠物", selection: $pet) { ForEach(Pet.allCases, id: \.self) { Text($0.name).tag($0) } }
                Toggle("减弱动态", isOn: $still)
            }
            ForEach(StoryRunShot.Owner.allCases, id: \.self) { owner in
                Section(owner.rawValue) {
                    ForEach(StoryRunShot.all.filter { $0.owner == owner }) { shot in
                        Button { show(shot) } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(shot.name)
                                    Text(shot.id).font(.chein(.caption)).foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            .frame(minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    /// 选择题的样子由主题定：选中的主题没有这一格，就换成它有的第一个。
    private func show(_ shot: StoryRunShot) {
        if !shot.looks.contains(look) { look = shot.looks[0] }
        shown = shot
    }

    static func part(_ shot: StoryRunShot, _ context: PartContext) -> AnyView? {
        switch shot.owner {
        case .story: story(shot, context)
        case .dice where shot.id.hasPrefix("pet-"): pets(shot, context)
        case .dice: dice(shot, context)
        case .questions: questions(shot, context)
        case .base: base(shot, context)
        }
    }
}

/// 一格。还没挂上的只有底色和编号。
private struct StoryRunCell: View {
    let shot: StoryRunShot
    let look: Look, palette: Palette, pet: Pet, still: Bool
    @Environment(\.accessibilityReduceMotion) private var systemStill

    /// 「没开掷骰」没有一局，给的是还没开局的那份，要分的用 `shot.sample` 认。
    private var context: PartContext {
        PartContext(look: look, palette: palette, pet: pet,
                    run: Samples.run(Samples.all[shot.sample]?.run == nil ? "还没掷开局" : shot.sample, pet: pet),
                    reducedMotion: still || systemStill, send: { _ in })
    }

    var body: some View {
        let context = context, skin = context.skin
        if let part = StoryRunGallery.part(shot, context) {
            part.petBubbles(look)
        } else {
            Color(skin.ground)
                .ignoresSafeArea()
                .overlay { Text(shot.id).font(.chein(.footnote)).foregroundStyle(Color(skin.ink)) }
        }
    }
}
#endif
