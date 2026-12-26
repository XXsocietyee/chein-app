import SwiftUI
import CheinDesign
import CheinRoute

// p3-stamp-album (collage, fly-to-veil zoom, FAB) and p3-stamp-camera. Prototype: proto/pages/roam-journey/p3.js.

/// How one live stamp save ended.
public enum L05StampSaveAnswer: Sendable, Equatable {
    case saved(id: Int)
    /// The upload got no answer: nothing is in the album, the photo is kept.
    case noAnswer
    /// The create was sent and its answer is missing. The next save finishes it first, with the same key.
    case unconfirmed
    /// The server said no, with its sentence when it sent one.
    case refused(message: String?)
    case signedOut
    /// This phone could not keep its own record of the save, or not use the photo.
    case notStored
    /// The camera write is not available for this account or deployment.
    case unavailable
}

/// The app's `L05JourneyData` adds this: the album's own count, and a stamp save that says why it failed.
@MainActor public protocol L05StampAlbumData: AnyObject {
    /// `total` of the last album page the server sent (`l05Stamps`); nil before one and after a failed read.
    var l05StampTotal: Int? { get }
    func l05SaveStampAnswer(jpeg: Data, caption: String) async -> L05StampSaveAnswer
}

struct StampAlbumPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var openStamp: L05Stamp?
    @State private var veilOn = false
    /// Live album (nil = prototype samples), the last page read and whether more pages exist.
    @State private var liveStamps: [L05Stamp]?
    @State private var livePage = 0
    @State private var liveHasMore = false
    @State private var liveIDs: Set<String> = []
    /// How many stamps the album has by the server; the pages read so far can hold fewer.
    @State private var liveTotal: Int?
    private static let pageSize = 50

    private var shown: String { L05AlbRead.shown(state, live: L05JourneyLive.data != nil, read: liveStamps != nil) }
    private var collageStates: Bool { state == "normal" || state == "next-page" || state == "page-failed" }
    /// The collage (and its FAB) draws only live stamps. The approved p3.js `normal` is the 还没有邮票 fill and
    /// `next-page` / `page-failed` are their caption alone, so the review host shows exactly that.
    private var showsCollage: Bool { collageStates && !(liveStamps ?? []).isEmpty }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "收集册", en: "Collection")) {
            VStack(spacing: 0) {
                AlbumChips(active: "stamp") { EmptyView() }
                // proto passport.js entry: 季节印章 · 新 → passport-sets (review host only; season stamps are Debug-only, owner #52).
                if state == "normal" && !showsCollage && L05Recap.samples("passport-sets") {
                    L05SeasonEntry { l05.open("passport-sets") }
                }
                ZStack(alignment: .top) {
                    stateBody
                        // The collage is one view while the next page is read: a new identity per state threw the
                        // player back to the first stamp.
                        .id(showsCollage ? "collage" : shown)
                        .transition(.opacity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .animation(reduce ? nil : CheinMotion.glass, value: shown)
            }
            .overlay(alignment: .bottomTrailing) {
                if showsCollage && CheinCityStampGate.isOpen { fab }
            }
            .ignoresSafeArea(.container, edges: showsCollage ? .bottom : [])
        }
        .accessibilityHidden(openStamp != nil)
        .overlay { veil }
        // The open stamp covers the page: the edge swipe must not pop the album under it (lane-back-1224).
        .cheinSystemSwipeBack(openStamp != nil ? false : nil)
        // Back from the camera or another page it reads the first page behind what is shown.
        .task { await loadFirst(refreshing: L05AlbRead.keeps(state, read: liveStamps != nil)) }
        // The saved sign-in came back after the page opened, or another account signed in.
        .onChange(of: accountEpoch) { _, _ in
            forget()
            Task { await loadFirst() }
        }
    }

    private var accountEpoch: Int { L05JourneyLive.data?.l05AccountEpoch ?? 0 }

    /// Nothing of the account that left stays in the album or open over it.
    private func forget() {
        openStamp = nil
        veilOn = false
        liveStamps = nil
        liveIDs = []
        liveTotal = nil
        livePage = 0
        liveHasMore = false
    }

    /// Live: page 1 of the album. Signed out → `signed-out`; 403 → `no-permission`; nothing → `empty`.
    /// `refreshing`: pull to refresh, which keeps the shown stamps while reading and after a failed read.
    private func loadFirst(refreshing: Bool = false) async {
        guard let data = L05JourneyLive.data else { return }
        guard data.l05IsSignedIn else {
            forget()
            state = "signed-out"
            return
        }
        if !refreshing { state = "loading" }
        let epoch = accountEpoch
        let first = await L05AlbStampPages.read(from: 1) { await data.l05Stamps(page: $0, pageSize: Self.pageSize) }
        // Left while reading (the page reads again when it comes back), or the answer of the account before.
        guard epoch == accountEpoch, !Task.isCancelled else { return }
        switch first.answer {
        case .loaded(let value):
            let stamps = value.stamps.enumerated().map { L05JourneyLive.stamp($0.element, index: $0.offset) }
            liveStamps = stamps
            liveIDs = Set(value.stamps.map { $0.id })
            liveTotal = (data as? L05StampAlbumData)?.l05StampTotal
            livePage = first.page
            liveHasMore = value.hasMore
            state = stamps.isEmpty ? "empty" : "normal"
        case .empty:
            liveStamps = []
            liveHasMore = false
            state = "empty"
        case .failed(let message):
            let failed: String = L05JourneyLive.failedState(message)
            if refreshing, liveStamps != nil, failed == "error" {
                l05.notice(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again"))
                return
            }
            state = failed
        case .loading:
            if !refreshing { state = "loading" }
        }
    }

    /// Live: the next page (`next-page` while reading, `page-failed` with tap-to-retry on failure).
    private func loadMore() {
        guard let data = L05JourneyLive.data, liveHasMore, state == "normal" || state == "page-failed" else { return }
        let current: [L05Stamp] = liveStamps ?? []
        let next = livePage + 1
        state = "next-page"
        let epoch = accountEpoch
        Task { @MainActor in
            let read = await L05AlbStampPages.read(from: next) { await data.l05Stamps(page: $0, pageSize: Self.pageSize) }
            // Another account signed in, or the first page was read again meanwhile: this answer belongs to neither.
            guard epoch == accountEpoch, state == "next-page" else { return }
            switch read.answer {
            case .loaded(let value):
                var seen: Set<String> = liveIDs
                var merged: [L05Stamp] = current
                for item in value.stamps where !seen.contains(item.id) {
                    seen.insert(item.id)
                    merged.append(L05JourneyLive.stamp(item, index: merged.count))
                }
                liveStamps = merged
                liveIDs = seen
                liveTotal = (data as? L05StampAlbumData)?.l05StampTotal
                livePage = read.page
                liveHasMore = value.hasMore
                state = "normal"
            case .empty:
                liveHasMore = false
                state = "normal"
            case .failed(let message):
                let mapped = L05JourneyLive.failedState(message)
                state = mapped == "error" ? "page-failed" : mapped
            case .loading:
                break
            }
        }
    }

    private func retryFirst() {
        if L05JourneyLive.data != nil {
            Task { await loadFirst() }
        } else {
            state = "normal"
        }
    }

    private func retryPage() {
        if L05JourneyLive.data != nil {
            loadMore()
        } else {
            state = "normal"
        }
    }

    @ViewBuilder
    private var stateBody: some View {
        switch shown {
        case "signed-out":
            ScrollView {
                L05AlbFill(title: CheinCopy(zh: "登录后查看自己的册子", en: "Sign in to view your album"), actionTitle: CheinCopy(zh: "去登录", en: "Sign in")) {
                    l05.open(CheinLink.to("login"))
                }
            }
        case "no-permission":
            ScrollView {
                L05AlbFill(title: CheinCopy(zh: "当前身份不能查看", en: "Your current role can't view this"))
            }
        case "error":
            ScrollView {
                L05AlbArt(title: CheinCopy(zh: "集邮册无法打开", en: "Can't open the stamp album"), symbol: "exclamationmark.triangle", actionTitle: CheinCopy(zh: "重新载入", en: "Reload"), busy: true) {
                    retryFirst()
                }
            }
        case "loading":
            ScrollView { L05AlbStampSkeleton() }
                .scrollDisabled(true)
                .accessibilityElement()
                .accessibilityLabel(Text(CheinCopy(zh: "正在加载邮票", en: "Loading stamps").text(lang)))
        case _ where showsCollage:
            ScrollView {
                L05AlbCollage(
                    stamps: liveStamps ?? [],
                    total: L05AlbStampPages.count(read: (liveStamps ?? []).count, total: liveTotal),
                    state: state,
                    page: livePage,
                    hidden: openStamp?.id,
                    retry: retryPage,
                    fly: present,
                    more: liveHasMore ? { loadMore() } : nil
                )
            }
            // Stamps come from the server: pull to read the first page again (the collage stays while reading).
            .refreshable { if state == "normal" { await loadFirst(refreshing: true) } }
        case "next-page":
            ScrollView {
                L05Text(copy: CheinCopy(zh: "正在读取下一页", en: "Loading next page"), style: .caption, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinSpace.titleToContent)
            }
        case "page-failed":
            ScrollView {
                L05HitButton(action: retryPage) {
                    L05Text(copy: CheinCopy(zh: "这一页加载失败 · 点此重试", en: "Couldn't load this page · Tap to retry"), style: .caption, color: CheinColor.textTertiary, align: .center)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                }
                .padding(.top, CheinSpace.titleToContent - (CheinSpace.hit - CheinSpace.side) / 2)
            }
        default:
            // `empty`, and `normal` with no stamps: plainFill('还没有邮票', '打开集邮相机'). The camera entry follows
            // `CheinCityStampGate.isOpen`: where stamps cannot be written there is no 打开集邮相机.
            ScrollView {
                L05AlbFill(title: CheinCopy(zh: "还没有邮票", en: "No stamps yet"),
                           actionTitle: CheinCityStampGate.isOpen ? CheinCopy(zh: "打开集邮相机", en: "Open stamp camera") : nil) {
                    l05.open(CheinLink.to("p3-stamp-camera"))
                }
            }
            .refreshable { if state == "empty" || state == "normal" { await loadFirst(refreshing: true) } }
        }
    }

    /// §fab: 52 pt white disc, 20 pt from the trailing edge, 40 pt from the bottom, presses to 0.9.
    private var fab: some View {
        L05AlbTap(scale: 0.9, haptic: .medium) { l05.open(CheinLink.to("p3-stamp-camera")) } label: {
            Image(systemName: "plus")
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Circle())
                .shadow(color: CheinColor.primaryText.opacity(0.5), radius: CheinRadius.s, y: CheinRadius.xs)
        }
        .padding(.trailing, CheinSpace.side + CheinRadius.xs / 2)
        .padding(.bottom, CheinSpace.sectionTop + CheinRadius.xs + 2)
        .accessibilityLabel(Text(CheinCopy(zh: "打开集邮相机", en: "Open stamp camera").text(lang)))
    }

    /// §veil: 82 % black fades in (0.3 s) while the stamp springs from scale 0.5 / −8° to rest; any tap closes it.
    @ViewBuilder
    private var veil: some View {
        if let stamp = openStamp {
            ZStack {
                CheinColor.primaryText.opacity(veilOn ? 0.82 : 0)
                    .animation(reduce ? nil : CheinMotion.glass, value: veilOn)
                    .ignoresSafeArea()
                VStack(spacing: CheinRadius.s) {
                    L05AlbPerf(picture: stamp.remote)
                        .frame(width: CheinSpace.rowHeight * 4 + CheinRadius.s, height: CheinSpace.rowHeight * 5 + CheinRadius.xs + 2)
                        .rotationEffect(.degrees(-3))
                    L05Text(copy: stamp.place, style: .body, weight: .bold, align: .center)
                    L05Text(
                        copy: Self.veilLine(date: stamp.date),
                        style: .caption,
                        color: CheinColor.textSecondary,
                        align: .center
                    )
                }
                .padding(CheinSpace.side)
                .scaleEffect(veilOn ? 1 : 0.5)
                .rotationEffect(.degrees(veilOn ? 0 : -8))
                .opacity(veilOn ? 1 : 0)
                .animation(reduce ? nil : CheinMotion.pop.speed(0.8), value: veilOn)
            }
            .contentShape(Rectangle())
            .onTapGesture { closeVeil() }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(Text(CheinCopy(
                zh: "关闭邮票预览，\(stamp.place.zh)" + (stamp.date.isEmpty ? "" : "，\(stamp.date)"),
                en: "Close stamp preview, \(stamp.place.en)" + (stamp.date.isEmpty ? "" : ", \(stamp.date)")
            ).text(lang)))
            .accessibilityAction { closeVeil() }
            .accessibilityAction(.escape) { closeVeil() }
            .onAppear {
                Task { @MainActor in veilOn = true }
            }
        }
    }

    /// The line under the open stamp; a stamp without a date has no empty place before the dot.
    static func veilLine(date: String) -> CheinCopy {
        let back = CheinCopy(zh: "点任意处返回", en: "Tap anywhere to go back")
        guard !date.isEmpty else { return back }
        return CheinCopy(zh: "\(date) · \(back.zh)", en: "\(date) · \(back.en)")
    }

    private func present(_ stamp: L05Stamp) {
        guard openStamp == nil else { return }
        veilOn = false
        openStamp = stamp
    }

    private func closeVeil() {
        guard veilOn else { return }
        veilOn = false
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            openStamp = nil
        }
    }
}

