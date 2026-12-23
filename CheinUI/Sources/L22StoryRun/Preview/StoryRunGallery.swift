// 挂视图：在自己目录写 `extension StoryRunGallery { static var storyParts: [String: StoryRunPart] { ["StoryFrontView": { shot, part in AnyView(…) }] } }`。
// 四个名字各归一组：storyParts、diceParts、questionsParts、baseParts。键写截图编号就只管那一格，写视图名就管用到它的每一格；编号优先。
// 直达某一格：`--page storyrun --state dice-ready --look paper.red`，换宠物接 `+gudu`，减弱动态接 `+still`，最大字号接 `+ax3`（放最后，由 CheinHost 处理）。
#if DEBUG
import CheinDesign
import SRCore
import SRSamples
import SRSkins
import SwiftUI

/// 一块界面怎么摆出来。`PartContext.run` 是这一格的样例；「没开掷骰」没有一局，给的是还没开局的那份，用 `shot.sample` 认。
typealias StoryRunPart = @MainActor (StoryRunShot, PartContext) -> AnyView

/// 默认都是空的；各组在自己目录里用同名的把它盖掉，不用来改这个文件。
protocol StoryRunGalleryParts {}
extension StoryRunGalleryParts {
    static var storyParts: [String: StoryRunPart] { [:] }
    static var diceParts: [String: StoryRunPart] { [:] }
    static var questionsParts: [String: StoryRunPart] { [:] }
    static var baseParts: [String: StoryRunPart] { [:] }
}

public struct StoryRunGallery: View, StoryRunGalleryParts {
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
                                if Self.part(shot) != nil { Image(systemName: "checkmark").accessibilityLabel("已挂上") }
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

    static func part(_ shot: StoryRunShot) -> StoryRunPart? {
        let own: [String: StoryRunPart] = switch shot.owner {
        case .story: storyParts
        case .dice: diceParts
        case .questions: questionsParts
        case .base: baseParts.merging(["base-pets": { AnyView(StoryRunPets(context: $1)) }]) { theirs, _ in theirs }
        }
        return own[shot.id] ?? own[shot.view]
    }
}

/// 一格。还没挂上的只有底色和编号。
private struct StoryRunCell: View {
    let shot: StoryRunShot
    let look: Look, palette: Palette, pet: Pet, still: Bool
    @Environment(\.accessibilityReduceMotion) private var systemStill

    private var context: PartContext {
        PartContext(look: look, palette: palette, pet: pet,
                    run: Samples.run(Samples.all[shot.sample]?.run == nil ? "还没掷开局" : shot.sample, pet: pet),
                    reducedMotion: still || systemStill, send: { _ in })
    }

    var body: some View {
        if let part = StoryRunGallery.part(shot) {
            part(shot, context)
        } else {
            let skin = context.skin
            Color(skin.ground)
                .ignoresSafeArea()
                .overlay { Text(shot.id).font(.chein(.footnote)).foregroundStyle(Color(skin.ink)) }
        }
    }
}

/// 五只排在一起，看脚底齐不齐。每只一个自己的图库：同一个图库只留一只宠物的图。
private struct StoryRunPets: View {
    let context: PartContext

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())]) {
                ForEach(Pet.allCases, id: \.self) { StoryRunPet(pet: $0, still: context.reducedMotion, ink: Color(context.skin.ink)) }
            }
            .padding(16)
        }
        .background(Color(context.skin.ground).ignoresSafeArea())
    }
}

private struct StoryRunPet: View {
    let pet: Pet, still: Bool, ink: Color
    @State private var store = PetSheetStore()
    @State private var act = PetAct.idle
    @State private var since = Date.now

    var body: some View {
        VStack {
            TimelineView(.animation(paused: still)) { time in
                PetPicture(store: store, sheet: PetSheet(pet, act, .small), seconds: time.date.timeIntervalSince(since), reduced: still)
            }
            Text(pet.name).foregroundStyle(ink)
            Picker(pet.name, selection: $act) { ForEach(PetAct.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
        }
        .onChange(of: act) { since = .now }
        .onDisappear { store.leave() }
    }
}
#endif
