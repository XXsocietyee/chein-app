import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

// friend-profile (proto/pages/channel/friend-profile.js), blocked-users and social-privacy (zz-social.js).
// im-new lives in People.swift (L06NewMessages), which is what Catalog routes.

// MARK: - friend-profile

fileprivate enum L06PeopleProfileMetrics {
    static let space = "l06-people-profile"
    /// `.channel-pf-hero` height.
    static let hero: CGFloat = CheinSpace.sectionTop * 14
    /// `.channel-pf-fade{top:230px;height:240px}`: the fade to the page ground starts at 230 pt. In the approved page
    /// the scaled, blurred picture melts into it; here the picture is cut at 420 pt, so the fade reaches the page
    /// ground (`fadeSolid` of its height) before the picture ends and no edge shows under the tabs.
    static let fade: CGFloat = CheinSpace.sectionTop * 7 + CheinRadius.card - 2
    static let fadeHeight: CGFloat = CheinSpace.sectionTop * 8
    /// Where in the fade the ground is solid: 0.85 of `hero - fade` (192 pt), about 29 pt above the picture's end.
    static let fadeSolid: CGFloat = 0.85
    /// `bindHeroTitle`: the nav title fades in after 200 pt of scroll.
    static let heroPast: CGFloat = CheinSpace.rowHeight * 3 + CheinRadius.s + 2
    /// `.channel-pf .ring` (84 pt, r3-pf-1219f).
    static let ring: CGFloat = 84
    /// `.acts .btn { height: 46px }`; `.r3-msg { width: 96px }`.
    static let act: CGFloat = 46
    static let message: CGFloat = 96
    static let bar: CGFloat = CheinHit.minimum + CheinRadius.xs
}

fileprivate struct L06PeoplePost: Identifiable {
    let id: String
    let place: CheinCopy
    let when: CheinCopy
    let text: CheinCopy
    let symbol: String
    let likes: Int
    let comments: Int
}

fileprivate enum L06PeopleProfileSheet {
    case avatar, badges, report
}

