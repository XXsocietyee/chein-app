import SwiftUI
import UIKit
import CoreMotion

// MARK: - Emergency help (紧急求助)

/// One-shot, foreground location for 「复制我的位置」. Taken only after the player taps that row;
/// never starts continuous updates; injected via `.environment(\.playEmergencyLocationProvider, …)`.
/// Nil ⇒ the copy row is hidden.
@MainActor protocol PlayEmergencyLocationProviding {
    /// WGS-84 coordinate (CoreLocation), or nil when it could not be taken.
    func currentCoordinate() async -> (latitude: Double, longitude: Double)?
}

private struct PlayEmergencyLocationProviderKey: EnvironmentKey { static let defaultValue: (any PlayEmergencyLocationProviding)? = nil }
extension EnvironmentValues {
    var playEmergencyLocationProvider: (any PlayEmergencyLocationProviding)? {
        get { self[PlayEmergencyLocationProviderKey.self] }
        set { self[PlayEmergencyLocationProviderKey.self] = newValue }
    }
}

/// Mini-program `pages/play/utils/play-sos.js` (T-37): 拨打 110 / 拨打 120 / 复制我的位置.
/// US market dials 911 only. Unknown market ⇒ no dial rows (copy row only, if available).
enum PlayEmergencyHelp {
    /// Where the phone is decides which number works, not where the account comes from or which market the build is for.
    /// The time zone follows the phone's place without a location permission. Anywhere else the player's own market is used.
    static func market(timeZone: String, playerMarket: RegionalMarket?) -> RegionalMarket? {
        if mainlandZones.contains(timeZone) { return .china }
        if unitedStatesZones.contains(timeZone) || unitedStatesZoneGroups.contains(where: timeZone.hasPrefix) { return .unitedStates }
        return playerMarket
    }
    private static let mainlandZones: Set<String> = [
        "Asia/Shanghai", "Asia/Urumqi", "Asia/Chongqing", "Asia/Chungking", "Asia/Harbin", "Asia/Kashgar", "PRC"
    ]
    private static let unitedStatesZones: Set<String> = [
        "America/New_York", "America/Detroit", "America/Chicago", "America/Menominee", "America/Denver", "America/Boise",
        "America/Phoenix", "America/Los_Angeles", "America/Anchorage", "America/Juneau", "America/Sitka",
        "America/Metlakatla", "America/Yakutat", "America/Nome", "America/Adak", "America/Puerto_Rico", "Pacific/Honolulu"
    ]
    private static let unitedStatesZoneGroups = ["US/", "America/Indiana/", "America/Kentucky/", "America/North_Dakota/"]

    static func numbers(for market: RegionalMarket?) -> [String] {
        switch market {
        case .china: return ["110", "120"]
        case .unitedStates: return ["911"]
        case nil: return []
        }
    }
    /// Same text as `locationText`: zh copy + map pin. China uses the Amap marker (WGS-84 flagged),
    /// elsewhere an Apple Maps pin. 0,0 or non-finite ⇒ nil.
    static func locationText(latitude: Double, longitude: Double, market: RegionalMarket?, locale: Locale) -> String? {
        guard latitude.isFinite, longitude.isFinite, !(latitude == 0 && longitude == 0) else { return nil }
        let lat = (latitude * 1e6).rounded() / 1e6, lng = (longitude * 1e6).rounded() / 1e6
        let link = market == .china
            ? "https://uri.amap.com/marker?position=\(lng),\(lat)&coordinate=wgs84"
            : "https://maps.apple.com/?ll=\(lat),\(lng)"
        let format = String(localized: LocalizedStringResource("mpd.sos.locationText %@ %@", locale: locale))
        return String(format: format, "\(lat)", "\(lng)") + " " + link
    }
}

