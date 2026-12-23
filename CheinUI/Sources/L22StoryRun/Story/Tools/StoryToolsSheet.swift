import CheinAssets
import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 游玩菜单里的七张卡，换掉现在写着样例数据的那几张。自己带关闭按钮和标题，主机只管把它放进 sheet。
/// `data` 为 nil 而且在读，是第一次打开；读失败时有旧的就看旧的。
public struct StoryToolsSheet: View {
    private let kind: StoryToolsKind, data: StoryToolsRead?, phase: StoryToolsKeeper.Phase, busy: StoryThing.Source?
    private let onClose: () -> Void, onAct: (StoryToolsAct) -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    @State private var photo: StoryStamp?
    @State private var isPhotoOpen = false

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
                        Image(systemName: "xmark").font(StorySkin.ui(13, .semibold)).foregroundStyle(skin.ink)
                            .frame(width: 30, height: 30)
                            .background(Color(StoryToolsFace(skin.base).secondary.fill), in: RoundedRectangle(cornerRadius: skin.look == .cyber ? 10 : 15, style: .continuous))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, -7) // 看得见的圆 30，右边对齐正文
                    .accessibilityLabel(Text(StoryToolsCopy.close.text(lang)))
                }
                .padding(.bottom, 1)
                if let headline {
                    Text(headline).font(StorySkin.ui(21 * unit, .bold)).foregroundStyle(skin.ink).accessibilityAddTraits(.isHeader)
                        .padding(.bottom, 8)
                }
                VStack(alignment: .leading, spacing: 18) {
                    if phase == .failed { failed }
                    if let data { card(data) } else if phase == .loading { waiting }
                }
                if kind == .clues, data != nil { StoryToolsButton(StoryToolsCopy.ok, isPrimary: true, isWide: true, action: onClose).padding(.top, 18) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 30).padding(.top, 9).padding(.bottom, 30)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(skin.base.panel).ignoresSafeArea())
        .overlay {
            if let photo, let url = photo.photo { StoryLightbox(url: url, alt: photo.name, isPresented: $isPhotoOpen) }
        }
    }

    /// 左上角的小字：这是哪张卡。纸本用宋体，城市用强调色的等宽字。
    private var kicker: some View {
        let look = skin.look, wide = look == .paper ? 0.3 : look == .cyber ? 0.12 : 0.16
        return Text(kind == .recap ? StoryToolsCopy.recap.text(lang) : title)
            .font(.system(size: unit * 12, weight: .semibold, design: look == .paper ? .serif : look == .cyber ? .monospaced : .default))
            .tracking(lang == .en ? 0 : unit * CGFloat(12 * wide))
            .foregroundStyle(look == .cyber ? skin.accent : Color(skin.base.mute))
            .accessibilityAddTraits(.isHeader)
    }

    /// 小字下面的大字。背包没有这一行。
    private var headline: String? {
        switch kind {
        case .clues: StoryToolsCopy.known.text(lang)
        case .recap, .record: data?.topic
        case .evidence: photoCount.map { StoryToolsCopy.photoCount($0).text(lang) }
        case .bag, .hints, .rewards: nil
        }
    }

    private var photoCount: Int? {
        let n = data.map { StoryStamp.all($0).filter { $0.photo != nil }.count } ?? 0
        return n > 0 ? n : nil
    }

    private var title: String {
        switch kind {
        case .bag: StoryToolsCopy.bag.text(lang)
        case .clues: StoryToolsCopy.clues.text(lang)
        case .evidence: StoryToolsCopy.evidence.text(lang)
        case .hints: data.flatMap(StoryHintsView.init).map { StoryToolsCopy.hint($0.stop).text(lang) } ?? StoryToolsCopy.hints.text(lang)
        case .rewards: StoryToolsCopy.rewards.text(lang)
        case .record: StoryToolsCopy.record.text(lang)
        case .recap: data?.topic ?? StoryToolsCopy.recap.text(lang)
        }
    }

    @ViewBuilder private func card(_ data: StoryToolsRead) -> some View {
        switch kind {
        case .bag: StoryBagCard(data: data, busy: busy, onPhoto: open, onAct: onAct)
        case .clues: clues(StoryClueRow.rows(data))
        case .evidence: evidence(StoryStamp.all(data).filter { $0.photo != nil })
        case .hints: hints(StoryHintsView(data)?.seen ?? [])
        case .rewards: rewards(StoryRewardRow.rows(data))
        case .record: record(data)
        case .recap: StoryRecapCard(data: data)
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
        .background(skin.fill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: 几张只有行的卡

    @ViewBuilder private func clues(_ rows: [StoryClueRow]) -> some View {
        if rows.isEmpty { StoryToolsEmpty(symbol: "magnifyingglass", text: StoryToolsCopy.noClue) }
        StoryToolsRows(rows) { row in
            StoryToolsRow(mark: row.mark, symbol: row.mark == nil ? "sparkle" : nil, title: row.title ?? StoryToolsCopy.done.text(lang), note: row.note)
        }
    }

    @ViewBuilder private func evidence(_ photos: [StoryStamp]) -> some View {
        if photos.isEmpty {
            StoryToolsEmpty(symbol: "camera", text: StoryToolsCopy.noEvidence)
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(photos) { stamp in
                    Button { open(stamp) } label: {  // 验收放行 S11：三列方格，最窄的手机上一格约 107
                        Color.clear.aspectRatio(1, contentMode: .fit)
                            .overlay { StoryToolsPicture(url: stamp.photo) }
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: stamp.name))
                }
            }
        }
    }

    @ViewBuilder private func hints(_ seen: [String]) -> some View {
        if seen.isEmpty { StoryToolsEmpty(symbol: "lightbulb", text: StoryToolsCopy.noHint) }
        StoryToolsRows(seen.enumerated().map { StoryToolsLine(id: $0.offset, text: $0.element) }) { StoryToolsRow(mark: "\($0.id + 1)", title: $0.text) }
    }

    private func rewards(_ rows: [StoryRewardRow]) -> some View {
        StoryToolsRows(rows) { row in
            let got = row.state != .ahead
            StoryToolsRow(mark: "\(row.number)", symbol: got ? "checkmark" : nil, title: row.name,
                          tail: (row.state == .claimed ? StoryToolsCopy.claimed : got ? StoryToolsCopy.got : StoryToolsCopy.notYet).text(lang), isLit: got)
        }
    }

    @ViewBuilder private func record(_ data: StoryToolsRead) -> some View {
        StoryToolsRows(StoryRecordRow.rows(data).enumerated().map { StoryToolsLine(id: $0.offset, text: StoryToolsCopy.record($0.element).text(lang), symbol: StoryToolsCopy.symbol($0.element)) }) {
            StoryToolsRow(symbol: $0.symbol, title: $0.text)
        }
        if !data.past.isEmpty {
            StoryToolsHead(StoryToolsCopy.past)
            StoryToolsRows(data.past) { StoryToolsRow(symbol: "flag.checkered", title: $0.title, note: $0.summary, tail: $0.date) }
        }
    }
}

