import CheinRoute
import SwiftUI
import CheinDesign

public enum L18Publish {
    /// Contract order. Titles and states are the prototype registrations in proto/pages.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "studio2-public",
            title: "公开",
            states: ["normal", "pass-none", "pass-id", "pass-ask", "pass-wait", "pass-no", "pass-back", "pass-soon", "pass-out", "pass-off", "pass-drop", "check-none", "check-wait", "check-no", "check-back", "check-off", "check-void", "not-live", "region", "confirm", "reason-bad", "live", "more", "swap", "stop", "stopped", "appeal-won", "unknown", "changed", "signed-out", "loading", "error", "closed"]
        ),
        CheinPageSpec(
            id: "studio2-site",
            title: "去现场看过",
            states: ["normal", "all-checked", "expired", "camera-denied", "hours", "closed", "door", "ask", "question", "answer-gone", "done", "no-place", "loading", "error"]
        ),
        CheinPageSpec(
            id: "studio2-results",
            title: "试玩结果",
            states: ["normal", "v1", "v3", "sheet", "compare", "compare-miss", "compare-pending", "loading", "error", "closed", "unpublished"]
        ),
        CheinPageSpec(
            id: "studio2-invite",
            title: "请人试玩",
            states: ["normal", "iv-wait", "iv-one", "iv-two", "iv-many", "iv-full", "iv-qr", "iv-soon", "iv-expired", "iv-withdrawn", "iv-withdrawn-empty", "iv-new", "loading", "error", "iv-not-open"]
        ),
        CheinPageSpec(
            id: "studio2-invite-join",
            title: "试玩邀请",
            states: ["normal", "iv-open", "iv-joined", "iv-many", "iv-full", "iv-unusable", "iv-blocked", "signed-out", "loading", "error", "iv-not-open"]
        ),
        CheinPageSpec(
            id: "studio2-editor",
            title: "故事编辑器",
            states: ["normal", "writing", "insert", "format", "flow", "empty", "loading", "error", "signed-out"]
        ),
        CheinPageSpec(
            id: "studio2-versions",
            title: "版本",
            states: ["normal", "older", "confirm", "restored", "returned", "note-plain", "note-moved", "appeal", "appeal-sent", "appeal-withdrawn", "appeal-accepted", "appeal-refused", "in-review", "single", "loading", "error", "closed"]
        ),
        CheinPageSpec(
            id: "studio2-place",
            title: "选地点",
            states: ["normal", "moving", "searching", "empty", "offline", "loading", "error", "signed-out"]
        ),
        CheinPageSpec(
            id: "publish-template",
            title: "创建节点玩法",
            states: ["normal", "loading", "error", "empty", "failed", "signed-out"]
        ),
        CheinPageSpec(
            id: "template-editor",
            title: "编辑玩法模板",
            states: ["normal", "loading", "error", "draft", "submitting", "review", "rejected", "failed", "signed-out", "load-access", "load-invalid", "load-op", "f-empty", "f-focused", "f-filled", "f-error", "f-loading"]
        ),
        CheinPageSpec(
            id: "publish-activity",
            title: "发布活动",
            states: ["normal", "step2", "step3", "identity", "no-permission", "submitting", "success", "review", "failed", "checking", "loading", "error", "signed-out", "updated", "net-fail", "load-error", "editing", "tpl-loading", "tpl-error", "tpl-empty", "collab-error", "collab-empty", "collab-more"]
        ),
        CheinPageSpec(
            id: "publish-topic",
            title: "发布主题",
            states: ["normal", "step2", "step3", "loading", "draft", "submitting", "review", "rejected", "failed", "signed-out", "published-ok", "published-fe", "merchant-ok", "publish-unknown", "save-unknown", "save-kept", "draft-recheck", "draft-fail", "rejected-unsaved", "saved-cloud", "draft-conflict", "resume-unknown", "exit-blocked", "resave", "remap", "onsale", "publish-warn", "copy-notice", "staging", "f-empty", "f-focused", "f-filled", "f-error", "f-loading"]
        ),
        CheinPageSpec(
            id: "project-edit",
            title: "编辑主题",
            states: ["normal", "step3", "loading", "error", "no-permission", "submitting", "review", "rejected", "published", "off-shelf", "draft", "edit-published", "edit-local", "merchant-ok", "publish-unknown", "save-unknown", "save-kept", "rejected-unsaved", "draft-conflict", "resume-unknown", "exit-blocked", "resave", "remap", "copy-notice", "staging"]
        ),
        CheinPageSpec(
            id: "publish-map",
            title: "地图模式",
            states: ["normal", "empty", "no-permission"]
        ),
        CheinPageSpec(
            id: "topic-pricing",
            title: "确认终价",
            states: ["normal", "loading", "error", "missing-param", "submitting", "saved"]
        ),
        CheinPageSpec(
            id: "topic-pricing-partner",
            title: "合作方",
            states: ["normal", "loading", "error", "missing-param", "live"]
        ),
        CheinPageSpec(
            id: "topic-merchant-info",
            title: "主题",
            states: ["normal", "loading", "error", "missing-param", "signed-out", "no-permission", "done", "closed", "rejected", "live"]
        ),
        CheinPageSpec(
            id: "topic-merchant-apply",
            title: "商家报名",
            states: ["normal", "loading", "error", "signed-out", "not-merchant", "missing-param", "submitting", "success", "review", "live"]
        ),
        CheinPageSpec(
            id: "game-import",
            title: "导入游戏",
            states: ["normal", "filled", "reading", "checking", "ready", "confirm", "failed", "done", "signed-out", "f-empty", "f-focused", "f-filled", "f-error", "f-loading"]
        ),
        CheinPageSpec(
            id: "ar-import",
            title: "导入 AR 模型",
            states: ["normal", "filled", "reading", "checking", "ready", "confirm", "failed", "done", "signed-out"]
        )
    ]
}

