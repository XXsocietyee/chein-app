#if DEBUG
import Foundation
import CheinRoute

/// `<page>@live` host states (coordinator rule 12-24, pattern `channel@live`): the released app's own live views,
/// fed by the lane's fixture providers with a scripted world that reads like real data. CheinHost and previews only;
/// this file compiles out of Release and nothing here reaches the network, Core or disk.
@MainActor
enum L08LiveSample {
    /// The club the live pages open (外滩夜行俱乐部).
    static let clubID = "9001"

    /// `live`, `live-off`.
    static func isLive(_ state: String) -> Bool { state == "live" || state.hasPrefix("live-") }

    /// `live-off`: the server switches `clubRsvp` and `clubCalendarFeed` off, as in production until the server
    /// release. `live` has them on.
    static func switchesOn(_ state: String) -> Bool { state != "live-off" }

    /// Who looks at the page: the owner for the club's own tools, a member for the player pages.
    static func role(for pageID: String) -> CheinFixtureRole {
        switch pageID {
        case "club-apply", "club-event", "club-calendar": return .member
        default: return .director
        }
    }

    /// Registers the scripted providers once per host launch (CheinHost shows one page per launch).
    static func install(pageID: String, state: String = "live") {
        guard !installed, let data = world.data(using: .utf8),
              let doc = try? CheinFixtureWorld.document(json: data, role: role(for: pageID)) else { return }
        installed = true
        let clubs = L08ClubsFixtureData(doc)
        CheinData.register(L08ClubsData.self, clubs)
        CheinData.register(L08ClubAdminData.self, L08ClubAdminFixtureData(sharing: clubs))
        CheinData.register(L08ClubLoopData.self, L08LiveLoop(on: switchesOn(state), open: state == "live-open"))
        if pageID == "club-event" {
            // The calendar's month reads, so the event page finds its session by `activityId`.
            CheinData.register(ClubDatesSessionsData.self, L08LiveCalendar())
        }
        if state == "live-director-pick" {
            // 管理 → 活动导演台 on the first theme, with three real-looking sessions (the gate reads true here).
            let entry = L08LiveDirectorEntry()
            CheinData.register(L08DirectorEntryData.self, entry)
            CheinData.register(CheinDirectorAccess.self, entry)
            opensDirectorPick = true
        }
        if state == "live-roster-partial" {
            // 管理 → 现场名册与核销: the first theme's sessions read, every other theme's read fails.
            let entry = L08LiveDirectorEntry(failsOtherThemes: true)
            CheinData.register(L08DirectorEntryData.self, entry)
            CheinData.register(CheinDirectorAccess.self, entry)
            opensRosterPick = true
        }
    }

    /// The scripted session `club-event@live` opens (外滩夜行 this month, in the scripted calendar).
    static let eventActivityID = "7101"
    /// A session the scripted calendar does not have (`club-event@live-gone`).
    static let goneActivityID = "7199"
    /// The scripted theme and session `club-group-code@live` and `club-notify@live-event` open.
    static let codeTopicID = "61"
    static let codeActivityID = "4101"

    /// The params a live state opens its page with, as a link would: real-looking ids, positive whole numbers.
    static func params(pageID: String, state: String, given: [String: String]) -> [String: String] {
        var out: [String: String] = given
        func put(_ key: String, _ value: String) { if out[key] == nil { out[key] = value } }
        switch (pageID, state) {
        case ("club-event", "live-gone"):
            put("clubId", clubID); put("activityId", goneActivityID)
        case ("club-event", _):
            put("clubId", clubID); put("activityId", eventActivityID)
        case ("club-group-code", _):
            put("clubId", clubID); put("topicId", codeTopicID); put("activityId", codeActivityID)
        case ("club-notify", "live-event"):
            put("clubId", clubID); put("activityId", codeActivityID)
        default:
            break
        }
        return out
    }

    /// `club-detail@live-roster-partial` opens 选择场次 for 现场名册与核销 once the themes are read.
    static var opensRosterPick = false

    /// `club-detail@live-director-pick` opens 选择场次 once the game themes are read.
    static var opensDirectorPick = false
    /// The scripted game theme of 外滩夜行俱乐部 (外滩夜色定向赛).
    static let directorTopicID = "e-9001-1"

    private static var installed = false
}

