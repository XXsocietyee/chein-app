import CheinDesign
import SwiftUI

/// Audit additions on 发布主题 / 编辑主题: confirm dialogs over the editor (`publish-topic.js` PUB_POPS), texts as the
/// prototype has them.
struct L18TopicAuditLayer: View {
    let mode: TopicEditorMode
    let state: String
    let openProjects: () -> Void
    let settle: () -> Void

    var body: some View {
        ZStack {
            if let dialog {
                L18TopicEdDialog(
                    title: dialog.title,
                    message: dialog.message,
                    confirm: dialog.confirm,
                    cancel: dialog.cancel,
                    danger: dialog.danger,
                    onConfirm: settle,
                    onCancel: settle
                )
            }
        }
        .allowsHitTesting(dialog != nil)
    }

    /// Prototype PUB_POPS: each title with its own message.
    private var dialog: (title: CheinCopy, message: CheinCopy, confirm: CheinCopy, cancel: CheinCopy?, danger: Bool)? {
        switch state {
        case "draft-conflict":
            return (CheinCopy(zh: "另一端草稿已更新", en: "The draft was updated on another device"),
                    CheinCopy(zh: "其他设备上的草稿已更新，是否用本机草稿覆盖？", en: "The draft changed on another device. Replace it with the draft on this device?"),
                    CheinCopy(zh: "使用本地草稿", en: "Use local draft"), CheinCopy(zh: "使用已保存版本", en: "Use saved version"), false)
        case "resume-unknown":
            return (CheinCopy(zh: "上次发布结果待确认", en: "The last publish result isn't confirmed yet"),
                    CheinCopy(zh: "是否保留本机草稿，或使用当前已保存版本？", en: "Keep the draft on this device, or use the saved version?"),
                    CheinCopy(zh: "使用本地草稿", en: "Use local draft"), CheinCopy(zh: "使用已保存版本", en: "Use saved version"), false)
        case "exit-blocked":
            return (CheinCopy(zh: "草稿还没有保存", en: "The draft isn't saved"),
                    CheinCopy(zh: "本机存储空间可能不足，直接返回会丢失本次修改。", en: "This device may be low on storage. Going back now loses these edits."),
                    CheinCopy(zh: "仍要返回", en: "Go back anyway"), CheinCopy(zh: "继续编辑", en: "Continue editing"), true)
        case "resave":
            return (CheinCopy(zh: "还差一步", en: "One step left"),
                    CheinCopy(zh: "「外滩信号塔」要重新打开玩法，点一次保存，才能和这一章的设置一起用", en: "Open the game of “Bund Signal Tower” again and save once, so it works with this chapter’s settings"),
                    CheinCopy(zh: "知道了", en: "Got it"), nil, false)
        case "remap":
            return (CheinCopy(zh: "请重新选择章节", en: "Choose the chapter again"),
                    CheinCopy(zh: "设施1：引用的幕已删除，请重新选择", en: "Facility 1: the scene it used was deleted. Choose again."),
                    CheinCopy(zh: "知道了", en: "Got it"), nil, false)
        case "onsale":
            return (CheinCopy(zh: "发布开售", en: "Publish and put on sale"),
                    CheinCopy(zh: "票价发布后锁定，玩家即可购票。确认发布？", en: "Prices lock once published and players can buy tickets. Publish?"),
                    CheinCopy(zh: "发布", en: "Publish"), CheinCopy(zh: "再看看", en: "Not yet"), false)
        case "publish-warn":
            return (CheinCopy(zh: "发布前提示", en: "Before you publish"), CheinCopy(zh: "第2站没有玩法", en: "Stop 2 has no game"),
                    CheinCopy(zh: "继续发布", en: "Publish anyway"), CheinCopy(zh: "再改改", en: "Keep editing"), false)
        case "copy-notice":
            return (CheinCopy(zh: "复制提醒", en: "Copy reminder"),
                    CheinCopy(zh: "复制后需要重新选择：归零挑战需重新选择挑战节点、节点玩法资源绑定", en: "After copying, choose again: the reset challenge’s challenge stop and the stops’ game resources"),
                    CheinCopy(zh: "知道了", en: "Got it"), nil, false)
        default:
            return nil
        }
    }
}

/// Prototype PUB_RESULTS (`resultCard`), `staging` and `resave`: a card in the page under the title. Each message is
/// the prototype's `sub`; the box under it (`why`) only where the prototype has a sentence for it.
struct L18TopicAuditResult: View {
    let mode: TopicEditorMode
    let state: String
    /// Chapters on the page (`merchant-ok`: "N 个章节").
    let chapters: Int
    let openProjects: () -> Void

    static func shows(_ state: String) -> Bool {
        state == "staging" || state == "resave" || spec(state, mode: .publish, chapters: 0) != nil
    }

