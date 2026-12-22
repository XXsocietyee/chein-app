import CheinDesign
import CheinRoute
import SwiftUI

// studio2-results · 试玩结果和复测. The author sees how groups got through a story (one road down a card, its
// width at each chapter is the share of groups that passed it), picks one thing to change in a chapter, and
// later compares the version that carries the change with the one before it.
// HTML: proto/pages/studio2/zz-studio2-results.js · spec handoff/ui2-1222/r2-phones.html #rs.
// Params: `draftID`; `planID` for the comparison (state `compare`).

private func s2r(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }

#if canImport(UIKit)
import UIKit

// MARK: - Store

@MainActor
final class Studio2ResultsStore: ObservableObject {
    enum Phase: Equatable { case loading, closed, signedOut, unpublished, failed, ready }

    @Published var phase: Phase = .loading
    @Published var draft = Studio2Draft(id: "none")
    @Published var versions: [Int] = []
    @Published var version = 0
    @Published var weeks: [Int: Studio2ResultsWeek] = [:]
    @Published var empty: Set<Int> = []
    @Published var plans: [Studio2ResultsPlan] = []

    let draftID: String
    let state: String
    private var source: (any Studio2ResultsSource)?
    private var plansStore: Studio2ResultsPlanStore?

    init(draftID: String?, state: String, planID: String?, version: Int? = nil) {
        self.draftID = draftID ?? ""
        self.state = state
        self.planIDParam = planID
        self.requestedVersion = version
    }

    /// The version another page asked for (`params["version"]`, e.g. 看结果 on an old version in studio2-versions).
    let requestedVersion: Int?

    var chapterIDs: [String] { draft.chapters.map(\.id) }
    var week: Studio2ResultsWeek? { weeks[version] }
    /// Whether the selected version's week has been asked for (a nil week then means "no week yet").
    var weekKnown: Bool { weeks[version] != nil || empty.contains(version) }

    private func resolveSource() -> any Studio2ResultsSource {
        if let box = CheinData.resolve(Studio2ResultsSourceBox.self) { return box.source }
        #if DEBUG
        if CheinData.samplesAllowed {
            let comparison: Studio2ResultsSampleSource.Comparison = state == "compare-miss" ? .notReached : state == "compare-pending" ? .pending : .reached
            return Studio2ResultsSampleSource(comparison: comparison, published: state != "unpublished")
        }
        #endif
        return Studio2ResultsLiveSource()
    }

    func load() async {
        // Back from the editor or the place page: the page stays on screen and refreshes quietly.
        if phase == .ready {
            await refresh()
            return
        }
        phase = .loading
        let source = resolveSource()
        self.source = source
        #if DEBUG
        if source is Studio2ResultsSampleSource {
            // Review states that no sample read can produce.
            switch state {
            case "loading": return
            case "error": phase = .failed; return
            case "closed": phase = .closed; return
            default: break
            }
        }
        #endif
        do {
            let found = try await source.versions(draftID: draftID)
            guard let account = source.accountID else { phase = .signedOut; return }
            guard !found.isEmpty else { phase = .unpublished; return }
            draft = try readDraft(account: account, source: source)
            plansStore = try? Studio2ResultsPlanStore(accountID: account)
            plans = (try? plansStore?.plans(draftID: draftID)) ?? []
            #if DEBUG
            if let sample = source as? Studio2ResultsSampleSource, !plans.contains(where: { $0.id == "sample-plan" }) {
                plans.append(sample.plan())
            }
            #endif
            versions = Array(found.suffix(5)) // a segmented control holds five at most
            version = initialVersion()
            try await fetch(version)
            if let plan = plan {
                try await fetch(plan.observedVersion)
                try await fetch(plan.targetVersion)
            }
            phase = .ready
        } catch Studio2ResultsFailure.notOpenYet {
            phase = .closed
        } catch Studio2ResultsFailure.signedOut {
            phase = .signedOut
        } catch {
            phase = .failed
        }
    }

    /// Re-reads the draft, the plans and the published versions, keeping the selected version and what is on screen.
    /// A failed refresh leaves the page as it was.
    private func refresh() async {
        guard let source, let account = source.accountID else { return }
        if let found = try? await source.versions(draftID: draftID), !found.isEmpty {
            versions = Array(found.suffix(5))
            if !versions.contains(version) { version = versions.last ?? version }
        }
        if let fresh = try? readDraft(account: account, source: source) { draft = fresh }
        if let saved = try? plansStore?.plans(draftID: draftID) {
            #if DEBUG
            let keep = plans.filter { plan in plan.id == "sample-plan" && !saved.contains(where: { $0.id == plan.id }) }
            plans = saved + keep
            #else
            plans = saved
            #endif
        }
        try? await fetch(version)
    }

