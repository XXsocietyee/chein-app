import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

extension SquareFeedMode {
    var labelKey: LocalizedStringKey {
        switch self {
        case .latest: return "square.mode.latest"
        case .following: return "square.mode.following"
        case .nearby: return "square.mode.nearby"
        case .topic: return "square.mode.topic"
        case .community: return "square.mode.community"
        case .featured: return "square.mode.featured"
        case .trending: return "square.mode.trending"
        case .forYou: return "square.mode.forYou"
        }
    }
}
struct SquareIssueView: View {
    let error: Error
    var retry: (() -> Void)? = nil
    /// Round 4 copy: a section-specific MP title (square/detail 评论加载失败) wins over the generic cause title.
    var title: LocalizedStringKey? = nil
    private var key: LocalizedStringKey {
        if let title { return title }
        if error as? APIError == .notConfigured { return "square.notConfigured" }
        if error as? APIError == .unauthorized { return "square.unauthorized" }
        switch error as? SquareReadFailure {
        case .signInRequired: return "square.signInRequired"
        case .cityRequired: return "square.cityRequired"
        case .topicRequired: return "square.topicRequired"
        case .communityRequired: return "square.communityRequired"
        case .unavailable: return "square.unavailable"
        default: return "square.failed"
        }
    }
    private var serverMessage: String? {
        if let failure = error as? SquareReadFailure, case let .server(_, message) = failure, let message, !message.isEmpty {
            return message
        }
        return nil
    }
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    /// k60-states F29: a signed-out read (401 / `signInRequired`) gets 登录, not a 重试 that reloads into the same 401.
    private var isSignedOut: Bool {
        if error as? APIError == .unauthorized { return true }
        return (error as? SquareReadFailure) == .signInRequired
    }
    /// mp-states r3: the one state pattern — ContentUnavailableView, the server sentence verbatim as the
    /// description (unavailable / moderation responses included), one bordered 重试.
    var body: some View {
        ContentUnavailableView {
            Label { Text(key).accessibilityIdentifier("square.error") } icon: { Image(systemName: "exclamationmark.triangle") }
        } description: {
            if let serverMessage { Text(verbatim: serverMessage).textSelection(.enabled) }
        } actions: { CYStateActions {
            if isSignedOut, let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                Button("mp.common.signIn", action: signIn).accessibilityIdentifier("square.signIn")
                    .buttonStyle(.cy(.primary, fullWidth: false))
            } else if let retry {
                Button("square.retry", action: retry).accessibilityIdentifier("square.retry")
                    .buttonStyle(.cy(.secondary, fullWidth: false))
            }
        } }
    }
}
struct SquareImage: View {
    let source: String
    var body: some View {
        if let url = URL(string: source), url.scheme == "https", url.host != nil, url.user == nil, url.password == nil {
            CYAsyncImage(url: url) { phase in
                if let image = phase.image { image.resizable().scaledToFit() }
                else if phase.error != nil { Label("square.imageUnavailable", systemImage: "photo.badge.exclamationmark") }
                else { ProgressView("square.imageLoading") }
            }.frame(maxWidth: .infinity, maxHeight: 240)
                .accessibilityLabel(Text("square.postImage"))
        } else {
            // Source media can contain object keys. No storage host or signed URL is invented.
            Label("square.imageUnavailable", systemImage: "photo")
        }
    }
}
struct SquarePostContent: View {
    let post: SquarePost
    var compact = false
    var showImages = true
    var mediaScope: UUID = UUID()
    /// The detail page shows likes and comments in its action row instead.
    var showsCounts = true
    /// Mini `ph-avatar` T5 capsule (follow / visit profile). Empty keeps the avatar a plain image.
    var avatarMenuItems: [CYAnchoredMenuItem] = []
    var onAvatarPick: ((String) -> Void)? = nil
    /// MP square/detail `.gz` 关注 at the end of the post head (C-S8). Nil hides it; only the detail page passes it.
    var onFollow: (() -> Void)? = nil
    /// G8 messages-square (MP pages/square/detail/index.wxml:32-99): the detail post head is avatar · name · time only,
    /// and the post body is text, the play / completion card and the photos. The detail passes false to drop the list
    /// card's extra fact rows (等级徽章 / 地点 / 俱乐部 / 关联 / 进度 / 已完成) and to use the detail time format.
    var listFacts = true
    /// Threads vertical connector line under the author avatar when replies follow.
    var showsThreadLine = false
    @ScaledMetric(relativeTo: .headline) private var verifiedSize: CGFloat = 13
    @Environment(\.dynamicTypeSize) private var typeSize
    private static let disclosures: Set<String> = ["SPONSORED", "GIFTED", "MERCHANT_OWNER", "MERCHANT_EMPLOYEE"]

