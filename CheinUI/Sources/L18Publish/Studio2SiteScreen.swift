import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// studio2-site · 去现场看过 (ui2-1222 spec `r3-phones.html` §st; HTML `proto/pages/studio2/zz-studio2-site.js`).
///
/// One door per chapter that has a place. Colour photo = checked (30 days), black and white = expired, empty frame =
/// never visited; the line under the name says the same, so colour is never the only sign. An open door starts the
/// visit at the door (photo, then one question at a time); a checked door opens its opening hours.
/// The page never reads the phone's position and never uploads a photo.
///
/// Route params: `draftID`. The HTML's bottom 回到故事 is the system back here (NATIVE-RULES R1); opened as the first
/// page (a link), the system Close stands for it.
struct Studio2SiteScreen: View {
    var state: String
    @StateObject private var model: Studio2SiteModel
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @Environment(\.scenePhase) private var scenePhase
    @State private var visit: Studio2SiteVisit?
    @State private var hoursRoute: Studio2SiteHoursRoute?
    @State private var route: L18Route?
    /// What happens once the visit cover is gone: that place's hours page.
    @State private var afterVisit: AfterVisit?
    /// The list is on screen (not under the hours page, the editor or the visit): the turn to colour waits for it.
    @State private var listVisible = false
    @State private var forcedOpened = false

    private enum AfterVisit: Equatable {
        case hours(String)
    }

    init(state: String, params: [String: String]) {
        self.state = state
        _model = StateObject(wrappedValue: Studio2SiteModel(draftID: params["draftID"] ?? ""))
    }

    private var en: Bool { lang == .en }
    private func t(_ zh: String, _ en: String) -> String { self.en ? en : zh }

    private var title: String {
        guard model.phase == .ready, !model.doors.isEmpty else { return t("去现场看过", "Site check") }
        let n = model.missing
        return n == 0 ? t("全部已到访", "All visited") : t("剩余 \(n) 处", "\(n) remaining")
    }

