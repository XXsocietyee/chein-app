import CheinDesign

public struct L05Tree: Sendable, Equatable {
    public let name: CheinCopy
    public let address: CheinCopy
    public let paid: Bool

    public init(name: CheinCopy, address: CheinCopy, paid: Bool) {
        self.name = name
        self.address = address
        self.paid = paid
    }
}

public struct L05Route: Sendable, Equatable {
    public let name: CheinCopy
    public let kilometers: String
    public let minutes: Int
    /// Minutes of story; 0 when the catalogue names none (the line is then left out).
    public let story: Int
    public let rests: Int
    public let from: CheinCopy
    public let fit: CheinCopy
    public let paid: [CheinCopy]
    /// Places in the city's `trees`, in walking order.
    public let stops: [Int]
    /// The route's published topic (plain digits). Nil: not published, or a sample.
    public let topicID: String?

    public init(name: CheinCopy, kilometers: String, minutes: Int, story: Int, rests: Int, from: CheinCopy, fit: CheinCopy,
                paid: [CheinCopy], stops: [Int], topicID: String? = nil) {
        self.name = name
        self.kilometers = kilometers
        self.minutes = minutes
        self.story = story
        self.rests = rests
        self.from = from
        self.fit = fit
        self.paid = paid
        self.stops = stops
        self.topicID = topicID
    }
}

public struct L05City: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: CheinCopy
    public let blurb: CheinCopy
    public let best: CheinCopy
    public let trees: [L05Tree]
    public let routes: [L05Route]

    public init(id: String, name: CheinCopy, blurb: CheinCopy, best: CheinCopy, trees: [L05Tree], routes: [L05Route]) {
        self.id = id
        self.name = name
        self.blurb = blurb
        self.best = best
        self.trees = trees
        self.routes = routes
    }
}