/// `cy-option-sheet title="紧急求助"`, native: a short sheet of large rows. Dialing goes through the
/// system confirmation (`tel:`); the location is copied as plain text the player can paste anywhere.
@MainActor struct PlayEmergencyHelpSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    @Environment(\.playEmergencyLocationProvider) private var locationProvider
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var copying = false
    @State private var notice: LocalizedStringKey?
    private var market: RegionalMarket? {
        PlayEmergencyHelp.market(timeZone: TimeZone.current.identifier, playerMarket: RegionalLaunchConfiguration.storefrontMarket)
    }

    var body: some View {
        NavigationStack {
            List {
                if PlayEmergencyHelp.numbers(for: market).isEmpty && locationProvider == nil {
                    CYEmptyState(systemImage: "phone", verbatimTitle: locale.pick("请拨打当地急救电话", "Call your local emergency number"))
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("play.sos.none")
                }
                Section {
                    ForEach(PlayEmergencyHelp.numbers(for: market), id: \.self) { number in
                        Button {
                            CYHaptic.primaryPress()
                            if let url = URL(string: "tel:" + number) { openURL(url) }
                            dismiss()
                        } label: {
                            Label { Text("mpd.sos.call \(number)") } icon: { Image(systemName: "phone.fill") }
                                .cyText(.bodyMedium).foregroundStyle(CYColor.dangerText)
                                .frame(minHeight: CYSpacing.minTouchTarget)
                        }
                        .accessibilityIdentifier("play.sos.call.\(number)")
                    }
                    if locationProvider != nil {
                        Button { Task { await copyLocation() } } label: {
                            HStack {
                                Label {
                                    Text("mpd.sos.copyLocation")
                                        .cyShimmer(active: copying)
                                } icon: {
                                    Image(systemName: notice == "mpd.sos.copied" ? "checkmark.circle.fill" : "location.fill")
                                        .cyIconSwap(value: notice == "mpd.sos.copied")
                                        .cySuccessBounce(trigger: notice == "mpd.sos.copied")
                                }
                                .cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
                                Spacer()
                                if copying {
                                    ProgressView()
                                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                                }
                            }
                            .frame(minHeight: CYSpacing.minTouchTarget)
                            .cyMotion(.smooth, value: copying)
                        }
                        .disabled(copying)
                        .accessibilityIdentifier("play.sos.copyLocation")
                    }
                } footer: {
                    Group {
                        if let notice {
                            Text(notice).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                                .cyTextSwap(value: notice == "mpd.sos.copied")
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                                .accessibilityIdentifier("play.sos.notice")
                        } else if locationProvider != nil {
                            Text("mpd.sos.footer").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                    }
                    .cyMotion(.smooth, value: notice != nil)
                }
            }
            .navigationTitle(Text("mpd.sos.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("action.cancel") { dismiss() } }
            }
        }
        .cySheet(detents: [.medium])
        .cyLookSheetSurface()
        .cyHaptic(.success, trigger: notice == "mpd.sos.copied", where: CYHapticTransition.turnedOn)
        .accessibilityIdentifier("play.sos.sheet")
    }

    private func copyLocation() async {
        guard let locationProvider, !copying else { return }
        copying = true; defer { copying = false }
        guard let coordinate = await locationProvider.currentCoordinate(),
              let text = PlayEmergencyHelp.locationText(latitude: coordinate.latitude, longitude: coordinate.longitude, market: market, locale: locale) else {
            notice = "mpd.sos.noLocation"; return
        }
        LocalPasteboard.copy(text)
        notice = "mpd.sos.copied"
    }
}

// MARK: - Chapter picker (切换章节)

/// Per-chapter facts for the 章节选择 sheet (mini-program `chpick`): completed / locked / open, node count.
struct PlayChapterPickRow: Identifiable, Equatable {
    enum State: String { case open, completed, locked }
    let id: Int
    let title: String?
    let nodeCount: Int
    let state: State
    /// G8 tools_popups #30 (MP index.wxml:640-648 `imgArr[0]`, `totalMileage`): the chapter cover and its distance.
    var cover: String? = nil
    var mileage: Double? = nil
    /// G8 tools_popups #31 (MP `chapterPick.states[i] === 'visit'`): a free-exploration story chapter that opens on a visit.
    var awaitsVisit = false

    static func rows(_ snapshot: PlaySnapshot) -> [PlayChapterPickRow] {
        let storyGate = snapshot.result.mode == 2 && !FreeExplorationStoryFacts(snapshot: snapshot).isPerkOnly
        return snapshot.result.chapters.map { chapter in
            let nodes = snapshot.visibleNodes.filter { $0.chapterID == chapter.id }
            let state: State = !nodes.isEmpty && nodes.allSatisfy(snapshot.isLocked) ? .locked
                : (!nodes.isEmpty && nodes.allSatisfy(snapshot.isDone) ? .completed : .open)
            let mileage = chapter.totalMileage.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
            return .init(id: chapter.id, title: chapter.name, nodeCount: nodes.count, state: state,
                         cover: chapter.images.first, mileage: mileage,
                         awaitsVisit: storyGate && chapter.chapterLocked == true && state != .completed)
        }
    }

    /// MP `item.meta`: 第 N 章, empty when the title itself is that placeholder (no chapter name).
    var hasMeta: Bool { !(title?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) }
}

/// Mini-program `.chpick`: a list of chapters, the current one checked, completed ones marked
/// 「已完成 · N 处地点」, locked ones dimmed and not selectable. Still reachable after the run is
/// complete (f-play V3-08: 走完后回看换章). Picking narrows the place list to that chapter.
@MainActor struct PlayChapterPickerSheet: View {
    let rows: [PlayChapterPickRow]
    let current: Int?
    let onPick: (Int?) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            List {
                // MP `.chpick` (play-stage-pops.js `_chapterPickActs`): one row per chapter, no 全部 row.
                Section {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, item in
                        Button {
                            CYHaptic.select()
                            onPick(item.id); dismiss()
                        } label: {
                            row(title: item.title.map { Text(verbatim: $0) } ?? Text("mpd.chapters.number \(index + 1)"),
                                subtitle: subtitle(item), selected: current == item.id, locked: item.state == .locked || item.awaitsVisit,
                                meta: item.hasMeta ? Text("mpd.chapters.number \(index + 1)") : nil, cover: item.cover)
                        }
                        .disabled(item.state == .locked)
                        .accessibilityValue(Text(LocalizedStringKey("mpd.chapters.state." + (item.awaitsVisit ? PlayChapterPickRow.State.locked : item.state).rawValue)))
                        .accessibilityIdentifier("play.chapterPick.\(item.id)")
                    }
                }
            }
            .navigationTitle(Text("mpd.chapters.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("action.cancel") { dismiss() } } }
        }
        .cySheet()
        .cyLookSheetSurface()
    }

    private func subtitle(_ item: PlayChapterPickRow) -> Text {
        // MP index.wxml:647-649: 已完成 · N 处地点 · {km}km; a visit chapter reads 到访后解锁.
        if item.awaitsVisit { return Text("playFree.story.locked") }
        let base: Text
        switch item.state {
        case .completed: base = Text("mpd.chapters.completedSub \(item.nodeCount)")
        case .locked: base = Text("mpd.chapters.lockedSub \(item.nodeCount)")
        case .open: base = Text("mpd.chapters.openSub \(item.nodeCount)")
        }
        guard let km = item.mileage, let distance = LocaleDisplay.distance(kilometers: km, locale: locale) else { return base }
        return base + Text(verbatim: " · " + distance)
    }

    private func row(title: Text, subtitle: Text, selected: Bool, locked: Bool = false, meta: Text? = nil, cover: String? = nil) -> some View {
        HStack(spacing: CYSpacing.md) {
            chapterThumb(cover: cover, locked: locked)
            VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                if let meta { meta.cyText(.meta).foregroundStyle(CYColor.textTertiary) }
                title.cyText(.bodyMedium).foregroundStyle(locked ? CYColor.textTertiary : CYColor.textPrimary)
                subtitle.cyText(.meta).foregroundStyle(CYColor.textTertiary).monospacedDigit()
            }
            Spacer(minLength: CYSpacing.sm)
            if selected {
                Image(systemName: "checkmark").font(CYTypography.label).foregroundStyle(CYColor.brand)
                    .cySuccessBounce(trigger: selected)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: CYSpacing.minTouchTarget)
        .contentShape(Rectangle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// MP `.chpick__cover`: the chapter's first image, else the flag icon; locked rows show the lock.
    @ViewBuilder private func chapterThumb(cover: String?, locked: Bool) -> some View {
        let url = cover.flatMap { QuestifyCardArtwork.safeURL(PlayStationImageResolver.secured($0)) }
        ZStack {
            RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous).fill(.fill.tertiary)
            if let url, !locked {
                CYAsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Image(systemName: "flag").foregroundStyle(CYColor.textSecondary)
                }
            } else {
                Image(systemName: locked ? "lock.fill" : "flag")
                    .foregroundStyle(locked ? CYColor.textTertiary : CYColor.textSecondary)
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(.rect(cornerRadius: CYRadius.md, style: .continuous))
        .accessibilityHidden(true)
    }
}

// MARK: - Tools menu

/// Mini-program 游玩工具层 (`sessionTools`): 切换章节 (free exploration, or city orientation with more
/// than one chapter) and 紧急求助 (hidden in preview). One toolbar menu so the glass controls stay at three.
@MainActor struct PlayToolsMenu: View {
    let showsChapters: Bool
    let showsEmergency: Bool
    let openChapters: () -> Void
    let openEmergency: () -> Void
    /// PLAY-3: MP 游玩工具 扫码到达 (`onScanArriveFromTools`, mode != 2). Opens the current stop, whose scan task
    /// owns the camera and the `api/play/checkin` write. nil hides the row (no single current stop).
    var openScanArrival: (() -> Void)? = nil
    /// PLAY-6a: MP 游玩工具 sheet (pages/play/index.wxml 游玩工具: 背景音乐 / 到站自动播放 / 减少动态效果). nil hides the row.
    var openPreferences: (() -> Void)? = nil
    /// r17-L16 §7 「遇到问题」: category + one sentence to play feedback and a consult ticket. nil hides the row.
    var openReportIssue: (() -> Void)? = nil
    /// c1-P1-9: MP 常驻「遇到问题」(`open-type=contact`). The app has no WeChat contact, so it opens the
    /// reviewed platform support contact (same source as 设置 › 客服与安全). nil hides the row.
    var openSupport: (() -> Void)? = nil
    var body: some View {
        if showsChapters || showsEmergency || openScanArrival != nil || openPreferences != nil || openReportIssue != nil || openSupport != nil {
            Menu {
                if let openScanArrival {
                    // G8 tools_popups #11 (MP index.wxml:448-452): the subtitle 到站后扫现场的码 is visible, as a menu subtitle.
                    Button(action: openScanArrival) {
                        Label {
                            Text("play.tools.scanArrive")
                            Text("play.tools.scanArrive.hint")
                        } icon: { Image(systemName: "qrcode.viewfinder") }
                    }
                        .accessibilityIdentifier("play.tools.scanArrive")
                }
                if showsChapters {
                    Button(action: openChapters) { Label("mpd.chapters.switch", systemImage: "book.pages") }
                        .accessibilityIdentifier("play.tools.chapters")
                }
                if let openPreferences {
                    Button(action: openPreferences) { Label("playTools.title", systemImage: "slider.horizontal.3") }
                        .accessibilityIdentifier("play.tools.preferences")
                }
                if let openReportIssue {
                    Button(action: openReportIssue) { Label("play.issue.entry", systemImage: "exclamationmark.bubble") }
                        .accessibilityIdentifier("play.tools.reportIssue")
                }
                if let openSupport {
                    Button(action: openSupport) { Label("play.tools.support", systemImage: "bubble.left.and.bubble.right") }
                        .accessibilityHint(Text("play.tools.support.hint"))
                        .accessibilityIdentifier("play.tools.support")
                }
                if showsEmergency {
                    Button(role: .destructive, action: openEmergency) { Label("mpd.sos.title", systemImage: "exclamationmark.triangle.fill") }
                        .accessibilityIdentifier("play.tools.sos")
                }
            } label: {
                Label("mpd.tools.title", systemImage: "ellipsis.circle")
            }
            .accessibilityIdentifier("play.tools")
        }
    }
}

// MARK: - 游玩工具 facts (G8 tools_popups)

/// Pure reads of what the run already loaded, for the 游玩工具 sheet rows. Nothing here reads the network.
enum PlayToolsFacts {
    /// MP index.wxml:420-426 伏笔: only the thoughts the server already sent (named ones).
    static func thoughts(_ raw: [PlayWireValue]) -> [PlayStoryThoughtItem] {
        raw.compactMap { item in
            guard let name = item["name"].text, !name.isEmpty else { return nil }
            return PlayStoryThoughtItem(id: item["key"].text ?? name, name: name, isDone: item["done"].bool == true,
                                        progress: item["progress"].tolerantInteger ?? 0, needed: item["need"].tolerantInteger ?? 0)
        }
    }

    /// MP index.js:5264 `hasTemplate`: an enabled advanced section, or a validation method that opens a node task (1/2/3/4/6).
    static func hasGameTemplate(_ node: PlayNode) -> Bool {
        if let method = node.validationMethod, [1, 2, 3, 4, 6].contains(method) { return true }
        guard var config = node.advancedConfig else { return false }
        if case .string(let encoded) = config {
            guard let decoded = try? JSONDecoder().decode(PlayJSONValue.self, from: Data(encoded.utf8)) else { return false }
            config = decoded
        }
        guard case .object(let sections) = config else { return false }
        return sections.contains { key, section in
            guard key != "schemaVersion", case .object(let fields) = section else { return false }
            switch fields["enabled"] {
            case .bool(let on)?: return on
            case .number(let value)?: return value != 0
            case .string(let text)?: return !text.isEmpty
            default: return false
            }
        }
    }

    /// MP index.js:5570-5573 本局读数: 已完成 = finished stations, 还有游戏 = game stations not yet done.
    static func stationCounts(_ snapshot: PlaySnapshot) -> (done: Int, remainingGames: Int) {
        let nodes = snapshot.visibleNodes
        return (nodes.filter { snapshot.isDone($0) }.count,
                nodes.filter { hasGameTemplate($0) && !snapshot.isDone($0) }.count)
    }

    /// MP index.js:60 `hasMusic`: the topic or a chapter has a music file.
    static func musicAvailable(_ snapshot: PlaySnapshot?) -> Bool {
        guard let result = snapshot?.result else { return false }
        func present(_ text: String?) -> Bool { !(text?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) }
        return present(result.topicAudioURL) || result.chapters.contains { present($0.audioURL) }
    }

    /// MP index.js:56 `hasVoice` + story-narration.js `hasStoryVoice`: a station recording, or a text / cap / line block
    /// with its own `voice`.
    static func narrationAvailable(extras: [Int: PlayNodeExtras], stories: [Int: ChapterStoryDocument]) -> Bool {
        if extras.values.contains(where: { !($0.audioURL?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) }) { return true }
        return stories.values.contains { story in
            story.blocks.contains { block in
                guard let type = block["type"].text, ["text", "cap", "line"].contains(type) else { return false }
                return !(block["voice"].text?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
            }
        }
    }

    /// MP index.wxml:376-405 captain rows. The app has no director-run flag on the play read, so 解锁下一章节 stays.
    static func leadTools(_ lead: PlayLeadProgress?, snapshot: PlaySnapshot?) -> PlayLeadToolsState {
        guard let lead else { return PlayLeadToolsState() }
        let requests = lead.skipRequests.map { request in
            PlayLeadSkipRequest(
                memberID: request.memberID, nodeID: request.nodeID,
                nickname: request.nickname ?? String(localized: LocalizedStringResource("lead.release.member", table: "PlayCreatorTail", locale: .current)),
                nodeName: snapshot?.visibleNodes.first { $0.id == request.nodeID }?.name.flatMap { $0.isEmpty ? nil : $0 }
                    ?? String(localized: LocalizedStringResource("lead.release.station", table: "PlayCreatorTail", locale: .current)))
        }
        return PlayLeadToolsState(exists: lead.exists, isLeader: lead.isLeader, isDirectorRun: false, skipRequests: requests)
    }

    /// MP index.wxml:416 背包与任务 status line: zero-HP message, 有待领取物品, else 「{hp} N · {luck} N · {action} N」.
    static func backpackSubtitle(_ bag: PlayThemeBackpack?, locale: Locale) -> String? {
        guard let bag else { return nil }
        func name(_ value: PlayThemeBackpack.ValueName) -> String {
            switch value {
            case .server(let text): return text
            case .hp: return appLocalized("playx.themeRecords.hp", locale: locale)
            case .luck: return appLocalized("playx.themeRecords.luck", locale: locale)
            case .actions: return appLocalized("playx.themeRecords.actions", locale: locale)
            case .genericNumber: return appLocalized("playx.backpack.genericNumber", locale: locale)
            case .genericSupply: return appLocalized("playx.backpack.genericSupply", locale: locale)
            }
        }
        if let zero = bag.zeroHP {
            if let message = zero.message, !message.isEmpty { return message }
            let hp = bag.values.first { $0.key == "hp" }.map { name($0.name) } ?? name(.hp)
            return hp + appLocalized("playx.backpack.zero", locale: locale)
        }
        if !bag.pending.isEmpty { return appLocalized("playTools.bag.pending", locale: locale) }
        let line = bag.values.map { "\(name($0.name)) \($0.value)" }.joined(separator: " · ")
        return line.isEmpty ? nil : line
    }
}

// MARK: - Captain rows from 游玩工具 (G8 tools_popups #2)

/// MP `leadUnlockFromTools` / `leadReleaseStation` / `leadSettleFromTools`: the sheet closes first, then the same review
/// the page's captain section uses asks once and runs the existing coordinator write. No new write path.
enum PlayToolsLeadIntent: Identifiable, Equatable {
    case unlock, settle
    case release(PlayLeadProgress.SkipRequest)
    var id: String {
        switch self {
        case .unlock: return "unlock"
        case .settle: return "settle"
        case .release(let request): return "release." + request.id
        }
    }
}

@MainActor struct PlayToolsLeadConfirm: ViewModifier {
    let model: PlayExperienceCoordinator
    @Binding var intent: PlayToolsLeadIntent?
    @State private var context: PlayInteractionContext?
    /// The intent being confirmed, kept apart from the binding the alert clears when it dismisses.
    @State private var pending: PlayToolsLeadIntent?
    @Environment(\.locale) private var locale

    private static let tail = "PlayCreatorTail"
    private func tail(_ key: String) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(key), table: Self.tail, locale: locale))
    }

    private var title: String {
        switch intent {
        case .unlock?: return tail("lead.unlock.confirm.title")
        case .release?: return tail("lead.release.confirm.title")
        default: return appLocalized("playx.review", locale: locale)
        }
    }
    private var message: String {
        switch intent {
        case .unlock?: return tail("lead.unlock.confirm.body")
        case .release(let request)?:
            let member = request.nickname ?? tail("lead.release.member")
            let station = model.snapshot?.visibleNodes.first { $0.id == request.nodeID }?.name.flatMap { $0.isEmpty ? nil : $0 }
                ?? tail("lead.release.station")
            return String(format: tail("lead.release.confirm.body"), member, station)
        case .settle?: return appLocalized("playx.lead.settle.consequence", locale: locale)
        case nil: return ""
        }
    }
    private var confirmTitle: String {
        switch intent {
        case .unlock?: return tail("lead.unlock.confirm.action")
        case .release?: return tail("lead.release.confirm.action")
        default: return appLocalized("playx.submit", locale: locale)
        }
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: intent) { _, next in
                guard let next else { return }
                pending = next
                context = model.interactionContext
                // A kept unknown unlock is re-sent or read back as is, without asking again (PlayLeadChapterTools).
                if next == .unlock, model.pendingUnlock != nil {
                    intent = nil
                    let context = model.interactionContext
                    Task { await model.unlockChapter(context: context) }
                }
            }
            .cyRevolutConfirmModal(
                isPresented: Binding(get: { intent != nil }, set: { if !$0 { pending = nil; intent = nil } }),
                title: title,
                message: message.isEmpty ? nil : message,
                primaryTitle: confirmTitle,
                secondaryTitle: appLocalized("playx.cancel", locale: locale),
                onPrimary: { perform() },
                onSecondary: { pending = nil; intent = nil }
            )
    }

    private func perform() {
        guard let current = pending ?? intent else { return }
        pending = nil
        intent = nil
        let context = context
        switch current {
        case .unlock: Task { await model.unlockChapter(context: context) }
        case .settle: Task { await model.performLead(.settle, text: nil, context: context) }
        case .release(let request): Task { await model.releaseStation(request, context: context) }
        }
    }
}

