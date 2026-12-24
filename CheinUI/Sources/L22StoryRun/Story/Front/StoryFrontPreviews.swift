#if DEBUG
import CheinDesign
import SRCore
import SRStory
import SwiftUI

@MainActor private enum Sample {
    static let topic = "最后一件失物"
    static let chapter = StoryChapter(id: "2", number: 2, name: "簿子上的名字", blocks: [
        StoryBlock(id: "a", kind: .stop(StoryStop(id: 3, name: "登记簿上的四个人", state: .done(.none)))),
        StoryBlock(id: "b", kind: .stop(StoryStop(id: 4, name: "阁楼的箱子", state: .open))),
        StoryBlock(id: "c", kind: .stop(StoryStop(id: 5, name: "十一年", state: .locked("")))),
    ])

    static func front(_ look: Look, resume: Bool = false) -> some View {
        StoryFrontView(title: topic, subtitle: "失物招领处今晚关门，还剩一盘没人领的带子", kicker: "出发前 · 午后 · 白塔渡口", cover: nil,
                       facts: [StoryFact(.minutes, 8), StoryFact(.kilometers, 0.6), StoryFact(.stops, 8), StoryFact(.year, 1987)], canResume: resume,
                       firstStop: StoryFirstStop(name: "没有签的那一件", address: "白塔渡口"), pet: .douya, greeting: CheinCopy(zh: "我叫{pet}。路我熟，就是偶尔会走丢。", en: "I'm {pet}. I know the way. Mostly."), onStart: {}, onResume: {})
            .environment(\.storySkin, StorySkin(look)).petBubbles(look)
    }

    static func gate(_ look: Look) -> some View {
        StoryChapterGate(chapter: chapter, stopCount: 3, images: [], topicTitle: topic, summary: "她来问过一次。", onOpen: {})
            .environment(\.storySkin, StorySkin(look))
    }

    static func heading(_ look: Look) -> some View {
        StoryChapterHeading(chapter: chapter, topicTitle: topic, firstStopNumber: 4, minutes: 9)
            .padding(28)
            .background(StorySkin(look).ground)
            .environment(\.storySkin, StorySkin(look))
    }
}

#Preview("出发 星尘") { Sample.front(.stardust) }
#Preview("出发 纸本") { Sample.front(.paper) }
#Preview("出发 末世") { Sample.front(.survival) }
#Preview("出发 城市") { Sample.front(.cyber) }
#Preview("出发 接着上次") { Sample.front(.stardust, resume: true) }
#Preview("出发 最大字号") { Sample.front(.paper, resume: true).dynamicTypeSize(.accessibility5) }
#Preview("出发 缺数据") {
    StoryFrontView(title: Sample.topic, subtitle: "", kicker: "", cover: nil, facts: [StoryFact(.minutes, 0)], canResume: false, onStart: {}, onResume: {})
}
#Preview("封面 星尘") { Sample.gate(.stardust) }
#Preview("封面 纸本") { Sample.gate(.paper) }
#Preview("封面 末世") { Sample.gate(.survival) }
#Preview("封面 城市") { Sample.gate(.cyber) }
#Preview("封面 最大字号") { Sample.gate(.cyber).dynamicTypeSize(.accessibility5) }
#Preview("宠物说两句") {
    StoryGreetCard(pet: .douya, words: CheinCopy(zh: "我叫{pet}。路我熟，就是偶尔会走丢。", en: "I'm {pet}. I know the way. Mostly."), onStart: {}, onClose: {})
        .background(StorySkin(.stardust).ground).petBubbles(.stardust)
}
#Preview("开场大字") { StoryOpeningTitle("跟我摇骰子\n决定你的点数").frame(maxHeight: .infinity, alignment: .bottom).background(StorySkin(.stardust).ground) }
#Preview("开场大字 最大字号") { StoryOpeningTitle("跟我摇骰子\n决定你的点数").dynamicTypeSize(.accessibility5) }
#Preview("标题") { ScrollView { VStack(spacing: 0) { ForEach(Look.allCases, id: \.self) { Sample.heading($0) } } } }
#Preview("路线") { StoryChapterRoute(chapter: Sample.chapter, firstStopNumber: 4, minutes: 9).padding(28).background(StorySkin(.stardust).ground) }
#Preview("英文") { Sample.gate(.paper).environment(\.cheinLang, .en) }
#endif