public struct L18PublishScreen: View {
    public var pageID: String
    public var state: String
    @Environment(\.l18PopAction) private var popAction
    @Environment(\.isPresented) private var isPresented
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.dismiss) private var dismiss

    private let params: [String: String]
    /// publish-activity's banner in a picture; the page itself sets it from a send.
    private var answer: L18ActivityAnswer = .refused
    /// publish-activity's pop-up in a picture (step 2's cover menu, step 3's partner sheet).
    private var opens: PublishActivityScreen.Sheet?
    /// publish-activity in a picture: sent from step 3.
    private var sends = false

    public init(pageID: String, state: String, params: [String: String] = [:]) {
        var state: String = state
        var params: [String: String] = params
        #if DEBUG
        // `<page>@live` (CheinHost picture states, host-states.txt): the live page with scripted answers.
        if state.hasPrefix("live"), Self.liveHostPages.contains(pageID) {
            let picture: String = state
            L18PublishLiveSample.install()
            if pageID != "publish-map" { state = "normal" }
            if pageID == "template-editor" {
                // live-adopt: 应用 a library template (the copied draft); live-adopt-unknown: its answer not known yet.
                params = picture == "live-adopt" ? ["from": "12"] : picture == "live-adopt-unknown" ? ["from": "13"] : ["id": "12", "scope": "my"]
            }
            if pageID == "project-edit" { params = ["topicId": "12"] }
            if pageID == "publish-activity", picture == "live-cover" || picture == "live-partner" {
                // Steps 2 and 3 with their pop-up open: each presents from its own pushed page.
                state = picture == "live-cover" ? "step2" : "step3"
                opens = picture == "live-cover" ? .cover : .collab
            } else if pageID == "publish-activity", picture == "live-sent" {
                state = "step3"
                sends = true
            } else if pageID == "publish-activity", picture != "live" {
                // live-lost: the send's answer never came; live-earlier: an earlier send had stored its event.
                state = "failed"
                answer = picture == "live-earlier" ? .earlier : .lost
            }
        }
        #endif
        self.params = params
        self.pageID = pageID
        self.state = state
    }

    #if DEBUG
    static let liveHostPages: Set<String> = ["publish-topic", "project-edit", "template-editor", "publish-activity", "publish-map"]
    #endif

    public var body: some View {
        // Preserve an explicit L18 push. A NavigationStack destination must pop before the frame.
        CheinNavigationRoot { page }
            .environment(\.l18PopAction, popAction ?? (isPresented ? L18PopAction(run: { dismiss() }) : nil))
            // An editor leaves through its Cancel, which asks before dropping edits; every other page has the system back.
            .navigationBarBackButtonHidden(L18Publish.isEditor(pageID))
    }

    static func editActivityID(_ params: [String: String]) -> Int? {
        params["activityId"].flatMap { Int($0) }.flatMap { $0 > 0 ? $0 : nil }
    }

    @ViewBuilder private var page: some View {
        switch pageID {
        case "publish-template", "template-editor":
            if pageID == "template-editor", params["from"] == "story" {
                // 创建玩法 from a story: the native editor saves (`l18SaveTemplate`) and hands the template back.
                TemplateEditorScreen(state: state, from: "story")
            } else if pageID == "template-editor", CheinData.resolve(L18PublishData.self) != nil,
                      let editID = L18PublishScreen.ownTemplateID(params) {
                // Editing one of the author's own templates: read into the native form (`l18LoadTemplate`); the save
                // sends back what the form changed and every other field as the server had it.
                TemplateEditorScreen(state: state, editID: editID)
            } else if pageID == "template-editor", CheinData.resolve(L18PublishData.self) != nil,
                      L18PublishScreen.adoptsTemplate(params), params["game"] == nil {
                // 应用 a library template (`from`, its library id): the server copies it into a draft of this account
                // (`l18AdoptTemplate`) and the native editor opens on that draft. No library id: not found. 复制为新模板
                // of an own template is no adoption: template-detail copies it and opens it with `id` and `scope=my`.
                if let sourceID = L18PublishScreen.adoptSourceID(params) {
                    TemplateEditorScreen(state: state, adoptID: sourceID)
                } else {
                    TemplateEditorScreen(state: "load-invalid")
                }
            } else if CheinData.resolve(L18PublishData.self) != nil, !L18PublishScreen.adoptsTemplate(params) {
                // A new template (我的模板, 发布 › 模板): the approved intro, then the native editor (人数 and 时长 are no
                // longer asked, owner 2026-10-10).
                if pageID == "publish-template" {
                    PublishTemplateScreen(state: state)
                } else {
                    TemplateEditorScreen(state: state)
                }
            } else if let sessionPage, CheinData.resolve(L18PublishData.self) != nil,
               let path = CheinSessionPage.path(for: "publish-template") {
                // An imported game (`game`) keeps the app's flow.
                sessionPage(path).id(path)
            } else if pageID == "publish-template" {
                PublishTemplateScreen(state: state)
            } else {
                TemplateEditorScreen(state: state)
            }
        case "publish-activity":
            // 我的项目 › 编辑 names the event in `activityId` (a club's `id` is no event).
            PublishActivityScreen(state: state, answer: answer, opens: opens, sends: sends,
                                  editID: CheinData.resolve(L18PublishData.self) == nil ? nil : L18PublishScreen.editActivityID(params))
        case "publish-topic":
            if let topicID = L18TopicSend.topicID(params), CheinData.resolve(L18PublishData.self) != nil {
                // An existing route (`topicId`): its edit detail, sent through the same editor.
                TopicEditorScreen(mode: .edit, state: state, topicID: topicID)
            } else {
                TopicEditorScreen(mode: .publish, state: state, initialName: params["name"] ?? "", initialColor: params["color"] ?? "", initialDesc: params["desc"] ?? "")
            }
        case "project-edit":
            if CheinData.resolve(L18PublishData.self) != nil {
                // Live: the route's own edit detail through the same `topicId` path as publish-topic, never the
                // sample route; without an id, the account's own projects.
                if let topicID = L18PublishScreen.editTopicID(params) {
                    TopicEditorScreen(mode: .edit, state: state, topicID: topicID)
                } else {
                    CheinRoutedPage(id: "my-projects", state: state)
                }
            } else {
                TopicEditorScreen(mode: .edit, state: state)
            }
        case "publish-map":
            PublishMapScreen(state: state)
        case "topic-pricing":
            TopicPricingScreen(state: state)
        case "topic-pricing-partner":
            TopicPricingPartnerScreen(state: state, params: params)
        case "topic-merchant-info":
            TopicMerchantInfoScreen(state: state, params: params)
        case "topic-merchant-apply":
            TopicMerchantApplyScreen(state: state, params: params)
        case "game-import":
            if let sessionPage, CheinSessionPage.gameImportLive {
                // QA-175: the prototype form has no write; the app's import posts api/external-game/submissions.
                sessionPage(CheinSessionPage.externalGameImport).id(CheinSessionPage.externalGameImport)
            } else {
                GameImportScreen(state: state)
            }
        case "ar-import":
            ARModelImportScreen(state: state)
        case "studio2-site":
            Studio2SiteScreen(state: state, params: params)
        case "studio2-results":
            Studio2ResultsScreen(state: state, params: params)
        case "studio2-invite":
            Studio2InviteScreen(state: state, params: params)
        case "studio2-invite-join":
            Studio2InviteJoinScreen(state: state, params: params)
        case "studio2-editor":
            Studio2EditorScreen(state: state, params: params)
        case "studio2-versions":
            Studio2VersionsScreen(state: state, params: params)
        case "studio2-place":
            Studio2PlaceScreen(state: state, params: params)
        case "studio2-public":
            Studio2PublicScreen(state: state, params: params)
        default:
            CheinRoutedPage(id: pageID, state: state) { Color.clear.cheinGround(.content) }
        }
    }
}

