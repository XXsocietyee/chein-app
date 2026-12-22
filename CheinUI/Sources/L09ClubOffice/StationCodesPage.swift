import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - station-codes (站点码)
//
// HTML: proto/pages/zz-bets-clubs/zz-station-codes.js (spec handoff/ui2-1222/r3-phones.html #pr).
// 1 layout: the page shows the sheet of paper; 一页四张 / 一张一页 / 小贴纸 (every code moves from its old place to its new
//   one); tapping a code leaves it out; the title counts codes and sheets; 打印 opens the system print panel with a PDF
//   drawn in points; the share button saves the same PDF.
// 2 check (pushed from ⋯ → 挨个扫一遍): tap a station, scan its door; 贴对了 / 贴错门了 with the two to swap / another
//   session / an old set / not ours; camera refused → type the letters under the code. 贴完了 only when all are right.
// 3 ⋯ → 换一套码 with a confirmation; the printed codes stop working at once.
// Who may open it: the club's host and admins with the director right (`L09DeskAccess.canDirect`).

@MainActor final class StationCodesStore: ObservableObject {
    enum Phase: Equatable { case loading, ready, error, notOpen, noPermission, missingParam }

    @Published var phase: Phase = .loading
    @Published private(set) var codes: StationCodesSet?
    @Published var size: StationCodesSize = .four
    @Published var leftOut: Set<String> = []
    @Published var sheet = 0
    @Published var check = StationCodesCheck()
    /// Codes this device saw replaced by 换一套码 (to say 这是旧码 instead of 别的场次).
    @Published private(set) var replaced: Set<String> = []
    @Published private(set) var renewed = false
    @Published private(set) var renewing = false
    private var images: [String: CGImage] = [:]
    let source: StationCodesSource

    init(source: StationCodesSource) { self.source = source }

    var stations: [StationCodesStation] { codes?.stations ?? [] }
    var printCount: Int { StationCodesPrintList.stations(stations, leftOut: leftOut).count }
    var printSheets: Int { size.sheets(for: printCount) }
    /// Sheets in the preview: every code keeps its place, left-out ones stay dimmed so they can be tapped back.
    var previewSheets: Int { max(1, size.sheets(for: stations.count)) }

    /// Bumped by `reset()`; a reply for an older account or session is dropped.
    private var generation = 0

    func load(sessionID: Int?) async {
        guard let sessionID else { phase = .missingParam; return }
        phase = codes == nil ? .loading : phase
        let asked = generation
        let result = await source.stationCodes(sessionID: sessionID)
        guard asked == generation else { return }
        apply(result)
    }

    /// The account or the session changed: nothing of the old one stays on screen.
    func reset() {
        generation += 1
        codes = nil
        leftOut = []
        sheet = 0
        check = StationCodesCheck()
        replaced = []
        renewed = false
        phase = .loading
    }

    private func apply(_ result: CheinLoad<StationCodesSet>) {
        switch result {
        case .loading: phase = .loading
        case .empty: phase = .error
        case .failed(let message):
            switch message {
            case StationCodesMessage.notOpen: phase = .notOpen
            case L09LoadMessage.noPermission: phase = .noPermission
            case L09LoadMessage.missingParam: phase = .missingParam
            default: phase = .error
            }
        case .loaded(let value):
            guard value.role.mayManage else { codes = nil; phase = .noPermission; return }
            codes = value
            leftOut = leftOut.filter { id in value.stations.contains { $0.id == id } }
            phase = value.stations.isEmpty ? .error : .ready
        }
    }

    /// 换一套码. Only a confirmed new set from the server changes anything on screen.
    func renew() async -> Bool {
        guard let current = codes, !renewing else { return false }
        renewing = true
        defer { renewing = false }
        let asked = generation
        let result = await source.replaceStationCodes(sessionID: current.sessionID)
        guard asked == generation, case .loaded(let fresh) = result, fresh.role.mayManage else { return false }
        replaced.formUnion(current.stations.map(\.code))
        codes = fresh
        check = StationCodesCheck()
        renewed = true
        return true
    }

    func toggle(_ station: StationCodesStation) {
        if leftOut.contains(station.id) { leftOut.remove(station.id) } else { leftOut.insert(station.id) }
    }

    func setSize(_ new: StationCodesSize) {
        // Keep the first code of the sheet in view on the new size.
        let first = stations.indices.first { size.cell(of: $0).sheet == sheet } ?? 0
        size = new
        sheet = min(new.cell(of: first).sheet, previewSheets - 1)
    }