@MainActor
struct FriendProfileView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinPushedPage) private var systemBack
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let state: String
    @State private var person = "you"
    @State private var phase = "normal"
    @State private var tab = 0
    @State private var following = false
    @State private var fans = 0
    @State private var sheetKind: L06PeopleProfileSheet = .avatar
    @State private var sheetOn = false
    @State private var actions: L06PeopleActionSheet?
    @State private var alert: L06PeopleAlert?
    @State private var scrollY: CGFloat = 0
    @State private var menuToken: UUID?
    @State private var ready = false
    @State private var shown = false
    @State private var pulse = false

    private var book: L06PeopleBook { .shared }
    private var empty: Bool { phase == "empty" }
    private var blocked: Bool { phase == "blocked" }
    private var signedOut: Bool { phase == "signed-out" }
    private var heroPast: Bool { scrollY > L06PeopleProfileMetrics.heroPast }
    private var name: CheinCopy { L06People.name(person) }
    /// Server member id, when the page was opened from live content.
    private var memberID: Int? { session.context["memberID"].flatMap { Int($0) }.flatMap { $0 > 0 ? $0 : nil } }

    var body: some View {
        ZStack(alignment: .top) {
            CheinColor.ground.ignoresSafeArea()
            if phase == "missing" || phase == "error" {
                missingView
            } else if phase == "loading" {
                loadingView
            } else {
                hero
                ScrollView {
                    content
                }
                .coordinateSpace(name: L06PeopleProfileMetrics.space)
                .onPreferenceChange(L06PeopleScrollY.self) { scrollY = $0 }
            }
        }
        .navigationTitle(navTitle)
        // friend-profile.js error/missing: `<div class="lt">个人主页</div>` — a large title above the state box.
        .l06TitleMode(large: phase == "missing" || phase == "error")
        .toolbar {
            if session.canGoBack && !systemBack {
                ToolbarItem(placement: .l06Lead) { CheinBackButton { session.back() } }
            }
        }
        .l06EdgeBack()
        .overlay {
            ZStack {
                L06DragSheet(isPresented: $sheetOn) {
                    sheetContent
                }
                L06PeoplePopups(sheet: $actions, alert: $alert)
            }
        }
        .onAppear(perform: setUp)
        .onChange(of: session.stack.last?.id) { menuToken = nil }
        .onDisappear { menuToken = nil }
    }

    // MARK: setup

    private func setUp() {
        guard !ready else { return }
        ready = true
        person = resolvePerson()
        var next = state
        if next == "normal", book.isBlocked(person) || CheinBlocked.shared.contains(memberID) { next = "blocked" }
        phase = next
        following = state == "following" || ((state == "normal" || state == "empty") && (book.following[person] ?? false))
        fans = (state == "empty" ? 0 : L06People.fans(person)) + (following ? 1 : 0)
        if reduceMotion {
            shown = true
        } else {
            withAnimation(CheinMotion.push) { shown = true }
        }
    }

    private func resolvePerson() -> String {
        let ctx = session.context
        if let id = ctx["person"] ?? ctx["id"], !id.isEmpty { return id }
        if let label = ctx["name"], let id = (L06People.friends + ["hub"]).first(where: { L06People.name($0).zh == label || L06People.name($0).en == label }) {
            return id
        }
        if let peer = ctx["peer"], L06People.friends.contains(peer) { return peer }
        return "you"
    }

    // MARK: chrome

    private var navTitle: String {
        if phase == "missing" || phase == "error" { return CheinCopy(zh: "个人主页", en: "Profile").text(lang) }
        return heroPast && phase != "loading" ? CheinCopy(zh: "主页", en: "Profile").text(lang) : ""
    }

    /// `.channel-pf-hero` + `.channel-pf-fade`: the player's picture, blurred and dimmed, scrolling with the page and
    /// stretching when pulled down.
    private var hero: some View {
        let pull = max(0, -scrollY)
        return ZStack(alignment: .top) {
            // friend-profile.js `hero = p.avatar || 'assets/shanghai-slice.jpg'`, blur(10px) brightness(.55) scale(1.1)
            CheinPicture(L06People.picture(person) ?? "shanghai-slice.jpg")
                .frame(maxWidth: .infinity)
                .frame(height: L06PeopleProfileMetrics.hero + pull)
                .blur(radius: CheinRadius.xs + 2)
                .overlay(CheinColor.settingsGround.opacity(0.45))
                .scaleEffect(1.1)
                .clipped()
            // Ends in the page's own ground (`CheinColor.ground`, the ZStack behind) before the picture ends.
            LinearGradient(stops: [
                .init(color: CheinColor.ground.opacity(0), location: 0),
                .init(color: CheinColor.ground, location: L06PeopleProfileMetrics.fadeSolid),
                .init(color: CheinColor.ground, location: 1),
            ], startPoint: .top, endPoint: .bottom)
                .frame(maxWidth: .infinity)
                .frame(height: L06PeopleProfileMetrics.hero - L06PeopleProfileMetrics.fade)
                .padding(.top, L06PeopleProfileMetrics.fade + pull)
        }
        .frame(maxWidth: .infinity)
        .frame(height: L06PeopleProfileMetrics.fade + L06PeopleProfileMetrics.fadeHeight + pull, alignment: .top)
        .clipped()
        .offset(y: min(0, -scrollY))
        .ignoresSafeArea(edges: .top)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    // MARK: content

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { geo in
                Color.clear.preference(key: L06PeopleScrollY.self, value: -geo.frame(in: .named(L06PeopleProfileMetrics.space)).minY)
            }
            .frame(height: 0)
            identity
                .padding(.top, CheinRadius.xs)
                .modifier(L06PeopleRise(shown: shown, step: 0))
            stats
                .modifier(L06PeopleRise(shown: shown, step: 1))
            if blocked {
                blockedBanner
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            actionRow
                .modifier(L06PeopleRise(shown: shown, step: 2))
            tabBar
                .modifier(L06PeopleRise(shown: shown, step: 3))
            Color.clear.frame(height: CheinRadius.m - 2)
            Group {
                switch tab {
                case 1: achievements
                case 2: about
                default: posts
                }
            }
            .id(tab)
            .transition(.opacity)
            .modifier(L06PeopleRise(shown: shown, step: 4))
            Color.clear.frame(height: CheinSpace.sectionTop + CheinRadius.xs + 2)
        }
        .animation(CheinMotion.push, value: phase)
    }

    private var identity: some View {
        HStack(alignment: .center, spacing: CheinRadius.m) {
            Button { present(.avatar) } label: { ring }
                .buttonStyle(L06ChannelViewsPressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "查看头像", en: "View avatar").text(lang)))
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                L06Label(name, style: .title2, weight: .bold)
                L06Label(empty ? CheinCopy(zh: "Lv.1 城市探索者", en: "Lv.1 City Explorer") : L06People.level(person), style: .footnote, weight: .semibold, color: CheinColor.textTertiary)
                HStack(spacing: CheinRadius.xs / 2) {
                    Image(systemName: "safari")
                        .font(.chein(.caption, weight: .semibold))
                        .accessibilityHidden(true)
                    L06Label(L06People.city(person), style: .caption)
                }
                .foregroundStyle(CheinColor.textTertiary)
                .padding(.top, CheinRadius.xs / 2)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var ring: some View {
        let size = L06PeopleProfileMetrics.ring
        return ZStack(alignment: .bottomTrailing) {
            Circle()
                .fill(LinearGradient(colors: [CheinColor.primaryFill, CheinColor.secondaryFill], startPoint: .topLeading, endPoint: .bottomTrailing))
            L06PeopleAvatar(id: person, size: size - CheinRadius.xs / 2, style: .title1)
                .overlay(Circle().strokeBorder(CheinColor.ground, lineWidth: 2))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Circle()
                .fill(blocked ? CheinColor.textTertiary : CheinColor.success)
                .frame(width: CheinRadius.m - 2, height: CheinRadius.m - 2)
                .overlay(Circle().strokeBorder(CheinColor.ground, lineWidth: 2.5))
                .padding(2)
                .animation(CheinMotion.glass, value: blocked)
                .accessibilityHidden(true)
        }
        .frame(width: size, height: size)
    }

    /// r3-pf-1219f: big left-aligned numbers (30 pt heavy, tabular), 13 pt tertiary labels, 36 pt apart, no divider.
    private var stats: some View {
        HStack(alignment: .top, spacing: 36) {
            stat(CheinCopy(zh: "关注", en: "Following"), value: empty ? 0 : L06People.following(person), tab: "0")
            stat(CheinCopy(zh: "粉丝", en: "Followers"), value: fans, tab: "1")
            statValue(CheinCopy(zh: "帖文", en: "Posts"), value: profilePosts.count)
                .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.titleToContent + 2)
        .padding(.bottom, CheinSpace.titleToContent - 2)
    }

    private func stat(_ title: CheinCopy, value: Int, tab: String) -> some View {
        Button {
            session.go(CheinLink.to("follow-list"), context: ["tab": tab, "person": person])
        } label: {
            statValue(title, value: value)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .accessibilityElement(children: .combine)
    }

    private func statValue(_ title: CheinCopy, value: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(value)")
                .font(.chein(.title1, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .contentTransition(.numericText())
                .animation(CheinMotion.pop, value: value)
            L06Label(title, style: .footnote, color: CheinColor.textTertiary)
        }
    }

    private var blockedBanner: some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "lock.fill")
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
            L06Label(CheinCopy(zh: "你已拉黑对方", en: "You've blocked them"), style: .footnote, color: CheinColor.textSecondary)
            Spacer(minLength: CheinRadius.xs)
            Button(action: confirmUnblock) {
                L06Label(CheinCopy(zh: "解除", en: "Unblock"), style: .footnote, color: CheinColor.accent, alignment: .trailing)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L06ChannelViewsPressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "解除拉黑", en: "Unblock").text(lang)))
        }
        .padding(.horizontal, CheinRadius.s + 2)
        .background(CheinColor.textPrimary.opacity(0.05), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
    }

    /// `.acts`: 关注 (primary, flexible) · 私信 (secondary, 96 pt) · ⋯ (46 pt glass circle), all 46 pt tall.
    private var actionRow: some View {
        HStack(spacing: CheinRadius.xs + 2) {
            Button(action: follow) {
                HStack(spacing: CheinRadius.xs - 2) {
                    if following {
                        Image(systemName: "checkmark")
                            .font(.chein(.subhead, weight: .bold))
                            .transition(.scale.combined(with: .opacity))
                            .accessibilityHidden(true)
                    }
                    Text((following ? CheinCopy(zh: "已关注", en: "Following") : CheinCopy(zh: "关注", en: "Follow")).text(lang))
                        .font(.chein(.body, weight: .semibold))
                }
                .foregroundStyle(following ? CheinColor.textPrimary : CheinColor.primaryText)
                .frame(maxWidth: .infinity, minHeight: L06PeopleProfileMetrics.act)
                .background(following ? CheinColor.raised : CheinColor.primaryFill, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(L06ChannelViewsPressStyle())
            .animation(CheinMotion.pop, value: following)
            .accessibilityHint(Text(followHint.text(lang)))
            Button(action: message) {
                Text(CheinCopy(zh: "私信", en: "Message").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(width: L06PeopleProfileMetrics.message)
                    .frame(minHeight: L06PeopleProfileMetrics.act)
                    .background(CheinColor.raised, in: Capsule())
                    .overlay(Capsule().strokeBorder(CheinColor.separator, lineWidth: 0.5))
                    .contentShape(Capsule())
            }
            .buttonStyle(L06ChannelViewsPressStyle())
            Button(action: more) {
                Image(systemName: "ellipsis")
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: L06PeopleProfileMetrics.act, height: L06PeopleProfileMetrics.act)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(CheinColor.separator, lineWidth: 0.5))
                    .contentShape(Circle())
            }
            .buttonStyle(L06ChannelViewsPressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
            .cheinMenuSource()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.titleToContent)
    }

    /// `私信`: signed out → login; blocked → toast; otherwise the direct chat with this player.
    private func message() {
        menuToken = nil
        if signedOut {
            session.go(CheinLink.to("login"))
            return
        }
        if blocked {
            session.toast("已拉黑，无法发消息", "You blocked this player", haptic: .warning)
            return
        }
        session.go(CheinLink.to("im-chat"), state: "normal", context: ["peer": person])
    }

    private var followHint: CheinCopy {
        if blocked { return CheinCopy(zh: "已拉黑，无法关注", en: "Blocked; can't follow") }
        if signedOut { return CheinCopy(zh: "登录后才能关注", en: "Sign in to follow") }
        return CheinCopy(zh: "", en: "")
    }

    /// `ui.seg(['帖文','成就','关于'], 0, 'pft', 'segmented')` — the prototype segmented control (L06BoxSwitch).
    private var tabBar: some View {
        let titles = [CheinCopy(zh: "帖文", en: "Posts"), CheinCopy(zh: "成就", en: "Achievements"), CheinCopy(zh: "关于", en: "About")]
        return L06BoxSwitch(titles: titles, selection: $tab)
            .padding(.horizontal, CheinSpace.side)
    }

    // MARK: panes

    private var profilePosts: [L06PeoplePost] {
        if empty { return [] }
        switch person {
        case "you":
            return [L06PeoplePost(id: "p2", place: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), when: CheinCopy(zh: "昨天", en: "Yesterday"), text: CheinCopy(zh: "胶片计划第二站，光线刚刚好。", en: "Film plan stop 2, the light is just right."), symbol: "camera", likes: 41, comments: 9)]
        case "me":
            return [L06PeoplePost(id: "p1", place: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), when: CheinCopy(zh: "2 小时前", en: "2 hours ago"), text: CheinCopy(zh: "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。", en: "Last night's Bund Night Walk route was so much fun. The third clue was at Old Dock."), symbol: "moon.stars", likes: 23, comments: 5)]
        default:
            return []
        }
    }

    @ViewBuilder
    private var posts: some View {
        let items = profilePosts
        if items.isEmpty {
            paneNote(CheinCopy(zh: "还没有帖文", en: "No posts yet"))
        } else {
            ForEach(items) { post in
                postCard(post)
            }
        }
    }

    private func postCard(_ post: L06PeoplePost) -> some View {
        Button {
            session.go(CheinLink.to("post-detail"), context: ["post": post.id])
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                L06Label(CheinCopy(zh: "\(post.place.zh) · \(post.when.zh)", en: "\(post.place.en) · \(post.when.en)"), style: .caption, color: CheinColor.textTertiary)
                    .padding(.bottom, CheinRadius.xs - 2)
                L06Label(post.text)
                    .padding(.bottom, CheinRadius.xs + 2)
                let photo = CheinPicture(L06PostPhoto.pictures(post: post.id, phase: "normal").first ?? "fe-night.jpg")
                photo
                    .frame(maxWidth: .infinity)
                    .frame(height: CheinProfile.mediaHeight)
                    .overlay {
                        photo.blur(radius: CheinRadius.s, opaque: true)
                            .mask(LinearGradient(stops: [
                                .init(color: .clear, location: 0.42),
                                .init(color: CheinColor.settingsGround, location: 0.65)
                            ], startPoint: .top, endPoint: .bottom))
                            .overlay(LinearGradient(stops: [
                                .init(color: .clear, location: 0.45),
                                .init(color: CheinColor.settingsGround.opacity(0.42), location: 1)
                            ], startPoint: .top, endPoint: .bottom))
                            .allowsHitTesting(false)
                    }
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                    .accessibilityHidden(true)
                HStack(spacing: CheinRadius.l - CheinRadius.xs) {
                    Label("\(post.likes)", systemImage: "heart")
                    Label("\(post.comments)", systemImage: "bubble.right")
                }
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.top, CheinRadius.xs + 2)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .contextMenu {
            Button { session.openShare() } label: {
                Label(CheinCopy(zh: "分享", en: "Share").text(lang), systemImage: "square.and.arrow.up")
            }
            Button { session.toast("已收藏，可在 我的 → 收藏 查看", "Saved; find it in Profile → Saved") } label: {
                Label(CheinCopy(zh: "收藏", en: "Save").text(lang), systemImage: "star")
            }
            if CheinShareLink.isAvailable {
                Button { session.copyLink() } label: {
                    Label(CheinCopy(zh: "复制链接", en: "Copy link").text(lang), systemImage: "link")
                }
            }
            Button { session.go(CheinLink.to("post-detail"), context: ["post": post.id]) } label: {
                Label(CheinCopy(zh: "预览", en: "Preview").text(lang), systemImage: "eye")
            }
            Button { session.toast("将减少类似内容", "You'll see less of this", haptic: .selection) } label: {
                Label(CheinCopy(zh: "不感兴趣", en: "Not interested").text(lang), systemImage: "xmark")
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
        .accessibilityLabel(Text("\(post.text.text(lang)) · \(post.place.text(lang))"))
    }

    @ViewBuilder
    private var achievements: some View {
        if empty {
            paneNote(CheinCopy(zh: "还没有成就", en: "No achievements yet"))
        } else {
            Color.clear.frame(height: CheinRadius.m - 2)
            L06PeopleGroup {
                L06PeopleCell(
                    title: CheinCopy(zh: "城市点亮 8%", en: "City lit up 8%"),
                    subtitle: CheinCopy(zh: "\(L06People.city(person).zh) · 已点亮 21 个街区", en: "\(L06People.city(person).en) · Lit up 21 blocks"),
                    icon: "medal"
                ) {
                    session.toast("仅本人可查看详细点亮地图", "Only you can view the detailed lit-up map", haptic: .selection)
                }
                L06PeopleCell(
                    title: CheinCopy(zh: "徽章", en: "Badges"),
                    subtitle: CheinCopy(zh: "已获得 4 枚", en: "Earned 4"),
                    icon: "star",
                    separator: true
                ) {
                    present(.badges)
                }
            }
        }
    }

    private var about: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: CheinRadius.m - 2)
            L06PeopleGroup {
                L06PeopleCell(title: CheinCopy(zh: "个人简介", en: "Bio"), subtitle: L06People.bio(person), chevron: false)
                L06PeopleCell(title: CheinCopy(zh: "常驻城市", en: "Home city"), value: L06People.city(person), chevron: false, separator: true)
                L06PeopleCell(title: CheinCopy(zh: "加入城瘾", en: "Join Chein"), value: CheinCopy(zh: "2025年3月", en: "Mar 2025"), chevron: false, separator: true)
            }
        }
    }

    private func paneNote(_ copy: CheinCopy) -> some View {
        L06Label(copy, style: .subhead, weight: .semibold, alignment: .center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, CheinSpace.sectionTop + CheinRadius.xs / 2 + 2)
    }

    // MARK: other states

    private var missingView: some View {
        VStack(alignment: .leading, spacing: 0) {
            if phase == "error" {
                // State gap (account area): the profile request failed; retry reloads the profile.
                L06PeopleEmpty(
                    icon: "exclamationmark.triangle",
                    title: CheinCopy(zh: "主页加载失败", en: "Couldn't load this profile"),
                    detail: L06StateCopy.network,
                    actionTitle: CheinCopy(zh: "重试", en: "Retry")
                ) {
                    withAnimation(CheinMotion.push) { phase = "normal" }
                }
            } else {
            L06PeopleEmpty(
                icon: "exclamationmark.triangle",
                title: CheinCopy(zh: "没有找到这位玩家", en: "Can't find this player")
            )
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// `ui.skeleton('profile')`: avatar + two lines, a 52 pt bar and a 140 pt block, shimmering.
    private var loadingView: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack(spacing: CheinRadius.s) {
                Circle()
                    .fill(CheinColor.surface)
                    .frame(width: CheinSpace.rowHeight + CheinRadius.s, height: CheinSpace.rowHeight + CheinRadius.s)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    CheinRadius.continuous(CheinRadius.s)
                        .fill(CheinColor.surface)
                        .frame(height: CheinRadius.card)
                        .padding(.trailing, CheinSpace.rowHeight + CheinRadius.s)
                    CheinRadius.continuous(CheinRadius.s)
                        .fill(CheinColor.surface)
                        .frame(height: CheinRadius.m - 2)
                        .padding(.trailing, CheinSpace.rowHeight * 2)
                }
            }
            CheinRadius.continuous(CheinRadius.s)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.cta)
            CheinRadius.continuous(CheinRadius.s)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight * 2 + CheinRadius.m)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, L06PeopleProfileMetrics.bar + CheinRadius.xs / 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .opacity(pulse ? 0.55 : 1)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(CheinMotion.push.speed(0.35).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }

    // MARK: sheets

    private func present(_ kind: L06PeopleProfileSheet) {
        menuToken = nil
        sheetKind = kind
        sheetOn = true
        session.bump(.light)
    }

    @ViewBuilder
    private var sheetContent: some View {
        switch sheetKind {
        case .avatar: avatarSheet
        case .badges: badgesSheet
        case .report:
            L06PeopleReportSheet { sheetOn = false }
        }
    }

    private func sheetHeader(_ title: CheinCopy) -> some View {
        HStack {
            CheinGlassClose { sheetOn = false }
            Spacer(minLength: CheinRadius.xs)
            L06Label(title, style: .title3, weight: .bold, alignment: .center)
            Spacer(minLength: CheinRadius.xs)
            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .padding(.horizontal, CheinSpace.side)
        .l06HeaderDrag()
    }

    private var avatarSheet: some View {
        let size = CheinSpace.sectionTop * 7 + CheinRadius.xs + 2
        return VStack(spacing: CheinSpace.cardGap) {
            sheetHeader(name)
            ZStack {
                Circle().fill(L06People.color(person))
                if let path = L06People.picture(person) {
                    CheinPicture(path).clipShape(Circle())
                } else {
                    Text(L06People.letter(person))
                        .font(.chein(.largeTitle, weight: .bold))
                        // The circle keeps its size, so its letter stops growing before the edge.
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .foregroundStyle(CheinColor.textPrimary)
                        .scaleEffect(2.6)
                }
            }
            .frame(width: size, height: size)
            .accessibilityLabel(Text(name.text(lang)))
            .padding(.bottom, CheinRadius.s)
        }
    }

    private var badgesSheet: some View {
        let badges: [(CheinCopy, Color)] = [
            // Icon tiles keep a colour (owner 12-22), taken from the fixed letter colours so the white medal reads.
            (CheinCopy(zh: "夜行者", en: "Night walker"), L06Lists.groupColors[0]),
            (CheinCopy(zh: "胶片人", en: "Film photographer"), L06Lists.groupColors[1]),
            (CheinCopy(zh: "寻味家", en: "Taste Seeker"), L06Lists.groupColors[4]),
            (CheinCopy(zh: "初次漫游", en: "First Roam"), L06Lists.groupColors[5])
        ]
        return VStack(spacing: CheinSpace.cardGap) {
            sheetHeader(CheinCopy(zh: "TA 的徽章", en: "Their badges"))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.s), count: 4), alignment: .center, spacing: CheinRadius.s) {
                ForEach(Array(badges.enumerated()), id: \.offset) { _, badge in
                    Button {
                        sheetOn = false
                        session.go(CheinLink.to("badge-3d"), context: ["n": badge.0.zh])
                    } label: {
                        VStack(spacing: CheinRadius.xs - 2) {
                            Image(systemName: "medal")
                                .font(.chein(.title2, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinSpace.fieldHeight - 2, height: CheinSpace.fieldHeight - 2)
                                .background(badge.1.opacity(0.75), in: CheinRadius.continuous(CheinRadius.m))
                            L06Label(badge.0, style: .caption, alignment: .center)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L06ChannelViewsPressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "\(badge.0.zh) · 已获得，查看徽章", en: "\(badge.0.en), earned. View badge").text(lang)))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.xs + 2)
        }
    }

    // MARK: actions

    private func follow() {
        menuToken = nil
        if signedOut {
            session.go(CheinLink.to("login"))
            return
        }
        if blocked {
            session.toast("已拉黑，无法关注", "Blocked; can't follow", haptic: .warning)
            return
        }
        if following {
            session.bump(.selection)
            alert = L06PeopleAlert(
                title: CheinCopy(zh: "不再关注 \(name.zh)？", en: "Unfollow \(name.en)?"),
                confirm: CheinCopy(zh: "不再关注", en: "Unfollow"),
                danger: true
            ) {
                following = false
                book.following[person] = false
                fans = max(0, fans - 1)
                session.toast("已取消关注", "Unfollowed", haptic: .light)
            }
        } else {
            following = true
            book.following[person] = true
            fans += 1
            session.toast("已关注", "Following")
        }
    }

    private func more() {
        if signedOut {
            session.go(CheinLink.to("login"))
            return
        }
        let isBlocked = blocked
        let peer = person
        let routeID = session.stack.last?.id
        let token = UUID()
        menuToken = token

        // Only one action from this menu may run, while its profile is still on top.
        func afterMenu(_ work: @escaping @MainActor () -> Void) {
            Task { @MainActor in
                await CheinSystemPopupGate.closed()
                guard menuToken == token, session.stack.last?.id == routeID,
                      person == peer, blocked == isBlocked,
                      actions == nil, alert == nil, !sheetOn else { return }
                menuToken = nil
                work()
            }
        }

        var items: [L06PeopleAction] = [
            L06PeopleAction(title: CheinCopy(zh: "发私信", en: "Send direct message")) {
                // AgePolicy: DMs to non-connections are gated per band (no-op for adults).
                guard CheinAgeGate.enter(.directMessagesWithNonConnections) else { return }
                session.go(CheinLink.to("im-chat"), state: isBlocked ? "blocked" : "normal", context: ["peer": peer])
            },
            L06PeopleAction(title: CheinCopy(zh: "分享主页", en: "Share profile")) {
                afterMenu { session.openShare() }
            },
            L06PeopleAction(title: CheinCopy(zh: "举报", en: "Report")) {
                afterMenu {
                    session.reportTarget = memberID.map { CheinReportTarget.member(id: $0) }
                    present(.report)
                }
            }
        ]
        if isBlocked {
            items.append(L06PeopleAction(title: CheinCopy(zh: "解除拉黑", en: "Unblock")) {
                afterMenu { confirmUnblock() }
            })
        } else {
            items.append(L06PeopleAction(title: CheinCopy(zh: "拉黑", en: "Block"), destructive: true) {
                afterMenu { confirmBlock() }
            })
        }
        actions = L06PeopleActionSheet(actions: items)
        session.bump(.light)
    }

    private func confirmBlock() {
        alert = L06PeopleAlert(
            title: CheinCopy(zh: "拉黑 \(name.zh)？", en: "Block \(name.en)?"),
            message: CheinCopy(zh: "拉黑后对方无法关注你、给你发消息，也看不到你的动态。", en: "Once blocked, they can't follow you, message you, or see your updates."),
            confirm: CheinCopy(zh: "拉黑", en: "Block"),
            danger: true
        ) {
            liveSafety(block: true) {
                withAnimation(CheinMotion.push) {
                    if following {
                        following = false
                        fans = max(0, fans - 1)
                    }
                    phase = "blocked"
                }
                book.block(person)
                session.toast("已拉黑", "Blocked", haptic: .warning)
            }
        }
    }

    /// Live sessions block through the server; sample profiles (no member id) can't be blocked for real.
    private func liveSafety(block: Bool, then done: @escaping @MainActor () -> Void) {
        guard let safety = CheinSafety.data else { return done() }
        guard let memberID else {
            session.toast("这里暂时还不能拉黑", "Blocking isn't available here yet", haptic: .warning)
            return
        }
        let label = name.zh
        Task { @MainActor in
            let result = block ? await safety.block(memberID: memberID, name: label) : await safety.unblock(memberID: memberID)
            guard result == .done else {
                let text = CheinSafety.failureText(result)
                session.toast(text.zh, text.en, haptic: .warning)
                return
            }
            done()
        }
    }

    private func confirmUnblock() {
        menuToken = nil
        session.bump(.selection)
        alert = L06PeopleAlert(
            title: CheinCopy(zh: "解除拉黑？", en: "Unblock?"),
            confirm: CheinCopy(zh: "解除", en: "Unblock")
        ) {
            liveSafety(block: false) {
                withAnimation(CheinMotion.push) { phase = "normal" }
                book.unblock(person)
                session.toast("已解除拉黑", "Unblocked")
            }
        }
    }
}

