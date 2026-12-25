import SwiftUI
import CheinDesign
import CheinRoute

/// Token stand-ins for prototype sizes CheinDesign does not name.
/// Spacing uses the nearest token: 8 → `CheinRadius.xs`, 12 → `CheinRadius.s`,
/// 24 → `CheinSpace.titleToContent`. Hero and cover sizes are multiples of
/// `CheinSpace.rowHeight` (248 and 86), nearest to the prototype's 250 and 94.
enum L17Metric {
    static var tight: CGFloat { CheinRadius.xs }
    /// `ui.seg` pill thumb (36 pt) inside a 2 pt track inset: 40 pt overall, as the reference.
    static var segmentThumb: CGFloat { 36 }
    static var segmentInset: CGFloat { 2 }
    static var stack: CGFloat { CheinRadius.s }
    static var inset: CGFloat { CheinSpace.side }
    static var block: CGFloat { CheinSpace.titleToContent }
    static var section: CGFloat { CheinSpace.sectionTop }
    static var control: CGFloat { CheinHit.minimum }
    static var field: CGFloat { CheinSpace.fieldHeight }
    static var row: CGFloat { CheinSpace.rowHeight }
    static var cta: CGFloat { CheinSpace.cta }
    static var cover: CGFloat { CheinSpace.rowHeight + CheinSpace.titleToContent }
    static var hero: CGFloat { CheinSpace.rowHeight * 4 }
    static var poster: CGFloat { CheinSpace.rowHeight * 9 }
    static var bar: CGFloat { CheinRadius.l }
}

func L17Copy(_ zh: String, _ en: String) -> CheinCopy {
    CheinCopy(zh: zh, en: en)
}

/// The page link cannot carry a document id, so the next info-detail screen reads this.
enum L17Handoff {
    static var docID = "d1"
    /// Set by an earnings-source tap. Income detail reads it once, because the page link cannot carry state.
    static var incomeFilter: Int?
    /// Set by a topic-tickets 选择 tap (proto push topic-detail { id }); topic-detail reads it once.
    static var topicID: String?
}

struct L17MenuItem: Identifiable, Equatable {
    let id: String
    var title: CheinCopy
    var destructive: Bool = false
}

struct L17Menu: Identifiable, Equatable {
    let id: String
    var title: CheinCopy?
    var items: [L17MenuItem]
}

struct L17Dialog: Equatable {
    var title: CheinCopy
    var message: CheinCopy
    var confirmTitle: CheinCopy
    var cancelTitle: CheinCopy?
    var destructive: Bool = false
    var confirmID: String
}

enum L17Presented: Identifiable, Equatable {
    case menu(L17Menu)
    /// `friend`: the live theme 发给朋友 sends; nil for every other share (a poster line, a template, a project).
    /// `link`: the page's own link when it has one (a template, an article); nil shares the app's link, as before.
    case share(String, friend: CheinSendToChatRequest? = nil, link: String? = nil)
    case audit(String)
    case appeal(String)
    case clubs
    case merchants
    case customers
    case broadcast
    case qr
    /// 主题二维码 of a live theme: its real share link drawn as a QR code.
    case qrLink(String)
    case receiver
    case preview(String)
    case report
    case viewer(String)
    case reviews(String)
    case allTags
    case buy
    case sessionPick
    case checkout
    case vote
    case prep
    case photo
    case loginHint
    case guests

    var id: String {
        switch self {
        case .menu(let menu): return "menu-\(menu.id)"
        case .share: return "share"
        case .audit(let id): return "audit-\(id)"
        case .appeal(let id): return "appeal-\(id)"
        case .clubs: return "clubs"
        case .merchants: return "merchants"
        case .customers: return "customers"
        case .broadcast: return "broadcast"
        case .qr: return "qr"
        case .qrLink: return "qr-link"
        case .receiver: return "receiver"
        case .preview(let id): return "preview-\(id)"
        case .report: return "report"
        case .viewer(let caption): return "viewer-\(caption)"
        case .reviews(let id): return "reviews-\(id)"
        case .allTags: return "all-tags"
        case .buy: return "buy"
        case .sessionPick: return "session"
        case .checkout: return "checkout"
        case .vote: return "vote"
        case .prep: return "prep"
        case .photo: return "photo"
        case .loginHint: return "login-hint"
        case .guests: return "guests"
        }
    }

