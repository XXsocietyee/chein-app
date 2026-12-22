import Foundation

/// studio2-public: the regions an author can choose, by name. The only table of region codes on this page.
///
/// The server takes `CN` or `CN-` plus six digits and compares the whole code with the city a player filled in
/// themselves (never GPS: this page does not read the position). Backend confirmed (review on #760, 12-22): every
/// city uses its city-level code, the four municipalities too (Shanghai 310100, not 310000). A release written
/// with an old municipality code is read as that city and sent with the city code on the next change.
enum Studio2PublicRegions {
    struct Region: Identifiable, Equatable {
        var code: String
        var zh: String
        var en: String
        var id: String { code }
    }

    static let all: [Region] = [
        Region(code: "CN", zh: "全国", en: "All of China"),
        Region(code: "CN-310100", zh: "上海", en: "Shanghai"),
        Region(code: "CN-110100", zh: "北京", en: "Beijing"),
        Region(code: "CN-440100", zh: "广州", en: "Guangzhou"),
        Region(code: "CN-440300", zh: "深圳", en: "Shenzhen"),
        Region(code: "CN-330100", zh: "杭州", en: "Hangzhou"),
        Region(code: "CN-320500", zh: "苏州", en: "Suzhou"),
        Region(code: "CN-320100", zh: "南京", en: "Nanjing"),
        Region(code: "CN-510100", zh: "成都", en: "Chengdu"),
        Region(code: "CN-500100", zh: "重庆", en: "Chongqing"),
        Region(code: "CN-420100", zh: "武汉", en: "Wuhan"),
        Region(code: "CN-610100", zh: "西安", en: "Xi'an"),
        Region(code: "CN-370200", zh: "青岛", en: "Qingdao"),
        Region(code: "CN-120100", zh: "天津", en: "Tianjin"),
    ]

    /// Old province-level codes of the four municipalities, read as their city.
    static let legacy: [String: String] = [
        "CN-310000": "CN-310100", "CN-110000": "CN-110100", "CN-120000": "CN-120100", "CN-500000": "CN-500100",
    ]

    /// The code to show and to send for `code`: an old municipality code becomes its city code.
    static func current(_ code: String) -> String { legacy[code] ?? code }

    /// The name people see. A code that is not in the table (set elsewhere) is 其他地区.
    static func name(_ code: String, english: Bool) -> String {
        guard let r = all.first(where: { $0.code == current(code) }) else { return english ? "Other region" : "其他地区" }
        return english ? r.en : r.zh
    }

    /// The search in the region sheet: by name, in either language.
    static func find(_ query: String) -> [Region] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return all }
        return all.filter { $0.zh.contains(q) || $0.en.localizedCaseInsensitiveContains(q) }
    }
}
