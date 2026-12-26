import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

// 帖文 (square) — post detail. Prototype: proto/pages/home-search/social.js (square section) and the
// `.home-search-ph / pb / media / acts / cm / cbar / playcard / viewer` styles in 00-shared.js; sheets follow
// proto.js sheetDrag (1:1 drag, upward resistance, projected snap to large / back / dismissed).

// MARK: - Metrics (prototype px expressed through design tokens)

private enum L02SQMetric {
    /// 44 pt author avatar.
    static let avatar = CheinHit.minimum
    /// 10 pt gap between avatar and text.
    static let gap = CheinSpace.cardGap * 5 / 8
    /// 70 pt body indent (16 side + 44 avatar + 10 gap).
    static let indent = CheinSpace.side + CheinHit.minimum + CheinSpace.cardGap * 5 / 8
    /// 36 pt comment / composer avatar.
    static let small = CheinHit.minimum - CheinRadius.xs
    /// 18 pt follow badge on a comment avatar.
    static let badge = CheinRadius.s * 3 / 2
    /// 240 × 180 media tile.
    static let mediaWidth = CheinSpace.side * 15
    static let mediaHeight = CheinRadius.s * 15
    /// 160 pt play-card cover.
    static let playCover = CheinSpace.side * 10
    /// 30 pt follow pill.
    static let follow = CheinSpace.sectionTop
    /// 32 pt send button.
    static let send = CheinRadius.m * 2
    /// 56 pt state-box icon.
    static let stateIcon = CheinHit.minimum + CheinRadius.s
    /// 520 pt viewer stage.
    static let viewer = CheinSpace.rowHeight * 8 + CheinSpace.titleToContent
    /// 200 pt edit textarea.
    static let editor = CheinSpace.side * 25 / 2
    /// 54 pt top inset of a full sheet.
    static let fullTop = CheinHit.minimum + CheinSpace.cardGap * 5 / 8
    static let hairline: CGFloat = 1
}

private enum L02SQTime {
    /// 900 ms busy spinner on sheet submits and retry buttons.
    static var busy: UInt64 { L02Timing.beat * 9 / 5 }
    /// 800 ms comment send.
    static var send: UInt64 { L02Timing.beat * 8 / 5 }
    /// 1.5 s for the `submitting` state to land.
    static var submitting: UInt64 { L02Timing.beat * 3 }
    /// ~380 ms before the reply field takes focus (after the sheet rises).
    static var focus: UInt64 { L02Timing.beat * 3 / 4 }
    /// Peak of the like / favourite burst.
    static var burst: UInt64 { L02Timing.beat / 3 }
}

// MARK: - Data

private struct L02SQPic: Identifiable {
    let id: String
    let symbol: String
    let tint: Color
    /// Live server image (nil for the prototype pictures).
    var url: String? = nil
}

private enum L02SQData {
    static let night = L02SQPic(id: "fe-night", symbol: "moon.stars", tint: CheinColor.accent)
    static let flavor = L02SQPic(id: "flavor-tour", symbol: "fork.knife", tint: CheinColor.warning)
    static let slice = L02SQPic(id: "shanghai-slice", symbol: "building.2", tint: CheinColor.textSecondary)
    static let camera = L02SQPic(id: "city-camera", symbol: "camera", tint: CheinColor.success)
    static let hubPics = [night, flavor]
    static let longPics = [slice, night, camera]
    static let me = CheinCopy(zh: "探索者", en: "Explorer")

    /// social.js postFor: `p.likes` / `p.comments` come from `P.data.posts` (p1 23/5, p2 41/9); the 城瘾Hub post is 0/2.
    static func likes(_ id: String?) -> Int {
        guard let id, id != "p0", let post = L02Favs.posts.first(where: { $0.id == id }) else { return 0 }
        return post.likes
    }

    static func commentTotal(_ id: String?) -> Int {
        guard let id, id != "p0", let post = L02Favs.posts.first(where: { $0.id == id }) else { return 2 }
        return post.comments
    }
    static let hubName = CheinCopy(zh: "城瘾Hub", en: "Chein Hub")

    static var seed: [L02Comment] {
        [
            L02Comment(id: "c1", who: .init(zh: "林野", en: "Lin Ye"), when: .init(zh: "08-05 10:00", en: "08-05 10:00"), text: .init(zh: "今天沿着街区找到了一处新的城市细节。", en: "Found a new city detail along the neighborhood today."), likes: 3, liked: false, followed: false, mine: false, removed: false),
            L02Comment(id: "c2", who: .init(zh: "阿柚", en: "Ayou"), when: .init(zh: "08-06 21:13", en: "08-06 21:13"), text: .init(zh: "南翔小笼那个窗口真的要排很久，建议工作日去。", en: "The Nanxiang soup dumpling window really has a long line. Go on a weekday."), likes: 1, liked: false, followed: true, mine: false, removed: false)
        ]
    }
}

private enum L02SQSheetKind: Equatable {
    case report
    case reply
    case viewer
    case edit
}

private enum L02SQPop: Equatable {
    case postMenu
    case person
    case deletePost
    case deleteComment(String)
    case blockAuthor
}

// MARK: - Screen

struct L02Square: View {
    let state: String
    /// social.js `square`: `params.id` picks a post from `P.data.posts` (p1 / p2); otherwise the 城瘾Hub post.
    var params: [String: String] = [:]
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var booted = false
    @State private var mode = ""
    @State private var liked = false
    @State private var likeCount = 0
    @State private var saved = false
    @State private var followed = false
    @State private var comments: [L02Comment] = []
    @State private var commentCount = 2
    @State private var commentsFailed = false
    @State private var draft = ""
    @State private var sending = false
    @State private var edited: CheinCopy?

    @State private var sheet: L02SQSheetKind?
    @State private var sheetClose = 0
    @State private var share = false
    @State private var pop: L02SQPop?

    @State private var reason: CheinCopy?
    @State private var reportBusy = false
    @State private var reply = ""
    @State private var replyWho = ""
    @State private var replyBusy = false
    @State private var editText = ""
    @State private var editBusy = false
    @State private var viewerIndex = 0
    @State private var retryBusy = false
    /// The live post (nil = prototype sample data).
    @State private var livePost: L02LiveSquarePost?
    /// What the open report sheet is about (live posts only).
    @State private var reportTarget: CheinReportTarget?
    /// Live comment id → author member id, so a blocked author's comments drop out at once.
    @State private var commentAuthors: [String: Int] = [:]
    @ObservedObject private var blocked = CheinBlocked.shared

    @State private var hapLight = 0
    @State private var hapSelect = 0
    @State private var hapMedium = 0
    @State private var hapSuccess = 0
    @State private var hapWarn = 0

    @FocusState private var composing: Bool
    @FocusState private var replying: Bool
    @FocusState private var editing: Bool

    private var live: String { mode.isEmpty ? state : mode }
    private var own: Bool { live == "owner" }

    var body: some View {
        ZStack {
            content
            overlays
        }
        .l02Screen()
        .cheinHaptic(.light, trigger: hapLight)
        .cheinHaptic(.selection, trigger: hapSelect)
        .cheinHaptic(.medium, trigger: hapMedium)
        .cheinHaptic(.success, trigger: hapSuccess)
        .cheinHaptic(.warning, trigger: hapWarn)
        .onAppear {
            guard !booted else { return }
            booted = true
            reset(state == "report" ? "normal" : state)
            if state == "report" { openSheet(.report) }
        }
        .onChange(of: state) { _, next in reset(next) }
        .task { await loadLive(first: true) }
        .task(id: live) {
            guard live == "submitting" else { return }
            try? await Task.sleep(nanoseconds: L02SQTime.submitting)
            guard live == "submitting" else { return }
            sending = false
            withAnimation(CheinMotion.push) { mode = "normal" }
            session.say(CheinCopy(zh: "评论已发布", en: "Comment posted"), lang)
            buzz(.success)
        }
    }