enum L05Xmas {
    static let cities: [L05City] = [
        L05City(
            id: "sh",
            name: CheinCopy(zh: "上海", en: "Shanghai"),
            blurb: CheinCopy(zh: "外滩源一小圈：半岛大堂树、德式市集巨树、宝格丽节日树", en: "Rockbund mini loop: Peninsula lobby tree, German market giant tree, Bulgari holiday tree"),
            best: CheinCopy(zh: "16:00 出发，蓝调时刻亮灯", en: "Leave at 16:00; lights come on at blue hour"),
            trees: [
                L05Tree(name: CheinCopy(zh: "静安嘉里中心", en: "Jing An Kerry Centre"), address: CheinCopy(zh: "静安区南京西路1515号", en: "1515 West Nanjing Road, Jing'an District"), paid: false),
                L05Tree(name: CheinCopy(zh: "外滩源", en: "Rockbund"), address: CheinCopy(zh: "黄浦区圆明园路（北京东路至南苏州路）", en: "Yuanmingyuan Road, Huangpu District (Beijing East Road to South Suzhou Road)"), paid: true),
                L05Tree(name: CheinCopy(zh: "半岛酒店", en: "The Peninsula Hotel"), address: CheinCopy(zh: "黄浦区中山东一路32号", en: "32 Zhongshan East 1st Road, Huangpu District"), paid: false),
                L05Tree(name: CheinCopy(zh: "浦东嘉里城", en: "Kerry Parkside, Pudong"), address: CheinCopy(zh: "浦东新区芳甸路1155号", en: "1155 Fangdian Road, Pudong New Area"), paid: false),
                L05Tree(name: CheinCopy(zh: "宝格丽酒店", en: "Bulgari Hotel"), address: CheinCopy(zh: "静安区北苏州路470号（河南北路33号）", en: "470 North Suzhou Road, Jing'an District (33 North Henan Road)"), paid: false),
                L05Tree(name: CheinCopy(zh: "上海万象城", en: "Shanghai MixC"), address: CheinCopy(zh: "闵行区吴中路1599号", en: "1599 Wuzhong Road, Minhang District"), paid: false),
                L05Tree(name: CheinCopy(zh: "迪士尼小镇", en: "Disney Town"), address: CheinCopy(zh: "浦东新区 上海迪士尼度假区 迪士尼小镇", en: "Disney Town, Shanghai Disney Resort, Pudong New Area"), paid: false),
                L05Tree(name: CheinCopy(zh: "蟠龙天地", en: "Panlong Tiandi"), address: CheinCopy(zh: "青浦区蟠鼎路123弄", en: "123 Panding Road, Qingpu District"), paid: false),
                L05Tree(name: CheinCopy(zh: "凯宾斯基", en: "Kempinski"), address: CheinCopy(zh: "浦东新区陆家嘴环路1288号", en: "1288 Lujiazui Ring Road, Pudong New Area"), paid: false),
            ],
            routes: [
                L05Route(
                    name: CheinCopy(zh: "北外滩到外滩源 · 江边市集", en: "North Bund to Rockbund · Riverside market"),
                    kilometers: "1.3",
                    minutes: 36,
                    story: 165,
                    rests: 3,
                    from: CheinCopy(zh: "上海半岛酒店大堂", en: "The Peninsula Shanghai lobby"),
                    fit: CheinCopy(zh: "路最短 · 适合带老人小孩", en: "Shortest route · Good for seniors and kids"),
                    paid: [CheinCopy(zh: "外滩源 预售30—38元，现场40—48元", en: "Rockbund presale ¥30–38, on site ¥40–48")],
                    stops: [2, 1, 4]
                ),
            ]
        ),
        L05City(
            id: "hk",
            name: CheinCopy(zh: "香港", en: "Hong Kong"),
            blurb: CheinCopy(zh: "中环、湾仔铜锣湾、西九到尖沙咀，维港两岸一路收集大树", en: "Central, Wan Chai, Causeway Bay, West Kowloon to Tsim Sha Tsui: collect big trees along both sides of Victoria Harbour"),
            best: CheinCopy(zh: "17:00 出发，18:00 亮灯后看光影秀", en: "Leave at 17:00; light show after 18:00"),
            trees: [
                L05Tree(name: CheinCopy(zh: "皇后像广场", en: "Statue Square"), address: CheinCopy(zh: "中环遮打道皇后像广场", en: "Statue Square, Chater Road, Central"), paid: false),
                L05Tree(name: CheinCopy(zh: "中环街市", en: "Central Market"), address: CheinCopy(zh: "中环皇后大道中93号", en: "93 Queen's Road Central, Central"), paid: false),
                L05Tree(name: CheinCopy(zh: "大馆", en: "Tai Kwun"), address: CheinCopy(zh: "中环荷李活道10号", en: "10 Hollywood Road, Central"), paid: false),
                L05Tree(name: CheinCopy(zh: "利东街", en: "Lee Tung Avenue"), address: CheinCopy(zh: "湾仔利东街", en: "Lee Tung Avenue, Wan Chai"), paid: false),
                L05Tree(name: CheinCopy(zh: "时代广场", en: "Times Square"), address: CheinCopy(zh: "铜锣湾勿地臣街1号", en: "1 Wuchen Street, Causeway Bay"), paid: false),
                L05Tree(name: CheinCopy(zh: "西九艺术公园", en: "West Kowloon Art Park"), address: CheinCopy(zh: "西九文化区博物馆道18号", en: "18 Museum Drive, West Kowloon Cultural District"), paid: false),
                L05Tree(name: CheinCopy(zh: "中港城", en: "Zhonggang City"), address: CheinCopy(zh: "尖沙咀广东道33号", en: "33 Canton Road, Tsim Sha Tsui"), paid: false),
                L05Tree(name: CheinCopy(zh: "海港城", en: "Harbour City"), address: CheinCopy(zh: "尖沙咀广东道海运大厦外", en: "Outside Ocean Terminal, Canton Road, Tsim Sha Tsui"), paid: false),
                L05Tree(name: CheinCopy(zh: "半岛酒店", en: "The Peninsula Hotel"), address: CheinCopy(zh: "尖沙咀梳士巴利道22号", en: "22 Salisbury Road, Tsim Sha Tsui"), paid: false),
                L05Tree(name: CheinCopy(zh: "K11购物艺术馆", en: "K11 Art Mall"), address: CheinCopy(zh: "尖沙咀河内道18号K11购物艺术馆地下Piaz…", en: "G/F Piaz…, K11 Musea, 18 Hanoi Road, Tsim Sha Tsui"), paid: false),
                L05Tree(name: CheinCopy(zh: "美丽华广场", en: "Mira Place"), address: CheinCopy(zh: "尖沙咀弥敦道132号", en: "132 Nathan Road, Tsim Sha Tsui"), paid: false),
                L05Tree(name: CheinCopy(zh: "尖东百周年花园", en: "Tsim Sha Tsui East Centenary Garden"), address: CheinCopy(zh: "尖沙咀东部麽地道", en: "Mody Road, Tsim Sha Tsui East"), paid: false),
                L05Tree(name: CheinCopy(zh: "合和商场", en: "Hopewell Mall"), address: CheinCopy(zh: "湾仔皇后大道东183号 3楼中庭", en: "3/F Atrium, 183 Queen’s Road East, Wan Chai"), paid: false),
                L05Tree(name: CheinCopy(zh: "希慎广场", en: "Hysan Place"), address: CheinCopy(zh: "铜锣湾轩尼诗道500号", en: "500 Hennessy Road, Causeway Bay"), paid: false),
                L05Tree(name: CheinCopy(zh: "荃新天地", en: "Citywalk"), address: CheinCopy(zh: "荃湾大河道1号荃新天地", en: "Citywalk, 1 Tai Ho Road, Tsuen Wan"), paid: false),
                L05Tree(name: CheinCopy(zh: "启德AIRSIDE", en: "Kai Tak AIRSIDE"), address: CheinCopy(zh: "九龙城启德协调道2号AIRSIDE", en: "AIRSIDE, 2 Kai Tak Concord Road, Kowloon"), paid: false),
                L05Tree(name: CheinCopy(zh: "奥海城", en: "Olympian City"), address: CheinCopy(zh: "大角咀海庭道18号奥海城二期", en: "Phase II, Olympian City, 18 Hoi Ting Road, Tai Kok Tsui"), paid: false),
                L05Tree(name: CheinCopy(zh: "MegaBox", en: "MegaBox"), address: CheinCopy(zh: "九龙湾宏照道38号MegaBox", en: "MegaBox, 38 Wang Chiu Road, Kowloon Bay"), paid: false),
            ],
            routes: [
                L05Route(
                    name: CheinCopy(zh: "中环 · 广场与老建筑", en: "Central · Square and old buildings"),
                    kilometers: "1.1",
                    minutes: 34,
                    story: 165,
                    rests: 3,
                    from: CheinCopy(zh: "皇后像广场花园", en: "Statue Square Garden"),
                    fit: CheinCopy(zh: "路最短 · 适合带老人小孩", en: "Shortest route · Good for seniors and kids"),
                    paid: [],
                    stops: [0, 1, 2]
                ),
                L05Route(
                    name: CheinCopy(zh: "湾仔到铜锣湾 · 利东街到希慎", en: "Wan Chai to Causeway Bay · Lee Tung Avenue to Hysan"),
                    kilometers: "1.7",
                    minutes: 48,
                    story: 165,
                    rests: 4,
                    from: CheinCopy(zh: "合和商场3楼中庭", en: "Hopewell Mall 3F atrium"),
                    fit: CheinCopy(zh: "室内多 · 好歇脚", en: "Mostly indoor · Good for resting"),
                    paid: [],
                    stops: [12, 3, 4, 13]
                ),
                L05Route(
                    name: CheinCopy(zh: "西九到尖沙咀 · 海滨树线", en: "West Kowloon to Tsim Sha Tsui · waterfront tree line"),
                    kilometers: "2.9",
                    minutes: 59,
                    story: 165,
                    rests: 2,
                    from: CheinCopy(zh: "西九文化区艺术公园", en: "West Kowloon Cultural District Art Park"),
                    fit: CheinCopy(zh: "边逛边走", en: "Stroll and wander"),
                    paid: [],
                    stops: [5, 6, 7]
                ),
                L05Route(
                    name: CheinCopy(zh: "尖沙咀 · 酒店与尖东星光", en: "Tsim Sha Tsui · Hotels and TST East starlight"),
                    kilometers: "1.8",
                    minutes: 49,
                    story: 165,
                    rests: 2,
                    from: CheinCopy(zh: "香港半岛酒店", en: "The Peninsula Hong Kong"),
                    fit: CheinCopy(zh: "边逛边走", en: "Stroll and wander"),
                    paid: [],
                    stops: [8, 9, 10, 11]
                ),
            ]
        ),
        L05City(
            id: "mo",
            name: CheinCopy(zh: "澳门", en: "Macau"),
            blurb: CheinCopy(zh: "议事亭前地的方块童话树，路氹度假村一路比巨树", en: "The block fairy-tale tree at Senado Square, then giant trees along the Cotai resorts"),
            best: CheinCopy(zh: "17:00 出发，前地亮灯后转路氹", en: "Leave at 17:00; after the square lights up, head on to Cotai"),
            trees: [
                L05Tree(name: CheinCopy(zh: "议事亭前地", en: "Senado Square"), address: CheinCopy(zh: "澳门议事亭前地", en: "Senado Square, Macau"), paid: false),
                L05Tree(name: CheinCopy(zh: "塔石广场", en: "Tashi Square"), address: CheinCopy(zh: "澳门塔石广场", en: "Tap Seac Square, Macau"), paid: false),
                L05Tree(name: CheinCopy(zh: "澳门银河", en: "Galaxy Macau"), address: CheinCopy(zh: "路氹城澳门银河", en: "Galaxy Macau, Cotai"), paid: false),
                L05Tree(name: CheinCopy(zh: "威尼斯人", en: "The Venetian"), address: CheinCopy(zh: "路氹金光大道威尼斯人", en: "Cotai Strip, The Venetian"), paid: false),
                L05Tree(name: CheinCopy(zh: "巴黎人", en: "The Parisian"), address: CheinCopy(zh: "路氹金光大道巴黎人", en: "Cotai Strip, The Parisian"), paid: false),
                L05Tree(name: CheinCopy(zh: "新濠天地", en: "City of Dreams"), address: CheinCopy(zh: "路氹连贯公路新濠天地", en: "Cotai Causeway, City of Dreams"), paid: false),
                L05Tree(name: CheinCopy(zh: "美狮美高梅", en: "MGM Cotai"), address: CheinCopy(zh: "路氹体育馆大马路美狮美高梅", en: "Cotai Stadium Avenue, MGM Cotai"), paid: false),
                L05Tree(name: CheinCopy(zh: "新濠影汇", en: "Studio City"), address: CheinCopy(zh: "路氹连贯公路新濠影汇", en: "Cotai Causeway, Studio City"), paid: false),
                L05Tree(name: CheinCopy(zh: "银河时尚汇", en: "Fashion Walk"), address: CheinCopy(zh: "路氹城澳门银河时尚汇", en: "Fashion Walk at Galaxy Macau, Cotai"), paid: false),
                L05Tree(name: CheinCopy(zh: "雅辰酒店", en: "Yachen Hotel"), address: CheinCopy(zh: "新口岸友谊大马路956-1110号", en: "956-1110 Youyi Avenue, Xinkou"), paid: false),
                L05Tree(name: CheinCopy(zh: "葡京人H853", en: "Lisboeta H853"), address: CheinCopy(zh: "路氹溜冰路葡京人H853", en: "Cotai Skating Rink Road, Lisboa Palace H853"), paid: false),
            ],
            routes: [
                L05Route(
                    name: CheinCopy(zh: "路氹西 · 度假村巨树线", en: "West Cotai · Resort giant tree line"),
                    kilometers: "3.5",
                    minutes: 80,
                    story: 166,
                    rests: 5,
                    from: CheinCopy(zh: "银河时尚汇中央大道", en: "Fashion Walk Central Avenue"),
                    fit: CheinCopy(zh: "室内多 · 好歇脚", en: "Mostly indoor · Good for resting"),
                    paid: [],
                    stops: [8, 2, 7, 4, 3]
                ),
                L05Route(
                    name: CheinCopy(zh: "路氹东 · 金树与复古树", en: "East Cotai · Golden and retro trees"),
                    kilometers: "1.6",
                    minutes: 41,
                    story: 165,
                    rests: 3,
                    from: CheinCopy(zh: "新濠天地大堂", en: "City of Dreams lobby"),
                    fit: CheinCopy(zh: "路最短 · 适合带老人小孩", en: "Shortest route · Good for seniors and kids"),
                    paid: [],
                    stops: [5, 6, 10]
                ),
                L05Route(
                    name: CheinCopy(zh: "澳门半岛 · 前地到新口岸", en: "Macau Peninsula · Squares to the New Port Area"),
                    kilometers: "2.4",
                    minutes: 52,
                    story: 165,
                    rests: 2,
                    from: CheinCopy(zh: "议事亭前地", en: "Senado Square"),
                    fit: CheinCopy(zh: "室内多 · 好歇脚", en: "Mostly indoor · Good for resting"),
                    paid: [],
                    stops: [0, 1, 9]
                ),
            ]
        ),
        L05City(
            id: "bj",
            name: CheinCopy(zh: "北京", en: "Beijing"),
            blurb: CheinCopy(zh: "三里屯礼盒楼到亮马河边的蓝杉", en: "From the Sanlitun gift-box building to the blue spruce by Liangma River"),
            best: CheinCopy(zh: "16:30 出发，17:30 老建筑亮灯", en: "Leave at 16:30; the old buildings light up at 17:30"),
            trees: [
                L05Tree(name: CheinCopy(zh: "王府半岛", en: "The Peninsula Beijing"), address: CheinCopy(zh: "东城区金鱼胡同8号", en: "8 Jinyu Hutong, Dongcheng District"), paid: false),
                L05Tree(name: CheinCopy(zh: "三里屯太古里", en: "Sanlitun Taikoo Li"), address: CheinCopy(zh: "朝阳区三里屯路19号北区", en: "North Area, 19 Sanlitun Road, Chaoyang District"), paid: false),
                L05Tree(name: CheinCopy(zh: "宝格丽酒店", en: "Bulgari Hotel"), address: CheinCopy(zh: "朝阳区新源南路8号院（亮马河畔）", en: "8 Xinyuan South Road (Liangma River), Chaoyang District"), paid: false),
                L05Tree(name: CheinCopy(zh: "环球影城", en: "Universal Studios"), address: CheinCopy(zh: "通州区北京环球度假区", en: "Universal Beijing Resort, Tongzhou District"), paid: true),
                L05Tree(name: CheinCopy(zh: "丽泽天街", en: "Lize Tianjie"), address: CheinCopy(zh: "丰台区丽泽商务区（地铁丽泽商务区站上盖）", en: "Lize Business District, Fengtai District (above Lize Business District metro station)"), paid: false),
                L05Tree(name: CheinCopy(zh: "丽思卡尔顿", en: "The Ritz-Carlton"), address: CheinCopy(zh: "朝阳区建国路华贸中心（丽思路）", en: "China Central Place (Ritz Road), Jianguo Road, Chaoyang District"), paid: false),
                L05Tree(name: CheinCopy(zh: "三里屯南区", en: "Sanlitun South"), address: CheinCopy(zh: "朝阳区三里屯路19号 太古里南区", en: "South Area, Taikoo Li, 19 Sanlitun Road, Chaoyang District"), paid: false),
            ],
            routes: [
                L05Route(
                    name: CheinCopy(zh: "三里屯到亮马河 · 礼盒与蓝杉", en: "Sanlitun to Liangma River · Gift boxes and blue spruce"),
                    kilometers: "1.8",
                    minutes: 44,
                    story: 165,
                    rests: 2,
                    from: CheinCopy(zh: "三里屯太古里南区", en: "Sanlitun Taikoo Li South"),
                    fit: CheinCopy(zh: "路最短 · 适合带老人小孩", en: "Shortest route · Good for seniors and kids"),
                    paid: [],
                    stops: [6, 1, 2]
                ),
            ]
        ),
        L05City(
            id: "sz",
            name: CheinCopy(zh: "深圳", en: "Shenzhen"),
            blurb: CheinCopy(zh: "福田屋顶花火树，宝安星光街大树", en: "Futian rooftop fireworks tree, Bao’an Starlight Street big tree"),
            best: CheinCopy(zh: "17:00 出发，天黑亮灯后逛", en: "Leave at 17:00; wander once it is dark and lit"),
            trees: [
                L05Tree(name: CheinCopy(zh: "深圳湾万象城", en: "Shenzhen Bay MixC"), address: CheinCopy(zh: "南山区科苑南路2888号", en: "2888 South Keyuan Road, Nanshan District"), paid: false),
                L05Tree(name: CheinCopy(zh: "火玺·园", en: "Huoxi Garden"), address: CheinCopy(zh: "南山区创业路1777号海信南方大厦1层", en: "1/F, Hisense Southern Tower, 1777 Chuangye Road, Nanshan District"), paid: true),
                L05Tree(name: CheinCopy(zh: "星河COCO Park", en: "Xinghe COCO Park"), address: CheinCopy(zh: "福田区福华三路268号", en: "268 Fuhua 3rd Road, Futian District"), paid: false),
                L05Tree(name: CheinCopy(zh: "前海壹方城", en: "Qianhai Yifang City"), address: CheinCopy(zh: "宝安区新湖路99号", en: "99 Xinhu Road, Bao'an District"), paid: false),
                L05Tree(name: CheinCopy(zh: "K11 ECOAST", en: "K11 ECOAST"), address: CheinCopy(zh: "南山区蛇口太子湾", en: "Prince Bay, Shekou, Nanshan District"), paid: false),
                L05Tree(name: CheinCopy(zh: "卓悦中心", en: "Zhuoyue Center"), address: CheinCopy(zh: "福田区深南大道2005号", en: "2005 Shennan Avenue, Futian District"), paid: false),
                L05Tree(name: CheinCopy(zh: "宝安大仟里", en: "Bao'an Daqianli"), address: CheinCopy(zh: "宝安区海城路3号", en: "3 Haicheng Road, Bao'an District"), paid: false),
            ],
            routes: [
                L05Route(
                    name: CheinCopy(zh: "福田CBD · 屋顶花火", en: "Futian CBD · rooftop fireworks"),
                    kilometers: "1.5",
                    minutes: 33,
                    story: 165,
                    rests: 1,
                    from: CheinCopy(zh: "福田星河COCO Park天台", en: "Futian Galaxy COCO Park rooftop"),
                    fit: CheinCopy(zh: "路最短 · 适合带老人小孩", en: "Shortest route · Good for seniors and kids"),
                    paid: [],
                    stops: [2, 5]
                ),
                L05Route(
                    name: CheinCopy(zh: "宝安 · 星光街到星愿树", en: "Bao'an · Starlight Street to the Wishing Tree"),
                    kilometers: "2.8",
                    minutes: 53,
                    story: 165,
                    rests: 2,
                    from: CheinCopy(zh: "前海壹方城L1星辰街", en: "Qianhai Yifang City L1 Star Street"),
                    fit: CheinCopy(zh: "边逛边走", en: "Stroll and wander"),
                    paid: [],
                    stops: [3, 6]
                ),
            ]
        ),
        L05City(
            id: "gz",
            name: CheinCopy(zh: "广州", en: "Guangzhou"),
            blurb: CheinCopy(zh: "太古汇声音树，经柏悦、天汇，走到天德广场水晶树", en: "From the Taikoo Hui Sound Tree, past Park Hyatt and Tianhui, to the Crystal Tree at Tiande Plaza"),
            best: CheinCopy(zh: "16:00 出发，天德广场 16:00 已亮灯", en: "Leave at 16:00; Tiande Plaza is already lit at 16:00"),
            trees: [
                L05Tree(name: CheinCopy(zh: "太古汇", en: "Taikoo Hui"), address: CheinCopy(zh: "天河区天河路383号", en: "383 Tianhe Road, Tianhe District"), paid: false),
                L05Tree(name: CheinCopy(zh: "天德广场", en: "Tiande Plaza"), address: CheinCopy(zh: "天河区临江大道391号 合利天德广场中庭", en: "Atrium, Heli Tiande Plaza, 391 Linjiang Avenue, Tianhe District"), paid: false),
                L05Tree(name: CheinCopy(zh: "广州柏悦", en: "Park Hyatt Guangzhou"), address: CheinCopy(zh: "天河区华夏路16号", en: "16 Huaxia Road, Tianhe District"), paid: false),
                L05Tree(name: CheinCopy(zh: "igc 天汇广场", en: "igc Tianhui Plaza"), address: CheinCopy(zh: "天河区兴民路222号", en: "222 Xingmin Road, Tianhe District"), paid: false),
                L05Tree(name: CheinCopy(zh: "广州康莱德", en: "Conrad Guangzhou"), address: CheinCopy(zh: "天河区兴民路222号", en: "222 Xingmin Road, Tianhe District"), paid: false),
            ],
            routes: [
                L05Route(
                    name: CheinCopy(zh: "天河路到珠江新城 · 声音树到天德树", en: "Tianhe Road to Zhujiang New Town · Sound Tree to Tiande Tree"),
                    kilometers: "3.8",
                    minutes: 75,
                    story: 166,
                    rests: 5,
                    from: CheinCopy(zh: "太古汇西门", en: "Taikoo Hui west gate"),
                    fit: CheinCopy(zh: "路最短 · 适合带老人小孩", en: "Shortest route · Good for seniors and kids"),
                    paid: [],
                    stops: [0, 2, 3, 4, 1]
                ),
            ]
        ),
        L05City(
            id: "cd",
            name: CheinCopy(zh: "成都", en: "Chengdu"),
            blurb: CheinCopy(zh: "环贸音乐树、光环万灯树，走到建设路18米星光树", en: "Huanmao music tree and Guanghuan ten-thousand-light tree, then on to the 18 m starlight tree on Jianshe Road"),
            best: CheinCopy(zh: "17:00 出发，18:30 亮灯", en: "Leave at 17:00; lights on at 18:30"),
            trees: [
                L05Tree(name: CheinCopy(zh: "IFS", en: "IFS"), address: CheinCopy(zh: "锦江区红星路三段1号", en: "1 Hongxing Road Section 3, Jinjiang District"), paid: false),
                L05Tree(name: CheinCopy(zh: "光环购物公园", en: "Halo Shopping Park"), address: CheinCopy(zh: "锦江区东大街东大路段333号", en: "333 East Street Section, East Street, Jinjiang District"), paid: false),
                L05Tree(name: CheinCopy(zh: "环贸ICD", en: "Huanmao ICD"), address: CheinCopy(zh: "锦江区东大街", en: "East Street, Jinjiang District"), paid: false),
                L05Tree(name: CheinCopy(zh: "来福士", en: "Raffles City"), address: CheinCopy(zh: "武侯区人民南路四段3号", en: "3 Section 4, Renmin South Road, Wuhou District"), paid: false),
                L05Tree(name: CheinCopy(zh: "SM广场", en: "SM Plaza"), address: CheinCopy(zh: "成华区二环路东二段29号", en: "29 East 2nd Section, Second Ring Road, Chenghua District"), paid: false),
                L05Tree(name: CheinCopy(zh: "新光天地", en: "Sinan Mansions"), address: CheinCopy(zh: "温江区光华大道三段1599号", en: "1599 Guanghua Avenue Section 3, Wenjiang District"), paid: false),
            ],
            routes: [
                L05Route(
                    name: CheinCopy(zh: "东大街到建设路 · 三棵星光树", en: "East Main Street to Jianshe Road · Three Starlight Trees"),
                    kilometers: "5",
                    minutes: 89,
                    story: 165,
                    rests: 1,
                    from: CheinCopy(zh: "成都环贸ICD", en: "Chengdu Huanmao ICD"),
                    fit: CheinCopy(zh: "路最短 · 适合带老人小孩", en: "Shortest route · Good for seniors and kids"),
                    paid: [],
                    stops: [2, 1, 4]
                ),
            ]
        ),
        L05City(
            id: "qd",
            name: CheinCopy(zh: "青岛", en: "Qingdao"),
            blurb: CheinCopy(zh: "银鱼巷走到琴屿路，老城小巷到海边的考拉树", en: "Yinyu Lane to Qinyu Road, from old-town alleys to the seaside koala tree"),
            best: CheinCopy(zh: "15:30 出发，16:30 后琴屿路蓝调亮灯", en: "Leave at 15:30; Qinyu Road lights up at blue hour after 16:30"),
            trees: [
                L05Tree(name: CheinCopy(zh: "银鱼巷", en: "Yinyu Lane"), address: CheinCopy(zh: "市南区宁阳路 银鱼巷（南巷口）", en: "Yinyu Lane (south entrance), Ningyang Road, Shinan District"), paid: false),
                L05Tree(name: CheinCopy(zh: "银鱼巷", en: "Yinyu Lane"), address: CheinCopy(zh: "市南区宁阳路3号 银鱼巷", en: "Yinyu Lane, 3 Ningyang Road, Shinan District"), paid: false),
                L05Tree(name: CheinCopy(zh: "琴屿路", en: "Qinyu Road"), address: CheinCopy(zh: "市南区琴屿路", en: "Qinyu Road, Shinan District"), paid: false),
                L05Tree(name: CheinCopy(zh: "ECHO", en: "ECHO"), address: CheinCopy(zh: "市南区琴屿路 ECHO", en: "ECHO, Qinyu Road, Shinan District"), paid: false),
                L05Tree(name: CheinCopy(zh: "Koala one Coffee", en: "Koala one Coffee"), address: CheinCopy(zh: "市南区琴屿路 Koala one Coffee", en: "Koala one Coffee, Qinyu Road, Shinan District"), paid: false),
                L05Tree(name: CheinCopy(zh: "青岛万象城", en: "Qingdao MIXC"), address: CheinCopy(zh: "市南区山东路6号 1号门外东南广场", en: "Southeast plaza outside Gate 1, 6 Shandong Road, Shinan District"), paid: false),
                L05Tree(name: CheinCopy(zh: "海天MALL", en: "Haitian MALL"), address: CheinCopy(zh: "市南区香港西路48号 海天MALL G层中庭", en: "Haitian MALL G-floor atrium, 48 Hong Kong West Road, Shinan District"), paid: false),
                L05Tree(name: CheinCopy(zh: "瑞吉酒店", en: "The St. Regis"), address: CheinCopy(zh: "市南区香港西路48号 海天中心59层", en: "Haitian Center 59th floor, 48 Hong Kong West Road, Shinan District"), paid: false),
                L05Tree(name: CheinCopy(zh: "冬日爵士小镇", en: "Winter Jazz Town"), address: CheinCopy(zh: "市南区奥帆中心 海上剧场观海平台", en: "Sea Theater viewing deck, Olympic Sailing Center, Shinan District"), paid: true),
                L05Tree(name: CheinCopy(zh: "冬日小镇", en: "Winter Town"), address: CheinCopy(zh: "市南区太平角一路21号", en: "21 Taipingjiao 1st Road, Shinan District"), paid: true),
                L05Tree(name: CheinCopy(zh: "太平角 Sòf", en: "Taipingjiao Sòf"), address: CheinCopy(zh: "市南区太平角一路33号东", en: "East of 33 Taipingjiao 1st Road, Shinan District"), paid: false),
            ],
            routes: [
                L05Route(
                    name: CheinCopy(zh: "银鱼巷到琴屿路 · 树塔到考拉树", en: "Yinyu Lane to Qinyu Road · Tree tower to koala tree"),
                    kilometers: "2.7",
                    minutes: 54,
                    story: 166,
                    rests: 3,
                    from: CheinCopy(zh: "银鱼巷南巷口", en: "South mouth of Yinyu Lane"),
                    fit: CheinCopy(zh: "路最短 · 适合带老人小孩", en: "Shortest route · Good for seniors and kids"),
                    paid: [],
                    stops: [0, 1, 2, 3, 4]
                ),
            ]
        ),
        L05City(
            id: "tj",
            name: CheinCopy(zh: "天津", en: "Tianjin"),
            blurb: CheinCopy(zh: "五大道小店门口的树，一路走到泰安道红砖街角", en: "Trees at the shop doors on the Five Great Avenues, all the way to the red-brick corner on Tai'an Road"),
            best: CheinCopy(zh: "14:00 出发慢慢逛，16:30 泰安道街角亮灯", en: "Leave at 14:00 and wander; the Tai'an Road corner lights up at 16:30"),
            trees: [
                L05Tree(name: CheinCopy(zh: "和尔泰餐厅", en: "Hotel Hartal Restaurant"), address: CheinCopy(zh: "和平区睦南道 和尔泰餐厅", en: "Hartal Restaurant, Munan Road, Heping District"), paid: false),
                L05Tree(name: CheinCopy(zh: "棠礼的花园", en: "Tangli's Garden"), address: CheinCopy(zh: "和平区睦南道 棠礼的花园", en: "Tangli's Garden, Munan Road, Heping District"), paid: false),
                L05Tree(name: CheinCopy(zh: "睦南道104", en: "104 Munan Road"), address: CheinCopy(zh: "和平区睦南道104号", en: "104 Munan Road, Heping District"), paid: false),
                L05Tree(name: CheinCopy(zh: "布拉格餐厅", en: "Prague restaurant"), address: CheinCopy(zh: "和平区重庆道83号 民园广场西楼", en: "83 Chongqing Road, Minyuan Plaza West Building, Heping District"), paid: false),
                L05Tree(name: CheinCopy(zh: "重庆道", en: "Chongqing Road"), address: CheinCopy(zh: "和平区重庆道（民园往泰安道方向）", en: "Chongqing Road, Heping District (from Minyuan toward Tai'an Road)"), paid: false),
                L05Tree(name: CheinCopy(zh: "安里甘艺术中心", en: "Anglican Art Center"), address: CheinCopy(zh: "和平区泰安道 安里甘艺术中心", en: "Anglican Art Center, Tai'an Road, Heping District"), paid: false),
                L05Tree(name: CheinCopy(zh: "泰安道最美街角", en: "Taian Road's prettiest corner"), address: CheinCopy(zh: "和平区泰安道 12Stay 街角", en: "12Stay corner, Tai'an Road, Heping District"), paid: false),
                L05Tree(name: CheinCopy(zh: "恒隆广场", en: "Hang Lung Plaza"), address: CheinCopy(zh: "和平区兴安路166号", en: "166 Xing'an Road, Heping District"), paid: false),
                L05Tree(name: CheinCopy(zh: "丽思卡尔顿", en: "The Ritz-Carlton"), address: CheinCopy(zh: "和平区大沽北路167号", en: "167 North Dagu Road, Heping District"), paid: false),
            ],
            routes: [
                L05Route(
                    name: CheinCopy(zh: "五大道到泰安道 · 小店树到格纹树", en: "Five Great Avenues to Tai'an Road · From shop trees to plaid trees"),
                    kilometers: "1.8",
                    minutes: 36,
                    story: 166,
                    rests: 6,
                    from: CheinCopy(zh: "睦南道和尔泰餐厅", en: "Heertai Restaurant, Munan Road"),
                    fit: CheinCopy(zh: "路最短 · 适合带老人小孩", en: "Shortest route · Good for seniors and kids"),
                    paid: [],
                    stops: [0, 1, 2, 4, 3, 5, 6]
                ),
            ]
        ),
        L05City(
            id: "xa",
            name: CheinCopy(zh: "西安", en: "Xi’an"),
            blurb: CheinCopy(zh: "红砖小镇的巨树，走到老城根会下雪的童话广场", en: "Giant tree of the red-brick town, to the fairytale plaza at the old town edge where it snows"),
            best: CheinCopy(zh: "16:30 出发，17:30 后老城根逢半点飘雪", en: "Leave at 16:30; snow falls on the half hour at the old city wall after 17:30"),
            trees: [
                L05Tree(name: CheinCopy(zh: "海德小镇", en: "Haide Town"), address: CheinCopy(zh: "莲湖区大兴东路81号（近方欣海鲜市场）", en: "81 Daxing East Road, Lianhu District (near Fangxin Seafood Market)"), paid: false),
                L05Tree(name: CheinCopy(zh: "鸳鸯Bistro", en: "Yuanyang Bistro"), address: CheinCopy(zh: "莲湖区星火路22号 老城根G PARK", en: "G PARK at Old Town Edge, 22 Xinghuo Road, Lianhu District"), paid: false),
                L05Tree(name: CheinCopy(zh: "老城根", en: "Old Town Edge"), address: CheinCopy(zh: "莲湖区星火路22号 老城根G PARK", en: "G PARK at Old Town Edge, 22 Xinghuo Road, Lianhu District"), paid: false),
                L05Tree(name: CheinCopy(zh: "下沉广场", en: "Sunken Plaza"), address: CheinCopy(zh: "莲湖区星火路22号 老城根G PARK 下沉广场", en: "Sunken plaza, G PARK at Old Town Edge, 22 Xinghuo Road, Lianhu District"), paid: false),
                L05Tree(name: CheinCopy(zh: "晶梦童话广场", en: "Crystal Dream Fairytale Plaza"), address: CheinCopy(zh: "莲湖区星火路22号 老城根G PARK", en: "G PARK at Old Town Edge, 22 Xinghuo Road, Lianhu District"), paid: false),
            ],
            routes: [
                L05Route(
                    name: CheinCopy(zh: "海德小镇到老城根 · 巨树到落雪广场", en: "Haide Town to the Old Town Edge · giant tree to Snowfall Plaza"),
                    kilometers: "1.8",
                    minutes: 35,
                    story: 166,
                    rests: 3,
                    from: CheinCopy(zh: "海德小镇", en: "Haide Town"),
                    fit: CheinCopy(zh: "路最短 · 适合带老人小孩", en: "Shortest route · Good for seniors and kids"),
                    paid: [],
                    stops: [0, 1, 2, 3, 4]
                ),
            ]
        ),
    ]

    static func city(_ id: String) -> L05City? {
        cities.first { $0.id == id }
    }
}
