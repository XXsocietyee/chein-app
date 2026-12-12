import SwiftUI
import CheinDesign

enum L06People {
    static let me = "me"

    static func name(_ id: String) -> CheinCopy {
        switch id {
        case "me": CheinCopy(zh: "探索者", en: "Explorer")
        case "you": CheinCopy(zh: "阿柚", en: "Ayou")
        case "lin": CheinCopy(zh: "林野", en: "Lin Ye")
        case "bei": CheinCopy(zh: "小北", en: "Xiao Bei")
        case "host": CheinCopy(zh: "群主·老陈", en: "Lao Chen")
        case "mo": CheinCopy(zh: "墨墨", en: "Mo Mo")
        case "hub": CheinCopy(zh: "城瘾Hub", en: "Chein Hub")
        case "sys": CheinCopy(zh: "城瘾小助手", en: "Chein Assistant")
        default: CheinCopy(zh: id, en: id)
        }
    }

    static func letter(_ id: String) -> String {
        switch id {
        case "me": "探"
        case "you": "柚"
        case "lin": "野"
        case "bei": "北"
        case "host": "陈"
        case "mo": "墨"
        case "hub": "城"
        case "sys": "助"
        case "c1": "夜"
        case "c2": "摄"
        case "c3": "圣"
        case "c4": "城"
        default: String(name(id).zh.prefix(1))
        }
    }

    /// Prototype person colors are hex. CheinDesign has no avatar palette, so each id maps to the nearest token.
    static func color(_ id: String) -> Color {
        switch id {
        case "you", "c3": CheinColor.sealInk
        case "lin", "c1": CheinColor.success
        case "bei", "c2", "mo": CheinColor.accent
        case "host": CheinColor.warning
        case "hub", "c4": CheinColor.secondaryFill
        default: CheinColor.surface
        }
    }

    static func level(_ id: String) -> CheinCopy {
        switch id {
        case "you": CheinCopy(zh: "Lv.4 城市摄影师", en: "Lv.4 City Photographer")
        case "lin": CheinCopy(zh: "Lv.3 城市漫游者", en: "Lv.3 City Roamer")
        case "bei": CheinCopy(zh: "Lv.2 城市探索者", en: "Lv.2 City Explorer")
        case "mo": CheinCopy(zh: "Lv.1 城市探索者", en: "Lv.1 City Explorer")
        case "host": CheinCopy(zh: "Lv.6 俱乐部主理人", en: "Lv.6 Club Host")
        case "hub": CheinCopy(zh: "官方账号", en: "Official account")
        default: CheinCopy(zh: "Lv.1 城市探索者", en: "Lv.1 City Explorer")
        }
    }

    static func city(_ id: String) -> CheinCopy {
        id == "bei" ? CheinCopy(zh: "杭州", en: "Hangzhou") : CheinCopy(zh: "上海", en: "Shanghai")
    }

    static func bio(_ id: String) -> CheinCopy {
        switch id {
        case "you": CheinCopy(zh: "用胶片记住每一条街。", en: "Remember every street on film.")
        case "lin": CheinCopy(zh: "今天沿着街区找到了一处新的城市细节。", en: "Found a new city detail along the neighborhood today.")
        case "host": CheinCopy(zh: "外滩夜行俱乐部主理人。", en: "Bund Night Walk Club manager.")
        case "hub": CheinCopy(zh: "城瘾官方。", en: "Chein Official.")
        default: CheinCopy(zh: "这个人很懒，什么都没写", en: "This person is lazy and wrote nothing")
        }
    }

    static func following(_ id: String) -> Int {
        switch id {
        case "you": 88
        case "lin": 23
        case "bei": 5
        case "host": 120
        case "mo": 3
        case "me": 12
        default: 0
        }
    }

    static func fans(_ id: String) -> Int {
        switch id {
        case "you": 412
        case "lin": 57
        case "bei": 9
        case "host": 980
        case "mo": 2
        case "hub": 12000
        case "me": 34
        default: 0
        }
    }

