import Foundation
import CheinDesign
import CheinRoute

/// Copy for live rows and live write outcomes. Unknown counts are never drawn as zero.
enum L10LiveCopy {
    static func teamed(joined: Int?, max: Int?) -> CheinCopy {
        if let joined, let max {
            return CheinCopy(zh: "已组 \(joined)/\(max)", en: "Teamed \(joined)/\(max)")
        }
        if let joined {
            return CheinCopy(zh: "已组 \(joined) 人", en: "Teamed \(joined)")
        }
        return CheinCopy(zh: "人数加载失败", en: "Member count unavailable")
    }

    /// A person the server names with nothing (or a dash): 城瘾玩家 / Chein player.
    static func person(_ name: String?) -> CheinCopy {
        let text: String = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let blank: Bool = text.isEmpty || text.allSatisfy { (mark: Character) -> Bool in "-—–·.".contains(mark) }
        return blank ? CheinCopy(zh: "城瘾玩家", en: "Chein player") : CheinCopy(zh: text, en: text)
    }

    /// my-teams `dateText` (team.js `10/20 10:00 开始`): month/day and time in `zone`, then 开始; nil without a start.
    static func starts(_ start: Date?, zone: TimeZone = CheinZone.player) -> CheinCopy? {
        guard let start else { return nil }
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.calendar = Calendar(identifier: .gregorian)
        format.timeZone = CheinZone.fixed(zone)
        format.dateFormat = "MM/dd HH:mm"
        let zh: String = format.string(from: start)
        format.dateFormat = "MMM d HH:mm"
        let en: String = format.string(from: start)
        return CheinCopy(zh: "\(zh) 开始", en: "Starts \(en)")
    }

    /// The line under a live row's name (team.js `MT.groups`): 10/20 10:00 开始 for a team the viewer leads or joined;
    /// the session for an application, else 队长 and the leader; 不能再申请这支队伍 for a refused one. Empty: no line.
    static func myTeamsLine(_ row: L10TeamRowData, zone: TimeZone = CheinZone.player) -> CheinCopy {
        let none = CheinCopy(zh: "", en: "")
        switch row.group {
        case .lead, .ok:
            return starts(row.start, zone: zone) ?? none
        case .wait:
            if !row.subtitle.isEmpty { return CheinCopy(zh: row.subtitle, en: row.subtitle) }
            guard let leader = row.leaderName else { return none }
            let name: CheinCopy = person(leader)
            return CheinCopy(zh: "队长 \(name.zh)", en: "Captain \(name.en)")
        case .bad:
            return CheinCopy(zh: "不能再申请这支队伍", en: "You can't apply to this team again")
        }
    }

    /// team-create 场次 (the sample's `12月13日 19:30` / `Dec 13 19:30`) in `zone`.
    static func sessionStart(_ start: Date, lang: CheinLang, zone: TimeZone = CheinZone.player) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.calendar = Calendar(identifier: .gregorian)
        format.timeZone = CheinZone.fixed(zone)
        format.dateFormat = lang == .en ? "MMM d HH:mm" : "M月d日 HH:mm"
        return format.string(from: start)
    }

    /// The start shown for a registration: its time when read, else the text it carries; nil when there is none.
    static func registrationStart(_ row: L10TeamRegistrationData, lang: CheinLang, zone: TimeZone = CheinZone.player) -> String? {
        if let start = row.startsAt { return sessionStart(start, lang: lang, zone: zone) }
        let text: String = row.start.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    /// my-teams 附近招募 (team.js `已组 2/4 · 1.2 km`): the count and the distance in m / km in both languages.
    static func teamedNear(joined: Int?, max: Int?, meters: Double?) -> CheinCopy {
        let count: CheinCopy = teamed(joined: joined, max: max)
        guard let near = distance(meters) else { return count }
        return CheinCopy(zh: "\(count.zh) · \(near)", en: "\(count.en) · \(near)")
    }

    /// zzz-pickup-teams.js head `GAME.t · GAME.when`: 外滩夜行 · 周五 19:30 within the week, 12月27日 19:30 further out.
    /// Nil without a name (a team without `activityId` has no line).
    /// The HTML's own forms (`周五 19:30`, `12月27日 19:30`; `Fri 19:30`, `Dec 27 19:30`), in the event's zone (else the
    /// phone's): no other separator than the HTML's.
    static func sessionLine(name: String?, start: Date?, lang: CheinLang, now: Date = Date(),
                            zone: TimeZone = CheinZone.player) -> String? {
        guard let name, !name.isEmpty else { return nil }
        guard let start else { return name }
        let format = DateFormatter()
        format.locale = Locale(identifier: lang == .en ? "en_US_POSIX" : "zh_CN")
        format.calendar = Calendar(identifier: .gregorian)
        format.timeZone = CheinZone.fixed(zone)
        let soon: Bool = start > now.addingTimeInterval(-12 * 3600) && start < now.addingTimeInterval(6 * 24 * 3600)
        if lang == .en {
            format.dateFormat = soon ? "EEE HH:mm" : "MMM d HH:mm"
        } else {
            format.dateFormat = soon ? "EEE HH:mm" : "M月d日 HH:mm"
        }
        return "\(name) · \(format.string(from: start))"
    }

    /// 320 米 / 1.2 公里 in Chinese (zzz-pickup-teams.js), 320 m / 1.2 km in English.
    static func distance(_ meters: Double?, lang: CheinLang = .en) -> String? {
        guard let meters, meters.isFinite, meters >= 0 else { return nil }
        if meters < 1000 {
            let m: Int = Int(meters.rounded())
            return lang == .zh ? "\(m) 米" : "\(m) m"
        }
        let km: Double = (meters / 100).rounded() / 10
        return lang == .zh ? "\(km) 公里" : "\(km) km"
    }

    static func writeFailure(_ result: L10TeamWriteResult) -> CheinCopy {
        switch result {
        case .rejected:
            // Our own words: the server's sentence is never shown (and it is Chinese in the English app).
            return CheinCopy(zh: "操作失败，请稍后重试", en: "Something went wrong. Try again later.")
        case .notSent:
            return CheinCopy(zh: "暂时不能操作，请稍后再试", en: "Not available right now. Try again later.")
        case .unknown:
            return CheinCopy(zh: "结果待确认，请稍后刷新", en: "Result not confirmed yet. Refresh later.")
        case .signedOut:
            return CheinCopy(zh: "登录后再操作", en: "Sign in to continue")
        case .done:
            return CheinCopy(zh: "已完成", en: "Done")
        }
    }
}
