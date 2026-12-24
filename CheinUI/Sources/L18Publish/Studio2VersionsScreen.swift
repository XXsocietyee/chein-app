import CheinDesign
import CheinRoute
import SwiftUI

/// studio2-versions · 版本 (ui2-1222 spec `#vr` phone 1; HTML `proto/pages/studio2/zz-studio2-versions.js`).
///
/// A large cover shows the selected version with its badge (上线中, 未上线, 以前的版本). Below it, the timeline, newest first:
/// one row per version saying what changed; the filled dot is the live version and there is only ever one. Tapping a row
/// changes the cover and the bottom button: the live version opens the results page, a returned version opens the review
/// note, an older approved version offers 换回第 N 版 (a sheet that needs a reason). Putting a version back changes the
/// live version only, never the author's draft.
///
/// Route params: `draftID`.
struct Studio2VersionsScreen: View {
    var state: String
    @StateObject private var store: Studio2VersionsStore
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var route: L18Route?
    @State private var noteTarget: Studio2VersionsTarget?
    @State private var restoreTarget: Studio2VersionsTarget?
    @State private var forcedApplied = false
    @State private var restoredTick = 0

    init(state: String, params: [String: String]) {
        self.state = state
        _store = StateObject(wrappedValue: Studio2VersionsStore(draftID: params["draftID"] ?? "", source: Studio2VersionsStore.makeSource(state: state)))
    }

    private var en: Bool { lang == .en }
    private func t(_ zh: String, _ en: String) -> String { self.en ? en : zh }

