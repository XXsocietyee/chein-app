import CheinRoute
import SwiftUI
import CheinDesign

struct L02Frame: Equatable {
    var token = UUID()
    var id: String
    var state: String
    /// Item params the prototype pushes with (`{ push: 'topic-detail', params: { id: 't1' } }`).
    var params: [String: String] = [:]
}

private struct L02PushedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// A frame this lane pushed onto the navigation stack: the system back pops it.
    var l02Pushed: Bool {
        get { self[L02PushedKey.self] }
        set { self[L02PushedKey.self] = newValue }
    }
}

/// The lane's back control. Not drawn on a pushed frame, where the system back pops it.
struct L02Back: View {
    let action: () -> Void
    @Environment(\.l02Pushed) private var pushed
    @Environment(\.cheinPushedPage) private var hostPushed

    init(action: @escaping () -> Void) {
        self.action = action
    }

    var body: some View {
        if !pushed && !hostPushed { CheinBackButton(action: action) }
    }
}

struct L02UndoBox: Identifiable {
    let id = UUID()
    let message: CheinCopy
    let restore: () -> Void
}

enum L02Timing {
    /// Info toasts stay up for the undo window — the only duration token.
    static var toast: UInt64 { UInt64(CheinUndo.window * 1_000_000_000) }
    /// Splash ads and the Christmas card step on a fraction of that window.
    static var beat: UInt64 { toast / 8 }
}

enum L02Format {
    /// English count and noun: "1 result", "2 results" (`many` defaults to `one` + "s").
    static func en(_ value: Int, _ one: String, _ many: String? = nil) -> String {
        let noun: String = value == 1 ? one : (many ?? one + "s")
        return "\(value) " + noun
    }

    static func count(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    /// A like / comment count the way threads.js `fmt` writes it: 1,284 from 1,000 on, 1.2万 from 10,000 on
    /// (English, zz-en.js `wan`: 12K, 123K, 1.2M); below 1,000 the plain number.
    static func social(_ value: Int, lang: CheinLang) -> String {
        if value >= 10_000 {
            let wan = (Double(value) / 1_000).rounded() / 10
            if lang == .en {
                let whole = wan * 10_000
                if whole >= 1_000_000 {
                    let millions = whole / 1_000_000
                    return trimmed(millions, digits: millions >= 10 ? 0 : 1) + "M"
                }
                let thousands = whole / 1_000
                return trimmed(thousands, digits: thousands >= 100 ? 0 : 1) + "K"
            }
            return trimmed(wan, digits: 1) + "万"
        }
        if value >= 1_000 {
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            formatter.locale = Locale(identifier: "en_US")
            return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
        }
        return "\(value)"
    }

    private static func trimmed(_ value: Double, digits: Int) -> String {
        let text = String(format: "%.\(digits)f", value)
        return text.hasSuffix(".0") ? String(text.dropLast(2)) : text
    }
}

final class L02Session: ObservableObject {
    @Published var stack: [L02Frame]
    @Published var toast: String?
    @Published var toastID = 0
    @Published var undo: L02UndoBox?
    @Published var city = L02City.shanghai
    @Published var history: [String] = ["外滩", "夜行"]
    // QA-211: the seeded notices (bell badge 3) are preview-only; Release starts empty until the live read lands.
    @Published var notices: [L02Notice] = CheinData.samplesAllowed ? L02Notice.seed : []
    /// LATE L02-1: inbox rows deleted whose hide is waiting; a reload keeps them out until the server does.
    @Published var pendingNoticeHides: Set<String> = []
    @Published var hiddenFavs: Set<String> = []
    @Published var pushOn = false
    @Published var quietLabel: CheinCopy?
    @Published var filter = L02Filter()
    @Published var keyword = "路线"
    /// Live search: the server category picked on 搜索 (nil: keyword search).
    @Published var liveCategoryID: Int?
    @Published var route = ""

    init(pageID: String, state: String) {
        stack = [L02Frame(id: pageID, state: state)]
        if state == "no-history" { history = [] }
        if state == "quiet" { quietLabel = L02Copy.quietNight }
        if pageID == "search-results", state == "empty" { keyword = "冰雕" }
    }

    var pageID: String { stack.last?.id ?? "home-feed" }

    func open(_ id: String, state: String = "normal", params: [String: String] = [:]) {
        let dest = CheinLink.to(id)
        route = dest
        withAnimation(CheinMotion.push) {
            stack.append(L02Frame(id: dest, state: state, params: params))
        }
    }

    /// Push another page with the item's own id, as the prototype's `params: { id }` does.
    func open(_ id: String, item: String) {
        open(id, state: "normal", params: item.isEmpty ? [:] : ["id": item])
    }