    private func followButton(_ action: @escaping () -> Void) -> some View {
        Button("fixr3.square.follow", action: action)
            .buttonStyle(.cy(.text, fullWidth: false))
            .accessibilityIdentifier("square.detail.follow")
    }

    @ViewBuilder private var avatarView: some View {
        if avatarMenuItems.isEmpty || onAvatarPick == nil {
            SquareAuthorAvatar(source: post.avatar, size: 36)
        } else {
            Menu {
                ForEach(avatarMenuItems) { item in
                    Button { onAvatarPick?(item.id) } label: {
                        if let symbol = item.systemImage {
                            Label { Text(item.title, tableName: item.tableName) } icon: { Image(systemName: symbol) }
                        } else {
                            Text(item.title, tableName: item.tableName)
                        }
                    }
                }
            } label: {
                SquareAuthorAvatar(source: post.avatar, size: 36)
            }
            .accessibilityLabel(Text("avatarMenu.open", tableName: "SocialParity"))
            .accessibilityIdentifier("square.avatarMenu")
        }
    }

    /// Threads two-column layout: 38pt left avatar + thread line column, right header + body + media.
    var body: some View {
        HStack(alignment: .top, spacing: CYDS.Space.x3) {
            VStack(spacing: CYDS.Space.x2) {
                avatarView
                if showsThreadLine {
                    SquareThreadsConnectorLine()
                }
            }
            .frame(width: 38)

            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                headerRow
                if let onFollow, typeSize.isAccessibilitySize { followButton(onFollow) }
                if listFacts, post.memberLevel > 0 || post.authorBadge != nil || post.noticeBadge != nil {
                    HStack(spacing: CYDS.Space.x2) {
                        if post.memberLevel > 0 { Text("square.levelBadge \(post.memberLevel)") }
                        if let badge = post.authorBadge { Text(verbatim: badge) }
                        if let badge = post.noticeBadge { Text(verbatim: badge).fontWeight(.semibold) }
                    }
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityElement(children: .combine)
                }
                if let contents = post.contents, !contents.isEmpty {
                    Text(verbatim: contents)
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(compact ? 3 : nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
                SquareCloudStravaSection(post: post)
                if showImages && !post.images.isEmpty {
                    SquareThreadsMediaStrip(sources: post.images, scope: mediaScope, titleKey: "media.destination.squareImages", compact: compact)
                }
                if showImages && !compact, let routeImage = post.routeImage {
                    SquareThreadsMediaStrip(sources: [routeImage], scope: mediaScope, titleKey: "media.destination.squareImages")
                }
                if listFacts {
                    extraFacts
                }
                if showsCounts {
                    readOnlyCounts
                }
                if Self.disclosures.contains(post.disclosureType) {
                    Label(LocalizedStringKey("squareWorkspace.policy." + post.disclosureType), systemImage: "info.circle")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                }
                ForEach(Array(post.safetyLabels.enumerated()), id: \.offset) { _, label in
                    Label { SquareSafetyLabel(value: label) } icon: { Image(systemName: "exclamationmark.triangle") }
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.warning)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x1) {
            HStack(spacing: CYDS.Space.x1) {
                if let name = post.nickname, !name.isEmpty {
                    Text(verbatim: name).cyText(.cardTitle).foregroundStyle(CYDS.Tone.text).lineLimit(1)
                } else {
                    Text("square.unknownAuthor").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text).lineLimit(1)
                }
                if post.verified {
                    MPAsset.FeatureIcon.iconRz.resizable().scaledToFit().frame(width: verifiedSize, height: verifiedSize)
                        .accessibilityLabel(Text("square.verified"))
                }
            }
            Spacer(minLength: CYDS.Space.x2)
            if !post.createTime.isEmpty {
                SquareXcxRelativeTime(createTime: post.createTime, now: Date(), detailFormat: !listFacts)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text3)
                    .lineLimit(1)
                    .fixedSize()
            }
            if let onFollow, !typeSize.isAccessibilitySize { followButton(onFollow) }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var extraFacts: some View {
        if let address = post.address, !address.isEmpty {
            Label { Text(verbatim: address) } icon: { Image(systemName: "mappin") }
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
        }
        if let club = post.clubName {
            LabeledContent("square.club", value: club).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
        }
        if let title = post.referenceTitle {
            LabeledContent("square.reference", value: title).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
        }
        if post.nodeTotal > 0 {
            LabeledContent("square.routeProgress") {
                Text(verbatim: "\(post.nodeDoneCount) / \(post.nodeTotal)")
                    .monospacedDigit()
                    .accessibilityLabel(Text("a11y.value.ofTotal \(post.nodeDoneCount) \(post.nodeTotal)"))
            }
            .cyText(.meta)
            .foregroundStyle(CYDS.Tone.text2)
        }
        if post.completed {
            Label("square.completed", systemImage: "checkmark.circle")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.success)
        }
    }

    private var readOnlyCounts: some View {
        HStack(spacing: CYDS.Space.x4) {
            Label { Text(verbatim: SquareCountDisplay.text(post.likeCount)) } icon: { Image(systemName: post.isLiked == 1 ? "heart.fill" : "heart") }
                .foregroundStyle(post.isLiked == 1 ? CYDS.Tone.danger : CYDS.Tone.text2)
                .accessibilityLabel(post.likeCount.map { Text("square.xcx.likesA11y \($0)") } ?? Text("square.likes"))
                .accessibilityValue(post.likeCount == nil ? Text("topic.countUnknown") : Text(verbatim: ""))
            Label { Text(verbatim: SquareCountDisplay.text(post.commentCount)) } icon: { Image(systemName: "bubble.right") }
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityLabel(post.commentCount.map { Text("square.xcx.commentsA11y \($0)") } ?? Text("square.comments"))
                .accessibilityValue(post.commentCount == nil ? Text("topic.countUnknown") : Text(verbatim: ""))
        }
        .cyText(.meta)
        .monospacedDigit()
    }
}

// MARK: - Threads iOS Dark Editorial Primitives

/// 0.5pt hairline separator between top-level posts and comment threads.
struct SquareThreadsHairline: View {
    var body: some View {
        Rectangle()
            .fill(CYDS.Tone.hairline)
            .frame(height: CYDS.Size.hairline)
            .accessibilityHidden(true)
    }
}

/// 1.5pt vertical thread connector line extending down beneath an avatar.
struct SquareThreadsConnectorLine: View {
    var body: some View {
        Rectangle()
            .fill(CYDS.Tone.text.opacity(0.14))
            .frame(width: 1.5)
            .frame(maxHeight: .infinity)
            .clipShape(Capsule())
            .accessibilityHidden(true)
    }
}

/// Full-bleed horizontal edge-to-edge media strip with 12pt rounded photos and subtle hairline border.
@MainActor struct SquareThreadsMediaStrip: View {
    let sources: [String]
    var scope: UUID = UUID()
    var titleKey: String = "media.destination.squareImages"
    var compact: Bool = false
    var trailingBleed: CGFloat = CYDS.Space.pageX
    /// vf 12-11 (MP square/detail wxss `.media-pic`): one photo per screen width minus the 128 rpx content indent and
    /// the 24 rpx right inset, 300 rpx tall, `--cy-radius-lg`, no outline.
    var mpDetailTiles = false
    let reader: any RetainedPublicImageReading

