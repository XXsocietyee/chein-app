import CheinAssets
import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 游玩菜单里的卡，换掉现在写着样例数据的那几张。自己带外形、关闭按钮和标题，主机只管把它放进 sheet，不用再加高度、圆角和底。
/// `data` 为 nil 而且在读，是第一次打开；读失败时有旧的就看旧的。
public struct StoryToolsSheet: View {
    private let kind: StoryToolsKind, data: StoryToolsRead?, phase: StoryToolsKeeper.Phase, busy: StoryThing.Source?
    private let onClose: () -> Void, onAct: (StoryToolsAct) -> Void
    @Environment(\.storySkin) private var page
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    @State private var photo: StoryStamp?
    @State private var isPhotoOpen = false
    /// 从背包点到「我的状态」，再点回来。
    @State private var turned: StoryToolsKind?
    @State private var height: CGFloat?
    private var skin: StorySkin { page.inSheet }
    private var face: StorySheetFace { StorySheetFace(page.base) }
    private var showing: StoryToolsKind { turned ?? kind }

    /// `busy`：正在问服务器的那一件，它的按钮先不能再按。
    public init(kind: StoryToolsKind, data: StoryToolsRead?, phase: StoryToolsKeeper.Phase = .ready, busy: StoryThing.Source? = nil,
                onClose: @escaping () -> Void = {}, onAct: @escaping (StoryToolsAct) -> Void = { _ in }) {
        self.kind = kind; self.data = data; self.phase = phase; self.busy = busy; self.onClose = onClose; self.onAct = onAct
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    kicker.frame(maxWidth: .infinity, alignment: .leading)
                    Button(action: onClose) {  // 验收放行 S16：同上
                        Image(systemName: "xmark").font(StorySkin.ui(12, .semibold)).foregroundStyle(Color(face.close.ink))
                            .frame(width: 30, height: 30)
                            .background(Color(face.close.fill), in: RoundedRectangle(cornerRadius: face.closeRadius))
                            .overlay { if skin.look == .stardust { Circle().strokeBorder(StoryRim.fringe(0.6), lineWidth: 1) } }
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, -7) // 看得见的圆 30，右边对齐正文
                    .accessibilityLabel(Text(StoryToolsCopy.close.text(lang)))
                }
                .padding(.bottom, 1)
                if let headline {
                    Text(headline).font(StorySkin.ui(21 * unit, skin.look == .stardust ? .semibold : .bold, serif: skin.look == .paper))
                        .tracking(skin.look == .stardust ? 0.21 * unit : 0).foregroundStyle(skin.ink).frame(minHeight: 29 * unit).accessibilityAddTraits(.isHeader)
                        .padding(.bottom, 8)
                }
                VStack(alignment: .leading, spacing: 18) {
                    if phase == .failed { failed }
                    if let data { card(data) } else if phase == .loading { waiting }
                }
                if data != nil { foot }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, StorySheetFace.side).padding(.top, StorySheetFace.top - 7).padding(.bottom, StorySheetFace.bottom) // 关闭看得见的是 30，点得到的是 44，上面少留 7
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .storySheetShape(content: height, isFull: isPhotoOpen)
        .overlay {
            if let photo, let url = photo.photo { StoryLightbox(url: url, alt: photo.name, isPresented: $isPhotoOpen) }
        }
    }

    /// 最底下的按钮。背包没有，网页也没有。
    @ViewBuilder private var foot: some View {
        switch showing {
        case .bag: EmptyView()
        case .status:
            HStack(spacing: 8) {
                StoryToolsButton(StoryToolsCopy.openBag, isWide: true) { turned = .bag }
                StoryToolsButton(StoryToolsCopy.ok, isPrimary: true, isWide: true, action: onClose)
            }
            .padding(.top, 16)
        default: StoryToolsButton(StoryToolsCopy.ok, isPrimary: true, isWide: true, action: onClose).padding(.top, 18)
        }
    }

    /// 左上角的小字：这是哪张卡。纸本用宋体，城市用强调色的等宽字。
    private var kicker: some View {
        let look = skin.look, wide = look == .paper ? 0.3 : look == .cyber ? 0.12 : 0.16
        return Text(title)
            .font(.system(size: unit * 12, weight: .semibold, design: look == .paper ? .serif : look == .cyber ? .monospaced : .default))
            .tracking(lang == .en ? 0 : unit * CGFloat(12 * wide))
            .foregroundStyle(look == .cyber ? skin.accent : Color(skin.base.mute))
            .accessibilityAddTraits(.isHeader)
    }

    /// 小字下面的大字。背包没有这一行。
    private var headline: String? {
        switch showing {
        case .clues: StoryToolsCopy.known.text(lang)
        case .recap, .record: data?.topic
        case .evidence: data.map { StoryToolsCopy.photoCount(photos($0).count).text(lang) }
        case .hints: data.map { ((StoryHintsView($0)?.seen ?? []).isEmpty ? StoryToolsCopy.noHint : StoryToolsCopy.seenHints).text(lang) }
        case .status: data?.you
        case .cast: StoryToolsCopy.castHead.text(lang)
        case .settings: StoryToolsCopy.settingsHead.text(lang)
        case .bag, .rewards: nil
        }
    }

    private func photos(_ data: StoryToolsRead) -> [StoryStamp] { StoryStamp.all(data).filter { $0.photo != nil } }

    private var title: String {
        switch showing {
        case .bag: StoryToolsCopy.bag.text(lang)
        case .clues: StoryToolsCopy.clues.text(lang)
        case .evidence: StoryToolsCopy.evidence.text(lang)
        case .hints: data.flatMap(StoryHintsView.init).map { StoryToolsCopy.hint($0.stop).text(lang) } ?? StoryToolsCopy.hints.text(lang)
        case .rewards: StoryToolsCopy.rewards.text(lang)
        case .record: StoryToolsCopy.record.text(lang)
        case .recap: StoryToolsCopy.recap.text(lang)
        case .status: StoryToolsCopy.status.text(lang)
        case .cast: StoryToolsCopy.cast.text(lang)
        case .settings: StoryToolsCopy.settings.text(lang)
        }
    }

    @ViewBuilder private func card(_ data: StoryToolsRead) -> some View {
        switch showing {
        case .bag: StoryBagCard(data: data, busy: busy, onStatus: { turned = .status }, onAct: onAct).id(data.journalScope)
        case .clues: clues(StoryClueRow.rows(data))
        case .evidence:
            if !data.isCarol, let album = StoryAlbum(photos: photos(data).compactMap { stamp in
                stamp.photo.map { ($0, stamp.name) }
            }) {
                StoryAlbumView(album)
            } else { evidence(photos(data)) }
        case .hints: hints(StoryHintsView(data)?.seen ?? [])
        case .rewards: rewards(StoryRewardRow.rows(data))
        case .record: record(data)
        case .recap: StoryRecapCard(data: data)
        case .status: if let status = StoryStatusView(data) { StoryStatusCard(status: status) }
        case .cast: StoryBagRoster(read: data).id(data.journalScope)
        case .settings:
            StoryToolsRows(data.settings.filter { $0.kind != .voice && $0.kind != .music }) { one in
                StoryToolsSwitch(setting: one) { onAct(.set(one.kind, !one.isOn)) }
            }
            StoryAudioSwitch()
        }
    }

    private func open(_ stamp: StoryStamp) { photo = stamp; isPhotoOpen = true }

    private var waiting: some View {
        ProgressView().controlSize(.large).tint(skin.ink).frame(maxWidth: .infinity, minHeight: 180)
            .accessibilityLabel(Text(StoryToolsCopy.loading.text(lang)))
    }

    private var failed: some View {
        HStack(spacing: 12) {
            Image(systemName: "wifi.slash").foregroundStyle(skin.inkSoft).accessibilityHidden(true)
            Text((data == nil ? StoryToolsCopy.failed : StoryToolsCopy.stale).text(lang)).font(.subheadline).foregroundStyle(skin.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            StoryToolsButton(StoryToolsCopy.retry, isPrimary: data == nil) { onAct(.reload) }
        }
        .padding(12)
        .background(Color(StoryToolsFace.panel), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: 几张只有行的卡

    @ViewBuilder private func clues(_ rows: [StoryClueRow]) -> some View {
        if rows.isEmpty { StoryToolsEmpty(text: StoryToolsCopy.noClue) }
        StoryToolsRows(rows) { row in
            StoryToolsRow(mark: row.mark, symbol: row.mark == nil ? "sparkle" : nil, title: row.title ?? StoryToolsCopy.done.text(lang), note: row.note)
        }
    }

    @ViewBuilder private func evidence(_ photos: [StoryStamp]) -> some View {
        if photos.isEmpty {
            StoryToolsEmpty(text: StoryToolsCopy.noEvidence)
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(photos) { stamp in
                    Button { open(stamp) } label: {  // 验收放行 S11：三列方格，最窄的手机上一格约 107
                        Color.clear.aspectRatio(1, contentMode: .fit)
                            .overlay { Color.clear.overlay { StoryToolsPicture(url: stamp.photo) }.clipped().padding(6) }
                            .background(Color(StoryToolsFace.slot))
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: stamp.name))
                }
            }
            .padding(.top, 6).padding(.bottom, 4)
        }
    }

    @ViewBuilder private func hints(_ seen: [String]) -> some View {
        StoryToolsRows(seen.enumerated().map { StoryToolsLine(id: $0.offset, text: $0.element) }) { StoryToolsRow(mark: "\($0.id + 1)", title: $0.text) }
    }

    private func rewards(_ rows: [StoryRewardRow]) -> some View {
        StoryToolsRows(rows) { row in
            let got = row.state != .ahead
            StoryToolsRow(mark: "\(row.number)", symbol: got ? "checkmark" : nil, title: row.name,
                          tail: (row.state == .claimed ? StoryToolsCopy.claimed : got ? StoryToolsCopy.got : StoryToolsCopy.notYet).text(lang))
        }
    }

    @ViewBuilder private func record(_ data: StoryToolsRead) -> some View {
        StoryToolsRows(StoryRecordRow.rows(data).enumerated().map { StoryToolsLine(id: $0.offset, text: StoryToolsCopy.record($0.element).text(lang), mark: StoryToolsCopy.mark($0.element), symbol: StoryToolsCopy.symbol($0.element)) }) {
            StoryToolsRow(mark: $0.mark, symbol: lang == .en ? $0.symbol : nil, title: $0.text)
        }
        if !data.past.isEmpty {
            StoryToolsHead(StoryToolsCopy.past)
            StoryToolsRows(data.past) { StoryToolsRow(symbol: "flag.checkered", title: $0.title, note: $0.summary, tail: $0.date) }
        }
    }
}