// MARK: - Wave2 dock, clue drawer, face-down ritual (G8 tools_popups #18-#20)

private struct PlayClueBackpackKey: EnvironmentKey { static let defaultValue: PlayThemeBackpackCoordinator? = nil }
extension EnvironmentValues {
    /// The run's personal backpack, set by the play page so the reader's 线索册 can show the collected clues.
    var playClueBackpack: PlayThemeBackpackCoordinator? {
        get { self[PlayClueBackpackKey.self] }
        set { self[PlayClueBackpackKey.self] = newValue }
    }
}

/// MP wave2 拇指操作坞 (index.wxml:2066-2077), 半高线索抽屉 (:2079-2111) and 三十秒留白仪式 (:2112-2126) on the chapter
/// story. One additive hook on the reader; everything here is a read of what the run already loaded.
@MainActor struct PlayWave2DockHost: ViewModifier {
    let model: PlayExperienceCoordinator
    let chapterID: Int
    /// The reader hides the dock while its gate, film or image viewer covers the flow (MP: no game / gate / sheet up).
    let hidden: Bool
    /// MP `onDockMap`: back to the route map (the reader's guarded Back).
    let onMap: () -> Void
    let nodeDestination: (Int) -> AnyView
    /// G10-polish 1: the story ground under the dock. The reader passes its page colour, so the band the dock
    /// reserves (`safeAreaInset`) is opaque and text never shows around or behind the capsule; a short fade above
    /// it softens the cut (MP `.chfull__cap` does the same at the top edge with the flat ground colour).
    var ground: Color? = nil
    @Environment(\.playClueBackpack) private var backpack
    /// QA-410: the chapter page's run values, handed to the backpack page the dock pushes.
    @Environment(\.playPushedRuntime) private var pushedRuntime
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawer = false
    @State private var hintNode: Int?
    @State private var showBackpack = false
    @State private var toast: LocalizedStringKey?
    @State private var ritual: PlayFaceDownRitualTarget?
    @State private var dockTapTick = 0