    init(
        sources: [String],
        scope: UUID = UUID(),
        titleKey: String = "media.destination.squareImages",
        compact: Bool = false,
        trailingBleed: CGFloat = CYDS.Space.pageX,
        mpDetailTiles: Bool = false,
        reader: (any RetainedPublicImageReading)? = nil
    ) {
        self.sources = sources
        self.scope = scope
        self.titleKey = titleKey
        self.compact = compact
        self.trailingBleed = trailingBleed
        self.mpDetailTiles = mpDetailTiles
        self.reader = reader ?? RetainedPublicImageReader()
    }

    @State private var selection: Selection?
    @State private var returnFocusIndex: Int?
    /// The gallery on the cover; kept through the cover's exit so its content does not vanish mid-animation.
    @State private var shownSelection: Selection?
    private var galleryShown: Binding<Bool> {
        Binding(get: { selection != nil }, set: { if !$0 { selection = nil } })
    }
    @AccessibilityFocusState private var focusedImageIndex: Int?
    private struct Selection: Identifiable { let id = UUID(); let snapshot: MediaGallerySnapshot }

    private var tileWidth: CGFloat {
        if mpDetailTiles { return SquarePostsMP.screenWidth - SquarePostsMP.rpx(128) - SquarePostsMP.rpx(24) }
        if compact { return 188 }
        return sources.count == 1 ? 256 : 204
    }