    // MARK: State plumbing

    private func reset(_ next: String) {
        mode = next
        liked = false
        saved = false
        followed = false
        commentsFailed = next == "comments-error"
        if L02SocialLive.data != nil {
            // The live read fills these; until then nothing from the sample post shows.
            likeCount = 0
            comments = []
            commentCount = 0
        } else {
            likeCount = L02SQData.likes(params["id"])
            comments = (next == "comments-empty" || next == "comments-error") ? [] : L02SQData.seed
            commentCount = next == "comments-empty" ? 0 : L02SQData.commentTotal(params["id"])
        }
        draft = ""
        sending = next == "submitting"
        edited = nil
        sheet = nil
        share = false
        pop = nil
        reason = nil
        retryBusy = false
    }

    private func buzz(_ kind: CheinHaptic) {
        switch kind {
        case .selection: hapSelect += 1
        case .medium: hapMedium += 1
        case .success: hapSuccess += 1
        case .warning: hapWarn += 1
        default: hapLight += 1
        }
    }

    private func say(_ copy: CheinCopy) {
        session.say(copy, lang)
    }

    // MARK: Copy

    /// The fixture post named by `params.id` (social.js: `P.data.posts.find(id)`).
    private var basePost: L02PostCard? {
        guard let id = params["id"], id != "p0" else { return nil }
        return L02Favs.posts.first { $0.id == id }
    }

    private var postText: CheinCopy {
        if let edited { return edited }
        if let livePost { return CheinCopy(zh: livePost.text, en: livePost.text) }
        if live == "long-value" { return L02SquareCopy.long }
        return basePost?.text ?? L02SquareCopy.hub
    }

    private var author: CheinCopy {
        if let livePost { return CheinCopy(zh: livePost.author, en: livePost.author) }
        return own ? L02SQData.me : (basePost?.who ?? L02SQData.hubName)
    }

    private var when: CheinCopy {
        if let livePost { return CheinCopy(zh: livePost.when, en: livePost.when) }
        // proto.js enDates: "N 小时前" → "Nh ago", "N天前" → "Nd ago".
        if own { return CheinCopy(zh: "2 小时前", en: "2h ago") }
        guard let post = basePost else { return CheinCopy(zh: "405天前", en: "405d ago") }
        if post.when.zh.hasSuffix(" 小时前") {
            let hours = post.when.zh.replacingOccurrences(of: " 小时前", with: "")
            return CheinCopy(zh: post.when.zh, en: "\(hours)h ago")
        }
        return post.when
    }

    private var pics: [L02SQPic] {
        if let livePost {
            return livePost.imageURLs.enumerated().map { index, url in
                L02SQPic(id: "live-\(index)", symbol: "photo", tint: CheinColor.accent, url: url)
            }
        }
        switch live {
        case "no-media": return []
        case "long-value": return L02SQData.longPics
        default:
            if let post = basePost { return [post.id == "p2" ? L02SQData.slice : L02SQData.night] }
            return L02SQData.hubPics
        }
    }

    // MARK: Content per state

    @ViewBuilder
    private var content: some View {
        switch live {
        case "loading": loadingView
        case "error": errorView
        case "gone", "missing-param", "closed", "unavailable": goneView
        default:
            if blocked.contains(livePost?.authorID) { goneView } else { thread }
        }
    }