    static let friends = ["you", "lin", "bei", "host", "mo"]
}

struct L06Named: Identifiable {
    let id: String
    let title: CheinCopy
    let detail: CheinCopy
}

enum L06Lists {
    static let clubs: [L06Named] = [
        L06Named(id: "c1", title: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), detail: CheinCopy(zh: "上海 · 26 位成员", en: "Shanghai · 26 members")),
        L06Named(id: "c2", title: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), detail: CheinCopy(zh: "上海 · 58 位成员", en: "Shanghai · 58 members")),
        L06Named(id: "c3", title: CheinCopy(zh: "寻味城市小队", en: "Taste the City squad"), detail: CheinCopy(zh: "上海 · 12 位成员", en: "Shanghai · 12 members"))
    ]

    static let topics: [L06Named] = [
        L06Named(id: "t1", title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), detail: CheinCopy(zh: "5.0 km · 7 个点", en: "5.0 km · 7 points")),
        L06Named(id: "t2", title: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), detail: CheinCopy(zh: "5.5 km · 5 个点", en: "5.5 km · 5 points")),
        L06Named(id: "t3", title: CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"), detail: CheinCopy(zh: "6.0 km · 7 个点", en: "6.0 km · 7 points")),
        L06Named(id: "t4", title: CheinCopy(zh: "反预制人生实验", en: "Anti-prefab Life Experiment"), detail: CheinCopy(zh: "4.5 km · 5 个点", en: "4.5 km · 5 points")),
        L06Named(id: "t5", title: CheinCopy(zh: "中年的一天", en: "A day in midlife"), detail: CheinCopy(zh: "5.0 km · 7 个点", en: "5.0 km · 7 points")),
        L06Named(id: "t6", title: CheinCopy(zh: "城市相机", en: "City Camera"), detail: CheinCopy(zh: "3.0 km · 4 个点", en: "3.0 km · 4 points"))
    ]

    static let activities: [L06Named] = [
        L06Named(id: "a1", title: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), detail: CheinCopy(zh: "今晚 19:30 · 你参加过", en: "Tonight 19:30 · You joined")),
        L06Named(id: "a2", title: CheinCopy(zh: "城市相机漫步", en: "City Camera walk"), detail: CheinCopy(zh: "周六 14:00 · 你参加过", en: "Sat 14:00 · You joined")),
        L06Named(id: "a3", title: CheinCopy(zh: "寻宝猎人", en: "Treasure Hunter"), detail: CheinCopy(zh: "周日 10:00 · 你参加过", en: "Sun 10:00 · You joined"))
    ]

    static let places: [L06Named] = [
        L06Named(id: "here", title: CheinCopy(zh: "我的位置", en: "My location"), detail: CheinCopy(zh: "上海市黄浦区中山东一路 · 精确到 15 米", en: "Zhongshan East 1st Road, Huangpu District, Shanghai · Accurate to 15 m")),
        L06Named(id: "dock", title: CheinCopy(zh: "老码头", en: "Old Dock"), detail: CheinCopy(zh: "上海市黄浦区中山南路 505 号", en: "505 Zhongshan South Road, Huangpu District, Shanghai")),
        L06Named(id: "warehouse", title: CheinCopy(zh: "四行仓库", en: "Four Banks Warehouse"), detail: CheinCopy(zh: "上海市静安区光复路 1 号", en: "1 Guangfu Road, Jing'an District, Shanghai")),
        L06Named(id: "yuyuan", title: CheinCopy(zh: "豫园", en: "Yu Garden"), detail: CheinCopy(zh: "上海市黄浦区福佑路 168 号", en: "168 Fuyou Road, Huangpu District, Shanghai")),
        L06Named(id: "wukang", title: CheinCopy(zh: "武康大楼", en: "Wukang Mansion"), detail: CheinCopy(zh: "上海市徐汇区淮海中路 1850 号", en: "1850 Middle Huaihai Road, Xuhui District, Shanghai"))
    ]

    static let topicTags: [CheinCopy] = [
        CheinCopy(zh: "#外滩夜行", en: "#BundNightWalk"),
        CheinCopy(zh: "#城市漫步", en: "#CityWalk"),
        CheinCopy(zh: "#胶片计划", en: "#FilmProject"),
        CheinCopy(zh: "#街头寻味", en: "#StreetFlavor"),
        CheinCopy(zh: "#圣诞颂歌", en: "#ChristmasCarol"),
        CheinCopy(zh: "#周末去哪儿", en: "#WeekendPlans")
    ]

    static func club(_ id: String) -> L06Named? { clubs.first { $0.id == id } }
    static func topic(_ id: String) -> L06Named? { topics.first { $0.id == id } }

    static let groupColors: [Color] = [
        CheinColor.success, CheinColor.accent, CheinColor.destructive, CheinColor.warning,
        CheinColor.sealInk, CheinColor.textSecondary, CheinColor.secondaryFill
    ]
}