    var body: some View {
        content
            .navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.large)
            #endif
            .task {
                // First time: load with the skeleton. Coming back: refresh quietly after pending writes.
                await model.appear(state: state)
                if !forcedOpened {
                    forcedOpened = true
                    openForcedState()
                }
            }
            .navigationDestination(item: $hoursRoute) { item in
                Studio2SiteHoursPage(model: model, chapterID: item.chapterID)
                    // Set at the call site so the hours page's own `palette` reads the light side.
                    .environment(\.cheinPalette, .merchant)
            }
            #if os(iOS)
            .fullScreenCover(item: $visit, onDismiss: visitClosed, content: visitCover)
            #else
            .sheet(item: $visit, onDismiss: visitClosed, content: visitCover)
            #endif
            .onChange(of: scenePhase) {
                // Back in the app after another account signed in: show that account's folder, never the old doors.
                if scenePhase == .active, model.accountChanged {
                    Task { await model.load(state: state) }
                }
            }
            .l18Push($route)
            .l18CloseWhenFirst { leave() }
            // Author look: light ground, white cards, black primary (AGENT-RULES · Look; Studio2Look).
            .studio2AuthorSide()
            .accessibilityIdentifier("studio2-site")
    }

    private func visitCover(_ current: Studio2SiteVisit) -> some View {
        Studio2SiteVisitCover(model: model, visit: current) { end in
            switch end {
            case .kept: afterVisit = .hours(current.chapterID)
            case .closed: afterVisit = nil
            }
            visit = nil
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            Studio2SiteLoading()
        case .ready where model.doors.isEmpty:
            unavailable(title: CheinCopy(zh: "暂无地点", en: "No places"), symbol: "mappin.slash",
                        action: CheinCopy(zh: "选择地点", en: "Choose place")) {
                if let first = model.draft.chapters.first {
                    route = L18Route("studio2-place", params: ["draftID": model.draftID, "chapterID": first.id])
                }
            }
        case .ready:
            doors
        case .signedOut:
            unavailable(title: CheinCopy(zh: "未登录", en: "Not signed in"), symbol: "person.crop.circle",
                        action: CheinCopy(zh: "返回", en: "Back")) { leave() }
        case .missing:
            unavailable(title: CheinCopy(zh: "草稿不存在", en: "Draft not found"), symbol: "doc.questionmark",
                        action: CheinCopy(zh: "返回", en: "Back")) { leave() }
        case .unreadable:
            unavailable(title: CheinCopy(zh: "读取失败", en: "Couldn't load"), symbol: "exclamationmark.triangle",
                        action: CheinCopy(zh: "重试", en: "Try again")) {
                Task { await model.load() }
            }
        }
    }

    private var doors: some View {
        ScrollView {
            // Proto `.dr` doors 8 pt apart; `.S` line 13.5 px grey above them.
            LazyVStack(alignment: .leading, spacing: CheinRadius.xs) {
                Studio2SiteSubtitle(text: t("\(model.draft.title) · \(model.doors.count) 个地点", "\(model.draft.title) · \(model.doors.count) places"))
                    .padding(.bottom, CheinRadius.xs)
                ForEach(model.doors) { door in
                    let status = model.status(door.chapter)
                    Button {
                        open(door.chapter.id, status: status)
                    } label: {
                        Studio2SiteDoorCard(number: door.number, chapter: door.chapter, status: status,
                                            photo: model.photo(for: door.chapter),
                                            sample: status == .never ? nil : model.samplePictures[door.chapter.id],
                                            pending: model.justChecked == door.chapter.id,
                                            listVisible: listVisible) {
                            if model.justChecked == door.chapter.id { model.justChecked = nil }
                        }
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(status == .expired ? t("重新拍摄", "Retake") : t("拍摄", "Take photo"), systemImage: "camera") { startVisit(door.chapter.id) }
                        Button(t("营业时间", "Opening hours"), systemImage: "clock") {
                            hoursRoute = Studio2SiteHoursRoute(chapterID: door.chapter.id)
                        }
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.titleToContent)
        }
        .onAppear { listVisible = true }
        .onDisappear { listVisible = false }
    }

    private func open(_ chapterID: String, status: Studio2SiteStatus) {
        if status.counts {
            hoursRoute = Studio2SiteHoursRoute(chapterID: chapterID)
        } else {
            startVisit(chapterID)
        }
    }

    private func startVisit(_ chapterID: String) {
        guard var next = model.visit(for: chapterID) else { return }
        #if DEBUG
        if model.isSample { next.cameraRefused = state == "camera-denied" }
        #endif
        visit = next
    }

    private func visitClosed() {
        guard let after = afterVisit else { return }
        afterVisit = nil
        switch after {
        case .hours(let id):
            hoursRoute = Studio2SiteHoursRoute(chapterID: id)
        }
    }

    /// Review states of the DEBUG sample: open the hours or the door at the matching step.
    private func openForcedState() {
        #if DEBUG
        guard model.isSample, model.phase == .ready else { return }
        switch state {
        case "hours", "closed":
            hoursRoute = Studio2SiteHoursRoute(chapterID: "c3")
        case "door", "camera-denied", "ask", "question", "done":
            guard var next = model.visit(for: "c3") else { return }
            next.cameraRefused = state == "camera-denied"
            if state != "door" && state != "camera-denied" {
                next.samplePicture = model.samplePictures["c3"]
                next.step = 1
            }
            if state == "question" { next.answer(true) }
            if state == "done" { (0..<next.questions.count).forEach { _ in next.answer(true) } }
            visit = next
        default:
            break
        }
        #endif
    }

    /// The one studio2 state view (`L18Cuv`): icon, short title, one action; the page ground comes from the root.
    private func unavailable(title: CheinCopy, symbol: String, action: CheinCopy, run: @escaping () -> Void) -> some View {
        ScrollView {
            L18Cuv(icon: symbol, title: title, button: action, action: run)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func leave() { l18Leave(popAction, dismiss) }
}

struct Studio2SiteHoursRoute: Hashable, Identifiable {
    let chapterID: String
    var id: String { chapterID }
}

/// One door: the photo (colour / black and white / none), the chapter name, the status line and the camera mark.
struct Studio2SiteDoorCard: View {
    let number: Int
    let chapter: Studio2Chapter
    let status: Studio2SiteStatus
    let photo: Data?
    let sample: String?
    /// Just checked: grey until the list is on screen, then it turns to colour once.
    let pending: Bool
    let listVisible: Bool
    /// The turn ran (or was skipped under Reduce Motion): the list stops marking this door.
    var turned: () -> Void = {}

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinPalette) private var palette
    @ScaledMetric(relativeTo: .title3) private var minHeight: CGFloat = 98
    @ScaledMetric(relativeTo: .title3) private var mark: CGFloat = 40
    @State private var ran = false

    private var en: Bool { lang == .en }
    private func t(_ zh: String, _ en: String) -> String { self.en ? en : zh }

    private var hasPicture: Bool { status != .never && (photo != nil || sample != nil) }
    private var grey: Bool { status == .expired || (pending && !ran) }

    private var line: String {
        switch status {
        case .checked(let until): t("已到访 · \(Studio2SiteLogic.untilText(until, english: false))有效", "Visited · valid until \(Studio2SiteLogic.untilText(until, english: true))")
        case .expired: t("照片已过期", "Photo expired")
        case .never: t("未到访", "Not visited")
        }
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if hasPicture {
                Studio2SitePicture(data: photo, sample: sample)
                    .saturation(grey ? 0 : 1)
                    .contrast(grey ? 0.86 : 1)
                    .accessibilityHidden(true)
                // Scrim over the photo: the black primary fill; the ink on it is the primary text (white).
                LinearGradient(colors: [palette.primaryFill.opacity(0.62), palette.primaryFill.opacity(0.12)],
                               startPoint: .leading, endPoint: .trailing)
                    .accessibilityHidden(true)
            }
            // Proto `.dr .tx`: 19 px bold name, 13 px line; `.cam` 40 pt circle 14 pt from the edge.
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(chapter.title.isEmpty ? (chapter.place?.name ?? "") : chapter.title)
                        .font(.chein(.title3, weight: .bold))
                    Text(t("第 \(number) 章 · ", "Chapter \(number) · ") + line)
                        .font(.chein(.footnote))
                        .opacity(hasPicture ? 0.92 : 1)
                        .foregroundStyle(hasPicture ? palette.primaryText : palette.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !status.counts {
                    Image(systemName: "camera")
                        .font(.chein(.body, weight: .semibold))
                        .frame(width: mark, height: mark)
                        .foregroundStyle(hasPicture ? palette.textPrimary : palette.primaryText)
                        .background(hasPicture ? palette.surface : palette.primaryFill, in: Circle())
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .bottomLeading)
        }
        .foregroundStyle(hasPicture ? palette.primaryText : palette.textPrimary)
        .frame(maxWidth: .infinity, minHeight: minHeight)
        .background {
            if hasPicture {
                Color.clear
            } else {
                // Proto `.dr.no`: empty frame, 1.5 pt inset grey line.
                CheinRadius.continuous(CheinRadius.fieldArea)
                    .strokeBorder(palette.textTertiary.opacity(0.45), lineWidth: 1.5)
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.fieldArea))
        .contentShape(CheinRadius.continuous(CheinRadius.fieldArea))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t("第 \(number) 章 \(chapter.title)，\(chapter.place?.name ?? "")，\(line)", "Chapter \(number) \(chapter.title), \(chapter.place?.name ?? ""), \(line)"))
        .accessibilityHint(status.counts ? t("打开营业时间", "Opens the opening hours") : status == .expired ? t("重新拍摄门口照片", "Retakes the door photo") : t("拍摄门口照片", "Takes the door photo"))
        .accessibilityAddTraits(.isButton)
        .task(id: pending && listVisible) {
            guard pending, listVisible else {
                if !pending { ran = false } // ready for the next check of this door
                return
            }
            if reduceMotion {
                ran = true
                turned()
                return
            }
            try? await Task.sleep(nanoseconds: 300_000_000)
            withAnimation(.easeOut(duration: 0.7)) { ran = true }
            try? await Task.sleep(nanoseconds: 800_000_000)
            turned()
        }
    }
}

/// A kept photo, a bundled picture (DEBUG sample), or nothing.
struct Studio2SitePicture: View {
    let data: Data?
    let sample: String?
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        if let image = Self.image(data) {
            image.resizable().scaledToFill()
        } else if let sample {
            CheinPicture(sample)
        } else {
            palette.systemFill
        }
    }

    static func image(_ data: Data?) -> Image? {
        guard let data else { return nil }
        #if canImport(UIKit)
        guard let picture = UIImage(data: data) else { return nil }
        return Image(uiImage: picture)
        #elseif canImport(AppKit)
        guard let picture = NSImage(data: data) else { return nil }
        return Image(nsImage: picture)
        #else
        return nil
        #endif
    }
}

/// The grey line under the large title (proto `.S`, 13.5 px). Its own view so it reads the palette the page root
/// sets (`.studio2AuthorSide()` sits below the screen's own environment).
private struct Studio2SiteSubtitle: View {
    let text: String
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        Text(text)
            .font(.chein(.footnote))
            .monospacedDigit()
            .foregroundStyle(palette.textSecondary)
    }
}

/// The layout of the list with placeholder doors while the draft loads.
private struct Studio2SiteLoading: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    @ScaledMetric(relativeTo: .title3) private var doorHeight: CGFloat = 98

    var body: some View {
        // Proto `.skd`: 98 pt doors at 24 pt corners, 8 pt apart, in the ground's grey.
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(verbatim: "··········· · ·······")
                    .font(.chein(.footnote))
                    .foregroundStyle(palette.textSecondary)
                    .padding(.bottom, CheinRadius.xs)
                ForEach(0..<4, id: \.self) { _ in
                    CheinRadius.continuous(CheinRadius.fieldArea)
                        .fill(palette.systemFill)
                        .frame(height: doorHeight)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .redacted(reason: .placeholder)
        .accessibilityLabel(Text(lang == .en ? "Loading" : "加载中"))
    }
}