    func record(_ scanned: String, at station: StationCodesStation) -> StationCodesVerdict {
        let index = stations.firstIndex(of: station) ?? 0
        let verdict = StationCodesJudge.verdict(scanned, at: index, stations: stations, replaced: replaced)
        check.record(verdict, for: station.id, in: stations)
        return verdict
    }

    func image(for code: String) -> CGImage? {
        if let hit = images[code] { return hit }
        let made = StationCodesSymbol.make(code)?.image()
        if let made { images[code] = made }
        return made
    }

    #if DEBUG
    /// Prototype states in previews and CheinHost (samples only).
    func seed(_ state: String) {
        switch state {
        case "one": size = .one
        case "stickers": size = .stickers
        case "left-out": if let second = stations.dropFirst().first { leftOut = [second.id] }
        case "none": leftOut = Set(stations.map(\.id))
        case "wrong-door":
            if stations.count > 3 {
                _ = record(stations[0].code, at: stations[0])
                _ = record(stations[3].code, at: stations[2])
            }
        case "foreign": if stations.count > 1 { _ = record(stations[0].code, at: stations[0]); _ = record("CHEIN-4KX9TQ2M", at: stations[1]) }
        case "not-ours": if stations.count > 1 { _ = record(stations[0].code, at: stations[0]); _ = record("TABLE-07", at: stations[1]) }
        case "check", "scanning", "camera-refused": if let first = stations.first { _ = record(first.code, at: first) }
        case "all-right": stations.forEach { _ = record($0.code, at: $0) }
        case "new-set": renewed = true
        default: break
        }
    }
    #endif
}

struct StationCodesPage: View {
    static let states = ["normal", "one", "stickers", "left-out", "none", "many", "check", "scanning", "wrong-door", "foreign", "not-ours",
                         "camera-refused", "all-right", "renew", "new-set", "loading", "error", "not-open", "no-permission", "missing-param"]
    static let checkStates: Set<String> = ["check", "scanning", "wrong-door", "foreign", "not-ours", "camera-refused", "all-right"]

    let state: String
    let params: [String: String]
    @StateObject private var store: StationCodesStore
    @State private var checking = false
    @State private var confirmRenew = false
    @State private var printFailed = false
    @State private var sizeTick = 0
    @State private var toggleTick = 0
    /// The session and account the codes on screen belong to. `.task(id:)` also runs again when the check page
    /// pops; the same key then reads and seeds nothing.
    @State private var loadedKey: String?
    @Environment(\.cheinMe) private var me
    @Environment(\.cheinLang) private var lang
    @Environment(\.office) private var office
    @Environment(\.cheinPushedPage) private var pushed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(state: String, params: [String: String] = [:]) {
        self.state = state
        self.params = params
        let source = StationCodesSources.current()
        #if DEBUG
        if let sample = source as? StationCodesSample { sample.count = state == "many" ? 14 : 4 }
        #endif
        _store = StateObject(wrappedValue: StationCodesStore(source: source))
    }

    private var isSample: Bool {
        #if DEBUG
        return store.source is StationCodesSample
        #else
        return false
        #endif
    }

    private func t(_ zh: String, _ en: String) -> String { CheinCopy(zh: zh, en: en).text(lang) }