    private var tileHeight: CGFloat {
        if mpDetailTiles { return SquarePostsMP.rpx(300) }
        return compact ? 148 : 216
    }

    private var tileRadius: CGFloat { mpDetailTiles ? SquarePostsMP.rpx(32) : CYDS.Radius.inner }

    var body: some View {
        Group {
            if !sources.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CYDS.Space.x2) {
                        ForEach(Array(sources.prefix(100).enumerated()), id: \.offset) { index, source in
                            Button {
                                CYHaptics.selection.play()
                                returnFocusIndex = index
                                selection = Selection(snapshot: .init(sources: sources, selectedIndex: index))
                            } label: {
                                NativeMediaImage(raw: source, reader: reader, zoomable: false)
                                    .frame(width: tileWidth, height: tileHeight)
                                    .background(CYDS.Tone.card)
                                    .clipShape(RoundedRectangle(cornerRadius: tileRadius, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: tileRadius, style: .continuous)
                                            .strokeBorder(CYDS.Tone.text.opacity(mpDetailTiles ? 0 : 0.08), lineWidth: CYDS.Size.hairline)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("media.destination.openImage"))
                            .accessibilityValue(Text("carousel.position \(index + 1) \(min(sources.count, 100))"))
                            .accessibilityIdentifier("media.gallery.open.\(index)")
                            .accessibilityFocused($focusedImageIndex, equals: index)
                        }
                    }
                    .padding(.trailing, trailingBleed)
                }
                .padding(.trailing, -trailingBleed)
            }
        }
        // v3 §7 tier 3: the photo viewer is a full-screen glass cover (drag down to close).
        .cyFullScreenGlassCover(isPresented: galleryShown, onDismiss: {
            focusedImageIndex = returnFocusIndex
            returnFocusIndex = nil
        }) {
            if let selected = selection ?? shownSelection {
                NativeMediaGallery(snapshot: selected.snapshot, titleKey: titleKey, reader: reader)
            }
        }
        .onChange(of: selection?.id) { _, _ in
            if let selection { shownSelection = selection }
        }
        .onChange(of: scope) { _, _ in invalidateSelection() }
        .onChange(of: sources) { _, _ in invalidateSelection() }
    }

    private func invalidateSelection() {
        returnFocusIndex = nil
        focusedImageIndex = nil
        selection = nil
    }
}

/// Minimal Threads action icon with 18pt SF Symbol, optional count, subtle spring scale, and haptic feedback.
struct SquareThreadsActionIcon: View {
    let systemName: String
    var countText: String? = nil
    var tint: Color = CYDS.Tone.text2
    var bounceTrigger: Bool = false
    /// vf 12-11 (MP square/detail wxss `.actions`): 40 rpx icon, 12 rpx to its count.
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = SquarePostsMP.rpx(40)

    var body: some View {
        HStack(spacing: SquarePostsMP.rpx(12)) {
            Image(systemName: systemName)
                .resizable()
                .scaledToFit()
                .frame(width: iconSize, height: iconSize)
                .cyIconSwap(value: bounceTrigger)
                .cySuccessBounce(trigger: bounceTrigger)
            if let countText, !countText.isEmpty {
                Text(verbatim: countText)
                    .cyText(.meta)
                    .monospacedDigit()
            }
        }
        .foregroundStyle(tint)
        .frame(minHeight: CYDS.Size.touch)
        .contentShape(Rectangle())
    }
}

