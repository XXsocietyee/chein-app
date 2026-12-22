import Foundation

/// studio2-public: the regions an author can choose, by name. The only table of region codes on this page.
///
/// BACKEND MUST CONFIRM: which codes the players' cities use. The server takes `CN` or `CN-` plus six digits; a player
/// is matched by the city they filled in themselves (never GPS: this page does not read the position). Shanghai is
/// listed as the province-level 310000, Guangzhou as the city-level 440100: if players' cities are stored at another
/// level, this table must change with it.
enum Studio2PublicRegions {
    struct Region: Identifiable, Equatable {
        var code: String
        var zh: String
        var en: String
        var id: String { code }
    }

    static let all: [Region] = [
        Region(code: "CN", zh: "全国", en: "All of China"),
        Region(code: "CN-310000", zh: "上海", en: "Shanghai"),
        Region(code: "CN-110000", zh: "北京", en: "Beijing"),
        Region(code: "CN-440100", zh: "广州", en: "Guangzhou"),
        Region(code: "CN-440300", zh: "深圳", en: "Shenzhen"),
        Region(code: "CN-330100", zh: "杭州", en: "Hangzhou"),
        Region(code: "CN-320500", zh: "苏州", en: "Suzhou"),
        Region(code: "CN-320100", zh: "南京", en: "Nanjing"),
        Region(code: "CN-510100", zh: "成都", en: "Chengdu"),
        Region(code: "CN-500000", zh: "重庆", en: "Chongqing"),
        Region(code: "CN-420100", zh: "武汉", en: "Wuhan"),
        Region(code: "CN-610100", zh: "西安", en: "Xi'an"),
        Region(code: "CN-370200", zh: "青岛", en: "Qingdao"),
        Region(code: "CN-120000", zh: "天津", en: "Tianjin"),
    ]

    /// The name people see. A code that is not in the table (set elsewhere) is 其他地区.
    static func name(_ code: String, english: Bool) -> String {
        guard let r = all.first(where: { $0.code == code }) else { return english ? "Other region" : "其他地区" }
        return english ? r.en : r.zh
    }

    /// The search in the region sheet: by name, in either language.
    static func find(_ query: String) -> [Region] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return all }
        return all.filter { $0.zh.contains(q) || $0.en.localizedCaseInsensitiveContains(q) }
    }
}