    private var navBar: some View {
        HStack {
            L02Back { session.pop() }
                .accessibilityLabel(Text(L02Copy.back.text(lang)))
            Spacer(minLength: CheinSpace.side)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var loadingView: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap * 3 / 4) {
            navBar
            HStack(spacing: L02SQMetric.gap) {
                L02SQShimmer(circle: true)
                    .frame(width: L02SQMetric.avatar, height: L02SQMetric.avatar)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L02SQFraction(fraction: 0.4) {
                        L02SQShimmer().frame(height: CheinSpace.side)
                    }
                    L02SQFraction(fraction: 0.25) {
                        L02SQShimmer().frame(height: CheinRadius.s)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L02SQShimmer()
                    .frame(maxWidth: .infinity)
                    .frame(height: CheinSpace.side)
                L02SQFraction(fraction: 0.8) {
                    L02SQShimmer().frame(height: CheinSpace.side)
                }
                L02SQShimmer()
                    .frame(maxWidth: .infinity)
                    .frame(height: L02SQMetric.mediaHeight)
                    .padding(.top, CheinRadius.xs * 3 / 4)
            }
            .padding(.leading, L02SQMetric.indent)
            .padding(.trailing, CheinSpace.side)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载帖文", en: "Loading post").text(lang)))
    }

    private var errorView: some View {
        VStack(spacing: 0) {
            navBar
            L02SQStateBox(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "动态加载失败", en: "Couldn't load updates").text(lang),
                detail: L02Copy.net.text(lang),
                button: L02Copy.retry.text(lang),
                busy: retryBusy
            ) {
                retry { mode = "normal" }
            }
            // P.ui.error has only 重试; going back is the system back (UI-STANDARD §4: no bottom back).
            Spacer(minLength: 0)
        }
    }

    private var goneCopy: (CheinCopy, CheinCopy) {
        switch live {
        case "gone": return (.init(zh: "链接已失效", en: "Link has expired"), L02Copy.back)
        case "missing-param": return (.init(zh: "没有找到这条帖文", en: "Couldn't find this post"), .init(zh: "返回上一页", en: "Back to previous page"))
        case "closed": return (.init(zh: "社区暂未开放", en: "Community isn’t open yet"), .init(zh: "返回上一页", en: "Back to previous page"))
        case _ where blocked.contains(livePost?.authorID):
            return (.init(zh: "你已拉黑该作者，不再显示 TA 的内容", en: "You blocked this author. Their posts are hidden."), .init(zh: "返回上一页", en: "Back to previous page"))
        default: return (.init(zh: "这条帖文暂不可用", en: "This post is unavailable right now"), .init(zh: "返回上一页", en: "Back to previous page"))
        }
    }

    private var goneView: some View {
        let copy = goneCopy
        return VStack(spacing: 0) {
            navBar
            L02SQStateBox(symbol: "tray", title: copy.0.text(lang), button: copy.1.text(lang), primary: false) {
                session.pop()
            }
            Spacer(minLength: 0)
        }
    }

    private func retry(_ done: @escaping () -> Void) {
        guard !retryBusy else { return }
        retryBusy = true
        if L02SocialLive.data != nil {
            Task { @MainActor in
                await loadLive(first: false)
                retryBusy = false
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: L02SQTime.busy)
            retryBusy = false
            withAnimation(CheinMotion.push) { done() }
            buzz(.success)
        }
    }

    // MARK: Live data

    /// Reads the post and its comments from the app. Without a live provider the prototype states stay as they are.
    private func loadLive(first: Bool) async {
        guard let data = L02SocialLive.data else { return }
        if first { mode = "loading" }
        let result: CheinLoad<L02LiveSquarePost> = await data.squarePost(id: params["id"])
        switch result {
        case .loaded(let post):
            livePost = post
            liked = post.liked
            likeCount = post.likes
            commentCount = post.commentTotal
            commentsFailed = post.commentsFailed
            commentAuthors = Dictionary(post.comments.compactMap { item in item.authorID.map { (item.id, $0) } },
                                        uniquingKeysWith: { first, _ in first })
            comments = post.comments.map { item in
                L02Comment(id: item.id, who: CheinCopy(zh: item.author, en: item.author), when: CheinCopy(zh: item.when, en: item.when),
                           text: item.removed ? CheinCopy(zh: "该评论已删除", en: "This comment has been deleted") : CheinCopy(zh: item.text, en: item.text),
                           likes: item.likes, liked: item.liked, followed: item.mine, mine: item.mine, removed: item.removed)
            }
            // Owner edit / delete have no live write here yet, so a live post always opens as a reader.
            withAnimation(CheinMotion.push) { mode = "normal" }
            if !first { buzz(.success) }
        case .empty:
            withAnimation(CheinMotion.push) { mode = "gone" }
        case .failed:
            withAnimation(CheinMotion.push) { mode = livePost == nil ? "error" : "normal" }
            if !first { buzz(.warning) }
        case .loading:
            break
        }
    }

    private func undoLike(_ on: Bool, _ result: L02LiveWrite) {
        if result == .unknown {
            say(CheinCopy(zh: "点赞待确认，请稍后刷新", en: "Like not confirmed. Refresh later."))
            return
        }
        withAnimation(CheinMotion.pop) {
            liked = !on
            likeCount += on ? -1 : 1
        }
        buzz(.warning)
        say(writeFailure(result))
    }

    private func writeFailure(_ result: L02LiveWrite) -> CheinCopy {
        switch result {
        case .signInRequired: return CheinCopy(zh: "请先登录", en: "Sign in first")
        case .failed(let message) where !message.isEmpty:
            // u3-allin-1226: only a short Chinese reason of the server, on the Chinese page; English gets our line.
            return L02Reason.copy(message, else: CheinCopy(zh: "操作失败，请稍后重试", en: "Something went wrong. Try again later."))
        case .unknown: return CheinCopy(zh: "结果待确认，请稍后刷新", en: "Not confirmed yet. Refresh later.")
        default: return CheinCopy(zh: "操作失败，请稍后重试", en: "Something went wrong. Try again later.")
        }
    }

    /// Live posts: actions without a live write say so instead of pretending to succeed.
    @discardableResult
    private func notLiveYet() -> Bool {
        guard livePost != nil else { return false }
        buzz(.warning)
        say(CheinCopy(zh: "这个操作暂时还不能用", en: "This action isn't available yet"))
        return true
    }

    // MARK: Thread

    private var thread: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                navBar
                header
                postBody
                commentsSection
            }
            .padding(.bottom, CheinSpace.sectionTop * 4)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) { composer }
        .background(CheinPaper.ground.ignoresSafeArea())
    }

    private var header: some View {
        HStack(spacing: L02SQMetric.gap) {
            Button {
                openPop(.person)
            } label: {
                L02SQAvatar(name: author.text(lang), size: L02SQMetric.avatar, mine: own)
            }
            .buttonStyle(L02PressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "打开用户主页", en: "Open user profile").text(lang)))
            .cheinMenuSource()
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
                : AnyLayout(HStackLayout(spacing: L02SQMetric.gap))
            layout {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    Text(author.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    Text(when.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(L02SQTone.ink3)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: L02SQMetric.gap) {
                    // u3-allin-1226: following is not in 1.0 and has no live write; a live post shows no 关注 (the
                    // person menu already drops it), so no tap ends in 这个操作暂时还不能用.
                    if !own && livePost == nil { followPill }
                    L02SQGlassButton(system: "ellipsis", label: CheinCopy(zh: "更多操作", en: "More actions").text(lang)) {
                        openPop(.postMenu)
                    }
                    .cheinMenuSource()
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs / 2)
    }

    private var followPill: some View {
        Button {
            if notLiveYet() { return }
            withAnimation(CheinMotion.pop) { followed.toggle() }
            buzz(.selection)
            say(followed ? L02Copy.following : L02Copy.unfollowed)
        } label: {
            Text(followed ? L02Copy.following.text(lang) : L02Copy.follow.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(followed ? CheinPaper.ink2 : CheinColor.primaryText)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .padding(.horizontal, CheinSpace.side * 7 / 8)
                .frame(minHeight: L02SQMetric.follow)
                .background(followed ? CheinPaper.fill : CheinColor.primaryFill, in: Capsule())
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "关注：\(author.zh)", en: "Follow \(author.en)").text(lang)))
        .accessibilityAddTraits(followed ? .isSelected : [])
    }

    private var postBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(postText.text(lang))
                .font(.chein(.subhead))
                .lineSpacing(CheinRadius.xs * 3 / 4)
                .foregroundStyle(CheinPaper.ink)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .l02Wrap()
            if !pics.isEmpty { media }
            if live == "long-value" { playCard }
            actions
        }
        .padding(.leading, L02SQMetric.indent)
        .padding(.trailing, CheinSpace.side)
        .padding(.top, CheinRadius.xs * 3 / 4)
    }

    @ViewBuilder
    private var media: some View {
        let list = pics
        if list.count == 1 {
            picTile(list[0], index: 0, wide: true)
                .padding(.top, CheinSpace.cardGap * 3 / 4)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinRadius.xs) {
                    ForEach(Array(list.enumerated()), id: \.element.id) { index, pic in
                        picTile(pic, index: index, wide: false)
                    }
                }
                .scrollTargetLayout()
                .padding(.trailing, CheinSpace.side)
            }
            .scrollTargetBehavior(.viewAligned)
            .padding(.trailing, -CheinSpace.side)
            .padding(.top, CheinSpace.cardGap * 3 / 4)
        }
    }

    private func picTile(_ pic: L02SQPic, index: Int, wide: Bool) -> some View {
        Button {
            viewerIndex = index
            openSheet(.viewer)
        } label: {
            L02SQPicView(pic: pic)
                .frame(width: wide ? nil : L02SQMetric.mediaWidth, height: L02SQMetric.mediaHeight)
                .frame(maxWidth: wide ? .infinity : nil)
                .clipShape(CheinRadius.continuous(CheinRadius.s))
                .contentShape(CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(L02PressStyle(scale: 0.97))
        .accessibilityLabel(Text(CheinCopy(zh: "帖文图片 \(index + 1)", en: "Post image \(index + 1)").text(lang)))
        .accessibilityHint(Text(CheinCopy(zh: "查看大图", en: "View full-size image").text(lang)))
    }

    private var playCard: some View {
        VStack(spacing: 0) {
            L02SQPicView(pic: L02SQData.slice)
                .frame(maxWidth: .infinity)
                .frame(height: L02SQMetric.playCover)
                .clipped()
            HStack(spacing: L02SQMetric.gap) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    Text(CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project").text(lang))
                        .font(.chein(.subhead, weight: .bold))
                        .foregroundStyle(CheinPaper.ink)
                        .l02Wrap()
                    Text(CheinCopy(zh: "已完成 · 4 个节点 · 9.4 km", en: "Completed · 4 stops · 9.4 km").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                        .l02Wrap()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                L02SQBusyPill(title: CheinCopy(zh: "用这个模板", en: "Use this template").text(lang), primary: false, small: true) {
                    session.open(CheinLink.to("template-detail"), item: "t2")
                }
                L02SQBusyPill(title: CheinCopy(zh: "去玩", en: "Play").text(lang), small: true) {
                    session.open(CheinLink.to("roam-start"), item: "t2")
                }
            }
            .padding(.horizontal, CheinSpace.side * 7 / 8)
            .padding(.vertical, CheinRadius.s)
        }
        .background(CheinPaper.card)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .contentShape(CheinRadius.continuous(CheinRadius.m))
        .onTapGesture {
            buzz(.light)
            session.open(CheinLink.to("topic-detail"), item: "t2")
        }
        .accessibilityAddTraits(.isButton)
        .padding(.top, CheinSpace.cardGap * 3 / 4)
    }

    private var actions: some View {
        L02Flow(spacing: CheinRadius.xs / 2) {
            L02SQAct(
                system: liked ? "heart.fill" : "heart",
                count: likeCount,
                tint: CheinPaper.ink,
                label: CheinCopy(zh: "点赞，当前 \(likeCount)", en: "Like, currently \(likeCount)").text(lang),
                isOn: liked,
                bursts: true,
                haptic: .light
            ) {
                withAnimation(CheinMotion.pop) {
                    liked.toggle()
                    likeCount += liked ? 1 : -1
                }
                if let data = L02SocialLive.data, let post = livePost {
                    let on = liked
                    Task { @MainActor in
                        let result: L02LiveWrite = await data.squareLike(postID: post.id, on: on)
                        if result != .done { undoLike(on, result) }
                    }
                }
            }
            L02SQAct(
                system: "bubble.left",
                count: commentCount,
                tint: CheinPaper.ink,
                label: CheinCopy(zh: "评论，当前 \(commentCount)", en: "Comment, currently \(commentCount)").text(lang)
            ) {
                if !sending { composing = true }
            }
            L02SQAct(
                system: saved ? "star.fill" : "star",
                tint: saved ? CheinColor.warning : CheinPaper.ink,
                label: saved ? CheinCopy(zh: "取消收藏", en: "Remove from saved").text(lang) : CheinCopy(zh: "收藏帖文", en: "Save post").text(lang),
                isOn: saved,
                bursts: true,
                haptic: .light
            ) {
                if notLiveYet() { return }
                withAnimation(CheinMotion.pop) { saved.toggle() }
                say(saved ? CheinCopy(zh: "已收藏，可在「我的收藏」查看", en: "Saved; find it in My Saved") : CheinCopy(zh: "已取消收藏", en: "Removed from saved"))
            }
            L02SQAct(
                system: "square.and.arrow.up",
                tint: CheinPaper.ink,
                label: CheinCopy(zh: "转发帖文", en: "Repost post").text(lang)
            ) {
                openShare()
            }
        }
        // Keep the first icon on the post text edge while expanding its tap target.
        .padding(.leading, -CheinHit.minimum / 4)
        .padding(.top, CheinRadius.xs)
    }

    // MARK: Comments

    private var commentsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle()
                .fill(CheinPaper.line)
                .frame(height: L02SQMetric.hairline)
            commentList
                .padding(.top, CheinRadius.xs * 3 / 4)
        }
        .padding(.top, L02SQMetric.gap)
    }

    @ViewBuilder
    private var commentList: some View {
        if commentsFailed {
            L02SQStateBox(
                title: CheinCopy(zh: "评论加载失败", en: "Couldn't load comments").text(lang),
                button: L02Copy.retry.text(lang),
                busy: retryBusy,
                compact: true
            ) {
                retry {
                    commentsFailed = false
                    comments = livePost == nil ? L02SQData.seed + comments : comments
                }
            }
        } else if visibleComments.isEmpty {
            L02SQStateBox(
                symbol: "bubble.left",
                title: CheinCopy(zh: "还没有评论", en: "No comments yet").text(lang),
                detail: CheinCopy(zh: "来说第一句吧", en: "Say the first thing").text(lang)
            )
        } else {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(visibleComments) { item in
                    commentRow(item)
                        .transition(.asymmetric(insertion: .offset(y: CheinSpace.side).combined(with: .opacity), removal: .opacity))
                }
            }
        }
    }

    private var visibleComments: [L02Comment] {
        comments.filter { !blocked.contains(commentAuthors[$0.id]) }
    }

    private func index(of id: String) -> Int? {
        comments.firstIndex(where: { $0.id == id })
    }

    private func commentRow(_ item: L02Comment) -> some View {
        HStack(alignment: .top, spacing: L02SQMetric.gap) {
            commentAvatar(item)
            VStack(alignment: .leading, spacing: CheinRadius.xs * 3 / 8) {
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CheinRadius.xs))
                layout {
                    Text(item.who.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    if !typeSize.isAccessibilitySize { Spacer(minLength: CheinRadius.xs) }
                    Text(item.when.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(L02SQTone.ink3)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                }
                Text(item.text.text(lang))
                    .font(item.removed ? Font.chein(.subhead).italic() : Font.chein(.subhead))
                    .lineSpacing(CheinRadius.xs / 2)
                    .foregroundStyle(item.removed ? L02SQTone.ink3 : CheinPaper.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .l02Wrap()
                if !item.removed {
                    commentLine(item)
                        .transition(.opacity)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinHit.minimum * 2, alignment: .top)
        .accessibilityElement(children: .contain)
    }

    private func commentAvatar(_ item: L02Comment) -> some View {
        Button {
            if livePost != nil {
                // My own comment, just posted, has no author id yet: my picture opens nothing.
                if !item.mine { openMember(commentAuthors[item.id]) }
            } else {
                session.open(CheinLink.to("friend-profile"), params: ["name": item.who.zh])
            }
        } label: {
            L02SQAvatar(name: item.who.text(lang), size: L02SQMetric.small, mine: item.mine)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "打开用户主页", en: "Open user profile").text(lang)))
        .overlay {
            if !item.mine && !item.followed && !item.removed && livePost == nil {
                followBadge(item)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            }
        }
        .padding(-CheinRadius.xs / 2)
    }

    private func followBadge(_ item: L02Comment) -> some View {
        let badge = L02SQMetric.badge
        let shift = CheinHit.minimum - badge
        return Button {
            if notLiveYet() { return }
            if let at = index(of: item.id) {
                withAnimation(CheinMotion.pop) { comments[at].followed = true }
            }
            buzz(.selection)
            say(L02Copy.following)
        } label: {
            Image(systemName: "plus")
                .font(.chein(.caption, weight: .bold))
                .imageScale(.small)
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: L02SQMetric.badge, height: L02SQMetric.badge)
                .background(CheinColor.primaryFill, in: Circle())
                .overlay(Circle().stroke(CheinPaper.ground, lineWidth: 2))
                .offset(x: shift / 2, y: -CheinHit.minimum / 2)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum + badge)
                // On the photo only the badge follows. Expand into the empty gutter below it.
                .contentShape(Path { path in
                    path.addRect(CGRect(x: shift, y: 0, width: badge, height: badge))
                    path.addRect(CGRect(x: 0, y: badge, width: CheinHit.minimum, height: CheinHit.minimum))
                })
        }
        .buttonStyle(L02PressStyle(scale: 0.85))
        .offset(y: shift + badge / 2)
        .accessibilityLabel(Text(CheinCopy(zh: "关注：\(item.who.zh)", en: "Follow \(item.who.en)").text(lang)))
    }

    private func commentLine(_ item: L02Comment) -> some View {
        let likes = item.likes + (item.liked ? 1 : 0)
        return L02Flow(spacing: 0) {
            L02SQAct(
                system: item.liked ? "heart.fill" : "heart",
                count: likes,
                tint: item.liked ? CheinPaper.ink : L02SQTone.ink3,
                label: CheinCopy(zh: "点赞评论，当前 \(likes)", en: "Like comment, currently \(likes)").text(lang),
                small: true,
                isOn: item.liked,
                haptic: .light
            ) {
                if notLiveYet() { return }
                if let at = index(of: item.id) {
                    withAnimation(CheinMotion.pop) { comments[at].liked.toggle() }
                }
            }
            L02SQAct(
                system: "bubble.left",
                tint: L02SQTone.ink3,
                label: CheinCopy(zh: "回复评论", en: "Reply to comment").text(lang),
                small: true
            ) {
                // A live comment has no reply write yet: say so before the player types a whole reply.
                if notLiveYet() { return }
                replyWho = item.who.text(lang)
                reply = ""
                openSheet(.reply)
            }
            if item.mine {
                lineText(CheinCopy(zh: "删除", en: "Delete"), label: CheinCopy(zh: "删除评论", en: "Delete comment")) {
                    // A live comment has no delete write yet: say so before asking 删除这条评论？.
                    if notLiveYet() { return }
                    openPop(.deleteComment(item.id))
                }
            } else {
                lineText(CheinCopy(zh: "举报", en: "Report"), label: CheinCopy(zh: "举报评论", en: "Report comment")) {
                    reason = nil
                    reportTarget = livePost == nil ? nil : Int(item.id).map { CheinReportTarget.comment(id: $0) }
                    openSheet(.report)
                }
            }
        }
        .padding(.leading, -CheinRadius.xs * 3 / 4)
        .padding(.vertical, -CheinRadius.xs)
        .padding(.top, 5)
    }

    private func lineText(_ title: CheinCopy, label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(L02SQTone.ink3)
                .lineLimit(1)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle(scale: 0.9))
        .accessibilityLabel(Text(label.text(lang)))
    }

    // MARK: Composer

    private var composerReady: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var composer: some View {
        HStack(spacing: L02SQMetric.gap) {
            L02SQAvatar(name: L02SQData.me.text(lang), size: L02SQMetric.small, mine: true)
            HStack(spacing: 0) {
                TextField(
                    sending ? CheinCopy(zh: "正在发送…", en: "Sending…").text(lang) : CheinCopy(zh: "留下你的评论", en: "Leave your comment").text(lang),
                    text: $draft
                )
                .font(.chein(.subhead))
                .foregroundStyle(sending ? L02SQTone.ink3 : CheinPaper.ink)
                .focused($composing)
                .submitLabel(.send)
                .onSubmit { send() }
                .disabled(sending)
                .accessibilityLabel(Text(CheinCopy(zh: "评论内容，输入后按发送键提交", en: "Comment text. Press Send to submit").text(lang)))
                if sending {
                    Text(CheinCopy(zh: "发送中", en: "Sending").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                        .lineLimit(1)
                        .padding(.trailing, L02SQMetric.gap)
                        .transition(.opacity)
                        .accessibilityAddTraits(.updatesFrequently)
                } else if composerReady {
                    sendButton
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .padding(.leading, CheinSpace.side)
            .padding(.trailing, sending || !composerReady ? CheinRadius.xs * 3 / 4 : 0)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinPaper.card, in: Capsule())
            .animation(CheinMotion.pop, value: sending)
            .animation(CheinMotion.pop, value: composerReady)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, L02SQMetric.gap)
        .padding(.bottom, composing ? L02SQMetric.gap : 0)
        .background(alignment: .bottom) {
            LinearGradient(
                stops: [
                    .init(color: CheinPaper.ground.opacity(0), location: 0),
                    .init(color: CheinPaper.ground, location: 0.3)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        }
    }

    private var sendButton: some View {
        Button {
            send()
        } label: {
            Image(systemName: "arrow.up")
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: L02SQMetric.send, height: L02SQMetric.send)
                .background(CheinColor.accent, in: Circle())
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle(scale: 0.88))
        .accessibilityLabel(Text(CheinCopy(zh: "发送", en: "Send").text(lang)))
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sending else { return }
        guard !text.isEmpty else {
            buzz(.warning)
            say(CheinCopy(zh: "先写点什么吧", en: "Write something first"))
            return
        }
        buzz(.medium)
        sending = true
        draft = ""
        Task { @MainActor in
            if let data = L02SocialLive.data, let post = livePost {
                let result: L02LiveWrite = await data.squareComment(postID: post.id, text: text)
                guard result == .done else {
                    sending = false
                    if result != .unknown { draft = text }
                    buzz(.warning)
                    say(writeFailure(result))
                    return
                }
            } else {
                try? await Task.sleep(nanoseconds: L02SQTime.send)
            }
            let fresh = L02Comment(
                id: UUID().uuidString,
                who: L02SQData.me,
                when: CheinCopy(zh: "刚刚", en: "Just now"),
                text: CheinCopy(zh: text, en: text),
                likes: 0,
                liked: false,
                followed: true,
                mine: true,
                removed: false
            )
            withAnimation(reduceMotion ? nil : CheinMotion.push) {
                commentsFailed = false
                comments.insert(fresh, at: 0)
                commentCount += 1
            }
            sending = false
            say(CheinCopy(zh: "评论已发布", en: "Comment posted"))
            buzz(.success)
        }
    }

    // MARK: Overlays

    private func openPop(_ next: L02SQPop) {
        withAnimation(CheinMotion.glass) { pop = next }
    }

    private func closePop() {
        withAnimation(CheinMotion.glass) { pop = nil }
    }

    private func openSheet(_ kind: L02SQSheetKind) {
        composing = false
        withAnimation(CheinMotion.glass) { pop = nil }
        sheet = kind
    }

    /// Animated close: the sheet slides away, then clears `sheet` through its onClose.
    private func closeSheet() {
        sheetClose += 1
    }

    private func openShare() {
        composing = false
        withAnimation(CheinMotion.glass) { pop = nil }
        share = true
    }

    @ViewBuilder
    private var overlays: some View {
        if let sheet {
            sheetLayer(sheet)
        } else {
            topLayers
        }
    }

    /// Share and the pop-ups, hosted by the open sheet when there is one.
    @ViewBuilder
    private var topLayers: some View {
        if share {
            L02SharePanel(onClose: { share = false }) { outcome in
                share = false
                say(outcome)
                buzz(.success)
            }
        }
        if let pop {
            popLayer(pop)
        }
    }

    @ViewBuilder
    private func sheetLayer(_ kind: L02SQSheetKind) -> some View {
        switch kind {
        case .report:
            L02SQSheet(title: CheinCopy(zh: "选择举报原因", en: "Choose a report reason").text(lang), fit: .scroll, closeToken: sheetClose, onClose: { sheet = nil }) {
                reportBody.overlay { topLayers }
            }
        case .reply:
            L02SQSheet(title: CheinCopy(zh: "回复评论", en: "Reply to comment").text(lang), fit: .hug, closeToken: sheetClose, onClose: { sheet = nil; replying = false }) {
                replyBody.overlay { topLayers }
            }
        case .viewer:
            L02SQSheet(title: nil, fit: .full, closeToken: sheetClose, onClose: { sheet = nil }) {
                viewerBody.overlay { topLayers }
            }
        case .edit:
            L02SQSheet(title: CheinCopy(zh: "编辑帖文", en: "Edit post").text(lang), fit: .full, closeToken: sheetClose, onClose: { sheet = nil }) {
                editBody.overlay { topLayers }
            }
        }
    }

    // MARK: Report

    private var reportBody: some View {
        let reasons = L02SquareCopy.reasons
        return VStack(spacing: 0) {
            VStack(spacing: 0) {
                ForEach(Array(reasons.enumerated()), id: \.offset) { offset, item in
                    reasonRow(item)
                    if offset < reasons.count - 1 {
                        Rectangle()
                            .fill(CheinPaper.fill)
                            .frame(height: L02SQMetric.hairline / 2)
                            .padding(.leading, CheinSpace.side)
                    }
                }
            }
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            L02SQBusyPill(title: CheinCopy(zh: "提交举报", en: "Submit report").text(lang), wide: true, busy: reportBusy) {
                submitReport()
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side * 7 / 8)
            .padding(.bottom, CheinSpace.side)
        }
    }

    private func reasonRow(_ item: CheinCopy) -> some View {
        let on = reason == item
        return Button {
            reason = item
            buzz(.selection)
        } label: {
            HStack(spacing: CheinSpace.side) {
                Text(item.text(lang))
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinPaper.ink)
                    .l02Wrap()
                Spacer(minLength: CheinSpace.side)
                Image(systemName: "checkmark")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.accent)
                    .opacity(on ? 1 : 0)
                    .scaleEffect(on ? 1 : 0.6)
                    .animation(CheinMotion.pop, value: on)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: CheinHit.minimum + CheinRadius.xs / 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle(scale: 0.98))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func submitReport() {
        guard !reportBusy else { return }
        guard reason != nil else {
            buzz(.warning)
            say(CheinCopy(zh: "请选择举报原因", en: "Choose a report reason"))
            return
        }
        reportBusy = true
        if livePost != nil {
            guard let target = reportTarget, let picked = reason, let safety = CheinSafety.data else {
                reportBusy = false
                notLiveYet()
                return
            }
            Task { @MainActor in
                let result = await safety.report(target, reason: picked.zh, note: "")
                reportBusy = false
                guard result == .done else {
                    let text = CheinSafety.failureText(result)
                    buzz(.warning)
                    say(CheinCopy(zh: text.zh, en: text.en))
                    return
                }
                reason = nil
                closeSheet()
                say(CheinCopy(zh: "举报已提交，我们会尽快处理", en: "Report submitted. We'll handle it soon"))
                buzz(.success)
            }
            return
        }
        // QA-166: the timed success is for previews only; a live screen without a server post must not claim a report.
        guard CheinData.samplesAllowed else {
            reportBusy = false
            buzz(.warning)
            say(CheinCopy(zh: "这条内容暂时不能举报", en: "This post can't be reported right now"))
            return
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: L02SQTime.busy)
            reportBusy = false
            reason = nil
            closeSheet()
            say(CheinCopy(zh: "举报已提交，我们会尽快处理", en: "Report submitted. We'll handle it soon"))
            buzz(.success)
        }
    }

    private func blockAuthor() {
        if livePost?.mine == true || own {
            buzz(.warning)
            say(CheinCopy(zh: "不能拉黑自己", en: "You can't block yourself"))
            return
        }
        guard let id = livePost?.authorID, let safety = CheinSafety.data else {
            if livePost != nil { notLiveYet(); return }
            buzz(.warning)
            say(CheinCopy(zh: "已拉黑 \(author.zh)", en: "Blocked \(author.en)"))
            return
        }
        let name = author.zh
        Task { @MainActor in
            let result = await safety.block(memberID: id, name: name)
            guard result == .done else {
                let text = CheinSafety.failureText(result)
                buzz(.warning)
                say(CheinCopy(zh: text.zh, en: text.en))
                return
            }
            buzz(.warning)
            say(CheinCopy(zh: "已拉黑 \(author.zh)", en: "Blocked \(author.en)"))
        }
    }

    // MARK: Reply

    private var replyBody: some View {
        HStack(spacing: L02SQMetric.gap) {
            L02SQAvatar(name: L02SQData.me.text(lang), size: L02SQMetric.small - L02SQMetric.hairline * 2, mine: true)
            TextField(CheinCopy(zh: "回复 \(replyWho)", en: "Reply to \(replyWho)").text(lang), text: $reply)
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink)
                .focused($replying)
                .submitLabel(.send)
                .onSubmit { submitReply() }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinPaper.card, in: Capsule())
                .accessibilityLabel(Text(CheinCopy(zh: "回复内容", en: "Reply content").text(lang)))
            L02SQBusyPill(title: L02Copy.done.text(lang), small: true, busy: replyBusy) {
                submitReply()
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side + CheinRadius.xs / 4)
        .task {
            try? await Task.sleep(nanoseconds: L02SQTime.focus)
            replying = true
        }
    }

    private func submitReply() {
        guard !replyBusy else { return }
        guard !reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            buzz(.warning)
            say(CheinCopy(zh: "先写点什么吧", en: "Write something first"))
            return
        }
        if notLiveYet() { return }
        replyBusy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: L02SQTime.busy)
            replyBusy = false
            reply = ""
            replying = false
            closeSheet()
            say(CheinCopy(zh: "回复已发送", en: "Reply sent"))
            buzz(.success)
        }
    }

    // MARK: Viewer

    private var viewerBody: some View {
        let list = pics
        return VStack(spacing: 0) {
            HStack {
                Text("\(min(viewerIndex, max(list.count - 1, 0)) + 1) / \(list.count)")
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                    .monospacedDigit()
                Spacer(minLength: CheinSpace.side)
                CheinGlassClose { closeSheet() }
                    .accessibilityLabel(Text(L02Copy.close.text(lang)))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, L02SQMetric.gap)
            TabView(selection: $viewerIndex) {
                ForEach(Array(list.enumerated()), id: \.element.id) { index, pic in
                    L02SQPicView(pic: pic, large: true)
                        .tag(index)
                        .accessibilityLabel(Text(CheinCopy(zh: "大图", en: "Large image").text(lang)))
                }
            }
            .l02sqPaged()
            .frame(height: L02SQMetric.viewer)
            .background(CheinPaper.ground)
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinRadius.xs)
            .onChange(of: viewerIndex) { _, _ in buzz(.selection) }
            HStack(spacing: L02SQMetric.gap) {
                // Nothing is written to Photos here, so the save stays in previews only.
                if CheinData.samplesAllowed {
                    L02SQBusyPill(title: CheinCopy(zh: "保存", en: "Save").text(lang), system: "arrow.down", primary: false, wide: true, haptic: .light) {
                        say(L02Copy.savedPhotos)
                        buzz(.success)
                    }
                }
                L02SQBusyPill(title: L02Copy.share.text(lang), system: "square.and.arrow.up", primary: false, wide: true, haptic: .light) {
                    share = true
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.cardGap * 7 / 8)
        }
        .padding(.bottom, CheinSpace.sectionTop)
    }

    // MARK: Edit

    private var editBody: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            TextEditor(text: $editText)
                .font(.chein(.body))
                .foregroundStyle(CheinPaper.ink)
                .scrollContentBackground(.hidden)
                .focused($editing)
                .padding(CheinRadius.s * 3 / 2)
                .frame(minHeight: L02SQMetric.editor)
                .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
                .overlay(
                    CheinRadius.continuous(CheinRadius.card)
                        .fill(CheinPaper.fill)
                        .opacity(editing ? 0.6 : 0)
                        .allowsHitTesting(false)
                )
                .animation(CheinMotion.glass, value: editing)
                .accessibilityLabel(Text(CheinCopy(zh: "正文", en: "Body").text(lang)))
                .onChange(of: editText) { _, next in
                    if next.count > 500 { editText = String(next.prefix(500)) }
                }
            HStack(alignment: .firstTextBaseline) {
                Text(CheinCopy(zh: "只改正文，图片、地点和关联保留", en: "Edits text only. Images, places, and links are kept").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(L02SQTone.ink3)
                    .l02Wrap()
                Spacer(minLength: CheinSpace.side)
                Text("\(editText.count)/500")
                    .font(.chein(.caption))
                    .foregroundStyle(L02SQTone.ink3)
                    .monospacedDigit()
            }
            .padding(.horizontal, CheinRadius.xs * 3 / 4)
            L02SQBusyPill(title: L02Copy.save.text(lang), wide: true, busy: editBusy) {
                submitEdit()
            }
            .padding(.top, CheinSpace.side)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.sectionTop)
        .onAppear { editText = postText.text(lang) }
    }

    private func submitEdit() {
        guard !editBusy else { return }
        let text = editText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            buzz(.warning)
            say(CheinCopy(zh: "先写点什么吧", en: "Write something first"))
            return
        }
        if notLiveYet() { return }
        editBusy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: L02SQTime.busy)
            editBusy = false
            withAnimation(CheinMotion.push) { edited = CheinCopy(zh: text, en: text) }
            closeSheet()
            say(CheinCopy(zh: "已保存修改", en: "Changes saved"))
            buzz(.success)
        }
    }

    // MARK: Pop-ups (Revolut action sheets + dialogs)

    @ViewBuilder
    private func popLayer(_ kind: L02SQPop) -> some View {
        switch kind {
        case .postMenu:
            L02Menu(title: CheinCopy(zh: "帖文操作", en: "Post actions").text(lang), rows: menuRows, onClose: { closePop() })
        case .person:
            L02Menu(title: author.text(lang), rows: personRows, onClose: { closePop() })
        case .deletePost:
            L02ConfirmCard(
                title: CheinCopy(zh: "删除这条帖文？", en: "Delete this post?").text(lang),
                message: CheinCopy(zh: "删除后其他人将看不到它，评论也会一起移除。", en: "Once deleted, others can no longer see it, and its comments are removed too.").text(lang),
                confirm: L02Copy.delete.text(lang),
                cancel: L02Copy.cancel.text(lang),
                danger: true,
                onConfirm: {
                    closePop()
                    withAnimation(CheinMotion.push) { mode = "unavailable" }
                },
                onCancel: { closePop() }
            )
        case .blockAuthor:
            L02ConfirmCard(
                title: CheinCopy(zh: "拉黑 \(author.zh)？", en: "Block \(author.en)?").text(lang),
                message: CheinCopy(zh: "拉黑后不再显示 TA 的帖文和评论，TA 也不能给你发消息。", en: "You won't see their posts or comments, and they can't message you.").text(lang),
                confirm: CheinCopy(zh: "拉黑", en: "Block").text(lang),
                cancel: L02Copy.cancel.text(lang),
                danger: true,
                onConfirm: {
                    closePop()
                    blockAuthor()
                },
                onCancel: { closePop() }
            )
        case .deleteComment(let id):
            L02ConfirmCard(
                title: CheinCopy(zh: "删除这条评论？", en: "Delete this comment?").text(lang),
                message: CheinCopy(zh: "删除后无法恢复。", en: "This can't be undone.").text(lang),
                confirm: L02Copy.delete.text(lang),
                cancel: L02Copy.cancel.text(lang),
                danger: true,
                onConfirm: {
                    closePop()
                    if notLiveYet() { return }
                    if let at = index(of: id) {
                        withAnimation(CheinMotion.push) {
                            comments[at].removed = true
                            comments[at].text = CheinCopy(zh: "该评论已删除", en: "This comment has been deleted")
                        }
                    }
                    say(CheinCopy(zh: "评论已删除", en: "Comment deleted"))
                },
                onCancel: { closePop() }
            )
        }
    }

    private var menuRows: [(String, Bool, () -> Void)] {
        if own {
            return [
                (CheinCopy(zh: "编辑", en: "Edit").text(lang), false, {
                    buzz(.selection)
                    editText = postText.text(lang)
                    openSheet(.edit)
                }),
                (L02Copy.delete.text(lang), true, {
                    buzz(.warning)
                    openPop(.deletePost)
                })
            ]
        }
        var rows: [(String, Bool, () -> Void)] = [
            (L02Copy.share.text(lang), false, {
                buzz(.selection)
                openShare()
            }),
            (CheinCopy(zh: "举报", en: "Report").text(lang), false, {
                buzz(.selection)
                reason = nil
                reportTarget = livePost.flatMap { Int($0.id) }.map { CheinReportTarget.post(id: $0) }
                openSheet(.report)
            })
        ]
        if livePost?.mine != true {
            rows.append((CheinCopy(zh: "拉黑作者", en: "Block author").text(lang), true, {
                buzz(.warning)
                openPop(.blockAuthor)
            }))
        }
        return rows
    }

    /// A live author's public profile by member id (as the community feed opens it).
    private func openMember(_ id: Int?) {
        guard let id else {
            buzz(.warning)
            say(CheinCopy(zh: "主页暂不可用", en: "Profile unavailable"))
            return
        }
        session.open("member-profile", params: ["id": String(id)])
    }

    private var personRows: [(String, Bool, () -> Void)] {
        if livePost != nil {
            // A direct chat needs a conversation id and following has no live write here, so neither row is offered.
            return [
                (CheinCopy(zh: "查看主页", en: "View profile").text(lang), false, {
                    closePop()
                    openMember(livePost?.authorID)
                }),
                (CheinCopy(zh: "拉黑", en: "Block").text(lang), true, {
                    buzz(.warning)
                    openPop(.blockAuthor)
                })
            ]
        }
        return [
            (CheinCopy(zh: "查看主页", en: "View profile").text(lang), false, {
                closePop()
                session.open(CheinLink.to("friend-profile"), params: ["name": author.zh])
            }),
            (CheinCopy(zh: "发私信", en: "Send direct message").text(lang), false, {
                closePop()
                session.open(CheinLink.to("im-chat"), params: ["name": author.zh])
            }),
            (L02Copy.follow.text(lang), false, {
                closePop()
                if notLiveYet() { return }
                withAnimation(CheinMotion.pop) { followed = true }
                buzz(.selection)
                say(CheinCopy(zh: "已关注 \(author.zh)", en: "Following \(author.en)"))
            }),
            (CheinCopy(zh: "拉黑", en: "Block").text(lang), true, {
                buzz(.warning)
                openPop(.blockAuthor)
            })
        ]
    }
}