    var body: some View {
        content
            .background(CheinColor.ground.ignoresSafeArea())
            .navigationTitle(title)
            .officeTitleMode(large: true)
            .toolbar { toolbar }
            .alert(t("换一套码？", "Replace every code?"), isPresented: $confirmRenew) {
                Button(t("换一套", "Replace"), role: .destructive) {
                    Task { @MainActor in
                        let ok = await store.renew()
                        office.report(ok ? CheinCopy(zh: "已换成新码", en: "New codes are ready") : CheinCopy(zh: "没换成，旧码还能用", en: "Not replaced. The old codes still work"),
                                      ok ? .success : .error)
                    }
                }
                Button(t("取消", "Cancel"), role: .cancel) {}
            } message: {
                Text(t("打印出来的码马上失效，要重新打印、重新贴。", "The printed codes stop working at once. Print and put up the new ones."))
            }
            .alert(t("没能打开打印", "Can't print here"), isPresented: $printFailed) {
                Button(t("好", "OK"), role: .cancel) {}
            }
            .navigationDestination(isPresented: $checking) {
                StationCodesCheckView(store: store, startState: isSample ? state : "normal")
            }
            .cheinHaptic(.selection, trigger: sizeTick)
            .cheinHaptic(.selection, trigger: toggleTick)
            .task(id: readKey) {
                guard loadedKey != readKey else { return }
                let first = loadedKey == nil
                loadedKey = readKey
                if !first {
                    // signed in, out or as someone else: drop the codes and read again
                    checking = false
                    store.reset()
                    await store.load(sessionID: StationCodesSources.sessionID(params) ?? (isSample ? 1222 : nil))
                    return
                }
                if isSample, state == "loading" { return }
                if isSample, state == "error" { store.phase = .error; return }
                if isSample, state == "not-open" { store.phase = .notOpen; return }
                if isSample, state == "no-permission" { store.phase = .noPermission; return }
                await store.load(sessionID: StationCodesSources.sessionID(params) ?? (isSample ? 1222 : nil))
                #if DEBUG
                if isSample {
                    store.seed(state)
                    if Self.checkStates.contains(state) { checking = true }
                    if state == "renew" { confirmRenew = true }
                }
                #endif
            }
            .environment(\.colorScheme, .dark)
            .cheinPageColorScheme(.dark)
            .cheinRoleBoundary(fixed: .dark)
            .preferredColorScheme(.dark)
    }

    private var readKey: String {
        StationCodesRules.readKey(sessionID: StationCodesSources.sessionID(params), account: store.source.stationCodesAccountKey, me: me?.nickname)
    }

