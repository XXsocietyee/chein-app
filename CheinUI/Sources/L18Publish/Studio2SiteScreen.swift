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
/// Route params: `draftID`. The HTML's bottom 回到故事 is the system back here (NATIVE-RULES R1).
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
    /// What happens once the visit cover is gone: its hours page, or the editor at that chapter.
    @State private var afterVisit: AfterVisit?
    /// The list is on screen (not under the hours page, the editor or the visit): the turn to colour waits for it.
    @State private var listVisible = false
    @State private var forcedOpened = false

    private enum AfterVisit: Equatable {
        case hours(String)
        case editor(String)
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
        return n == 0 ? t("都看过了", "All checked") : t("还差 \(n) 处", "\(n) to check")
    }

    var body: some View {
        content
            .navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.large)
            #endif
            // Author look: light ground, white cards, black primary (AGENT-RULES · Look).
            .environment(\.colorScheme, .light)
            .cheinPageColorScheme(.light)
            .cheinRoleBoundary(fixed: .light)
            .preferredColorScheme(.light)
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
            .accessibilityIdentifier("studio2-site")
    }

    private func visitCover(_ current: Studio2SiteVisit) -> some View {
        Studio2SiteVisitCover(model: model, visit: current) { end in
            switch end {
            case .kept: afterVisit = .hours(current.chapterID)
            case .editChapter: afterVisit = .editor(current.chapterID)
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
            unavailable(title: t("没有要去的地方", "No places yet"), symbol: "mappin.slash",
                        detail: t("还没有一章选了地点", "No chapter has a place"), action: t("去选地点", "Choose a place")) {
                if let first = model.draft.chapters.first {
                    route = L18Route("studio2-place", params: ["draftID": model.draftID, "chapterID": first.id])
                }
            }
        case .ready:
            doors
        case .signedOut:
            unavailable(title: t("请先登录", "Sign in first"), symbol: "person.crop.circle", detail: nil, action: t("返回", "Back")) { leave() }
        case .missing:
            unavailable(title: t("找不到这份草稿", "Draft not found"), symbol: "doc.questionmark", detail: nil, action: t("返回", "Back")) { leave() }
        case .unreadable:
            unavailable(title: t("读不出这份草稿", "Unable to load draft"), symbol: "exclamationmark.triangle",
                        detail: t("草稿还在本机", "The draft is still on this device"), action: t("重试", "Try again")) {
                Task { await model.load() }
            }
        }
    }

    private var doors: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 8) {
                Text(t("\(model.draft.title) · \(model.doors.count) 个地点", "\(model.draft.title) · \(model.doors.count) places"))
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                    .padding(.bottom, 8)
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
                        Button(t("去拍", "Check at the door"), systemImage: "camera") { startVisit(door.chapter.id) }
                        Button(t("营业时间", "Opening hours"), systemImage: "clock") {
                            hoursRoute = Studio2SiteHoursRoute(chapterID: door.chapter.id)
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 24)
        }
        .background(.background.secondary)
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
        case .editor(let id):
            route = L18Route("studio2-editor", params: ["draftID": model.draftID, "chapterID": id])
        }
    }

    /// Review states of the DEBUG sample: open the hours or the door at the matching step.
    private func openForcedState() {
        #if DEBUG
        guard model.isSample, model.phase == .ready else { return }
        switch state {
        case "hours", "closed":
            hoursRoute = Studio2SiteHoursRoute(chapterID: "c3")
        case "door", "camera-denied", "ask", "question", "answer-gone", "done":
            guard var next = model.visit(for: "c3") else { return }
            next.cameraRefused = state == "camera-denied"
            if state != "door" && state != "camera-denied" {
                next.samplePicture = model.samplePictures["c3"]
                next.step = 1
            }
            if state == "question" { next.answer(true) }
            if state == "answer-gone" { next.answer(false) }
            if state == "done" { (0..<next.questions.count).forEach { _ in next.answer(true) } }
            visit = next
        default:
            break
        }
        #endif
    }

    private func unavailable(title: String, symbol: String, detail: String?, action: String, run: @escaping () -> Void) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            if let detail { Text(detail) }
        } actions: {
            Button(action, action: run)
                .buttonStyle(.cheinPrimary)
        }
        .background(.background.secondary)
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
    @ScaledMetric(relativeTo: .title3) private var minHeight: CGFloat = 98
    @ScaledMetric(relativeTo: .title3) private var mark: CGFloat = 40
    @State private var ran = false

    private var en: Bool { lang == .en }
    private func t(_ zh: String, _ en: String) -> String { self.en ? en : zh }

    private var hasPicture: Bool { status != .never && (photo != nil || sample != nil) }
    private var grey: Bool { status == .expired || status == .answerGone || (pending && !ran) }

    private var line: String {
        switch status {
        case .checked(let until): t("看过 · \(Studio2SiteLogic.untilText(until, english: false))有效", "Checked · valid until \(Studio2SiteLogic.untilText(until, english: true))")
        case .expired: t("照片过期了，再去一次", "Photo expired, go again")
        case .answerGone: t("答案看不到了，换一个现场问题", "Answer gone, change the on-site question")
        case .never: t("还没去过", "Not visited yet")
        }
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if hasPicture {
                Studio2SitePicture(data: photo, sample: sample)
                    .saturation(grey ? 0 : 1)
                    .contrast(grey ? 0.86 : 1)
                    .accessibilityHidden(true)
                LinearGradient(colors: [.black.opacity(0.62), .black.opacity(0.12)], startPoint: .leading, endPoint: .trailing)
                    .accessibilityHidden(true)
            }
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(chapter.title.isEmpty ? (chapter.place?.name ?? "") : chapter.title)
                        .font(.title3.bold())
                    Text(t("第 \(number) 章 · ", "Chapter \(number) · ") + line)
                        .font(.footnote)
                        .opacity(hasPicture ? 0.92 : 1)
                        .foregroundStyle(hasPicture ? AnyShapeStyle(Color.white) : AnyShapeStyle(.secondary))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !status.counts {
                    Image(systemName: "camera")
                        .font(.body.weight(.semibold))
                        .frame(width: mark, height: mark)
                        .foregroundStyle(hasPicture ? Color.black : Color.white)
                        .background(hasPicture ? Color.white : Color.black, in: Circle())
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .bottomLeading)
        }
        .foregroundStyle(hasPicture ? Color.white : Color.primary)
        .frame(maxWidth: .infinity, minHeight: minHeight)
        .background {
            if hasPicture {
                Color.clear
            } else {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.secondary.opacity(0.45), lineWidth: 1.5)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t("第 \(number) 章 \(chapter.title)，\(chapter.place?.name ?? "")，\(line)", "Chapter \(number) \(chapter.title), \(chapter.place?.name ?? ""), \(line)"))
        .accessibilityHint(status.counts ? t("打开营业时间", "Opens the opening hours") : t("去门口拍一张", "Starts the check at the door"))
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

    var body: some View {
        if let image = Self.image(data) {
            image.resizable().scaledToFill()
        } else if let sample {
            CheinPicture(sample)
        } else {
            Color.secondary.opacity(0.2)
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

/// The layout of the list with placeholder doors while the draft loads.
private struct Studio2SiteLoading: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: "··········· · ·······")
                    .font(.subheadline)
                    .padding(.horizontal, 4)
                    .padding(.bottom, 8)
                ForEach(0..<4, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(Color.secondary.opacity(0.14))
                        .frame(height: 98)
                }
            }
            .padding(.horizontal, 14)
        }
        .redacted(reason: .placeholder)
        .accessibilityLabel(Text(lang == .en ? "Loading" : "加载中"))
        .background(.background.secondary)
    }
}