// MARK: - Sheet (proto.js sheetDrag: 1:1 follow, resisted upward pull, projected snap)

private enum L02SQFit {
    /// Content-sized, never scrolls (short sheets with a focused field).
    case hug
    /// Content-sized up to the medium / large detent, then scrolls.
    case scroll
    /// Full-height sheet 54 pt below the top.
    case full
}

/// Proposes `fraction` of the offered width to its single child (CSS `width: 40%` inside a flex column).
private struct L02SQFraction: Layout {
    let fraction: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let first = subviews.first else { return .zero }
        let width = proposal.width ?? 0
        let child = first.sizeThatFits(ProposedViewSize(width: width * fraction, height: proposal.height))
        return CGSize(width: width, height: child.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let first = subviews.first else { return }
        first.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(width: bounds.width * fraction, height: bounds.height))
    }
}

/// Proposes at most `limit` height to its single child and takes the child's size.

/// C (`.scroll`, `.hug`) or D (`.full` with a title) sheet; the untitled full viewer is an E cover.
private struct L02SQSheet<Content: View>: View {
    let title: String?
    var fit: L02SQFit = .scroll
    var closeToken = 0
    let onClose: () -> Void
    @ViewBuilder var content: () -> Content
    @State private var covered = false

    var body: some View {
        Group {
            if fit == .full && title == nil {
                Color.clear
                    .frame(width: 0, height: 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .onAppear { covered = true }
                    .cheinCover(isPresented: Binding(get: { covered }, set: { value in
                        covered = value
                        if !value { onClose() }
                    })) {
                        ScrollView { content() }
                    }
            } else {
                CheinSheetHost(kind: fit == .full ? .tall : .medium, onClose: onClose) {
                    VStack(spacing: 0) {
                        if let title {
                            Text(title)
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                                .multilineTextAlignment(.center)
                                .l02Wrap()
                                .padding(.horizontal, CheinSpace.side)
                                .padding(.top, CheinSpace.side + CheinRadius.xs)
                                .padding(.bottom, CheinRadius.s * 3 / 2)
                                .accessibilityAddTraits(.isHeader)
                        }
                        if fit == .hug {
                            content()
                            Spacer(minLength: 0)
                        } else {
                            ScrollView { content() }
                                .scrollDismissesKeyboard(.interactively)
                        }
                    }
                }
            }
        }
        .onChange(of: closeToken) { _, _ in onClose() }
    }
}

// MARK: - Small parts

private extension View {
    /// Swipeable photo pager; the page style is iOS-only (the package also builds for macOS).
    @ViewBuilder
    func l02sqPaged() -> some View {
        #if os(iOS)
        self.tabViewStyle(.page(indexDisplayMode: .never))
        #else
        self
        #endif
    }
}


/// Prototype `.state-box`: centred, hairline-bordered, icon disc, title, detail, auto-width pill.
private struct L02SQStateBox: View {
    var symbol: String?
    let title: String
    var detail: String?
    var button: String?
    var primary = true
    var busy = false
    var compact = false
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: L02SQMetric.gap) {
            if let symbol {
                L02HaloTile(symbol: symbol)
            }
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .multilineTextAlignment(.center)
                .l02Wrap()
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .multilineTextAlignment(.center)
                    .l02Wrap()
            }
            if let button, let action {
                L02SQBusyPill(title: button, primary: primary, busy: busy, haptic: primary ? .medium : .light, action: action)
                    .padding(.top, L02SQMetric.gap)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinSpace.sectionTop + CheinRadius.xs * 3 / 4)
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
        .padding(.horizontal, compact ? CheinSpace.side : CheinSpace.titleToContent)
        .padding(.vertical, compact ? CheinSpace.side * 5 / 4 : CheinSpace.sectionTop + CheinRadius.s * 5 / 6)
        .l02Rise()
    }
}