@MainActor
struct L06NewMessages: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var query = ""

    private var people: [(String, CheinCopy, CheinCopy)] {
        state == "empty" ? [] : [
            ("you", CheinCopy(zh: "阿柚", en: "Ayou"), CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club")),
            ("lin", CheinCopy(zh: "林野", en: "Lin Ye"), CheinCopy(zh: "常一起走", en: "Walks with you often")),
            ("host", CheinCopy(zh: "老周", en: "Lao Zhou"), CheinCopy(zh: "外滩夜行俱乐部 · 群主", en: "Bund Night Walk Club · Owner")),
            ("bei", CheinCopy(zh: "小北", en: "Xiao Bei"), CheinCopy(zh: "杭州", en: "Hangzhou"))
        ]
    }

    private var filtered: [(String, CheinCopy, CheinCopy)] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return people }
        return people.filter { person in
            let blob = person.1.text(lang) + person.2.text(lang)
            return blob.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        L06Page(title: CheinCopy(zh: "新消息", en: "New messages")) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L06Search(prompt: CheinCopy(zh: "搜索好友或俱乐部成员", en: "Search friends or club members"), text: $query)
                        .accessibilityLabel(Text(CheinCopy(zh: "搜索联系人", en: "Search contacts").text(lang)))
                    L06Group {
                        L06Line(title: CheinCopy(zh: "新建群聊", en: "New group chat"), chevron: true) {
                            session.go(CheinLink.to("channel-create"))
                        }
                        L06Line(title: CheinCopy(zh: "扫码添加好友", en: "Scan to add friend"), chevron: true) {
                            session.go(CheinLink.to("scan-entry"))
                        }
                    }
                    L06SectionTitle(copy: CheinCopy(zh: "好友", en: "Friends"))
                    if people.isEmpty {
                        L06Status(title: CheinCopy(zh: "还没有好友", en: "No friends yet"), detail: CheinCopy(zh: "在俱乐部里认识新朋友吧", en: "Meet new friends in clubs"))
                    } else {
                        L06Group {
                            ForEach(filtered, id: \.0) { person in
                                Button {
                                    session.go(CheinLink.to("im-chat"), context: ["peer": person.0])
                                } label: {
                                    HStack(spacing: CheinRadius.s) {
                                        L06Avatar(id: person.0)
                                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                            L06Label(person.1, weight: .semibold)
                                            L06Label(person.2, style: .footnote, color: CheinColor.textSecondary)
                                        }
                                        Spacer(minLength: CheinRadius.xs)
                                    }
                                    .padding(.horizontal, CheinSpace.side)
                                    .frame(minHeight: CheinSpace.rowHeight)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text(CheinCopy(zh: "给 \(person.1.zh) 发消息", en: "Message \(person.1.en)").text(lang)))
                            }
                        }
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }
}