    var body: some View {
        content
            .navigationTitle(t("版本", "Versions"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .task {
                guard store.phase == .loading else { return }
                await store.load()
                applyForcedState()
            }
            .l18Push($route)
            .navigationDestination(item: $noteTarget) { target in
                Studio2VersionsNoteView(store: store, versionID: target.id, opensAppeal: target.opensAppeal)
            }
            .sheet(item: $restoreTarget) { target in
                Studio2VersionsRestoreSheet(store: store, versionID: target.id) { number in
                    restoredTick += 1
                    // VoiceOver only: the moved live mark shows it on screen.
                    AccessibilityNotification.Announcement(t("第 \(number) 版上线中", "Version \(number) is live")).post()
                }
            }
            .sensoryFeedback(.success, trigger: restoredTick)
            .sensoryFeedback(.selection, trigger: store.selectedID)
            .l18CloseWhenFirst { leave() }
            // Light author side (same as #670): palette, ground, bars, status bar, menus, alerts, keyboard and the
            // restore sheet follow the page, not the dark app.
            .studio2AuthorSide()
            .accessibilityIdentifier("studio2-versions")
    }

    @ViewBuilder
    private var content: some View {
        switch store.phase {
        case .loading:
            loading
        case .ready:
            if let version = store.selected { page(version) } else { loading }
        case .notOpen:
            unavailable(title: CheinCopy(zh: "版本", en: "Versions"), symbol: "clock", detail: CheinCopy(zh: "暂未开放", en: "Not open yet"),
                        action: CheinCopy(zh: "返回", en: "Back")) { leave() }
        case .signedOut:
            unavailable(title: CheinCopy(zh: "请先登录", en: "Sign in first"), symbol: "person.crop.circle", detail: nil,
                        action: CheinCopy(zh: "登录", en: "Sign in")) { route = L18Route("login") }
        case .empty:
            unavailable(title: CheinCopy(zh: "暂无版本", en: "No versions"), symbol: "square.stack", detail: nil,
                        action: CheinCopy(zh: "返回", en: "Back")) { leave() }
        case .failed:
            unavailable(title: CheinCopy(zh: "加载失败", en: "Couldn't load"), symbol: "exclamationmark.triangle", detail: nil,
                        action: CheinCopy(zh: "重试", en: "Try again")) { Task { await store.load() } }
        }
    }

    // MARK: page

    /// HTML `.sc`: 14 pt sides (CheinSpace.side), the hero 12 pt under the bar, the timeline 16 pt under the hero.
    private func page(_ version: Studio2VersionsVersion) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Studio2VersionsCover(version: version, badge: Studio2VersionsLogic.badge(version, in: store.list))
                    .animation(reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.38), value: version.id)
                timeline
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinFormMetrics.fieldGap)
            .padding(.bottom, CheinSpace.titleToContent)
        }
        .safeAreaInset(edge: .bottom) { bottom(version) }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { openResults(version) } label: {
                    Label(t("看试玩结果", "Results"), systemImage: "chart.bar")
                }
            }
        }
    }

    private var timeline: some View {
        let rows = store.ordered
        return VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, version in
                row(version, first: index == 0, last: index == rows.count - 1)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(t("版本，最新的在上面", "Versions, newest first"))
    }

    private func row(_ version: Studio2VersionsVersion, first: Bool, last: Bool) -> some View {
        let live = Studio2VersionsLogic.isLive(version, in: store.list)
        let selected = store.selected?.id == version.id
        let trail = trailText(version)
        return Button {
            store.selectedID = version.id
        } label: {
            Studio2VersionsTimelineRow(
                title: t("第 \(version.number) 版", "Version \(version.number)"),
                change: version.change,
                liveText: live ? t("上线中", "Live") : nil,
                trail: trail,
                selected: selected,
                first: first,
                last: last
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(rowLabel(version, live: live, trail: trail))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func rowLabel(_ version: Studio2VersionsVersion, live: Bool, trail: String) -> String {
        let head = t("第 \(version.number) 版", "Version \(version.number)")
        let state = live ? t("上线中", "live") : trail
        return [head, state, version.change].filter { !$0.isEmpty }.joined(separator: t("，", ", "))
    }

    private func trailText(_ version: Studio2VersionsVersion) -> String {
        if Studio2VersionsLogic.isLive(version, in: store.list) { return "" }
        switch version.status {
        case .returned:
            let count = Studio2VersionsLogic.noteCount(version)
            return count > 0 ? t("\(count) 处待修改", "\(count) to revise") : t("被退回", "Returned")
        case .inReview:
            return t("审核中", "In review")
        case .approved:
            return Studio2VersionsText.day(version.date, en: en)
        }
    }

    /// HTML `.btm` + `.kb`: one black capsule over a fade to the ground.
    private func bottom(_ version: Studio2VersionsVersion) -> some View {
        let action = Studio2VersionsLogic.action(for: version, in: store.list)
        return Studio2VersionsDock {
            Button(title(action)) {
                perform(action, version)
            }
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            .disabled(action == .waiting)
        }
    }

    private func title(_ action: Studio2VersionsLogic.Action) -> String {
        switch action {
        case .results: return t("看试玩结果", "See results")
        case .reviewNote: return t("看审核意见", "See review")
        case .restore(let number): return t("换回第 \(number) 版", "Restore version \(number)")
        case .waiting: return t("审核中", "In review")
        }
    }

    private func perform(_ action: Studio2VersionsLogic.Action, _ version: Studio2VersionsVersion) {
        switch action {
        case .results: openResults(version)
        case .reviewNote: noteTarget = Studio2VersionsTarget(id: version.id)
        case .restore: restoreTarget = Studio2VersionsTarget(id: version.id)
        case .waiting: break
        }
    }

    private func openResults(_ version: Studio2VersionsVersion) {
        // studio2-results counts versions by number; versionID is kept for the server.
        route = L18Route("studio2-results", params: ["draftID": store.draftID, "version": String(version.number), "versionID": version.id])
    }

    // MARK: other states

    private var loading: some View {
        ScrollView {
            Studio2VersionsSkeleton()
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinFormMetrics.fieldGap)
        }
        .scrollDisabled(true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t("正在读取版本", "Loading versions"))
    }

    /// HTML `.mid`: one title, at most one line, one action (`L18Cuv`, palette-aware).
    private func unavailable(title: CheinCopy, symbol: String, detail: CheinCopy?, action: CheinCopy, run: @escaping () -> Void) -> some View {
        ScrollView {
            L18Cuv(icon: symbol, title: title, detail: detail, button: action, action: run)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func leave() { l18Leave(popAction, dismiss) }

    /// Previews and CheinHost only: opens the screen in the state the review panel names.
    private func applyForcedState() {
        guard !forcedApplied, CheinData.samplesAllowed, store.phase == .ready else { return }
        forcedApplied = true
        switch state {
        case "older":
            store.selectedID = "v2"
        case "confirm":
            store.selectedID = "v2"
            restoreTarget = Studio2VersionsTarget(id: "v2")
        case "in-review":
            store.selectedID = "v4"
        case "returned", "note-plain", "note-moved", "appeal-withdrawn", "appeal-accepted", "appeal-refused":
            noteTarget = Studio2VersionsTarget(id: "v4")
        case "appeal", "appeal-sent":
            noteTarget = Studio2VersionsTarget(id: "v4", opensAppeal: true)
        default:
            break
        }
    }
}

/// A version to push or present.
struct Studio2VersionsTarget: Identifiable, Hashable {
    var id: String
    var opensAppeal = false
}

/// The large cover: the version's picture, its badge and its number. The picture fades when the selection changes.
/// HTML `.hero`: 292:262, 28 pt corner, scrim to the bottom, 32 pt heavy number and 13.5 pt change line 18 pt in,
/// `.bdg` 12.5 pt bold capsule 14 pt in (white for the live version, dark glass otherwise).
struct Studio2VersionsCover: View {
    var version: Studio2VersionsVersion
    var badge: Studio2VersionsLogic.Badge
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    private var en: Bool { lang == .en }
    private func t(_ zh: String, _ en: String) -> String { self.en ? en : zh }

    private var badgeText: String {
        switch badge {
        case .live: return t("上线中", "Live")
        case .notLive: return t("未上线", "Not live")
        case .older: return t("以前的版本", "Earlier version")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinFormMetrics.titleToSubtitle) {
            Color.clear
                .aspectRatio(292.0 / 262.0, contentMode: .fit)
                .overlay {
                    picture
                        .id(version.id)
                        .transition(.opacity)
                }
                .overlay {
                    if !typeSize.isAccessibilitySize {
                        // Scrim on the photo: the light side's primary fill (black), so the caption reads in primaryText.
                        LinearGradient(colors: [palette.primaryFill.opacity(0), palette.primaryFill.opacity(0.78)],
                                       startPoint: .center, endPoint: .bottom)
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    if !typeSize.isAccessibilitySize {
                        caption.foregroundStyle(palette.primaryText).padding(CheinSpace.side)
                    }
                }
                .overlay(alignment: .topLeading) {
                    Text(badgeText)
                        .font(.chein(.caption, weight: .bold))
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.vertical, CheinFormMetrics.helperGap)
                        .foregroundStyle(badge == .live ? palette.textPrimary : palette.primaryText)
                        .background(badge == .live ? palette.surface : palette.primaryFill.opacity(0.55), in: Capsule())
                        .padding(CheinSpace.bannerInset)
                }
                .clipShape(CheinRadius.continuous(CheinRadius.l))
            if typeSize.isAccessibilitySize {
                // At accessibility sizes the number and the change sit under the picture, so nothing is clipped.
                caption.foregroundStyle(palette.textPrimary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([t("第 \(version.number) 版", "Version \(version.number)"), badgeText, version.change].joined(separator: t("，", ", ")))
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var picture: some View {
        if let path = version.coverURL, !path.isEmpty {
            L18LivePicture(path: path)
        } else {
            Rectangle().fill(palette.systemFillStrong)
        }
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(t("第 \(version.number) 版", "Version \(version.number)"))
                .font(.chein(.largeTitle, weight: .heavy))
            Text(version.change)
                .font(.chein(.footnote))
                .opacity(0.85)
        }
    }
}

/// One timeline row (HTML `.tl button`): 30 pt rail with an 11 pt dot (ringed grey, filled black with a halo when live)
/// and a 1.5 pt joining line, 16 pt semibold number over the 12.5 pt change, and the trailing date / state or the black
/// 上线中 capsule. 62 pt minimum height. Drawing only; the caller owns the button and its accessibility.
struct Studio2VersionsTimelineRow: View {
    var title: String
    var change: String
    /// 上线中 when this is the live version (drawn as the black capsule); nil otherwise.
    var liveText: String?
    var trail: String
    var selected: Bool
    var first: Bool
    var last: Bool
    @Environment(\.cheinPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = CheinSpace.rowHeight
    @ScaledMetric(relativeTo: .body) private var rail: CGFloat = 30
    @ScaledMetric(relativeTo: .body) private var dot: CGFloat = 11

    private var live: Bool { liveText != nil }

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinFormMetrics.helperGap))
            : AnyLayout(HStackLayout(spacing: CheinRadius.xs))
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                Rectangle().fill(first ? Color.clear : palette.separator).frame(width: 1.5).frame(maxHeight: .infinity)
                Circle()
                    .fill(live ? palette.textPrimary : palette.ground)
                    .overlay(Circle().strokeBorder(live ? palette.textPrimary : palette.textTertiary.opacity(0.5), lineWidth: 2))
                    .frame(width: dot, height: dot)
                    .background(Circle().fill(live ? palette.systemFill : Color.clear).padding(-4))
                Rectangle().fill(last ? Color.clear : palette.separator).frame(width: 1.5).frame(maxHeight: .infinity)
            }
            // HTML: the dot 5 pt in from the rail's edge, the line through its centre.
            .frame(width: dot + CheinFormMetrics.buttonGap)
            .frame(width: rail, alignment: .leading)
            .accessibilityHidden(true)
            layout {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.chein(.body, weight: selected ? .bold : .semibold))
                        .foregroundStyle(palette.textPrimary)
                    Text(change)
                        .font(.chein(.caption))
                        .foregroundStyle(palette.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let liveText {
                    Text(liveText)
                        .font(.chein(.caption, weight: .semibold))
                        .padding(.horizontal, CheinFormMetrics.buttonGap)
                        .padding(.vertical, 3)
                        .foregroundStyle(palette.primaryText)
                        .background(palette.primaryFill, in: Capsule())
                } else if !trail.isEmpty {
                    Text(trail)
                        .font(.chein(.footnote))
                        .foregroundStyle(palette.textTertiary)
                }
            }
            .padding(.vertical, CheinRadius.xs)
        }
        .frame(minHeight: rowHeight)
        .contentShape(.rect)
    }
}

/// HTML `.btm`: the bottom action area, 14 pt sides, over a fade into the page fill (ground on the list, surface on
/// the review note).
struct Studio2VersionsDock<Content: View>: View {
    var onSurface = false
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinPalette) private var palette

    private var fill: Color { onSurface ? palette.surface : palette.ground }

    var body: some View {
        content()
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinFormMetrics.buttonGap)
            .padding(.bottom, CheinRadius.xs)
            .background {
                LinearGradient(colors: [fill.opacity(0), fill], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.34))
                    .ignoresSafeArea()
            }
    }
}

