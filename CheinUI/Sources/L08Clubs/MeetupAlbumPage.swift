import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets
#if canImport(PhotosUI)
import PhotosUI
#endif

// MARK: - meetup-album (聚会相册) — the shared photo album of a club meetup after it ended
//
// HTML: proto/pages/zz-bets-clubs/zz-meetup-album.js (PR #684), spec handoff/ui2-1222/r2-phones.html #al.
// The HTML decides what is shown and in what order: the first photo as the cover with the meetup name, date, number of
// photos and people; 加照片 with share and save all; the people row that filters; a mosaic with large tiles. The platform
// decides the components: system navigation and back, the bar title that appears once the cover title scrolls away
// (iOS 18), a full-screen viewer with the zoom transition, a system sheet to take a photo down, PhotosPicker to add.

struct MeetupAlbumPage: View {
    let state: String
    var clubID: String?
    var params: [String: String] = [:]

    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l08Root) private var isRoot
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Namespace private var zoom

    enum Phase: Equatable {
        case loading
        case ready
        case notParticipant
        case signedOut
        case notOpen
        case failed
    }

    @State private var source: MeetupAlbumSource?
    /// The source takes writes (see `MeetupAlbumSource.writesOpen`).
    private var writable: Bool { source?.writesOpen ?? false }
    @State private var phase: Phase = .loading
    @State private var album: MeetupAlbum?
    @State private var meetupHint: MeetupAlbumMeetup?
    @State private var filter: String?
    @State private var viewing: MeetupAlbumViewerItem?
    @State private var adding: MeetupAlbumAddItem?
    /// 加照片 opens the system photo picker directly (no photo-library permission).
    @State private var picking = false
    @State private var limitShown = false
    #if canImport(PhotosUI)
    @State private var pickedItems: [PhotosPickerItem] = []
    #endif
    @State private var pageSheet: MeetupAlbumPageSheet?
    @State private var loadingMore = false
    /// A photo tapped while its signed link had run out: opened once the reload is done.
    @State private var pendingOpen: (id: String, filter: String?)?
    /// Pages go by number: after a removal the next page starts one photo later, so re-read the last page first.
    @State private var removedSinceMore = false
    @State private var barTitle = false
    @State private var reloads = 0
    @State private var successTick = 0
    @State private var didPreset = false

    private var activityID: String? { params["activityId"] ?? params["meetupId"] ?? params["id"] }

    var body: some View {
        content
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            #endif
            .toolbar {
                if !isRoot || CheinRoute.hasExit {
                    ToolbarItem(placement: .l08Lead) { L08Back { session.back() } }
                }
            }
            .task(id: reloads) { await load() }
            .sensoryFeedback(.success, trigger: successTick)
            .sheet(item: $pageSheet) { sheet in pageSheetView(sheet) }
            #if canImport(PhotosUI)
            .photosPicker(isPresented: $picking, selection: $pickedItems, maxSelectionCount: max(1, remaining),
                          selectionBehavior: .ordered, matching: .images)
            .onChange(of: pickedItems) { _, items in
                // Closing the picker without a choice stays on the album.
                guard !items.isEmpty, let meetup = album?.meetup else { return }
                adding = MeetupAlbumAddItem(meetup: meetup, chosen: items.map { MeetupAlbumAdd.chosen($0) })
                pickedItems = []
            }
            #endif
            .alert(CheinCopy(zh: "每人最多 \(MeetupAlbumLimits.perPerson) 张", en: "Up to \(MeetupAlbumLimits.perPerson) photos each").text(lang),
                   isPresented: $limitShown) {
                Button(CheinCopy(zh: "好", en: "OK").text(lang), role: .cancel) {}
            }
            #if os(iOS)
            .fullScreenCover(item: $viewing) { item in viewer(item) }
            .fullScreenCover(item: $adding) { item in addSheet(item) }
            #else
            .sheet(item: $viewing) { item in viewer(item) }
            .sheet(item: $adding) { item in addSheet(item) }
            #endif
    }

    // MARK: states

    @ViewBuilder private var content: some View {
        switch phase {
        case .loading:
            MeetupAlbumSkeleton()
        case .failed:
            CheinPaperUnavailable(symbol: "photo.on.rectangle",
                                  title: CheinCopy(zh: "相册没加载出来", en: "Unable to load the album").text(lang),
                                  detail: meetupLine,
                                  actionTitle: CheinCopy(zh: "重试", en: "Try again").text(lang)) { phase = .loading; reloads += 1 }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .notParticipant:
            CheinPaperUnavailable(symbol: "lock",
                                  title: CheinCopy(zh: "只有参加的人能看", en: "Only people who came can see this").text(lang),
                                  detail: meetupLine,
                                  actionTitle: CheinCopy(zh: "返回", en: "Back").text(lang)) { session.back() }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .signedOut:
            CheinPaperUnavailable(symbol: "person.crop.circle",
                                  title: CheinCopy(zh: "登录后查看相册", en: "Log in to see the album").text(lang),
                                  actionTitle: CheinCopy(zh: "登录", en: "Log in").text(lang)) { session.open("login", params: ["back": "meetup-album"]) }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .notOpen:
            ScrollView { CheinUnavailable(actionTitle: CheinCopy(zh: "返回", en: "Back")) { session.back() } }
        case .ready:
            if let album { albumView(album) }
        }
    }

    /// The bar title: the meetup name once the cover title has scrolled away; the page name on the plain states.
    private var title: String {
        switch phase {
        case .ready: return barTitle ? (album?.meetup.name.text(lang) ?? "") : ""
        case .loading: return ""
        default: return CheinCopy(zh: "聚会相册", en: "Meetup album").text(lang)
        }
    }

    private var meetupLine: String? {
        guard let m = album?.meetup ?? meetupHint else { return nil }
        return "\(m.name.text(lang)) · \(m.dateLine.text(lang))"
    }

    // MARK: album

    @ViewBuilder private func albumView(_ album: MeetupAlbum) -> some View {
        let shown = album.photos(by: filter)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                MeetupAlbumCover(album: album)
                actions(album)
                if !album.hidden.isEmpty && writable { hiddenRows(album) }
                if !album.photos.isEmpty {
                    people(album)
                    MeetupAlbumMosaic(photos: shown, album: album, zoom: zoom, open: { photo in open(photo, in: shown) },
                                      onEnd: album.hasMore ? { Task { await loadMore() } } : nil)
                        .animation(reduceMotion ? nil : .smooth(duration: 0.28), value: filter)
                    if loadingMore {
                        ProgressView()
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .scrollIndicators(.hidden)
        #if os(iOS)
        .ignoresSafeArea(edges: .top)
        #endif
        .modifier(MeetupAlbumBarTitle(show: $barTitle))
    }

    /// 加照片 for everybody; 分享相册 for the host only. There is no save-all: other people's photos can only be looked at.
    private func actions(_ album: MeetupAlbum) -> some View {
        HStack(spacing: CheinRadius.xs) {
            if writable {
                Button {
                    if remaining > 0 { picking = true } else { limitShown = true }
                } label: {
                    Label(CheinCopy(zh: "加照片", en: "Add photos").text(lang), systemImage: "plus")
                        .font(.chein(.body, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            }
            if album.canShare, !album.photos.isEmpty {
                Button { pageSheet = .share } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.chein(.body, weight: .semibold))
                        .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                        .background(CheinPaper.card, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "分享相册", en: "Share album").text(lang)))
            }
        }
        .foregroundStyle(CheinPaper.ink)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    private func people(_ album: MeetupAlbum) -> some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(album.photographers) { person in
                    MeetupAlbumPersonChip(person: person, selected: filter == person.id, dimmed: filter != nil && filter != person.id) {
                        filter = MeetupAlbum.toggled(filter, tapped: person.id)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinFormMetrics.fieldGap)
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: filter)
    }

    /// The photographer's own hidden photos, one row each with its appeal status; a row opens the notice.
    private func hiddenRows(_ album: MeetupAlbum) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            ForEach(album.hidden) { item in
                Button { pageSheet = .hidden(item.id) } label: {
                    HStack(spacing: CheinFormMetrics.fieldGap) {
                        MeetupAlbumImage(picture: item.photo.preview, points: 48)
                            .frame(width: 48, height: 48)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title.text(lang))
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                            Text(item.status.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinPaper.ink2)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.forward")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink3)
                            .accessibilityHidden(true)
                    }
                    .padding(10)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinFormMetrics.fieldGap)
    }

    @ViewBuilder private func pageSheetView(_ sheet: MeetupAlbumPageSheet) -> some View {
        switch sheet {
        case .share:
            if let album, let source {
                MeetupAlbumShareSheet(link: album.share,
                                      create: { await source.createShare(activityID: album.meetup.id, expiresInHours: 72) },
                                      revoke: { id in await source.revokeShare(shareID: id) }) { link in
                    self.album?.share = link
                    if link == nil { session.say(CheinCopy(zh: "链接已收回，打不开了", en: "Link withdrawn. It no longer opens")) }
                }
                .environment(\.cheinLang, lang)
            }
        case .hidden(let id):
            if let item = album?.hidden.first(where: { $0.id == id }), let source {
                MeetupAlbumHiddenSheet(item: item) { text in
                    let result = await source.appeal(photoID: id, text: text)
                    if result == .done, var next = album, let i = next.hidden.firstIndex(where: { $0.id == id }) {
                        next.hidden[i] = next.hidden[i].appealed(text)
                        album = next
                        successTick += 1
                    }
                    return result
                }
                .environment(\.cheinLang, lang)
            }
        }
    }

    // MARK: viewer and add

    private func open(_ photo: MeetupAlbumPhoto, in list: [MeetupAlbumPhoto]) {
        // Signed links last 10 minutes: reload first when they have run out, then open the same photo.
        if album?.needsReload(now: Date()) == true {
            pendingOpen = (photo.id, filter)
            reloads += 1
            return
        }
        present(photo.id, ids: list.map(\.id))
    }

    private func present(_ id: String, ids: [String]) {
        let item = MeetupAlbumViewerItem(start: id, ids: ids)
        if zoomAvailable {
            viewing = item
        } else {
            // iOS 17 and Reduce Motion: no slide; the viewer fades itself in.
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { viewing = item }
        }
    }

    private var zoomAvailable: Bool {
        if reduceMotion { return false }
        if #available(iOS 18, macOS 15, *) { return true }
        return false
    }

    @ViewBuilder private func viewer(_ item: MeetupAlbumViewerItem) -> some View {
        if let album {
            MeetupAlbumViewer(album: album, ids: item.ids, start: item.start, asks: item.asks, fades: !zoomAvailable, writable: writable) { removed, kind in
                await remove(removed, kind: kind)
            }
            .environmentObject(session)
            .environment(\.cheinLang, lang)
            .modifier(MeetupAlbumZoomTarget(id: item.start, zoom: zoom, enabled: zoomAvailable))
        }
    }

    @ViewBuilder private func addSheet(_ item: MeetupAlbumAddItem) -> some View {
        if let source, let album {
            MeetupAlbumAdd(meetup: item.meetup, source: source, remaining: MeetupAlbumLimits.remaining(alreadyAdded: album.mineCount),
                           initial: item.chosen, preset: MeetupAlbumAdd.Preset(state: state), onAdded: { added in
                guard var next = self.album else { return }
                next.photos.append(contentsOf: added)
                self.album = next
                filter = nil
                successTick += 1
                session.say(CheinCopy(zh: "已加 \(added.count) 张", en: "Added \(added.count)"))
            }, onInterrupted: {
                // A photo may have reached the server after the sheet closed: read the album again.
                reloads += 1
            })
            .environment(\.cheinLang, lang)
        }
    }

    // MARK: data

    /// Photos this person may still add (100 per person).
    private var remaining: Int { MeetupAlbumLimits.remaining(alreadyAdded: album?.mineCount ?? 0) }

    private func load() async {
        let src = source ?? MeetupAlbumSources.current(state: state)
        source = src
        let hadAlbum = album != nil && phase == .ready
        if album == nil { phase = .loading }
        let result = await src.load(activityID: activityID)
        // A reload that fails keeps the album on screen.
        if hadAlbum, case .failed = result {
            pendingOpen = nil
            session.say(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again."))
            return
        }
        switch result {
        case .ready(let value):
            album = value
            removedSinceMore = false
            phase = .ready
            presetReviewState(value)
            if let pending = pendingOpen {
                pendingOpen = nil
                let list = value.photos(by: pending.filter)
                if list.contains(where: { $0.id == pending.id }) { present(pending.id, ids: list.map(\.id)) }
            }
        case .notParticipant(let meetup):
            meetupHint = meetup
            phase = .notParticipant
        case .signedOut: phase = .signedOut
        case .notOpen: phase = .notOpen
        case .failed: phase = .failed
        }
    }

    private func loadMore() async {
        guard let source, let current = album, current.hasMore, !loadingMore else { return }
        loadingMore = true
        defer { loadingMore = false }
        if removedSinceMore, current.nextPage > 1 {
            // Removed photos shift every later photo forward: re-read the last page so none is skipped.
            if case .rows(let rows, _) = await source.more(activityID: current.meetup.id, pageNum: current.nextPage - 1) {
                album = album?.appending(rows, hasMore: true, advance: false)
                removedSinceMore = false
            } else {
                return
            }
        }
        guard let next = album else { return }
        if case .rows(let rows, let more) = await source.more(activityID: next.meetup.id, pageNum: next.nextPage) {
            album = album?.appending(rows, hasMore: more)
        }
    }

    /// CheinHost review states that start part-way into a flow (the HTML's review panel does the same).
    private func presetReviewState(_ value: MeetupAlbum) {
        guard !didPreset else { return }
        didPreset = true
        #if DEBUG
        guard source is MeetupAlbumSample else { return }
        switch state {
        case "person": filter = "u-qiao"
        case "photo", "takedown", "own-photo", "host":
            let start = ["photo": "p1", "takedown": "p4", "own-photo": "p7", "host": "p3"][state] ?? "p1"
            viewing = MeetupAlbumViewerItem(start: start, ids: value.photos.map(\.id),
                                            asks: ["takedown", "host"].contains(state) ? start : nil)
        case "host-share": pageSheet = .share
        case "notice", "appeal", "appeal-pending", "appeal-kept", "appeal-restored":
            if let first = value.hidden.first { pageSheet = .hidden(first.id) }
        case "add-none":
            picking = true
        case "add-some", "uploading", "upload-failed":
            adding = MeetupAlbumAddItem(meetup: value.meetup, chosen: MeetupAlbumAdd.sampleChosen)
        case "removed":
            session.say(MeetupAlbumRemoval.takeDown.doneLine)
        default: break
        }
        #endif
    }

    private func remove(_ photo: MeetupAlbumPhoto, kind: MeetupAlbumRemoval) async -> MeetupAlbumWrite {
        guard let source, let current = album else { return .failed }
        let result = await source.remove(photoID: photo.id, kind: kind)
        if result == .done {
            let next = current.removing(photo.id, filter: filter)
            album = next.album
            filter = next.filter
            removedSinceMore = true
            viewing = nil
            successTick += 1
            session.say(kind.doneLine)
        }
        return result
    }
}

enum MeetupAlbumPageSheet: Identifiable, Hashable {
    case share
    case hidden(String)

    var id: String {
        switch self {
        case .share: "share"
        case .hidden(let id): "hidden-\(id)"
        }
    }
}

// MARK: - pieces

struct MeetupAlbumViewerItem: Identifiable, Hashable {
    let start: String
    let ids: [String]
    /// Review states that open straight on the remove sheet.
    var asks: String?
    var id: String { start }
}

struct MeetupAlbumAddItem: Identifiable {
    let meetup: MeetupAlbumMeetup
    /// The photos picked in the system picker, in the order they were picked.
    let chosen: [MeetupAlbumAdd.Chosen]
    let id = UUID()
}

enum MeetupAlbumMetric {
    static let tile: CGFloat = 104
    static let gap: CGFloat = 3
    static let face: CGFloat = 46
}

/// The first photo fills the top of the page with the meetup name, date, photos and people on it. While the album is
/// empty the meetup picture is the cover.
struct MeetupAlbumCover: View {
    let album: MeetupAlbum
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let picture = album.photos.first?.preview ?? album.meetup.cover
        MeetupAlbumImage(picture: picture, points: 900)
            .containerRelativeFrame(.vertical) { height, _ in height * 0.48 }
            .frame(maxWidth: .infinity)
            .overlay {
                LinearGradient(stops: [
                    .init(color: CheinPaper.ground.opacity(0.4), location: 0),
                    .init(color: CheinPaper.ground.opacity(0), location: 0.26),
                    .init(color: CheinPaper.ground.opacity(0), location: 0.44),
                    .init(color: CheinPaper.ground.opacity(0.86), location: 0.88),
                    .init(color: CheinPaper.ground, location: 1)
                ], startPoint: .top, endPoint: .bottom)
                .accessibilityHidden(true)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(album.meetup.name.text(lang))
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinPaper.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(album.coverLine(lang))
                        .font(.chein(.subhead))
                        .monospacedDigit()
                        .foregroundStyle(CheinPaper.ink2)
                        .contentTransition(.numericText())
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .accessibilityElement(children: .combine)
                .scrollTransition(.animated) { content, phase in
                    content.opacity(phase == .topLeading ? 0 : 1)
                }
            }
    }
}

