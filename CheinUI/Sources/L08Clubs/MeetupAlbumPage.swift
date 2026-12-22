import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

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
    @State private var phase: Phase = .loading
    @State private var album: MeetupAlbum?
    @State private var meetupHint: MeetupAlbumMeetup?
    @State private var filter: String?
    @State private var viewing: MeetupAlbumViewerItem?
    @State private var adding: MeetupAlbumAddItem?
    @State private var saving: (done: Int, total: Int)?
    @State private var barTitle = false
    @State private var reloads = 0
    @State private var successTick = 0
    @State private var didPreset = false

    private var meetupID: String? { params["meetupId"] ?? params["id"] }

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
            ContentUnavailableView {
                Label(CheinCopy(zh: "相册没加载出来", en: "Unable to load the album").text(lang), systemImage: "photo.on.rectangle")
            } description: {
                if let line = meetupLine { Text(line) }
            } actions: {
                Button(CheinCopy(zh: "重试", en: "Try again").text(lang)) { phase = .loading; reloads += 1 }
                    .buttonStyle(CheinButtonStyle(.primary))
            }
        case .notParticipant:
            ContentUnavailableView {
                Label(CheinCopy(zh: "只有参加的人能看", en: "Only people who came can see this").text(lang), systemImage: "lock")
            } description: {
                if let line = meetupLine { Text(line) }
            } actions: {
                Button(CheinCopy(zh: "返回", en: "Back").text(lang)) { session.back() }
                    .buttonStyle(CheinButtonStyle(.primary))
            }
        case .signedOut:
            ContentUnavailableView {
                Label(CheinCopy(zh: "登录后查看相册", en: "Log in to see the album").text(lang), systemImage: "person.crop.circle")
            } actions: {
                Button(CheinCopy(zh: "登录", en: "Log in").text(lang)) { session.open("login") }
                    .buttonStyle(CheinButtonStyle(.primary))
            }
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
                if !album.hiddenMine.isEmpty { hiddenNotice(album) }
                if !album.photos.isEmpty {
                    people(album)
                    MeetupAlbumMosaic(photos: shown, album: album, zoom: zoom) { photo in open(photo, in: shown) }
                        .animation(reduceMotion ? nil : .smooth(duration: 0.28), value: filter)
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

    private func actions(_ album: MeetupAlbum) -> some View {
        HStack(spacing: CheinRadius.xs) {
            Button {
                adding = MeetupAlbumAddItem(meetup: album.meetup)
            } label: {
                Label(CheinCopy(zh: "加照片", en: "Add photos").text(lang), systemImage: "plus")
                    .font(.chein(.body, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            }
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            if !album.photos.isEmpty {
                ShareLink(item: shareText(album)) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.chein(.body, weight: .semibold))
                        .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                        .background(CheinPaper.card, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "分享相册", en: "Share album").text(lang)))
                Button { Task { await saveAll(album) } } label: {
                    ZStack {
                        if let saving {
                            ProgressView(value: Double(saving.done), total: Double(max(saving.total, 1)))
                                .progressViewStyle(.circular)
                        } else {
                            Image(systemName: "arrow.down.to.line")
                                .font(.chein(.body, weight: .semibold))
                        }
                    }
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .background(CheinPaper.card, in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(saving != nil)
                .accessibilityLabel(Text(CheinCopy(zh: "全部存到手机", en: "Save all to Photos").text(lang)))
                .accessibilityValue(saving.map { Text("\($0.done) / \($0.total)") } ?? Text(""))
            }
        }
        .foregroundStyle(CheinPaper.ink)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    private func shareText(_ album: MeetupAlbum) -> String {
        let line = "\(album.meetup.name.text(lang)) · \(album.meetup.dateLine.text(lang)) · " + CheinCopy(zh: "聚会相册", en: "Meetup album").text(lang)
        if let url = album.meetup.shareURL { return line + "\n" + url.absoluteString }
        return line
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
            .padding(.vertical, 12)
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: filter)
    }

    private func hiddenNotice(_ album: MeetupAlbum) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(album.hiddenMine) { photo in
                HStack(alignment: .top, spacing: 12) {
                    MeetupAlbumImage(picture: photo.thumb, points: 56)
                        .frame(width: 56, height: 56)
                        .clipShape(CheinRadius.continuous(CheinRadius.s))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(CheinCopy(zh: "一张照片已隐藏", en: "A photo was hidden").text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                        Text(CheinCopy(zh: "有人请求撤下，客服看过前一直隐藏", en: "Someone asked to take it down. Hidden until support reviews it").text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.ink3)
                            .fixedSize(horizontal: false, vertical: true)
                        // Approved 12-22: appeal through the app's existing support conversation, with the photo id.
                        Button(CheinCopy(zh: "联系客服申诉", en: "Appeal to support").text(lang)) {
                            session.open("im-chat", params: ["name": "城瘾客服", "photoId": photo.id])
                        }
                        .buttonStyle(CheinButtonStyle(.text))
                        .frame(minHeight: CheinHit.minimum)
                    }
                }
                .padding(12)
                .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    // MARK: viewer and add

    private func open(_ photo: MeetupAlbumPhoto, in list: [MeetupAlbumPhoto]) {
        let item = MeetupAlbumViewerItem(start: photo.id, ids: list.map(\.id))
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
            MeetupAlbumViewer(album: album, ids: item.ids, start: item.start, asks: item.asks, fades: !zoomAvailable) { removed, kind in
                await remove(removed, kind: kind)
            }
            .environmentObject(session)
            .environment(\.cheinLang, lang)
            .modifier(MeetupAlbumZoomTarget(id: item.start, zoom: zoom, enabled: zoomAvailable))
        }
    }

    @ViewBuilder private func addSheet(_ item: MeetupAlbumAddItem) -> some View {
        if let source {
            MeetupAlbumAdd(meetup: item.meetup, source: source, preset: MeetupAlbumAdd.Preset(state: state)) { added in
                guard var next = album else { return }
                next.photos.append(contentsOf: added)
                album = next
                filter = nil
                successTick += 1
                session.say(CheinCopy(zh: "已加 \(added.count) 张", en: "Added \(added.count)"))
            }
            .environment(\.cheinLang, lang)
        }
    }

    // MARK: data

    private func load() async {
        let src = source ?? MeetupAlbumSources.current(state: state)
        source = src
        if album == nil || reloads > 0 { phase = .loading }
        switch await src.load(meetupID: meetupID) {
        case .ready(let value):
            album = value
            phase = .ready
            presetReviewState(value)
        case .notParticipant(let meetup):
            meetupHint = meetup
            phase = .notParticipant
        case .signedOut: phase = .signedOut
        case .notOpen: phase = .notOpen
        case .failed: phase = .failed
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
                                            asks: state == "photo" ? nil : start)
        case "add-none", "add-some", "uploading", "upload-failed":
            adding = MeetupAlbumAddItem(meetup: value.meetup)
        case "removed":
            session.say(MeetupAlbumRemoval.takeDown.doneLine)
        default: break
        }
        #endif
    }

    private func remove(_ photo: MeetupAlbumPhoto, kind: MeetupAlbumRemoval) async -> MeetupAlbumWrite {
        guard let source, let current = album else { return .failed }
        let result = await source.remove(photoID: photo.id, kind: kind, meetupID: current.meetup.id)
        if result == .done {
            let next = current.removing(photo.id, filter: filter)
            album = next.album
            filter = next.filter
            viewing = nil
            successTick += 1
            session.say(kind.doneLine)
        }
        return result
    }

    private func saveAll(_ album: MeetupAlbum) async {
        let photos = album.photos
        saving = (0, photos.count)
        var saved = 0
        for (i, photo) in photos.enumerated() {
            if await L08PhotoSave.save(await MeetupAlbumImages.data(photo.full)) { saved += 1 }
            saving = (i + 1, photos.count)
        }
        saving = nil
        if saved == photos.count {
            successTick += 1
            session.say(CheinCopy(zh: "\(saved) 张已存到手机", en: "\(saved) saved to Photos"))
        } else if saved == 0 {
            session.say(CheinCopy(zh: "没存上，请在设置里允许添加照片", en: "Not saved. Allow adding photos in Settings"))
        } else {
            session.say(CheinCopy(zh: "存了 \(saved) 张，\(photos.count - saved) 张没存上", en: "Saved \(saved), \(photos.count - saved) failed"))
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

struct MeetupAlbumAddItem: Identifiable, Hashable {
    let meetup: MeetupAlbumMeetup
    var id: String { meetup.id }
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
        let picture = album.photos.first?.full ?? album.meetup.cover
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
                .padding(.horizontal, CheinSpace.side + 2)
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
            ForEach(Array(Self.blocks(photos).enumerated()), id: \.offset) { _, block in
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
        }
    }

    private func tile(_ photo: MeetupAlbumPhoto, span: Int, height: CGFloat) -> some View {
        Button { open(photo) } label: {
            MeetupAlbumImage(picture: photo.thumb, points: span == 2 ? 2 * height : 1.3 * height)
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