/// The pages of the live album.
enum L05AlbStampPages {
    /// The most pages one read may skip, should a server answer the same page again and again.
    static let most = 20

    /// The number over the collage: the server's, never fewer than the stamps shown under it.
    static func count(read: Int, total: Int?) -> Int { max(read, total ?? read) }

    /// Reads `first`; a page whose stamps are all hidden is skipped while the server has more, so an album is never
    /// called empty (or ended) before its last page. `page` is the last page read.
    @MainActor static func read(
        from first: Int,
        _ load: @MainActor (Int) async -> CheinLoad<L05JourneyStampPageLive>
    ) async -> (page: Int, answer: CheinLoad<L05JourneyStampPageLive>) {
        var page = first
        while true {
            let answer = await load(page)
            guard case .loaded(let value) = answer, value.stamps.isEmpty, value.hasMore,
                  page - first < most, !Task.isCancelled else {
                return (page, answer)
            }
            page += 1
        }
    }
}

/// `.al-sk` × 2: a 171 pt bone (12 pt corners), then a 60 % and a 35 % line (margin 8 16 18).
private struct L05AlbStampSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    L05AlbBone(radius: CheinRadius.s)
                        .frame(height: CheinSpace.rowHeight * 3 - CheinRadius.s - 3)
                    L05AlbBone(radius: CheinRadius.xs * 0.75)
                        .frame(height: CheinRadius.s)
                        .containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in (width - CheinSpace.side * 2) * 0.6 }
                    L05AlbBone(radius: CheinRadius.xs * 0.625)
                        .frame(height: CheinRadius.s - 2)
                        .containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in (width - CheinSpace.side * 2) * 0.35 }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs)
                .padding(.bottom, CheinSpace.side + 2)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The scattered collage: three columns, `x = 14 + col·112 + (i·17 % 20)`, `y = 10 + row·150 + (i·29 % 24)`,