/// Staggered entrance: each block rises 8 pt and fades in, 40 ms after the one above it.
fileprivate struct L06PeopleRise: ViewModifier {
    let shown: Bool
    let step: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : CheinRadius.xs)
            .animation(reduceMotion ? nil : CheinMotion.push.delay(Double(step) * 0.04), value: shown)
    }
}

// MARK: - blocked-users 黑名单

@MainActor
struct BlockedUsersView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    let state: String
    /// Live rows (nil = sample book: previews, CheinHost).
    @State private var liveRows: [L06PeopleBlocked]?
    @State private var liveFailed: String?
    @State private var deviceOnly = false
    /// Live rows whose 移出 waits for the server: a second tap sends no second unblock.
    @State private var removing: Set<String> = []

    private var book: L06PeopleBook { .shared }

    var body: some View {
        let people = liveRows ?? book.blocked
        return L06Page(title: CheinCopy(zh: "黑名单", en: "Blocked"), settings: true) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if liveFailed == "signed-out" {
                        L06PeopleEmpty(icon: "person.crop.circle", title: CheinCopy(zh: "登录后查看黑名单", en: "Sign in to see who you blocked"),
                                       actionTitle: CheinCopy(zh: "登录", en: "Sign in")) {
                            session.go(CheinLink.to("login"))
                        }
                    } else if liveFailed != nil {
                        L06PeopleEmpty(icon: "exclamationmark.triangle", title: CheinCopy(zh: "黑名单加载失败", en: "Couldn't load blocked list"),
                                       detail: L06StateCopy.network,
                                       actionTitle: CheinCopy(zh: "重试", en: "Retry")) {
                            Task { await loadLive() }
                        }
                    } else if CheinSafety.data != nil && liveRows == nil {
                        ProgressView()
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3)
                            .accessibilityLabel(Text(CheinCopy(zh: "加载中", en: "Loading").text(lang)))
                    } else if state == "empty" || people.isEmpty {
                        L06PeopleEmpty(
                            icon: "lock",
                            // zz-social.js empty: `ui.empty({ icon: 'lock', title: '黑名单是空的' })`, no detail.
                            title: CheinCopy(zh: "黑名单是空的", en: "Blocked list is empty")
                        )
                        .transition(.opacity)
                    } else {
                        L06PeopleGroupTitle(copy: CheinCopy(zh: "已拉黑 \(people.count) 人", en: people.count == 1 ? "1 person blocked" : "\(people.count) people blocked"))
                        L06PeopleGroup {
                            ForEach(Array(people.enumerated()), id: \.element.id) { index, person in
                                row(person, index: index)
                                    .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity)))
                            }
                        }
                        L06PeopleFoot(copy: CheinCopy(zh: "对方无法私信、评论或看到你的动态", en: "They can't message you, comment, or see your activity"))
                        if deviceOnly {
                            L06PeopleFoot(copy: CheinCopy(zh: "这里只列出在这台设备上拉黑的人。", en: "Only people you blocked on this device are listed."))
                        }
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .modifier(L06LiveRefresh(on: CheinSafety.data != nil) { await loadLive(pulled: true) })
        }
        // No drag of its own: the system (or the frame's) back swipe is the only one.
        .animation(CheinMotion.push, value: people.map(\.id))
        .task { await loadLive() }
    }

    /// `pulled`: pull to refresh. What is shown stays while it reads; a failed pull over shown rows keeps them and
    /// says 刷新失败，请重试 once (the app's one wording for a failed pull), as the page reports a failed 移出.
    private func loadLive(pulled: Bool = false) async {
        guard let safety = CheinSafety.data else { return }
        if !pulled { liveFailed = nil }
        let answer = await safety.blockedMembers()
        // A pull the player left (the page went away) changes nothing.
        guard !Task.isCancelled else { return }
        switch answer {
        case .loaded(let list):
            deviceOnly = list.deviceOnly
            liveRows = list.members.map(Self.row)
            liveFailed = nil
        case .empty, .loading:
            liveRows = []
            liveFailed = nil
        case .failed(let message):
            // Only a failed connection keeps the rows; a refusal (signed out) changes the page as on the first read.
            if pulled, message != "signed-out", liveRows != nil, liveFailed == nil {
                session.toast(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again"), haptic: .warning)
            } else {
                liveFailed = message == "signed-out" ? "signed-out" : "error"
            }
        }
    }

    private static func row(_ member: CheinBlockedMember) -> L06PeopleBlocked {
        let name = member.name.isEmpty ? CheinCopy(zh: "城瘾玩家", en: "Chein player") : CheinCopy(zh: member.name, en: member.name)
        return L06PeopleBlocked(id: "m\(member.id)", name: name, detail: CheinCopy(zh: "已拉黑", en: "Blocked"),
                                letter: String(name.zh.prefix(1)), tint: CheinColor.strong)
    }

    private func row(_ person: L06PeopleBlocked, index: Int) -> some View {
        VStack(spacing: 0) {
            if index > 0 { L06PeopleHairline(inset: CheinSpace.side + CheinRadius.l + CheinRadius.xs + CheinRadius.s) }
            // At the largest text sizes the disc, the name and 移出 stack, so the name is never squeezed.
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))
                : AnyLayout(HStackLayout(spacing: CheinRadius.m))
            layout {
                // Reference: 44 pt letter disc, semibold name, outlined secondary 移出 capsule (`.btn.secondary.small`).
                L06PeopleAvatar(id: person.id, size: CheinRadius.l + CheinRadius.m, letter: person.letter, tint: person.tint, style: .body)
                VStack(alignment: .leading, spacing: 3) {
                    L06Label(person.name, weight: .semibold)
                    L06Label(person.detail, style: .subhead, color: CheinColor.textSecondary)
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: CheinRadius.xs) }
                Button { remove(person, at: index) } label: {
                    L06Label(CheinCopy(zh: "移出", en: "Remove"), style: .footnote, weight: .semibold, alignment: .center)
                        .padding(.horizontal, CheinSpace.side + 2)
                        .frame(minHeight: CheinRadius.l + CheinRadius.xs - 2)
                        .background(CheinColor.secondaryFill, in: Capsule())
                        .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5))
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L06ChannelViewsPressStyle())
                .disabled(removing.contains(person.id))
                .accessibilityLabel(Text(CheinCopy(zh: "把 \(person.name.zh) 移出黑名单", en: "Remove \(person.name.en) from blocked list").text(lang)))
            }
            .padding(.leading, CheinSpace.side + 2)
            .padding(.trailing, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            // One element per row: name and 已拉黑 are read together, 移出 stays its action.
            .accessibilityElement(children: .combine)
        }
    }

    /// Prototype removes at once and toasts 已移出黑名单; here the same toast carries a 4 s 撤销.
    private func remove(_ person: L06PeopleBlocked, at index: Int) {
        if let safety = CheinSafety.data {
            guard person.id.hasPrefix("m"), let memberID = Int(person.id.dropFirst()) else { return }
            guard removing.insert(person.id).inserted else { return }
            Task { @MainActor in
                let result = await safety.unblock(memberID: memberID)
                defer { removing.remove(person.id) }
                guard result == .done else {
                    let text = CheinSafety.failureText(result)
                    session.toast(text.zh, text.en, haptic: .warning)
                    // No answer: the list read settles the row by its receipt, it is never shown as done or failed.
                    if result == .unconfirmed { await loadLive(pulled: true) }
                    return
                }
                withAnimation(CheinMotion.push) { liveRows?.removeAll { $0.id == person.id } }
                session.toast("已移出黑名单", "Removed from blocked list")
            }
            return
        }
        let store = book
        withAnimation(CheinMotion.push) { store.unblock(person.id) }
        session.offerUndo(CheinCopy(zh: "已移出黑名单", en: "Removed from blocked list")) {
            withAnimation(CheinMotion.push) { store.restore(person, at: index) }
        }
    }
}