/// White (primary) or grey (secondary) pill; shows a spinner while busy and ignores taps.
private struct L02SQBusyPill: View {
    let title: String
    var system: String?
    var primary = true
    var small = false
    var wide = false
    var busy = false
    var haptic: CheinHaptic = .medium
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            ZStack {
                HStack(spacing: CheinRadius.xs * 3 / 4) {
                    if let system {
                        Image(systemName: system)
                            .font(.chein(.subhead, weight: .semibold))
                    }
                    Text(title)
                        .font(.chein(small ? .footnote : .body, weight: .semibold))
                        .lineLimit(1)
                }
                .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .controlSize(.small)
                        .tint(primary ? CheinColor.primaryText : CheinPaper.ink)
                }
            }
            .foregroundStyle(primary ? CheinColor.primaryText : CheinPaper.ink)
            .padding(.horizontal, small ? CheinRadius.m : CheinSpace.side + CheinRadius.xs * 3 / 4)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: wide ? CheinSpace.cta : (small ? L02SQMetric.small : CheinHit.minimum))
            .background(primary ? CheinColor.primaryFill : CheinPaper.fill, in: Capsule())
            .overlay(
                Capsule()
                    .stroke(CheinPaper.line, lineWidth: L02SQMetric.hairline / 2)
                    .opacity(primary ? 0 : 1)
            )
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle())
        .animation(CheinMotion.pop, value: busy)
        .cheinHaptic(haptic, trigger: taps)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(busy ? .updatesFrequently : [])
    }
}