/// The bundled pictures the scripted calendar may send in place of a web address (`ClubDatesSessions.webURL`).
/// Not main-actor bound: the calendar rows are read anywhere.
enum L08LiveSamplePictures {
    static let eventCover = "treasure-hunter.jpg"
    static let bundled: Set<String> = [eventCover]
}

/// The scripted calendar of 外滩夜行俱乐部: one session this month (`L08LiveSample.eventActivityID`), the other
/// months empty. Any other club: 俱乐部不存在.
@MainActor
private final class L08LiveCalendar: ClubDatesSessionsData {
    func clubDatesSessions(clubID: String, month: String) async -> CheinLoad<Data> {
        try? await Task.sleep(for: .milliseconds(300))
        guard clubID == L08LiveSample.clubID else { return .failed(message: ClubDatesSessionsFail.gone) }
        var sessions: [[String: Any]] = []
        if month == ClubDatesSessions.monthKey(Date()) {
            sessions.append([
                "activityId": Int(L08LiveSample.eventActivityID) ?? 0,
                "name": "外滩夜行 · 老码头场",
                "startDate": "\(month)-28 19:30:00",
                "endDate": "\(month)-28 21:30:00",
                "state": "PUBLISHED",
                "placeName": "外白渡桥北堍",
                "coverUrl": L08LiveSamplePictures.eventCover,
                "timezone": "Asia/Shanghai"
            ])
        }
        let body: [String: Any] = ["clubId": clubID, "month": month, "sessions": sessions]
        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return .failed(message: "") }
        return .loaded(data)
    }
}

/// The scripted sessions of 外滩夜色定向赛 (`club-detail@live-director-pick`).
@MainActor
private final class L08LiveDirectorEntry: L08DirectorEntryData, CheinDirectorAccess {
    let canReadDirector = true
    /// `live-roster-partial`: only the first theme answers.
    private let failsOtherThemes: Bool

    init(failsOtherThemes: Bool = false) {
        self.failsOtherThemes = failsOtherThemes
    }

    func l08GameTopicIDs(clubID: String) async -> Set<String>? { [L08LiveSample.directorTopicID] }

    func l08DirectorSessions(clubID: String, topicID: String) async -> CheinLoad<[L08DirectorSession]> {
        try? await Task.sleep(for: .milliseconds(400))
        if failsOtherThemes && topicID != L08LiveSample.directorTopicID { return .failed(message: "") }
        return .loaded([
            L08DirectorSession(id: 4101, title: "外滩夜色定向赛 · 周五场", timeText: "12月26日 19:30", statusText: "进行中", onSite: nil),
            L08DirectorSession(id: 4102, title: "外滩夜色定向赛 · 周六场", timeText: "12月27日 14:00", statusText: "未开始", onSite: nil),
            L08DirectorSession(id: 4103, title: "外滩夜色定向赛 · 元旦场", timeText: "1月1日 10:00", statusText: "未开始", onSite: nil)
        ])
    }
}

extension L08LiveSample {

