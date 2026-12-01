import Foundation

/// MP pages/publish/fabu/index.js:115-118 `STORY_ADD_ITEMS` and theme-cast.js:9, 68-74: the story editor's one 「添加」 bar —
/// 段落 / [对白, only while the cast switch is on, right after 段落] / 图片 (a group: pick the layout first) / 音频 / 玩法 /
/// 分支 / 分割线. 「玩法」 inserts a located node, or a story game in an opening chapter (fabu index.js:2096-2097).
public enum ProjectEditStoryAddBar {
    public enum Item: String, CaseIterable, Equatable, Sendable {
        case text, line, gallery, audio, play, branch, divider
        /// Catalog key for the bar label (段落 / 对白 / 图片 / 音频 / 玩法 / 分支 / 分割线).
        public var labelKey: String { "projectEdit.add." + rawValue }
    }

    /// The bar in MP order. 对白 appears only when the topic's cast switch is on.
    public static func items(castOn: Bool) -> [Item] {
        castOn ? [.text, .line, .gallery, .audio, .play, .branch, .divider] : [.text, .gallery, .audio, .play, .branch, .divider]
    }

    /// MP `castOn`: `castConfig.enabled === true` (object or JSON string). Anything else is off.
    public static func castOn(_ draft: ProjectEditDraft) -> Bool {
        ProjectEditCastClues.root(draft.preserved[ProjectEditCastClues.key])?["enabled"] == .bool(true)
    }

    /// MP `STORY_GALLERY_LAYOUTS`: 单图 / 双图 / 三图 / 四图.
    public static let galleryLayouts: [(cells: Int, zh: String, en: String)] = [
        (1, "单图", "One image"), (2, "双图", "Two images"), (3, "三图", "Three images"), (4, "四图", "Four images")
    ]

    public struct Speaker: Equatable, Identifiable, Sendable {
        public let value: String
        public let zh: String
        public let en: String
        public var id: String { value }
        public var isNarrator: Bool { value == "narrator" }
    }

    /// MP story-cast.js `speakerOptions`: each cast member (blank name → 未命名角色), then 旁白, then 玩家.
    public static func speakers(_ draft: ProjectEditDraft) -> [Speaker] {
        let members = ProjectEditCastClues.root(draft.preserved[ProjectEditCastClues.key])?["cast"]?.array ?? []
        var rows: [Speaker] = members.compactMap { raw in
            guard let member = raw.object, let id = member["id"]?.text, !id.isEmpty else { return nil }
            let name = (member["name"]?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return Speaker(value: id, zh: name.isEmpty ? "未命名角色" : name, en: name.isEmpty ? "Unnamed character" : name)
        }
        rows.append(Speaker(value: "narrator", zh: "旁白", en: "Narrator"))
        rows.append(Speaker(value: "player", zh: "玩家", en: "Player"))
        return rows
    }

    /// An image group with the chosen layout and no images yet (empty cells are never saved).
    public static func galleryBlock(layout: Int) -> ProjectEditBlock {
        var block = ProjectEditRichStoryContract.defaultBlock(.gallery)
        block.setField("layout", .number(Decimal(min(max(layout, 1), 4))))
        return block
    }

    /// A 对白 block for the picked speaker. 旁白 is a plain paragraph instead (MP `onStorySpeakerPick`).
    public static func lineBlock(speaker: String) -> ProjectEditBlock {
        var block = ProjectEditRichStoryContract.defaultBlock(.line)
        block.setField("speaker", .string(speaker))
        return block
    }
}
