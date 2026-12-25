import CheinRoute
import SwiftUI
import CheinDesign

// MARK: - my-projects › 模板 (u3, 12-22): data
//
// The mini-program's 模板 tab (chengyinhub-xcx/subpackageA/pages/myproject, `tplList` + `topicTemplates`) with the
// words of `utils/template-market.js` (`marketView`) and `utils/audit-timeline.js` (`templateTarget`).
// Prototype: proto/pages/zzzzzz-u3/my-projects-templates.js.

/// Off: the 模板 tab and my-templates show the pages built from the approved HTML (owner, 12-22).
enum U3MyProjectsTemplatesGate {
    static let enabled = false
}

/// Writes whose backend endpoint exists but which have no writer in Core (`L17LiveProjectAction`) yet.
/// One switch per feature, off outside DEBUG (hand-off README rule 6).
enum U3MyProjectsTemplatesCapability {
    /// `POST /api/template/{id}/market-submit` (提交广场).
    static var marketSubmit: Bool { debugOnly }
    /// `POST /api/template/updateLibraryStatus` status 2 (撤回广场审核).
    static var marketWithdraw: Bool { debugOnly }
    /// `GET /api/audit/timeline` + appeal for TEMPLATE / TEMPLATE_LIBRARY (审核记录, 申诉).
    static var auditTimeline: Bool { debugOnly }
    /// Market words and ops need `marketTemplateId` / `marketStatus` on the my-list row (not in `L17LiveProject`).
    static var marketFields: Bool { debugOnly }

    private static var debugOnly: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }
}

/// 个人审核 (`draftStatus` / `status` / `checkStatus`).
enum U3MyProjectsTemplatesPersonal: Equatable {
    case draft, review, approved, rejected, unknown
    /// Live `offline`: approved, then taken down (the old card's 已下架).
    case offline

    /// `_statusShort` (owner 11-09: 「通过」两个字就好).
    var word: CheinCopy {
        switch self {
        case .draft: L17Copy("草稿", "Draft")
        case .review: L17Copy("审核中", "In review")
        case .approved: L17Copy("通过", "Approved")
        case .rejected: L17Copy("未通过", "Not approved")
        case .unknown: L17Copy("待确认", "Unconfirmed")
        case .offline: L17Copy("已下架", "Taken down")
        }
    }
}

/// 广场 (`marketTemplateId` / `marketStatus`).
enum U3MyProjectsTemplatesMarket: Equatable {
    case notSubmitted, pending, online, resubmit, delisted

    /// `_marketText`.
    var word: CheinCopy {
        switch self {
        case .notSubmitted: L17Copy("未提交广场", "Not on the square")
        case .pending: L17Copy("广场审核中", "Square review")
        case .online: L17Copy("广场已上架", "On the square")
        case .delisted: L17Copy("广场已下架", "Off the square")
        case .resubmit: L17Copy("广场需重新提交", "Resubmit to square")
        }
    }
}

/// The card's actions, in the mini-program's order.
enum U3MyProjectsTemplatesOp: String, Identifiable, Equatable {
    case submit, withdraw, takeOff, putOn, audit, edit, delete

    var id: String { rawValue }

    var title: CheinCopy {
        switch self {
        case .submit: L17Copy("提交广场", "Submit to square")
        case .withdraw: L17Copy("撤回广场审核", "Withdraw review")
        case .takeOff: L17Copy("从广场下架", "Take off square")
        case .putOn: L17Copy("上架广场", "Put on square")
        case .audit: L17Copy("审核记录", "Review history")
        case .edit: L17Copy("编辑", "Edit")
        case .delete: L17Copy("删除", "Delete")
        }
    }

    var symbol: String {
        switch self {
        case .submit: "arrow.up.circle"
        case .withdraw: "arrow.uturn.backward"
        case .takeOff: "arrow.down.circle"
        case .putOn: "arrow.up.circle"
        case .audit: "clock"
        case .edit: "pencil"
        case .delete: "trash"
        }
    }

    var destructive: Bool { self == .delete }
    /// Writes that show a spinner on the button until the server answers.
    var busy: Bool { [.submit, .withdraw, .putOn].contains(self) }
}