/// HTML `.vsk`: the 292:262 hero block and four 20 pt bars (60 / 80 / 70 / 75 % wide), 12 pt apart.
struct Studio2VersionsSkeleton: View {
    @Environment(\.cheinPalette) private var palette
    @ScaledMetric(relativeTo: .body) private var bar: CGFloat = 20

    private var fill: Color { palette.textPrimary.opacity(0.08) }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
            CheinRadius.continuous(CheinRadius.l)
                .fill(fill)
                .aspectRatio(292.0 / 262.0, contentMode: .fit)
            ForEach([0.6, 0.8, 0.7, 0.75] as [CGFloat], id: \.self) { share in
                Capsule()
                    .fill(fill)
                    .frame(height: bar)
                    .containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in
                        (width - 2 * CheinSpace.side) * share
                    }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 换回第 N 版？: says which version new groups will play and that groups already playing finish the one they started.
/// One reason must be chosen. Confirming waits for the server; the sheet stays open with a note if it fails.
/// HTML `.shx`: sheet header (20 pt bold title, 14.5 pt grey line), the reasons as 36 pt chips 8 pt apart, one black
/// capsule.
struct Studio2VersionsRestoreSheet: View {
    @ObservedObject var store: Studio2VersionsStore
    let versionID: String
    var restored: (Int) -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var reason: Studio2VersionsReason?
    /// The live version when the sheet opened. After a successful restore the store already has the new one,
    /// and the closing sheet must not read 「正在玩的队伍继续玩完第 2 版」 next to 「换回第 2 版」.
    @State private var liveAtOpen: Int?
    @State private var opened = false