    private func readDraft(account: String, source: any Studio2ResultsSource) throws -> Studio2Draft {
        #if DEBUG
        if source is Studio2ResultsSampleSource { return Studio2ResultsSampleSource.draft }
        #endif
        guard let found = try Studio2DraftStore(accountID: account).load(draftID) else { throw Studio2ResultsFailure.unavailable }
        return found
    }

    private func initialVersion() -> Int {
        let isSample: Bool = {
            #if DEBUG
            return self.source is Studio2ResultsSampleSource
            #else
            return false
            #endif
        }()
        let wanted: Int? = state == "v1" ? 1 : state == "v3" ? 3 : (isSample ? 2 : nil)
        if let requestedVersion, versions.contains(requestedVersion) { return requestedVersion }
        if let wanted, versions.contains(wanted) { return wanted }
        return versions.last ?? 0
    }

    private func fetch(_ v: Int) async throws {
        guard let source, weeks[v] == nil, !empty.contains(v) else { return }
        if let found = try await source.week(draftID: draftID, version: v) { weeks[v] = found } else { empty.insert(v) }
    }

    /// Switches the version; the road morphs when the week arrives.
    func select(_ v: Int) {
        version = v
        Task {
            do { try await fetch(v) } catch { phase = .failed }
        }
    }

    // MARK: re-test plans

    var plan: Studio2ResultsPlan? {
        guard let id = planIDParam else { return nil }
        return plans.first(where: { $0.id == id })
    }

    let planIDParam: String?

    func plansFinishing(in v: Int) -> [Studio2ResultsPlan] {
        plans.filter { $0.targetVersion == v && !$0.resolved }
    }

    /// Records what the author chose to change; returns nil when it could not be kept.
    func startPlan(chapterIndex i: Int, change: Studio2ResultsChange) -> Studio2ResultsPlan? {
        guard draft.chapters.indices.contains(i) else { return nil }
        let chapter = draft.chapters[i]
        let seen = Studio2Results.passed(week, chapterID: chapter.id)
        let plan = Studio2ResultsPlan(chapterID: chapter.id, observedVersion: version, observed: seen, change: change,
                                      beforeText: change.text(in: chapter, en: false),
                                      beforeCover: change == .game ? Studio2ResultsChange.gameRef(in: chapter)?.cover : nil,
                                      targetVersion: (versions.max() ?? version) + 1, goal: seen.nextUp)
        do {
            guard let plansStore else { throw Studio2ResultsFailure.unavailable }
            try plansStore.save(plan, draftID: draftID)
            plans.append(plan)
            return plan
        } catch {
            return nil
        }
    }

    func resolve(_ plan: Studio2ResultsPlan) -> Bool {
        var done = plan
        done.resolved = true
        if done.afterText == nil { done.afterText = afterText(plan) }
        if done.change == .game, done.afterCover == nil { done.afterCover = afterCover(plan) }
        do {
            guard let plansStore else { throw Studio2ResultsFailure.unavailable }
            try plansStore.save(done, draftID: draftID)
            if let i = plans.firstIndex(where: { $0.id == plan.id }) { plans[i] = done }
            return true
        } catch {
            return false
        }
    }

    func chapterIndex(_ id: String) -> Int? { draft.chapters.firstIndex(where: { $0.id == id }) }

    /// 玩法 only: the picture of the template the chapter uses now.
    func afterCover(_ plan: Studio2ResultsPlan) -> String? {
        guard plan.change == .game else { return nil }
        return plan.afterCover ?? Studio2ResultsChange.gameRef(in: draft.chapters.first(where: { $0.id == plan.chapterID }))?.cover
    }

    func afterText(_ plan: Studio2ResultsPlan) -> String {
        plan.afterText ?? plan.change.text(in: draft.chapters.first(where: { $0.id == plan.chapterID }), en: false)
    }

    func title(_ i: Int, en: Bool) -> String {
        guard draft.chapters.indices.contains(i) else { return "" }
        let t = draft.chapters[i].title
        return t.isEmpty ? (en ? "Chapter \(i + 1)" : "第 \(i + 1) 章") : t
    }
}

// MARK: - Page

struct Studio2ResultsScreen: View {
    var state: String
    var params: [String: String]

    @StateObject private var store: Studio2ResultsStore
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @Environment(\.l18HasSystemBack) private var hasSystemBack
    @State private var pushed: L18Route?
    @State private var sheet: Studio2ResultsSheetItem?
    @State private var afterSheet: L18Route?

    init(state: String, params: [String: String] = [:]) {
        self.state = state
        self.params = params
        _store = StateObject(wrappedValue: Studio2ResultsStore(draftID: params["draftID"] ?? Self.defaultDraftID, state: state,
                                                               planID: params["planID"] ?? Self.defaultPlanID(state),
                                                               version: params["version"].flatMap { Int($0) }))
    }