private struct StoryToolsLine: Identifiable { let id: Int, text: String; var mark: String?, symbol: String? }

// MARK: - 共用的小件

struct StoryToolsRows<Row: Identifiable, Content: View>: View {
    private let rows: [Row], content: (Row) -> Content
    @Environment(\.storySkin) private var skin
    init(_ rows: [Row], @ViewBuilder content: @escaping (Row) -> Content) { self.rows = rows; self.content = content }
    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                content(row)
                if row.id != rows.last?.id { Color(StoryToolsFace.divider).frame(height: 0.5) }
            }
        }
    }
}

/// 一行：圆圈、大字、小字、右边的状态。
struct StoryToolsRow: View {
    var mark: String?, symbol: String?
    var title: String
    var note: String?, tail: String?
    @Environment(\.storySkin) private var skin
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if let symbol { Image(systemName: symbol) } else if let mark { Text(verbatim: mark) }
            }
            .font(StorySkin.ui(13 * unit, .semibold)).foregroundStyle(skin.ink)
            .frame(width: min(34 * unit, 52), height: min(34 * unit, 52))
            .background(Color(StoryToolsFace.tabs), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title).font(StorySkin.ui(15 * unit, .medium)).foregroundStyle(skin.ink)
                if let note, !note.isEmpty { Text(verbatim: note).font(StorySkin.ui(12.5 * unit)).foregroundStyle(Color(skin.base.mute)) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let tail { Text(verbatim: tail).font(StorySkin.ui(12.5 * unit, .medium)).foregroundStyle(Color(skin.base.mute)) }
        }
        .padding(.vertical, 14).frame(minHeight: 68)
        .accessibilityElement(children: .combine)
    }
}

