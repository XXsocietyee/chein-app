import CheinDesign
import CheinRoute
import L22StoryRun
import SRCore
import SRSkins
import SRStory
import SwiftUI

// 真的在玩的时候，游玩菜单和里面的卡。卡是 `StoryToolsSheet`；数据听主机的（`L19GamesData.l19StoryTools`），
// 主机没接就只用 `L19PlayRead` 里真有的。没有数据的行不出现。

// MARK: - 规则

enum L19StoryToolsPlan {
    enum Place: Equatable { case menu, card(StoryToolsKind) }

    /// 这张弹层在真的一局里换成什么。nil：不归这里管。
    static func place(of sheet: L19Sheet) -> Place? {
        switch sheet {
        case .tools, .freeMenu: .menu
        case .bag: .card(.bag)
        case .cast: .card(.cast)
        case .hints: .card(.hints)
        case .clues: .card(.clues)
        case .record: .card(.record)
        case .evidence: .card(.evidence)
        default: nil
        }
    }

    /// 换账号、换局就变。只在内存里比，不记日志、不发出去。
    static func key(account: String?, scope: L19PlayScope) -> String {
        switch scope {
        case .activity(let id): "\(account ?? "")|activity|\(id)"
        case .topic(let id): "\(account ?? "")|topic|\(id)"
        }
    }

    /// 举报里写的主题：名字加编号，客服能找到。
    static func reported(_ play: L19PlayRead) -> String {
        switch play.scope {
        case .activity(let id): "\(play.title.prefix(40)) (activity \(id))"
        case .topic(let id): "\(play.title.prefix(40)) (topic \(id))"
        }
    }

    /// 主机没有给的时候，用这一局读到的拼一份。照片、提示、分数、用时这里都没有，留空。
    static func read(_ play: L19PlayRead, key: String) -> StoryToolsRead {
        let stops = play.stations.enumerated().map { index, station in
            StoryToolsStop(id: index + 1, name: station.name, chapterID: station.chapterID.map(String.init) ?? "", done: station.done,
                           pass: station.done ? clean(station.passed) : nil)
        }
        var covers: [String: URL] = [:]
        for chapter in play.chapters { if let url = chapter.pictureURL { covers[String(chapter.id)] = url } }
        return StoryToolsRead(scope: key, topic: play.title, stops: stops,
                              chapterID: play.stations.first { !$0.done }?.chapterID.map(String.init),
                              pet: play.pet.flatMap(Pet.init(rawValue:)) ?? .peng, covers: covers)
    }

    /// 菜单里这一行出不出现。先看 `offers`；拼出来的那份（`hosted` 是 false）不知道拍了几张、用没用提示，
    /// 而卡上会写成「0 张」「还没用提示」，所以那三行等主机给了数据才出现。
    static func shows(_ kind: StoryToolsKind, _ read: StoryToolsRead, hosted: Bool) -> Bool {
        guard read.offers(kind) else { return false }
        switch kind {
        case .hints: return hintStop(read)?.hints != nil
        case .evidence, .record: return hosted
        default: return true
        }
    }

    static func hintStop(_ read: StoryToolsRead) -> StoryToolsStop? {
        read.openStop.flatMap { id in read.stops.first { $0.id == id } } ?? read.current
    }

    /// 标题下面那一列，顺序照网页。
    static let order: [StoryToolsKind] = [.cast, .hints, .clues, .evidence, .rewards, .bag, .record, .settings]

    static func rows(_ read: StoryToolsRead, hosted: Bool) -> [StoryToolsKind] { order.filter { shows($0, read, hosted: hosted) } }

    /// 行里的小字。nil：网页也没有。
    static func note(_ kind: StoryToolsKind, _ read: StoryToolsRead) -> CheinCopy? {
        switch kind {
        case .cast: return CheinCopy(zh: "这条线上的人", en: "People on this line")
        case .hints: return hintStop(read).map { CheinCopy(zh: $0.name, en: $0.name) }
        case .clues:
            let n = StoryClueRow.rows(read).count
            return CheinCopy(zh: "\(n) 条", en: "\(n) found")
        case .evidence:
            let n = read.stops.filter { $0.photo != nil }.count
            return CheinCopy(zh: "\(n) 张", en: n == 1 ? "1 photo" : "\(n) photos")
        case .rewards:
            let text = "\(read.stops.filter(\.done).count) / \(read.stops.count)"
            return CheinCopy(zh: text, en: text)
        case .settings:
            let names = read.settings.map { L19StoryMenuCopy.setting($0.kind) }
            return CheinCopy(zh: names.map(\.zh).joined(separator: " · "), en: names.map(\.en).joined(separator: " · "))
        case .bag, .record, .recap, .status: return nil
        }
    }