    func pop(animated: Bool = true) {
        guard stack.count > 1 else { CheinRoute.exitRoute(); return }
        if animated {
            withAnimation(CheinMotion.push) { stack.removeLast() }
        } else {
            stack.removeLast()
        }
    }

    /// u3-allin2-1226: the top frame becomes another page in place (same token, so no extra push or back step).
    func replaceFrame(_ id: String, params: [String: String]) {
        guard var last = stack.last else { return }
        last.id = CheinLink.to(id)
        last.state = "normal"
        last.params = params
        route = last.id
        stack[stack.count - 1] = last
    }

    func replaceState(_ state: String) {
        guard var last = stack.last else { return }
        last.state = state
        stack[stack.count - 1] = last
    }

    func say(_ copy: CheinCopy, _ lang: CheinLang) {
        toast = copy.text(lang)
        toastID += 1
    }

    func beginUndo(_ message: CheinCopy, restore: @escaping () -> Void) {
        let box = L02UndoBox(message: message, restore: restore)
        undo = box
        let token = box.id
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            if undo?.id == token { undo = nil }
        }
    }

    var unread: Int { notices.filter(\.unread).count }

    func markAllRead() {
        for index in notices.indices { notices[index].unread = false }
    }

    func markRead(_ id: String) {
        guard let index = notices.firstIndex(where: { $0.id == id }) else { return }
        notices[index].unread = false
    }

    /// A server inbox list without the rows the player deleted on this page.
    func liveNotices(_ rows: [L02Notice]) -> [L02Notice] {
        rows.filter { !pendingNoticeHides.contains($0.id) }
    }

    /// 撤销 or a refused hide: the row comes back once, even when a reload already brought it back.
    func restoreNotice(_ item: L02Notice, at index: Int) {
        pendingNoticeHides.remove(item.id)
        guard !notices.contains(where: { $0.id == item.id }) else { return }
        notices.insert(item, at: min(index, notices.count))
    }

    func removeNotice(_ id: String) {
        guard let index = notices.firstIndex(where: { $0.id == id }) else { return }
        let item = notices[index]
        notices.remove(at: index)
        beginUndo(L02Copy.noticeDeleted) { [weak self] in
            self?.notices.insert(item, at: min(index, self?.notices.count ?? 0))
        }
    }
}

enum L02Copy {
    static let back = CheinCopy(zh: "返回", en: "Back")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let delete = CheinCopy(zh: "删除", en: "Delete")
    static let confirm = CheinCopy(zh: "确定", en: "OK")
    static let gotIt = CheinCopy(zh: "知道了", en: "Got it")
    static let share = CheinCopy(zh: "分享", en: "Share")
    static let search = CheinCopy(zh: "搜索", en: "Search")
    static let filter = CheinCopy(zh: "筛选", en: "Filter")
    static let reset = CheinCopy(zh: "重置", en: "Reset")
    static let done = CheinCopy(zh: "完成", en: "Done")
    static let save = CheinCopy(zh: "保存", en: "Save")
    static let all = CheinCopy(zh: "全部", en: "All")
    static let login = CheinCopy(zh: "登录", en: "Sign in")
    static let settings = CheinCopy(zh: "去设置", en: "Go to settings")
    static let notNow = CheinCopy(zh: "暂不", en: "Not now")
    static let allow = CheinCopy(zh: "允许", en: "Allow")
    static let dontAllow = CheinCopy(zh: "不允许", en: "Don't Allow")
    static let undone = CheinCopy(zh: "已撤销", en: "Undone")
    static let deleted = CheinCopy(zh: "已删除", en: "Deleted")
    static let noticeDeleted = CheinCopy(zh: "已删除这条通知", en: "Notification deleted")
    static let favRemoved = CheinCopy(zh: "已从收藏移除", en: "Removed from saved")
    static let missingPage = CheinCopy(zh: "这个页面还没有内容", en: "This page has no content yet")
    static let offline = CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "You're offline. Showing saved content")
    static let net = CheinCopy(zh: "检查网络后重试", en: "Check your connection and try again")
    static let noMore = CheinCopy(zh: "没有更多了", en: "No more")
    static let noMoreDot = CheinCopy(zh: "· 没有更多了 ·", en: "· No more ·")
    static let loadingMore = CheinCopy(zh: "正在加载更多", en: "Loading more")
    static let switchCity = CheinCopy(zh: "切换城市", en: "Switch city")
    static let free = CheinCopy(zh: "免费", en: "Free")
    static let view = CheinCopy(zh: "查看", en: "View")
    static let quietNight = CheinCopy(zh: "22:00–08:00", en: "22:00–08:00")
    static let quietLate = CheinCopy(zh: "23:00–09:00", en: "23:00–09:00")
    static let off = CheinCopy(zh: "关闭", en: "Off")
    static let wechat = CheinCopy(zh: "微信好友", en: "WeChat friends")
    static let moments = CheinCopy(zh: "朋友圈", en: "Moments")
    static let copyLink = CheinCopy(zh: "复制链接", en: "Copy link")
    static let poster = CheinCopy(zh: "生成海报", en: "Create poster")
    static let saveImage = CheinCopy(zh: "保存图片", en: "Save image")
    static let sentWechat = CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend")
    static let sentMoments = CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")
    static let linkCopied = CheinCopy(zh: "已复制链接", en: "Link copied")
    static let posterMade = CheinCopy(zh: "海报已生成，长按可保存", en: "Poster ready. Touch and hold to save.")
    static let savedPhotos = CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
    static let needKeyword = CheinCopy(zh: "请输入搜索内容", en: "Enter a search term")
    static let themes = CheinCopy(zh: "主题", en: "Themes")
    static let events = CheinCopy(zh: "活动", en: "Events")
    static let posts = CheinCopy(zh: "帖文", en: "Posts")
    static let shops = CheinCopy(zh: "店铺", en: "Shops")
    static let follow = CheinCopy(zh: "关注", en: "Follow")
    static let following = CheinCopy(zh: "已关注", en: "Following")
    static let unfollowed = CheinCopy(zh: "已取消关注", en: "Unfollowed")
    static let liked = CheinCopy(zh: "已点赞", en: "Liked")
    static let unliked = CheinCopy(zh: "已取消点赞", en: "Like removed")
    static let price = CheinCopy(zh: "价格", en: "Price")
    static let time = CheinCopy(zh: "时间", en: "Time")
    static let place = CheinCopy(zh: "地点", en: "Place")
    static let openLong = CheinCopy(zh: "长期开放", en: "Open long term")
    static let today = CheinCopy(zh: "今天", en: "Today")
    static let tomorrow = CheinCopy(zh: "明天", en: "Tomorrow")
    static let pickDate = CheinCopy(zh: "选择日期", en: "Choose a date")
    static let recent = CheinCopy(zh: "最近", en: "Recent")
    static let undo = CheinCopy(zh: "撤销", en: "Undo")
}