    /// MP `onDockHint`: the chapter's current playable stop with a hint, else nil (当前关卡暂无提示).
    private var hintNodeID: Int? {
        guard let snapshot = model.snapshot,
              let node = snapshot.visibleNodes.first(where: { $0.chapterID == chapterID && !snapshot.isDone($0) && !snapshot.isLocked($0) })
        else { return nil }
        let extras = model.extras[node.id]
        let hasHint = [extras?.hint1, extras?.hint2].contains { !($0?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) }
            || (extras?.hintCount ?? 0) > 0
        return hasHint ? node.id : nil
    }

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !hidden && !drawer && ritual == nil { dock }
            }
            .cyMotion(.smooth, value: hidden || drawer || ritual != nil)
            .cyHaptic(.selection, trigger: dockTapTick)
            .sheet(isPresented: $drawer) {
                PlayClueDrawer(model: model, backpack: backpack, openBackpack: backpack == nil ? nil : {
                    drawer = false
                    showBackpack = true
                })
            }
            .navigationDestination(item: $hintNode) { id in nodeDestination(id) }
            .navigationDestination(isPresented: $showBackpack) {
                if let backpack { PlayThemeBackpackView(model: backpack).playPushedRuntime(pushedRuntime) }
            }
            .cyToast(message: $toast)
            .cyHaptic(.selection, trigger: drawer, where: CYHapticTransition.turnedOn)
            // Tier 3 (§7): the ritual is an immersive full-screen glass cover; dragging it down = skip.
            .cyFullScreenGlassCover(isPresented: Binding(get: { ritual != nil }, set: { if !$0 { ritual = nil } })) {
                if let target = ritual {
                    PlayFaceDownRitualView(ritual: target.ritual) { ritual = nil }
                        .id(target.id)
                }
            }
            .task(id: ritualKey) { openRitualIfNeeded() }
    }

    @Environment(\.cyThemeLook) private var look
    private var dockSurface: CYDSSurface { CYDSSurface(look: look) }

    private var dock: some View {
        // Dynamic Type: when the three titled buttons no longer fit the width (accessibility sizes), the dock
        // keeps its one row with the symbols only. The titles stay as the VoiceOver labels.
        ViewThatFits(in: .horizontal) {
            dockRow(titled: true)
            dockRow(titled: false)
        }
        .padding(.horizontal, CYSpacing.sm)
        .padding(.vertical, CYSpacing.xxs)
        // G11: the dock is one raised pill of the surface (the look's control colour and ink inside theme play).
        // §6.7: no outline.
        .background(dockSurface.raised, in: Capsule())
        .padding(.bottom, CYSpacing.sm)
        .frame(maxWidth: .infinity)
        .background { dockGround }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("play.dock.label"))
        .accessibilityIdentifier("play.dock")
        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
    }

    private func dockRow(titled: Bool) -> some View {
        HStack(spacing: CYSpacing.xs) {
            dockButton("play.dock.map", symbol: "map", id: "play.dock.map", titled: titled, action: onMap)
            dockButton("play.dock.clues", symbol: "doc.text", id: "play.dock.clues", titled: titled) { drawer = true }
                .accessibilityHint(Text("play.dock.clues.a11y"))
            dockButton("play.dock.hint", symbol: "info.circle", id: "play.dock.hint", titled: titled) {
                if let id = hintNodeID { hintNode = id } else { toast = "play.dock.noHint" }
            }
        }
    }

    /// The opaque story ground behind the dock, down through the home-indicator area, with a fade above it.
    @ViewBuilder private var dockGround: some View {
        if let ground {
            ground
                .ignoresSafeArea(edges: .bottom)
                .overlay(alignment: .top) {
                    LinearGradient(colors: [ground.opacity(0), ground], startPoint: .top, endPoint: .bottom)
                        .frame(height: Self.groundFade)
                        .offset(y: -Self.groundFade)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// Height of the fade above the dock band (one page margin).
    static let groundFade: CGFloat = CYSpacing.lg

    private func dockButton(_ title: LocalizedStringKey, symbol: String, id: String, titled: Bool = true, action: @escaping () -> Void) -> some View {
        Button {
            dockTapTick += 1
            action()
        } label: {
            Group {
                if titled { Label(title, systemImage: symbol).labelStyle(.titleAndIcon) }
                else { Label(title, systemImage: symbol).labelStyle(.iconOnly) }
            }
                .cyText(.label, weight: .semibold)
                .foregroundStyle(dockSurface.text)
                .padding(.horizontal, CYSpacing.sm)
                .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                .contentShape(Capsule())
        }
        .buttonStyle(.cyPressable)
        .accessibilityIdentifier(id)
    }

    // MARK: Ritual

    /// MP index.js:4232-4235: the chapter's ritual opens on the first live open of that chapter, once per run.
    private var ritualKey: String? {
        guard let identity = model.identity, model.hasCurrentMediaSnapshot,
              model.snapshot?.availability == .active,
              model.chapterStories[chapterID]?.faceDownRitual != nil else { return nil }
        return identity + "|" + String(chapterID)
    }

    private func openRitualIfNeeded() {
        guard let key = ritualKey, let config = model.chapterStories[chapterID]?.faceDownRitual,
              PlayFaceDownRitualSeen.claim(key) else { return }
        ritual = PlayFaceDownRitualTarget(id: key, ritual: config)
    }
}

/// In-memory, like MP `_faceDownShownKey`: once per run and chapter for this app launch.
@MainActor enum PlayFaceDownRitualSeen {
    private static var keys = Set<String>()
    static func claim(_ key: String) -> Bool { keys.insert(key).inserted }
}

struct PlayFaceDownRitualTarget: Identifiable {
    let id: String
    let ritual: PlayFaceDownRitual
}

/// MP 半高线索抽屉: 线索册 · 背包 pill · 已收集线索 (clue cards) · 证据卡 · empty line. Opening re-reads the backpack.
@MainActor struct PlayClueDrawer: View {
    let model: PlayExperienceCoordinator
    let backpack: PlayThemeBackpackCoordinator?
    let openBackpack: (() -> Void)?
    /// Pushed in a stack that is already there (the live play's tools), so without a stack and a sheet of its own.
    var pushed = false
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// True once the read this drawer starts on opening has answered.
    @State private var answered = false

    /// What the clue part of the drawer may claim. Only an answered read without clues is "no clues yet".
    enum ReadState: Equatable { case loading, failed(String?), settled }
    static func readState(phase: PlayThemeBackpackCoordinator.Phase?, hasBackpack: Bool, answered: Bool) -> ReadState {
        guard let phase else { return .settled }
        if case .failed(let message) = phase { return .failed(message) }
        if !hasBackpack, phase == .loading || (phase == .idle && !answered) { return .loading }
        // The refresh came back without a read (the run or its saved request is held elsewhere): nothing is known.
        if !hasBackpack, phase == .idle { return .failed(nil) }
        return .settled
    }
    /// With the clues of the last read still on screen it is the refresh that failed, not the page.
    static func failureTitle(hasBackpack: Bool) -> LocalizedStringKey { hasBackpack ? "play.refreshFailed" : "mp.common.loadFailed" }
    private var readState: ReadState {
        Self.readState(phase: backpack?.phase, hasBackpack: backpack?.displayedBackpack != nil, answered: answered)
    }

    private var clues: [PlayThemeBackpack.Clue] { backpack?.displayedBackpack?.clues ?? [] }
    private var evidence: [PlayEvidenceCard] { model.snapshot.map(PlayRunKeepsakes.passTextEvidence(in:)) ?? [] }

    var body: some View {
        PlayClueDrawerFrame(pushed: pushed) {
            List {
                switch readState {
                case .loading:
                    CYSkeleton(variant: .row, label: "playx.loading")
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("play.clues.loading")
                case .failed(let message):
                    CYSectionFailure(detail: ChannelCopy.isChinese(locale) ? PlayerSafeMessage.display(message).map { Text(verbatim: $0) } : nil) {
                        Text(Self.failureTitle(hasBackpack: backpack?.displayedBackpack != nil))
                    } actions: {
                        Button("action.retry") { Task { await read() } }
                            .accessibilityIdentifier("play.clues.retry")
                    }
                    .accessibilityIdentifier("play.clues.failed")
                case .settled:
                    EmptyView()
                }
                if readState == .settled && clues.isEmpty && evidence.isEmpty {
                    CYEmptyState(systemImage: "doc.text.magnifyingglass", "play.clues.empty")
                    .listRowBackground(Color.clear)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    .accessibilityIdentifier("play.clues.empty")
                }
                if !clues.isEmpty {
                    Section("play.clues.collected") {
                        ForEach(clues) { clue in
                            VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                                if let name = clue.name { Text(verbatim: name).cyText(.cardTitle) }
                                else { Text("playx.backpack.clue").cyText(.cardTitle) }
                                if clue.content != nil || clue.blocks.contains(where: { $0.text != nil }) {
                                    VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                                        if let content = clue.content { Text(verbatim: content).textSelection(.enabled) }
                                        ForEach(Array(clue.blocks.enumerated()), id: \.offset) { _, block in
                                            if let text = block.text { Text(verbatim: text).textSelection(.enabled) }
                                        }
                                    }
                                    // QA-382: owned clue text is shown as is (MP list-sheet / theme-backpack tb-clue-copy).
                                }
                            }
                            .accessibilityIdentifier("play.clues.clue")
                        }
                    }
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
                if !evidence.isEmpty {
                    Section("playTools.evidence") {
                        ForEach(evidence) { card in
                            VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                                if let title = card.title { Text(verbatim: title).cyText(.cardTitle) }
                                Text(verbatim: card.text).textSelection(.enabled)
                            }
                            .accessibilityIdentifier("play.clues.evidence.\(card.id)")
                        }
                    }
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
            }
            .cyMotion(.smooth, value: clues.isEmpty && evidence.isEmpty)
            .navigationTitle(Text("play.clues.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // A sheet closes on the left. A pushed drawer has the system back there and no second way out.
                if !pushed {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("action.close") { dismiss() }
                            .accessibilityIdentifier("play.clues.done")
                    }
                }
                if let openBackpack {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("playx.backpack.title", action: openBackpack)
                            .accessibilityIdentifier("play.clues.backpack")
                    }
                }
            }
        }
        .task { await read() }
        .accessibilityIdentifier("play.clues.sheet")
    }

    private func read() async {
        await backpack?.refresh()
        answered = true
    }
}

