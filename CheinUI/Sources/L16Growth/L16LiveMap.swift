import Foundation
import CheinDesign
import CheinRoute

/// Maps the live value types (L16GrowthData.swift) into the lane's prototype types so every page keeps its layout.
enum L16LiveMap {
    static func same(_ text: String) -> CheinCopy { CheinCopy(zh: text, en: text) }

    static let tones: [L16Tone] = [.accent, .success, .warning, .seal, .secondary]
    static func tone(_ index: Int) -> L16Tone { tones[abs(index) % tones.count] }

    static func mark(_ name: String) -> String {
        guard let first = name.trimmingCharacters(in: .whitespacesAndNewlines).first else { return "城" }
        return String(first)
    }

    // MARK: badges

    static func groupTitle(_ raw: String) -> CheinCopy {
        switch raw {
        case "medal": return CheinCopy(zh: "活动勋章", en: "Event badges")
        case "": return CheinCopy(zh: "徽章", en: "Badges")
        // The server's category codes, in the mini-program's words (badge-wall `tierZh`).
        case "EXPLORE": return CheinCopy(zh: "探索", en: "Explore")
        case "CREATE": return CheinCopy(zh: "创造", en: "Create")
        case "ORGANIZE": return CheinCopy(zh: "组织", en: "Organize")
        case "CONNECT": return CheinCopy(zh: "连接", en: "Connect")
        case "CO_CREATE", "CO-CREATE", "COCREATE": return CheinCopy(zh: "共创", en: "Co-create")
        default:
            // A code this build does not know is never shown to the player.
            let isCode = raw.allSatisfy { $0.isASCII && ($0.isUppercase || $0.isNumber || $0 == "_" || $0 == "-") }
            return isCode ? CheinCopy(zh: "徽章", en: "Badges") : same(raw)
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
            condition: same(live.condition ?? ""),
            iconURL: live.iconURL.flatMap { $0.isEmpty ? nil : $0 },
            key: "\(index).\(live.code)",
            pin: CheinBadgePin.path(code: live.code, locked: live.earnedAt == nil)
        )
    }

    static func badgeGroups(_ live: [L16LiveBadge]) -> [L16BadgeGroup] {
        var order: [CheinCopy] = []
        var buckets: [String: [L16Badge]] = [:]
        for (i, item) in live.enumerated() {
            // By the shown title: two codes with the same words are one group (a group's id is its title).
            let title = groupTitle(item.group)
            if buckets[title.zh] == nil { order.append(title); buckets[title.zh] = [] }
            buckets[title.zh]?.append(badge(item, index: i))
        }
        return order.map { title in L16BadgeGroup(title: title, items: buckets[title.zh] ?? []) }
    }

    // MARK: growth

    /// 新玩家: the points record and the finished themes were both read and hold nothing yet. A part that could not be
    /// read is not a zero, and neither is a distance already walked.
    static func isNewPlayer(_ live: L16LiveGrowth) -> Bool {
        guard live.badgeCount != nil, let done = live.completedTopics else { return false }
        return done == 0 && live.badges.isEmpty && (live.experience ?? 0) == 0 && (live.points ?? 0) == 0
            && (live.mileageKm ?? 0) == 0
    }

    // MARK: leaderboard

    static func boardRows(_ live: L16LiveBoard) -> [L16BoardRow] {
        live.rows.enumerated().map { pair in
            let row = pair.element
            let picture = row.avatarURL.flatMap { $0.isEmpty ? nil : $0 }
            let mine = live.myMemberID != nil && row.memberID == live.myMemberID
            return L16BoardRow(name: same(row.name), mark: mark(row.name), tone: tone(pair.offset), points: row.points,
                               memberID: row.memberID, avatarURL: picture, rank: row.rank, mine: mine)
        }
    }

    // MARK: reports