/// The bar title appears once the cover title has scrolled away (iOS 18). Before that, the cover title stays the title.
private struct MeetupAlbumBarTitle: ViewModifier {
    @Binding var show: Bool

    func body(content: Content) -> some View {
        if #available(iOS 18, macOS 15, *) {
            content.onScrollGeometryChange(for: Bool.self) { geo in
                geo.contentOffset.y + geo.contentInsets.top > geo.containerSize.height * 0.48 - 110
            } action: { _, past in
                if past != show { show = past }
            }
        } else {
            content
        }
    }
}

struct MeetupAlbumPersonChip: View {
    let person: MeetupAlbumPerson
    let selected: Bool
    let dimmed: Bool
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                MeetupAlbumFace(person: person, side: MeetupAlbumMetric.face)
                    .padding(selected ? 4.5 : 0)
                    .overlay {
                        if selected { Circle().strokeBorder(CheinPaper.ink, lineWidth: 2) }
                    }
                Text(person.name)
                    .font(.chein(.caption))
                    .foregroundStyle(selected ? CheinPaper.ink : CheinPaper.ink2)
            }
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            .opacity(dimmed ? 0.45 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(person.name))
        .accessibilityHint(Text(selected ? CheinCopy(zh: "再点一次看全部", en: "Tap again to see everyone's").text(lang)
                                         : CheinCopy(zh: "只看这个人拍的", en: "Show only their photos").text(lang)))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct MeetupAlbumFace: View {
    let person: MeetupAlbumPerson?
    var side: CGFloat

    var body: some View {
        Group {
            if let person, !person.avatar.isEmpty {
                L08Photo(path: person.avatar)
            } else {
                ZStack {
                    CheinPaper.card
                    Text(String(person?.name.prefix(1) ?? ""))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinPaper.ink)
                }
            }
        }
        .frame(width: side, height: side)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// The prototype's mosaic (3 columns, a large tile every few photos) built from lazy blocks of three, so a long album
/// only lays out and decodes the rows on screen.
struct MeetupAlbumMosaic: View {
    let photos: [MeetupAlbumPhoto]
    let album: MeetupAlbum
    let zoom: Namespace.ID
    let open: (MeetupAlbumPhoto) -> Void
    /// Called when the last block appears and the server has more (`hasMore`).
    var onEnd: (() -> Void)?
    @Environment(\.cheinLang) private var lang

    enum Block: Hashable {
        case bigLeading([MeetupAlbumPhoto])
        case bigTrailing([MeetupAlbumPhoto])
        case row([MeetupAlbumPhoto])
    }

    /// Big + 2, 2 + big, then a row of 3, repeated; a short tail becomes plain rows.
    static func blocks(_ photos: [MeetupAlbumPhoto]) -> [Block] {
        var out: [Block] = []
        var i = 0
        var kind = 0
        while i < photos.count {
            let chunk = Array(photos[i..<min(i + 3, photos.count)])
            if chunk.count == 3 {
                out.append(kind == 0 ? .bigLeading(chunk) : kind == 1 ? .bigTrailing(chunk) : .row(chunk))
            } else {
                out.append(.row(chunk))
            }
            i += chunk.count
            kind = (kind + 1) % 3
        }
        return out
    }

    var body: some View {
        let g = MeetupAlbumMetric.gap
        let t = MeetupAlbumMetric.tile
        LazyVStack(spacing: g) {
            let blocks = Self.blocks(photos)
            ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                Group {
                    switch block {
                    case .bigLeading(let p):
                        HStack(spacing: g) {
                            tile(p[0], span: 2, height: t * 2 + g)
                            VStack(spacing: g) { tile(p[1], span: 1, height: t); tile(p[2], span: 1, height: t) }
                        }
                    case .bigTrailing(let p):
                        HStack(spacing: g) {
                            VStack(spacing: g) { tile(p[0], span: 1, height: t); tile(p[2], span: 1, height: t) }
                            tile(p[1], span: 2, height: t * 2 + g)
                        }
                    case .row(let p):
                        HStack(spacing: g) {
                            ForEach(p) { tile($0, span: 1, height: t) }
                            Spacer(minLength: 0)
                        }
                    }
                }
                .onAppear { if index == blocks.count - 1 { onEnd?() } }
            }
        }
    }

    private func tile(_ photo: MeetupAlbumPhoto, span: Int, height: CGFloat) -> some View {
        Button { open(photo) } label: {
            MeetupAlbumImage(picture: photo.preview, points: span == 2 ? 2 * height : 1.3 * height)
                .containerRelativeFrame(.horizontal, count: 3, span: span, spacing: MeetupAlbumMetric.gap)
                .frame(height: height)
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(MeetupAlbumViewer.label(photo, album: album, lang: lang)))
        .accessibilityAddTraits(.isImage)
        .modifier(MeetupAlbumZoomSource(id: photo.id, zoom: zoom))
    }
}