/// The drawer's own stack and sheet look; nothing around a pushed one.
private struct PlayClueDrawerFrame<Page: View>: View {
    let pushed: Bool
    @ViewBuilder let page: () -> Page

    var body: some View {
        if pushed {
            page()
        } else {
            NavigationStack { page() }
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .cyPlayerSheetGlass()
                .cyLookSheetSurface()
        }
    }
}

/// MP 三十秒留白仪式: the count runs only while the phone lies face down (gravity z > 0.72), or on the 30 s fallback
/// timer after 静默凝视 30 秒. A medium haptic marks the end; Reduce Motion keeps the ring still.
@MainActor struct PlayFaceDownRitualView: View {
    let ritual: PlayFaceDownRitual
    let onClose: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @State private var left: Int
    @State private var sensor = PlayFaceDownSensor()
    @State private var fallback = false
    @State private var done = false
    private var faceDown: Bool { sensor.faceDown }

    init(ritual: PlayFaceDownRitual, onClose: @escaping () -> Void) {
        self.ritual = ritual
        self.onClose = onClose
        _left = State(initialValue: ritual.seconds)
    }

    private var active: Bool { !done && (faceDown || fallback) }

    private var hint: Text {
        if done { return Text("play.ritual.done") }
        if fallback { return Text("play.ritual.fallbackActive") }
        if faceDown { return Text("play.ritual.sensed") }
        if let prompt = ritual.prompt { return Text(verbatim: prompt) }
        return Text("play.ritual.prompt \(ritual.seconds)")
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.94).ignoresSafeArea() // MP .fd-ritual rgba(8,8,8,.94)
            // Largest text: the page scrolls, so 先收起 stays reachable. When everything fits it is centred as before.
            ViewThatFits(in: .vertical) {
                ritualContent
                ScrollView { ritualContent.padding(.vertical, CYSpacing.lg).frame(maxWidth: .infinity) }
            }
        }
        .preferredColorScheme(.dark)
        .cyHaptic(.impactMedium, trigger: done, where: CYHapticTransition.isOn)
        .onChange(of: done) { _, now in
            if now { AccessibilityNotification.Announcement(appLocalized("play.ritual.done", locale: locale)).post() }
        }
        .onAppear { sensor.start() }
        .onDisappear { sensor.stop() }
        .onChange(of: fallback) { _, on in if on { sensor.stop() } }
        .task(id: active) {
            // One second per tick while active (face down, or the fallback timer).
            while active, !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard active, !Task.isCancelled else { return }
                if left <= 1 {
                    left = 0; done = true
                    sensor.stop()
                    return
                }
                left -= 1
            }
        }
        .accessibilityIdentifier("play.ritual")
    }

    private var ritualContent: some View {
        VStack(spacing: CYSpacing.lg) {
            Group {
                if let title = ritual.title { Text(verbatim: title) } else { Text("play.ritual.title") }
            }
            .font(.title3.weight(.semibold))
            .foregroundStyle(CYDS.Tone.onMedia)
            ZStack {
                Circle().stroke(CYDS.Tone.onMedia.opacity(0.18), lineWidth: 6)
                Circle()
                    .trim(from: 0, to: CGFloat(ritual.seconds - left) / CGFloat(max(ritual.seconds, 1)))
                    .stroke(CYDS.Tone.onMedia, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .cyMotion(.smooth, value: left)
                Group {
                    if done { Text("play.ritual.complete") }
                    else { Text(verbatim: "\(left)s").cyNumericRoll(Double(left)) }
                }
                .font(.largeTitle.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, CYSpacing.md)
                .foregroundStyle(CYDS.Tone.onMedia)
                .accessibilityLabel(done ? Text("play.ritual.complete")
                    : Text(Duration.seconds(left), format: .units(allowed: [.seconds], width: .wide)))
            }
            .frame(width: 168, height: 168)
            .scaleEffect(active && !reduceMotion ? 1.04 : 1)
            .animation(reduceMotion ? nil : CYMotion.smooth, value: active)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.updatesFrequently)
            hint
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(CYDS.Tone.onMedia2)
                .cyTextSwap(value: done ? 3 : fallback ? 2 : faceDown ? 1 : 0)
                .padding(.horizontal, CYSpacing.lg)
            VStack(spacing: CYSpacing.sm) {
                // One white primary (§5): 继续 once done, otherwise 手动计时 while the phone is not face down.
                if done || !active {
                    Button {
                        if done { onClose() } else { fallback = true }
                    } label: {
                        Text(done ? LocalizedStringKey("play.ritual.continue") : LocalizedStringKey("play.ritual.fallback"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.primary))
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    .accessibilityIdentifier(done ? "play.ritual.continue" : "play.ritual.fallback")
                    .id(done)
                }
                if !done {
                    Button(action: onClose) { Text("play.ritual.skip").frame(maxWidth: .infinity) }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("play.ritual.skip")
                }
            }
            .cyMotion(.smooth, value: done)
            .cyMotion(.smooth, value: active)
            .padding(.horizontal, CYSpacing.xl)
        }
    }
}