    /// The fixture file's shape (handoff/fixtures/fixture-clubs-1224.json) with names, places and texts as a real club
    /// would have them. Pictures are bundled names (most rows have one; one of each kind has none, so the stand-in is
    /// seen too); events carry their zone.
    static let world: String = #"""
{
 "clubs": [
  {
   "id": "9001",
   "name": "外滩夜行俱乐部",
   "type": "城市探索",
   "city": "上海",
   "leader": "阿柚",
   "intro": "每周五晚从外滩走到老码头，解谜、拍照、在江边吃一碗面。",
   "welcome": "欢迎加入，先看置顶公告。",
   "logoURL": "fe-night.jpg",
   "coverURL": "city-camera.jpg",
   "members": 8,
   "joinPolicy": 0
  },
  {
   "id": "9002",
   "name": "人民广场夜跑社",
   "type": "运动户外",
   "city": "上海",
   "leader": "阿柚",
   "intro": "周二、周四晚人民广场集合，5 公里夜跑定向。",
   "welcome": "",
   "logoURL": "",
   "coverURL": "",
   "members": 3,
   "joinPolicy": 0
  },
  {
   "id": "9003",
   "name": "西湖晨走团",
   "type": "徒步",
   "city": "杭州",
   "leader": "林野",
   "intro": "周日清晨从断桥出发环湖徒步，入团需审核。",
   "welcome": "审核通过后会拉你进群。",
   "logoURL": "",
   "coverURL": "",
   "members": 4,
   "joinPolicy": 1
  },
  {
   "id": "9004",
   "name": "老码头咖啡会",
   "type": "商户联名",
   "city": "上海",
   "leader": "老码头 · 周岚",
   "intro": "老码头咖啡发起的联名俱乐部，活动在人民广场附近。",
   "welcome": "到店出示会员页可享联名福利。",
   "logoURL": "",
   "coverURL": "",
   "members": 5,
   "joinPolicy": 1
  },
  {
   "id": "9005",
   "name": "故宫文化探访社",
   "type": "文化历史",
   "city": "北京",
   "leader": "陈默",
   "intro": "从午门出发，走一条故宫文化探访路线。",
   "welcome": "",
   "logoURL": "",
   "coverURL": "",
   "members": 0,
   "joinPolicy": 1
  }
 ],
 "members": {
  "9001": [
   {
    "id": "100",
    "name": "阿柚",
    "role": "owner",
    "level": 12,
    "avatarURL": "avatar.jpg"
   },
   {
    "id": "101",
    "name": "阿杰",
    "role": "admin",
    "level": 9,
    "joinTime": "2026-03-02 10:15",
    "avatarURL": "city-camera.jpg"
   },
   {
    "id": "102",
    "name": "Mia",
    "role": "member",
    "level": 5,
    "joinTime": "2026-05-18 19:40",
    "avatarURL": "flavor-tour.jpg"
   },
   {
    "id": "103",
    "name": "老周",
    "role": "member",
    "level": 4,
    "joinTime": "2026-06-01 08:05",
    "avatarURL": "treasure-hunter.jpg"
   },
   {
    "id": "104",
    "name": "苏苏",
    "role": "member",
    "level": 3,
    "joinTime": "2026-07-11 21:30",
    "avatarURL": "fe-night.jpg"
   },
   {
    "id": "105",
    "name": "Leo 陈",
    "role": "member",
    "level": 0,
    "joinTime": "2026-09-23 12:00",
    "avatarURL": "avatar.jpg"
   },
   {
    "id": "106",
    "name": "小满",
    "role": "member",
    "level": 2,
    "joinTime": "2026-11-02 16:45",
    "avatarURL": "city-camera.jpg"
   },
   {
    "id": "107",
    "name": "江一舟",
    "role": "member",
    "level": 1,
    "avatarURL": ""
   }
  ],
  "9002": [
   {
    "id": "100",
    "name": "阿柚",
    "role": "owner",
    "level": 12
   },
   {
    "id": "103",
    "name": "老周",
    "role": "member",
    "level": 4,
    "joinTime": "2026-08-08 20:00"
   },
   {
    "id": "106",
    "name": "小满",
    "role": "member",
    "level": 2,
    "joinTime": "2026-10-10 20:10"
   }
  ],
  "9003": [
   {
    "id": "300",
    "name": "林野",
    "role": "owner",
    "level": 10
   },
   {
    "id": "100",
    "name": "阿柚",
    "role": "member",
    "level": 12,
    "joinTime": "2026-04-04 09:00"
   },
   {
    "id": "101",
    "name": "阿杰",
    "role": "member",
    "level": 9,
    "joinTime": "2026-04-20 09:30"
   },
   {
    "id": "102",
    "name": "Mia",
    "role": "member",
    "level": 5,
    "joinTime": "2026-06-06 07:50"
   }
  ],
  "9004": [
   {
    "id": "200",
    "name": "老码头 · 周岚",
    "role": "owner",
    "level": 6
   },
   {
    "id": "201",
    "name": "小鹿",
    "role": "admin",
    "level": 3,
    "joinTime": "2026-02-14 11:00"
   },
   {
    "id": "202",
    "name": "Nora",
    "role": "member",
    "level": 2,
    "joinTime": "2026-05-05 15:20"
   },
   {
    "id": "203",
    "name": "周一",
    "role": "member",
    "level": 1,
    "joinTime": "2026-08-30 18:00"
   },
   {
    "id": "204",
    "name": "宋青",
    "role": "member",
    "level": 0,
    "joinTime": "2026-12-01 13:10"
   }
  ],
  "9005": []
 },
 "posts": {
  "9001": [
   {
    "id": "p-9001-1",
    "author": "阿柚",
    "authorID": 100,
    "when": "2026-12-20 09:00",
    "text": "【公告】本周六外滩定向赛 14:00 集合，记得带充电宝。",
    "imageURL": "city-camera.jpg",
    "likes": 12,
    "liked": false,
    "pinned": true,
    "edited": false,
    "notice": true
   },
   {
    "id": "p-9001-2",
    "author": "老周",
    "authorID": 103,
    "when": "2026-12-19 21:12",
    "text": "上周的路线太好玩了，第三个线索在老码头。",
    "imageURL": "",
    "likes": 5,
    "liked": true,
    "pinned": false,
    "edited": false,
    "notice": false
   },
   {
    "id": "p-9001-3",
    "author": "阿杰",
    "authorID": 101,
    "when": "2026-12-18 18:30",
    "text": "补充：集合点改到外滩观景平台北侧。",
    "imageURL": "",
    "likes": 0,
    "liked": false,
    "pinned": false,
    "edited": true,
    "notice": false
   },
   {
    "id": "p-9001-4",
    "author": "江一舟",
    "when": "2026-12-15 10:00",
    "text": "新人报到！",
    "imageURL": "",
    "likes": 2,
    "liked": false,
    "pinned": false,
    "edited": false,
    "notice": false
   }
  ],
  "9002": [],
  "9003": [
   {
    "id": "p-9003-1",
    "author": "林野",
    "authorID": 300,
    "when": "2026-12-10 08:00",
    "text": "【公告】冬季环湖徒步改为上午出发。",
    "imageURL": "",
    "likes": 3,
    "liked": false,
    "pinned": true,
    "edited": false,
    "notice": true
   }
  ],
  "9004": [
   {
    "id": "p-9004-1",
    "author": "老码头 · 周岚",
    "authorID": 200,
    "when": "2026-12-21 12:00",
    "text": "【公告】联名活动报名开启，名额有限。",
    "imageURL": "",
    "likes": 8,
    "liked": false,
    "pinned": true,
    "edited": false,
    "notice": true
   },
   {
    "id": "p-9004-2",
    "author": "Nora",
    "authorID": 202,
    "when": "2026-12-21 14:30",
    "text": "已报名，期待！",
    "imageURL": "",
    "likes": 1,
    "liked": false,
    "pinned": false,
    "edited": false,
    "notice": false
   }
  ]
 },
 "events": {
  "9001": [
   {
    "id": "e-9001-1",
    "name": "外滩夜色定向赛",
    "address": "外滩观景平台",
    "coverURL": "treasure-hunter.jpg",
    "start": "2026-12-26 14:00",
    "status": "recruiting",
    "orienteering": true,
    "signups": 18,
    "stations": 8,
    "kilometres": 5.2,
    "timeZone": "Asia/Shanghai"
   },
   {
    "id": "e-9001-2",
    "name": "外滩街区漫游",
    "address": "外滩",
    "coverURL": "city-camera.jpg",
    "start": "2026-12-22 10:00",
    "status": "live",
    "orienteering": false,
    "signups": 24,
    "stations": null,
    "kilometres": null,
    "timeZone": "Asia/Shanghai"
   },
   {
    "id": "e-9001-3",
    "name": "圣诞城市寻宝",
    "address": "人民广场",
    "coverURL": "fe-night.jpg",
    "start": "2026-12-14 13:30",
    "status": "ended",
    "orienteering": true,
    "signups": 30,
    "stations": 10,
    "kilometres": 6.8,
    "timeZone": "Asia/Shanghai"
   },
   {
    "id": "e-9001-4",
    "name": "跨年自由探索",
    "address": "外滩",
    "coverURL": "",
    "start": "",
    "status": "recruiting",
    "orienteering": false,
    "signups": null,
    "stations": null,
    "kilometres": null,
    "timeZone": "Asia/Shanghai"
   }
  ],
  "9002": [],
  "9003": [
   {
    "id": "e-9003-1",
    "name": "西湖断桥环湖徒步",
    "address": "西湖断桥",
    "coverURL": "",
    "start": "2026-12-28 08:30",
    "status": "recruiting",
    "orienteering": false,
    "signups": 9,
    "stations": 4,
    "kilometres": 10.0,
    "timeZone": "Asia/Shanghai"
   }
  ],
  "9004": [
   {
    "id": "e-9004-1",
    "name": "联名打卡定向",
    "address": "人民广场",
    "coverURL": "",
    "start": "2026-12-26 15:00",
    "status": "recruiting",
    "orienteering": true,
    "signups": 40,
    "stations": 6,
    "kilometres": 3.5,
    "timeZone": "Asia/Shanghai"
   },
   {
    "id": "e-9004-2",
    "name": "联名市集探索",
    "address": "人民广场",
    "coverURL": "",
    "start": "2026-11-30 11:00",
    "status": "ended",
    "orienteering": false,
    "signups": 22,
    "stations": null,
    "kilometres": null,
    "timeZone": "Asia/Shanghai"
   }
  ]
 },
 "board": {
  "9001": [
   {
    "memberID": 100,
    "rank": 1,
    "name": "阿柚",
    "detail": {
     "zh": "4 场 · 21.3 km",
     "en": "4 runs · 21.3 km"
    },
    "points": {
     "zh": "860 分",
     "en": "860 pts"
    },
    "avatarURL": "avatar.jpg"
   },
   {
    "memberID": 101,
    "rank": 2,
    "name": "阿杰",
    "detail": {
     "zh": "3 场 · 15.0 km",
     "en": "3 runs · 15.0 km"
    },
    "points": {
     "zh": "720 分",
     "en": "720 pts"
    },
    "avatarURL": "city-camera.jpg"
   },
   {
    "memberID": 103,
    "rank": 3,
    "name": "老周",
    "detail": {
     "zh": "3 场 · 12.4 km",
     "en": "3 runs · 12.4 km"
    },
    "points": {
     "zh": "655 分",
     "en": "655 pts"
    },
    "avatarURL": "flavor-tour.jpg"
   },
   {
    "fold": true,
    "hidden": 2
   },
   {
    "memberID": 104,
    "rank": 6,
    "name": "苏苏",
    "detail": {
     "zh": "1 场 · 4.1 km",
     "en": "1 run · 4.1 km"
    },
    "points": {
     "zh": "210 分",
     "en": "210 pts"
    },
    "avatarURL": "treasure-hunter.jpg"
   },
   {
    "memberID": 102,
    "rank": 7,
    "name": "Mia",
    "detail": {
     "zh": "1 场 · 3.8 km",
     "en": "1 run · 3.8 km"
    },
    "points": {
     "zh": "190 分",
     "en": "190 pts"
    },
    "avatarURL": "fe-night.jpg"
   },
   {
    "memberID": 106,
    "rank": 8,
    "name": "小满",
    "detail": {
     "zh": "1 场 · 2.0 km",
     "en": "1 run · 2.0 km"
    },
    "points": {
     "zh": "95 分",
     "en": "95 pts"
    },
    "avatarURL": ""
   }
  ],
  "9004": [
   {
    "memberID": 202,
    "rank": 1,
    "name": "Nora",
    "detail": {
     "zh": "2 场 · 7.0 km",
     "en": "2 runs · 7.0 km"
    },
    "points": {
     "zh": "300 分",
     "en": "300 pts"
    }
   },
   {
    "memberID": 200,
    "rank": 2,
    "name": "老码头 · 周岚",
    "detail": {
     "zh": "1 场 · 3.5 km",
     "en": "1 run · 3.5 km"
    },
    "points": {
     "zh": "150 分",
     "en": "150 pts"
    }
   }
  ]
 },
 "joinRequests": {
  "9001": [
   {
    "id": "110",
    "name": "王可",
    "avatarURL": "avatar.jpg",
    "when": "2026-12-21 20:05",
    "note": "朋友推荐来的，想参加周六的定向赛。"
   },
   {
    "id": "111",
    "name": "Ethan",
    "avatarURL": "city-camera.jpg",
    "when": "2026-12-22 08:40",
    "note": ""
   },
   {
    "id": "112",
    "name": "许诺",
    "avatarURL": "",
    "when": "",
    "note": "第一次玩城市探索。"
   }
  ],
  "9002": [],
  "9004": [
   {
    "id": "210",
    "name": "Kai",
    "avatarURL": "",
    "when": "2026-12-20 17:00",
    "note": "到店消费过，想入会。"
   }
  ]
 },
 "roleBoards": {
  "9001": {
   "ownerName": "阿柚",
   "assignments": [
    {
     "id": "ra-1",
     "memberID": "101",
     "roleCode": "EVENT_LEAD",
     "roleName": "活动负责人",
     "until": null,
     "phoneVisible": false
    },
    {
     "id": "ra-2",
     "memberID": "103",
     "roleCode": "CLUB_OPERATOR",
     "roleName": "运营",
     "until": "12-31",
     "phoneVisible": false
    },
    {
     "id": "ra-3",
     "memberID": "104",
     "roleCode": "EVENT_CHECKIN",
     "roleName": "签到员",
     "until": "12-26",
     "phoneVisible": true
    },
    {
     "id": "ra-4",
     "memberID": "105",
     "roleCode": "CLUB_CO_OWNER",
     "roleName": null,
     "until": null,
     "phoneVisible": false
    }
   ]
  },
  "9002": {
   "ownerName": "阿柚",
   "assignments": []
  }
 },
 "audiences": {
  "9001": [
   {
    "id": "ALL_MEMBERS",
    "count": 8
   },
   {
    "id": "ADMINS",
    "count": 2
   },
   {
    "id": "REGISTERED",
    "count": 5
   },
   {
    "id": "WAITLIST",
    "count": 2
   },
   {
    "id": "NO_SHOW",
    "count": 1
   },
   {
    "id": "INACTIVE",
    "count": null
   }
  ],
  "9002": [
   {
    "id": "ALL_MEMBERS",
    "count": 3
   },
   {
    "id": "ADMINS",
    "count": 1
   },
   {
    "id": "REGISTERED",
    "count": 0
   },
   {
    "id": "WAITLIST",
    "count": 0
   },
   {
    "id": "NO_SHOW",
    "count": 0
   },
   {
    "id": "INACTIVE",
    "count": 0
   }
  ],
  "9004": [
   {
    "id": "ALL_MEMBERS",
    "count": 5
   },
   {
    "id": "ADMINS",
    "count": 2
   },
   {
    "id": "REGISTERED",
    "count": 4
   },
   {
    "id": "WAITLIST",
    "count": null
   },
   {
    "id": "NO_SHOW",
    "count": 0
   },
   {
    "id": "INACTIVE",
    "count": 1
   }
  ]
 },
 "badges": {
  "9001": [
   {
    "id": "B-FIRST",
    "name": "首次探索",
    "detail": "完成第一场俱乐部活动"
   },
   {
    "id": "B-BUND",
    "name": "外滩夜行者",
    "detail": "完成外滩夜色定向赛"
   },
   {
    "id": "B-CORE",
    "name": "核心成员",
    "detail": "连续三个月参加活动"
   }
  ],
  "9002": [],
  "9004": [
   {
    "id": "B-PARTNER",
    "name": "联名会员",
    "detail": "老码头咖啡联名活动参与者"
   }
  ]
 },
 "enrollTeams": {
  "9001": [
   {
    "id": "t-9001-1",
    "name": "外滩夜色定向赛 · A 组",
    "date": "2026-12-26 14:00",
    "signups": 12,
    "imageURL": "treasure-hunter.jpg"
   },
   {
    "id": "t-9001-2",
    "name": "外滩夜色定向赛 · B 组",
    "date": "2026-12-26 15:30",
    "signups": 6,
    "imageURL": "city-camera.jpg"
   },
   {
    "id": "t-9001-3",
    "name": "跨年自由探索",
    "date": "2026-12-31",
    "signups": null,
    "imageURL": ""
   }
  ],
  "9002": [],
  "9004": [
   {
    "id": "t-9004-1",
    "name": "联名打卡定向",
    "date": "2026-12-26 15:00",
    "signups": 40,
    "imageURL": ""
   }
  ]
 },
 "rosters": {
  "t-9001-1": {
   "paidCount": 12,
   "refundableCount": 2,
   "deadline": "2026-12-25 23:59",
   "money": [
    {
     "id": "mo-1",
     "label": "早鸟票",
     "received": "¥480.00",
     "refunded": "¥40.00",
     "net": "¥440.00",
     "cancelled": false
    },
    {
     "id": "mo-2",
     "label": null,
     "received": "¥120.00",
     "refunded": "¥120.00",
     "net": "¥0.00",
     "cancelled": true
    }
   ],
   "tickets": [
    {
     "id": "tk-1",
     "name": "早鸟票",
     "signups": 10,
     "capacity": 12,
     "registrants": [
      {
       "id": "102",
       "nickname": "Mia",
       "avatarURL": "avatar.jpg",
       "redeemed": true
      },
      {
       "id": "103",
       "nickname": "老周",
       "avatarURL": "city-camera.jpg",
       "redeemed": false
      },
      {
       "id": "104",
       "nickname": "苏苏",
       "avatarURL": "",
       "redeemed": false
      }
     ]
    },
    {
     "id": "tk-2",
     "name": "标准票",
     "signups": 2,
     "capacity": null,
     "registrants": [
      {
       "id": "106",
       "nickname": "小满",
       "avatarURL": "avatar.jpg",
       "redeemed": false
      }
     ]
    }
   ]
  },
  "t-9001-2": {
   "paidCount": 6,
   "refundableCount": null,
   "deadline": null,
   "money": [],
   "tickets": [
    {
     "id": "tk-3",
     "name": "标准票",
     "signups": 6,
     "capacity": 6,
     "registrants": []
    }
   ]
  },
  "t-9004-1": {
   "paidCount": 40,
   "refundableCount": 0,
   "deadline": "2026-12-25 20:00",
   "money": [
    {
     "id": "mo-3",
     "label": "联名票",
     "received": "¥1,960.00",
     "refunded": "¥0.00",
     "net": "¥1,960.00",
     "cancelled": false
    }
   ],
   "tickets": [
    {
     "id": "tk-4",
     "name": "联名票",
     "signups": 40,
     "capacity": 40,
     "registrants": [
      {
       "id": "202",
       "nickname": "Nora",
       "avatarURL": "avatar.jpg",
       "redeemed": false
      },
      {
       "id": "203",
       "nickname": "周一",
       "avatarURL": "",
       "redeemed": true
      }
     ]
    }
   ]
  }
 },
 "profiles": {
  "9001": {
   "keywords": "城市探索 定向 外滩",
   "style": "轻松友好",
   "clubType": "城市探索",
   "prefs": [
    "城市探索",
    "定向越野"
   ],
   "memberFirst": true,
   "quota": 30
  },
  "9002": {
   "keywords": "夜跑 定向",
   "style": "运动",
   "clubType": "运动户外",
   "prefs": [
    "定向越野"
   ],
   "memberFirst": false,
   "quota": 20
  },
  "9004": {
   "keywords": "联名 商户 打卡",
   "style": "商业合作",
   "clubType": "商户联名",
   "prefs": [
    "城市探索"
   ],
   "memberFirst": false,
   "quota": 50
  }
 },
 "blockers": {
  "9001": [
   {
    "id": "bl-1",
    "title": "外滩夜色定向赛 报名费待退",
    "detail": "2 笔报名费尚未退款",
    "settlement": false
   },
   {
    "id": "bl-2",
    "title": "圣诞城市寻宝 结算未完成",
    "detail": "场地方结算待确认",
    "settlement": true
   }
  ],
  "9002": [],
  "9004": []
 },
 "aiPlans": [],
 "codeSessions": [
  {
   "id": "e-9001-1",
   "label": "外滩夜色定向赛 · 12月26日 14:00",
   "name": "外滩夜色定向赛",
   "startDate": "2026-12-26",
   "startTime": "14:00"
  },
  {
   "id": "e-9001-2",
   "label": "外滩街区漫游 · 12月22日 10:00",
   "startDate": "2026-12-22 10:00:00"
  }
 ],
 "roles": {
  "member": {
   "viewerMemberID": "102",
   "hostStatus": {
    "role": "player"
   },
   "createEligibility": {
    "kind": "notHost"
   },
   "home": {
    "owned": [],
    "joined": [
     "9001",
     "9003"
    ],
    "nearby": [
     "9004",
     "9005",
     "9002"
    ]
   },
   "viewer": {
    "9001": {
     "joined": true
    },
    "9003": {
     "joined": true
    },
    "9005": {
     "joinStatus": 0
    }
   },
   "perms": {
    "roster": false,
    "review": false,
    "roles": false,
    "notify": false,
    "badges": false,
    "edit": false,
    "upload": false,
    "dissolve": false,
    "groupCode": false,
    "aiPlan": "unavailable"
   }
  },
  "leader": {
   "viewerMemberID": "101",
   "hostStatus": {
    "role": "player"
   },
   "createEligibility": {
    "kind": "notHost"
   },
   "home": {
    "owned": [],
    "joined": [
     "9001",
     "9003"
    ],
    "nearby": [
     "9002",
     "9005"
    ]
   },
   "viewer": {
    "9001": {
     "joined": true,
     "admin": true
    },
    "9003": {
     "joined": true
    },
    "9005": {
     "joinStatus": 2
    }
   },
   "perms": {
    "roster": true,
    "review": true,
    "roles": true,
    "notify": true,
    "badges": false,
    "edit": false,
    "upload": false,
    "dissolve": false,
    "groupCode": true,
    "aiPlan": "unavailable"
   }
  },
  "director": {
   "viewerMemberID": "100",
   "hostStatus": {
    "role": "host",
    "allowance": 3
   },
   "createEligibility": {
    "kind": "allowed",
    "ownedCount": 2
   },
   "home": {
    "owned": [
     "9001",
     "9002"
    ],
    "joined": [
     "9003"
    ],
    "nearby": [
     "9004",
     "9005"
    ]
   },
   "viewer": {
    "9001": {
     "joined": true,
     "owner": true
    },
    "9002": {
     "joined": true,
     "owner": true
    },
    "9003": {
     "joined": true
    }
   },
   "perms": {
    "roster": true,
    "review": true,
    "roles": true,
    "notify": true,
    "badges": true,
    "edit": true,
    "upload": true,
    "dissolve": true,
    "groupCode": true,
    "aiPlan": "unavailable"
   }
  },
  "merchant": {
   "viewerMemberID": "200",
   "hostStatus": {
    "role": "merchant"
   },
   "createEligibility": {
    "kind": "closed"
   },
   "home": {
    "owned": [
     "9004"
    ],
    "joined": [],
    "nearby": [
     "9001",
     "9005"
    ]
   },
   "viewer": {
    "9004": {
     "joined": true,
     "owner": true
    }
   },
   "perms": {
    "roster": true,
    "review": true,
    "roles": false,
    "notify": true,
    "badges": false,
    "edit": true,
    "upload": false,
    "dissolve": false,
    "groupCode": false,
    "aiPlan": "unavailable"
   }
  }
 }
}
"""#
}

/// The club-loop layer of the `@live` world: `clubRsvp` and `clubCalendarFeed` as `on` says; meetup check-in is
/// closed in 1.0 and stays off. Answers come from `L08ClubLoopSample`.
@MainActor
private final class L08LiveLoop: L08ClubLoopData {
    private let on: Bool
    /// `club-event@live-open`: signed in, not answered yet, places free (我去 is offered) until the player answers.
    private var open: Bool
    private let base = L08ClubLoopSample()

    init(on: Bool, open: Bool = false) {
        self.on = on
        self.open = open
    }

    func isOn(_ feature: L08ClubLoopFeature) async -> Bool {
        switch feature {
        case .rsvp, .calendarFeed: return on
        case .meetupCheckin: return false
        }
    }

    func rsvp(activityID: Int) async -> CheinLoad<L08EventRsvp> {
        guard on else { return .failed(message: L08ClubLoopFail.off) }
        if open {
            return .loaded(L08EventRsvp(activityID: activityID, mine: nil, going: 11, interested: 5, cant: 3,
                                        faces: [L08RsvpFace(name: "阿柚", avatarURL: "avatar.jpg"),
                                                L08RsvpFace(name: "阿杰", avatarURL: "city-camera.jpg")],
                                        canSeeGuests: false, host: false, checkedIn: false, openForReplies: true,
                                        cancelled: false, ended: false))
        }
        return await base.rsvp(activityID: activityID)
    }

    func reply(activityID: Int, choice: L08RsvpChoice) async -> L08LoopWrite<L08EventRsvp> {
        open = false
        return await base.reply(activityID: activityID, choice: choice)
    }

    func calendar(clubID: Int?, past: Bool) async -> CheinLoad<[L08CalendarRow]> { await base.calendar(clubID: clubID, past: past) }
    func calendarSubscription(clubID: Int?) async -> CheinLoad<L08CalendarSubscription> { await base.calendarSubscription(clubID: clubID) }
    func subscribeCalendar(clubID: Int?) async -> L08LoopWrite<L08CalendarSubscription> { await base.subscribeCalendar(clubID: clubID) }
    func unsubscribeCalendar(clubID: Int?) async -> L08LoopWrite<L08CalendarSubscription> { await base.unsubscribeCalendar(clubID: clubID) }
    func checkIn(activityID: Int) async -> L08CheckinOutcome { await base.checkIn(activityID: activityID) }
    func checkIn(activityID: Int, groupCode: String) async -> L08CheckinOutcome { await base.checkIn(activityID: activityID, groupCode: groupCode) }
    func medals() async -> CheinLoad<L08MedalBoard> { await base.medals() }
}
#endif