    /// The server names a reason and a complaint's status in Chinese; the words it is known to send have their English.
    static func reason(_ raw: String) -> CheinCopy {
        let known = L16Library.serverReasons + L16Library.reportReasons
        return known.first { $0.0.zh == raw }?.0 ?? same(raw)
    }

    /// `CoopComplaintProgressVO.getStatusText`; without one the status is not known, never 待处理.
    static func complaintStatus(_ raw: String?) -> CheinCopy {
        switch raw ?? "" {
        case "", "状态待确认": return CheinCopy(zh: "状态待确认", en: "Status not confirmed")
        case "已受理": return CheinCopy(zh: "已受理", en: "Accepted")
        case "已先行垫付": return CheinCopy(zh: "已先行垫付", en: "Paid in advance")
        case "处理中": return CheinCopy(zh: "处理中", en: "In progress")
        case "已处理": return CheinCopy(zh: "已处理", en: "Handled")
        case "已关闭": return CheinCopy(zh: "已关闭", en: "Closed")
        default: return same(raw ?? "")
        }
    }

    /// complaint/index.js: an event without a name is 未命名活动, never its number.
    static func event(_ name: String?) -> CheinCopy {
        guard let name, !name.isEmpty else { return CheinCopy(zh: "未命名活动", en: "Untitled event") }
        return same(name)
    }

    static func target(_ key: String) -> CheinCopy {
        switch key {
        case "MEMBER": return CheinCopy(zh: "用户举报", en: "User report")
        case "MERCHANT": return CheinCopy(zh: "商家举报", en: "Merchant report")
        case "CLUB": return CheinCopy(zh: "俱乐部举报", en: "Club report")
        case "ACTIVITY": return CheinCopy(zh: "活动举报", en: "Event report")
        case "CONTENT": return CheinCopy(zh: "帖文举报", en: "Post report")
        case "COMMENT": return CheinCopy(zh: "评论举报", en: "Comment report")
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
            // trust.js `report-detail` appealing: 申诉中 and its line.
            return (CheinCopy(zh: "申诉中", en: "Appeal in progress"), .warning, CheinCopy(zh: "申诉已受理，平台会重新调查", en: "Appeal accepted; the platform will investigate again"))
        default:
            return (CheinCopy(zh: "处理中", en: "In progress"), .secondary, CheinCopy(zh: "平台正在处理", en: "The platform is handling it"))
        }
    }

    static func report(_ live: L16LiveReport) -> L16Report {
        let s = stage(live.stageKey)
        return L16Report(
            id: live.id,
            target: target(live.targetKey),
            // No words for the reason (its list could not be read, or is a newer one): none, never a made-up 其他.
            reason: live.reason.map(reason) ?? same(""),
            stage: s.0,
            tone: s.1,
            hint: s.2,
            created: live.created ?? "",
            eta: live.decided ? nil : live.eta.map { CheinCopy(zh: "\($0) 前给出结论", en: "Decision due \(L16ReportDate.moment($0)?.en ?? $0)") },
            decided: live.decided,
            appealable: live.appealable,
            decision: live.decision.map(same),
            desc: live.description.map(same),
            due: live.decided ? nil : live.eta.flatMap(L16ReportDate.due)
        )
    }

    // MARK: appeals

    static func appeal(_ live: L16LiveAppeal) -> L16AppealItem {
        let title: CheinCopy
        if live.kindKey == "dispute" {
            title = CheinCopy(zh: "成绩争议", en: "Score dispute")
        } else if let node = live.node {
            title = CheinCopy(zh: "计分申诉 · 第 \(node) 个节点", en: "Score appeal · Stop \(node)")
        } else {
            title = CheinCopy(zh: "计分申诉", en: "Score appeal")
        }
        // appeal-mine/view.js `dateText`: 外滩夜行 · 12月6日.
        let day = live.created.flatMap(L16ReportDate.day)
        let name = live.topicName.flatMap { $0.isEmpty ? nil : $0 }
        let zh = [name, day?.zh].compactMap { $0 }.joined(separator: " · ")
        let en = [name, day?.en].compactMap { $0 }.joined(separator: " · ")
        let result: CheinCopy?
        switch live.statusKey {
        case "accepted": result = CheinCopy(zh: "已采纳", en: "Upheld")
        case "rejected": result = CheinCopy(zh: "未采纳", en: "Not upheld")
        default: result = nil
        }
        return L16AppealItem(id: live.id, title: title, sub: CheinCopy(zh: zh, en: en),
                             decided: live.statusKey != "open", result: result, session: live.sessionID ?? "")
    }