/// Threads iOS Dark feed row: pure OLED borderless canvas, 38pt left avatar + connector column,
/// right editorial body + sleek template pill + full-bleed media strip + minimal action bar.
@MainActor struct SquareThreadsFeedRow<DetailDestination: View>: View {
    let post: SquarePost
    let mediaScope: UUID
    var now: Date = Date()
    var onLike: (() -> Void)? = nil
    var onComment: (() -> Void)? = nil
    var onRepost: (() -> Void)? = nil
    var onActions: (() -> Void)? = nil
    /// Live list: the play card opens the topic; 试玩 opens play. A template's 看看模板 has no handler on this page.
    var onOpenReference: (() -> Void)? = nil
    var onTryPlay: (() -> Void)? = nil
    var showsFollowPlus: Bool = false
    var onFollow: (() -> Void)? = nil
    var onAuthor: (() -> Void)? = nil
    /// Live list passes `interactive-club`. The club name is the button; the time stays beside it.
    var onOpenClub: (() -> Void)? = nil
    @ViewBuilder var detailDestination: () -> DetailDestination
    @ViewBuilder var safetyContextMenu: () -> AnyView

    @ScaledMetric(relativeTo: .headline) private var verifiedSize: CGFloat = 13
    @ScaledMetric(relativeTo: .body) private var actionIconSize: CGFloat = 18
    @Environment(\.locale) private var locale
    @State private var likePulse = false
    @State private var repostPulse = false
    @QuestifyReduceMotion private var reduceMotion

    private var facts: SquarePostCardFacts { SquarePostCardFacts(post) }

    private var hasReplies: Bool { (post.commentCount ?? 0) > 0 }

    private var mediaSources: [String] {
        if !post.images.isEmpty { return post.images }
        if !facts.strip.isEmpty { return facts.strip }
        if let preview = facts.leadingRoutePreview { return [preview] }
        return []
    }

    var body: some View {
        HStack(alignment: .top, spacing: CYDS.Space.x3) {
            VStack(spacing: CYDS.Space.x2) {
                if let onAuthor {
                    Button(action: onAuthor) {
                        SquareAuthorAvatar(source: post.avatar, size: 36)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: post.nickname?.isEmpty == false ? (post.nickname ?? "") : appLocalized("square.xcx.defaultName", locale: locale)))
                } else {
                    SquareAuthorAvatar(source: post.avatar, size: 36)
                }
                if hasReplies {
                    SquareThreadsConnectorLine()
                }
            }
            .frame(width: 38)

            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                if let repostedByName = post.repostedByName {
                    Text("club.community.repostedBy \(repostedByName.isEmpty ? appLocalized("square.xcx.defaultName", locale: locale) : repostedByName)")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                }
                headerLine
                NavigationLink { detailDestination() } label: {
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        if let lifecycle = facts.lifecycle {
                            Text(LocalizedStringKey("square.xcx.lifecycle." + lifecycle.rawValue))
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.warning)
                                .accessibilityIdentifier("square.card.lifecycle")
                        } else if facts.selfOnlyRejection {
                            (Text("square.post.rejected") + Text(verbatim: " · ") + Text("square.post.onlyYou"))
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.warning)
                                .accessibilityIdentifier("square.card.lifecycle")
                        }
                        if !(post.contents ?? "").isEmpty || post.linkText != nil {
                            Text(verbatim: (post.contents ?? "") + (post.linkText ?? ""))
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                                .lineLimit(6)
                                .fixedSize(horizontal: false, vertical: true)
                            if facts.bodyExpandable {
                                Text("square.xcx.expand")
                                    .cyText(.meta)
                                    .foregroundStyle(CYDS.Tone.link)
                            }
                        }
                        SquareCloudStravaSection(post: post)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("square.row.\(post.id)")
                .contextMenu { safetyContextMenu() }

                if facts.isCompletionShare || facts.hasPlayCover {
                    referenceCard
                }

                if !mediaSources.isEmpty {
                    SquareThreadsMediaStrip(
                        sources: mediaSources,
                        scope: mediaScope,
                        titleKey: "media.destination.squareImages"
                    )
                }