struct U3MyProjectsTemplatesRow: Identifiable, Equatable {
    enum Kind: Equatable {
        /// 主题模板 (a topic saved with 另存为模板).
        case topicTemplate
        /// 节点玩法 from `/api/template/my-list`.
        case game
        /// App only: a web game imported in the app (old 我的模板 › 导入的).
        case imported
    }

    let id: String
    var kind: Kind
    var title: CheinCopy
    var cover: String?
    var symbol: String = "sparkles"
    var personal: U3MyProjectsTemplatesPersonal = .unknown
    /// nil: not known for this row (a live row until Core reads the market fields) — no market word, no market ops.
    var market: U3MyProjectsTemplatesMarket?
    var uses: Int?
    var minutes: Int?
    /// `个人审核：…`
    var reason: CheinCopy?
    /// `广场：…`
    var marketReason: CheinCopy?
    /// Imported games: size or where it is used.
    var note: CheinCopy?
    /// Server template id for live rows.
    var serverID: Int?
    var appealed: Bool = false

    var live: Bool { serverID != nil }

    /// `marketView` `_canSubmitMarket`.
    var canSubmit: Bool { personal == .approved && (market == .notSubmitted || market == .resubmit) }
    /// `_canToggleMarket`.
    var canToggle: Bool { market == .pending || market == .online || ([.approved, .offline].contains(personal) && market == .delisted) }
    /// `auditTimeline.templateTarget`: personal rejection, or a market record sent back or taken down.
    var hasAudit: Bool { personal == .rejected || market == .resubmit || market == .delisted }
    var canAppeal: Bool { (personal == .rejected || market == .resubmit) && !appealed }

    /// The ops row of a 节点玩法 card; the gates hide writes Core cannot send yet.
    var ops: [U3MyProjectsTemplatesOp] {
        guard kind == .game else { return [] }
        var list: [U3MyProjectsTemplatesOp] = []
        if canSubmit, U3MyProjectsTemplatesCapability.marketSubmit || !live { list.append(.submit) }
        if canToggle {
            switch market {
            case .pending: if U3MyProjectsTemplatesCapability.marketWithdraw || !live { list.append(.withdraw) }
            case .online: list.append(.takeOff)
            default: list.append(.putOn)
            }
        }
        if hasAudit, U3MyProjectsTemplatesCapability.auditTimeline || !live { list.append(.audit) }
        // The creator's own template: 编辑 as on the old card (template-editor, scope my).
        list.append(.edit)
        list.append(.delete)
        return list
    }

    /// `N 次引用 · N 分钟` (each part only when the server sent it).
    var meta: CheinCopy? {
        var zh: [String] = []
        var en: [String] = []
        if let uses { zh.append("\(uses) 次引用"); en.append(uses == 1 ? "1 use" : "\(uses) uses") }
        if let minutes, minutes > 0 { zh.append("\(minutes) 分钟"); en.append("\(minutes) min") }
        return zh.isEmpty ? nil : L17Copy(zh.joined(separator: " · "), en.joined(separator: " · "))
    }
}

extension U3MyProjectsTemplatesRow {
    /// A live `/api/project/my` template row. As the old card (`L17Live.project`): `running` is listed on the
    /// square, `offline` was taken down (已下架), so 从广场下架 / 上架广场 stay available. Pending market review,
    /// uses, minutes and reasons are not in `L17LiveProject` yet (listed in the PR), so they are not shown.
    static func live(_ project: L17LiveProject) -> U3MyProjectsTemplatesRow {
        let personal: U3MyProjectsTemplatesPersonal
        let market: U3MyProjectsTemplatesMarket?
        switch project.state {
        case "draft": personal = .draft; market = nil
        case "pending": personal = .review; market = nil
        case "rejected": personal = .rejected; market = nil
        case "running": personal = .approved; market = .online
        case "offline": personal = .offline; market = .delisted
        case "notStarted", "completed": personal = .approved; market = nil
        default: personal = .unknown; market = nil
        }
        return U3MyProjectsTemplatesRow(
            id: "live-template-\(project.id)", kind: .game, title: L17Live.copy(project.title),
            cover: L17Pic.liveRowCover(project.title), personal: personal, market: market, serverID: project.id
        )
    }

    /// A topic kept with 另存为模板 on the 主题 tab (same source as the old tab's `saved`).
    static func topicTemplate(_ project: L17Project) -> U3MyProjectsTemplatesRow {
        U3MyProjectsTemplatesRow(id: project.id, kind: .topicTemplate, title: project.title, cover: project.cover, symbol: project.symbol)
    }
}