    static func clean(_ text: String) -> String? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}

/// 菜单的尺寸，网页 `openTools` 上量的。字号都会再乘系统字号。
enum L19StoryMenuFace {
    static let title = 15.0, titleLine = 20.25, note = 12.5, noteLine = 18.125, noteGap = 2.0, rowSide = 14.0
    static let pillTitleLine = 19.5, pillNoteLine = 24.0, pillTop = 12.0, pillSide = 14.0, pillRadius = 18.0, pillAfter = 12.0
    static let arrow = 16.0, arrowAlpha = 0.45, line = 1.0, head = 21.0, headLine = 29.0, headAfter = 8.0

    static func row(note hasNote: Bool) -> Double { rowSide * 2 + titleLine + (hasNote ? noteGap + noteLine : 0) }
    static let pill = pillTop * 2 + pillTitleLine + pillNoteLine
}

enum L19StoryMenuCopy {
    static let tools = CheinCopy(zh: "游玩工具", en: "Play tools")
    static let trip = CheinCopy(zh: "旅程手记", en: "Trip notes")
    static let tripNote = CheinCopy(zh: "照片、留言和路过的站", en: "Photos, notes, and the stops you passed")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let loading = CheinCopy(zh: "正在读取", en: "Loading")
    static let failed = CheinCopy(zh: "没有读到", en: "Could not load")
    static let stale = CheinCopy(zh: "断网了，这是上次看到的", en: "Offline. This is from last time")
    static let retry = CheinCopy(zh: "再试一次", en: "Try again")
    static let cannot = CheinCopy(zh: "现在做不了", en: "Can't do that right now")
    static let noReply = CheinCopy(zh: "没有收到回应，看看有没有变化", en: "No reply. Check whether it changed")

    static func name(_ kind: StoryToolsKind) -> CheinCopy {
        switch kind {
        case .cast: CheinCopy(zh: "人物表", en: "Characters")
        case .hints: CheinCopy(zh: "提示", en: "Hints")
        case .clues: CheinCopy(zh: "本局线索", en: "Clues")
        case .evidence: CheinCopy(zh: "证据卡", en: "Evidence")
        case .rewards: CheinCopy(zh: "各站奖励", en: "Rewards")
        case .bag: CheinCopy(zh: "背包与任务", en: "Backpack and tasks")
        case .record: CheinCopy(zh: "我的游玩记录", en: "My record")
        case .settings: CheinCopy(zh: "设置", en: "Settings")
        case .recap: trip
        case .status: CheinCopy(zh: "我的状态", en: "My status")
        }
    }

    static func setting(_ kind: StoryToolsSetting.Kind) -> CheinCopy {
        switch kind {
        case .motion: CheinCopy(zh: "动态效果", en: "Motion")
        case .bigText: CheinCopy(zh: "字号", en: "Text size")
        case .voice: CheinCopy(zh: "语音", en: "Voices")
        case .music: CheinCopy(zh: "音乐", en: "Music")
        }
    }
}

// MARK: - 读和写

/// 菜单和各张卡共用的一份。关了再开先看上次的，同时重读；换账号、换局，旧的当场不认。
@MainActor final class L19StoryToolsDesk: ObservableObject {
    static let shared = L19StoryToolsDesk()

    enum Outcome: Equatable { case done, said(CheinCopy), ignored }

    @Published private(set) var keeper = StoryToolsKeeper(scope: "")
    /// 手上这份是主机给的，不是拼出来的。
    @Published private(set) var hosted = false
    /// 正在问服务器的那一件。
    @Published private(set) var busy: StoryThing.Source?
    private var acting = false

    func read(_ key: String) -> StoryToolsRead? { keeper.scope == key ? keeper.read : nil }
    func phase(_ key: String) -> StoryToolsKeeper.Phase { keeper.scope == key ? keeper.phase : .loading }

    func load(_ play: L19PlayRead, from data: (any L19GamesData)?) async {
        let key = L19StoryToolsPlan.key(account: data?.l19AccountKey, scope: play.scope)
        let ticket = keeper.begin(scope: key)
        var result: CheinLoad<StoryToolsRead> = .empty
        if let data { result = await data.l19StoryTools(scope: play.scope) }
        switch result {
        case .loaded(let read): settle(ticket, read, key: key, hosted: true)
        case .empty: settle(ticket, L19StoryToolsPlan.read(play, key: key), key: key, hosted: false)
        case .failed, .loading: keeper.finish(ticket, nil)
        }
    }