                minimalActionBar
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.vertical, CYDS.Space.x3)
    }

    private var headerLine: some View {
        HStack(alignment: .top, spacing: CYDS.Space.x1) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: CYDS.Space.x1) {
                    if let name = post.nickname?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
                        Text(verbatim: name).cyText(.cardTitle).foregroundStyle(CYDS.Tone.text).lineLimit(1)
                    } else {
                        Text("square.xcx.defaultName").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text).lineLimit(1)
                    }
                    if post.verified {
                        MPAsset.FeatureIcon.iconRz.resizable().scaledToFit()
                            .frame(width: verifiedSize, height: verifiedSize)
                            .accessibilityLabel(Text("square.verified"))
                    }
                    if post.memberLevel > 0 {
                        Text("square.xcx.level \(post.memberLevel)")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                    }
                    if let badge = post.authorBadge {
                        Text(verbatim: badge).cyText(.caption).foregroundStyle(CYDS.Tone.text3).lineLimit(1)
                    }
                    if let notice = post.noticeBadge {
                        Text(verbatim: notice).cyText(.caption).foregroundStyle(CYDS.Tone.text3).lineLimit(1)
                    }
                }
                if post.clubName != nil || !post.createTime.isEmpty {
                    HStack(spacing: 0) {
                        if let club = post.clubName {
                            if let onOpenClub {
                                Button(action: onOpenClub) {
                                    Text(verbatim: club).cyText(.caption).foregroundStyle(CYDS.Tone.text3).lineLimit(1)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("square.card.club")
                            } else {
                                Text(verbatim: club).cyText(.caption).foregroundStyle(CYDS.Tone.text3).lineLimit(1)
                            }
                        }
                        if post.clubName != nil && !post.createTime.isEmpty {
                            Text(verbatim: " · ").cyText(.caption).foregroundStyle(CYDS.Tone.text3)
                        }
                        if !post.createTime.isEmpty {
                            SquareXcxRelativeTime(createTime: post.createTime, now: now)
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text3)
                                .lineLimit(1)
                        }
                    }
                }
            }
            Spacer(minLength: CYDS.Space.x2)
            if showsFollowPlus, let onFollow {
                Button {
                    CYHaptics.selection.play()
                    onFollow()
                } label: {
                    Image(systemName: "plus")
                        .font(.caption.weight(.bold))
                        .frame(width: 22, height: 22)
                        .background(CYDS.Tone.card, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("fixr3.square.follow"))
                .accessibilityIdentifier("square.card.follow")
            }
        }
    }

    private var referenceCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Button { onOpenReference?() } label: {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    referenceKind
                    if facts.hasPlayCover && !facts.isCompletionShare && post.isTopicTemplate {
                        Text("square.xcx.templateBadge")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("square.card.templateBadge")
                    }
                    if let title = post.referenceTitle {
                        Text(verbatim: title).cyText(.cardTitle).foregroundStyle(CYDS.Tone.text).lineLimit(2)
                    } else if facts.isCompletionShare {
                        Text("square.xcx.completionFallback").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                    }
                    if facts.isCompletionShare {
                        listMedalSum
                        if post.dataType != 3 && post.nodeTotal > 0 {
                            LabeledContent {
                                Text(verbatim: String(post.nodeTotal)).monospacedDigit().foregroundStyle(CYDS.Tone.text)
                            } label: {
                                Text("mpr3.square.detail.routeStops").foregroundStyle(CYDS.Tone.text2)
                            }
                            .cyText(.caption)
                        }
                    } else {
                        playSubtitleView
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            if facts.hasPlayCover && !facts.isCompletionShare {
                HStack(spacing: CYDS.Space.x2) {
                    Button(action: { if !post.isTopicTemplate { onOpenReference?() } }) {
                        Text("gap.square.viewTemplate")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(post.isTopicTemplate ? LocalizedStringKey("square.post.viewTemplate.adapt.a11y") : LocalizedStringKey("square.post.viewTemplate.topic.a11y")))
                    .accessibilityIdentifier("square.card.viewTemplate")
                    Button(action: { onTryPlay?() }) {
                        Text("square.play.try")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("square.post.tryPlay.a11y"))
                    .accessibilityIdentifier("square.card.tryPlay")
                }
                .cyText(.label)
                .foregroundStyle(CYDS.Tone.text)
            }
        }
        .padding(CYDS.Space.x3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                .strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("square.card.play")
    }
    @ViewBuilder private var referenceKind: some View {
        if facts.isCompletionShare {
            if post.dataType == 3 { Text("roam.title").cyText(.caption).foregroundStyle(CYDS.Tone.text2) }
            else { Text("square.post.cleared").cyText(.caption).foregroundStyle(CYDS.Tone.text2) }
        } else if facts.hasPlayCover {
            Text(post.isTopicTemplate ? "searchMap.kind.topicTemplate" : "club.postRef.kind.topic")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
        }
    }
    @ViewBuilder private var listMedalSum: some View {
        let gold = post.medalGold ?? 0, silver = post.medalSilver ?? 0, bronze = post.medalBronze ?? 0
        let known = [post.medalGold, post.medalSilver, post.medalBronze].compactMap { $0 }.filter { $0 > 0 }
        if !known.isEmpty {
            HStack(spacing: 4) {
                if gold > 0 { MPAsset.BadgeMedal.medalGold.resizable().scaledToFit().frame(height: 14).accessibilityHidden(true) }
                if silver > 0 { MPAsset.BadgeMedal.medalSilver.resizable().scaledToFit().frame(height: 14).accessibilityHidden(true) }
                if bronze > 0 { MPAsset.BadgeMedal.medalBronze.resizable().scaledToFit().frame(height: 14).accessibilityHidden(true) }
                Text(verbatim: String(known.reduce(0, +))).monospacedDigit()
            }
            .cyText(.caption)
            .foregroundStyle(CYDS.Tone.text)
            .accessibilityLabel(Text("fixr9.ap.square.medals \(known.reduce(0, +))"))
        }
    }

    @ViewBuilder private var playSubtitleView: some View {
        switch facts.playSubtitle {
        case .completedNodes(let total)?:
            Text("square.xcx.play.completedNodes \(total)").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
        case .progress(let done, let total)?:
            Text("square.xcx.play.progress \(done) \(total)").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                .accessibilityLabel(Text("square.xcx.play.progress.a11y \(done) \(total)"))
        case .completed?:
            Text("square.xcx.play.completed").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
        case .inProgress?:
            Text("square.xcx.play.inProgress").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
        case nil:
            EmptyView()
        }
    }

    private var minimalActionBar: some View {
        HStack(spacing: CYDS.Space.x5) {
            likeAction
            commentAction
            repostAction
            shareAction
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder private var likeAction: some View {
        let icon = SquareThreadsActionIcon(
            systemName: post.isLiked == 1 ? "heart.fill" : "heart",
            countText: SquareCountDisplay.listText(post.likeCount),
            tint: post.isLiked == 1 ? CYDS.Tone.danger : CYDS.Tone.text2,
            bounceTrigger: post.isLiked == 1 || likePulse
        )
        if let onLike {
            Button {
                CYHaptics.selection.play()
                CYMotion.animate(.snappy, reduceMotion: reduceMotion) { likePulse.toggle() }
                onLike()
            } label: { icon }
            .buttonStyle(.plain)
            .scaleEffect(likePulse ? 1.06 : 1.0)
            .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: likePulse)
            .accessibilityLabel(Text(verbatim: SquareListCountSpeech.like(liked: post.isLiked == 1, count: post.likeCount)))
        } else {
            icon
                .accessibilityLabel(Text(verbatim: SquareListCountSpeech.like(liked: post.isLiked == 1, count: post.likeCount)))
        }
    }

    @ViewBuilder private var commentAction: some View {
        let icon = SquareThreadsActionIcon(
            systemName: "bubble.right",
            countText: SquareCountDisplay.listText(post.commentCount),
            tint: CYDS.Tone.text2
        )
        if let onComment {
            Button {
                CYHaptics.selection.play()
                onComment()
            } label: { icon }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: SquareListCountSpeech.comment(count: post.commentCount)))
        } else {
            icon
                .accessibilityLabel(Text(verbatim: SquareListCountSpeech.comment(count: post.commentCount)))
        }
    }

    @ViewBuilder private var repostAction: some View {
        if post.showsListRepost {
            Button {
                CYHaptics.selection.play()
                CYMotion.animate(.snappy, reduceMotion: reduceMotion) { repostPulse.toggle() }
                onRepost?()
            } label: {
                SquareThreadsActionIcon(
                    systemName: "arrow.2.squarepath",
                    countText: SquareCountDisplay.listText(post.repostCount),
                    tint: post.viewerReposted ? CYDS.Tone.text : CYDS.Tone.text2,
                    bounceTrigger: repostPulse
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: SquareListCountSpeech.repost(reposted: post.viewerReposted, count: post.repostCount)))
            .accessibilityIdentifier("square.card.repost")
        }
    }

    @ViewBuilder private var shareAction: some View {
        if let shareURL = PublicContentShareLink.squarePost(PublicContentShareLink.l5Post(from: post)) {
            ShareLink(item: shareURL) {
                Image(systemName: "paperplane")
                    .resizable()
                    .scaledToFit()
                    .frame(width: actionIconSize, height: actionIconSize)
                    .foregroundStyle(CYDS.Tone.text2)
                    .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("mp.common.share"))
            .accessibilityValue(Text(verbatim: post.nickname ?? ""))
            .accessibilityIdentifier("square.card.share")
        }
    }
}

