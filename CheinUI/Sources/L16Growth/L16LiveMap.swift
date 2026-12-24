import Foundation
import CheinDesign

/// Maps the live value types (L16GrowthData.swift) into the lane's prototype types so every page keeps its layout.
enum L16LiveMap {
    static func same(_ text: String) -> CheinCopy { CheinCopy(zh: text, en: text) }

    static let tones: [L16Tone] = [.accent, .success, .warning, .seal, .destructive]
    static func tone(_ index: Int) -> L16Tone { tones[abs(index) % tones.count] }

    static func mark(_ name: String) -> String {
        guard let first = name.trimmingCharacters(in: .whitespacesAndNewlines).first else { return "城" }
        return String(first)
    }

    // MARK: badges

    static func groupTitle(_ raw: String) -> CheinCopy {
        switch raw {
        case "medal": return CheinCopy(zh: "活动勋章", en: "Event medals")
        case "": return CheinCopy(zh: "徽章", en: "Badges")
        default: return same(raw)
        }
    }

    static func badge(_ live: L16LiveBadge, index: Int) -> L16Badge {
        L16Badge(
            name: CheinCopy(zh: live.name, en: live.nameEn ?? live.name),
            glyph: mark(live.name),
            tone: tone(index),
            earned: live.earnedAt.map(same),
            rarity: groupTitle(live.group),
            about: same(live.about ?? ""),
            condition: same(live.condition ?? "")
        )
    }

    static func badgeGroups(_ live: [L16LiveBadge]) -> [L16BadgeGroup] {
        var order: [String] = []
        var buckets: [String: [L16Badge]] = [:]
        for (i, item) in live.enumerated() {
            if buckets[item.group] == nil { order.append(item.group); buckets[item.group] = [] }
            buckets[item.group]?.append(badge(item, index: i))
        }
        return order.map { key in L16BadgeGroup(title: groupTitle(key), items: buckets[key] ?? []) }
    }

    // MARK: leaderboard

    static func boardRows(_ live: L16LiveBoard) -> [L16BoardRow] {
        live.rows.enumerated().map { pair in
            L16BoardRow(name: same(pair.element.name), mark: mark(pair.element.name), tone: tone(pair.offset), points: pair.element.points)
        }
    }

    // MARK: reports

    static func target(_ key: String) -> CheinCopy {
        switch key {
        case "MEMBER": return CheinCopy(zh: "用户举报", en: "User reports")
        case "MERCHANT": return CheinCopy(zh: "商家举报", en: "Merchant report")
        case "CLUB": return CheinCopy(zh: "俱乐部举报", en: "Club reports")
        case "ACTIVITY": return CheinCopy(zh: "活动举报", en: "Event report")
        case "CONTENT": return CheinCopy(zh: "帖文举报", en: "Post report")
        case "COMMENT": return CheinCopy(zh: "评论举报", en: "Report comment")
        case "SAFETY_RATING": return CheinCopy(zh: "安全评价举报", en: "Safety rating report")
        default: return CheinCopy(zh: "举报", en: "Report")
        }
    }

    static func stage(_ key: String) -> (CheinCopy, L16Tone, CheinCopy) {
        switch key {
        case "SUBMITTED":
            return (CheinCopy(zh: "已提交", en: "Submitted"), .accent, CheinCopy(zh: "平台已收到你的举报", en: "The platform has received your report"))
        case "TRIAGED":
            return (CheinCopy(zh: "已受理", en: "Accepted"), .accent, CheinCopy(zh: "平台已受理，等待调查", en: "Platform accepted; awaiting investigation"))
        case "INVESTIGATING":
            return (CheinCopy(zh: "调查中", en: "Under investigation"), .warning, CheinCopy(zh: "平台正在调查相关事实", en: "The platform is investigating the facts"))
        case "RESOLVED":
            return (CheinCopy(zh: "已处理", en: "Handled"), .success, CheinCopy(zh: "平台已给出处理结论", en: "The platform has made a decision"))
        case "CLOSED":
            return (CheinCopy(zh: "已关闭", en: "Closed"), .secondary, CheinCopy(zh: "本次举报已关闭", en: "This report is closed"))
        case "APPEALED":
            return (CheinCopy(zh: "复核中", en: "Under review"), .warning, CheinCopy(zh: "平台正在复核处理结论", en: "The platform is reviewing the decision"))
        default:
            return (CheinCopy(zh: "处理中", en: "In progress"), .secondary, CheinCopy(zh: "平台正在处理", en: "The platform is handling it"))
        }
    }

    static func report(_ live: L16LiveReport) -> L16Report {
        let s = stage(live.stageKey)
        return L16Report(
            id: live.id,
            target: target(live.targetKey),
            reason: live.reason.map(same) ?? CheinCopy(zh: "其他", en: "Other"),
            stage: s.0,
            tone: s.1,
            hint: s.2,
            created: live.created ?? "",
            eta: live.decided ? nil : live.eta.map { CheinCopy(zh: "预计 \($0) 前给出结论", en: "Decision expected by \($0)") },
            decided: live.decided,
            // The app's report reader has no appeal write; the 申诉 action stays off for live reports.
            appealable: false,
            decision: live.decision.map(same),
            desc: live.description.map(same)
        )
    }