    /// 一次只办一件。
    func send(_ act: StoryToolsAct, _ play: L19PlayRead, to data: (any L19GamesData)?) async -> Outcome {
        if act == .reload { await load(play, from: data); return .done }
        guard !acting else { return .ignored }
        guard let data else { return .said(L19StoryMenuCopy.cannot) }
        let key = L19StoryToolsPlan.key(account: data.l19AccountKey, scope: play.scope)
        acting = true; busy = Self.source(act)
        defer { acting = false; busy = nil }
        let reply = await data.l19StoryToolsAct(scope: play.scope, act: act)
        guard keeper.scope == key else { return .ignored } // 等的时候换了账号或换了局
        switch reply {
        case .done(let read?):
            settle(keeper.begin(scope: key), read, key: key, hosted: true)
            return .done
        case .done(nil):
            await load(play, from: data)
            return .done
        case .refused(let words):
            return .said(L19StoryToolsPlan.clean(words).map { CheinCopy(zh: $0, en: $0) } ?? L19StoryMenuCopy.cannot)
        case .unknown:
            await load(play, from: data)
            return .said(L19StoryMenuCopy.noReply)
        case .unavailable:
            return .said(L19StoryMenuCopy.cannot)
        }
    }

    /// 主机不知道这里怎么分账号和局，它写的 `scope` 换成这里的；迟到的由 `ticket` 挡住。
    private func settle(_ ticket: Int, _ read: StoryToolsRead, key: String, hosted: Bool) {
        guard ticket == keeper.ticket else { return }
        var read = read
        read.scope = key
        self.hosted = hosted
        keeper.finish(ticket, read)
    }

    private static func source(_ act: StoryToolsAct) -> StoryThing.Source? {
        switch act {
        case .use(let one), .drop(let one), .take(let one): one
        case .recover, .reload, .set: nil
        }
    }
}

// MARK: - 界面

/// `L19SheetHost` 在真的一局里放的东西。局没了就把弹层都收起来。
struct L19StoryToolsHost: View {
    let place: L19StoryToolsPlan.Place
    @EnvironmentObject private var model: L19Session

    var body: some View {
        if let play = model.livePlay {
            let skin = Self.skin(play, model.look)
            Group {
                switch place {
                case .menu: L19StoryMenu(play: play, skin: skin)
                case .card(let kind): L19StoryToolsCard(kind: kind, play: play, skin: skin) { model.sheet = nil }
                }
            }
            .environment(\.storySkin, skin)
        } else {
            Color.clear.onAppear { model.shutSheets() }
        }
    }

    static func skin(_ play: L19PlayRead, _ look: L19Look) -> StorySkin {
        let face = L19QuestionLook.look(play.lookFamily ?? look.family)
        return StorySkin(face, L19QuestionLook.palette(play.lookPalette ?? look.palette, look: face))
    }
}

/// 一张卡，接上数据。
private struct L19StoryToolsCard: View {
    let kind: StoryToolsKind
    let play: L19PlayRead
    let skin: StorySkin
    let onClose: () -> Void
    @EnvironmentObject private var model: L19Session
    @ObservedObject private var desk = L19StoryToolsDesk.shared

    init(kind: StoryToolsKind, play: L19PlayRead, skin: StorySkin, onClose: @escaping () -> Void) {
        self.kind = kind; self.play = play; self.skin = skin; self.onClose = onClose
    }

    var body: some View {
        let data = CheinData.resolve(L19GamesData.self)
        let key = L19StoryToolsPlan.key(account: data?.l19AccountKey, scope: play.scope)
        StoryToolsSheet(kind: kind, data: desk.read(key), phase: desk.phase(key), busy: desk.busy, onClose: onClose) { act in
            model.pulse()
            Task { await send(act) }
        }
        .environment(\.storySkin, skin)
        .overlay(alignment: .bottom) { L19OutcomeBanner().allowsHitTesting(false) }
        .task(id: key) { await desk.load(play, from: data) }
    }

    private func send(_ act: StoryToolsAct) async {
        switch await desk.send(act, play, to: CheinData.resolve(L19GamesData.self)) {
        case .done: if act == .recover { model.shutSheets() }
        case .said(let words): model.report(words, haptic: .warning)
        case .ignored: break
        }
    }
}