/// `.matchedTransitionSource` on iOS 18; nothing before.
private struct MeetupAlbumZoomSource: ViewModifier {
    let id: String
    let zoom: Namespace.ID

    func body(content: Content) -> some View {
        if #available(iOS 18, macOS 15, *) {
            content.matchedTransitionSource(id: id, in: zoom)
        } else {
            content
        }
    }
}

/// `.navigationTransition(.zoom)` on iOS 18 when motion is allowed.
private struct MeetupAlbumZoomTarget: ViewModifier {
    let id: String
    let zoom: Namespace.ID
    let enabled: Bool

    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 18, *), enabled {
            content.navigationTransition(.zoom(sourceID: id, in: zoom))
        } else {
            content
        }
        #else
        content
        #endif
    }
}

/// Loading: the album's shape, redacted.
struct MeetupAlbumSkeleton: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                CheinPaper.card
                    .containerRelativeFrame(.vertical) { height, _ in height * 0.48 }
                HStack(spacing: CheinRadius.xs) {
                    Capsule().fill(CheinPaper.card).frame(height: CheinSpace.cta)
                    Circle().fill(CheinPaper.card).frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    Circle().fill(CheinPaper.card).frame(width: CheinSpace.cta, height: CheinSpace.cta)
                }
                .padding(.horizontal, CheinSpace.side)
                HStack(spacing: 14) {
                    ForEach(0..<4, id: \.self) { _ in
                        Circle().fill(CheinPaper.card).frame(width: MeetupAlbumMetric.face, height: MeetupAlbumMetric.face)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: MeetupAlbumMetric.gap), count: 3), spacing: MeetupAlbumMetric.gap) {
                    ForEach(0..<9, id: \.self) { _ in
                        CheinPaper.card.frame(height: MeetupAlbumMetric.tile)
                    }
                }
            }
        }
        .scrollDisabled(true)
        #if os(iOS)
        .ignoresSafeArea(edges: .top)
        #endif
        .redacted(reason: .placeholder)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "正在载入相册", en: "Loading the album").text(lang)))
    }
}

#if DEBUG
private struct MeetupAlbumPreview: View {
    let state: String
    @StateObject private var session = L08Session()

    var body: some View {
        NavigationStack { MeetupAlbumPage(state: state) }
            .environmentObject(session)
            .preferredColorScheme(.dark)
    }
}

#Preview("meetup-album") { MeetupAlbumPreview(state: "normal") }
#Preview("meetup-album empty") { MeetupAlbumPreview(state: "empty") }
#Preview("meetup-album notice") { MeetupAlbumPreview(state: "notice") }
#Preview("meetup-album takedown") { MeetupAlbumPreview(state: "takedown") }
#Preview("meetup-album add") { MeetupAlbumPreview(state: "add-some") }
#Preview("meetup-album not participant") { MeetupAlbumPreview(state: "not-participant") }
#endif
