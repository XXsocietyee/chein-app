import SwiftUI
import CheinRoute
import CheinDesign

// p3-badge-wall + the badge sheet, p3-badge-3d. Prototype: proto/pages/roam-journey/p3.js.

struct BadgeWallPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var badge: BadgePick?
    /// Live wall (nil = prototype samples).
    @State private var live: [L05Badge]?

    /// `loading`, `signed-out` and `empty` draw no album head (no 收集册 title, no segments) in p3.js.
    private var showsHead: Bool { !["loading", "signed-out", "empty"].contains(shown) }
    private var shown: String { L05AlbRead.shown(state, live: L05JourneyLive.data != nil, read: live != nil) }

    var body: some View {
        L05Screen(title: showsHead ? CheinCopy(zh: "收集册", en: "Collection") : CheinCopy(zh: "", en: ""), showsLargeTitle: showsHead) {
            VStack(spacing: 0) {
                if showsHead {
                    AlbumChips(active: "medal") { EmptyView() }
                }
                ZStack(alignment: .top) {
                    stateBody
                        .id(shown)
                        .transition(.opacity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .animation(reduce ? nil : CheinMotion.glass, value: shown)
            }
        }
        .overlay {
            if let pick = badge {
                // D tall sheet with the kit's large title and the Close (×) leading.
                L05SheetHost(full: true, token: "badge-\(pick.id)", onDismiss: { badge = nil }) {
                    BadgeSheet(index: pick.id) { badge = nil }
                }
            }
        }
        .task { await load(refreshing: L05AlbRead.keeps(state, read: live != nil)) }
        // The saved sign-in came back after the page opened, or another account signed in.
        .onChange(of: accountEpoch) { _, _ in
            forget()
            Task { await load() }
        }
    }

    private var accountEpoch: Int { L05JourneyLive.data?.l05AccountEpoch ?? 0 }

    /// Nothing of the account that left stays on the wall, in the sheet or for the 3D page.
    private func forget() {
        badge = nil
        live = nil
        L05AlbBadgeArt.show([])
        L05JourneyLiveCache.badges = []
    }

    /// Live read: signed out → `signed-out`; identities without medals → `partial`; nothing → `empty`.
    /// `refreshing`: pull to refresh, which keeps the shown wall while reading and after a failed read.
    private func load(refreshing: Bool = false) async {
        guard let data = L05JourneyLive.data else { return }
        guard data.l05IsSignedIn else {
            forget()
            state = "signed-out"
            return
        }
        if !refreshing { state = "loading" }
        let epoch = accountEpoch
        let answer = await data.l05Badges()
        // Left while reading (the page reads again when it comes back), or the answer of the account before.
        guard epoch == accountEpoch, !Task.isCancelled else { return }
        switch answer {
        case .loaded(let wall):
            let badges = wall.badges.map { L05JourneyLive.badge($0) }
            L05AlbBadgeArt.show(wall.badges)
            L05JourneyLiveCache.badges = badges
            live = badges
            state = wall.partial ? "partial" : (badges.isEmpty ? "empty" : "normal")
        case .empty:
            forget()
            live = []
            state = "empty"
        case .failed(let message):
            // p3-badge-wall has no `no-permission` state: show the error box instead of the sample wall.
            let failed: String = L05JourneyLive.failedState(message)
            if refreshing, live != nil, failed == "error" {
                l05.notice(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again"))
                return
            }
            state = failed == "no-permission" ? "error" : failed
        case .loading:
            if !refreshing { state = "loading" }
        }
    }

    private func retry() {
        if L05JourneyLive.data != nil {
            Task { await load() }
        } else {
            state = "normal"
        }
    }

    @ViewBuilder
    private var stateBody: some View {
        switch shown {
        case "loading":
            ScrollView {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    L05Text(copy: CheinCopy(zh: "正在加载勋章", en: "Loading badges"), style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                    L05AlbSkeletonList()
                }
            }
            .scrollDisabled(true)
        case "signed-out":
            ScrollView {
                L05AlbArt(title: CheinCopy(zh: "登录后查看我的勋章", en: "Sign in to view your badges"), symbol: "person", actionTitle: CheinCopy(zh: "登录", en: "Sign in")) {
                    l05.open(CheinLink.to("login"))
                }
            }
        case "error":
            ScrollView {
                L05AlbArt(title: CheinCopy(zh: "勋章数据没有到达", en: "Couldn't load badges"), symbol: "exclamationmark.triangle", actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: true) {
                    retry()
                }
            }
        case "partial":
            ScrollView {
                L05AlbArt(title: CheinCopy(zh: "部分勋章数据未到达，当前结果不完整", en: "Some badges couldn't load, so this list is incomplete"), symbol: "exclamationmark.triangle", actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: true) {
                    retry()
                }
            }
        case "empty":
            ScrollView {
                L05AlbFill(title: CheinCopy(zh: "还没有点亮勋章", en: "No badges lit up yet"), actionTitle: CheinCopy(zh: "去探索", en: "Explore")) {
                    l05.open(CheinLink.to("roam-start"))
                }
            }
            .refreshable { await load(refreshing: true) }
        default:
            // Badges come from the server: pull to read them again (the wall stays while reading).
            ScrollView {
                L05AlbBadgeWall(badges: live ?? (L05JourneyLive.data != nil ? [] : L05Badges.all)) { badge = BadgePick(id: $0) }
            }
            .refreshable { await load(refreshing: true) }
        }
    }
}

/// The lit wall (`.§ring` + `.bw-sec` + `.bw-grid`): a 90 pt ring of 24 dots (lit with a 40 ms stagger, 200 ms after
/// landing) round the serif count, then the 已点亮 section as a 2-column grid of square tilted cards (15 pt corners,
/// pin inset 14 %), each with its serif name and date centred under it. Badges not lit yet follow under 未点亮.
private struct L05AlbBadgeWall: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let badges: [L05Badge]
    var pick: (Int) -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var landed = false
    @State private var ringOn = false

    private let dots = 24
    /// `.§ring` 90 pt.
    private var ringSize: CGFloat { CheinSpace.rowHeight + CheinSpace.titleToContent + 4 }
    /// `.bw-grid` gap 4 px 8 px, padding 0 8 px; `.bw-cell` padding 8 8 14.
    private var columnGap: CGFloat { CheinRadius.xs }
    private var cellInset: CGFloat { CheinRadius.xs }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ring
            section(CheinCopy(zh: "已点亮", en: "Lit up"), locked: false)
            section(CheinCopy(zh: "未点亮", en: "Not lit yet"), locked: true)
            Color.clear.frame(height: CheinSpace.sectionTop)
        }
        .onAppear(perform: land)
    }

    private var lit: Int { badges.filter { !$0.locked }.count }
    private var total: Int { badges.count }

    @ViewBuilder
    private func section(_ title: CheinCopy, locked: Bool) -> some View {
        let items = Array(badges.enumerated()).filter { $0.element.locked == locked }
        if !items.isEmpty {
            Text(title.text(lang))
                .font(.chein(.caption, weight: .semibold))
                .tracking(1)
                .foregroundStyle(CheinColor.textTertiary)
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                .padding(.top, CheinRadius.xs + 2)
                .padding(.bottom, CheinRadius.xs / 2)
                .accessibilityAddTraits(.isHeader)
            // One badge a row at the accessibility sizes: in half the width its name breaks inside the words.
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: columnGap, alignment: .top), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: CheinRadius.xs / 2) {
                ForEach(items, id: \.offset) { entry in
                    cell(entry.element, index: entry.offset)
                }
            }
            .padding(.horizontal, CheinRadius.xs)
        }
    }

    private var ring: some View {
        let on = Int((Double(lit) / Double(max(total, 1)) * Double(dots)).rounded())
        let dot = CheinRadius.xs * 0.625
        // At the accessibility sizes 共 5 stands beside the ring: inside, it lay on the dots.
        return HStack(spacing: CheinSpace.side) {
            ringFace(on: on, dot: dot)
            if typeSize.isAccessibilitySize { ringTotal }
        }
        .padding(.leading, CheinSpace.side + CheinRadius.xs / 2)
        .padding(.top, CheinRadius.xs * 0.75)
        .padding(.bottom, CheinRadius.xs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(lang == .en ? "\(lit) of \(total) \(total == 1 ? "badge" : "badges") lit" : "已点亮 \(lit) 枚，共 \(total) 枚"))
    }

    private var ringTotal: some View {
        Text(lang == .en ? "of \(total)" : "共 \(total)")
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.textTertiary)
            .fixedSize()
    }

    private func ringFace(on: Int, dot: CGFloat) -> some View {
        ZStack {
            ForEach(0..<dots, id: \.self) { index in
                let litDot = ringOn && index < on
                Circle()
                    .fill(litDot ? CheinColor.textPrimary : CheinColor.textPrimary.opacity(0.22))
                    .frame(width: dot, height: dot)
                    .scaleEffect(litDot ? 1.15 : 1)
                    .animation(reduce ? nil : CheinMotion.pop.delay(Double(index) * 0.04), value: ringOn)
                    .offset(y: -ringSize * 0.46)
                    .rotationEffect(.degrees(Double(index) / Double(dots) * 360))
            }
            VStack(spacing: CheinRadius.xs / 4) {
                // Pictures 27: the count in the app's figure face (`.bw-num`), not the display serif.
                Text("\(lit)")
                    .font(.cheinNumber(28, relativeTo: .title))
                    .foregroundStyle(CheinColor.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .frame(maxWidth: ringSize * 0.72)
                if !typeSize.isAccessibilitySize { ringTotal }
            }
        }
        .frame(width: ringSize, height: ringSize)
    }

    private func cell(_ item: L05Badge, index: Int) -> some View {
        let shown = reduce || landed
        let shape = RoundedRectangle(cornerRadius: CheinRadius.s + 3, style: .continuous)
        return VStack(spacing: 0) {
            L05AlbTap(scale: 0.94) { pick(index) } label: {
                Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                        L05AlbPin(badge: item, index: index)
                            .padding(CheinSpace.titleToContent - 1)
                    }
                    // Pictures 27: the kit's dark grey card behind a lit badge, not the navy of the camera sky.
                    .background(item.locked ? CheinColor.textPrimary.opacity(0.06) : CheinColor.surface, in: shape)
                    .contentShape(shape)
            }
            .rotationEffect(.degrees(index % 2 == 0 ? -1.5 : 1.5))
            .accessibilityLabel(Text(item.name.text(lang)))
            .accessibilityValue(Text((item.locked ? CheinCopy(zh: "未点亮", en: "Not lit") : item.meta).text(lang)))
            .accessibilityHint(Text(item.locked ? item.condition.text(lang) : ""))
            Text(item.name.text(lang))
                .font(.cheinSerif(16, relativeTo: .callout))
                .foregroundStyle(item.locked ? CheinColor.textSecondary : CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, CheinRadius.xs + 2)
                .accessibilityHidden(true)
            L05Text(copy: item.locked ? item.condition : item.meta, style: .caption, color: CheinColor.textTertiary, align: .center)
                .padding(.top, CheinRadius.xs / 4)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, cellInset)
        .padding(.top, cellInset)
        .padding(.bottom, CheinRadius.s + 2)
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : CheinSpace.side)
        .animation(reduce ? nil : CheinMotion.pop.delay(Double(index) * 0.04), value: landed)
    }

    private func land() {
        landed = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 200_000_000)
            ringOn = true
        }
    }
}

