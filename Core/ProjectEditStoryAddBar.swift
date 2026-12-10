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

/// Painted 图片组 (`fabu/index.wxml` story-gallery). Layouts are only 1–4. Cells are the trimmed urls padded out to that layout.
public enum ProjectEditStoryGalleryPaint {
    /// `galleryLayoutOf`: an integer from 1 to 4, otherwise 1. A string `"1"`…`"4"` counts; anything else does not.
    public static func layout(_ raw: ProjectEditJSON?) -> Int {
        if let number = raw?.integer, (1...4).contains(number) { return number }
        if let text = raw?.text, let number = Int(text), String(number) == text, (1...4).contains(number) { return number }
        return 1
    }

    /// `storyGalleryCells`: one slot per cell. An empty string is the 选图 cell.
    public static func cells(images: [ProjectEditJSON], layout raw: ProjectEditJSON?) -> [String] {
        let count = layout(raw)
        let urls = images.compactMap { item -> String? in
            let url = (item.object?["url"]?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return url.isEmpty ? nil : url
        }.prefix(count)
        return urls + Array(repeating: "", count: count - urls.count)
    }

    /// `fillGalleryCell`: replace a filled slot, or append when the tapped slot is still empty. A blank url is refused.
    public static func filling(images: [ProjectEditJSON], layout raw: ProjectEditJSON?, index: Int, url: String) -> [[String: ProjectEditJSON]]? {
        let count = layout(raw)
        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (0..<count).contains(index), !trimmed.isEmpty else { return nil }
        var cells: [[String: ProjectEditJSON]] = images.compactMap { item in
            let url = (item.object?["url"]?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return url.isEmpty ? nil : ["url": .string(url)]
        }
        if cells.count > count { cells = Array(cells.prefix(count)) }
        if index < cells.count { cells[index] = ["url": .string(trimmed)] }
        else { cells.append(["url": .string(trimmed)]) }
        return cells
    }

    /// The caption input is `maxlength="200"`. An empty value is removed.
    public static func caption(_ raw: String) -> String? {
        let text = String(raw.prefix(200))
        return text.isEmpty ? nil : text
    }
}

/// Painted 分支任务 card (`fabu/index.wxml` story-branch) and the branch stage of the player preview (`_storyPvView`).
public enum ProjectEditStoryBranchPaint {
    public static let letters = ["A", "B", "C"]
    public struct Row: Equatable, Sendable {
        public var letter: String
        /// Card line. An empty stored option paints 选项.
        public var text: String
        /// `storyBranchToLabel[to]`, or the raw `to` when that chapter is not in the list.
        public var destination: String
        /// Preview line. An empty stored option paints 选项 A / 选项 B / 选项 C.
        public var preview: String
        /// The card line is the 选项 placeholder of an empty stored option (painted in the tertiary tone).
        public var isPlaceholder: Bool { text == "选项" }
    }

    /// The card uses `block.content || '写一个问题'` (empty string only).
    public static func cardQuestion(_ content: String) -> String {
        content.isEmpty ? "写一个问题" : content
    }

    /// The preview trims, then uses the same placeholder.
    public static func previewTitle(_ content: String) -> String {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "写一个问题" : trimmed
    }

    public static func rows(options: [ProjectEditJSON], chapterCount: Int, currentIndex: Int) -> [Row] {
        options.prefix(letters.count).enumerated().map { index, raw in
            let option = raw.object ?? [:]
            let stored = option["text"]?.text ?? ""
            let letter = letters[index]
            return Row(
                letter: letter,
                text: stored.isEmpty ? "选项" : stored,
                destination: destination(option["to"]?.text ?? "", chapterCount: chapterCount, currentIndex: currentIndex),
                preview: stored.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "选项 " + letter : stored.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }
    }

    /// `继续本章` / `结束本章` / `跳到第 N 章` for every chapter except the one being edited.
    public static func destination(_ to: String, chapterCount: Int, currentIndex: Int) -> String {
        if to == "continue" { return "继续本章" }
        if to == "end" { return "结束本章" }
        if to.hasPrefix("chapter:"), let number = Int(to.dropFirst("chapter:".count)),
           number >= 1, number <= chapterCount, number != currentIndex + 1 {
            return "跳到第 \(number) 章"
        }
        return to
    }
}