    private static var defaultDraftID: String? {
        #if DEBUG
        return Studio2ResultsSampleSource.draftID
        #else
        return nil
        #endif
    }

    private static func defaultPlanID(_ state: String) -> String? {
        #if DEBUG
        return state.hasPrefix("compare") ? "sample-plan" : nil
        #else
        return nil
        #endif
    }

    private var en: Bool { lang == .en }
    private var isCompare: Bool { state.hasPrefix("compare") }

    var body: some View {
        content
            // The state views sit at the top like the HTML `.er` block; the ground fills the page behind them.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .navigationTitle(isCompare ? s2r("版本对比", "Compare versions").text(lang) : s2r("试玩结果", "Results").text(lang))
            .l18TitleMode(large: false)
            .toolbar { toolbar }
            .sheet(item: $sheet, onDismiss: {
                // One sheet at a time: the editor opens only after the sheet has gone.
                if let next = afterSheet { afterSheet = nil; pushed = next }
            }) { item in
                Studio2ResultsChapterSheet(index: item.index) { change in
                    // The editor opens only once the re-test plan is saved; otherwise the sheet says so and stays.
                    guard store.startPlan(chapterIndex: item.index, change: change) != nil else { return false }
                    afterSheet = editorRoute(chapterIndex: item.index, change: change)
                    sheet = nil
                    return true
                }
                .environmentObject(store)
                .environment(\.cheinLang, lang)
            }
            .l18Push($pushed)
            .task {
                await store.load()
                if state == "sheet", store.phase == .ready, store.draft.chapters.count > 2 { sheet = Studio2ResultsSheetItem(index: 2) }
            }
            // Author pages are light, like 发布主题: palette ground, white cards, black primary capsule.
            .studio2AuthorSide()
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        if !hasSystemBack {
            ToolbarItem(placement: .cancellationAction) {
                if #available(iOS 26.0, *) {
                    Button(role: .close) { l18Leave(popAction, dismiss) }
                } else {
                    Button(s2r("关闭", "Close").text(lang)) { l18Leave(popAction, dismiss) }
                }
            }
        }
        if !isCompare, store.phase == .ready, store.versions.count > 1 {
            ToolbarItem(placement: .principal) {
                CheinSegmentedChoice(s2r("版本", "Version").text(lang),
                                     selection: Binding(get: { store.version }, set: { store.select($0) }),
                                     options: store.versions.map { ($0, Studio2Results.versionLabel($0, count: store.versions.count, en: en)) })
                    .fixedSize()
            }
        }
    }

    /// 故事 opens the chapter's text, 玩法 the chapter with the template picker, 地点 the place page.
    private func editorRoute(chapterIndex i: Int, change: Studio2ResultsChange) -> L18Route {
        var p = ["draftID": store.draftID]
        if store.draft.chapters.indices.contains(i) { p["chapterID"] = store.draft.chapters[i].id }
        switch change {
        case .place:
            return L18Route("studio2-place", params: p)
        case .story, .game:
            p["focus"] = change.rawValue
            return L18Route("studio2-editor", params: p)
        }
    }

    @ViewBuilder private var content: some View {
        switch store.phase {
        case .loading:
            Studio2ResultsSkeleton()
        case .closed:
            L18Cuv(icon: "chart.bar.doc.horizontal", title: s2r("试玩结果暂未开放", "Results not available yet"))
        case .signedOut:
            L18Cuv(icon: "person.crop.circle", title: s2r("登录后查看", "Sign in to view"), button: s2r("登录", "Sign in")) {
                pushed = L18Route("login")
            }
        case .unpublished:
            L18Cuv(icon: "doc.badge.clock", title: s2r("暂无上线版本", "No live version"))
        case .failed:
            L18Cuv.error(s2r("加载失败", "Couldn’t load"), icon: "exclamationmark.triangle", detail: nil, button: s2r("重试", "Try again")) {
                Task { await store.load() }
            }
        case .ready:
            if isCompare {
                if let plan = store.plan {
                    Studio2ResultsCompareView(plan: plan) { pushed = editorRoute(chapterIndex: store.chapterIndex(plan.chapterID) ?? 0, change: plan.change) }
                        .environmentObject(store)
                } else {
                    L18Cuv(icon: "questionmark.circle", title: s2r("未找到复测", "Re-test not found"))
                }
            } else {
                Studio2ResultsBoard(open: { sheet = Studio2ResultsSheetItem(index: $0) },
                                    compare: { plan in pushed = L18Route("studio2-results", state: "compare", params: ["draftID": store.draftID, "planID": plan.id]) })
                    .environmentObject(store)
            }
        }
    }
}

struct Studio2ResultsSheetItem: Identifiable {
    let index: Int
    var id: Int { index }
}

// MARK: - Results board

private struct Studio2ResultsBoard: View {
    @EnvironmentObject private var store: Studio2ResultsStore
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    var open: (Int) -> Void
    var compare: (Studio2ResultsPlan) -> Void

