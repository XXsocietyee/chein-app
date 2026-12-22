import CheinDesign
import CheinRoute
import Foundation
import SwiftUI

// u3 · 导入游戏 (game-import), 12-22 redesign — handoff/u3/game-import.md (spec branch proto/u3-spec-1222) and
// proto/pages/zzzzzz-u3/game-import.js. The flow the owner approved on 12-17 is unchanged (选来源 → 读取 → 检查 →
// 确认 → 我的游戏, its required fields, category list, confirm dialog, failure sheet and result); only the order of the
// questions and the look change: ask where the game is, read the rest, show it for a check.
//
// Live data: `U3GameImportData` (lane value types only, no Core). The app implements it on the existing
// `ExternalGameStore` (prepareImport → validator checks → confirmInstall), `ExternalGameReviewModel.submit`
// (api/external-game/submissions) and `ExternalGameRunnerSheet` (the sandboxed WKWebView) — see the PR. Without a
// provider the page shows samples in DEBUG / previews only, and `CheinUnavailable` in Release.

// MARK: - Live data

/// Where the game is.
public enum U3GameImportSource: Equatable, Sendable {
    case link(String)
    case code(String)
    case file(URL)
}

/// The three reading steps, reported as they really finish.
public enum U3GameImportStep: Int, CaseIterable, Sendable {
    case open
    case cover
    case playable
}

public enum U3GameImportProgress: Equatable, Sendable {
    /// File upload, 0…1.
    case uploading(Double)
    case finished(U3GameImportStep)
}

/// What reading found. Anything nil / empty is shown as an empty row with 添加.
public struct U3GameImportFound: Equatable, Sendable {
    /// Opaque handle of the prepared import (the store's pending confirmation).
    public var ref: String
    public var name: String
    /// 分类 as `group` / `item` indices into the 12-17 category list, when the game declares one.
    public var category: (group: Int, item: Int)?
    public var desc: String
    /// Asset path or URL string.
    public var cover: String?
    public var shots: [String]

    public init(ref: String, name: String, category: (group: Int, item: Int)? = nil, desc: String = "", cover: String? = nil, shots: [String] = []) {
        self.ref = ref
        self.name = name
        self.category = category
        self.desc = desc
        self.cover = cover
        self.shots = shots
    }

    public static func == (a: Self, b: Self) -> Bool {
        a.ref == b.ref && a.name == b.name && a.category?.group == b.category?.group && a.category?.item == b.category?.item
            && a.desc == b.desc && a.cover == b.cover && a.shots == b.shots
    }
}

public enum U3GameImportReadResult: Equatable, Sendable {
    case found(U3GameImportFound)
    /// The link won't open, the file is damaged, or a check failed (这个游戏读不出来).
    case unreadable
    /// The file upload stopped at `percent` (没有传完 · 重试).
    case uploadStopped(percent: Int)
    case signedOut
}

public enum U3GameImportWriteResult: Equatable, Sendable {
    case imported
    case failed
    case signedOut
}

/// The draft the person confirms.
public struct U3GameImportDraft: Equatable, Sendable {
    public var ref = ""
    public var link = ""
    public var name = ""
    public var group: Int?
    public var item: Int?
    public var desc = ""
    public var cover: String?
    public var shots: [String] = []

    public init() {}

    /// 12-17 rule, new order: 导入 stays grey until name, type, cover and link are there.
    public var complete: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && group != nil && item != nil && cover != nil && !link.isEmpty
    }
}

@MainActor
public protocol U3GameImportData: AnyObject {
    var u3SignedIn: Bool { get }
    /// Reads a link, a scanned code or a picked file through the existing import store and its checks, calling
    /// `progress` as each step really finishes. Cancelling the task cancels the read.
    func u3Read(_ source: U3GameImportSource, progress: @escaping @MainActor (U3GameImportProgress) -> Void) async -> U3GameImportReadResult
    /// Confirms the prepared import and sends it for review.
    func u3Import(_ draft: U3GameImportDraft) async -> U3GameImportWriteResult
    /// Uploads a picked cover or screenshot; nil when it failed.
    func u3UploadPicture(_ data: Data) async -> String?
    /// Whether this build has the sandboxed runner (试玩) and a code scanner (扫二维码); otherwise they are hidden.
    var u3CanTrial: Bool { get }
    var u3CanScan: Bool { get }
    /// 试玩: the app's existing sandboxed runner for the prepared game, or nil (then 试玩 is hidden).
    func u3TrialView(ref: String, onClose: @escaping @MainActor () -> Void) -> AnyView?
    /// 扫二维码: the app's code scanner, or nil (then the row is hidden).
    func u3ScannerView(onCode: @escaping @MainActor (String) -> Void, onClose: @escaping @MainActor () -> Void) -> AnyView?
}

// MARK: - States

enum U3GameImportPhase: String, CaseIterable {
    case normal, link, reading, checking, uploading
    case uploadFailed = "upload-failed"
    case ready, incomplete, confirm, failed, done
    case signedOut = "signed-out"