    private var live: Int? { opened ? liveAtOpen : store.liveNumber }

    private var en: Bool { lang == .en }
    private func t(_ zh: String, _ en: String) -> String { self.en ? en : zh }
    private var number: Int { store.version(versionID)?.number ?? 0 }

    private var fact: String {
        if live != nil {
            return t("新队伍使用第 \(number) 版，进行中的队伍不受影响。",
                     "New groups use version \(number). Groups in progress are not affected.")
        }
        return t("新队伍使用第 \(number) 版。", "New groups use version \(number).")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Studio2SheetHeader(t("换回第 \(number) 版？", "Restore version \(number)?"), subtitle: fact)
                    Studio2VersionsChipFlow(spacing: CheinRadius.xs) {
                        ForEach(Studio2VersionsReason.allCases) { item in
                            Studio2VersionsChip(title: item.title(live: live, en: en), selected: reason == item) {
                                reason = item
                            }
                        }
                    }
                    .padding(.top, CheinFormMetrics.fieldGap)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(t("原因", "Reason"))
                    if store.restoreFailed {
                        CheinFieldFooter(error: t("未成功，请重试", "Failed. Try again"))
                            .padding(.top, CheinFormMetrics.helperGap)
                    }
                    Button {
                        confirm()
                    } label: {
                        HStack(spacing: CheinRadius.xs) {
                            if store.restoring { ProgressView() }
                            Text(t("换回", "Restore"))
                        }
                    }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                    .disabled(store.restoring || !Studio2VersionsLogic.canRestore(versionID, in: store.list, reason: reason))
                    .padding(.top, CheinSpace.cardGap)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.titleToContent)
                .padding(.bottom, CheinSpace.side)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(palette.surface.ignoresSafeArea())
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                Studio2VersionsCloseItem(en: en) { dismiss() }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear {
            guard !opened else { return }
            liveAtOpen = store.liveNumber
            opened = true
            store.clearRestoreError()
        }
        .interactiveDismissDisabled(store.restoring)
        .sensoryFeedback(.error, trigger: store.restoreFailed) { _, failed in failed }
        .studio2Sheet()
        .cheinMerchantSide()
    }