struct L02Filter: Equatable {
    var date = ""
    var start = ""
    var end = ""
    var minPrice = 0
    var maxPrice = 500
    var recent = true
    var category = ""
    var tag = ""
    var role = ""

    var isNarrow: Bool {
        !date.isEmpty || minPrice > 0 || maxPrice < 500 || !recent || !category.isEmpty || !tag.isEmpty || !role.isEmpty
    }

    func summary(_ lang: CheinLang) -> String {
        var parts: [String] = []
        if date == "1" { parts.append(L02Copy.today.text(lang)) }
        if date == "2" { parts.append(L02Copy.tomorrow.text(lang)) }
        if date == "3" { parts.append(CheinCopy(zh: "自选日期", en: "Custom dates").text(lang)) }
        if minPrice > 0 || maxPrice < 500 { parts.append("¥\(minPrice)–\(maxPrice)") }
        if !category.isEmpty { parts.append(category) }
        if !tag.isEmpty { parts.append(tag) }
        if !role.isEmpty { parts.append(role) }
        if !recent { parts.append(CheinCopy(zh: "不限时间", en: "Any time").text(lang)) }
        return parts.joined(separator: " · ")
    }
}

extension View {
    func l02Wrap() -> some View {
        fixedSize(horizontal: false, vertical: true)
    }

    func l02Screen(_ ground: CheinGround = .content) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .cheinGround(ground)
    }

    /// Direction A 朱印 player page: the warm paper ground (`--r2-paper`) under the whole screen.
    func l02PaperScreen() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(CheinPaper.ground.ignoresSafeArea())
    }
}

/// u3-allin-1226: a server refusal on a discover page. The server's own sentence is kept on the Chinese page only when it
/// is Chinese, at most 80 characters and names no exception or error; English, and every other text, get our own line.
enum L02Reason {
    static func copy(_ message: String, else general: CheinCopy) -> CheinCopy {
        let text: String = message.trimmingCharacters(in: .whitespacesAndNewlines)
        let low: String = text.lowercased()
        guard !text.isEmpty, text.count <= 80, !low.contains("exception"), !low.contains("error") else { return general }
        guard hasChinese(text) else { return general }
        return CheinCopy(zh: text, en: general.en)
    }

    static func hasChinese(_ text: String) -> Bool {
        for scalar in text.unicodeScalars {
            let value: UInt32 = scalar.value
            if (0x4E00...0x9FFF).contains(value) || (0x3400...0x4DBF).contains(value) { return true }
        }
        return false
    }
}