/// MP `wx.onAccelerometerChange` with z > 0.72 = face down. Raw accelerometer data needs no Motion & Fitness grant.
/// No sensor (Simulator) leaves the player on the 静默凝视 30 秒 fallback.
@MainActor @Observable final class PlayFaceDownSensor {
    private(set) var faceDown = false
    @ObservationIgnored private var manager: CMMotionManager?

    func start() {
        guard manager == nil else { return }
        let manager = CMMotionManager()
        guard manager.isAccelerometerAvailable else { return }
        manager.accelerometerUpdateInterval = 0.2
        self.manager = manager
        manager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let z = data?.acceleration.z else { return }
            MainActor.assumeIsolated {
                guard let self else { return }
                let down = z > 0.72
                if down != self.faceDown { self.faceDown = down }
            }
        }
    }

    func stop() {
        manager?.stopAccelerometerUpdates()
        manager = nil
        faceDown = false
    }
}

// MARK: - Role card (今晚的身份, G8 tools_popups #28)

/// MP `_maybeShowRoleCard` (pages/play/index.js:2925-2960, index.wxml:1809-1841): once per activity on first entry, and
/// again while the role is not confirmed. The card only shows the server projection; the confirm write stays on the
/// 本局线索 page's reviewed path, which 确认身份 opens.
@MainActor struct PlayRoleCardHost: ViewModifier {
    let player: PlayPlayerGameCoordinator?
    /// G11: the route look of the run; the card is an in-play pop-up (STARDUST jelly glass). Nil keeps player black.
    var look: CYThemeLook? = nil
    /// Opens the 本局线索 page (its reviewed 确认身份).
    let openConfirm: () -> Void
    @State private var shown = false
    @State private var card: PlayRoleCardTarget?