    private var title: String {
        switch store.phase {
        case .ready:
            let n = store.printCount
            return n == 0 ? t("一个码也没选", "No code selected") : t("\(n) 个码，\(store.printSheets) 张纸", StationCodesCount.english(codes: n, sheets: store.printSheets))
        default:
            return t("站点码", "Station codes")
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        if !pushed {
            ToolbarItem(placement: .officeLead) { CheinBackButton { office.back() } }
        }
        if store.phase == .ready {
            ToolbarItem(placement: .officeTrail) {
                Menu {
                    Button { checking = true } label: { Label(t("挨个扫一遍", "Check each door"), systemImage: "qrcode.viewfinder") }
                    Button { confirmRenew = true } label: { Label(t("换一套码", "Replace codes"), systemImage: "arrow.triangle.2.circlepath") }
                        .disabled(store.renewing)
                } label: {
                    Image(systemName: "ellipsis")
                }
                .accessibilityLabel(Text(t("更多", "More")))
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch store.phase {
        case .loading:
            ScrollView {
                VStack(spacing: CheinSpace.cardGap) {
                    RoundedRectangle(cornerRadius: 19).fill(CheinColor.surface).frame(height: 38)
                    Rectangle().fill(CheinColor.surface).aspectRatio(210 / 297, contentMode: .fit).frame(maxWidth: 320)
                }
                .padding(CheinSpace.side)
                .redacted(reason: .placeholder)
            }
            .overlay { ProgressView() }
            .accessibilityLabel(Text(t("正在加载", "Loading")))
        case .error:
            ContentUnavailableView {
                Label(t("站点码没加载出来", "Station codes didn't load"), systemImage: "exclamationmark.triangle")
            } actions: {
                Button(t("重试", "Try again")) {
                    Task { @MainActor in await store.load(sessionID: StationCodesSources.sessionID(params) ?? (isSample ? 1222 : nil)) }
                }
                .buttonStyle(.cheinSecondary)
            }
        case .notOpen:
            CheinUnavailable(.notOpen, actionTitle: CheinCopy(zh: "返回", en: "Back")) { office.back() }
        case .noPermission:
            ContentUnavailableView {
                Label(t("只有主办和管理员能打印站点码", "Only the host and admins can print station codes"), systemImage: "lock")
            } actions: {
                Button(t("返回", "Back")) { office.back() }.buttonStyle(.cheinSecondary)
            }
        case .missingParam:
            ContentUnavailableView {
                Label(t("没有找到这一场", "Session not found"), systemImage: "calendar.badge.exclamationmark")
            } actions: {
                Button(t("返回", "Back")) { office.back() }.buttonStyle(.cheinSecondary)
            }
        case .ready:
            layout
        }
    }

    // MARK: 1 · layout

    private var layout: some View {
        ScrollView {
            VStack(spacing: CheinSpace.cardGap) {
                CheinSegmentedChoice(t("大小", "Size"), selection: Binding(
                    get: { store.size },
                    set: { new in
                        guard new != store.size else { return }
                        withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.86)) { store.setSize(new) }
                        sizeTick += 1
                    }
                ), options: [(.four, t("一页四张", "4 per page")), (.one, t("一张一页", "1 per page")), (.stickers, t("小贴纸", "Stickers"))])
                paper
                if store.previewSheets > 1 { pager }
                if store.renewed {
                    Text(t("新码，旧的已失效", "New codes. The old ones no longer work"))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.cardGap)
        }
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .bottom) { footer }
    }

    private var paper: some View {
        StationCodesSheetLayout(size: store.size) {
            ForEach(Array(store.stations.enumerated()), id: \.element.id) { index, station in
                let onSheet = store.size.cell(of: index).sheet == store.sheet
                codeCell(station)
                    .layoutValue(key: StationCodesSlot.self, value: index)
                    .opacity(onSheet ? 1 : 0)
                    .allowsHitTesting(onSheet)
                    .accessibilityHidden(!onSheet)
            }
        }
        .aspectRatio(210 / 297, contentMode: .fit)
        .background(Color.white)
        .frame(maxWidth: 340)
        .background(alignment: .topLeading) {
            if store.previewSheets > 1 {
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(Color(white: 0.87)).offset(x: 18, y: 14)
                    Rectangle().fill(Color(white: 0.94)).offset(x: 9, y: 7)
                }
                .accessibilityHidden(true)
            }
        }
        .shadow(color: .black.opacity(0.6), radius: 25, y: 18)
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.large) // the paper is a picture of the print; the controls around it scale
        // Alongside the scroll view's own pan: only a mostly horizontal drag turns the sheet.
        .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { value in
            let dx = value.translation.width, dy = value.translation.height
            guard abs(dx) > 50, abs(dx) > abs(dy) * 1.5 else { return }
            turn(dx < 0 ? 1 : -1)
        })
    }

    private func codeCell(_ station: StationCodesStation) -> some View {
        let out = store.leftOut.contains(station.id)
        let pad: CGFloat = store.size == .one ? 40 : store.size == .four ? 18 : 8
        return Button {
            store.toggle(station)
            toggleTick += 1
        } label: {
            VStack(spacing: 2) {
                if let image = store.image(for: station.code) {
                    Image(decorative: image, scale: 1)
                        .interpolation(.none)
                        .resizable()
                        .aspectRatio(1, contentMode: .fit)
                }
                Text(verbatim: "\(station.number) · \(station.name)")
                    .font(.chein(store.size == .one ? .title2 : store.size == .four ? .footnote : .caption, weight: .bold))
                    .minimumScaleFactor(0.5)
                Text(verbatim: station.code)
                    .font(.chein(store.size == .one ? .subhead : .caption))
                    .fontDesign(.monospaced)
                    .minimumScaleFactor(0.4)
                if store.size != .stickers {
                    Text(StationCodesPDF.hint(lang))
                        .font(.chein(store.size == .one ? .subhead : .caption))
                        .foregroundStyle(Color(white: 0.42))
                        .minimumScaleFactor(0.5)
                }
            }
            .foregroundStyle(Color.black)
            .opacity(out ? 0.14 : 1)
            .padding(.horizontal, pad)
            .padding(.vertical, pad / 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .overlay {
                if store.size != .one {
                    Rectangle().strokeBorder(Color(white: 0.77), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(t("第 \(station.number) 站 \(station.name)", "Stop \(station.number) \(station.name)")))
        .accessibilityValue(Text(out ? t("不打印", "Left out") : t("打印", "Printed")))
        .accessibilityAddTraits(.isToggle)
    }

    private var pager: some View {
        HStack(spacing: CheinSpace.cardGap) {
            Button { turn(-1) } label: { Image(systemName: "chevron.left") }
                .buttonStyle(CheinPaperCircleStyle())
                .disabled(store.sheet == 0)
                .accessibilityLabel(Text(t("上一张", "Previous sheet")))
            Text(verbatim: "\(store.sheet + 1) / \(store.previewSheets)")
                .font(.chein(.subhead))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityLabel(Text(t("第 \(store.sheet + 1) 张，共 \(store.previewSheets) 张", "Sheet \(store.sheet + 1) of \(store.previewSheets)")))
            Button { turn(1) } label: { Image(systemName: "chevron.right") }
                .buttonStyle(CheinPaperCircleStyle())
                .disabled(store.sheet >= store.previewSheets - 1)
                .accessibilityLabel(Text(t("下一张", "Next sheet")))
        }
    }

    private func turn(_ step: Int) {
        let next = min(max(0, store.sheet + step), store.previewSheets - 1)
        guard next != store.sheet else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { store.sheet = next }
        sizeTick += 1
    }

    private var footer: some View {
        let none = store.printCount == 0
        return HStack(spacing: 8) {
            Button {
                guard let pdf = StationCodesPDF.data(stations: store.stations, leftOut: store.leftOut, size: store.size, lang: lang),
                      StationCodesPrinter.present(pdf, jobName: StationCodesPDF.title(lang)) else {
                    printFailed = true
                    return
                }
            } label: {
                Label(t("打印", "Print"), systemImage: "printer")
            }
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            .disabled(none)
            ShareLink(item: StationCodesPDFFile(stations: store.stations, leftOut: store.leftOut, size: store.size, lang: lang),
                      preview: SharePreview(t("站点码", "Station codes"))) {
                Image(systemName: "arrow.down.to.line")
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            }
            .buttonStyle(CheinPaperCircleStyle())
            .disabled(none)
            .accessibilityLabel(Text(t("存成 PDF", "Save as PDF")))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 8)
    }
}

/// Places every code on its cell of the current size; a size change moves each code from its old cell to the new one.
struct StationCodesSheetLayout: Layout {
    var size: StationCodesSize

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: CGSize(width: 300, height: 424))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let w = bounds.width / CGFloat(size.columns), h = bounds.height / CGFloat(size.rows)
        for view in subviews {
            let cell = size.cell(of: view[StationCodesSlot.self])
            view.place(at: CGPoint(x: bounds.minX + CGFloat(cell.column) * w, y: bounds.minY + CGFloat(cell.row) * h),
                       anchor: .topLeading, proposal: ProposedViewSize(width: w, height: h))
        }
    }
}

struct StationCodesSlot: LayoutValueKey {
    static let defaultValue = 0
}

// MARK: - 2 · check on site

struct StationCodesCheckView: View {
    @ObservedObject var store: StationCodesStore
    let startState: String
    @State private var scanning: StationCodesStation?
    @State private var typing: StationCodesStation?
    @State private var typeAfterScan: StationCodesStation?
    @State private var refused = false
    @State private var rightTick = 0
    @State private var problemTick = 0
    @State private var pendingVerdict: StationCodesVerdict?
    @State private var started = false
    @ScaledMetric(relativeTo: .body) private var cardHeight: CGFloat = 158
    @Environment(\.cheinLang) private var lang
    @Environment(\.office) private var office
    @Environment(\.dismiss) private var dismiss

    private func t(_ zh: String, _ en: String) -> String { CheinCopy(zh: zh, en: en).text(lang) }
    private var stations: [StationCodesStation] { store.stations }

    /// Title and the one line under it.
    private var head: (String, String) {
        let total = stations.count, right = store.check.rightCount(stations)
        if let id = store.check.focus, let verdict = store.check.results[id], let at = stations.first(where: { $0.id == id }) {
            switch verdict {
            case .wrongDoor(_, let swap):
                return (t("贴错门了", "Wrong door"), t("把第 \(swap.0) 站和第 \(swap.1) 站的换过来，再扫一次", "Swap stops \(swap.0) and \(swap.1), then scan again"))
            case .otherSession:
                return (t("不是这一场的码", "Not this session's code"), t("第 \(at.number) 站贴的是别的场次的码，换成这一场的", "Stop \(at.number) has another session's code"))
            case .oldSet:
                return (t("这是旧码", "An old code"), t("第 \(at.number) 站贴的码已经换掉了，贴新打印的", "Stop \(at.number) has a replaced code. Put up the new one"))
            case .notOurs:
                return (t("不是城瘾的码", "Not a Chein code"), t("第 \(at.number) 站扫到的不是站点码，贴这一站的码", "Stop \(at.number) has no station code"))
            case .right:
                break
            }
        }
        let title = right == total ? t("\(total) 张都贴对了", "All \(total) are right") : t("还差 \(total - right) 张", "\(total - right) to go")
        return (title, t("站到门口，点这一站，扫墙上的码", "At each door, tap the stop and scan the code"))
    }

    private func line(_ verdict: StationCodesVerdict?) -> String {
        switch verdict {
        case nil: return t("点一下，开始扫", "Tap to scan")
        case .right?: return t("贴对了", "Right")
        case .wrongDoor(let found, _)?:
            let number = stations.indices.contains(found) ? stations[found].number : found + 1
            return t("扫到第 \(number) 站的码", "Has stop \(number)'s code")
        case .otherSession?: return t("别的场次的码", "Another session")
        case .oldSet?: return t("换掉的旧码", "Old code")
        case .notOurs?: return t("不是城瘾的码", "Not ours")
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(head.1)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(stations) { station in card(station) }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.cardGap)
        }
        .scrollContentBackground(.hidden)
        .background(CheinColor.ground.ignoresSafeArea())
        .navigationTitle(head.0)
        .officeTitleMode(large: true)
        .safeAreaInset(edge: .bottom) {
            Button(t("贴完了", "All up")) {
                office.report(CheinCopy(zh: "已贴完 \(stations.count) 张", en: "All \(stations.count) codes are up"), .success)
                dismiss()
            }
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            .disabled(!store.check.allRight(stations))
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, 8)
        }
        .cheinHaptic(.success, trigger: rightTick)
        .cheinHaptic(.warning, trigger: problemTick)
        .stationCodesCover(item: $scanning, onDismiss: {
            // Haptics wait until the camera is gone; typing opens only after the cover closed (one sheet at a time).
            if let verdict = pendingVerdict { feedback(verdict); pendingVerdict = nil }
            if let next = typeAfterScan { typeAfterScan = nil; typing = next }
        }) { station in
            scannerCover(station)
        }
        .sheet(item: $typing) { station in
            StationCodesTypeSheet(station: station, refused: refused) { code in
                feedback(store.record(code, at: station))
            }
        }
        .onAppear {
            guard !started else { return }
            started = true
            #if DEBUG
            if startState == "camera-refused", stations.count > 1 { refused = true; typing = stations[1] }
            if startState == "scanning", stations.count > 1 { scanning = stations[1] }
            #endif
        }
    }

    private func feedback(_ verdict: StationCodesVerdict) {
        if verdict.isRight { rightTick += 1 } else { problemTick += 1 }
        let (title, sub) = head
        L09LiveAnnounce.post("\(title)。\(sub)")
    }

    private func card(_ station: StationCodesStation) -> some View {
        let verdict = store.check.results[station.id]
        let right = verdict?.isRight == true, problem = verdict != nil && !right
        let symbol: String = {
            switch verdict {
            case .right?: return "checkmark"
            case .wrongDoor?: return "arrow.left.arrow.right"
            case nil: return "qrcode"
            default: return "xmark"
            }
        }()
        return Button {
            open(station)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top) {
                    Text(verbatim: "\(station.number)")
                        .font(.chein(.largeTitle, weight: .heavy))
                        .monospacedDigit()
                    Spacer(minLength: 4)
                    Image(systemName: symbol)
                        .font(.chein(.footnote, weight: .semibold))
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(right ? CheinColor.primaryText : CheinColor.raised))
                        .foregroundStyle(right ? CheinColor.primaryFill : CheinColor.textPrimary)
                }
                Spacer(minLength: 12)
                Text(station.name)
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.leading)
                Text(line(verdict))
                    .font(.chein(.footnote))
                    .foregroundStyle(right ? CheinColor.primaryText.opacity(0.6) : problem ? CheinColor.textPrimary : CheinColor.textSecondary)
                    .multilineTextAlignment(.leading)
            }
            .foregroundStyle(right ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: cardHeight, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(right ? CheinColor.primaryFill : CheinColor.surface))
            .overlay {
                if problem {
                    RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(CheinColor.textPrimary, lineWidth: 2)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.cheinCard)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(t("第 \(station.number) 站 \(station.name)", "Stop \(station.number) \(station.name)")))
        .accessibilityValue(Text(line(verdict)))
        .accessibilityHint(Text(t("扫这一站的码", "Scan this stop's code")))
    }

    /// The camera is asked for only now, when a station is tapped.
    private func open(_ station: StationCodesStation) {
        if store.check.results[station.id].map({ !$0.isRight }) == true { store.check.clear(station.id, in: stations) }
        Task { @MainActor in
            switch await StationCodesCamera.access() {
            case .granted: refused = false; scanning = station
            case .refused: refused = true; typing = station
            case .unavailable: refused = false; typing = station
            }
        }
    }

    private func scannerCover(_ station: StationCodesStation) -> some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                #if canImport(VisionKit) && os(iOS)
                StationCodesScannerView { code in
                    pendingVerdict = store.record(code, at: station)
                    scanning = nil
                }
                .ignoresSafeArea()
                #else
                CheinColor.ground.ignoresSafeArea()
                #endif
                Button {
                    typeAfterScan = station
                    scanning = nil
                } label: {
                    Label(t("扫不出来，输入码下面的字母", "Type the letters instead"), systemImage: "keyboard")
                }
                .buttonStyle(.cheinSecondary)
                .padding(CheinSpace.side)
            }
            .navigationTitle(t("第 \(station.number) 站 · \(station.name)", "Stop \(station.number) · \(station.name)"))
            .officeTitleMode(large: false)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { scanning = nil } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(Text(t("关闭", "Close")))
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .preferredColorScheme(.dark)
    }
}

