import CheinDesign
import Foundation

/// The director sheets' rows as `proto/pages/clubs-b/club-director.js` draws them (更多, 成员, 队伍进度, 章节控制, 角色分配,
/// 现场事件, 定向广播). Review host only: Release carries no sample rows (this page has no live provider; live users get
/// the app's own director desk).
struct L09DirSheetRow: Identifiable {
    let id: String
    let title: CheinCopy
    var subtitle: CheinCopy?
    var value: CheinCopy?
    var tone: L09DirTone = .plain
}

struct L09DirMember: Identifiable {
    let id: String
    let name: CheinCopy
    let when: String
    let phone: String
    let status: CheinCopy
    let tone: L09DirTone
    let time: String?
    /// all / wait / talk / done (the prototype's FILTERS).
    let tag: String
}

enum L09DirSheetFixture {
    #if DEBUG
    static let memberFilters: [(String, CheinCopy)] = [
        ("all", CheinCopy(zh: "全部", en: "All")),
        ("wait", CheinCopy(zh: "待核销", en: "To redeem")),
        ("talk", CheinCopy(zh: "已接洽", en: "Contacted")),
        ("done", CheinCopy(zh: "已核销", en: "Redeemed"))
    ]
    static let roleChips: [CheinCopy] = [
        CheinCopy(zh: "电报员", en: "Telegrapher"), CheinCopy(zh: "向导", en: "Guide"), CheinCopy(zh: "记录员", en: "Recorder")
    ]
    static let modes: [CheinCopy] = [
        CheinCopy(zh: "暂停本站", en: "Pause this stop"), CheinCopy(zh: "兜底完成", en: "Complete by fallback"),
        CheinCopy(zh: "驳回重交", en: "Reject and resubmit")
    ]
    static let scopes: [CheinCopy] = [
        CheinCopy(zh: "全部", en: "All"), CheinCopy(zh: "队伍", en: "Teams"), CheinCopy(zh: "角色", en: "Roles")
    ]