struct BadgePick: Identifiable {
    let id: Int
}

/// p3-badge-wall `badge` sheet (D tall): the kit's large title (the badge name) with Close leading, the 148 pt pin,
/// the rarity pill, the statement (16 pt, leading), the 获得时间 / 获得条件 group and the white 查看 3D 徽章 button.
struct BadgeSheet: View {
    let index: Int
    var close: () -> Void
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.l05DismissSheet) private var dismissSheet
    @Environment(\.dynamicTypeSize) private var typeSize

    /// A lit badge the server gave no date says 已点亮: that is its state, not 获得时间.
    static func hasDate(_ badge: L05Badge) -> Bool { !badge.locked && badge.meta.zh != "已点亮" }

    private var safeIndex: Int { min(max(index, 0), L05Badges.current.count - 1) }
    private var badge: L05Badge { L05Badges.current[safeIndex] }
    /// `.bw-pin` 148 pt.
    private var pinSide: CGFloat { CheinSpace.rowHeight * 2 + CheinSpace.titleToContent }

    var body: some View {
        CheinSheetRoot {
            ScrollView {
                content
            }
            .background(CheinColor.sheet.ignoresSafeArea())
            .navigationTitle(badge.name.text(lang))
            .l05TitleMode(large: true)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismissSheet() } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                }
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            L05AlbPin(badge: badge, index: safeIndex)
                .frame(width: pinSide, height: pinSide)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinRadius.xs / 2)
                .padding(.bottom, CheinRadius.xs)
                .accessibilityHidden(true)
            Text(badge.rarity.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(L05AlbRarity.color(badge))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinRadius.xs)
                .padding(.vertical, CheinRadius.xs / 4)
                .overlay { Capsule().stroke(L05AlbRarity.color(badge), lineWidth: 1) }
                .hueRotation(L05AlbRarity.hue(badge))
                .padding(.top, CheinRadius.xs / 2)
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            if !badge.detail.zh.isEmpty {
                L05Text(copy: badge.detail, style: .body)
                    .padding(.top, CheinRadius.s)
                    .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            }
            VStack(spacing: 0) {
                // At the accessibility sizes the date goes under its title.
                (typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))
                    : AnyLayout(HStackLayout(spacing: CheinRadius.s))) {
                    L05Text(copy: badge.locked || Self.hasDate(badge) ? CheinCopy(zh: "获得时间", en: "Earned on") : CheinCopy(zh: "状态", en: "Status"))
                    if !typeSize.isAccessibilitySize { Spacer(minLength: CheinRadius.s) }
                    L05Text(copy: badge.locked ? CheinCopy(zh: "未点亮", en: "Not lit") : badge.meta, color: CheinColor.textSecondary,
                            align: typeSize.isAccessibilitySize ? .leading : .trailing)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: CheinSpace.cta)
                if !badge.condition.zh.isEmpty {
                    Rectangle()
                        .fill(CheinColor.separator)
                        .frame(height: 0.5)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                        L05Text(copy: badge.locked ? CheinCopy(zh: "如何点亮", en: "How to light it up") : CheinCopy(zh: "获得条件", en: "How to earn"))
                        L05Text(copy: badge.condition, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta, alignment: .leading)
                    .padding(.vertical, CheinRadius.s)
                }
            }
            .padding(.horizontal, CheinRadius.s + 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s + 2))
            .padding(.top, CheinRadius.s + 2)
            .padding(.horizontal, CheinSpace.side)
            Group {
                if badge.locked {
                    L05AlbPillButton(title: CheinCopy(zh: "去点亮", en: "Light up")) {
                        close()
                        l05.open(CheinLink.to("roam-start"))
                    }
                } else {
                    L05HitButton(haptic: .medium) {
                        l05.chooseBadge(safeIndex)
                        close()
                        l05.open(CheinLink.to("p3-badge-3d"))
                    } label: {
                        HStack(spacing: CheinRadius.xs / 2) {
                            Text(CheinCopy(zh: "查看 3D 徽章", en: "View 3D badge").text(lang))
                                .fixedSize(horizontal: false, vertical: true)
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .accessibilityHidden(true)
                        }
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.primaryFill, in: Capsule())
                    }
                }
            }
            .padding(.top, CheinSpace.side)
            .padding(.horizontal, CheinSpace.side)
        }
        .padding(.bottom, CheinSpace.titleToContent)
    }
}

