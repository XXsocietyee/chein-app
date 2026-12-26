import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

// p3-object-cards: the object pile (drop / gathered), category filter sheet, object coin sheet, layered rename sheet.
// Prototype: proto/pages/roam-journey/p3.js.

struct ObjectCardsPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var sheet: ObjectSheet?
    @State private var toast: CheinCopy?
    /// Live cards for `liveFilter` (nil = prototype samples).
    @State private var liveObjects: [L05Object]?
    @State private var liveFilter = "all"
    /// The category of the pile on screen: a category that cannot be read goes back to it.
    @State private var shownFilter = "all"

    private var shown: String { L05AlbRead.shown(state, live: L05JourneyLive.data != nil, read: liveObjects != nil) }

    /// 聚成一团 wherever more than one object lies on the pile, also in one category.
    private var gathers: Bool {
        if liveObjects == nil { return shown == "normal" || shown == "gathered" }
        return objects.count > 1 && ["normal", "gathered", "filtered"].contains(shown)
    }

    private var filterKey: String {
        if liveObjects != nil || L05JourneyLive.data != nil { return liveFilter }
        if state == "filtered" { return "food" }
        if state == "filtered-empty" { return "daily" }
        return "all"
    }
    private var filterName: CheinCopy {
        L05Objects.categories.first { $0.key == filterKey }?.name ?? CheinCopy(zh: "全部", en: "All")
    }
    private var objects: [L05Object] {
        if let liveObjects { return liveObjects }
        if L05JourneyLive.data != nil { return [] }
        if state == "filtered" { return L05Objects.all.filter { $0.key == "food" } }
        return L05Objects.all
    }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "收集册", en: "Collection")) {
            VStack(spacing: 0) {
                AlbumChips(active: "object") { tools }
                ZStack(alignment: .top) {
                    stateBody
                        .id(shown)
                        .transition(.opacity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .animation(reduce ? nil : CheinMotion.glass, value: shown)
            }
        }
        .accessibilityHidden(sheet != nil)
        .overlay {
            if case .categories = sheet {
                // Close leading and 分类 in the middle, as in the approved sheet.
                L05DragSheet(full: false, title: CheinCopy(zh: "分类", en: "Category"), onDismiss: { sheet = nil }) {
                    L05AlbCategorySheet(current: filterKey) { key in
                        if L05JourneyLive.data != nil {
                            liveFilter = key
                            Task { await load() }
                        } else if key == "all" { state = "normal" }
                        else if key == "food" { state = "filtered" }
                        else { state = "filtered-empty" }
                    }
                }
            } else if sheet != nil {
                ObjectSheetStack(sheet: $sheet, fault: renameFault) { message in
                    // A live rename updated the cached card; show the saved title on the pile.
                    if let current = liveObjects {
                        liveObjects = current.map { L05Objects.find($0.id) ?? $0 }
                    }
                    toast = message
                }
                    .transition(.opacity)
            }
        }
        .l05Toast($toast)
        .task { await load(refreshing: L05AlbRead.keeps(state, read: liveObjects != nil)) }
        // The saved sign-in came back after the page opened, or another account signed in.
        .onChange(of: accountEpoch) { _, _ in
            forget()
            Task { await load() }
        }
        .onAppear { showRenameFault() }
        .onChange(of: state) { _, _ in showRenameFault() }
    }

    private var accountEpoch: Int { L05JourneyLive.data?.l05AccountEpoch ?? 0 }

    /// Nothing of the account that left stays on the pile or in the sheets.
    private func forget() {
        sheet = nil
        liveObjects = nil
        liveFilter = "all"
        shownFilter = "all"
        L05JourneyLiveCache.objects = []
    }

    private var renameFault: CheinCopy? {
        switch state {
        case "rename-fail":
            return RenameSheet.refusalLine(nil)
        case "rename-net":
            return RenameSheet.offline
        default:
            return nil
        }
    }

    private func showRenameFault() {
        guard renameFault != nil else { return }
        if case .rename = sheet { return }
        sheet = .rename(L05Objects.all.first?.id ?? "o1")
    }

    /// Live: the latest cards in `liveFilter`. Signed out → `signed-out`; 403 → `no-permission`;
    /// nothing → `empty` (all) or `filtered-empty` (one category).
    /// `refreshing`: pull to refresh, which keeps the shown pile (and 聚成一团) while reading and after a failed read.
    private func load(refreshing: Bool = false) async {
        guard let data = L05JourneyLive.data else { return }
        guard data.l05IsSignedIn else {
            forget()
            state = "signed-out"
            return
        }
        let filter = liveFilter
        if !refreshing { state = "loading" }
        let epoch = accountEpoch
        let result = await data.l05Objects(category: filter)
        // Another category, left while reading (the page reads again when it comes back), or the account before.
        guard filter == liveFilter, epoch == accountEpoch, !Task.isCancelled else { return }
        switch result {
        case .loaded(let value):
            let cards = value.objects.enumerated().map { L05JourneyLive.object($0.element, index: $0.offset) }
            L05JourneyLiveCache.objects = cards
            liveObjects = cards
            shownFilter = filter
            if cards.isEmpty {
                state = filter == "all" ? "empty" : "filtered-empty"
            } else if !(refreshing && state == "gathered") {
                state = filter == "all" ? "normal" : "filtered"
            }
        case .empty:
            L05JourneyLiveCache.objects = []
            liveObjects = []
            shownFilter = filter
            state = filter == "all" ? "empty" : "filtered-empty"
        case .failed(let message):
            let failed: String = L05JourneyLive.failedState(message)
            if refreshing, liveObjects != nil, failed == "error" {
                toast = CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")
                return
            }
            if failed == "error", filter != shownFilter, liveObjects?.isEmpty == false {
                // Another category failed: the pile and its category stay, with 这一类加载失败.
                liveFilter = shownFilter
                state = "cat-failed"
                return
            }
            state = failed
        case .loading:
            if !refreshing { state = "loading" }
        }
    }

    private func retry() {
        Task { await load() }
    }

    /// §ahtools: category pill (white once filtered) + the 聚成一团 sparkle pill (white while gathered).
    private var tools: some View {
        HStack(spacing: CheinRadius.xs) {
            L05AlbTap(scale: 0.96) { sheet = .categories } label: {
                HStack(spacing: CheinRadius.xs * 0.75) {
                    CheinPicture(L05Pic.category(filterKey), mode: .fit)
                        .frame(width: CheinSpace.side + 2, height: CheinSpace.side + 2)
                    Text(filterName.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(filterKey == "all" ? CheinColor.textPrimary : CheinColor.primaryText)
                .padding(.horizontal, CheinRadius.s + 2)
                .frame(minHeight: CheinSpace.titleToContent + CheinRadius.xs)
                .background(filterKey == "all" ? CheinColor.secondaryFill : CheinColor.primaryFill, in: Capsule())
                .frame(minHeight: CheinSpace.hit)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(Text(CheinCopy(zh: "分类：\(filterName.zh)", en: "Category: \(filterName.en)").text(lang)))
            if gathers {
                L05AlbTap(scale: 0.96) {
                    let spread = liveObjects != nil && liveFilter != "all" ? "filtered" : "normal"
                    state = state == "gathered" ? spread : "gathered"
                } label: {
                    Image(systemName: "sparkles")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(state == "gathered" ? CheinColor.primaryText : CheinColor.textPrimary)
                        .padding(.horizontal, CheinRadius.s + 2)
                        .frame(minHeight: CheinSpace.titleToContent + CheinRadius.xs)
                        .background(state == "gathered" ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                        .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text(CheinCopy(zh: "聚成一团", en: "Gather").text(lang)))
                .accessibilityAddTraits(state == "gathered" ? .isSelected : [])
            }
        }
    }

    @ViewBuilder
    private var stateBody: some View {
        switch shown {
        case "signed-out":
            ScrollView {
                L05Status(symbol: "person", title: CheinCopy(zh: "登录后查看自己的册子", en: "Sign in to view your album"), actionTitle: CheinCopy(zh: "去登录", en: "Sign in"), boxed: true) {
                    l05.open(CheinLink.to("login"))
                }
            }
        case "no-permission":
            ScrollView {
                L05Status(symbol: "lock", title: CheinCopy(zh: "当前身份不能查看", en: "Your current role can't view this"), boxed: true)
            }
        case "error":
            ScrollView {
                // `.fill` keeps the halo tile: the p3-object-cards@error reference shows it above the going-back line.
                // The live page never goes back by itself, so it does not say so: it offers 重试 for the same category.
                let live = L05JourneyLive.data != nil
                L05Status(
                    symbol: "exclamationmark.triangle.fill",
                    title: CheinCopy(zh: "藏品册无法打开", en: "Couldn’t open the collection"),
                    detail: live ? nil : CheinCopy(zh: "正在返回…", en: "Going back…"),
                    actionTitle: live ? CheinCopy(zh: "重试", en: "Retry") : nil,
                    action: live ? { retry() } : nil,
                    boxed: true
                )
            }
        case "loading":
            ScrollView { L05AlbSkeletonCards() }
                .scrollDisabled(true)
                .accessibilityElement()
                .accessibilityLabel(Text(CheinCopy(zh: "正在加载藏品", en: "Loading collectibles").text(lang)))
        case "empty", "filtered-empty":
            ScrollView {
                ZStack(alignment: .top) {
                    L05AlbGround()
                    L05Status(
                        symbol: "bag",
                        title: state == "empty"
                            ? CheinCopy(zh: "还没有收过东西", en: "You haven't collected anything yet")
                            : CheinCopy(zh: "这一类还没收过东西", en: "You haven't collected anything in this category yet"),
                        boxed: true
                    )
                }
                // At least the pile's height; taller when the empty text grows.
                .frame(minHeight: L05AlbPile.height)
                .padding(.horizontal, CheinSpace.side)
            }
            .refreshable { await load(refreshing: true) }
        default:
            ScrollView {
                VStack(spacing: CheinRadius.xs) {
                    if state == "cat-failed" {
                        L05NoteBanner(
                            copy: CheinCopy(zh: "这一类加载失败，请重试", en: "Couldn't load this category. Please try again."),
                            tone: CheinColor.warning
                        )
                    }
                    L05AlbPile(objects: objects, gathered: state == "gathered") { sheet = .card($0.id) }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            // Cards come from the server: pull to read them again (the pile stays while reading).
            .refreshable { await load(refreshing: true) }
        }
    }
}

/// §ground: hairline 30 pt above the pile's bottom.
private struct L05AlbGround: View {
    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.15))
                .frame(height: 1)
                .padding(.bottom, CheinSpace.sectionTop)
        }
        .accessibilityHidden(true)
    }
}

/// Where the objects of the pile lie (proto `pileSpots`), in the prototype's 370 pt width.
enum L05AlbPileSpots {
    /// Rows of four that fit above the ground in the pile's own 520 pt.
    private static let rows = 6
    private static let step: CGFloat = 70

    /// Height the pile grows by for more than 24 objects: the app reads up to 200, and the later rows lay above the
    /// clipped top, where nobody could see or open them. Gathered objects need no more room.
    static func extra(count: Int, gathered: Bool) -> CGFloat {
        guard !gathered else { return 0 }
        return CGFloat(max(0, (count + 3) / 4 - rows)) * step
    }

    static func spot(_ index: Int, count: Int, gathered: Bool) -> (x: CGFloat, y: CGFloat, turn: Double) {
        if gathered {
            let x = 130 + CGFloat((index * 13) % 40) - 20
            let y = 200 + CGFloat((index * 17) % 40) - 20
            return (x, y, Double(index * 51))
        }
        let x = 10 + CGFloat((index * 97) % 260)
        let y = 400 + extra(count: count, gathered: false) - CGFloat(index / 4) * step - CGFloat((index * 31) % 30)
        return (x, y, Double((index * 53) % 50) - 25)
    }

    /// 0.12 s from object to object; from the 13th on they fall together, so a full pile lies after 1.5 s.
    static func delay(_ index: Int) -> Double { Double(min(index, 12)) * 0.12 }
}

/// §pile (520 pt, clipped; taller for more than 24 objects). Objects drop from 120 pt above the pile, rotated −40°, with a 0.12 s stagger
/// (rjdrop 0.9 s overshoot) onto `x = 10 + (i·97 % 260)`, `y = 400 − ⌊i/4⌋·70 − (i·31 % 30)`, `r = (i·53 % 50) − 25`;
/// gathered: `x = 130 ± 20`, `y = 200 ± 20`, `r = i·51`.
private struct L05AlbPile: View {
    let objects: [L05Object]
    let gathered: Bool
    var tap: (L05Object) -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var dropped = false

    static var height: CGFloat { CheinSpace.rowHeight * 8 + CheinSpace.titleToContent }
    /// The pile's width in the prototype (402 − 2 × 16).
    private let canvas: CGFloat = 370
    private var tile: CGFloat { CheinSpace.rowHeight + CheinSpace.titleToContent - 2 }

    var body: some View {
        GeometryReader { geo in
            let scale = min(1, geo.size.width / canvas)
            ZStack(alignment: .topLeading) {
                L05AlbGround()
                    .frame(width: geo.size.width, height: geo.size.height)
                ForEach(Array(objects.enumerated()), id: \.element.id) { index, object in
                    let place = L05AlbPileSpots.spot(index, count: objects.count, gathered: gathered)
                    let down = dropped || reduce
                    L05AlbTap(scale: 0.92) { tap(object) } label: {
                        L05AlbObjectArt(object: object)
                            .frame(width: tile, height: tile)
                    }
                    .rotationEffect(.degrees(down ? place.turn : -40))
                    .offset(x: place.x * scale, y: down ? place.y : -(tile + CheinSpace.side * 2.25))
                    .zIndex(Double(index))
                    .animation(reduce ? nil : CheinMotion.pop.speed(0.55).delay(L05AlbPileSpots.delay(index)), value: dropped)
                    .accessibilityLabel(Text(object.title.text(lang)))
                }
            }
        }
        .frame(height: Self.height + L05AlbPileSpots.extra(count: objects.count, gathered: gathered))
        .clipped()
        .onAppear { dropped = true }
    }
}

/// `.§obj img`: the object's own picture (`RJ.objects[i].img`, cat-*.png), `object-fit:contain`, 0 8 10 / .6 drop shadow.
private struct L05AlbObjectArt: View {
    let object: L05Object

    var body: some View {
        L05JourneyPicture(path: object.picture, mode: .fit)
            .shadow(color: CheinColor.primaryText.opacity(0.6), radius: CheinRadius.xs * 0.625, y: CheinRadius.xs)
    }
}

/// cats sheet: 分类 + 3-column grid of category tiles.
private struct L05AlbCategorySheet: View {
    let current: String
    var pick: (String) -> Void
    @Environment(\.l05DismissSheet) private var dismissSheet
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: typeSize.isAccessibilitySize ? 1 : 3), spacing: CheinRadius.xs) {
            ForEach(L05Objects.categories) { category in
                tile(category)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs)
        .padding(.bottom, CheinRadius.s)
        // The kit body: the sheet is as tall as the nine tiles, and scrolls when the text outgrows it.
        .cheinSheetBody()
    }

    private func tile(_ category: L05Category) -> some View {
        let on = category.key == current
        return L05AlbTap(scale: 0.96) {
            pick(category.key)
            dismissSheet()
        } label: {
            VStack(spacing: CheinRadius.xs * 0.75) {
                CheinPicture(category.picture, mode: .fit)
                    .frame(width: CheinSpace.sectionTop + CheinRadius.xs - 1, height: CheinSpace.sectionTop + CheinRadius.xs - 1)
                L05Text(copy: category.name, style: .footnote, color: on ? CheinColor.primaryText : CheinColor.textPrimary, align: .center)
            }
            .padding(.vertical, CheinRadius.s)
            .padding(.horizontal, CheinRadius.xs * 0.75)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
            .background(on ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.s))
        }
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct ObjectDetailSheet: View {
    let object: L05Object
    var rename: () -> Void
    /// Closes the whole sheet stack (prototype `run()` closes overlays before a push).
    var leave: () -> Void = {}
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var angle = 0.0

    private var coin: CGFloat { CheinSpace.rowHeight * 3 - 6 }

    /// What VoiceOver says of the coin: the side that shows, and the place written on the back.
    private var side: CheinCopy {
        guard Int((angle / 180).rounded()) % 2 != 0 else { return CheinCopy(zh: "正面", en: "Front") }
        guard !object.place.zh.isEmpty else { return CheinCopy(zh: "背面", en: "Back") }
        return CheinCopy(zh: "背面，\(object.place.zh)", en: "Back, \(object.place.en)")
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: CheinRadius.xs) {
                L05AlbTap(scale: 0.96) {
                    withAnimation(reduce ? nil : CheinMotion.pop.speed(0.6)) { angle += 180 }
                } label: {
                    ZStack {
                        face.modifier(L05AlbSpin(angle: angle, back: false))
                        reverse.modifier(L05AlbSpin(angle: angle, back: true))
                    }
                    .frame(width: coin, height: coin)
                    .contentShape(Circle())
                }
                .accessibilityLabel(Text(object.title.text(lang)))
                .accessibilityValue(Text(side.text(lang)))
                .accessibilityHint(Text(CheinCopy(zh: "点一下翻面", en: "Tap to flip").text(lang)))
                L05Text(copy: CheinCopy(zh: "点一下翻面", en: "Tap to flip"), style: .caption, color: CheinColor.textTertiary, align: .center)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, CheinRadius.s + 2)
            .padding(.bottom, CheinRadius.s + 2)
            L05Group {
                L05HitButton(action: rename) {
                    row(symbol: "pencil", tone: CheinPaper.leadWell, title: CheinCopy(zh: "名称", en: "Name"), value: object.title)
                }
                .accessibilityHint(Text(CheinCopy(zh: "改名", en: "Rename").text(lang)))
                if !object.category.zh.isEmpty {
                    divider
                    row(symbol: "line.3.horizontal.decrease", tone: CheinPaper.leadWell, title: CheinCopy(zh: "分类", en: "Category"), value: object.category)
                }
            }
            // A live card brings only the place's name, no place id: its 地点 row is plain text (no sample place
            // is ever opened), and the group is left out when the server sent no name.
            if CheinData.samplesAllowed || !object.place.zh.isEmpty {
                L05AlbGroupTitle(copy: CheinCopy(zh: "物品信息", en: "Item info"))
                    .padding(.top, -CheinSpace.cardGap)
                L05Group {
                    if CheinData.samplesAllowed {
                        L05HitButton {
                            leave()
                            l05.open(CheinLink.to("poi-detail?id=p1"))
                        } label: {
                            row(symbol: "mappin", tone: CheinPaper.leadWell, title: CheinCopy(zh: "地点", en: "Location"), value: object.place)
                        }
                    } else {
                        row(symbol: "mappin", tone: CheinPaper.leadWell, title: CheinCopy(zh: "地点", en: "Location"), value: object.place)
                            .accessibilityElement(children: .combine)
                    }
                }
            }
            if object.generating {
                L05Text(copy: CheinCopy(zh: "3D 生成中", en: "Generating 3D"), style: .caption, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, -CheinRadius.xs + 2)
            }
            Color.clear.frame(height: CheinRadius.s + CheinSpace.titleToContent)
        }
    }

    /// Front of the coin: radial #2a2a2e → #151517, the object at 70 %.
    private var face: some View {
        ZStack {
            RadialGradient(
                colors: [CheinColor.surface.opacity(0.95), CheinColor.ground],
                center: .center,
                startRadius: 0,
                endRadius: coin * 0.6
            )
            L05AlbObjectArt(object: object)
                .frame(width: coin * 0.7, height: coin * 0.7)
        }
        .clipShape(Circle())
    }

    private var reverse: some View {
        ZStack {
            L05AlbSilver()
            L05AlbCoinText(text: object.place.text(lang), lines: 4)
                .padding(CheinSpace.side)
        }
        .clipShape(Circle())
    }

    private var divider: some View {
        Rectangle()
            .fill(CheinColor.textTertiary.opacity(0.3))
            .frame(height: 0.5)
            .padding(.leading, CheinRadius.s + 2)
    }

    /// §ocrow: 52 pt, 14 pt inset, 26 pt tinted dot, value trailing in secondary ink.
    private func row(symbol: String, tone: Color, title: CheinCopy, value: CheinCopy) -> some View {
        HStack(spacing: CheinRadius.s) {
            Group {
                // p3.js 164: the place row has the HTML's drop pin (`I('pin')`), the kit's `CheinPin`.
                if symbol == "mappin" {
                    CheinPin(style: .caption)
                } else {
                    Image(systemName: symbol)
                        .font(.chein(.caption, weight: .bold))
                }
            }
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.titleToContent + 2, height: CheinSpace.titleToContent + 2)
                .background(tone, in: Circle())
                .accessibilityHidden(true)
            // At the accessibility sizes the value goes under its title.
            (typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))
                : AnyLayout(HStackLayout(spacing: CheinRadius.s))) {
                L05Text(copy: title, style: .subhead)
                if !typeSize.isAccessibilitySize { Spacer(minLength: CheinRadius.xs) }
                L05Text(copy: value, style: .subhead, color: CheinColor.textSecondary,
                        align: typeSize.isAccessibilitySize ? .leading : .trailing)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, CheinRadius.s + 2)
        .padding(.vertical, CheinRadius.xs / 2)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Whether the rename sheet of a running request is still open; the request outlives it.