    private func confirm() {
        let chosen = reason
        let n = number
        Task {
            if await store.restore(versionID, reason: chosen) {
                dismiss()
                restored(n)
            }
        }
    }
}

/// HTML `.rsn button`: a 36 pt reason chip (grey, black when chosen), its hit area 4 pt taller on each side (44 pt).
struct Studio2VersionsChip: View {
    var title: String
    var selected: Bool
    var action: () -> Void
    @Environment(\.cheinPalette) private var palette
    @ScaledMetric(relativeTo: .subheadline) private var height: CGFloat = 36

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.subhead))
                .foregroundStyle(selected ? palette.primaryText : palette.textPrimary)
                .padding(.horizontal, CheinSpace.bannerInset)
                .frame(minHeight: height)
                .background(selected ? palette.primaryFill : palette.systemFill, in: Capsule())
                .padding(.vertical, (CheinHit.minimum - 36) / 2)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Wraps the reason chips onto as many lines as they need (HTML `.rsn{flex-wrap:wrap}`).
struct Studio2VersionsChipFlow: Layout {
    var spacing: CGFloat = CheinRadius.xs

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .greatestFiniteMagnitude
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        var widest: CGFloat = 0
        for view in subviews {
            let size = fitted(view, maxWidth: maxWidth)
            if x > 0, x + spacing + size.width > maxWidth {
                x = 0
                y += lineHeight
                lineHeight = 0
            }
            x += (x > 0 ? spacing : 0) + size.width
            widest = max(widest, x)
            lineHeight = max(lineHeight, size.height)
        }
        return CGSize(width: proposal.width ?? widest, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0
        for view in subviews {
            let size = fitted(view, maxWidth: bounds.width)
            if x > bounds.minX, x + spacing + size.width > bounds.maxX {
                x = bounds.minX
                y += lineHeight
                lineHeight = 0
            }
            if x > bounds.minX { x += spacing }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
            x += size.width
            lineHeight = max(lineHeight, size.height)
        }
    }

    /// A chip wider than the line (accessibility sizes) wraps its text inside the line width.
    private func fitted(_ view: LayoutSubview, maxWidth: CGFloat) -> CGSize {
        let ideal = view.sizeThatFits(.unspecified)
        guard ideal.width > maxWidth else { return ideal }
        return view.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
    }
}

/// The sheet's Close at the leading edge: the system ✕ on iOS 26, a labelled xmark before.
struct Studio2VersionsCloseItem: ToolbarContent {
    var en: Bool
    var run: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            if #available(iOS 26.0, macOS 26.0, *) {
                Button(role: .close) { run() }
            } else {
                Button { run() } label: {
                    Image(systemName: "xmark")
                }
                .accessibilityLabel(Text(en ? "Close" : "关闭"))
            }
        }
    }
}

enum Studio2VersionsText {
    /// 12月21日 / Dec 21.
    static func day(_ date: Date?, en: Bool) -> String {
        guard let date else { return "" }
        return date.formatted(.dateTime.month(.abbreviated).day().locale(Locale(identifier: en ? "en_US" : "zh_Hans_CN")))
    }
}