    private var en: Bool { lang == .en }

    var body: some View {
        let ids = store.chapterIDs
        let headline = Studio2Results.headline(store.week, chapterIDs: ids)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // `.H`: 33 pt / 800, 16 pt above, 4 pt in from the card edge.
                Text(Studio2Results.headlineText(headline, count: ids.count, en: en))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, 4)
                    .padding(.top, CheinSpace.cardGap)
                if let week = store.week {
                    // `.S`: 13.5 pt grey, 4 pt under the title.
                    Text(Studio2Results.subline(week, en: en))
                        .font(.chein(.footnote))
                        .monospacedDigit()
                        .foregroundStyle(palette.textSecondary)
                        .padding(.horizontal, 4)
                        .padding(.top, 4)
                }
                Studio2ResultsCard(headline: headline, open: open)
                    .padding(.top, CheinSpace.cardGap)
                ForEach(store.plansFinishing(in: store.version)) { plan in
                    let i = store.chapterIndex(plan.chapterID) ?? 0
                    // `.pl`: one white card row, 15 pt / 600, chevron in ink3, 10 pt under the card.
                    Studio2Card {
                        Button { compare(plan) } label: {
                            HStack(spacing: CheinFormMetrics.fieldGap) {
                                Text(en ? "Ch. \(i + 1) · \(plan.change.word(en: true))" : "第 \(i + 1) 章 · \(plan.change.word(en: false))")
                                    .font(.chein(.subhead, weight: .semibold))
                                    .foregroundStyle(palette.textPrimary)
                                Spacer(minLength: CheinRadius.xs)
                                Image(systemName: "chevron.forward")
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(palette.textTertiary)
                                    .accessibilityHidden(true)
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.vertical, CheinRadius.s)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(Studio2RowPress())
                    }
                    .padding(.top, CheinFormMetrics.buttonGap)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }
}

/// The card: start row, one row per chapter, finish row, with the road behind them.
private struct Studio2ResultsCard: View {
    @EnvironmentObject private var store: Studio2ResultsStore
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinPalette) private var palette
    // `.crd`: 92 pt road column, 94 pt chapter rows, 52 pt start/finish rows, 26 pt numbered dot.
    @ScaledMetric(relativeTo: .body) private var column: CGFloat = 92
    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 94
    @ScaledMetric(relativeTo: .body) private var edgeHeight: CGFloat = CheinSpace.cta
    @ScaledMetric(relativeTo: .caption) private var dot: CGFloat = 26
    @State private var mids: [Int: CGFloat] = [:]
    @State private var height: CGFloat = 0
    var headline: Studio2ResultsHeadline
    var open: (Int) -> Void