extension View {
    /// Full-screen camera on iPhone; a sheet where full-screen covers do not exist (macOS).
    @ViewBuilder
    func stationCodesCover<Item: Identifiable, Cover: View>(item: Binding<Item?>, onDismiss: @escaping () -> Void,
                                                           @ViewBuilder content: @escaping (Item) -> Cover) -> some View {
        #if os(iOS)
        fullScreenCover(item: item, onDismiss: onDismiss, content: content)
        #else
        sheet(item: item, onDismiss: onDismiss, content: content)
        #endif
    }
}

/// Camera refused, or the code will not scan: type the letters printed under it.
struct StationCodesTypeSheet: View {
    let station: StationCodesStation
    let refused: Bool
    let onCode: (String) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private func t(_ zh: String, _ en: String) -> String { CheinCopy(zh: zh, en: en).text(lang) }
    private var code: String { StationCodesFormat.normalized(text) }
    private var valid: Bool { StationCodesFormat.isValid(code) }
    private var showsError: Bool { !valid && text.replacingOccurrences(of: StationCodesFormat.prefix, with: "").count >= 3 }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 0) {
                        Text(verbatim: StationCodesFormat.prefix)
                            .foregroundStyle(CheinColor.textSecondary)
                            .accessibilityHidden(true)
                        TextField(t("码下面的字母", "Letters under the code"), text: $text)
                            .focused($focused)
                            .autocorrectionDisabled()
                            #if os(iOS)
                            .textInputAutocapitalization(.characters)
                            .keyboardType(.asciiCapable)
                            #endif
                            .submitLabel(.done)
                            .onSubmit(submit)
                            .accessibilityLabel(Text(t("码下面的字母", "Letters under the code")))
                    }
                    .font(.chein(.title3))
                    .fontDesign(.monospaced)
                } header: {
                    Text(refused ? t("相机没打开。输入码下面的字母", "Camera is off. Type the letters under the code") : t("输入码下面的字母", "Type the letters under the code"))
                } footer: {
                    if showsError {
                        Text(t("码是 CHEIN- 后面 3 到 24 位字母或数字", "A code is CHEIN- and 3 to 24 letters or digits"))
                    }
                }
                #if canImport(UIKit) && os(iOS)
                if refused {
                    Section {
                        Button(t("去设置打开相机", "Turn on the camera in Settings")) {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                    }
                }
                #endif
            }
            .scrollContentBackground(.hidden)
            .background(CheinColor.sheet.ignoresSafeArea())
            .navigationTitle(t("第 \(station.number) 站 · \(station.name)", "Stop \(station.number) · \(station.name)"))
            .officeTitleMode(large: false)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(t("取消", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(t("核对", "Check"), action: submit).disabled(!valid)
                }
            }
            .onChange(of: text) { _, new in
                let clean = String(new.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }.prefix(30))
                if clean != new { text = clean }
            }
            .onAppear { focused = true }
        }
        .presentationDetents([.medium, .large])
        .environment(\.colorScheme, .dark)
        .preferredColorScheme(.dark)
    }

    private func submit() {
        guard valid else { return }
        onCode(code)
        dismiss()
    }
}

#if DEBUG
#Preview("站点码") {
    NavigationStack { StationCodesPage(state: "normal") }
}

#Preview("站点码 · 贴错门了") {
    NavigationStack { StationCodesPage(state: "wrong-door") }
}
#endif