struct Badge3DPage: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var systemReduce
    @State private var share = false
    @State private var toast: CheinCopy?

    private var badge: L05Badge { L05Badges.current[min(max(l05.badgeIndex, 0), L05Badges.current.count - 1)] }
    private var interactive: Bool { state == "normal" || state == "reduced" }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "徽章", en: "Badges")) {
            ZStack(alignment: .top) {
                content
                    .id(state)
                    .transition(.opacity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .animation(systemReduce ? nil : CheinMotion.glass, value: state)
        }
        .overlay {
            if share {
                // The bar sheet: Close where the kit puts it, as on the promo and report share sheets.
                L05DragSheet(full: false, title: CheinCopy(zh: "分享", en: "Share"), onDismiss: { share = false }) {
                    L05ShareSheet(name: Self.shareName(badge)) { outcome in
                        share = false
                        toast = outcome
                    }
                }
            }
        }
        .l05Toast($toast)
    }

    /// What 分享 carries besides the app's link: the badge, not only the app's name.
    static func shareName(_ badge: L05Badge) -> CheinCopy {
        CheinCopy(zh: "\(badge.name.zh) · 城瘾", en: "\(badge.name.en) · Chein")
    }

    /// Live without a wall in memory (signed out, another account) `L05Badges.current` would be the prototype's badges.
    static func isMissing(live: Bool, badges: Int) -> Bool { live && badges == 0 }

    @ViewBuilder
    private var content: some View {
        if state == "missing-param" || Self.isMissing(live: L05JourneyLive.data != nil, badges: L05JourneyLiveCache.badges.count) {
            ScrollView {
                L05Status(symbol: "medal", title: CheinCopy(zh: "这个徽章打不开", en: "This badge can't be opened"), actionTitle: CheinCopy(zh: "返回", en: "Back"), boxed: true) {
                    l05.back()
                }
                if sessionPage != nil {
                    L05LinkButton(title: CheinCopy(zh: "查看我的勋章", en: "View my badges")) {
                        l05.open(CheinLink.to("p3-badge-wall"))
                    }
                }
            }
        } else {
            ScrollView {
                VStack(spacing: 0) {
                    L05AlbMedalStage(badge: badge, index: min(max(l05.badgeIndex, 0), L05Badges.current.count - 1), state: state)
                    L05Text(copy: badge.name, style: .title3, weight: .bold, align: .center)
                        .padding(.horizontal, CheinSpace.side)
                    L05Text(copy: badge.rarity, style: .subhead, color: CheinColor.textSecondary, align: .center)
                        .padding(.top, CheinRadius.xs * 0.625)
                        .padding(.horizontal, CheinSpace.side)
                    L05Text(copy: hint, style: .caption, color: CheinColor.textTertiary, align: .center)
                        .accessibilityHidden(interactive)
                        .padding(.top, CheinRadius.s)
                        .padding(.bottom, CheinSpace.titleToContent)
                        .padding(.horizontal, CheinSpace.side)
                    if interactive {
                        HStack(spacing: CheinRadius.s) {
                            L05HitButton(haptic: .medium) { share = true } label: {
                                HStack(spacing: CheinRadius.xs) {
                                    Image(systemName: "square.and.arrow.up")
                                    Text(CheinCopy(zh: "分享", en: "Share").text(lang))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .padding(.horizontal, CheinSpace.side)
                                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                                .background(CheinColor.secondaryFill, in: Capsule())
                            }
                            // Nothing is written to Photos here, so the save stays in previews only.
                            if CheinData.samplesAllowed {
                                L05BusyButton(title: CheinCopy(zh: "保存图片", en: "Save image"), kind: .secondary) {
                                    toast = CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
                                }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    private var hint: CheinCopy {
        switch state {
        case "loading": CheinCopy(zh: "正在准备 3D 徽章…", en: "Preparing 3D badge…")
        case "fallback": CheinCopy(zh: "静态预览", en: "Static preview")
        case _ where systemReduce || state == "reduced":
            CheinCopy(zh: "已减少动态效果，点一下翻面", en: "Reduced motion on. Tap to flip.")
        default: CheinCopy(zh: "点一下转一圈，左右拖动", en: "Tap to spin once, drag left or right")
        }
    }
}

/// §stage3d (320 pt, perspective) holding the gold medal (§medal3d, 200 pt): intro spin to 360° after 300 ms (1.6 s
/// spring), drag follows the finger (0.8°/pt), release settles on the projected face (180° steps), a tap spins one full turn.
private struct L05AlbMedalStage: View {
    let badge: L05Badge
    /// Index into `L05Badges.current` (the live pin, when the wall sent one, is the medal face).
    let index: Int
    let state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var systemReduce
    @State private var angle = 0.0
    @State private var base = 0.0
    @State private var dragging = false
    @State private var moved = false
    @State private var introTask: Task<Void, Never>?
    @State private var faceIndex = 0
    @State private var faceTick = 0

    private var still: Bool { systemReduce || state == "reduced" }
    private var stageHeight: CGFloat { CheinSpace.rowHeight * 5 + CheinRadius.xs + 2 }
    private var medalSide: CGFloat { CheinSpace.rowHeight * 3 + CheinRadius.s + 2 }

    var body: some View {
        Group {
            switch state {
            case "loading":
                L05AlbBone(radius: medalSide / 2)
                    .frame(width: medalSide, height: medalSide)
            case "fallback":
                L05AlbPin(badge: badge, index: index, glyphScale: 80.0 / 28.0)
                    .frame(width: medalSide * 1.1, height: medalSide * 1.1)
            default:
                target
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(badge.name.text(lang)))
                    .accessibilityValue(Text(face.text(lang)))
                    .accessibilityHint(Text(CheinCopy(zh: "点一下翻面", en: "Tap to flip").text(lang)))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { flip() }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: stageHeight)
        .cheinHaptic(.medium, trigger: faceTick)
        .onAppear(perform: intro)
        .onChange(of: still) { _, reduced in
            guard reduced else { return }
            introTask?.cancel()
            dragging = false
            angle = (angle / 180).rounded() * 180
        }
        .onDisappear { introTask?.cancel() }
    }

    @ViewBuilder private var target: some View {
        let stage = medal
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            // The turn starts away from the screen edges, so the edge swipe back stays the system's.
            .padding(.horizontal, CheinSpace.sectionTop)
        if still {
            Button { flip() } label: { stage }
                .buttonStyle(L05AlbPress())
        } else {
            stage.gesture(drag)
        }
    }

    private var face: CheinCopy {
        let back = Int((angle / 180).rounded()) % 2 != 0
        return back
            ? CheinCopy(zh: "背面，CHEIN，\(badge.meta.zh)", en: "Back, CHEIN, \(badge.meta.en)")
            : CheinCopy(zh: "正面，\(badge.glyph)", en: "Front, \(badge.glyph)")
    }

    private func flip() {
        introTask?.cancel()
        withAnimation(turn()) { angle = ((angle / 180).rounded() + 1) * 180 }
    }

    private var medal: some View {
        ZStack {
            front.modifier(L05AlbSpin(angle: angle, back: false))
            reverse.modifier(L05AlbSpin(angle: angle, back: true))
        }
        .frame(width: medalSide, height: medalSide)
    }

    @ViewBuilder
    private var front: some View {
        if L05AlbBadgeArt.picture(index) != nil {
            // `.f` with a pin: #1c1c1e face, no gold, the pin at 78 %. The wall's own picture view, so a server picture
            // that does not load falls back to the pin or the letter disc here too, not to a grey photo symbol.
            ZStack {
                CheinColor.surface
                L05AlbPin(badge: badge, index: index, glyphScale: 72.0 / 28.0)
                    .padding(medalSide * 0.11)
            }
            .clipShape(Circle())
        } else {
            goldFront
        }
    }

    private var goldFront: some View {
        ZStack {
            CheinColor.primaryText
            RadialGradient(
                stops: [
                    .init(color: CheinColor.primaryFill, location: 0),
                    .init(color: CheinColor.warning, location: 0.45),
                    .init(color: CheinColor.warning.opacity(0.5), location: 1)
                ],
                center: UnitPoint(x: 0.35, y: 0.3),
                startRadius: 0,
                // CSS `radial-gradient(circle at 35% 30%, …)` runs to the farthest corner: √(0.65² + 0.7²) ≈ 0.96 of the side.
                endRadius: medalSide * 0.96
            )
            .hueRotation(.degrees(8))
            Circle()
                .strokeBorder(CheinColor.primaryFill.opacity(0.25), lineWidth: CheinRadius.xs + 2)
            Text(badge.glyph)
                .font(.chein(.largeTitle, weight: .heavy))
                .scaleEffect(72.0 / 34.0)
                .foregroundStyle(CheinColor.primaryText.opacity(0.68))
        }
        .clipShape(Circle())
        .shadow(color: CheinColor.primaryText.opacity(0.6), radius: CheinSpace.sectionTop, y: CheinSpace.sectionTop)
    }

    private var reverse: some View {
        ZStack {
            L05AlbSilver()
            VStack(spacing: 0) {
                L05AlbCoinText(text: "CHEIN")
                L05AlbCoinText(text: badge.meta.text(lang))
            }
            .padding(CheinSpace.side)
        }
        .clipShape(Circle())
    }

    private func turn(velocity: CGFloat = 0) -> Animation? {
        guard !still else { return nil }
        if velocity == 0 { return CheinMotion.pop.speed(0.6) }
        return L05Feel.spring(response: 0.36 / 0.6, dampingFraction: 0.78, velocity: velocity)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !dragging {
                    dragging = true
                    moved = false
                    base = angle
                    faceIndex = Int((angle / 180).rounded())
                    introTask?.cancel()
                }
                if abs(value.translation.width) > 4 { moved = true }
                let next = base + Double(value.translation.width) * 0.8
                let face = Int((next / 180).rounded())
                if face != faceIndex {
                    faceIndex = face
                    faceTick += 1
                }
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) { angle = next }
            }
            .onEnded { value in
                dragging = false
                if moved {
                    let projected = base + Double(value.predictedEndTranslation.width) * 0.8
                    let velocity = value.velocity.width * 0.8
                    withAnimation(turn(velocity: velocity)) { angle = (projected / 180).rounded() * 180 }
                } else {
                    spin()
                }
                moved = false
            }
    }

    private func spin() {
        withAnimation(turn()) { angle += 360 }
    }

    private func intro() {
        guard state == "normal", !systemReduce else { return }
        introTask?.cancel()
        introTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled, !dragging else { return }
            withAnimation(CheinMotion.pop.speed(0.35)) { angle = 360 }
        }
    }
}