/// Round author avatar; a plain symbol when the post carries none.
struct SquareAuthorAvatar: View {
    let source: String?
    var size: CGFloat = 40
    var body: some View {
        Group {
            if let memoji = fixtureMemoji { memoji.resizable().scaledToFill() }
            else if let url = QuestifyCardArtwork.safeURL(source) {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() } else { fallback }
                }
            } else { fallback }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
    /// Design fixtures only (`d2-square`): bundled MP memoji instead of a remote avatar; production sources never match.
    static let fixtureMemojiPrefix = "fixture-memoji:"
    private var fixtureMemoji: Image? {
        #if DEBUG
        switch source {
        case Self.fixtureMemojiPrefix + "1": return MPAsset.AvatarDefault.memoji1
        case Self.fixtureMemojiPrefix + "2": return MPAsset.AvatarDefault.memoji2
        case Self.fixtureMemojiPrefix + "3": return MPAsset.AvatarDefault.memoji3
        default: return nil
        }
        #else
        return nil
        #endif
    }
    private var fallback: some View {
        // MP `/images/d_profile.png` is the avatar default on square posts and comments.
        MPAsset.AvatarDefault.dProfile.resizable().scaledToFill()
    }
}

struct SquareSafetyLabel: View {
    let value: String
    private var key: LocalizedStringKey? {
        switch value {
        case "DANGEROUS_ACTIVITY": return "square.safety.dangerous"
        case "SENSITIVE_CONTENT": return "square.safety.sensitive"
        case "FLASHING_IMAGES": return "square.safety.flashing"
        case "SPOILER": return "square.safety.spoiler"
        case "TEMPORARY_CLOSURE": return "square.safety.closure"
        case "ACCESSIBILITY_LIMIT": return "square.safety.accessibility"
        case "WEATHER_RISK": return "square.safety.weather"
        default: return nil
        }
    }
    var body: some View {
        if let key { Text(key) } else { Text(verbatim: value) }
    }
}

/// vf-square-posts (owner 12-11, "≥98 % like the mini-program"): the mini-program lengths that no CYDS token
/// covers on the square detail, composer and IM pages. The MP canvas is 750 rpx wide on every phone, so
/// rpx → pt = rpx × screenWidth / 750 (0.5 on a 375 pt phone); px → pt is 1:1. Colours come from CYDS / CYColor.
enum SquarePostsMP {
    /// `N rpx` in points on this screen.
    static func rpx(_ value: CGFloat) -> CGFloat { value * screenWidth / 750 }

    /// The shorter side of the current screen in points; the 375 pt MP design board before a scene exists.
    static var screenWidth: CGFloat {
        #if canImport(UIKit)
        if Thread.isMainThread {
            let width = MainActor.assumeIsolated { () -> CGFloat in
                let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return 0 }
                let bounds = scene.screen.bounds
                return min(bounds.width, bounds.height)
            }
            if width > 0 { return width }
        }
        #endif
        return 375
    }
}