// MARK: - social-privacy 私信与帖文隐私

@MainActor
struct SocialPrivacyView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    var state: String = "normal"
    @State private var dm = 2
    @State private var comments = 0
    @State private var showCity = true
    @State private var remix = true
    @State private var mapStatus = true
    @State private var nearby = false
    @State private var actions: L06PeopleActionSheet?
    @State private var alert: L06PeopleAlert?

    private var book: L06PeopleBook { .shared }

    private let dmOptions: [CheinCopy] = [
        CheinCopy(zh: "所有人", en: "Everyone"),
        CheinCopy(zh: "我关注的人", en: "People I follow"),
        CheinCopy(zh: "同俱乐部成员", en: "Club members"),
        CheinCopy(zh: "不允许", en: "Don't Allow")
    ]

    private let commentOptions: [CheinCopy] = [
        CheinCopy(zh: "所有人", en: "Everyone"),
        CheinCopy(zh: "我关注的人", en: "People I follow"),
        CheinCopy(zh: "关闭评论", en: "Turn off comments")
    ]

    var body: some View {
        L06Page(title: CheinCopy(zh: "私信与帖文隐私", en: "DM and post privacy")) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    L06PeopleGroupTitle(copy: CheinCopy(zh: "谁可以私信我", en: "Who can message me"))
                    L06PeopleGroup {
                        ForEach(Array(dmOptions.enumerated()), id: \.offset) { index, option in
                            L06PeopleRadioCell(title: option, selected: dm == index, separator: index > 0) {
                                guard dm != index else { return }
                                withAnimation(CheinMotion.pop) { dm = index }
                                session.bump(.selection)
                            }
                        }
                    }
                    L06PeopleGroupTitle(copy: CheinCopy(zh: "帖文", en: "Posts"))
                        .padding(.top, -CheinSpace.cardGap)
                    L06PeopleGroup {
                        L06PeopleCell(title: CheinCopy(zh: "谁能评论我的帖文", en: "Who can comment on my posts"), value: commentOptions[comments]) {
                            commentSheet()
                        }
                        .cheinMenuSource()
                        L06PeopleToggleCell(title: CheinCopy(zh: "在帖文里显示我的城市", en: "Show my city in posts"), separator: true, isOn: $showCity) { _ in
                            session.bump(.selection)
                        }
                        L06PeopleToggleCell(title: CheinCopy(zh: "允许别人改编我的玩法", en: "Allow others to remix my games"), subtitle: CheinCopy(zh: "注明出处", en: "With credit"), separator: true, isOn: $remix) { _ in
                            session.bump(.selection)
                        }
                    }
                    L06PeopleGroupTitle(copy: CheinCopy(zh: "漫游", en: "Roam"))
                        .padding(.top, -CheinSpace.cardGap)
                    L06PeopleGroup {
                        L06PeopleToggleCell(title: CheinCopy(zh: "在地图上显示我的状态", en: "Show my status on the map"), subtitle: CheinCopy(zh: "关闭后打卡匿名", en: "When off, check-ins are anonymous"), isOn: $mapStatus) { _ in
                            session.bump(.selection)
                        }
                        L06PeopleToggleCell(title: CheinCopy(zh: "附近的人可以看到我", en: "People nearby can see me"), separator: true, isOn: $nearby) { _ in
                            session.bump(.selection)
                        }
                    }
                    L06PeopleGroup {
                        L06PeopleCell(title: CheinCopy(zh: "黑名单", en: "Blocked"), value: CheinCopy(zh: "\(book.blocked.count)", en: "\(book.blocked.count)"), icon: "lock.fill") {
                            session.go(CheinLink.to("blocked-users"))
                        }
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .l06EdgeBack()
        .overlay { L06PeoplePopups(sheet: $actions, alert: $alert) }
    }

    private func commentSheet() {
        let options = commentOptions
        actions = L06PeopleActionSheet(
            title: CheinCopy(zh: "谁能评论", en: "Who can comment"),
            actions: options.enumerated().map { index, option in
                L06PeopleAction(title: option) {
                    comments = index
                    session.toast(CheinCopy(zh: "评论权限：\(option.zh)", en: "Comment permission: \(option.en)"), haptic: .selection)
                }
            }
        )
        session.bump(.light)
    }
}
