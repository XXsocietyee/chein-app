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
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var route: L18Route?
    @State private var noteTarget: Studio2VersionsTarget?
    @State private var restoreTarget: Studio2VersionsTarget?
    @State private var forcedApplied = false
    @State private var restoredTick = 0
    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 62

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
            // Light page root (same as #670): the bars, status bar, menus, alerts and keyboard follow the page, not the dark app.
            .environment(\.colorScheme, .light)
            .cheinPageColorScheme(.light)
            .cheinRoleBoundary(fixed: .light)
            .preferredColorScheme(.light)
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
            unavailable(title: t("版本", "Versions"), symbol: "clock", detail: t("暂未开放", "Not open yet"),
                        action: t("返回", "Back")) { leave() }
        case .signedOut:
            unavailable(title: t("请先登录", "Sign in first"), symbol: "person.crop.circle", detail: nil,
                        action: t("登录", "Sign in")) { route = L18Route("login") }
        case .empty:
            unavailable(title: t("暂无版本", "No versions"), symbol: "square.stack", detail: nil,
                        action: t("返回", "Back")) { leave() }
        case .failed:
            unavailable(title: t("加载失败", "Couldn't load"), symbol: "exclamationmark.triangle", detail: nil,
                        action: t("重试", "Try again")) { Task { await store.load() } }
        }
    }

    // MARK: page

    private func page(_ version: Studio2VersionsVersion) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Studio2VersionsCover(version: version, badge: Studio2VersionsLogic.badge(version, in: store.list))
                    .animation(reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.38), value: version.id)
                timeline
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(.background.secondary)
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
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 8))
        return Button {
            store.selectedID = version.id
        } label: {
            HStack(spacing: 12) {
                VStack(spacing: 0) {
                    Rectangle().fill(first ? Color.clear : Color.secondary.opacity(0.35)).frame(width: 1.5).frame(maxHeight: .infinity)
                    Image(systemName: live ? "circle.fill" : "circle")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(live ? Color.primary : Color.secondary)
                    Rectangle().fill(last ? Color.clear : Color.secondary.opacity(0.35)).frame(width: 1.5).frame(maxHeight: .infinity)
                }
                .frame(width: 22)
                .accessibilityHidden(true)
                layout {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t("第 \(version.number) 版", "Version \(version.number)"))
                            .font(.body.weight(selected ? .bold : .semibold))
                            .foregroundStyle(.primary)
                        Text(version.change)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if live {
                        Text(t("上线中", "Live"))
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .foregroundStyle(.background)
                            .background(Color.primary, in: Capsule())
                    } else if !trail.isEmpty {
                        Text(trail)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 8)
            }
            .frame(minHeight: rowHeight)
            .contentShape(.rect)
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

    private func bottom(_ version: Studio2VersionsVersion) -> some View {
        let action = Studio2VersionsLogic.action(for: version, in: store.list)
        return Button {
            perform(action, version)
        } label: {
            Text(title(action))
        }
        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        .disabled(action == .waiting)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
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
            VStack(alignment: .leading, spacing: 16) {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(.quaternary)
                    .aspectRatio(292.0 / 262.0, contentMode: .fit)
                ForEach(0..<4, id: \.self) { _ in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: "第 0 版")
                        Text(verbatim: "第 0 章换了一处提示").font(.footnote)
                    }
                    .padding(.leading, 34)
                    .frame(minHeight: rowHeight)
                }
            }
            .padding(.horizontal, 16)
        }
        .redacted(reason: .placeholder)
        .background(.background.secondary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t("正在读取版本", "Loading versions"))
    }

    private func unavailable(title: String, symbol: String, detail: String?, action: String, run: @escaping () -> Void) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            if let detail { Text(detail) }
        } actions: {
            Button(action, action: run)
                .buttonStyle(.cheinPrimary)
        }
        .background(.background.secondary)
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
struct Studio2VersionsCover: View {
    var version: Studio2VersionsVersion
    var badge: Studio2VersionsLogic.Badge
    @Environment(\.cheinLang) private var lang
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
        VStack(alignment: .leading, spacing: 8) {
            Color.clear
                .aspectRatio(292.0 / 262.0, contentMode: .fit)
                .overlay {
                    picture
                        .id(version.id)
                        .transition(.opacity)
                }
                .overlay {
                    if !typeSize.isAccessibilitySize {
                        LinearGradient(colors: [.clear, .black.opacity(0.78)], startPoint: .center, endPoint: .bottom)
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    if !typeSize.isAccessibilitySize {
                        caption.foregroundStyle(.white).padding(18)
                    }
                }
                .overlay(alignment: .topLeading) {
                    Text(badgeText)
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .foregroundStyle(badge == .live ? Color.black : Color.white)
                        .background(badge == .live ? Color.white : Color.black.opacity(0.55), in: Capsule())
                        .padding(14)
                }
                .clipShape(.rect(cornerRadius: 28, style: .continuous))
            if typeSize.isAccessibilitySize {
                // At accessibility sizes the number and the change sit under the picture, so nothing is clipped.
                caption.foregroundStyle(.primary)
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
            Rectangle().fill(.quaternary)
        }
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(t("第 \(version.number) 版", "Version \(version.number)"))
                .font(.largeTitle.weight(.heavy))
            Text(version.change)
                .font(.subheadline)
                .opacity(0.85)
        }
    }
}

/// 换回第 N 版？: says which version new groups will play and that groups already playing finish the one they started.
/// One reason must be chosen. Confirming waits for the server; the sheet stays open with a note if it fails.
struct Studio2VersionsRestoreSheet: View {
    @ObservedObject var store: Studio2VersionsStore
    let versionID: String
    var restored: (Int) -> Void
    @Environment(\.cheinLang) private var lang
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
            Form {
                Section {
                    Text(fact)
                        .foregroundStyle(.secondary)
                }
                Section {
                    Picker(t("原因", "Reason"), selection: $reason) {
                        ForEach(Studio2VersionsReason.allCases) { item in
                            Text(item.title(live: live, en: en)).tag(Optional(item))
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text(t("原因", "Reason"))
                } footer: {
                    if store.restoreFailed {
                        Text(t("未成功，请重试", "Failed. Try again"))
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(.background.secondary)
            .navigationTitle(t("换回第 \(number) 版？", "Restore version \(number)?"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                Studio2VersionsCloseItem(en: en) { dismiss() }
                ToolbarItem(placement: .confirmationAction) {
                    if store.restoring {
                        ProgressView()
                    } else {
                        Button(t("换回", "Restore")) { confirm() }
                            .disabled(!Studio2VersionsLogic.canRestore(versionID, in: store.list, reason: reason))
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear {
            guard !opened else { return }
            liveAtOpen = store.liveNumber
            opened = true
            store.clearRestoreError()
        }
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(store.restoring)
        .sensoryFeedback(.error, trigger: store.restoreFailed) { _, failed in failed }
        .environment(\.colorScheme, .light)
        .preferredColorScheme(.light)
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