/// Post / comment action: icon + optional count, press-scale 0.88, burst (1.35) when switched on.
private struct L02SQAct: View {
    let system: String
    var count: Int?
    let tint: Color
    let label: String
    var small = false
    var isOn = false
    var bursts = false
    var haptic: CheinHaptic?
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: small ? CheinRadius.xs / 2 : CheinRadius.xs * 5 / 8) {
                Image(systemName: system)
                    .font(.chein(small ? .footnote : .body, weight: .medium))
                    .scaleEffect(pulse ? 1.35 : 1)
                if let count, count > 0 {
                    Text(L02Format.count(count))
                        .font(.chein(.footnote, weight: small ? .regular : .medium))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
            }
            .foregroundStyle(tint)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle(scale: 0.88))
        .accessibilityLabel(Text(label))
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .cheinHaptic(haptic ?? .light, trigger: haptic == nil ? 0 : taps)
        .onChange(of: isOn) { _, on in
            guard on, bursts, !reduceMotion else { return }
            withAnimation(CheinMotion.pop) { pulse = true }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: L02SQTime.burst)
                withAnimation(CheinMotion.pop) { pulse = false }
            }
        }
    }
}

/// Shimmering skeleton block (prototype `.sk`).
private struct L02SQShimmer: View {
    var circle = false
    @State private var lit = false