    private static let space = "studio2-results.card"
    private var en: Bool { lang == .en }
    private var stacked: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        let ids = store.chapterIDs
        let lows = Studio2Results.lows(headline)
        Studio2Card {
            rows(ids: ids, lows: lows)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                .background(alignment: .leading) { road(count: ids.count) }
                .coordinateSpace(.named(Self.space))
        }
    }

    private func rows(ids: [String], lows: Set<Int>) -> some View {
        VStack(spacing: 0) {
            edgeRow(key: -1, label: s2r("开局", "Started").text(lang),
                    value: Studio2Results.started(store.week).text(en: en), pending: Studio2Results.started(store.week).isPending)
            ForEach(Array(ids.enumerated()), id: \.element) { i, id in
                chapterRow(i, share: Studio2Results.passed(store.week, chapterID: id), low: lows.contains(i))
            }
            let done = Studio2Results.finished(store.week)
            edgeRow(key: ids.count, label: s2r("走完", "Finished").text(lang), value: done.word(en: en), pending: !done.isReadable)
        }
    }

    private func road(count: Int) -> some View {
        let keys = [-1] + Array(0..<count) + [count]
        let stops = keys.compactMap { mids[$0] } + [height]
        let widths = Studio2Results.roadWidths(store.week, chapterIDs: store.chapterIDs)
        return ZStack {
            Studio2ResultsDottedLine()
                .stroke(palette.systemFillStrong, style: StrokeStyle(lineWidth: 2, dash: [3, 5]))
            Studio2ResultsRoadShape(widths: Studio2ResultsWidths(widths), stops: stops.count == keys.count + 1 ? stops : [])
                .fill(palette.textPrimary)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.5), value: Studio2ResultsWidths(widths))
        }
        .frame(width: column)
        .frame(maxHeight: .infinity)
        .accessibilityHidden(true)
    }

    private func track(_ key: Int) -> some View {
        Color.clear
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.space)).midY } action: { mids[key] = $0 }
    }

    private func edgeRow(key: Int, label: String, value: String, pending: Bool) -> some View {
        HStack(spacing: CheinRadius.xs) {
            Text(label)
                .font(.chein(.footnote))
                .foregroundStyle(palette.textSecondary)
            Spacer(minLength: CheinRadius.xs)
            Text(value)
                .font(.chein(.footnote, weight: pending ? .regular : .semibold))
                .monospacedDigit()
                .foregroundStyle(pending ? palette.textTertiary : palette.textPrimary)
        }
        .padding(.leading, column)
        .padding(.trailing, CheinSpace.side)
        .padding(.vertical, CheinRadius.xs)
        .frame(maxWidth: .infinity, minHeight: edgeHeight)
        .background { track(key) }
        .accessibilityElement(children: .combine)
    }

    private func chapterRow(_ i: Int, share: Studio2ResultsShare, low: Bool) -> some View {
        let name = store.title(i, en: en)
        let word = share.word(en: en)
        return Button { open(i) } label: {
            HStack(spacing: 0) {
                Text("\(i + 1)")
                    .font(.chein(.caption, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(palette.textPrimary)
                    .frame(width: dot, height: dot)
                    .background(Circle().fill(palette.surface))
                    .overlay(Circle().strokeBorder(palette.textPrimary, lineWidth: 1.5))
                    .frame(width: column)
                if stacked {
                    VStack(alignment: .leading, spacing: 4) {
                        nameText(name, low: low)
                        wordText(word, share: share, low: low)
                    }
                    Spacer(minLength: 0)
                } else {
                    nameText(name, low: low)
                    Spacer(minLength: CheinRadius.xs)
                    wordText(word, share: share, low: low)
                }
            }
            .padding(.trailing, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(Studio2RowPress())
        .background { track(i) }
        .accessibilityLabel(en ? "Chapter \(i + 1), \(name)" : "第 \(i + 1) 章，\(name)")
        .accessibilityValue(share.isReadable ? (en ? "\(word) of groups passed" : "\(word)队伍走过") : word)
        .accessibilityHint(s2r("选择修改项", "Choose what to change").text(lang))
    }

    private func nameText(_ name: String, low: Bool) -> some View {
        Text(name)
            .font(.chein(.body, weight: low ? .bold : .semibold))
            .foregroundStyle(palette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .multilineTextAlignment(.leading)
    }

    private func wordText(_ word: String, share: Studio2ResultsShare, low: Bool) -> some View {
        Text(word)
            .font(low ? .chein(.title3, weight: .bold) : .chein(.subhead, weight: share.isReadable ? .semibold : .regular))
            .foregroundStyle(low ? palette.textPrimary : share.isReadable ? palette.textSecondary : palette.textTertiary)
            .contentTransition(.opacity)
    }
}

private struct Studio2ResultsSkeleton: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        // `.studio2-results-sk`: title bar, date bar, then the tall card, 10 pt apart.
        VStack(alignment: .leading, spacing: CheinFormMetrics.buttonGap) {
            Text("卡在第 3 章").font(.chein(.largeTitle, weight: .bold))
            Text("12月7日–13日").font(.chein(.footnote))
            Studio2Card(padded: true) {
                VStack(alignment: .leading, spacing: 36) {
                    ForEach(0..<5, id: \.self) { _ in Text("靠窗的位子 · 一半左右").font(.chein(.body)) }
                }
                .padding(.vertical, CheinRadius.xs)
            }
        }
        .foregroundStyle(palette.textPrimary)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.cardGap)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .redacted(reason: .placeholder)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(s2r("加载中", "Loading").text(lang))
    }
}

// MARK: - Three-step meter

struct Studio2ResultsMeter: View {
    var share: Studio2ResultsShare
    var muted = false
    /// `.vs .mt3` in the comparison is 14 pt tall; the sheet's `.mt3` is 8 pt.
    var tall = false
    @Environment(\.cheinPalette) private var palette
    @ScaledMetric(relativeTo: .caption) private var thin: CGFloat = 8
    @ScaledMetric(relativeTo: .caption) private var thick: CGFloat = 14

    private var thickness: CGFloat { tall ? thick : thin }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { i in
                UnevenRoundedRectangle(topLeadingRadius: i == 0 ? thickness / 2 : 0, bottomLeadingRadius: i == 0 ? thickness / 2 : 0,
                                       bottomTrailingRadius: i == 2 ? thickness / 2 : 0, topTrailingRadius: i == 2 ? thickness / 2 : 0,
                                       style: .continuous)
                    .fill(i < share.steps ? (muted ? palette.textTertiary : palette.textPrimary) : palette.systemFill)
                    .frame(height: thickness)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Chapter sheet

private struct Studio2ResultsChapterSheet: View {
    @EnvironmentObject private var store: Studio2ResultsStore
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinPalette) private var palette
    @ScaledMetric(relativeTo: .subheadline) private var meterWidth: CGFloat = 60
    @State private var choice: Studio2ResultsChange?
    var index: Int
    /// Saves the plan and opens the editor; false when the plan could not be saved.
    var go: (Studio2ResultsChange) -> Bool
    @State private var failed = 0

    private var en: Bool { lang == .en }

    var body: some View {
        let id = store.chapterIDs.indices.contains(index) ? store.chapterIDs[index] : ""
        let title = en ? "Ch. \(index + 1) · \(store.title(index, en: true))" : "第 \(index + 1) 章 · \(store.title(index, en: false))"
        CheinNavigationRoot {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // `.hx b`: 20 pt / 700 leading title; the close control stays in the toolbar.
                    Studio2SheetHeader(title)
                    VStack(spacing: 0) {
                        // A game nobody can get wrong (a sealed note, a coin flip) has no 答错过 row.
                        if let wrong = Studio2Results.wrong(store.week, chapterID: id) {
                            fact(s2r("答错", "Answered wrong").text(lang), wrong)
                            Studio2Hairline(inset: 0)
                        }
                        fact(s2r("停留超过 2 分钟", "Over 2 min").text(lang), Studio2Results.fact(store.week, chapterID: id, \.slow))
                    }
                    .padding(.top, CheinRadius.xs)
                    // Self-reported: only from groups that chose to say. Nobody saying is 没人说, not 没有 or 待积累.
                    Text(s2r("愿意告诉你的组里", "Among groups that told us").text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(palette.textSecondary)
                        .padding(.top, CheinRadius.s)
                    VStack(spacing: 0) {
                        fact(s2r("中途离开", "Left midway").text(lang), Studio2Results.fact(store.week, chapterID: id, \.left))
                        Studio2Hairline(inset: 0)
                        fact(s2r("查看第二条提示", "Opened 2nd hint").text(lang), Studio2Results.fact(store.week, chapterID: id, \.deepHint))
                    }
                    // `.lab`: 15 pt / 700, 16 pt above; the choice 10 pt under it.
                    Text(s2r("修改", "Change").text(lang))
                        .font(.chein(.subhead, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, CheinSpace.cardGap)
                    CheinSegmentedChoice(s2r("修改", "Change").text(lang), selection: $choice,
                                         options: Studio2ResultsChange.allCases.map { (Optional($0), $0.word(en: en)) })
                        .padding(.top, CheinFormMetrics.buttonGap)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.titleToContent)
                .padding(.bottom, CheinSpace.side)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: CheinRadius.xs) {
                    if failed > 0 {
                        Label(s2r("未成功，请重试", "Failed. Try again").text(lang), systemImage: "exclamationmark.circle")
                            .font(.chein(.footnote))
                            .foregroundStyle(palette.textSecondary)
                    }
                    Button(choice.map { en ? "Edit \($0.word(en: true).lowercased())" : "修改\($0.word(en: false))" } ?? s2r("修改", "Edit").text(lang)) {
                        if let choice, !go(choice) { failed += 1 }
                    }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                    .disabled(choice == nil)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.xs)
            }
            .sensoryFeedback(.error, trigger: failed)
            .onChange(of: failed) { _, _ in
                AccessibilityNotification.Announcement(s2r("未成功，请重试", "Failed. Try again").text(lang)).post()
            }
            // The title is drawn by `Studio2SheetHeader` (the HTML `.hx`); the bar keeps only the close control.
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if #available(iOS 26.0, *) {
                        Button(role: .close) { dismiss() }
                    } else {
                        Button(s2r("关闭", "Close").text(lang)) { dismiss() }
                    }
                }
            }
        }
        .cheinOwnsNavigation()
        .presentationDetents([.medium, .large])
        .studio2Sheet()
        .environment(\.colorScheme, .light)
        .preferredColorScheme(.light)
    }

    @ViewBuilder private func fact(_ label: String, _ share: Studio2ResultsShare) -> some View {
        let word = share.word(en: en)
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: CheinFormMetrics.helperGap) {
                    Text(label).font(.chein(.subhead)).foregroundStyle(palette.textPrimary)
                    HStack(spacing: CheinFormMetrics.buttonGap) {
                        Studio2ResultsMeter(share: share).frame(width: meterWidth)
                        factWord(word, share)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                // `.fc .r`: label, 60 pt meter, 66 pt word column, 10 pt gaps, 44 pt rows.
                HStack(spacing: CheinFormMetrics.buttonGap) {
                    Text(label).font(.chein(.subhead)).foregroundStyle(palette.textPrimary)
                    Spacer(minLength: CheinRadius.xs)
                    Studio2ResultsMeter(share: share).frame(width: meterWidth)
                    factWord(word, share).frame(minWidth: 66, alignment: .trailing)
                }
            }
        }
        .padding(.vertical, CheinFormMetrics.buttonGap)
        .frame(minHeight: CheinHit.minimum)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(word)
    }

    private func factWord(_ word: String, _ share: Studio2ResultsShare) -> some View {
        Text(word)
            .font(.chein(.footnote, weight: share.steps > 0 ? .semibold : .regular))
            .foregroundStyle(share.steps > 0 ? palette.textPrimary : palette.textTertiary)
    }
}