@MainActor final class L05AlbRenameRun {
    var onScreen = true
}

struct RenameSheet: View {
    let object: L05Object
    var fault: CheinCopy? = nil
    var onDone: (CheinCopy) -> Void
    /// The answer came after the sheet was closed: what it said, without closing what is open now.
    var onLate: (CheinCopy) -> Void = { _ in }
    @Environment(\.cheinLang) private var lang
    @State private var name = ""
    @State private var note = ""
    @State private var hideFault = false
    @State private var saving = false
    @State private var saveTask: Task<Void, Never>?
    @State private var run = L05AlbRenameRun()
    @ScaledMetric(relativeTo: .caption) private var labelInset = CheinSpace.sectionTop
    private let fieldLabel = CheinCopy(zh: "卡名", en: "Card name")

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            L05SheetHeader(title: CheinCopy(zh: "改名", en: "Rename"))
            VStack(alignment: .leading, spacing: 0) {
                TextField(CheinCopy(zh: "给这张卡起个名字", en: "Name this card").text(lang), text: $name)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side + 2)
                    .padding(.top, labelInset)
                    .padding(.bottom, CheinRadius.s)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .background(message.isEmpty ? CheinColor.surface : CheinColor.destructive.opacity(0.2), in: CheinRadius.continuous(CheinRadius.card))
                    .overlay(alignment: .topLeading) {
                        L05Text(copy: fieldLabel, style: .caption, weight: .medium, color: CheinColor.textTertiary)
                            .padding(.leading, CheinSpace.side + 2)
                            .padding(.top, CheinRadius.xs + 2)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                    .accessibilityLabel(Text(fieldLabel.text(lang)))
                    .animation(CheinMotion.glass, value: message.isEmpty)
                    .disabled(saving)
                    // The return key saves, the same as 保存.
                    .submitLabel(.done)
                    .onSubmit { save() }
                    .onChange(of: name) { _, value in
                        if value.count > 64 {
                            name = String(value.prefix(64))
                            return
                        }
                        // The sheet prefills the card title; that fill is not the player clearing the error.
                        if value == object.title.text(lang) { return }
                        hideFault = true
                        if !note.isEmpty { note = "" }
                    }
                // `.field .hint`: the fault with its sign, the count right behind it.
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs / 2) {
                    if !message.isEmpty {
                        Image(systemName: "exclamationmark.circle")
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.destructive)
                            .accessibilityHidden(true)
                        Text(message)
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.destructive)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text("\(name.count)/64")
                        .font(.chein(.caption))
                        .foregroundStyle(message.isEmpty ? CheinColor.textTertiary : CheinColor.destructive)
                        .monospacedDigit()
                        .fixedSize()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinRadius.xs * 0.75)
                .padding(.top, CheinRadius.xs)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.s)
            L05AlbPillButton(title: CheinCopy(zh: "保存", en: "Save"), busy: saving) { save() }
                .padding(.horizontal, CheinSpace.side)
        }
        // The kit body: the sheet is as tall as the field and 保存, and a scroll closes the keyboard.
        .cheinSheetBody()
        .scrollDismissesKeyboard(.interactively)
        // No pull down while the new name is being sent.
        .interactiveDismissDisabled(saving)
        .onAppear {
            run.onScreen = true
            if name.isEmpty { name = object.title.text(lang) }
        }
        .onDisappear {
            run.onScreen = false
            // A live rename is not cut off: the server may have the new name already, and the card must show it.
            if L05JourneyLive.data == nil { saveTask?.cancel() }
        }
    }

    private var message: String {
        if !note.isEmpty { return note }
        guard !hideFault, let fault else { return "" }
        return fault.text(lang)
    }

    static let offline = CheinCopy(zh: "修改失败，请检查网络", en: "Couldn't rename. Check your connection.")

    /// The server explains a refusal in Chinese. The English page shows its own line then (as `L15ALive.serverCopy`).
    static func refusalLine(_ message: String?) -> CheinCopy {
        let own = CheinCopy(zh: "改名失败，请稍后重试", en: "Couldn't rename. Please try again later.")
        let sentence = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !sentence.isEmpty else { return own }
        let chinese: Bool = sentence.unicodeScalars.contains { scalar in
            (0x3400...0x4DBF).contains(scalar.value) || (0x4E00...0x9FFF).contains(scalar.value)
        }
        return CheinCopy(zh: sentence, en: chinese ? own.en : sentence)
    }

    private func save() {
        guard !saving else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            note = CheinCopy(zh: "名字不能为空", en: "Name can't be empty").text(lang)
            return
        }
        note = ""
        saving = true
        saveTask?.cancel()
        if let data = L05JourneyLive.data {
            let id = object.id
            let run = self.run
            let epoch = data.l05AccountEpoch
            let late = onLate
            saveTask = Task { @MainActor in
                let result = await data.l05RenameObject(id: id, title: trimmed)
                // Another account signed in meanwhile: the answer is not about its cards.
                guard epoch == data.l05AccountEpoch else { return }
                saving = false
                switch result {
                case .renamed(let saved):
                    L05JourneyLiveCache.objects = L05JourneyLiveCache.objects.map { item in
                        item.id == id ? L05JourneyLive.renamed(item, title: saved) : item
                    }
                    let done = CheinCopy(zh: "已改名为「\(saved)」", en: "Renamed to “\(saved)”")
                    if run.onScreen { onDone(done) } else { late(done) }
                case .dropped:
                    let dropped = Self.offline
                    if run.onScreen { note = dropped.text(lang) } else { late(dropped) }
                case .failed(let message):
                    let refused = Self.refusalLine(message)
                    if run.onScreen { note = refused.text(lang) } else { late(refused) }
                }
            }
            return
        }
        saveTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard !Task.isCancelled else { return }
            onDone(CheinCopy(zh: "已改名为「\(trimmed)」", en: "Renamed to “\(trimmed)”"))
        }
    }
}