#if DEBUG
/// Prototype rows: B44-myproject-template.jpg, then subpackageA-myproject__template.jpg in order, then one card for
/// each other status the page can show, then the imported games of the old 我的模板.
enum U3MyProjectsTemplatesFixtures {
    private static func game(_ id: String, _ zh: String, _ en: String, _ personal: U3MyProjectsTemplatesPersonal,
                             _ market: U3MyProjectsTemplatesMarket, uses: Int, minutes: Int,
                             reason: CheinCopy? = nil, marketReason: CheinCopy? = nil) -> U3MyProjectsTemplatesRow {
        U3MyProjectsTemplatesRow(
            id: id, kind: .game, title: L17Copy(zh, en), cover: L17Pic.routeCity, personal: personal, market: market,
            uses: uses, minutes: minutes, reason: reason, marketReason: marketReason
        )
    }

    static let games: [U3MyProjectsTemplatesRow] = [
        game("u3t-old", "老建筑年份线索", "Old building years", .approved, .online, uses: 8, minutes: 30),
        game("u3t-heat", "上海单人探索·高温末日逃生", "Shanghai solo · Heatwave escape", .approved, .notSubmitted, uses: 0, minutes: 10),
        game("u3t-prefab", "上海单人探索·预制人生", "Shanghai solo · Prefab life", .approved, .notSubmitted, uses: 0, minutes: 10),
        game("u3t-flavor", "上海单人探索·风味巡游", "Shanghai solo · Flavour tour", .approved, .notSubmitted, uses: 0, minutes: 10),
        game("u3t-blind", "闭眼味觉师", "Blind taster", .draft, .notSubmitted, uses: 0, minutes: 5),
        game("u3t-bell", "弄堂寻钟", "Lane bell hunt", .review, .notSubmitted, uses: 0, minutes: 15),
        game("u3t-code", "外滩暗号接头", "Bund passwords", .rejected, .notSubmitted, uses: 0, minutes: 20,
             reason: L17Copy("封面含第三方商标，请更换", "The cover shows a third-party logo; please replace it")),
        game("u3t-film", "苏州河胶片机位", "Suzhou Creek film spots", .approved, .pending, uses: 3, minutes: 25),
        game("u3t-door", "武康路门牌年份", "Wukang Road door years", .approved, .delisted, uses: 12, minutes: 40),
        game("u3t-photo", "思南路拍照时刻", "Sinan Road photo moment", .approved, .resubmit, uses: 0, minutes: 15,
             marketReason: L17Copy("玩法说明不完整", "The game description is incomplete"))
    ]

    static let imported: [U3MyProjectsTemplatesRow] = [
        U3MyProjectsTemplatesRow(id: "u3g-night", kind: .imported, title: L17Copy("夜行外滩", "Bund by Night"), cover: "fe-night.jpg",
                                 symbol: "gamecontroller", personal: .review, note: L17Copy("网页游戏 · 4.2 MB", "Web game · 4.2 MB")),
        U3MyProjectsTemplatesRow(id: "u3g-clock", kind: .imported, title: L17Copy("弄堂寻钟", "Lane Bell Hunt"), cover: "shanghai-slice.jpg",
                                 symbol: "gamecontroller", personal: .approved, note: L17Copy("已用在 1 个玩法模板", "Used in 1 game template")),
        U3MyProjectsTemplatesRow(id: "u3g-quiz", kind: .imported, title: L17Copy("霓虹答题夜", "Neon Quiz Night"), cover: "city-camera.jpg",
                                 symbol: "gamecontroller", personal: .rejected, note: L17Copy("含外部付费入口", "Has an outside payment link"))
    ]
}
#endif

/// Sample rows kept for the session (a push and back shows the same list), like the prototype's module state.
enum U3MyProjectsTemplatesStore {
    static var games: [U3MyProjectsTemplatesRow]?
    static var imported: [U3MyProjectsTemplatesRow]?
}

/// Pull to refresh on my-projects while the 模板 tab shows (posted by the Shared entry in `refresh()`).
enum U3MyProjectsTemplatesRefresh {
    static let name = Notification.Name("U3MyProjectsTemplatesRefresh")
}
