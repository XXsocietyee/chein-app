import MapKit
import SwiftUI

/// List and detail callbacks for the activity card. Nil hides that control.
@MainActor struct SquareCloudFeedContext {
    var viewerID: Int?
    var offline = false
    var onDoubleTapLike: ((SquarePost) -> Void)?
    var onFollow: ((SquarePost) -> Void)?
    var onRepost: ((SquarePost) -> Void)?
    var onReport: ((SquarePost) -> Void)?
    var onProfile: ((SquarePost) -> Void)?
    var onCopyLink: ((SquarePost) -> Void)?
    var onActions: ((SquarePost) -> Void)?
    var onEdit: ((SquarePost) -> Void)?
    var onBookmark: ((SquarePost) -> Void)?
    var onDelete: ((SquarePost) -> Void)?
    var bookmarked: (SquarePost) -> Bool = { _ in false }
}

private struct SquareCloudFeedContextKey: EnvironmentKey {
    static let defaultValue: SquareCloudFeedContext? = nil
}

extension EnvironmentValues {
    var squareCloudFeed: SquareCloudFeedContext? {
        get { self[SquareCloudFeedContextKey.self] }
        set { self[SquareCloudFeedContextKey.self] = newValue }
    }
}

enum SquareCloudRoutePhase: Equatable {
    case loading, ready, empty, failed, offline, permission
}

/// `components/route-map`. Orange line from real points on an Apple map. No points, no invented line.
struct SquareCloudRouteMap: View {
    var phase: SquareCloudRoutePhase
    var points: [SquareRoutePoint] = []
    var sourceText: String?
    var onRetry: (() -> Void)?
    var onDoubleTap: (() -> Void)?
    @Environment(\.locale) private var locale

    private var line: [SquareRouteUnitPoint] { SquareRouteCanvas.unitPoints(points) }
    private var coordinates: [CLLocationCoordinate2D] {
        points
            .map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
            .filter { CLLocationCoordinate2DIsValid($0) }
    }

