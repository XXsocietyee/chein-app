import CheinDesign
import CheinRoute
import SwiftUI

// u3 · crew-diary (本周城市日记), 12-22 hand-off: seven days, one large photo a day.
//
// Data: no weekly-diary route exists (owner decision 58 kept the crew diary unstarted; see RecapPages.swift). The
// sample week below is Debug-only; release builds get empty weeks and the page shows `CheinUnavailable` while
// `CheinData.showsSample("crew-diary")` is false. Endpoints the page needs are listed in the PR.

/// The two groups a player can see a diary for (club / friend crew).
enum U3CrewDiaryGroup: String, CaseIterable, Identifiable, Hashable {
    case club
    case friends

    var id: String { rawValue }

    var name: CheinCopy {
        switch self {
        case .club: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club")
        case .friends: CheinCopy(zh: "周末小队", en: "Weekend crew")
        }
    }

    /// The group's picture in the sharing sheet.
    var picture: String {
        switch self {
        case .club: "club_apply_hero.jpg"
        case .friends: "midlife-day.jpg"
        }
    }

    /// The page the old faces row opened (club home / my crews).
    var pageID: String { self == .club ? "club-detail" : "my-teams" }
    var openTitle: CheinCopy { self == .club ? CheinCopy(zh: "打开俱乐部", en: "Open club") : CheinCopy(zh: "打开小队", en: "Open crew") }

    /// Whole empty week: the one action under 这周还没人出门.
    var emptyAction: CheinCopy { self == .club ? CheinCopy(zh: "看看俱乐部活动", en: "See club events") : CheinCopy(zh: "约小队出门", en: "Plan a walk with the crew") }
    var emptyPageID: String { self == .club ? "club-detail" : "team-create" }
}

/// One person on one day: who, where, what happened, the small photo.
struct U3CrewDiaryEntry: Identifiable, Hashable {
    let id: String
    let name: String
    /// Picture under `assets/`; empty = grey circle with the first letter.
    let avatar: String
    let place: String
    let what: String
    let photo: String
    /// The player's own entry: only shown in groups they share with, and removable (从日记删除).
    let isMine: Bool

    var line: String { what.isEmpty ? place : place + " · " + what }
}

/// One day of the week. `entries` empty = 没有人出门.
struct U3CrewDiaryDay: Hashable {
    var place: String
    var cover: String
    var entries: [U3CrewDiaryEntry]
}

/// One week (Monday first).
struct U3CrewDiaryWeek: Hashable {
    let month: Int
    let firstDate: Int
    var days: [U3CrewDiaryDay]

    func date(_ index: Int) -> Int { firstDate + index }
    var range: CheinCopy {
        CheinCopy(zh: "\(month)月\(firstDate)日 – \(month)月\(firstDate + 6)日", en: "Dec \(firstDate) – Dec \(firstDate + 6)")
    }

    static func empty(month: Int, firstDate: Int) -> U3CrewDiaryWeek {
        U3CrewDiaryWeek(month: month, firstDate: firstDate, days: Array(repeating: U3CrewDiaryDay(place: "", cover: "", entries: []), count: 7))
    }
}

enum U3CrewDiaryData {
    static let weekdays = [
        CheinCopy(zh: "周一", en: "Mon"), CheinCopy(zh: "周二", en: "Tue"), CheinCopy(zh: "周三", en: "Wed"), CheinCopy(zh: "周四", en: "Thu"),
        CheinCopy(zh: "周五", en: "Fri"), CheinCopy(zh: "周六", en: "Sat"), CheinCopy(zh: "周日", en: "Sun")
    ]

    /// This week first, then last week.
    static func weeks(_ group: U3CrewDiaryGroup) -> [U3CrewDiaryWeek] {
        #if DEBUG
        return group == .club ? clubWeeks : friendWeeks
        #else
        return [U3CrewDiaryWeek.empty(month: 12, firstDate: 14)]
        #endif
    }

    /// The day the page opens on: the drawing's 周六 for the club, else the latest day with someone out.
    static func openingDay(_ week: U3CrewDiaryWeek, group: U3CrewDiaryGroup, isThisWeek: Bool) -> Int {
        if group == .club && isThisWeek && !week.days[5].entries.isEmpty { return 5 }
        return week.days.lastIndex { !$0.entries.isEmpty } ?? 6
    }