fileprivate enum ObjectSheet: Identifiable {
    case categories
    case card(String)
    case rename(String)
    var id: String {
        switch self {
        case .categories: "categories"
        case .card(let id): "card-\(id)"
        case .rename(let id): "rename-\(id)"
        }
    }
}

/// Object sheet (D) with the rename sheet stacked on it; closing rename returns to the card, saving closes both.
private struct ObjectSheetStack: View {
    @Binding var sheet: ObjectSheet?
    var fault: CheinCopy? = nil
    var onToast: (CheinCopy) -> Void

    private var objectID: String? {
        switch sheet {
        case .card(let id), .rename(let id): id
        default: nil
        }
    }
    private var renameID: String? {
        if case .rename(let id) = sheet { return id }
        return nil
    }

    var body: some View {
        CheinSheetHost(kind: .tall, onClose: { sheet = nil }) {
            L05AlbTallSheet(title: objectID.flatMap { L05Objects.find($0)?.title } ?? CheinCopy(zh: "", en: "")) {
                ScrollView {
                    if let id = objectID, let object = L05Objects.find(id) {
                        ObjectDetailSheet(object: object, rename: { sheet = .rename(id) }, leave: { sheet = nil })
                    }
                }
            }
            .environment(\.l05DismissSheet, { sheet = nil })
            .overlay {
                if let id = renameID, let object = L05Objects.find(id) {
                    CheinSheetHost(kind: .medium, onClose: { sheet = .card(id) }) {
                        L05SheetNav(title: nil, onDismiss: { sheet = .card(id) }) {
                            RenameSheet(object: object, fault: fault, onDone: { outcome in
                                sheet = nil
                                onToast(outcome)
                            }, onLate: onToast)
                            .environment(\.l05DismissSheet, { sheet = .card(id) })
                        }
                    }
                }
            }
        }
    }
}