/// 游玩菜单，照网页「游玩工具」那张。卡从这里直接弹出来，外面不会再套一层。
private struct L19StoryMenu: View {
    let play: L19PlayRead
    let skin: StorySkin
    @EnvironmentObject private var model: L19Session
    @ObservedObject private var desk = L19StoryToolsDesk.shared
    @Environment(\.cheinLang) private var lang
    @State private var opened: Opened?
    @State private var leaving = false
    @State private var height: CGFloat?

    private enum Opened: Identifiable, Equatable {
        case card(StoryToolsKind), report
        var id: String {
            switch self {
            case .card(let kind): kind.rawValue
            case .report: "report"
            }
        }
    }

    init(play: L19PlayRead, skin: StorySkin) { self.play = play; self.skin = skin }

    var body: some View {
        let data = CheinData.resolve(L19GamesData.self)
        let key = L19StoryToolsPlan.key(account: data?.l19AccountKey, scope: play.scope)
        ScrollView {
            L19StoryMenuBody(title: play.title, read: desk.read(key), phase: desk.phase(key), hosted: desk.hosted, onClose: { model.sheet = nil },
                             onOpen: { kind in opened = .card(kind); model.pulse() }, onReport: { opened = .report; model.pulse() },
                             onLeave: { leaving = true; model.pulse() }, onRetry: { Task { await desk.load(play, from: data) } })
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .storySheetShape(content: height)
        .overlay(alignment: .bottom) { L19OutcomeBanner().allowsHitTesting(false) }
        .sheet(item: $opened) { one in
            switch one {
            case .card(let kind):
                L19StoryToolsCard(kind: kind, play: play, skin: skin) { opened = nil }
                    .environmentObject(model)
            case .report:
                L19GameReportSheet(pageID: model.pageID, topic: L19StoryToolsPlan.reported(play), lang: lang)
            }
        }
        .alert(L19Copy.leaveRunTitle.text(lang), isPresented: $leaving) {
            Button(L19Copy.leaveRun.text(lang), role: .destructive) {
                model.shutSheets()
                Task { await model.saveAndExit() }
            }
            Button(L19Copy.cancel.text(lang), role: .cancel) {}
        } message: {
            Text(L19Copy.leaveMessage.text(lang))
        }
        .task(id: key) { await desk.load(play, from: data) }
    }
}

/// 菜单里的内容。放在弹层外形里面，`storySkin` 已经换成弹层的字色。
private struct L19StoryMenuBody: View {
    let title: String
    let read: StoryToolsRead?
    let phase: StoryToolsKeeper.Phase
    let hosted: Bool
    let onClose: () -> Void
    let onOpen: (StoryToolsKind) -> Void
    let onReport: () -> Void
    let onLeave: () -> Void
    let onRetry: () -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            top
            if phase == .failed { failed }
            if let read, L19StoryToolsPlan.shows(.recap, read, hosted: hosted) { trip }
            Text(title)
                .font(.system(size: L19StoryMenuFace.head * unit, weight: skin.look == .stardust ? .semibold : .bold, design: skin.look == .paper ? .serif : .default))
                .tracking(skin.look == .stardust ? 0.21 * unit : 0)
                .foregroundStyle(skin.ink)
                .frame(minHeight: L19StoryMenuFace.headLine * unit)
                .padding(.bottom, L19StoryMenuFace.headAfter)
                .accessibilityAddTraits(.isHeader)
            if let read {
                ForEach(L19StoryToolsPlan.rows(read, hosted: hosted), id: \.self) { kind in
                    row(L19StoryMenuCopy.name(kind), note: L19StoryToolsPlan.note(kind, read), id: kind.rawValue) { onOpen(kind) }
                    line
                }
            } else if phase == .loading {
                ProgressView().tint(skin.ink).frame(maxWidth: .infinity, minHeight: L19StoryMenuFace.row(note: true) * unit)
                    .accessibilityLabel(Text(L19StoryMenuCopy.loading.text(lang)))
                line
            }
            row(L19ReportCopy.entry, note: nil, id: "report", action: onReport)
            line
            row(L19RecoveryCopy.saveAndExit, note: nil, id: "leave", action: onLeave)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, StorySheetFace.side)
        .padding(.top, StorySheetFace.top - 7) // 关闭看得见的是 30，点得到的是 44，上面少留 7
        .padding(.bottom, StorySheetFace.bottom)
    }

    private var top: some View {
        let look = skin.look, face = StorySheetFace(Skin.of(look, skin.pal))
        let design: Font.Design = look == .paper ? .serif : look == .cyber ? .monospaced : .default
        let wide: CGFloat = look == .paper ? 0.3 : look == .cyber ? 0.12 : 0.16
        return HStack(spacing: 12) {
            Text(L19StoryMenuCopy.tools.text(lang))
                .font(.system(size: 12 * unit, weight: .semibold, design: design))
                .tracking(lang == .en ? 0 : 12 * unit * wide)
                .foregroundStyle(look == .cyber ? skin.accent : skin.inkSoft)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(paint(face.close.ink))
                    .frame(width: 30, height: 30)
                    .background(paint(face.close.fill), in: RoundedRectangle(cornerRadius: face.closeRadius))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L19PressStyle())
            .padding(.trailing, -7)
            .accessibilityLabel(Text(L19StoryMenuCopy.close.text(lang)))
        }
        .padding(.bottom, 1)
    }

    private var line: some View { paint(StoryToolsFace.divider).frame(height: L19StoryMenuFace.line).accessibilityHidden(true) }

    private func row(_ name: CheinCopy, note: CheinCopy?, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                words(name, note, weight: .medium, titleLine: L19StoryMenuFace.titleLine, noteLine: L19StoryMenuFace.noteLine, gap: L19StoryMenuFace.noteGap)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11 * unit, weight: .medium))
                    .foregroundStyle(skin.ink.opacity(L19StoryMenuFace.arrowAlpha))
                    .frame(minWidth: L19StoryMenuFace.arrow, minHeight: L19StoryMenuFace.arrow)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, L19StoryMenuFace.rowSide)
            .contentShape(Rectangle())
        }
        .buttonStyle(L19PressStyle())
        .accessibilityIdentifier("play.tools.\(id)")
    }

    /// 网页列表上面那种单独一块的行。
    private var trip: some View {
        Button { onOpen(.recap) } label: {
            words(L19StoryMenuCopy.trip, L19StoryMenuCopy.tripNote, weight: .semibold, titleLine: L19StoryMenuFace.pillTitleLine, noteLine: L19StoryMenuFace.pillNoteLine, gap: 0)
                .padding(.horizontal, L19StoryMenuFace.pillSide)
                .padding(.vertical, L19StoryMenuFace.pillTop)
                .background(paint(StoryToolsFace.panel), in: RoundedRectangle(cornerRadius: L19StoryMenuFace.pillRadius, style: .circular))
                .contentShape(Rectangle())
        }
        .buttonStyle(L19PressStyle())
        .padding(.bottom, L19StoryMenuFace.pillAfter)
        .accessibilityIdentifier("play.tools.recap")
    }

    private func words(_ name: CheinCopy, _ note: CheinCopy?, weight: Font.Weight, titleLine: Double, noteLine: Double, gap: Double) -> some View {
        VStack(alignment: .leading, spacing: gap) {
            Text(name.text(lang))
                .font(.system(size: L19StoryMenuFace.title * unit, weight: weight))
                .foregroundStyle(skin.ink)
                .frame(minHeight: titleLine * unit)
            if let note {
                Text(note.text(lang))
                    .font(.system(size: L19StoryMenuFace.note * unit, weight: weight == .semibold ? .medium : .regular))
                    .foregroundStyle(skin.inkSoft)
                    .frame(minHeight: noteLine * unit)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 没读到：有旧的就接着看旧的，都能再试。
    private var failed: some View {
        HStack(spacing: 12) {
            Image(systemName: "wifi.slash").foregroundStyle(skin.inkSoft).accessibilityHidden(true)
            Text((read == nil ? L19StoryMenuCopy.failed : L19StoryMenuCopy.stale).text(lang))
                .font(.subheadline)
                .foregroundStyle(skin.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onRetry) {
                Text(L19StoryMenuCopy.retry.text(lang))
                    .font(.system(size: 13.5 * unit, weight: .semibold))
                    .foregroundStyle(skin.ink)
                    .padding(.horizontal, 14)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L19PressStyle())
            .accessibilityIdentifier("play.tools.retry")
        }
        .padding(12)
        .background(paint(StoryToolsFace.panel), in: RoundedRectangle(cornerRadius: L19StoryMenuFace.pillRadius, style: .circular))
        .padding(.bottom, L19StoryMenuFace.pillAfter)
    }

    private func paint(_ c: RGBA) -> Color { Color(.sRGB, red: c.r, green: c.g, blue: c.b, opacity: c.a) }
}