    var body: some View {
        if state == "staging" {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L18Label(copy: CheinCopy(zh: "老照片", en: "Old photo"), style: .body, weight: .semibold)
                L18Label(copy: CheinCopy(zh: "待编排 · 未入章", en: "Unplaced · not in a chapter"), style: .footnote, color: CheinColor.textSecondary)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
        } else if state == "resave" {
            L18Label(copy: CheinCopy(zh: "外滩信号塔", en: "Bund Signal Tower"), style: .subhead, weight: .semibold)
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
        } else if let spec = Self.spec(state, mode: mode, chapters: chapters) {
            L18TopicEdResult(tone: spec.tone, title: spec.title, message: spec.message, why: spec.why) {
                L18TopicEdPill(title: CheinCopy(zh: "我的项目", en: "My projects"), kind: .secondary, small: true, action: openProjects)
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    static func spec(_ state: String, mode: TopicEditorMode, chapters: Int) -> (tone: L18TopicEdTone, title: CheinCopy, message: CheinCopy, why: CheinCopy?)? {
        let kept = CheinCopy(zh: "草稿仍在本机", en: "The draft is still on this device")
        let inProjects = CheinCopy(zh: "已存草稿，可在「我的项目」继续编辑", en: "Draft saved. Keep editing it in My projects.")
        switch state {
        case "published-ok":
            return (.ok, CheinCopy(zh: "城市路线已发布", en: "City route published"), CheinCopy(zh: "接下来去招商家承接节点、找俱乐部带团。", en: "Next, invite merchants to take the stops and clubs to lead groups."), nil)
        case "published-fe":
            return (.ok, CheinCopy(zh: "自由探索已发布", en: "Free Explore published"), CheinCopy(zh: "路线已进入你的项目列表。", en: "The route is in your project list."), nil)
        case "merchant-ok":
            let count: Int = chapters > 0 ? chapters : 2
            return (.ok, CheinCopy(zh: "城市路线已发布", en: "City route published"), CheinCopy(zh: "路线已进入你的项目列表。", en: "The route is in your project list."),
                    CheinCopy(zh: "\(count) 个章节", en: count == 1 ? "1 chapter" : "\(count) chapters"))
        case "publish-unknown":
            let why: CheinCopy = mode == .edit
                ? CheinCopy(zh: "发布结果暂时无法确认，请到项目列表确认原主题。采用已保存版本前不会再次发布，本地草稿已保留。",
                            en: "The result can't be confirmed yet. Check the original topic in your project list. Nothing is published again before you use the saved version; the local draft is kept.")
                : CheinCopy(zh: "发布结果暂时无法确认，请到项目列表确认。为避免重复创建，当前草稿不会再次发布，内容仍在本机。",
                            en: "The result can't be confirmed yet. Check your project list. To avoid a duplicate, this draft won't be published again; it stays on this device.")
            return (.bad, CheinCopy(zh: "发布结果待确认", en: "Publish result isn't confirmed yet"), CheinCopy(zh: "请先确认项目列表", en: "Check your project list first"), why)
        case "save-unknown":
            return (.wait, CheinCopy(zh: "保存结果待确认", en: "Save result isn't confirmed yet"),
                    CheinCopy(zh: "原保存输入和当前修改均已保留，请再次核对", en: "Both the saved input and your current edits are kept. Check them again."), kept)
        case "save-kept":
            return (.wait, CheinCopy(zh: "保存结果待确认", en: "Save result isn't confirmed yet"), CheinCopy(zh: "草稿已存本机，可重试", en: "The draft is on this device. Try again."), kept)
        case "draft-recheck":
            return (.ok, CheinCopy(zh: "已核对上次保存，请再点发布", en: "Last save checked. Tap Publish again."), inProjects, nil)
        case "draft-fail":
            return (.bad, CheinCopy(zh: "草稿还没有保存到云端", en: "The draft isn't saved to the cloud yet"), CheinCopy(zh: "修改后重试", en: "Edit and try again"), kept)
        case "rejected-unsaved":
            return (.bad, CheinCopy(zh: "审核未通过，修改尚未保存", en: "Not approved, and the edits aren't saved"), CheinCopy(zh: "内容仍保留，可以修改后重新提交。", en: "Your content is kept. Edit it and submit again."), nil)
        case "saved-cloud":
            return (.ok, CheinCopy(zh: "草稿已保存到云端", en: "Draft saved to the cloud"), inProjects, nil)
        case "edit-published":
            return (.ok, CheinCopy(zh: "已发布", en: "Published"), CheinCopy(zh: "这份主题的改动已经发布。", en: "The changes to this topic are published."), nil)
        case "edit-local":
            return (.ok, CheinCopy(zh: "已发布", en: "Published"), CheinCopy(zh: "已发布提交时的版本；后续修改仍在本机，请继续编辑后另行保存。", en: "The submitted version is published. Later edits are still on this device; keep editing and save them separately."), nil)
        default:
            return nil
        }
    }
}