    var body: some View {
        VStack(alignment: .leading) {
            switch phase {
            case .loading:
                RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous)
                    .fill(.fill.tertiary)
                    .frame(maxWidth: .infinity, minHeight: 160)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("square.cloud.loadingTheRoute"))
                    .accessibilityAddTraits(.updatesFrequently)
                    .accessibilityIdentifier("square.cloud.route.loading")
            case .permission:
                state("square.cloud.noPermissionToReadThis", symbol: "lock").accessibilityIdentifier("square.cloud.route.permission")
            case .offline:
                state("square.cloud.offline", symbol: "wifi.slash").accessibilityIdentifier("square.cloud.route.offline")
            case .failed:
                state("square.cloud.theRouteDidNotOpen", symbol: "exclamationmark.triangle").accessibilityIdentifier("square.cloud.route.failed")
                if let onRetry {
                    Button(action: onRetry) { Text("square.retry") }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("square.cloud.route.retry")
                }
            case .empty:
                state("square.cloud.thisActivityHasNoRoute", symbol: "point.topleft.down.to.point.bottomright.curvepath").accessibilityIdentifier("square.cloud.route.empty")
            case .ready:
                if line.count >= 2, coordinates.count >= 2 {
                    Map(initialPosition: .automatic, interactionModes: []) {
                        MapPolyline(coordinates: coordinates)
                            .stroke(.orange, lineWidth: 3)
                    }
                    .frame(maxWidth: .infinity, minHeight: 160)
                    .accessibilityLabel(Text("square.cloud.activityRoute"))
                    .accessibilityIdentifier("square.cloud.route.map")
                    .accessibilityAction(named: Text("square.cloud.kudos")) { onDoubleTap?() }
                    .onTapGesture(count: 2) { onDoubleTap?() }
                    if let sourceText, !sourceText.isEmpty {
                        Text(verbatim: sourceText).font(.caption).foregroundStyle(.secondary)
                            .accessibilityIdentifier("square.cloud.route.source")
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("square.cloud.route")
    }

    private func state(_ title: LocalizedStringKey, symbol: String) -> some View {
        Label { Text(title) } icon: { Image(systemName: symbol) }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

}

/// Activity stats, route, cleared banner, kudos, and one comment. Text posts do not use this view.
struct SquareCloudStravaBlock: View {
    let card: SquareStravaCard
    var title: String?
    var onDoubleTapLike: (() -> Void)?
    var onRepost: (() -> Void)?
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption) private var kudosFaceSide: CGFloat = 20

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let name = card.name ?? title, !name.isEmpty {
                HStack {
                    Text(verbatim: name).font(.headline).foregroundStyle(.primary).lineLimit(2)
                    if card.cleared == true {
                        Image(systemName: "trophy.fill").foregroundStyle(CYColor.medalGold)
                            .accessibilityLabel(Text("square.xcx.play.completed"))
                    }
                }
                .accessibilityIdentifier("square.cloud.activityTitle")
            }
            let statLayout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm)) : AnyLayout(HStackLayout(alignment: .top))
            statLayout {
                stat("square.cloud.stat.distance", LocaleDisplay.isChinese(locale) ? SquareStravaCard.distanceText(card.distanceKilometers) : (card.distanceKilometers.flatMap { LocaleDisplay.distance(kilometers: $0, locale: locale) } ?? SquareStravaCard.distanceText(card.distanceKilometers))).accessibilityIdentifier("square.cloud.stat.distance")
                stat("square.cloud.stat.nodes", SquareStravaCard.nodeText(done: card.nodeDone, total: card.nodeTotal)).accessibilityIdentifier("square.cloud.stat.nodes")
                stat("square.cloud.stat.duration", SquareStravaCard.durationText(card.durationSeconds)).accessibilityIdentifier("square.cloud.stat.duration")
            }
            // MP `components/cy/post-card`: the route block exists only when there is a route; no "no route" line.
            if card.route.count >= 2 {
                SquareCloudRouteMap(
                    phase: .ready,
                    points: card.route,
                    sourceText: card.routeSourceText,
                    onDoubleTap: onDoubleTapLike)
            }
            if card.cleared == true { clearedBanner }
            if onDoubleTapLike != nil, card.route.count >= 2 {
                Text("square.cloud.doubleTapTheRouteTo")
                    .font(.caption).foregroundStyle(.secondary)
                    .accessibilityAction(named: Text("square.cloud.kudos")) { onDoubleTapLike?() }
                    .accessibilityIdentifier("square.cloud.doubleTap")
            }
            if !card.kudosAvatars.isEmpty || card.kudosText != nil { kudos }
            if card.commentAuthor != nil || card.commentBody != nil { inlineComment }
            if onRepost != nil { repostButton }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("square.cloud.strava")
    }

    private func stat(_ label: LocalizedStringKey, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(verbatim: value).font(.body.weight(.medium)).foregroundStyle(.primary).monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var clearedBanner: some View {
        Label { Text("square.xcx.play.completed") } icon: { Image(systemName: "trophy.fill").accessibilityHidden(true) }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(CYColor.medalGold)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("square.cloud.cleared")
    }

    private var kudos: some View {
        HStack {
            HStack(spacing: -6) {
                ForEach(Array(card.kudosAvatars.prefix(3).enumerated()), id: \.offset) { _, source in
                    SquareAuthorAvatar(source: source, size: kudosFaceSide)
                        .overlay(Circle().strokeBorder(CYColor.bgSurface, lineWidth: 1.5))
                }
            }
            Text(verbatim: card.kudosText ?? SquareCountDisplay.unknownMark)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("square.cloud.kudos")
    }

    private var inlineComment: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(verbatim: card.commentAuthor ?? SquareCountDisplay.unknownMark).font(.subheadline.weight(.medium)).foregroundStyle(.primary)
            Text(verbatim: card.commentBody ?? SquareCountDisplay.unknownMark).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("square.cloud.comment")
    }

    private var repostButton: some View {
        Button { onRepost?() } label: {
            Label { Text("square.cloud.repost") } icon: { Image(systemName: "arrowshape.turn.up.right") }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("square.cloud.repost")
    }

}

/// `cy/post-actions` as a system action list. Edit and bookmark sit apart from delete and report; delete confirms
/// with a system confirmation dialog.
struct SquareCloudPostActions: View {
    var owner: Bool
    var bookmarkable: Bool
    var bookmarked: Bool
    var summary: String
    var onEdit: (() -> Void)?
    var onBookmark: (() -> Void)?
    var onDelete: (() -> Void)?
    var onReport: (() -> Void)?
    var onClose: () -> Void
    /// A–F rule: the host shows the actions as the system action sheet (`confirmationDialog`), not a sheet list.
    var asDialog = false
    @Environment(\.locale) private var locale
    @State private var confirmingDelete = false
    @State private var dialogShown = false

    private struct ActionItem: Identifiable {
        let id: String
        let title: String
        /// Spoken name when it differs from the visible label (MP aria-label).
        let spoken: String
        let systemImage: String
        var isDanger = false
        let identifier: String
    }

    var body: some View {
        Group { if asDialog { dialogAnchor } else { sheetList } }
        .cyDialogSheet(
            Text("square.cloud.delete.named \(SquarePostExcerpt.text(summary))"),
            isPresented: $confirmingDelete,
            titleVisibility: .visible
        ) {
            Button(role: .destructive) { onDelete?() } label: {
                Text(verbatim: appLocalized("square.cloud.delete.confirm", locale: locale))
            }
            .accessibilityIdentifier("square.cloud.actions.deleteConfirm")
            Button(role: .cancel) { confirmingDelete = false } label: {
                Text(verbatim: appLocalized("action.cancel", locale: locale))
            }
            .accessibilityIdentifier("square.cloud.actions.deleteCancel")
        } message: {
            Text(verbatim: appLocalized("square.cloud.delete.c1", locale: locale) + "\n" + appLocalized("square.cloud.delete.c2", locale: locale))
                .accessibilityIdentifier("square.cloud.actions.deleteTitle")
        }
        .presentationDetents([.medium, .large])
        .accessibilityIdentifier("square.cloud.actions")
    }

    /// Present with `asDialog` from a `.background` while the post is selected; `onClose` runs once the action sheet
    /// and any delete confirm are gone.
    private var dialogAnchor: some View {
        Color.clear.frame(width: 0, height: 0)
            .confirmationDialog(Text("square.cloud.postActions"), isPresented: $dialogShown, titleVisibility: .visible) {
                ForEach(actionItems) { item in
                    Button(item.title, role: item.isDanger ? .destructive : nil) { select(item.id) }
                        .accessibilityLabel(Text(verbatim: item.spoken))
                        .accessibilityIdentifier(item.identifier)
                }
                Button("action.cancel", role: .cancel) {}
                    .accessibilityIdentifier("square.cloud.actions.close")
            }
            .onAppear { dialogShown = true }
            .onChange(of: dialogShown) { _, shown in if !shown && !confirmingDelete { onClose() } }
            .onChange(of: confirmingDelete) { _, on in if !on && !dialogShown { onClose() } }
    }

    private var sheetList: some View {
        NavigationStack {
            List {
                let items = actionItems
                if items.isEmpty {
                    Text("square.cloud.nothingToDoHere")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("square.cloud.actions.empty")
                } else {
                    // MP `.pa-card` x2: 收藏 / 编辑 in the first group, 删除 / 举报 in the second.
                    let plain = items.filter { !$0.isDanger }
                    let danger = items.filter { $0.isDanger }
                    if !plain.isEmpty {
                        Section { ForEach(plain) { item in actionRow(item) } }
                    }
                    if !danger.isEmpty {
                        Section { ForEach(danger) { item in actionRow(item) } }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .socialLiquidCanvas()
            .navigationTitle(Text("square.cloud.postActions"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("action.close", action: onClose)
                        .accessibilityIdentifier("square.cloud.actions.close")
                }
            }
        }
    }

    private func actionRow(_ item: ActionItem) -> some View {
        Button(role: item.isDanger ? .destructive : nil) { select(item.id) } label: {
            Label { Text(verbatim: item.title) } icon: { Image(systemName: item.systemImage) }
        }
        .accessibilityLabel(Text(verbatim: item.spoken))
        .accessibilityIdentifier(item.identifier)
    }

    private func select(_ id: String) {
        switch id {
        case "bookmark": onBookmark?()
        case "edit": onEdit?()
        case "delete": confirmingDelete = true
        case "report": onReport?()
        default: break
        }
    }

    private var actionItems: [ActionItem] {
        var result: [ActionItem] = []
        if bookmarkable, onBookmark != nil {
            result.append(ActionItem(
                id: "bookmark",
                title: bookmarked ? appLocalized("square.cloud.removeBookmark", locale: locale) : appLocalized("square.cloud.bookmark", locale: locale),
                spoken: bookmarked
                    ? appLocalized("square.cloud.removeBookmark", locale: locale)
                    : appLocalized("square.bookmark.add", locale: locale),
                systemImage: bookmarked ? "star.fill" : "star",
                identifier: "square.cloud.actions.bookmark"
            ))
        }
        if owner, onEdit != nil {
            result.append(ActionItem(
                id: "edit",
                title: appLocalized("square.edit", locale: locale),
                spoken: locale.pick("编辑这条帖文", "Edit this post"),
                systemImage: "pencil",
                identifier: "square.cloud.actions.edit"
            ))
        }
        if owner, onDelete != nil {
            result.append(ActionItem(
                id: "delete",
                title: appLocalized("square.cloud.delete", locale: locale),
                spoken: locale.pick("删除这条帖文", "Delete this post"),
                systemImage: "trash",
                isDanger: true,
                identifier: "square.cloud.actions.delete"
            ))
        }
        // MP post-actions wxml:31: 举报 is only on someone else's post. The owner row is 删除.
        if !owner, onReport != nil {
            result.append(ActionItem(
                id: "report",
                title: appLocalized("square.report", locale: locale),
                spoken: locale.pick("举报这条帖文", "Report this post"),
                systemImage: "exclamationmark.triangle",
                isDanger: true,
                identifier: "square.cloud.actions.report"
            ))
        }
        return result
    }

}

enum SquareCloudRead<Value> {
    case rows([Value])
    case empty
    case failed
    case offline
    case permission
}

/// Joined and hosted activities from `cy/post-compose`.
struct SquareCloudJoinedActivityList: View {
    var load: () async -> SquareCloudRead<SquareComposeActivityOption>
    var onSelect: (SquareComposeActivityOption) -> Void
    var onCompleted: (() -> Void)? = nil
    var onClose: () -> Void
    @Environment(\.locale) private var locale
    @State private var phase: SquareCloudRead<SquareComposeActivityOption> = .rows([])
    @State private var started = false

    var body: some View {
        List {
            content
        }
        .listStyle(.insetGrouped)
        .socialLiquidCanvas()
        .navigationTitle(Text("square.cloud.chooseAnActivity"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("action.close", action: onClose)
                    .accessibilityIdentifier("square.cloud.activity.close")
            }
        }
        .task { if !started { started = true; await reload() } }
        .refreshable { await reload() }
        .accessibilityIdentifier("square.cloud.activity")
    }

    @ViewBuilder private var content: some View {
        if let onCompleted {
            Section {
                Button(action: onCompleted) {
                    Label { Text("square.cloud.chooseAClearedActivity") } icon: { Image(systemName: "checkmark.circle") }
                }
                .accessibilityIdentifier("square.cloud.completed.entry")
            }
        }
        switch phase {
        case .rows(let rows) where rows.isEmpty && !started:
            CYSkeleton(variant: .row, label: "cy.state.loading").accessibilityIdentifier("square.cloud.activity.loading")
        case .rows(let rows) where rows.isEmpty:
            ContentUnavailableView {
                Label { Text("square.cloud.noActivityToAttach").accessibilityIdentifier("square.cloud.activity.empty") } icon: { Image(systemName: "flag") }
            }
        case .rows(let rows):
            Section {
                ForEach(rows) { item in
                    Button { onSelect(item) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: item.name).foregroundStyle(.primary)
                            Text(verbatim: item.sourceLabel).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("square.cloud.activity.row.\(item.activityID)")
                }
            }
        case .empty:
            ContentUnavailableView {
                Label { Text("square.cloud.noActivityToAttach").accessibilityIdentifier("square.cloud.activity.empty") } icon: { Image(systemName: "flag") }
            }
        case .failed:
            notice("square.cloud.eventListLoadFailed", symbol: "exclamationmark.triangle", identifier: "square.cloud.activity.error")
        case .offline:
            notice("cy.kit.offline.title", symbol: "wifi.slash", identifier: "square.cloud.activity.offline", hint: "square.cloud.checkYourConnectionAndTry")
        case .permission:
            notice("square.cloud.noPermissionToReadActivities", symbol: "lock", identifier: "square.cloud.activity.permission")
        }
    }

    /// MP `post-compose` wxml:133 cy-error 活动列表加载失败 · sub 只显示你参加过或主办的活动 · 重试.
    private func notice(_ title: LocalizedStringKey, symbol: String, identifier: String, hint: LocalizedStringKey = "square.cloud.onlyJoinedOrHostedEvents") -> some View {
        ContentUnavailableView {
            Label { Text(title).accessibilityIdentifier(identifier) } icon: { Image(systemName: symbol) }
        } description: {
            Text(hint)
        } actions: { CYStateActions {
            Button { Task { await reload() } } label: { Text("square.retry") }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .accessibilityIdentifier("square.cloud.activity.retry")
        } }
    }

    private func reload() async {
        phase = .rows([])
        started = false
        let value = await load()
        phase = value
        started = true
    }

}

/// `components/activity-picker`. Completed activities, cover, progress, and a route-preview step with no invented image.
struct SquareCloudCompletedActivityPicker: View {
    var load: () async -> SquareCloudRead<SquareCompletedActivity>
    var onSelect: (SquareCompletedActivity, String?) -> Void
    var onClose: () -> Void
    @Environment(\.locale) private var locale
    @State private var phase: SquareCloudRead<SquareCompletedActivity> = .rows([])
    @State private var started = false
    @State private var generating = false
    @State private var previewTopicID = ""

    var body: some View {
        List {
            list
            if generating {
                Section {
                    SquareCloudRouteMap(phase: .loading, points: [], sourceText: nil)
                    Text("square.cloud.makingARoutePreview")
                        .font(.subheadline)
                        .accessibilityIdentifier("square.cloud.completed.generating")
                        .accessibilityValue(Text(verbatim: previewTopicID))
                }
            }
        }
        .listStyle(.insetGrouped)
        .socialLiquidCanvas()
        .navigationTitle(Text("square.cloud.chooseAClearedActivity"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("action.close", action: onClose)
                    .accessibilityLabel(Text("square.cloud.closeActivityPicker"))
                    .accessibilityIdentifier("square.cloud.completed.close")
            }
        }
        .task {
            guard !started else { return }
            phase = await load()
            started = true
        }
        .refreshable { phase = await load() }
        .accessibilityIdentifier("square.cloud.completed")
    }

    @ViewBuilder private var list: some View {
        switch phase {
        case .rows(let rows) where rows.isEmpty && !started:
            ProgressView {
                Text("square.cloud.loadingClearedActivities")
            }
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("square.cloud.completed.loading")
        case .rows(let rows):
            if rows.isEmpty {
                emptyState
            } else {
                Section {
                    ForEach(rows) { item in
                        Button { choose(item) } label: { completedRow(item) }
                            .accessibilityIdentifier("square.cloud.completed.row.\(item.activityID)")
                    }
                }
            }
        case .empty:
            emptyState
        case .failed:
            status("square.cloud.eventListOpenFailed", symbol: "exclamationmark.triangle", identifier: "square.cloud.completed.error")
        case .offline:
            status("cy.kit.offline.title", symbol: "wifi.slash", identifier: "square.cloud.completed.offline", hint: "square.cloud.checkYourConnectionAndTry")
        case .permission:
            status("square.cloud.noPermissionToReadCleared", symbol: "lock", identifier: "square.cloud.completed.permission")
        }
    }

    /// MP `cy-empty`: title plus 仅显示已完成的活动 in every empty case.
    private var emptyState: some View {
        ContentUnavailableView {
            Label { Text("square.cloud.noClearedActivityOrTopic").accessibilityIdentifier("square.cloud.completed.empty") } icon: { Image(systemName: "checkmark.circle") }
        } description: {
            Text("square.cloud.onlyClearedActivities")
        }
    }

    private func completedRow(_ item: SquareCompletedActivity) -> some View {
        HStack {
            if let cover = item.cover, let url = URL(string: cover), cover.hasPrefix("https://") {
                CYAsyncImage(url: url) { image in image.resizable().scaledToFill() } placeholder: { Color.clear }
                    .frame(width: 56, height: 56)
                    .clipped()
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: item.name).foregroundStyle(.primary)
                Text("square.cloud.completed.doneCleared \(SquareStravaCard.nodeText(done: item.doneCount, total: item.total))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "checkmark").accessibilityHidden(true).foregroundStyle(CYColor.successText)
        }
    }

    /// MP `activity-picker` wxml:9 cy-error 活动列表没能打开 · sub errorMsg (index.js:52 活动列表加载失败，请重试) · 重试.
    private func status(_ title: LocalizedStringKey, symbol: String, identifier: String, hint: LocalizedStringKey = "square.cloud.eventListRetryHint") -> some View {
        ContentUnavailableView {
            Label { Text(title).accessibilityIdentifier(identifier) } icon: { Image(systemName: symbol) }
        } description: {
            Text(hint)
        } actions: { CYStateActions {
            Button { Task { phase = await load() } } label: { Text("square.retry") }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .accessibilityIdentifier("square.cloud.completed.retry")
        } }
    }

    private func choose(_ item: SquareCompletedActivity) {
        guard let topic = item.topicID, !topic.isEmpty else {
            onSelect(item, nil)
            return
        }
        generating = true
        previewTopicID = topic
        generating = false
        onSelect(item, nil)
    }

}

extension SquareXcxPostCard {
    /// Activity block for posts that carry one. Text and image posts skip it.
    @MainActor var stravaSection: some View { SquareCloudStravaSection(post: post) }
}

/// Reads the feed environment so the list call site can stay unchanged.
@MainActor struct SquareCloudStravaSection: View {
    let post: SquarePost
    @Environment(\.squareCloudFeed) private var feed
    @Environment(\.locale) private var locale

    var body: some View {
        if post.strava.showsActivity {
            VStack(alignment: .leading) {
                if showsFollow {
                    Button { feed?.onFollow?(post) } label: {
                        Text("fixr3.square.follow")
                    }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("square.cloud.follow")
                }
                SquareCloudStravaBlock(
                    card: post.strava,
                    title: post.referenceTitle,
                    onDoubleTapLike: feed?.onDoubleTapLike == nil ? nil : { feed?.onDoubleTapLike?(post) },
                    onRepost: canRepost ? { feed?.onRepost?(post) } : nil)
                HStack {
                    if feed?.onActions != nil {
                        Button { feed?.onActions?(post) } label: {
                            Image(systemName: "ellipsis.circle")
                                .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("square.cloud.postActions"))
                        .accessibilityIdentifier("square.cloud.cardActions")
                    }
                    if hasMenuItems {
                        // Source `cy/popover` author menu, as the system pull-down menu.
                        Menu {
                            ForEach(menuItems, id: \.key) { item in
                                Button { pick(item.key) } label: {
                                    Label { Text(verbatim: item.label) } icon: { Image(systemName: item.symbol) }
                                }
                                .accessibilityIdentifier("square.cloud.popover.\(item.key)")
                            }
                        } label: {
                            Label { Text("square.cloud.authorMenu") } icon: { Image(systemName: "person.crop.circle") }
                        }
                        .accessibilityIdentifier("square.cloud.authorMenu")
                    }
                }
            }
        }
    }

    private var showsFollow: Bool {
        feed?.onFollow != nil && post.strava.followed == false && post.memberID > 0 && post.memberID != feed?.viewerID
    }

    private var canRepost: Bool {
        feed?.onRepost != nil && SquareShareCard.build(id: post.id, audience: post.audience, lifecycle: post.lifecycle, contents: post.contents, images: post.images).includesPost
    }

    private var menuItems: [(key: String, label: String, symbol: String)] {
        var items: [(key: String, label: String, symbol: String)] = []
        if showsFollow { items.append(("follow", appLocalized("fixr3.square.follow", locale: locale), "plus")) }
        if feed?.onProfile != nil { items.append(("profile", appLocalized("square.cloud.visitProfile", locale: locale), "person")) }
        if feed?.onReport != nil { items.append(("report", appLocalized("square.report", locale: locale), "exclamationmark.triangle")) }
        if feed?.onCopyLink != nil, canRepost { items.append(("copy", appLocalized("square.cloud.copyLink", locale: locale), "link")) }
        return items
    }

    private var hasMenuItems: Bool { !menuItems.isEmpty }

    private func pick(_ key: String) {
        switch key {
        case "follow": feed?.onFollow?(post)
        case "profile": feed?.onProfile?(post)
        case "report": feed?.onReport?(post)
        case "copy": feed?.onCopyLink?(post)
        default: break
        }
    }
}
