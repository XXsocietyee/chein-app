import Foundation
import CheinDesign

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

    /// zzz-pickup-teams.js head `GAME.t · GAME.when`: 外滩夜行 · 周五 19:30 within the week, 12月27日 19:30 further out.
    /// Nil without a name (a team without `activityId` has no line).
    static func sessionLine(name: String?, start: Date?, lang: CheinLang, now: Date = Date()) -> String? {
        guard let name, !name.isEmpty else { return nil }
        guard let start else { return name }
        let format = DateFormatter()
        format.locale = Locale(identifier: lang == .en ? "en_US" : "zh_CN")
        let soon: Bool = start > now.addingTimeInterval(-12 * 3600) && start < now.addingTimeInterval(6 * 24 * 3600)
        format.setLocalizedDateFormatFromTemplate(soon ? "EEEHHmm" : "MMMdHHmm")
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
        case .rejected(let message):
            if let message, !message.isEmpty { return CheinCopy(zh: message, en: message) }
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