/// `rotate((i·37 % 21) − 10)`, 100 × 124 stamps; each rises in (rjin 0.6 s spring) with a 60 ms stagger.
private struct L05AlbCollage: View {
    let stamps: [L05Stamp]
    /// The number over the collage (`L05AlbStampPages.count`).
    let total: Int
    let state: String
    /// The last page read: each one brings a new end of the collage, which asks for the next.
    let page: Int
    let hidden: String?
    var retry: () -> Void
    var fly: (L05Stamp) -> Void
    /// Live only: reads the next page when the end of the collage scrolls into view.
    var more: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var landed = false

    /// Prototype phone width the collage coordinates were laid out for.
    private let canvas: CGFloat = 402

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs / 2) {
                Text("\(total)")
                    .font(.chein(.largeTitle, weight: .light))
                    .foregroundStyle(CheinColor.textPrimary)
                    .monospacedDigit()
                L05Text(copy: CheinCopy(zh: "枚", en: total == 1 ? "stamp" : "stamps"), style: .footnote, color: CheinColor.textSecondary)
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.vertical, 6)
            .accessibilityElement(children: .combine)
            GeometryReader { geo in
                let scale = geo.size.width / canvas
                ZStack(alignment: .topLeading) {
                    ForEach(Array(stamps.enumerated()), id: \.element.id) { index, stamp in
                        let box = stampBox(index, scale: scale)
                        let shown = landed || reduce
                        L05HitButton(haptic: .light) { fly(stamp) } label: {
                            L05AlbPerf(picture: stamp.remote)
                                .frame(width: box.width, height: box.height)
                        }
                        .rotationEffect(.degrees(shown ? box.turn : 0))
                        .offset(x: box.x, y: shown ? box.y : box.y + CheinSpace.side)
                        .opacity(hidden == stamp.id ? 0 : (shown ? 1 : 0))
                        .zIndex(Double(index))
                        .animation(reduce ? nil : CheinMotion.pop.delay(Double(index) * 0.06), value: landed)
                        .accessibilityLabel(Text(CheinCopy(zh: "\(stamp.place.zh) 的邮票", en: "Stamp from \(stamp.place.en)").text(lang)))
                    }
                }
            }
            .aspectRatio(canvas / stageHeight, contentMode: .fit)
            footer
            Color.clear.frame(height: CheinSpace.rowHeight + CheinSpace.titleToContent + 4)
        }
        .onAppear { landed = true }
    }

    @ViewBuilder
    private var footer: some View {
        if state == "normal", let more {
            Color.clear
                .frame(maxWidth: .infinity, minHeight: 1)
                .onAppear { more() }
                .id(page)
        } else if state == "next-page" {
            L05Text(copy: CheinCopy(zh: "正在读取下一页", en: "Loading next page"), style: .caption, color: CheinColor.textTertiary, align: .center)
                .frame(maxWidth: .infinity)
        } else if state == "page-failed" {
            L05HitButton(action: retry) {
                L05Text(copy: CheinCopy(zh: "这一页加载失败 · 点此重试", en: "Couldn't load this page · Tap to retry"), style: .caption, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
            }
        }
    }

    private var stageHeight: CGFloat {
        CGFloat((stamps.count + 2) / 3) * 150 + 40
    }

    private func stampBox(_ index: Int, scale: CGFloat) -> (x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, turn: Double) {
        let x = (14 + CGFloat(index % 3) * 112 + CGFloat((index * 17) % 20)) * scale
        let y = (10 + CGFloat(index / 3) * 150 + CGFloat((index * 29) % 24)) * scale
        return (x, y, 100 * scale, 124 * scale, Double((index * 37) % 21) - 10)
    }
}