    var body: some View {
        (circle ? AnyShape(Circle()) : AnyShape(CheinRadius.continuous(CheinRadius.s)))
            .fill(CheinPaper.card)
            .opacity(lit ? 1 : 0.55)
            .animation(CheinMotion.push.repeatForever(autoreverses: true), value: lit)
            .onAppear { lit = true }
            .accessibilityHidden(true)
    }
}

/// Stand-in for a post photo: a tinted gradient with the subject's glyph.
private struct L02SQPicView: View {
    let pic: L02SQPic
    var large = false

    /// The post photo itself (`assets/<id>.jpg`); the viewer shows it whole (contain).
    var body: some View {
        ZStack {
            CheinPaper.card
            if let url = pic.url {
                L02LivePicture(url: url, fallback: "fe-night.jpg")
            } else {
                CheinPicture("\(pic.id).jpg", mode: large ? .fit : .fill)
            }
        }
    }
}

private struct L02SQAvatar: View {
    let name: String
    let size: CGFloat
    var mine = false

    /// social.js: every author, commenter and `me` uses `assets/avatar.jpg`.
    var body: some View {
        CheinPicture(L02Pic.avatar)
            .frame(width: size, height: size)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }
}

private struct L02SQGlassButton: View {
    let system: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(L02PressStyle(scale: 0.9))
        .accessibilityLabel(Text(label))
    }
}

/// Prototype `--ink3` (#A8A8A8 on #F8F8F8 ink): time stamps, comment actions and the muted lines of 帖文.
fileprivate enum L02SQTone {
    static let ink3: Color = CheinPaper.ink3
}

#Preview("square · 帖文详情 · parity 1220") {
    L02DiscoverScreen(pageID: "square")
        .preferredColorScheme(.dark)
}

#Preview("square · 长文") {
    L02DiscoverScreen(pageID: "square", state: "long-value")
        .preferredColorScheme(.dark)
}