    // MARK: invites

    /// The status and reward words are the page's (InvitePage, trust.js `invStatus` / `invReward`); an unknown join
    /// time is no date at all.
    static func invitePerson(_ live: L16LiveInvitee) -> L16InvitePerson {
        let name = live.name ?? ""
        let shown = name.isEmpty ? CheinCopy(zh: "城瘾玩家", en: "Chein player") : same(name)
        let when = live.joinedAt.map { raw in
            // A stamp that cannot be read stays as supplied.
            L16ReportDate.moment(raw) ?? same(String(raw.prefix(16)).replacingOccurrences(of: "T", with: " "))
        } ?? same("")
        let picture = live.avatarURL.flatMap { $0.isEmpty ? nil : $0 }
        switch live.reward {
        case .earned(let points):
            return L16InvitePerson(name: shown, mark: mark(name), avatar: "", when: when,
                                   status: CheinCopy(zh: "首购奖励已到账", en: "First-purchase reward paid"),
                                   reward: same("+\(points)"), muted: false, key: live.id, avatarURL: picture)
        case .pendingFirstPurchase:
            return L16InvitePerson(name: shown, mark: mark(name), avatar: "", when: when,
                                   status: CheinCopy(zh: "已加入 · 首购待完成", en: "Joined · first purchase pending"),
                                   reward: CheinCopy(zh: "待解锁", en: "Locked"), muted: true, key: live.id, avatarURL: picture)
        case .notSynced:
            return L16InvitePerson(name: shown, mark: mark(name), avatar: "", when: when,
                                   status: CheinCopy(zh: "已加入 · 奖励发放中", en: "Joined · reward on its way"),
                                   reward: CheinCopy(zh: "发放中", en: "Paying out"), muted: true, key: live.id,
                                   avatarURL: picture, syncing: true)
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
            for row in rows { if case .earned(let p) = row.reward, let value = Decimal(string: p) { sum += value } }
            let label: CheinCopy
            let parts = key.split(separator: "-")
            if parts.count == 2, let y = Int(parts[0]), let m = Int(parts[1]) {
                let en = months.indices.contains(m - 1) ? months[m - 1] : String(m)
                label = CheinCopy(zh: "\(y)年\(m)月", en: "\(en) \(y)")
            } else {
                // No join time: the group has no month heading (never a made-up date or a note).
                label = same("")
            }
            let total = NSDecimalNumber(decimal: sum).stringValue
            return L16InviteMonth(label: label, reward: CheinCopy(zh: "+\(total) 积分", en: "+\(total) pts"), people: rows.map(invitePerson))
        }
    }

    // MARK: messages

    /// The line under a failed read: the server's sentence on the Chinese page, else (and in English) the page's own.
    static func readFailure(_ message: String, own: CheinCopy) -> CheinCopy {
        guard let sentence = CheinSafety.serverSentence(message) else { return own }
        return CheinCopy(zh: sentence, en: own.en)
    }

    /// The server writes Chinese: its sentence stands on the Chinese page, and the English page keeps our line
    /// (`CheinSafety.failureText` does the same). A sentence without Chinese characters is shown on both.
    static func message(_ raw: String, fallback: CheinCopy) -> CheinCopy {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return fallback }
        let chinese = text.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) }
        return chinese ? CheinCopy(zh: text, en: fallback.en) : same(text)
    }
}