// MARK: - Before and after

/// A gameplay template's picture (the template is referred to, never edited here). Decorative: the name beside it
/// is what VoiceOver reads.
private struct Studio2ResultsCover: View {
    @Environment(\.cheinPalette) private var palette
    var url: String?
    var size: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
        Group {
            if let url, let link = URL(string: url) {
                AsyncImage(url: link) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        palette.systemFill
                    }
                }
            } else {
                Image(systemName: "dice")
                    .font(.chein(.body))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(palette.systemFill)
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .accessibilityHidden(true)
    }
}

private struct Studio2ResultsCompareView: View {
    @EnvironmentObject private var store: Studio2ResultsStore
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    @State private var settled = false
    @State private var settleFailed = 0
    @ScaledMetric(relativeTo: .body) private var coverSmall: CGFloat = 36
    @ScaledMetric(relativeTo: .title2) private var coverLarge: CGFloat = 56
    /// `.btm .kb.w`: the secondary capsule keeps 122 pt beside the primary one.
    @ScaledMetric(relativeTo: .body) private var againWidth: CGFloat = 122
    var plan: Studio2ResultsPlan
    var again: () -> Void

    private var en: Bool { lang == .en }

    var body: some View {
        let before = Studio2Results.passed(store.weeks[plan.observedVersion], chapterID: plan.chapterID)
        let after = Studio2Results.passed(store.weeks[plan.targetVersion], chapterID: plan.chapterID)
        let verdict = Studio2Results.verdict(before: before, after: after, goal: plan.goal)
        let i = store.chapterIndex(plan.chapterID) ?? 0
        ScrollView {
            // `.dif`, `.vs` and `.tgt` stack 10 pt apart.
            VStack(alignment: .leading, spacing: CheinFormMetrics.buttonGap) {
                // `.H` + `.S`: 16 pt above the title, 16 pt under the grey line (10 of it is the stack gap).
                VStack(alignment: .leading, spacing: 4) {
                    Text(Studio2ResultsCompare.headline(verdict, before: before, after: after, chapter: i, en: en))
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text("\(store.title(i, en: en)) · \(plan.change.word(en: en))")
                        .font(.chein(.footnote))
                        .foregroundStyle(palette.textSecondary)
                }
                .padding(.horizontal, 4)
                .padding(.top, CheinSpace.cardGap)
                .padding(.bottom, CheinFormMetrics.helperGap)

                Studio2Card(padded: true) {
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        Text(plan.change.word(en: en))
                            .font(.chein(.caption))
                            .foregroundStyle(palette.textSecondary)
                        if !plan.beforeText.isEmpty {
                            HStack(spacing: CheinFormMetrics.buttonGap) {
                                if plan.change == .game { Studio2ResultsCover(url: plan.beforeCover, size: coverSmall).opacity(0.5) }
                                Text(plan.beforeText)
                                    .font(.chein(.body))
                                    .fontDesign(.serif)
                                    .strikethrough(true)
                                    .foregroundStyle(palette.textTertiary)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel((en ? "Before: " : "原来：") + plan.beforeText)
                        }
                        HStack(spacing: CheinFormMetrics.fieldGap) {
                            if plan.change == .game { Studio2ResultsCover(url: store.afterCover(plan), size: coverLarge) }
                            Text(store.afterText(plan))
                                .font(.chein(.title2, weight: .semibold))
                                .fontDesign(.serif)
                                .foregroundStyle(palette.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel((en ? "Now: " : "现在：") + store.afterText(plan))
                    }
                }

                // `.vs`: 8 pt above and below two 58 pt rows.
                Studio2Card {
                    VStack(spacing: 0) {
                        versionRow(plan.observedVersion, before, muted: true)
                        Studio2Hairline(inset: 0)
                        versionRow(plan.targetVersion, after, muted: false)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinRadius.xs)
                }

                target(verdict, after: after)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.titleToContent)
        }
        .safeAreaInset(edge: .bottom) {
            // `.btm`: 继续修改 (secondary, 122 pt) beside the one primary capsule, 8 pt apart.
            HStack(spacing: CheinRadius.xs) {
                Button(s2r("继续修改", "Edit again").text(lang)) { again() }
                    .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
                    .frame(maxWidth: verdict != .pending ? againWidth : .infinity)
                if verdict != .pending {
                    Button(settled || plan.resolved ? s2r("已采用", "In use").text(lang) : s2r("采用此版本", "Use this version").text(lang)) {
                        if store.resolve(plan) { settled = true } else { settleFailed += 1 }
                    }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                    .disabled(settled || plan.resolved)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.xs)
        }
        .sensoryFeedback(.success, trigger: settled) { _, now in now }
        .sensoryFeedback(.error, trigger: settleFailed)
        .onChange(of: settleFailed) { _, _ in
            AccessibilityNotification.Announcement(s2r("未成功，请重试", "Failed. Try again").text(lang)).post()
        }
    }

    private func versionRow(_ v: Int, _ share: Studio2ResultsShare, muted: Bool) -> some View {
        let word = share.word(en: en)
        // `.vs .r`: 56 pt label column, 14 pt meter, 78 pt word column, 12 pt gaps, 58 pt rows.
        return HStack(spacing: CheinFormMetrics.fieldGap) {
            Text(en ? "v\(v)" : "第 \(v) 版")
                .font(.chein(.subhead))
                .foregroundStyle(palette.textSecondary)
                .frame(minWidth: 56, alignment: .leading)
            Studio2ResultsMeter(share: share, muted: muted, tall: true)
            Text(word)
                .font(muted || !share.isReadable ? .chein(.body, weight: share.isReadable ? .semibold : .regular) : .chein(.title3, weight: .bold))
                .foregroundStyle(share.isReadable && !muted ? palette.textPrimary : palette.textTertiary)
                .frame(minWidth: 78, alignment: .trailing)
        }
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinSpace.fieldHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(en ? "Version \(v)" : "第 \(v) 版")
        .accessibilityValue(word)
    }

    @ViewBuilder private func target(_ verdict: Studio2ResultsVerdict, after: Studio2ResultsShare) -> some View {
        let goal = en ? "Goal: \(plan.goal.word(en: true).lowercased())" : "目标：\(plan.goal.word(en: false))"
        let reached = verdict == .reached
        let info: (title: String, symbol: String) = {
            switch verdict {
            case .reached: return (s2r("已达到目标", "Goal reached").text(lang), "checkmark.circle.fill")
            case .notReached: return (s2r("还没到目标", "Goal not reached yet").text(lang), "minus.circle")
            case .same: return (s2r("无明显差异", "No clear difference").text(lang), "equal.circle")
            case .pending:
                let v = after.isReadable ? plan.observedVersion : plan.targetVersion
                return (en ? "v\(v) pending" : "第 \(v) 版待积累", "clock")
            }
        }()
        // `.tgt`: black (reached) or white card, 14 / 18 pt padding, 12 pt gap; ink on the black fill is primaryText.
        let ink = reached ? palette.primaryText : palette.textPrimary
        HStack(spacing: CheinFormMetrics.fieldGap) {
            Image(systemName: info.symbol)
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(ink)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(info.title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(ink)
                Text(goal)
                    .font(.chein(.caption))
                    .foregroundStyle(reached ? palette.primaryText.opacity(0.75) : palette.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinFormMetrics.rowHeight)
        .background(reached ? palette.primaryFill : palette.surface, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("结果 · 第 2 版") {
    CheinNavigationRoot { Studio2ResultsScreen(state: "normal") }
}

#Preview("全部待积累") {
    CheinNavigationRoot { Studio2ResultsScreen(state: "v1") }
}

#Preview("章节面板") {
    CheinNavigationRoot { Studio2ResultsScreen(state: "sheet") }
}

#Preview("对比 · 到了") {
    CheinNavigationRoot { Studio2ResultsScreen(state: "compare") }
}

#Preview("对比 · 待积累") {
    CheinNavigationRoot { Studio2ResultsScreen(state: "compare-pending") }
}

#Preview("还没开放") {
    CheinNavigationRoot { Studio2ResultsScreen(state: "closed") }
}
#endif

#else

/// macOS builds of the package: the results page is an iPhone page.
struct Studio2ResultsScreen: View {
    var state: String
    var params: [String: String] = [:]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L18Cuv(icon: "iphone", title: s2r("试玩结果", "Results"))
    }
}
#endif

/// The comparison's headline, by verdict. Pure so it is tested with the verdict.
enum Studio2ResultsCompare {
    static func headline(_ verdict: Studio2ResultsVerdict, before: Studio2ResultsShare, after: Studio2ResultsShare, chapter i: Int, en: Bool) -> String {
        let n = i + 1
        switch verdict {
        case .reached: return en ? "Chapter \(n) got easier" : "第 \(n) 章好走了"
        case .same: return en ? "Chapter \(n): no clear difference" : "第 \(n) 章无明显差异"
        case .pending: return en ? "Chapter \(n) pending" : "第 \(n) 章待积累"
        case .notReached:
            if let a = after.rank, let b = before.rank, a < b { return en ? "Fewer groups passed chapter \(n)" : "第 \(n) 章通过减少" }
            return en ? "Chapter \(n) improved" : "第 \(n) 章有改善"
        }
    }
}