    // MARK: appeals

    static func appeal(_ live: L16LiveAppeal) -> L16AppealItem {
        let title: CheinCopy
        if live.kindKey == "dispute" {
            title = CheinCopy(zh: "成绩争议", en: "Score dispute")
        } else if let node = live.node {
            title = CheinCopy(zh: "计分申诉 · 第 \(node) 个节点", en: "Score appeal · Node \(node)")
        } else {
            title = CheinCopy(zh: "计分申诉", en: "Score appeal")
        }
        let day = live.created.map { String($0.prefix(10)) }
        let parts = [live.topicName, day].compactMap { $0 }.filter { !$0.isEmpty }
        let result: CheinCopy?
        switch live.statusKey {
        case "accepted": result = CheinCopy(zh: "已采纳", en: "Accepted")
        case "rejected": result = CheinCopy(zh: "未采纳", en: "Not adopted")
        default: result = nil
        }
        return L16AppealItem(id: live.id, title: title, sub: same(parts.joined(separator: " · ")),
                             decided: live.statusKey != "open", result: result, session: live.sessionID ?? "")
    }

    // MARK: invites

    /// trust.js `invite` row texts (`invStatus` / `invReward` / `invTime`).
    enum InviteCopy {
        static let earned = CheinCopy(zh: "首购奖励已到账", en: "First purchase reward received")
        static let pending = CheinCopy(zh: "已加入 · 首购待完成", en: "Joined · First purchase pending")
        static let pendingReward = CheinCopy(zh: "待解锁", en: "Locked")
        static let issuing = CheinCopy(zh: "已加入 · 奖励发放中", en: "Joined · Reward being issued")
        static let issuingReward = CheinCopy(zh: "发放中", en: "Issuing")
        static let noTime = CheinCopy(zh: "邀请时间暂未记录", en: "Invite time not recorded")
        /// Month total while nothing in it is paid out (or rewards are syncing): the head count.
        static func people(_ count: Int) -> CheinCopy { CheinCopy(zh: "\(count) 人", en: count == 1 ? "1 person" : "\(count) people") }
    }

    /// The invitee's server member id when it can open their profile (`member-profile`), nil otherwise.
    static func profileID(_ key: String?) -> String? {
        guard let key, let id = Int(key), id > 0, String(id) == key else { return nil }
        return key
    }

    static func invitePerson(_ live: L16LiveInvitee) -> L16InvitePerson {
        let name = live.name ?? ""
        let shown = name.isEmpty ? CheinCopy(zh: "城瘾玩家", en: "Chein player") : same(name)
        let when = live.joinedAt.map { same(String($0.prefix(16))) } ?? InviteCopy.noTime
        switch live.reward {
        case .earned(let points):
            return L16InvitePerson(name: shown, mark: mark(name), avatar: "member/avatar-default.webp", when: when,
                                   status: InviteCopy.earned, reward: same("+\(points)"), muted: false, key: live.id)
        case .pendingFirstPurchase:
            return L16InvitePerson(name: shown, mark: mark(name), avatar: "member/avatar-default.webp", when: when,
                                   status: InviteCopy.pending, reward: InviteCopy.pendingReward, muted: true, key: live.id)
        case .notSynced:
            return L16InvitePerson(name: shown, mark: mark(name), avatar: "member/avatar-default.webp", when: when,
                                   status: InviteCopy.issuing, reward: InviteCopy.issuingReward, muted: true, key: live.id)
        }
    }

    static let months: [String] = ["January", "February", "March", "April", "May", "June", "July", "August",
                                   "September", "October", "November", "December"]

    /// Groups invitees by `yyyy-MM` of their join time, newest first as supplied.
    static func inviteMonths(_ live: [L16LiveInvitee]) -> [L16InviteMonth] {
        var order: [String] = []
        var buckets: [String: [L16LiveInvitee]] = [:]
        for item in live {
            let key = item.joinedAt.map { String($0.prefix(7)) } ?? ""
            if buckets[key] == nil { order.append(key); buckets[key] = [] }
            buckets[key]?.append(item)
        }
        return order.map { key in
            let rows = buckets[key] ?? []
            var sum = Decimal(0)
            var paid = 0
            for row in rows {
                if case .earned(let p) = row.reward {
                    paid += 1
                    if let value = Decimal(string: p) { sum += value }
                }
            }
            let label: CheinCopy
            let parts = key.split(separator: "-")
            if parts.count == 2, let y = Int(parts[0]), let m = Int(parts[1]) {
                let en = months.indices.contains(m - 1) ? months[m - 1] : String(m)
                label = CheinCopy(zh: "\(y)年\(m)月", en: "\(en) \(y)")
            } else {
                label = InviteCopy.noTime
            }
            let total = NSDecimalNumber(decimal: sum).stringValue
            let reward = paid == 0 ? InviteCopy.people(rows.count) : CheinCopy(zh: "+\(total) 积分", en: "+\(total) pts")
            return L16InviteMonth(label: label, reward: reward, people: rows.map(invitePerson))
        }
    }

    // MARK: messages

    static func message(_ raw: String, fallback: CheinCopy) -> CheinCopy {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? fallback : same(raw)
    }
}