    private var roleCode: String? {
        guard let player, player.hasCurrentProjection,
              let code = player.projection?.role["code"].text, !code.isEmpty else { return nil }
        return code
    }

    func body(content: Content) -> some View {
        content
            .task(id: player.map { ObjectIdentifier($0) }) {
                // MP loads the game module on entry; the card waits for that read.
                guard let player, player.projection == nil, player.phase == "idle" else { return }
                await player.load()
            }
            .onChange(of: roleCode, initial: true) { _, code in
                guard !shown, let code, let player, let projection = player.projection else { return }
                let key = "play.roleCard.seen.\(player.activityID)"
                let seen = UserDefaults.standard.bool(forKey: key)
                if seen && projection.roleConfirmed { return }
                shown = true
                if projection.roleConfirmed { UserDefaults.standard.set(true, forKey: key) }
                card = PlayRoleCardTarget(id: code)
            }
            .sheet(item: $card) { _ in
                if let player {
                    PlayRoleCard(player: player, openConfirm: { card = nil; openConfirm() }, close: { card = nil })
                        .cyThemePlay(look)
                }
            }
    }
}

struct PlayRoleCardTarget: Identifiable { let id: String }

@MainActor struct PlayRoleCard: View {
    @Bindable var player: PlayPlayerGameCoordinator
    let openConfirm: () -> Void
    let close: () -> Void