/// 卡片里一段的小标题：12 号半粗，次要色。
struct StoryToolsHead: View {
    private let copy: CheinCopy, tail: String?
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    init(_ copy: CheinCopy, tail: String? = nil) { self.copy = copy; self.tail = tail }
    var body: some View {
        Text(verbatim: copy.text(lang) + (tail.map { " " + $0 } ?? "")).font(StorySkin.ui(12 * unit, .semibold)).tracking(lang == .en ? 0 : 1.92 * unit)
            .foregroundStyle(Color(skin.base.mute)).frame(minHeight: 12 * unit).padding(.vertical, 8).accessibilityAddTraits(.isHeader)
    }
}

/// 空着的时候标题下面一句，不画图标。
struct StoryToolsEmpty: View {
    let text: CheinCopy
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    var body: some View {
        Text(text.text(lang)).font(StorySkin.ui(13 * unit)).foregroundStyle(Color(skin.base.mute)).lineSpacing(5 * unit).frame(minHeight: 20.8 * unit)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 14)
    }
}

/// 弹层里的按钮，四套主题各自的形状。`isWide`：排在底下、占满宽的那种，高 50；不然是行里的小按钮，看得见的高 40。
struct StoryToolsButton: View {
    private let copy: CheinCopy, isPrimary: Bool, isWide: Bool, isBusy: Bool, action: () -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    init(_ copy: CheinCopy, isPrimary: Bool = false, isWide: Bool = false, isBusy: Bool = false, action: @escaping () -> Void) {
        self.copy = copy; self.isPrimary = isPrimary; self.isWide = isWide; self.isBusy = isBusy; self.action = action
    }
    var body: some View {
        let face = StoryToolsFace(skin.base), key = isPrimary ? face.primary : face.secondary, ink = Color(key.ink), size = isWide ? 15.5 : 13.5
        let height: CGFloat = isWide ? 50 : 40
        Button(action: action) {
            Text(copy.text(lang)).font(StorySkin.ui(size * unit, face.keySerif ? .bold : .semibold, serif: face.keySerif))
                .tracking(lang == .en ? 0 : unit * CGFloat(size * face.keyTracking)).foregroundStyle(ink).opacity(isBusy ? 0 : 1)
                .overlay { if isBusy { ProgressView().tint(ink) } }
                .padding(.horizontal, isWide ? 20 : 14).frame(minWidth: 88, maxWidth: isWide ? .infinity : nil, minHeight: height)
                .background { StoryToolsKeyFace(fill: Color(key.fill), radius: face.keyRadius ?? height / 2, isPrimary: isPrimary) }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(isBusy)
    }
}

/// 按钮的底：纸本是没印齐的印油，星尘和末世是带彩边的玻璃，城市是平的。
private struct StoryToolsKeyFace: View {
    let fill: Color, radius: CGFloat, isPrimary: Bool
    @Environment(\.storySkin) private var skin
    var body: some View {
        switch skin.look {
        case .paper:
            StoryRoughShape().fill(fill).overlay { if isPrimary { specks.clipShape(StoryRoughShape()) } }
        case .stardust, .survival:
            RoundedRectangle(cornerRadius: radius).fill(fill)
                .overlay { if skin.look == .stardust || !isPrimary { RoundedRectangle(cornerRadius: radius).strokeBorder(StoryRim.fringe(skin.look == .stardust ? 0.6 : 0.42), lineWidth: 1) } }
                .shadow(color: .black.opacity(isPrimary ? 0.24 : 0), radius: isPrimary ? 11 : 0, y: isPrimary ? 8 : 0)
        case .cyber: RoundedRectangle(cornerRadius: radius).fill(fill)
        }
    }
    /// 没沾上印油的小白点，位置固定。
    private var specks: some View {
        Canvas { context, size in
            var path = Path()
            for i in 0..<Int(size.width * size.height / 420) {
                let r = 0.35 + StoryToolsFace.chance(i, 3) * 0.55
                path.addEllipse(in: CGRect(x: StoryToolsFace.chance(i, 1) * size.width, y: StoryToolsFace.chance(i, 2) * size.height, width: r * 2, height: r * 2))
            }
            context.fill(path, with: .color(Color(StoryToolsFace(skin.base).primary.ink).opacity(0.55)))
        }
    }
}

struct StoryRoughShape: Shape {
    func path(in rect: CGRect) -> Path { StoryPoints.path(StoryTornEdge.rough(width: rect.width, height: rect.height), in: rect) }
}

struct StoryToolsPicture: View {
    let url: URL?
    @Environment(\.storySkin) private var skin
    var body: some View {
        if let url {
            CheinAsyncImage(url: url) { phase in
                if let image = phase.image { image.resizable().scaledToFill() } else { Color(StoryToolsFace.panel) }
            }
        } else { Color(StoryToolsFace.panel) }
    }
}
