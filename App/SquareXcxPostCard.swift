import SwiftUI

/// Mini-program `cy-post-card` layout for Square list rows: author head, meta line (club · relative time),
/// review lifecycle, clamped body, play card, image strip and read-only counters.
/// Images stay behind the existing gated `NativeMediaGalleryEntry`; avatars are the author photo or the MP default face.
struct SquareXcxPostCard: View {
    let post: SquarePost
    var mediaScope: UUID = UUID()
    var now: Date = Date()
    /// List rows place the tappable gallery outside their NavigationLink, so the card omits it there.
    var showsMedia = true
    @ScaledMetric(relativeTo: .headline) private var verifiedSize: CGFloat = 12
    @Environment(\.locale) private var locale
    /// MP post-card: 44 pt head avatar on text/image posts, 40 pt on compact (roam/template) posts.
    /// vf 12-11 (MP components/cy/post-card wxss `--pc-avatar`): 72 rpx today on every kind.
    @ScaledMetric(relativeTo: .headline) private var avatarSide: CGFloat = SquarePostsMP.rpx(72)
    private var facts: SquarePostCardFacts { SquarePostCardFacts(post) }
    var body: some View {
        // vf 12-11 (MP `.post-card { --pc-gap: --cy-space-2 }`): blocks 16 rpx apart.
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            if let repostedByName = post.repostedByName {
                Text("club.community.repostedBy \(repostedByName.isEmpty ? appLocalized("square.xcx.defaultName", locale: locale) : repostedByName)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            head
            if let lifecycle = facts.lifecycle {
                Text(LocalizedStringKey("square.xcx.lifecycle." + lifecycle.rawValue)).font(.caption).foregroundStyle(CYColor.warningText)
                    .accessibilityIdentifier("square.card.lifecycle")
            } else if facts.selfOnlyRejection {
                (Text("square.post.rejected") + Text(verbatim: " · ") + Text("square.post.onlyYou")).font(.caption).foregroundStyle(CYColor.warningText)
                    .accessibilityIdentifier("square.card.lifecycle")
            }
            if !(post.contents ?? "").isEmpty || post.linkText != nil {
                // MP `.post-card__text`: 28 rpx primary.
                Text(verbatim: (post.contents ?? "") + (post.linkText ?? "")).lineLimit(6)
                    .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text)
                if facts.bodyExpandable { Text("square.xcx.expand").font(.caption).foregroundStyle(.tint) }
            }
            stravaSection
            if facts.isCompletionShare || facts.hasPlayCover { playCard }
            if showsMedia, let preview = facts.leadingRoutePreview {
                NativeMediaGalleryEntry(sources: [preview], scope: mediaScope, titleKey: "media.destination.squareImages", compact: true)
            }
            if showsMedia, !facts.strip.isEmpty {
                NativeMediaGalleryEntry(sources: facts.strip, scope: mediaScope, titleKey: "media.destination.squareImages", compact: true)
            }
            counters
        }.padding(.vertical, 4)
    }
    /// Name line carries the nickname, verified mark, level and both badges. The next line is `club · time`.
    private var head: some View {
        HStack(alignment: .top, spacing: CYDS.Space.x3) {
            SquareAuthorAvatar(source: post.avatar, size: headAvatarSide)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    // MP `.post-card__nick`: 28 rpx semibold primary.
                    if let name = post.nickname?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty { Text(verbatim: name).cyText(.bodyCompact, weight: .semibold).foregroundStyle(CYDS.Tone.text) }
                    else { Text("square.xcx.defaultName").cyText(.bodyCompact, weight: .semibold).foregroundStyle(CYDS.Tone.text) }
                    if post.verified {
                        MPAsset.FeatureIcon.iconRz.resizable().scaledToFit().frame(width: verifiedSize, height: verifiedSize)
                            .accessibilityLabel(Text("square.verified"))
                    }
                    if post.memberLevel > 0 { Text("square.xcx.level \(post.memberLevel)").font(.caption.weight(.semibold)).foregroundStyle(.secondary) }
                    if let badge = post.authorBadge { Text(verbatim: badge).font(.caption.weight(.semibold)).foregroundStyle(.secondary) }
                    if let notice = post.noticeBadge { Text(verbatim: notice).font(.caption.weight(.semibold)).foregroundStyle(.secondary) }
                }
                if post.clubName != nil || !post.createTime.isEmpty {
                    // MP `.post-card__meta`: 24 rpx tertiary.
                    HStack(spacing: 0) {
                        if let club = post.clubName { Text(verbatim: club).lineLimit(1) }
                        if post.clubName != nil && !post.createTime.isEmpty { Text(verbatim: " · ") }
                        if !post.createTime.isEmpty {
                            SquareXcxRelativeTime(createTime: post.createTime, now: now).lineLimit(1)
                        }
                    }
                    .cyText(.meta).foregroundStyle(CYDS.Tone.text3)
                }
            }
        }
    }
    private var headAvatarSide: CGFloat {
        min(avatarSide, 64)
    }
    @ViewBuilder private var playCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            referenceKind
            if facts.hasPlayCover && !facts.isCompletionShare && post.isTopicTemplate {
                Text("square.xcx.templateBadge").font(.caption.weight(.semibold)).foregroundStyle(.secondary).accessibilityIdentifier("square.card.templateBadge")
            }
            if let title = post.referenceTitle { Text(verbatim: title).font(.subheadline.weight(.medium)) }
            else if facts.isCompletionShare { Text("square.xcx.completionFallback").font(.subheadline.weight(.medium)) }
            if facts.isCompletionShare {
                listMedalSum
                if post.dataType != 3 && post.nodeTotal > 0 {
                    LabeledContent {
                        Text(verbatim: String(post.nodeTotal)).monospacedDigit()
                    } label: { Text("mpr3.square.detail.routeStops") }
                    .font(.caption).foregroundStyle(.secondary)
                }
            } else {
                switch facts.playSubtitle {
                case .completedNodes(let total)?: Text("square.xcx.play.completedNodes \(total)").font(.caption).foregroundStyle(.secondary)
                case .progress(let done, let total)?: Text("square.xcx.play.progress \(done) \(total)").font(.caption).foregroundStyle(.secondary)
                    .accessibilityLabel(Text("square.xcx.play.progress.a11y \(done) \(total)"))
                case .completed?: Text("square.xcx.play.completed").font(.caption).foregroundStyle(.secondary)
                case .inProgress?: Text("square.xcx.play.inProgress").font(.caption).foregroundStyle(.secondary)
                case nil: EmptyView()
                }
                HStack(spacing: 8) {
                    Text("gap.square.viewTemplate").font(.caption.weight(.semibold))
                    Text("square.play.try").font(.caption.weight(.semibold))
                }
            }
            if showsMedia, let cover = facts.playCover {
                NativeMediaGalleryEntry(sources: [cover], scope: mediaScope, titleKey: "media.destination.squareImages", compact: true)
            }
        }
            .accessibilityElement(children: .contain).accessibilityIdentifier("square.card.play")
    }
    @ViewBuilder private var referenceKind: some View {
        if facts.isCompletionShare {
            if post.dataType == 3 { Text("roam.title").font(.caption.weight(.semibold)).foregroundStyle(.secondary) }
            else { Text("square.post.cleared").font(.caption.weight(.semibold)).foregroundStyle(.secondary) }
        } else if facts.hasPlayCover {
            Text(post.isTopicTemplate ? "searchMap.kind.topicTemplate" : "club.postRef.kind.topic")
                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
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
                Text(verbatim: String(known.reduce(0, +))).font(.caption).monospacedDigit()
            }
            .accessibilityLabel(Text("fixr9.ap.square.medals \(known.reduce(0, +))"))
        }
    }
    private var counters: some View {
        HStack(spacing: 24) {
            Label { Text(verbatim: SquareCountDisplay.listText(post.likeCount)) } icon: { Image(systemName: post.isLiked == 1 ? "heart.fill" : "heart") }
                .foregroundStyle(post.isLiked == 1 ? AnyShapeStyle(CYDS.Tone.danger) : AnyShapeStyle(CYDS.Tone.text2))
                .accessibilityLabel(Text(verbatim: SquareListCountSpeech.like(liked: post.isLiked == 1, count: post.likeCount)))
            Label { Text(verbatim: SquareCountDisplay.listText(post.commentCount)) } icon: { Image(systemName: "bubble.right") }
                .accessibilityLabel(Text(verbatim: SquareListCountSpeech.comment(count: post.commentCount)))
            if let shareURL = PublicContentShareLink.squarePost(PublicContentShareLink.l5Post(from: post)) {
                ShareLink(item: shareURL) {
                    Image(systemName: "square.and.arrow.up")
                        .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text("mp.common.share"))
                .accessibilityValue(Text(verbatim: post.nickname ?? "")) // a11y-dt: names whose post, so the feed's share buttons differ
                .accessibilityIdentifier("square.card.share")
            }
        }
        // MP `.post-card__action-text`: 24 rpx, `--cy-color-text-secondary`.
        .cyText(.meta).monospacedDigit().foregroundStyle(CYDS.Tone.text2)
    }
}

