import CheinDesign

enum V4MomentsCopy {
    static let settingsRow = CheinCopy(zh: "高光时刻", en: "Moments")
    static let title = CheinCopy(zh: "高光时刻", en: "Moments")
    static let stamp = CheinCopy(zh: "盖印", en: "Stamp")
    static let finish = CheinCopy(zh: "完赛", en: "Finish")
    static let fog = CheinCopy(zh: "雾散", en: "Fog")
    static let team = CheinCopy(zh: "入队", en: "Team")
    static let play = CheinCopy(zh: "播放", en: "Play")
    static let replay = CheinCopy(zh: "重播", en: "Replay")
    static let skip = CheinCopy(zh: "跳到结尾", en: "Skip to end")
    static let share = CheinCopy(zh: "分享", en: "Share")
    static let stampTitle = CheinCopy(zh: "外滩夜色", en: "The Bund at night")
    static let stampPlace = CheinCopy(zh: "上海 · 漫游护照", en: "Shanghai · Roam Passport")
    static let stampGlyph = CheinCopy(zh: "印", en: "印")
    static let finishTitle = CheinCopy(zh: "湖南路漫游", en: "Hunan Road roam")
    static let km = CheinCopy(zh: "公里", en: "km")
    static let minutes = CheinCopy(zh: "分钟", en: "min")
    static let stamps = CheinCopy(zh: "印章", en: "stamps")
    static let fogTitle = CheinCopy(zh: "人民广场", en: "People's Square")
    static let fogLit = CheinCopy(zh: "已点亮", en: "Lit")
    static let teamTitle = CheinCopy(zh: "夜航小队", en: "Night sail")
    static let teamJoined = CheinCopy(zh: "已加入", en: "Joined")
    static let you = CheinCopy(zh: "我", en: "You")
    static let memberA = CheinCopy(zh: "林", en: "Lin")
    static let memberB = CheinCopy(zh: "陈", en: "Chen")
    static let memberC = CheinCopy(zh: "周", en: "Zhou")

    static func shareBody(lang: CheinLang) -> String {
        lang == .en
            ? "Hunan Road roam · 3.2 km · 42 min · 5 stamps"
            : "湖南路漫游 · 3.2 公里 · 42 分钟 · 5 枚印章"
    }
}