    var isFull: Bool {
        switch self {
        // .audit: two or three timeline rows, so it opens at half height and drags to large.
        case .menu, .share, .qr, .qrLink, .loginHint, .photo, .viewer, .audit:
            return false
        default:
            return true
        }
    }
}

/// One notice for the page's haptic trigger: its count and its haptic (nil plays nothing).
struct L17NoticeBeat: Equatable {
    let tick: Int
    let haptic: CheinHaptic?
}

struct L17Session: Equatable {
    init(pageState: String, params: [String: String] = [:]) {
        self.pageState = pageState
        self.params = params
        self.docID = params["id"] ?? L17Handoff.docID
    }

    /// Prototype `params` this page was pushed with (e.g. project-detail `{ id }`, info-detail `{ id }`).
    var params: [String: String] = [:]

    var pageState: String
    var cart = L17Cart()
    var stage = L17StageModel()
    var notice: CheinCopy?
    var noticeTick: Int = 0
    /// The haptic of the latest notice, played by the page (`L17Host`), which stays when a sheet closes.
    var noticeHaptic: CheinHaptic?
    var presented: L17Presented?
    var dialog: L17Dialog?
    var menuPick: String?
    var menuTick: Int = 0
    var dialogPick: String?
    var dialogTick: Int = 0
    var destination: String?
    /// Prototype `params` / `pstate` that travel with `destination` (read by the page frame).
    var destinationParams: [String: String] = [:]
    var destinationState: String = "normal"
    /// Bumped by `back()`; the page frame dismisses (pops) on change.
    var backTick: Int = 0
    var removed: Set<String> = []
    var statusOverride: [String: String] = [:]
    var market: [String: String] = [:]
    var appealed: Set<String> = []
    var appealPhotos: [String: Int] = [:]
    var savedTemplateIDs: [String] = []
    var favorited: Set<String> = []
    var incomeLoadedMore: Bool = false
    var docID: String = "d1"
    var shelfTab: Int = 0
    var topicFilter: String = "all"
    var gameFilter: String = "all"

    mutating func report(_ copy: CheinCopy) {
        notice = copy
        noticeHaptic = nil
        noticeTick += 1
    }

    /// A notice with its haptic, both from the page: for an answer that arrives as its sheet closes.
    mutating func report(_ copy: CheinCopy, haptic: CheinHaptic) {
        notice = copy
        noticeHaptic = haptic
        noticeTick += 1
    }

    mutating func go(_ pageID: String) {
        go(pageID, params: [:])
    }

    /// Push with the prototype's `params` (and optional `pstate`). Other lanes' pages receive them
    /// through `CheinRoutedPage(id:state:params:)`.
    mutating func go(_ pageID: String, params: [String: String], state: String = "normal") {
        destinationParams = params
        destinationState = state
        destination = CheinLink.to(pageID)
    }

    /// Leave this page (proto `P.nav.back()`).
    mutating func back() {
        presented = nil
        backTick += 1
    }

    mutating func ask(_ dialog: L17Dialog) {
        presented = nil
        self.dialog = dialog
    }

    mutating func show(_ sheet: L17Presented) {
        dialog = nil
        presented = sheet
    }

    mutating func pickMenu(_ id: String) {
        presented = nil
        menuPick = id
        menuTick += 1
    }

    mutating func confirmDialog() {
        guard let dialog else { return }
        self.dialog = nil
        dialogPick = dialog.confirmID
        dialogTick += 1
    }
}