    /// Old ids and the 12-19 form-kit states keep working.
    init(state: String) {
        switch state {
        case "filled", "f-filled": self = .ready
        case "f-empty": self = .normal
        case "f-focused": self = .link
        case "f-error": self = .failed
        case "f-loading": self = .reading
        default: self = U3GameImportPhase(rawValue: state) ?? .normal
        }
    }

    var isReading: Bool { [.reading, .checking, .uploading, .uploadFailed, .failed].contains(self) }
    var isCheck: Bool { [.ready, .incomplete, .confirm].contains(self) }
}

/// The catalog's state list for this page (ask: replace the `game-import` CheinPageSpec states with this).
enum U3GameImportStates {
    static let all = ["normal", "link", "reading", "checking", "uploading", "upload-failed", "ready", "incomplete", "confirm", "failed", "done", "signed-out", "filled"]
}

extension U3GameImportDraft {
    /// The draft a read produced (live or sample).
    init(found: U3GameImportFound, link: String) {
        self.init()
        ref = found.ref
        self.link = link
        name = found.name
        group = found.category?.group
        item = found.category?.item
        desc = found.desc
        cover = found.cover
        shots = found.shots
    }
}

/// Where the page starts. Samples exist only in DEBUG builds and only while `CheinData.samplesAllowed`
/// (previews, CheinHost, unit tests); Release starts empty, with grey tiles and no sample cover.
enum U3GameImportStart {
    static var samples: Bool {
        #if DEBUG
        return CheinData.samplesAllowed
        #else
        return false
        #endif
    }

    static func draft(_ phase: U3GameImportPhase, _ lang: CheinLang) -> U3GameImportDraft {
        #if DEBUG
        if samples { return U3GameImportSample.seed(phase, lang) }
        #endif
        return U3GameImportDraft()
    }

    /// The two hero tiles (nil = a grey tile).
    static var tiles: [String?] {
        #if DEBUG
        if samples { return [U3GameImportSample.tileA, U3GameImportSample.tileB] }
        #endif
        return [nil, nil]
    }
}

// MARK: - Samples (DEBUG only; previews / CheinHost / tests while `CheinData.samplesAllowed`)

#if DEBUG
enum U3GameImportSample {
    static let link = "https://game.example.com/night-walk"
    static let broken = "https://game.example.com/broken"
    static let cover = "fe-night.jpg"
    static let tileA = "treasure-hunter.jpg"
    static let tileB = "fe-night.jpg"
    static let shots = ["gameplay/cover-9914301.jpg", "gameplay/cover-9913601.jpg", "shanghai-slice.jpg"]
    static let more = ["gameplay/cover-9914401.jpg", "treasure-hunter.jpg", "fe-night.jpg"]

    static func found(_ lang: CheinLang) -> U3GameImportFound {
        U3GameImportFound(
            ref: "sample",
            name: CheinCopy(zh: "夜行外滩", en: "Night on the Bund").text(lang),
            category: (0, 1),
            desc: CheinCopy(zh: "跟着线索走过外滩的夜色，在老建筑之间找出藏起来的钟声。", en: "Follow the clues through the Bund at night and find the chime hidden among the old buildings.").text(lang),
            cover: cover,
            shots: shots
        )
    }

    static func draft(_ found: U3GameImportFound, link: String) -> U3GameImportDraft {
        U3GameImportDraft(found: found, link: link)
    }

    /// Each state's own starting point (review panel / deep link).
    static func seed(_ phase: U3GameImportPhase, _ lang: CheinLang) -> U3GameImportDraft {
        switch phase {
        case .ready, .confirm, .done:
            return draft(found(lang), link: link)
        case .incomplete:
            var d = draft(found(lang), link: link)
            d.group = nil
            d.item = nil
            d.shots = []
            return d
        case .checking:
            var d = U3GameImportDraft()
            d.link = link
            d.name = found(lang).name
            d.cover = cover
            return d
        case .reading:
            var d = U3GameImportDraft()
            d.link = link
            return d
        case .failed:
            var d = U3GameImportDraft()
            d.link = broken
            return d
        default:
            return U3GameImportDraft()
        }
    }
}
#endif

// MARK: - Copy (zh-Hans as drawn, plus natural English)

