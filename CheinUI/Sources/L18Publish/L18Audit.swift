import CheinDesign
import SwiftUI

/// Audit additions on 发布主题 / 编辑主题. Result cards and confirm dialogs sit on the editor
/// the prototype already drew (`publish-topic.js` PUB_RESULTS / PUB_POPS).
struct L18TopicAuditLayer: View {
    let mode: TopicEditorMode
    let state: String
    let openProjects: () -> Void
    let settle: () -> Void

    var body: some View {
        ZStack {
            if let card = result {
                VStack {
                    card
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinSpace.side)
                    Spacer(minLength: 0)
                }
            }
            if state == "staging" {
                VStack {
                    staging
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinSpace.side)
                    Spacer(minLength: 0)
                }
            }
            if state == "resave" {
                VStack {
                    banner(CheinCopy(zh: "外滩信号塔", en: "Bund Signal Tower"))
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinSpace.side)
                    Spacer(minLength: 0)
                }
            }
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
        .allowsHitTesting(result != nil || dialog != nil || state == "staging" || state == "resave")
    }

    private func banner(_ copy: CheinCopy) -> some View {
        L18Label(copy: copy, style: .subhead, weight: .semibold)
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private var staging: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L18Label(copy: CheinCopy(zh: "老照片", en: "Old photo"), style: .body, weight: .semibold)
            L18Label(copy: CheinCopy(zh: "待编排", en: "Unplaced"), style: .footnote, color: CheinColor.textSecondary)
            L18Label(copy: CheinCopy(zh: "未入章", en: "Not in a chapter"), style: .footnote, color: CheinColor.textSecondary)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private var result: AnyView? {
        guard let spec = resultSpec else { return nil }
        return AnyView(
            L18TopicEdResult(tone: spec.tone, title: spec.title, message: spec.message, why: spec.why) {
                L18TopicEdPill(title: CheinCopy(zh: "我的项目", en: "My projects"), kind: .primary, small: true, action: openProjects)
            }
        )
    }

    private var resultSpec: (tone: L18TopicEdTone, title: CheinCopy, message: CheinCopy, why: CheinCopy?)? {
        let projects = CheinCopy(zh: "请先确认项目列表", en: "Check your project list first")
        switch state {
        case "published-ok":
            return (.ok, CheinCopy(zh: "城市路线已发布", en: "City route published"), CheinCopy(zh: "接下来去招商家承接节点、找俱乐部带团", en: "Next, invite merchants to take the nodes and clubs to lead groups"), nil)
        case "published-fe":
            return (.ok, CheinCopy(zh: "自由探索已发布", en: "Free Explore published"), CheinCopy(zh: "路线已进入你的项目列表", en: "The route is in your project list"), nil)
        case "merchant-ok":
            return (.ok, CheinCopy(zh: "城市路线已发布", en: "City route published"), CheinCopy(zh: "接下来去招商家承接节点、找俱乐部带团", en: "Next, invite merchants to take the nodes and clubs to lead groups"), CheinCopy(zh: "3", en: "3"))
        case "publish-unknown":
            let why = mode == .edit
                ? CheinCopy(zh: "请先确认项目列表", en: "Check your project list first")
                : projects
            return (.wait, CheinCopy(zh: "发布结果待确认", en: "Publish result isn't confirmed yet"), why, CheinCopy(zh: "草稿仍在本机", en: "The draft is still on this device"))
        case "save-unknown", "save-kept":
            return (.wait, CheinCopy(zh: "保存结果待确认", en: "Save result isn't confirmed yet"), CheinCopy(zh: "草稿仍在本机", en: "The draft is still on this device"), nil)
        case "draft-recheck":
            return (.wait, CheinCopy(zh: "已核对上次保存，请再点发布", en: "Last save checked. Tap Publish again."), CheinCopy(zh: "草稿仍在本机", en: "The draft is still on this device"), nil)
        case "draft-fail":
            return (.bad, CheinCopy(zh: "草稿还没有保存到云端", en: "The draft isn't saved to the cloud yet"), CheinCopy(zh: "修改后重试", en: "Edit and try again"), nil)
        case "rejected-unsaved":
            return (.bad, CheinCopy(zh: "审核未通过，修改尚未保存", en: "Not approved, and the edits aren't saved"), CheinCopy(zh: "草稿仍在本机", en: "The draft is still on this device"), nil)
        case "saved-cloud":
            return (.ok, CheinCopy(zh: "草稿已保存到云端", en: "Draft saved to the cloud"), CheinCopy(zh: "草稿已保存到云端", en: "Draft saved to the cloud"), nil)
        case "edit-published":
            return (.ok, CheinCopy(zh: "已发布", en: "Published"), CheinCopy(zh: "这份主题的改动已经发布", en: "Changes to this theme are published"), nil)
        case "edit-local":
            return (.ok, CheinCopy(zh: "已发布", en: "Published"), CheinCopy(zh: "已发布提交时的版本，尚未保存的修改仍在本机", en: "The submitted version is published. Unsaved edits are still on this device"), nil)
        default:
            return nil
        }
    }

    private var dialog: (title: CheinCopy, message: CheinCopy, confirm: CheinCopy, cancel: CheinCopy?, danger: Bool)? {
        switch state {
        case "draft-conflict":
            return (CheinCopy(zh: "另一端草稿已更新", en: "The draft was updated on another device"), CheinCopy(zh: "草稿仍在本机", en: "The draft is still on this device"), CheinCopy(zh: "使用本地草稿", en: "Use local draft"), CheinCopy(zh: "使用已保存版本", en: "Use saved version"), false)
        case "resume-unknown":
            return (CheinCopy(zh: "上次发布结果待确认", en: "The last publish result isn't confirmed yet"), CheinCopy(zh: "请先确认项目列表", en: "Check your project list first"), CheinCopy(zh: "知道了", en: "Got it"), nil, false)
        case "exit-blocked":
            return (CheinCopy(zh: "草稿还没有保存", en: "The draft isn't saved"), CheinCopy(zh: "草稿仍在本机", en: "The draft is still on this device"), CheinCopy(zh: "仍要返回", en: "Go back anyway"), CheinCopy(zh: "继续编辑", en: "Continue editing"), true)
        case "resave":
            return (CheinCopy(zh: "还差一步", en: "One step left"), CheinCopy(zh: "草稿还没有保存到云端", en: "The draft isn't saved to the cloud yet"), CheinCopy(zh: "知道了", en: "Got it"), nil, false)
        case "remap":
            return (CheinCopy(zh: "请重新选择章节", en: "Choose the chapter again"), CheinCopy(zh: "待编排", en: "Unplaced"), CheinCopy(zh: "知道了", en: "Got it"), nil, false)
        case "onsale":
            return (CheinCopy(zh: "发布开售", en: "Publish and put on sale"), CheinCopy(zh: "发布开售", en: "Publish and put on sale"), CheinCopy(zh: "发布", en: "Publish"), CheinCopy(zh: "再看看", en: "Not yet"), false)
        case "publish-warn":
            return (CheinCopy(zh: "发布前提示", en: "Before you publish"), CheinCopy(zh: "第2站没有玩法", en: "Stop 2 has no game"), CheinCopy(zh: "继续发布", en: "Publish anyway"), CheinCopy(zh: "再改改", en: "Keep editing"), false)
        case "copy-notice":
            return (CheinCopy(zh: "复制提醒", en: "Copy reminder"), CheinCopy(zh: "复制提醒", en: "Copy reminder"), CheinCopy(zh: "知道了", en: "Got it"), nil, false)
        default:
            return nil
        }
    }
}