    #if DEBUG
    // p8 / p11 use covers bundled in CheinAssets (the drawing's 9914401 / 9915101 are prototype-only)
    private static let m1 = "member/memoji-1.webp", m2 = "member/memoji-2.webp", m3 = "member/memoji-3.webp", m4 = "member/avatar-default.webp"
    private static let p5 = "gameplay/cover-9913601.jpg", p7 = "gameplay/cover-9914301.jpg", p8 = "gameplay/cover-9913301.jpg"
    private static let p11 = "gameplay/cover-9914001.jpg", p12 = "fe-night.jpg", p13 = "shanghai-slice.jpg", p16 = "midlife-day.jpg"
    private static let p19 = "treasure-hunter.jpg", p20 = "gameplay/xm-sh.jpg", p21 = "club_apply_hero.jpg"
    private static let none = U3CrewDiaryDay(place: "", cover: "", entries: [])

    private static func e(_ id: String, _ name: String, _ avatar: String, _ place: String, _ what: String, _ photo: String, mine: Bool = false) -> U3CrewDiaryEntry {
        U3CrewDiaryEntry(id: id, name: name, avatar: avatar, place: place, what: what, photo: photo, isMine: mine)
    }

    private static let clubWeeks: [U3CrewDiaryWeek] = [
        U3CrewDiaryWeek(month: 12, firstDate: 14, days: [
            none,
            U3CrewDiaryDay(place: "豫园", cover: p13, entries: [e("c15a", "阿柚", m2, "豫园", "盖到「园」", p13)]),
            U3CrewDiaryDay(place: "武康路", cover: p16, entries: [e("c16a", "我", m4, "武康路", "盖到「武」", p16, mine: true), e("c16b", "林野", m1, "武康路", "拍了 3 张照片", p19)]),
            none,
            U3CrewDiaryDay(place: "苏州河", cover: p8, entries: [e("c18a", "老周", m3, "苏州河", "走完夜行第 2 章", p8), e("c18b", "林野", m1, "乍浦路桥", "盖到「乍」", p5), e("c18c", "周周", "", "苏州河", "第一次参加夜行", p7)]),
            U3CrewDiaryDay(place: "老码头", cover: p21, entries: [e("c19a", "林野", m1, "老码头", "盖到「老」", p12), e("c19b", "阿柚", m2, "四行仓库", "走完夜行第 3 章", p11), e("c19c", "老周", m3, "外白渡桥", "", p8)]),
            U3CrewDiaryDay(place: "南京西路", cover: p20, entries: [e("c20a", "阿柚", m2, "南京西路", "盖到「南」", p20), e("c20b", "我", m4, "南京西路", "", p12, mine: true)])
        ]),
        U3CrewDiaryWeek(month: 12, firstDate: 7, days: [
            none,
            U3CrewDiaryDay(place: "新天地", cover: p11, entries: [e("c08a", "老周", m3, "新天地", "走完夜行第 1 章", p11)]),
            none,
            U3CrewDiaryDay(place: "外滩", cover: p12, entries: [e("c10a", "林野", m1, "外滩", "盖到「滩」", p12), e("c10b", "阿柚", m2, "外白渡桥", "盖到「渡」", p5)]),
            none,
            U3CrewDiaryDay(place: "田子坊", cover: p19, entries: [e("c12a", "我", m4, "田子坊", "盖到「田」", p19, mine: true), e("c12b", "老周", m3, "田子坊", "", p7)]),
            none
        ])
    ]

    private static let friendWeeks: [U3CrewDiaryWeek] = [
        U3CrewDiaryWeek(month: 12, firstDate: 14, days: [
            none, none,
            U3CrewDiaryDay(place: "武康路", cover: p16, entries: [e("f16a", "我", m4, "武康路", "盖到「武」", p16, mine: true), e("f16b", "桃子", "", "武康路", "盖到「康」", p19)]),
            none, none,
            U3CrewDiaryDay(place: "外滩", cover: p12, entries: [e("f19a", "阿柚", m2, "外白渡桥", "盖到「渡」", p8), e("f19b", "老K", "", "外滩", "拍了 4 张照片", p20)]),
            none
        ]),
        U3CrewDiaryWeek(month: 12, firstDate: 7, days: [
            none, none, none, none, none, none,
            U3CrewDiaryDay(place: "豫园", cover: p13, entries: [e("f13a", "桃子", "", "豫园", "盖到「园」", p13)])
        ])
    ]
    #endif
}