struct SquareXcxRelativeTime: View {
    let createTime: String
    let now: Date
    /// G8 messages-square (MP pages/square/detail/index.js:1121-1149 `formatTimeDifference`): the detail page reads
    /// N天前 for any day count and N时N分前 inside a day, unlike the post card's single unit.
    var detailFormat = false
    @Environment(\.locale) private var locale
    private var chinese: Bool { locale.language.languageCode?.identifier.hasPrefix("zh") == true }
    var body: some View {
        if detailFormat { detailBody } else { cardBody }
    }
    @ViewBuilder private var detailBody: some View {
        switch SquareRelativeAge.of(createTime, now: now) {
        case .justNow?: Text("square.xcx.justNow")
        case .days(let days)?: Text("mpr3.square.ageDays \(days)")
        case .hoursMinutes(let hours, let minutes)?:
            if hours > 0 && minutes > 0 { Text("g8.square.detail.ageHoursMinutes \(hours) \(minutes)") }
            else if hours > 0 { Text("g8.square.detail.ageHours \(hours)") }
            else { Text("g8.square.detail.ageMinutes \(minutes)") }
        case nil:
            if !createTime.isEmpty { Text(verbatim: createTime) }
        }
    }
    @ViewBuilder private var cardBody: some View {
        if chinese, let label = SquareListTime.chinese(createTime, now: now) {
            Text(verbatim: label)
        } else {
            switch SquareRelativeAge.of(createTime, now: now) {
            case .justNow?: Text("square.xcx.justNow")
            case .days(let days)?:
                if days < 7 { Text("mpr3.square.ageDays \(days)") }
                else if let date = SquareXcxTime.date(createTime) {
                    if Calendar.current.isDate(date, equalTo: now, toGranularity: .year) { Text(date, format: .dateTime.month(.abbreviated).day()) }
                    else { Text(date, format: .dateTime.year().month(.abbreviated).day()) }
                }
                else { Text("mpr3.square.ageDays \(days)") }
            case .hoursMinutes(let hours, let minutes)?:
                if hours > 0 { Text("mpr3.square.ageHours \(hours)") }
                else { Text("mpr3.square.ageMinutes \(minutes)") }
            case nil:
                if !createTime.isEmpty { Text(verbatim: createTime) }
            }
        }
    }
}