    private var role: PlayWireValue { player.projection?.role ?? .null }
    private var confirmed: Bool { player.projection?.roleConfirmed == true }

    /// MP role meta: a display icon per role code only (no secret text on the client).
    static func symbol(_ code: String?) -> String {
        switch code {
        case "NAVIGATOR": return "location.north"
        case "OBSERVER": return "magnifyingglass"
        case "RECORDER": return "camera"
        case "NEGOTIATOR": return "bubble.left.and.bubble.right"
        case "DECODER": return "qrcode.viewfinder"
        default: return "star"
        }
    }

    /// G11: the role card is a `CYSheet` (the native sheet, no ✕): 你的身份 as the title, the role in the body and the
    /// actions pinned at the bottom (M buttons). Same copy, order and identifiers as before.
    var body: some View {
        CYSheet("play.roleCard.tag") {
            roleBody
        } footer: {
            actions
        }
        .accessibilityIdentifier("play.roleCard")
    }

    @Environment(\.cyThemeLook) private var look
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var roleActionStateKey: String {
        if confirmed { return "confirmed" }
        if player.phase == "unknown" { return "unknown" }
        if player.phase == "submitting" { return "submitting" }
        if role["code"].text?.isEmpty == false { return "ready" }
        return "notReady"
    }

    private var roleBody: some View {
        let surface = CYDSSurface(look: look)
        return VStack(spacing: CYSpacing.md) {
            Image(systemName: Self.symbol(role["code"].text))
                .cyText(.display, weight: .semibold)
                .foregroundStyle(surface.text)
                .cySuccessBounce(trigger: confirmed)
                .frame(width: 88, height: 88)
                .background(Circle().fill(surface.raised))
                .accessibilityHidden(true)
            if let name = role["name"].text ?? role["roleName"].text, !name.isEmpty {
                Text(verbatim: name).cyText(.cardTitle)
            }
            Group {
                if let summary = role["summary"].text ?? role["publicBrief"].text, !summary.isEmpty { Text(verbatim: summary) }
                else { Text("play.roleCard.fallback") }
            }
            .cyText(.body)
            .multilineTextAlignment(.center)
            .foregroundStyle(surface.text2)
            if let skill = role["skill"].text, !skill.isEmpty {
                Label { Text(verbatim: skill) } icon: { Image(systemName: "star.fill") }
                    .cyText(.meta)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CYDS.Space.x2)
    }

    @ViewBuilder private var actions: some View {
        VStack(spacing: CYSpacing.sm) {
            if confirmed {
                rolePrimary("play.roleCard.accept", action: close)
            } else if player.phase == "unknown" {
                rolePrimary("play.roleCard.checkResult") { Task { await player.recover() } }
                Button { Task { await player.retryExact() } } label: { Text("play.roleCard.retryExact").frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(.secondary))
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    .accessibilityIdentifier("play.roleCard.retryExact")
            } else if player.phase == "submitting" || role["code"].text?.isEmpty == false {
                CYSubmitButton("play.roleCard.confirm", doneTitle: "play.roleCard.accept",
                               phase: player.phase == "submitting" ? .working : .idle,
                               action: openConfirm)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    .accessibilityIdentifier("play.roleCard.confirm")
            } else {
                Text("play.roleCard.notReady").cyText(.meta).foregroundStyle(CYDSSurface(look: look).text2)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                Button { Task { await player.load() } } label: { Text("action.reload").frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(.secondary))
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    .accessibilityIdentifier("play.roleCard.reload")
            }
        }
        .cyMotion(.smooth, value: roleActionStateKey)
    }

    /// The card's one white primary (§5): accept once confirmed, or check the result after an unknown outcome.
    /// The states are exclusive. The key doubles as the accessibility identifier.
    private func rolePrimary(_ key: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(LocalizedStringKey(key)).frame(maxWidth: .infinity) }
            .buttonStyle(.cy(.primary))
            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            .accessibilityIdentifier(key)
    }
}
