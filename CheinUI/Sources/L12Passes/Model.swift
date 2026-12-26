import CheinDesign

struct L12Destination: Hashable, Identifiable {
    var id: Self { self }
    var pageID: String
    var state: String
    var params: [String: String]
}

struct L12Product: Identifiable {
    let id: String
    let kind: CheinCopy
    let city: CheinCopy
    let name: CheinCopy
    let validity: CheinCopy
    let cover: Int
    let seats: CheinCopy?
    let seatsArePeople: Bool
    let price: String
    let points: Int?
    let topics: [CheinCopy]
    let canGift: Bool
    let footer: CheinCopy
    let place: CheinCopy
    let pointsCopy: CheinCopy?
    let payCopy: CheinCopy
    let shortPoints: CheinCopy?
    let needCopy: CheinCopy?
    let readyCopy: CheinCopy
}

struct L12OrderRow: Identifiable {
    let id: String
    let name: CheinCopy
    let status: CheinCopy
    let amount: String
    let date: CheinCopy
    let pageState: String
}

struct L12Theme: Identifiable {
    let id: String
    let topicID: String
    let title: CheinCopy
    let city: CheinCopy
    let kind: Int
    let free: Bool
    let detail: CheinCopy
    let tags: [CheinCopy]
    /// cover picture, relative to `assets/` (the prototype's `lib[].img`)
    let img: String
}

struct L12Record: Identifiable {
    let id: String
    let activityID: String
    let name: CheinCopy
    let shortName: CheinCopy
    let status: CheinCopy
    let tone: L12Tone
    let tab: Int
    let date: CheinCopy
    let type: CheinCopy
    let address: CheinCopy
    let verify: CheinCopy?
    let voucher: Bool
    /// thumbnail picture, relative to `assets/` (the prototype's `records[].img`)
    let img: String
    /// Route stops (`records[].desc` → 路线); empty when the record has no route (live records).
    var stops: [CheinCopy] = []
}

enum L12Tone {
    case success
    case accent
    case neutral
}

struct L12ShareAction: Identifiable {
    let id: String
    let title: CheinCopy
    let outcome: CheinCopy
    let symbol: String
    let copiesLink: Bool
}

enum L12Data {
    static let priceMonth = "¥19.90"
    static let priceYear = "¥168.00"
    static let orderNumber = "CY202612022103"
    static let supportDial = CheinSupportLine.digits
    /// The order number as the order page prints it (`CY2026120221`).
    static let shortOrderNumber = "CY2026120221"

    /// `MK_IMG`: the stamp picture of a sample product (live products have no cover: the stamp shows its well).
    static func cover(_ productID: String) -> String {
        switch productID {
        case "m1": return "flavor-tour.jpg"
        case "m2": return "fe-night.jpg"
        case "m3": return "treasure-hunter.jpg"
        default: return ""
        }
    }