/// Source list header strip: official events starting within 24 hours. Read-only; opening uses the host's destination.
@MainActor struct SquareXcxUpcomingStrip: View {
    let reader: any OfficialEventReading
    var destination: ((Int) -> AnyView)? = nil
    @StateObject private var sourceObservation = OfficialReadInvalidationObserver()
    @State private var loadGeneration = UUID()
    @State private var loadingScope: UUID?
    @State private var items: [SquareUpcomingBannerItem] = []
    @State private var loadedScope: UUID?
    /// i18n r1: the card grows with Dynamic Type so English kicker/countdown copy wraps instead of clipping.
    @ScaledMetric(relativeTo: .headline) private var cardWidth: CGFloat = 240
    @ScaledMetric(relativeTo: .caption) private var faceSide: CGFloat = 20
    var body: some View {
        Group {
            if loadedScope == reader.scope, !items.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 20) {
                        ForEach(items) { item in
                            if let destination {
                                NavigationLink { destination(item.id) } label: { card(item) }.buttonStyle(.plain)
                                    .accessibilityIdentifier("square.upcoming.\(item.id)")
                            } else { card(item).accessibilityIdentifier("square.upcoming.\(item.id)") }
                        }
                    }
                }.accessibilityIdentifier("square.upcoming")
            }
        }
        .task(id: reader.scope) { await load() }
        .onAppear { sourceObservation.bind(reader) }
        .onChange(of: ObjectIdentifier(reader)) { _, _ in sourceObservation.bind(reader) }
        .onChange(of: sourceObservation.revision) { _, _ in
            guard sourceObservation.isBound(to: reader) else { return }
            if loadingScope != reader.scope { loadGeneration = UUID(); loadingScope = nil }
            if loadedScope != reader.scope { items = []; loadedScope = nil }
        }
        .onDisappear { loadGeneration = UUID(); sourceObservation.stop() }
    }
    private func card(_ item: SquareUpcomingBannerItem) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("square.xcx.upcoming.kicker").fontWeight(.semibold).foregroundStyle(CYColor.warningText)
                switch item.countdown(now: Date()) {
                case .days(let n): Text("square.xcx.upcoming.days \(n)")
                case .hours(let n): Text("square.xcx.upcoming.hours \(n)")
                case .minutes(let n): Text("square.xcx.upcoming.minutes \(n)")
                case .soon: Text("square.xcx.upcoming.soon")
                }
            }
            .font(.caption)
            Text(verbatim: item.title).font(.headline).foregroundStyle(.primary)
            if let subtitle = item.subtitle { Text(verbatim: subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
            HStack(spacing: 4) {
                HStack(spacing: -6) {
                    ForEach(Array(item.avatars.enumerated()), id: \.offset) { _, source in
                        SquareAuthorAvatar(source: source, size: faceSide)
                            .overlay(Circle().strokeBorder(CYColor.bgSurface, lineWidth: 1.5))
                    }
                }
                if item.overflow > 0 { Text("square.xcx.upcoming.overflow \(item.overflow)") }
                Text("square.xcx.upcoming.participants").foregroundStyle(.secondary)
            }
            .font(.caption)
        }
        .frame(width: cardWidth, alignment: .leading)
        .contentShape(Rectangle())
    }
    private func load() async {
        let scope = reader.scope
        guard !Task.isCancelled, reader.isConfigured, loadedScope != scope else { return }
        loadGeneration = UUID(); let generation = loadGeneration
        loadingScope = scope
        defer { if generation == loadGeneration { loadingScope = nil } }
        do {
            let events = try await reader.events(city: nil)
            try Task.checkCancellation()
            guard generation == loadGeneration, scope == reader.scope else { return }
            items = SquareUpcomingBannerItem.select(events, now: Date()); loadedScope = scope
        } catch {
            // Source hides the strip on a current failure; stale cancellation cannot clear a newer load.
            guard !Task.isCancelled, !(error is CancellationError),
                  generation == loadGeneration, scope == reader.scope else { return }
            items = []
        }
    }
}