enum U3GameImportCopy {
    static let headline = CheinCopy(zh: "把你做的游戏\n搬进来", en: "Bring in a game\nyou made")
    static let sub = CheinCopy(zh: "网页小游戏就可以", en: "A web mini game works")
    static let pasteLink = CheinCopy(zh: "粘贴链接", en: "Paste a link")
    static let scan = CheinCopy(zh: "扫二维码", en: "Scan a QR code")
    static let file = CheinCopy(zh: "选择文件", en: "Choose a file")
    static let rights = CheinCopy(zh: "只能导入你有权发布的游戏", en: "Only import games you have the rights to")
    static let app = CheinCopy(zh: "城瘾", en: "Chein")
    static let linkField = CheinCopy(zh: "游戏链接", en: "Game link")
    static let notLink = CheinCopy(zh: "这不像是一个链接", en: "That doesn't look like a link")
    static let read = CheinCopy(zh: "读取", en: "Read")
    static let reading = CheinCopy(zh: "正在读取", en: "Reading")
    static let unreadable = CheinCopy(zh: "读不出来", en: "Couldn't read it")
    static let notUploaded = CheinCopy(zh: "没有传完", en: "Upload stopped")
    static let openLink = CheinCopy(zh: "打开链接", en: "Open the link")
    static let openFile = CheinCopy(zh: "打开文件", en: "Open the file")
    static let findCover = CheinCopy(zh: "找到封面和名字", en: "Find the cover and name")
    static let checkPlay = CheinCopy(zh: "检查能不能玩", en: "Check it plays")
    static let doneStep = CheinCopy(zh: "已完成", en: "done")
    static let runningStep = CheinCopy(zh: "进行中", en: "in progress")
    static let failedStep = CheinCopy(zh: "没有完成", en: "not finished")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let another = CheinCopy(zh: "换一个", en: "Try another")
    static let checkTitle = CheinCopy(zh: "看看对不对", en: "Check it")
    static let editName = CheinCopy(zh: "改名字", en: "Edit name")
    static let name = CheinCopy(zh: "名字", en: "Name")
    static let namePrompt = CheinCopy(zh: "给游戏起个名字", en: "Name your game")
    static let type = CheinCopy(zh: "类型", en: "Type")
    static let desc = CheinCopy(zh: "简介", en: "Description")
    static let descPrompt = CheinCopy(zh: "怎么玩、适合谁、玩多久", en: "How to play, who it's for, how long")
    static let shots = CheinCopy(zh: "截图", en: "Screenshots")
    static let add = CheinCopy(zh: "添加", en: "Add")
    static let addCover = CheinCopy(zh: "添加封面", en: "Add a cover")
    static let cover = CheinCopy(zh: "封面", en: "Cover")
    static let fromAlbum = CheinCopy(zh: "从相册选择", en: "Choose from Photos")
    static let useShot = CheinCopy(zh: "用一张截图", en: "Use a screenshot")
    static let trial = CheinCopy(zh: "试玩", en: "Try it")
    static let trialOnlyYou = CheinCopy(zh: "试玩 · 只有你能看到", en: "Trial · only you can see it")
    static let importIt = CheinCopy(zh: "导入", en: "Import")
    static let onlyYou = CheinCopy(zh: "审核通过前只有你能看到", en: "Only you can see it until it's approved")
    static let failTitle = CheinCopy(zh: "这个游戏读不出来", en: "Couldn't read this game")
    static let failMessage = CheinCopy(zh: "换一个链接或文件再试", en: "Try another link or file")
    static let doneTitle = CheinCopy(zh: "已放进「我的游戏」", en: "Added to My games")
    static let inReview = CheinCopy(zh: "审核中", en: "In review")
    static let imported = CheinCopy(zh: "已导入", en: "Imported")
    static let review = CheinCopy(zh: "审核", en: "Review")
    static let reviewTime = CheinCopy(zh: "通常 1 个工作日", en: "Usually 1 working day")
    static let approved = CheinCopy(zh: "通过", en: "Approved")
    static let approvedUse = CheinCopy(zh: "可以用在玩法模板里", en: "Use it in a gameplay template")
    static let makeTemplate = CheinCopy(zh: "用它做玩法模板", en: "Make a gameplay template with it")
    static let finish = CheinCopy(zh: "完成", en: "Done")
    static let aimCode = CheinCopy(zh: "对准电脑上的二维码", en: "Point at the code on your computer")
    static let importFailed = CheinCopy(zh: "没有导入成功，再试一次", en: "Couldn't import. Try again")
    static let signedOutTitle = CheinCopy(zh: "登录后导入游戏", en: "Sign in to import a game")
    static let removeShot = CheinCopy(zh: "删掉截图", en: "Remove screenshot")
    static let found = CheinCopy(zh: "已找到", en: "Found it")
    static let shotUploadFailed = CheinCopy(zh: "有截图没有传上去，再试一次", en: "A screenshot didn't upload. Try again")

    static func confirmTitle(_ name: String) -> CheinCopy {
        CheinCopy(zh: "导入「\(name)」？", en: "Import \"\(name)\"?")
    }

    static func nameLine(_ name: String) -> CheinCopy {
        CheinCopy(zh: "\(name) · 审核中", en: "\(name) · In review")
    }
}

// MARK: - Checks shared by the screen and its sheets

enum U3GameImportRules {
    static let nameLimit = GameImportFixture.nameLimit
    static let descLimit = GameImportFixture.descLimit
    static let shotLimit = GameImportFixture.shotLimit

    /// Same shape the old link field accepted, with or without the scheme.
    static func looksLikeLink(_ raw: String) -> Bool {
        let v = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return v.range(of: #"^(https?://)?[\w-]+(\.[\w-]+)+(/\S*)?$"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    static func typeLabel(_ draft: U3GameImportDraft, _ lang: CheinLang) -> String? {
        guard let g = draft.group, let i = draft.item, GameImportFixture.categories.indices.contains(g),
              GameImportFixture.categories[g].items.indices.contains(i) else { return nil }
        return GameImportFixture.categories[g].items[i].name.text(lang)
    }
}