private struct StoryToolsLine: Identifiable { let id: Int, text: String; var symbol: String? }

// MARK: - 共用的小件

extension StorySkin {
    /// 卡片里一块一块的底。
    var fill: Color { ink.opacity(isLight ? 0.07 : 0.11) }
}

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
    var isLit = false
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
            if let tail { Text(verbatim: tail).font(StorySkin.ui(12.5 * unit, .medium)).foregroundStyle(isLit ? skin.ink : Color(skin.base.mute)) }
        }
        .padding(.vertical, 14).frame(minHeight: 68)
        .accessibilityElement(children: .combine)
    }
}

struct StoryToolsHead: View {
    private let copy: CheinCopy, tail: String?
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    init(_ copy: CheinCopy, tail: String? = nil) { self.copy = copy; self.tail = tail }
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(copy.text(lang)).font(.headline).foregroundStyle(skin.ink)
            Spacer(minLength: 8)
            if let tail { Text(verbatim: tail).font(.subheadline.monospacedDigit()).foregroundStyle(skin.inkSoft) }
        }
        .padding(.top, 6)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
}

struct StoryToolsEmpty: View {
    let symbol: String, text: CheinCopy
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol).font(.largeTitle.weight(.light)).foregroundStyle(skin.inkSoft).accessibilityHidden(true)
            Text(text.text(lang)).font(.body).foregroundStyle(skin.ink).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 170)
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
                .background(Color(key.fill), in: RoundedRectangle(cornerRadius: face.keyRadius ?? height / 2, style: .continuous))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(isBusy)
    }
}

struct StoryToolsPicture: View {
    let url: URL?
    @Environment(\.storySkin) private var skin
    var body: some View {
        if let url {
            CheinAsyncImage(url: url) { phase in
                if let image = phase.image { image.resizable().scaledToFill() } else { skin.fill }
            }
        } else { skin.fill }
    }
}