    /// The short state word of a sample order row (`R.dot` in the 订单 tab).
    static func orderWord(_ id: String) -> CheinCopy {
        switch id {
        case "pending": return L12Copy.awaitingPay
        case "refunding": return L12Copy.refundReview
        case "refunded": return L12Copy.refunded
        default: return L12Copy.bought
        }
    }
    static var shareURL: String? { CheinShareLink.link() }

#if DEBUG
    static let products: [L12Product] = [
        L12Product(
            id: "m1",
            kind: L12Copy.cityPack,
            city: L12Copy.shanghai,
            name: L12Copy.riverside,
            // A period, never a category (HTML market.js:12 writes 城市探索 here; ui-3 12-24: the real period).
            validity: L12Copy.monthValidity,
            cover: 3,
            seats: L12Copy.cityExplore,
            seatsArePeople: false,
            price: "¥69.00",
            points: 690,
            topics: [L12Copy.bundArchive, L12Copy.creekFilm, L12Copy.streetFood],
            canGift: false,
            footer: L12Copy.worksThree,
            place: L12Copy.placeExplore,
            pointsCopy: L12Copy.points690,
            payCopy: L12Copy.pay69,
            shortPoints: L12Copy.redeem690Short,
            needCopy: L12Copy.need690,
            readyCopy: L12Copy.readyThree
        ),
        L12Product(
            id: "m2",
            kind: L12Copy.timedPass,
            city: L12Copy.shanghai,
            name: L12Copy.nightPass,
            validity: L12Copy.weekValidity,
            cover: 5,
            seats: nil,
            seatsArePeople: false,
            price: "¥99.00",
            points: 990,
            topics: [L12Copy.bundArchive, L12Copy.cityCamera, L12Copy.heat, L12Copy.midlife, L12Copy.prefab],
            canGift: true,
            footer: L12Copy.worksFive,
            place: L12Copy.placeWeek,
            pointsCopy: L12Copy.points990,
            payCopy: L12Copy.pay99,
            shortPoints: L12Copy.redeem990Short,
            needCopy: L12Copy.need990,
            readyCopy: L12Copy.readyFive
        ),
        L12Product(
            id: "m3",
            kind: L12Copy.groupTicket,
            city: L12Copy.shanghai,
            name: L12Copy.hunterTeam,
            validity: L12Copy.monthValidity,
            cover: 1,
            seats: L12Copy.fourPeople,
            seatsArePeople: true,
            price: "¥268.00",
            points: nil,
            topics: [L12Copy.prefab],
            canGift: false,
            footer: L12Copy.worksOne,
            place: L12Copy.placeMonth,
            pointsCopy: nil,
            payCopy: L12Copy.pay268,
            shortPoints: nil,
            needCopy: nil,
            readyCopy: L12Copy.readyOne
        )
    ]
#else
    /// Release draws no sample: a live reader is registered at launch, and without one the lists stay empty.
    static let products: [L12Product] = []
#endif
    static func product(_ id: String?) -> L12Product {
        products.first { $0.id == id } ?? products.first ?? blankProduct
    }

    /// Stands in only when no sample exists (Release without a live reader): nothing named, priced or held.
    static let blankProduct = L12Product(
        id: "", kind: blank, city: blank, name: blank, validity: blank, cover: 0, seats: nil, seatsArePeople: false,
        price: "", points: nil, topics: [], canGift: false, footer: blank, place: blank, pointsCopy: nil, payCopy: blank,
        shortPoints: nil, needCopy: nil, readyCopy: blank
    )

