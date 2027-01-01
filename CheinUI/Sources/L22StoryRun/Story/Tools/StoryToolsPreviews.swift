#if DEBUG
import SRCore
import SRSamples
import SRStory
import SwiftUI

@MainActor enum StoryToolsSample {
    static func read(_ name: String = "背包里有东西", over: Bool = false, pet: Pet = .peng) -> StoryToolsRead {
        let run = Samples.run(name, pet: pet)
        let names = ["失物柜台", "登记簿上的四个人", "阁楼的箱子", "对岸的灯"], answers = ["旧收音机", "少了一个人", "把门留着", nil]
        let stops = names.enumerated().map { i, stop in
            StoryToolsStop(id: i + 1, name: stop, chapterID: "a", done: over || i + 1 < run.road.now, answer: over || i + 1 < run.road.now ? answers[i] : nil,
                           hints: i == 1 ? ["第三行的字是后来添上的"] : [], score: over || i + 1 < run.road.now ? 80 + i * 5 : nil, claimed: i == 0)
        }
        return StoryToolsRead(scope: "preview", topic: "最后一件失物", stops: stops, chapterID: "a", run: run, pet: pet, seconds: 3_720, kilometres: "2.4",
                              ending: over ? "结局 · 她自己来拿" : nil, speaker: "守柜台的人",
                              people: [.init(id: "1", name: "守柜台的人", role: "失物招领处"), .init(id: "2", name: "船长", role: "末班船")],
                              settings: [.init(.motion, isOn: true), .init(.bigText, isOn: false), .init(.music, isOn: false)])
    }
    static var plain: StoryToolsRead {
        var data = read(); data.run = nil
        data.bag = StoryThemeBag(values: [.init(id: "hp", name: "生命值", value: "3", max: "5"), .init(id: "calm", name: "镇定", value: "7")],
                                 items: [StoryThing(source: .theme("lamp"), name: "旧手电", effect: .text("能照亮阁楼"), count: 2, slots: 2, canUse: true)],
                                 pending: [StoryThing(source: .theme("box"), name: "铁皮箱", slots: 3, waiting: true)], used: 2, capacity: 4)
        data.clues = [.init(id: "1", name: "票根", text: "七点一刻，最后一班船", from: "船长")]
        return data
    }
    static func fourLooks(_ kind: StoryToolsKind, _ data: StoryToolsRead) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 12) {
                ForEach(Look.allCases, id: \.self) { look in
                    StoryToolsSheet(kind: kind, data: data).frame(width: 375).environment(\.storySkin, StorySkin(look, look == .paper ? .white : .standard))
                }
            }
        }
    }
}

#Preview("背包") { StoryToolsSample.fourLooks(.bag, StoryToolsSample.read()) }
#Preview("背包 · 没心了") { StoryToolsSample.fourLooks(.bag, StoryToolsSample.read("没心了", pet: .douya)) }
#Preview("背包 · 没有掷骰") { StoryToolsSample.fourLooks(.bag, StoryToolsSample.plain) }
#Preview("本局线索") { StoryToolsSample.fourLooks(.clues, StoryToolsSample.read()) }
#Preview("证据卡 · 没拍过") { StoryToolsSample.fourLooks(.evidence, StoryToolsSample.read()) }
#Preview("提示") { StoryToolsSample.fourLooks(.hints, StoryToolsSample.read("走故事")) }
#Preview("各站奖励") { StoryToolsSample.fourLooks(.rewards, StoryToolsSample.read()) }
#Preview("我的游玩记录") { StoryToolsSample.fourLooks(.record, StoryToolsSample.read()) }
#Preview("这一趟") { StoryToolsSample.fourLooks(.recap, StoryToolsSample.read("圆满", over: true)) }
#Preview("我的状态") { StoryToolsSample.fourLooks(.status, StoryToolsSample.read()) }
#Preview("人物表") { StoryToolsSample.fourLooks(.cast, StoryToolsSample.read()) }
#Preview("设置") { StoryToolsSample.fourLooks(.settings, StoryToolsSample.read()) }
#Preview("最大字号") { StoryToolsSheet(kind: .recap, data: StoryToolsSample.read("遗憾", over: true)).environment(\.dynamicTypeSize, .accessibility5) }
#Preview("断网") {
    HStack { StoryToolsSheet(kind: .bag, data: StoryToolsSample.read(), phase: .failed); StoryToolsSheet(kind: .bag, data: nil, phase: .failed) }
}
#Preview("获得道具") {
    VStack(alignment: .trailing, spacing: 30) {
        StoryItemNotice(item: StoryThing(source: .run(stop: 1), name: "桂花糕", effect: .stat(.sta, 2)), loaded: true) {}
        StoryItemNotice(item: StoryThing(source: .run(stop: 2), name: "旧车票", effect: .keepsake), loaded: false) {}
    }
}
#endif