    static let counts = CheinCopy(zh: "已售 3 · 待核销 1 · 已核销 1", en: "Sold 3 · To redeem 1 · Redeemed 1")
    /// `.cdirect-counts` as its three spans (plain · warn · ok).
    static let countParts: [(CheinCopy, L09DirTone)] = [
        (CheinCopy(zh: "已售 3", en: "Sold 3"), .plain),
        (CheinCopy(zh: "待核销 1", en: "To redeem 1"), .warn),
        (CheinCopy(zh: "已核销 1", en: "Redeemed 1"), .ok)
    ]
    static let members: [L09DirMember] = [
        L09DirMember(id: "lin", name: CheinCopy(zh: "林夏", en: "Lin Xia"), when: "2026-08-31 14:00", phone: "138****5621",
                     status: CheinCopy(zh: "已核销", en: "Redeemed"), tone: .ok, time: "14:08", tag: "done"),
        L09DirMember(id: "zhou", name: CheinCopy(zh: "周屿", en: "Zhou Yu"), when: "2026-08-31 14:00", phone: "186****0937",
                     status: CheinCopy(zh: "已接洽", en: "Contacted"), tone: .warn, time: nil, tag: "talk"),
        L09DirMember(id: "xu", name: CheinCopy(zh: "许棠", en: "Xu Tang"), when: "2026-08-31 14:00", phone: "159****4180",
                     status: CheinCopy(zh: "待核销", en: "To redeem"), tone: .warn, time: nil, tag: "wait")
    ]
    static let teams: [L09DirSheetRow] = [
        L09DirSheetRow(id: "t1", title: CheinCopy(zh: "一队 · 梧桐", en: "Team 1 · Plane Tree"), subtitle: CheinCopy(zh: "5 人 · 全部提交", en: "5 people · all submitted"), value: CheinCopy(zh: "3 / 3 站", en: "3 / 3 stops"), tone: .ok),
        L09DirSheetRow(id: "t2", title: CheinCopy(zh: "二队 · 霓虹", en: "Team 2 · Neon"), subtitle: CheinCopy(zh: "4 人 · 全部提交", en: "4 people · all submitted"), value: CheinCopy(zh: "3 / 3 站", en: "3 / 3 stops"), tone: .ok),
        L09DirSheetRow(id: "t3", title: CheinCopy(zh: "三队 · 苏河", en: "Team 3 · Suzhou Creek"), subtitle: CheinCopy(zh: "5 人 · 第 3 站待提交", en: "5 people · stop 3 to submit"), value: CheinCopy(zh: "2 / 3 站", en: "2 / 3 stops"), tone: .warn),
        L09DirSheetRow(id: "t4", title: CheinCopy(zh: "四队 · 夜灯", en: "Team 4 · Night Lamp"), subtitle: CheinCopy(zh: "4 人 · 兜底完成", en: "4 people · fallback complete"), value: CheinCopy(zh: "3 / 3 站", en: "3 / 3 stops"), tone: .ok)
    ]
    static let collaboration: [L09DirSheetRow] = [
        L09DirSheetRow(id: "c1", title: CheinCopy(zh: "同队待分配成员", en: "Unassigned teammates"), value: CheinCopy(zh: "0 人", en: "0")),
        L09DirSheetRow(id: "c2", title: CheinCopy(zh: "回执待同步", en: "Receipts to sync"), value: CheinCopy(zh: "1 条", en: "1"), tone: .warn)
    ]
    static let chapters: [L09DirSheetRow] = [
        L09DirSheetRow(id: "ch1", title: CheinCopy(zh: "第一章 · 苏州河的回声", en: "Chapter 1 · Echoes of Suzhou Creek"), subtitle: CheinCopy(zh: "3 站 · 12 人在场", en: "3 stops · 12 on site"), value: CheinCopy(zh: "已开放", en: "Open"), tone: .ok),
        L09DirSheetRow(id: "ch2", title: CheinCopy(zh: "第二章 · 霓虹拾光", en: "Chapter 2 · Neon Glow"), subtitle: CheinCopy(zh: "4 站 · 未开放", en: "4 stops · not open"), value: CheinCopy(zh: "解锁", en: "Unlock"), tone: .hi),
        L09DirSheetRow(id: "ch3", title: CheinCopy(zh: "第三章 · 苏河湾夜话", en: "Chapter 3 · Night Talk at Suhe Bay"), subtitle: CheinCopy(zh: "未招商", en: "No merchants yet"), value: CheinCopy(zh: "无站点", en: "No stops"))
    ]
    static let unlockedChapter = CheinCopy(zh: "第二章 · 霓虹拾光", en: "Chapter 2 · Neon Glow")
    static let rolePeople: [L09DirSheetRow] = [
        L09DirSheetRow(id: "lin", title: CheinCopy(zh: "林小满", en: "Lin Xiaoman"), subtitle: CheinCopy(zh: "一队 · 已确认", en: "Team 1 · confirmed"), value: CheinCopy(zh: "电报员", en: "Telegrapher"), tone: .hi),
        L09DirSheetRow(id: "zhou", title: CheinCopy(zh: "周屿", en: "Zhou Yu"), subtitle: CheinCopy(zh: "三队 · 未接受", en: "Team 3 · not accepted"), value: CheinCopy(zh: "待分配", en: "Unassigned"), tone: .warn),
        L09DirSheetRow(id: "ken", title: CheinCopy(zh: "阿KEN", en: "Ken"), subtitle: CheinCopy(zh: "二队 · 已确认", en: "Team 2 · confirmed"), value: CheinCopy(zh: "向导", en: "Guide"), tone: .hi)
    ]
    static let takeover = CheinCopy(zh: "接管「三队 · 向导」", en: "Take over \"Team 3 · Guide\"")
    static let incidents: [L09DirSheetRow] = [
        L09DirSheetRow(id: "i1", title: CheinCopy(zh: "商家暂停", en: "Merchant paused"), subtitle: CheinCopy(zh: "幸会咖啡 · 临时排队，预计 15 分钟", en: "Xinghui Coffee · temporary queue, about 15 min"), value: CheinCopy(zh: "处理", en: "Handle"), tone: .warn),
        L09DirSheetRow(id: "i2", title: CheinCopy(zh: "商家兜底", en: "Merchant fallback"), subtitle: CheinCopy(zh: "老码头补给站 · 物料缺失，改为兜底完成", en: "Old Wharf supply stop · supplies missing, completed by fallback"), value: CheinCopy(zh: "处理", en: "Handle"), tone: .warn),
        L09DirSheetRow(id: "i3", title: CheinCopy(zh: "任务驳回", en: "Task rejected"), subtitle: CheinCopy(zh: "三队第 2 站照片不符，已驳回待重交", en: "Team 3 stop 2 photo didn't match; rejected, awaiting resubmission"), value: CheinCopy(zh: "处理", en: "Handle"), tone: .bad)
    ]
    /// 定向广播 lists per scope (全部 / 队伍 / 角色) and the receivers each reaches.
    static let scopeRows: [[L09DirSheetRow]] = [
        [L09DirSheetRow(id: "all", title: CheinCopy(zh: "全部在场成员", en: "Everyone on site"), subtitle: CheinCopy(zh: "9 人 · 2 队", en: "9 people · 2 teams"))],
        [L09DirSheetRow(id: "san", title: CheinCopy(zh: "三队 · 苏河", en: "Team 3 · Suzhou Creek"), subtitle: CheinCopy(zh: "5 人", en: "5 people")),
         L09DirSheetRow(id: "ye", title: CheinCopy(zh: "四队 · 夜灯", en: "Team 4 · Night Lamp"), subtitle: CheinCopy(zh: "4 人", en: "4 people"))],
        [L09DirSheetRow(id: "guide", title: CheinCopy(zh: "向导", en: "Guide"), subtitle: CheinCopy(zh: "4 人", en: "4 people")),
         L09DirSheetRow(id: "wire", title: CheinCopy(zh: "电报员", en: "Telegrapher"), subtitle: CheinCopy(zh: "3 人", en: "3 people")),
         L09DirSheetRow(id: "note", title: CheinCopy(zh: "记录员", en: "Recorder"), subtitle: CheinCopy(zh: "2 人", en: "2 people"))]
    ]
    static let scopeCounts: [String: Int] = ["all": 9, "san": 5, "ye": 4, "guide": 4, "wire": 3, "note": 2]
    static let storyValue = CheinCopy(zh: "3 章 · 7 站", en: "3 chapters · 7 stops")
    static let codeLine = CheinCopy(zh: "8月31日 周六 14:00 · 12 人", en: "Sat, Aug 31 14:00 · 12 people")
    #else
    static let memberFilters: [(String, CheinCopy)] = []
    static let roleChips: [CheinCopy] = []
    static let modes: [CheinCopy] = []
    static let scopes: [CheinCopy] = []
    static let counts = CheinCopy(zh: "", en: "")
    static let countParts: [(CheinCopy, L09DirTone)] = []
    static let members: [L09DirMember] = []
    static let teams: [L09DirSheetRow] = []
    static let collaboration: [L09DirSheetRow] = []
    static let chapters: [L09DirSheetRow] = []
    static let unlockedChapter = CheinCopy(zh: "", en: "")
    static let rolePeople: [L09DirSheetRow] = []
    static let takeover = CheinCopy(zh: "", en: "")
    static let incidents: [L09DirSheetRow] = []
    static let scopeRows: [[L09DirSheetRow]] = [[], [], []]
    static let scopeCounts: [String: Int] = [:]
    static let storyValue = CheinCopy(zh: "", en: "")
    static let codeLine = CheinCopy(zh: "", en: "")
    #endif
}