extension L18PublishScreen {
    /// `template-editor` for one of the author's own templates: `id` (digits, or a lane id such as `live-template-12`)
    /// with `scope=my`. Nil for anything else.
    static func ownTemplateID(_ params: [String: String]) -> Int? {
        guard params["scope"] == "my", params["from"] == nil, let raw = params["id"]?.trimmingCharacters(in: .whitespaces) else { return nil }
        if let value = Int(raw), value > 0 { return value }
        guard raw.hasPrefix("live-"), let last = raw.split(separator: "-").last, let value = Int(last), value > 0 else { return nil }
        return value
    }

    /// A template made from another one (`from` a library template, `copy`) or from an imported game (`game`).
    static func adoptsTemplate(_ params: [String: String]) -> Bool {
        params["from"] != nil || params["copy"] != nil || params["game"] != nil
    }

    /// The library id of the template 应用 adopts: `from` as digits or a library lane id (`live-12`). Nil for a story
    /// (`from=story`), an imported game, an id the server never listed, and anything from my own templates
    /// (`copy`, `live-template-…`): their numbers are member-template ids, which name other templates in the library.
    nonisolated static func adoptSourceID(_ params: [String: String]) -> Int? {
        guard params["game"] == nil, params["copy"] == nil,
              let raw = params["from"]?.trimmingCharacters(in: .whitespaces), raw != "story" else { return nil }
        if let value = Int(raw), value > 0 { return value }
        guard raw.hasPrefix("live-"), !raw.hasPrefix("live-template-"), let last = raw.split(separator: "-").last, let value = Int(last), value > 0 else { return nil }
        return value
    }

    /// The route `project-edit` opens with live data: `topicId`, a numeric `id`, or a 我的项目 lane id
    /// (`live-topic-12`). Nil for anything else.
    static func editTopicID(_ params: [String: String]) -> Int? {
        if let id = L18TopicSend.topicID(params) { return id }
        guard params["clubId"] == nil, let raw = params["id"], raw.hasPrefix("live-topic-") else { return nil }
        let digits: String = String(raw.dropFirst("live-topic-".count))
        guard let value = Int(digits), value > 0 else { return nil }
        return value
    }
}
