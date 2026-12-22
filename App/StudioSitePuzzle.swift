import Foundation

/// A local rehearsal key, not proof of presence. Never render the raw archive field:
/// its final non-empty line is reserved for the creator's accepted spellings.
struct StudioSitePuzzle {
    enum Route { case field, archive }

    /// A search candidate is not verified field access. Keep fictional and unbound labels
    /// indoors even when an author adds a city name before the marker.
    static func allowsVisit(_ place: String) -> Bool {
        let value = place.precomposedStringWithCompatibilityMapping.lowercased()
            .components(separatedBy: CharacterSet.whitespacesAndNewlines.union(.controlCharacters)).joined()
        let indoor = ["虚构", "仅查档", "只查档", "仅室内", "示例城", "示例地点", "示例站点",
                      "虚拟地点", "待绑定", "待核实", "未核验", "占位", "测试地点",
                      "fictional", "archiveonly", "archive-only", "placeholder", "examplesite"]
        return !value.isEmpty && !indoor.contains(where: { value.contains($0) })
    }

    let landmark: String
    let evidence: String
    private let answers: Set<String>

    static func issue(for scene: StudioStory.Scene) -> String? {
        if scene.clueA.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
            scene.clueA.trimmingCharacters(in: .whitespacesAndNewlines).contains(where: \.isNewline) {
            return "请用一行填写城市和可搜索的公共地标"
        }
        guard Self(scene: scene) != nil else {
            return "请先写闭场可用的档案证据，再在末行写「答案：3|三」。只写一行答案。"
        }
        return nil
    }

    init?(scene: StudioStory.Scene) {
        guard scene.game == .field, scene.items == "site" else { return nil }
        let place = scene.clueA.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !place.isEmpty, !place.contains(where: \.isNewline) else { return nil }
        var lines = scene.clueB.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard let key = lines.popLast(), !lines.isEmpty,
              lines.allSatisfy({ !$0.hasPrefix("答案") }),
              let split = key.firstIndex(where: { $0 == "：" || $0 == ":" }),
              key[..<split].trimmingCharacters(in: .whitespaces) == "答案" else { return nil }
        let aliases = key[key.index(after: split)...]
            .split(omittingEmptySubsequences: false, whereSeparator: { $0 == "|" || $0 == "｜" })
            .map { Self.normalized(String($0)) }
        guard !aliases.isEmpty, !aliases.contains("") else { return nil }
        landmark = place
        evidence = lines.joined(separator: "\n")
        answers = Set(aliases)
    }

    func accepts(_ answer: String, via route: Route?) -> Bool {
        (route == .archive || (route == .field && Self.allowsVisit(landmark))) && answers.contains(Self.normalized(answer))
    }

    private static func normalized(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.widthInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }
}