struct StampCameraPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinPushedPage) private var cheinPushedPage
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var ask: L05Ask?
    @State private var flash = 0.0
    @State private var sway = false
    @State private var shooting = false
    @State private var shotTask: Task<Void, Never>?
    @State private var saveTask: Task<Void, Never>?
    @State private var liveSave = L05StampSave()
    /// Live only: the photo taken with the system camera, the camera sheet, and why the camera cannot open.
    @State private var photo: L05JourneyShot?
    @State private var picking = false
    @State private var blocked: CheinCopy?
    /// Live only: why the server refused the last save; nil says 网络异常.
    @State private var refusal: CheinCopy?

    private var shot: Bool {
        switch state {
        case "shot", "saving", "save-error", "save-blocked", "pending", "confirm-pending":
            return true
        default:
            return false
        }
    }
    private var liveFinder: Bool { state == "normal" || state == "shutter-fail" }
    private var confirmCopy: CheinCopy {
        CheinCopy(zh: "请先确认上次入册结果", en: "Confirm the last save first")
    }
    private var saveCopy: (title: CheinCopy, detail: CheinCopy)? {
        switch state {
        case "save-error":
            return (
                CheinCopy(zh: "保存失败", en: "Couldn't save"),
                refusal ?? CheinCopy(zh: "网络异常，照片已保留", en: "Network error. Your photo is kept.")
            )
        case "save-blocked":
            return (
                CheinCopy(zh: "暂时未能存入", en: "Couldn't save it yet"),
                CheinCopy(zh: "暂时无法安全保存，请稍后重试", en: "It can't be saved safely yet. Try again later.")
            )
        case "pending", "confirm-pending":
            return (
                CheinCopy(zh: "入册结果待确认", en: "Save result isn't confirmed yet"),
                CheinCopy(zh: "保存结果待确认，请重试", en: "Save result isn't confirmed. Try again.")
            )
        default:
            return nil
        }
    }
    /// The system bar shows the back on a push; the finder's own ✕ is then not drawn (one way out per page).
    private var hasSystemBack: Bool { L05Bridge.hasSystemBack(pushed: l05.pushed, cheinPushedPage: cheinPushedPage) }
    /// The finder shows words instead of a picture.
    private var finderIsText: Bool { blocked != nil || state.hasPrefix("cam-") }
    private var cardHeight: CGFloat { CheinSpace.rowHeight * 7 + CheinRadius.xs - 2 }

    var body: some View {
        ZStack(alignment: .top) {
            background
            // Scrolls only when it outgrows the screen (largest text), so 存入集邮册 stays reachable.
            ScrollView {
                VStack(spacing: 0) {
                    finder
                        // A fault or a closed camera is text: at the largest sizes it needs more than the finder's height.
                        .frame(height: finderIsText ? nil : cardHeight)
                        .frame(minHeight: cardHeight)
                        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                        .padding(.top, hasSystemBack ? CheinRadius.s : CheinSpace.cta)
                    controls
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .animation(reduce ? nil : CheinMotion.glass, value: state)
        }
        .l05PopAsk($ask)
        .onAppear {
            liveSave.onScreen = true
            startSway()
            checkLive()
            if state == "saving" { armSave() }
            noteConfirmIfNeeded()
        }
        .modifier(L05JourneyCameraSheet(isPresented: $picking, finished: took))
        .onChange(of: state) { _, value in
            if value == "confirm-pending" { noteConfirmIfNeeded() }
            if value == "normal" {
                shooting = false
                photo = nil
            }
            guard value == "saving" else {
                saveTask?.cancel()
                return
            }
            armSave()
        }
        .onDisappear {
            liveSave.onScreen = false
            shotTask?.cancel()
            saveTask?.cancel()
        }
    }

    /// `.§sg { background: #000 }` — the camera keeps its own palette (class C, KEEP_PALETTE): a black stage, not
    /// the warm paper ground.
    private var background: some View {
        CheinCityStamp.ground
            .ignoresSafeArea()
    }

    @ViewBuilder
    private var controls: some View {
        // Where the camera cannot be used (signed out, stamps closed) the finder says so and there is no shutter:
        // a tap on it did nothing.
        if liveFinder, blocked == nil {
            shutter
                .padding(.top, CheinSpace.rowHeight + CheinSpace.titleToContent + CheinRadius.s)
                .transition(.opacity)
        } else if shot {
            HStack(spacing: CheinRadius.s) {
                L05AlbPillButton(title: CheinCopy(zh: "重拍", en: "Retake"), kind: .secondary, enabled: state != "saving", haptic: .selection) {
                    if state == "confirm-pending" {
                        l05.notice(confirmCopy)
                    } else {
                        state = "normal"
                    }
                }
                L05AlbPillButton(
                    title: state == "saving" ? CheinCopy(zh: "存入中…", en: "Saving…") : CheinCopy(zh: "存入集邮册", en: "Save to stamp album"),
                    busy: state == "saving"
                ) {
                    state = "saving"
                }
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.top, CheinSpace.side + CheinRadius.xs / 2 + 2)
            .transition(.opacity)
        }
    }

    private var finder: some View {
        ZStack {
            if state == "cam-denied" || state == "cam-fail" || state == "cam-noset" {
                faultGround
                cameraFault
            } else if let blocked {
                faultGround
                VStack(spacing: CheinRadius.s) {
                    L05Text(copy: blocked, style: .subhead, weight: .bold, align: .center)
                    if L05JourneyLive.data?.l05IsSignedIn == false {
                        L05AlbPillButton(title: CheinCopy(zh: "去登录", en: "Sign in"), compact: true) {
                            l05.open(CheinLink.to("login"))
                        }
                    }
                }
                .padding(CheinSpace.titleToContent)
            } else if let photo, shot {
                Color.clear.overlay {
                    photo.image.resizable().aspectRatio(contentMode: .fill)
                }
                .clipped()
                .accessibilityHidden(true)
            } else {
                L05AlbStampArt()
                if liveFinder {
                    L05AlbStampArt()
                        .scaleEffect(sway ? 1.08 : 1)
                        .offset(x: sway ? -CheinRadius.xs : 0, y: sway ? CheinRadius.xs * 0.75 : 0)
                    L05Text(
                        copy: CheinCopy(zh: "邮票比例 4 : 5 · 双指缩放", en: "Stamp ratio 4 : 5 · Pinch to zoom"),
                        style: .caption,
                        color: CheinColor.textPrimary.opacity(0.85),
                        align: .center
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.top, CheinRadius.s)
                    .padding(.horizontal, CheinRadius.xs)
                }
            }
            CheinCityStamp.paper
                .opacity(flash)
                .allowsHitTesting(false)
            if let saveCopy {
                saveBanner(saveCopy.title, saveCopy.detail)
            }
            if state == "shutter-fail" {
                L05NoteBanner(copy: CheinCopy(zh: "拍摄失败", en: "Couldn't take photo"))
                    .padding(CheinRadius.s)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
            if !hasSystemBack {
                CheinGlassClose {
                    if !l05.isRoot {
                        shotTask?.cancel()
                        saveTask?.cancel()
                    }
                    l05.back()
                }
                .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                .padding(CheinRadius.s)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.l))
    }

    /// #111 on the black stage: the finder keeps its shape when there is no picture in it.
    private var faultGround: some View {
        ZStack {
            CheinCityStamp.ground
            CheinCityStamp.paper.opacity(0.067)
        }
    }

    @ViewBuilder
    private var cameraFault: some View {
        VStack(spacing: CheinRadius.s) {
            switch state {
            case "cam-denied":
                L05Text(copy: CheinCopy(zh: "相机没有打开", en: "Camera didn’t open"), style: .subhead, weight: .bold, align: .center)
                L05Text(copy: CheinCopy(zh: "需要相机权限才能拍邮票", en: "Camera permission is needed to capture stamps"), style: .footnote, color: CheinColor.textSecondary, align: .center)
                settingsButton
            case "cam-noset":
                L05Text(copy: CheinCopy(zh: "相机没能启动", en: "The camera didn't start"), style: .subhead, weight: .bold, align: .center)
                L05AlbPillButton(title: CheinCopy(zh: "重试", en: "Retry"), kind: .secondary, compact: true) {
                    checkLive()
                    state = "normal"
                }
            default:
                L05Text(copy: CheinCopy(zh: "相机没能启动", en: "The camera didn't start"), style: .subhead, weight: .bold, align: .center)
                settingsButton
            }
        }
        .padding(CheinSpace.titleToContent)
    }

    private var settingsButton: some View {
        L05AlbPillButton(title: CheinCopy(zh: "去设置里开启", en: "Turn on in Settings"), compact: true) {
            ask = L05Ask(
                title: CheinCopy(zh: "去设置里开启相机？", en: "Turn on camera in Settings?"),
                message: nil,
                confirm: CheinCopy(zh: "去设置", en: "Go to Settings"),
                destructive: false
            ) {
                if L05JourneyLive.data != nil { L05JourneyCameraAccess.openSettings() }
                state = "normal"
            }
        }
    }

    private func saveBanner(_ title: CheinCopy, _ detail: CheinCopy) -> some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                L05Text(copy: title, style: .footnote, weight: .bold, color: CheinColor.destructive)
                L05Text(copy: detail, style: .caption, color: CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            L05AlbPillButton(title: CheinCopy(zh: "重试", en: "Retry"), kind: .secondary, compact: true) { state = "saving" }
                .fixedSize()
        }
        .padding(.horizontal, CheinRadius.s)
        // The 36 pt button takes 44 pt of touch: 8 pt here is the approved 12 around it.
        .padding(.vertical, CheinRadius.xs)
        .background(CheinColor.primaryText.opacity(0.75), in: CheinRadius.continuous(CheinRadius.s))
        .padding(CheinRadius.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func noteConfirmIfNeeded() {
        guard state == "confirm-pending" else { return }
        l05.notice(confirmCopy)
    }

    /// §shutter: 76 pt ring (5 pt pure white border, 25 % white fill, white core inset 5 pt), presses to 0.88.
    private var shutter: some View {
        let side = CheinSpace.rowHeight + CheinRadius.s + 2
        return L05AlbTap(scale: 0.88, haptic: .medium) { shoot() } label: {
            ZStack {
                Circle().fill(CheinCityStamp.paper.opacity(0.25))
                Circle().strokeBorder(CheinCityStamp.paper, lineWidth: CheinRadius.xs * 0.625)
                Circle().fill(CheinCityStamp.paper).padding(CheinRadius.xs + 2)
            }
            .frame(width: side, height: side)
        }
        .disabled(shooting)
        .accessibilityLabel(Text(CheinCopy(zh: "拍照", en: "Take photo").text(lang)))
    }

    private func startSway() {
        guard !reduce, !sway else { return }
        withAnimation(CheinMotion.push.speed(0.08).repeatForever(autoreverses: true)) { sway = true }
    }

    /// Live: signed out or no stamp write for this account → the viewfinder says why instead of the shutter working.
    private func checkLive() {
        guard let data = L05JourneyLive.data else { return }
        if !data.l05IsSignedIn {
            blocked = CheinCopy(zh: "登录后使用集邮相机", en: "Sign in to use the stamp camera")
        } else if !data.l05StampCameraEnabled {
            blocked = CheinCopy(zh: "集邮相机暂不可用", en: "Stamp camera isn't available right now")
        } else {
            blocked = nil
        }
    }

    /// Live shutter: the system camera (permission denied → `cam-denied`, no camera → `cam-noset`).
    private func shootLive() {
        guard blocked == nil, !shooting else { return }
        let access = L05JourneyCameraAccess.current
        if let fault = L05JourneyCameraAccess.fault(access) {
            state = fault
            return
        }
        guard access == .undecided else {
            picking = true
            return
        }
        shooting = true
        Task { @MainActor in
            let allowed = await L05JourneyCameraAccess.ask()
            shooting = false
            guard liveSave.onScreen, liveFinder else { return }
            if allowed { picking = true } else { state = "cam-denied" }
        }
    }

    private func took(_ shot: L05JourneyShot?) {
        picking = false
        guard let shot else { return }
        photo = shot
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) { flash = 0.95 }
        withAnimation(reduce ? nil : CheinMotion.glass.speed(0.55)) { flash = 0 }
        state = "shot"
    }

    /// Flash: white at 95 % fading out over 0.45 s; the shot lands at 420 ms.
    private func shoot() {
        if L05JourneyLive.data != nil {
            shootLive()
            return
        }
        guard !shooting else { return }
        shooting = true
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) { flash = 0.95 }
        withAnimation(reduce ? nil : CheinMotion.glass.speed(0.55)) { flash = 0 }
        shotTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 420_000_000)
            guard !Task.isCancelled, state == "normal" || state == "shutter-fail" else { return }
            state = "shot"
        }
    }

    /// The app says why a save failed; samples and tests only that it did.
    @MainActor private static func save(_ jpeg: Data, with data: L05JourneyData) async -> L05StampSaveAnswer {
        if let live = data as? L05StampAlbumData { return await live.l05SaveStampAnswer(jpeg: jpeg, caption: "") }
        switch await data.l05SaveStamp(jpeg: jpeg, caption: "") {
        case .saved(let id): return .saved(id: id)
        case .failed: return .noAnswer
        case .unavailable: return .unavailable
        }
    }

    /// The server's sentence, or that the photo is still here when it sent none. The server writes Chinese only, so the
    /// English page keeps its own line.
    static func refusalLine(_ message: String?) -> CheinCopy {
        let sentence = (message ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return CheinCopy(zh: sentence.isEmpty ? "未通过，照片已保留" : sentence, en: "Not accepted. Your photo is kept.")
    }

    private func armSave() {
        saveTask?.cancel()
        if let data = L05JourneyLive.data {
            // One send at a time: coming back to the page while the stamp is being sent does not send it again.
            guard !liveSave.running else { return }
            guard let photo else {
                state = "normal"
                return
            }
            liveSave.running = true
            refusal = nil
            // Not held in `saveTask`: an upload cut off half-way stays unknown in the app's journal and locks the
            // stamp camera, so leaving the page lets it finish.
            Task { @MainActor in
                let answer = await Self.save(photo.jpeg, with: data)
                liveSave.running = false
                switch answer {
                case .saved:
                    l05.notice(CheinCopy(zh: "已存入集邮册", en: "Saved to stamp album"))
                    // The player may have left already: then there is no page of ours to close.
                    if liveSave.onScreen { l05.back() } else { state = "normal" }
                case .noAnswer:
                    state = "save-error"
                case .unconfirmed:
                    state = "pending"
                case .refused(let message):
                    refusal = Self.refusalLine(message)
                    state = "save-error"
                case .notStored:
                    state = "save-blocked"
                case .signedOut:
                    blocked = CheinCopy(zh: "登录后使用集邮相机", en: "Sign in to use the stamp camera")
                    state = "normal"
                case .unavailable:
                    blocked = CheinCopy(zh: "集邮相机暂不可用", en: "Stamp camera isn't available right now")
                    state = "normal"
                }
            }
            return
        }
        saveTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled, state == "saving" else { return }
            l05.notice(CheinCopy(zh: "已存入集邮册", en: "Saved to stamp album"))
            l05.back()
        }
    }
}

/// The live save of the stamp camera: it outlives the page, so a redraw or a return never starts a second one.
private final class L05StampSave {
    var running = false
    /// The page is on screen (an answer that comes later opens and closes nothing).
    var onScreen = true
}

/// Presents the system camera on iOS; nothing elsewhere (the page keeps its prototype shutter).
private struct L05JourneyCameraSheet: ViewModifier {
    @Binding var isPresented: Bool
    var finished: (L05JourneyShot?) -> Void

    func body(content: Content) -> some View {
        #if os(iOS)
        content.fullScreenCover(isPresented: $isPresented) {
            L05JourneyCameraPicker(finished: finished)
                .ignoresSafeArea()
        }
        #else
        content
        #endif
    }
}