    static let blank = CheinCopy(zh: "", en: "")

#if DEBUG
    static let orders: [L12OrderRow] = [
        L12OrderRow(id: "paid", name: L12Copy.memberName, status: L12Copy.purchasedNote, amount: "¥19.90", date: L12Copy.dec2, pageState: "normal"),
        L12OrderRow(id: "pending", name: L12Copy.nightPass, status: L12Copy.awaitingPay, amount: "¥99.00", date: L12Copy.dec10, pageState: "pending"),
        L12OrderRow(id: "refunding", name: L12Copy.riverside, status: L12Copy.refundReview, amount: "¥69.00", date: L12Copy.nov28, pageState: "refunding"),
        L12OrderRow(id: "refunded", name: L12Copy.hunterTeam, status: L12Copy.refunded, amount: "¥268.00", date: L12Copy.nov3, pageState: "refunded")
    ]
#else
    /// Release draws no sample: a live reader is registered at launch, and without one the lists stay empty.
    static let orders: [L12OrderRow] = []
#endif
#if DEBUG
    static let themes: [L12Theme] = [
        L12Theme(id: "lib-1", topicID: "t1", title: L12Copy.bundPlan, city: L12Copy.shanghai, kind: 1, free: true, detail: L12Copy.nodesFive, tags: [L12Copy.orienteering], img: "fe-night.jpg"),
        L12Theme(id: "lib-2", topicID: "t2", title: L12Copy.creekFilm, city: L12Copy.shanghai, kind: 2, free: true, detail: L12Copy.shotsFour, tags: [L12Copy.freeExplore], img: "shanghai-slice.jpg"),
        L12Theme(id: "lib-3", topicID: "t3", title: L12Copy.heat, city: L12Copy.shanghai, kind: 1, free: false, detail: L12Copy.escapeSix, tags: [L12Copy.orienteering], img: "heat-escape.jpg"),
        L12Theme(id: "lib-4", topicID: "t1", title: L12Copy.streetFood, city: L12Copy.shanghai, kind: 2, free: true, detail: L12Copy.foodFour, tags: [L12Copy.freeExplore], img: "flavor-tour.jpg")
    ]
#else
    /// Release draws no sample: a live reader is registered at launch, and without one the lists stay empty.
    static let themes: [L12Theme] = []
#endif
    /// proto ticketing-a/participation.js `records` (c96 · c-peak · c-ark): all three finished, so 未开始 and 进行中
    /// are empty filters.
#if DEBUG
    static let records: [L12Record] = [
        L12Record(id: "c96", activityID: "a1", name: L12Copy.xmasName, shortName: L12Copy.xmasName, status: L12Copy.completed, tone: .neutral, tab: 3, date: L12Copy.jan3, type: L12Copy.orienteering, address: L12Copy.jakcAddress, verify: L12Copy.redeemed, voucher: true, img: "gameplay/cover-9914601.jpg", stops: L12Copy.xmasStops),
        L12Record(id: "c-peak", activityID: "a1", name: L12Copy.peakName, shortName: L12Copy.peakName, status: L12Copy.completed, tone: .neutral, tab: 3, date: L12Copy.noDate, type: L12Copy.orienteering, address: L12Copy.nanjingAddress, verify: L12Copy.redeemed, voucher: true, img: "gameplay/xm-sh-peninsula.jpg"),
        L12Record(id: "c-ark", activityID: "a1", name: L12Copy.arkName, shortName: L12Copy.arkName, status: L12Copy.completed, tone: .neutral, tab: 3, date: L12Copy.noDate, type: L12Copy.orienteering, address: L12Copy.tilanqiaoAddress, verify: L12Copy.redeemed, voucher: true, img: "gameplay/xm-sh.jpg")
    ]
#else
    /// Release draws no sample: a live reader is registered at launch, and without one the lists stay empty.
    static let records: [L12Record] = []
#endif
    static func record(_ id: String?) -> L12Record {
        records.first { $0.id == id } ?? records.first ?? blankRecord
    }

    static let blankRecord = L12Record(
        id: "", activityID: "", name: blank, shortName: blank, status: blank, tone: .neutral, tab: 0, date: blank,
        type: blank, address: blank, verify: nil, voucher: false, img: ""
    )

    /// 复制链接 is left out while no share base is configured.
    static var shareActions: [L12ShareAction] {
        allShareActions.filter { !$0.copiesLink || CheinShareLink.isAvailable }
    }

    private static let allShareActions: [L12ShareAction] = [
        L12ShareAction(id: "wechat", title: L12Copy.wechat, outcome: L12Copy.sentWechat, symbol: "bubble.left", copiesLink: false),
        L12ShareAction(id: "moments", title: L12Copy.moments, outcome: L12Copy.sharedMoments, symbol: "sparkles", copiesLink: false),
        L12ShareAction(id: "link", title: L12Copy.copyLink, outcome: L12Copy.linkCopied, symbol: "square.and.arrow.up", copiesLink: true),
        L12ShareAction(id: "poster", title: L12Copy.poster, outcome: L12Copy.posterReady, symbol: "camera", copiesLink: false),
        L12ShareAction(id: "save", title: L12Copy.saveImage, outcome: L12Copy.savedPhotos, symbol: "arrow.down", copiesLink: false)
    ]
}

enum L12Metric {
    static let tight = CheinSpace.side / 2
    static let hair = CheinSpace.side / 4
    static let none = CheinSpace.side - CheinSpace.side
    static let passWidth = CheinSpace.rowHeight * 4
    static let passHeight = CheinSpace.cta * 3
    static let wash = CheinSpace.rowHeight * 8
    static let washFar = CheinSpace.rowHeight * 6
    static let thumb = CheinSpace.rowHeight * 2
    static let hero = CheinSpace.cta * 4
    static let tile = CheinSpace.rowHeight + CheinSpace.titleToContent
    static let dimOpacity = 0.35
}
