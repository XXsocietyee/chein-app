import SwiftUI
import PhotosUI
import CheinDesign
import CheinAssets
import CheinRoute
#if canImport(UIKit)
import UIKit
#endif

/// 发布活动 — the three-step wizard (proto publish-template.js §3 `publish-activity`).
/// State flips cross-fade like `P.nav.setState`; edits inside a step repaint in place.
/// Tickets and collaborators spring in (`topic-template-insert`) and slide out (`topic-template-out`).
struct PublishActivityScreen: View {
    var state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The time wheel's row at this text size (same metric as `L18PAWheel`), for the centred highlight.
    @ScaledMetric(relativeTo: .body) private var wheelRow: CGFloat = CheinHit.minimum
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @Environment(\.cheinMe) private var me
    @State private var live: String
    @State private var name: String
    @State private var place: String
    /// The live search row behind `place`: its address and coordinates go out with the event.
    @State private var placePick: L18PublishPlace?
    @State private var start: L18PAClock.Stamp?
    @State private var end: L18PAClock.Stamp?
    @State private var cats: [String]
    @State private var about: String
    /// Picture path under `assets/` (`AC.cover`), e.g. `fe-night.jpg`.
    @State private var cover: String?
    @State private var template: String
    @State private var collabs: [String]
    @State private var tickets: [Ticket]
    @State private var realName: String
    @State private var idCard: String
    @State private var consent: Bool
    @State private var registered: Bool
    @State private var addTicketTaps = 0
    @State private var dirty = false
    @State private var errors: [String: CheinCopy] = [:]
    @State private var toast: CheinCopy?
    @State private var toastSeq = 0
    @State private var undo: Undo?
    @State private var undoSeq = 0
    @State private var opened: String?
    @State private var pushed: L18Route?
    @State private var sheet: Sheet?
    @State private var ask: L18Ask<Ask>?
    @State private var pendingDelete: UUID?
    @State private var flow = false
    /// The opening check answered 可以发布: it is not made again when step 1 comes back into view.
    @State private var gateOpen = false
    @State private var signInResume: String?
    @State private var retrying = false
    @State private var catPick: [String] = []
    @State private var tplQuery = ""
    @State private var tplPick = ""
    @State private var collabQuery = ""
    @State private var time = TimeDraft()
    @State private var scrollTarget: String?
    @State private var scrollAsk = 0
    @State private var arrived = false
    @State private var selectTick = 0
    @State private var lightTick = 0
    @State private var warnTick = 0
    @State private var successTick = 0
    @FocusState private var focus: Field?
    /// Live rows from `L18PublishData`; nil keeps the prototype samples (previews, CheinHost, tests).
    @State private var liveCats: [L18PublishOption]?
    @State private var liveGames: [L18PublishOption]?
    @State private var livePeople: [L18PublishOption]?
    /// A live read of that list failed (加载失败 + 重试 in its sheet, not an empty list).
    @State private var catsFailed = false
    @State private var gamesFailed = false
    @State private var peopleFailed = false
    @State private var optionsRetrying = false
    /// Live 活动地点 search (`L18PublishData.l18SearchPlaces`): the typed query and its last result.
    @State private var placeQuery = ""
    @State private var placeResults: CheinLoad<[L18PublishPlace]>?
    /// Server reason under 暂时不能发布活动 (publish_precheck 403).
    @State private var denyReason: String?
    /// 申请成为主理人 was opened from the permission page: coming back checks again.
    @State private var applied = false
    /// Server / local reason under 活动尚未发布.
    @State private var failNote: CheinCopy?
    /// What the last send came to, for the banner on step 3.
    @State private var answer: L18ActivityAnswer
    /// Live cover: the photo picker, the picked item, the upload in flight and the uploaded picture's bytes
    /// (shown in place of the asset picture while `cover` is the uploaded URL).
    @State private var coverPicking = false
    @State private var coverItem: PhotosPickerItem?
    @State private var coverUploading = false
    @State private var coverPreviewURL: String?
    @State private var coverPreviewData: Data?
    /// 编辑: the event as it was read, with its start as the wheel reads it.
    @State private var seed: L18ActivitySeed?
    @State private var seedStart: L18PAClock.Stamp?
    /// The server takes the place's zone with the times (`l18PlaceTimes`, or an event read with its zone).
    @State private var placeTimes = false
    /// 我的项目 › 编辑: the account's own event. Nil: a new event.
    private let editID: Int?
    private var isEdit: Bool { editID != nil }

    struct Ticket: Identifiable, Equatable {
        var id = UUID()
        /// The ticket's server id on an event being edited.
        var serverID: Int?
        var name: String
        var price: String
        var stock: String
    }

    fileprivate struct TimeDraft {
        var active = "start"
        var start = L18PAClock.Stamp(day: 1, hour: 19, minute: 6)
        var end: L18PAClock.Stamp?
        var unlocked = false
        /// Why 下一步 / 完成 did not go on; stands in the sheet until the wheel turns.
        var problem: CheinCopy?
    }

    enum Sheet: String, Identifiable {
        case place, cats, time, templates, collab, cover
        var id: String { rawValue }
    }

    enum Ask: Equatable { case discard, missing, deleteTicket, abandon }

    enum Field: Hashable {
        case name, desc, realName, idCard
        case ticket(UUID), price(UUID), stock(UUID)
    }

    enum Undo: Equatable {
        case cover(String)
        case collab(String, Int)
    }

    /// Picture states only: the pop-up to open on the step the page starts on.
    private let opens: Sheet?
    /// Picture states only: what the picture asks for is done once.
    @State private var pictureAsked = false
    /// Picture state only: sends the form from step 3 (`@live-sent`).
    private let sends: Bool

    init(state: String, answer: L18ActivityAnswer = .refused, opens: Sheet? = nil, sends: Bool = false, editID: Int? = nil) {
        self.state = state
        self.editID = editID
        self.opens = opens
        self.sends = sends
        _answer = State(initialValue: answer)
        // One rule at the page itself, whichever link or button led here; the form is never drawn first.
        let closed = state == "normal" && !CheinSessionPage.activityPublishShown && CheinData.resolve(L18PublishData.self) != nil
        _live = State(initialValue: closed ? "region" : state)
        let seeded = Self.seed(state)
        _name = State(initialValue: seeded.name)
        _place = State(initialValue: seeded.place)
        _start = State(initialValue: seeded.start)
        _end = State(initialValue: seeded.end)
        _cats = State(initialValue: seeded.cats)
        _about = State(initialValue: seeded.about)
        _cover = State(initialValue: seeded.cover)
        _template = State(initialValue: seeded.template)
        _collabs = State(initialValue: [])
        _tickets = State(initialValue: seeded.tickets)
        _realName = State(initialValue: "")
        _idCard = State(initialValue: "")
        _consent = State(initialValue: false)
        _registered = State(initialValue: seeded.registered)
    }

    private var step: Int {
        switch live {
        case "step2": return 1
        case "step3", "identity", "submitting", "failed", "editing", "net-fail": return 2
        default: return 0
        }
    }

    private var busy: Bool { live == "submitting" }
    private var editing: Bool { ["normal", "step2", "step3", "identity", "failed"].contains(live) || (isEdit && live == "net-fail") }

    var body: some View {
        popups(0) {
            ZStack {
                CheinColor.ground.ignoresSafeArea()
                VStack(spacing: 0) {
                    content
                        .id(wizardStates.contains(live) ? "wizard" : live)
                        .transition(.opacity)
                }
                .animation(CheinMotion.sheet, value: live)
            }
        }
        .navigationDestination(isPresented: stepShown(1)) { laterSteps }
        .l18SwipeGuard(sheet == nil && ask == nil)
        .onChange(of: state) { _, new in apply(new); presentAudit(new) }
        .onAppear { presentAudit(live) }
        .task { await loadLive() }
        #if DEBUG
        .onAppear { openForPicture() }
        #endif
        .cheinResumesAfterSignIn($signInResume) { live = $0 }
        .cheinHaptic(.selection, trigger: selectTick)
        .cheinHaptic(.light, trigger: lightTick)
        .cheinHaptic(.warning, trigger: warnTick)
        .cheinHaptic(.success, trigger: successTick)
        .accessibilityIdentifier(opened ?? "publish-activity")
        // Prototype r2 nav: the step name on the wizard, no title on the state screens.
        .navigationTitle(wizardStates.contains(live) ? Self.stepTitles[0].text(lang) : "")
        // The state screens have no title, so no empty large-title band above them (12-21 pairs: ~30 pt low).
        .l18TitleMode(large: wizardStates.contains(live))
        .l18EditorCancel(dirty: editing && dirty, shell: live == "checking" || live == "region" || L18EditorShell.states.contains(live),
                         stored: ["success", "review", "updated"].contains(live)) { back() }
        .l18Push($pushed)
    }

    /// The pop-ups of one page: dialog, message, sheet or menu, and the photo library, with the timers of the messages.
    /// Steps 2 and 3 are pushed over step 1, so each step carries its own (step 1's also serve the state screens). Only
    /// the step on top shows them; a covered one reads nil and writes nothing back.
    private func popups<Page: View>(_ index: Int, @ViewBuilder page: () -> Page) -> some View {
        page()
            .overlay {
                if step == index, let ask {
                    askCard(ask)
                        .transition(.opacity)
                }
            }
            .overlay(alignment: .bottom) {
                if step == index, sheet == nil { toastLayer }
            }
            .l18Stage(item: sheetOnTop(index)) { item in
                // A message asked for in a sheet shows in the sheet: the page's own is covered by it (QA-462).
                sheetBody(item).overlay(alignment: .bottom) { sheetToast }
            }
            .photosPicker(isPresented: pickingOnTop(index), selection: $coverItem, matching: .images)
            .onChange(of: coverItem) { _, item in
                guard step == index, let item else { return }
                coverItem = nil
                Task { @MainActor in await uploadLiveCover(item) }
            }
            .animation(CheinMotion.pop, value: ask)
            .animation(CheinMotion.pop, value: toastSeq)
            .animation(CheinMotion.pop, value: undoSeq)
            // Also on a step change: a message that is still up closes on the page that is on top now.
            .task(id: [toastSeq, step]) {
                guard step == index, toast != nil else { return }
                try? await Task.sleep(nanoseconds: 1_600_000_000)
                guard !Task.isCancelled else { return }
                withAnimation(CheinMotion.glass) { toast = nil }
            }
            .task(id: [undoSeq, step]) {
                guard step == index, undo != nil else { return }
                try? await Task.sleep(nanoseconds: UInt64(CheinUndo.window * 1_000_000_000))
                guard !Task.isCancelled else { return }
                withAnimation(CheinMotion.glass) { undo = nil }
            }
    }

    private func sheetOnTop(_ index: Int) -> Binding<Sheet?> {
        Binding(
            get: { step == index && sheet != .cover ? sheet : nil },
            set: { (new: Sheet?) in if step == index { sheet = new } }
        )
    }

    /// The cover's menu belongs to its tile, so the system points at the tile and not at the middle of the page.
    private var coverMenuItem: Binding<Sheet?> {
        Binding(
            get: { step == 1 && sheet == .cover ? sheet : nil },
            set: { (new: Sheet?) in if step == 1 { sheet = new } }
        )
    }

    private func pickingOnTop(_ index: Int) -> Binding<Bool> {
        Binding(
            get: { step == index && coverPicking },
            set: { (shown: Bool) in if step == index { coverPicking = shown } }
        )
    }

    /// `data-push` — opens the real page over this one.
    private func pushPage(_ page: String, state: String = "normal", params: [String: String] = [:]) {
        focus = nil
        opened = CheinLink.to(page)
        pushed = L18Route(page, state: state, params: params)
    }

    // MARK: chrome

    private static let title = CheinCopy(zh: "发布活动", en: "Publish event")
    /// Prototype r2 `STEP_T`: each step's page title (the step pills are gone; the title says where you are).
    private static let stepTitles = [
        CheinCopy(zh: "基本信息", en: "Basics"),
        CheinCopy(zh: "活动内容", en: "Details"),
        CheinCopy(zh: "票务与合作", en: "Tickets")
    ]

    /// Every state that renders the step wizard (the steps are pushes on this cover's stack).
    private var wizardStates: Set<String> {
        ["normal", "step2", "step3", "identity", "submitting", "failed", "editing", "net-fail"]
    }

    @ViewBuilder
    private var content: some View {
        switch live {
        case "loading", "checking":
            // Prototype r2: R.skeleton('list') — five icon rows in one inset list.
            ScrollView { L18R2Skeleton(kind: .list) }
                .scrollDisabled(true)
        case "error":
            ScrollView {
                L18Cuv.error(
                    CheinCopy(zh: "暂时无法确认身份", en: "Can’t verify you right now"),
                    icon: "person.fill",
                    busy: retrying,
                    action: retry
                )
            }
        case "signed-out":
            ScrollView {
                L18Cuv.signedOut { pushPage("login") }
            }
        case "no-permission":
            permission
        case "region":
            // A US account (`activityPublishShown`): event tickets are priced in CNY. No form, no request, no action.
            ScrollView {
                L18Cuv(icon: "globe", title: CheinCopy(zh: "当前地区不支持发布活动", en: "Event publishing isn't available in your region"))
            }
        case "success", "review", "updated":
            result
        case "load-error":
            ScrollView {
                L18Cuv.error(
                    CheinCopy(zh: "加载失败", en: "Couldn't load"),
                    button: CheinCopy(zh: "重新加载", en: "Reload")
                ) {
                    if isEdit { Task { @MainActor in await loadLive() } } else { apply("normal") }
                }
            }
        default:
            wizard
        }
    }

    private var permission: some View {
        ScrollView {
            // Prototype r2: R.empty(lock, 需要主理人身份) with the one action 申请成为主理人.
            if let limit = Self.eventLimit(denyReason) {
                // A host with as many events as the account may have: not a missing role (QA-486).
                L18Cuv(
                    icon: "calendar",
                    title: CheinCopy(zh: "已达活动数量上限" + (limit.isEmpty ? "" : "（\(limit)）"), en: "Event limit reached" + (limit.isEmpty ? "" : " (\(limit))")),
                    button: CheinCopy(zh: "查看我的项目", en: "View my projects")
                ) {
                    applied = true
                    pushPage("my-projects")
                }
            } else {
                L18Cuv(
                    icon: "lock.fill",
                    title: CheinCopy(zh: "需要主理人身份", en: "Hosts only"),
                    // The reason of the refusal where it reads as one (`L18Reason`), else our own line.
                    detail: L18Reason.words(denyReason ?? "", else: CheinCopy(zh: "主理人才能发布单场活动", en: "Only hosts can publish events")),
                    button: CheinCopy(zh: "申请成为主理人", en: "Become a host")
                ) {
                    applied = true
                    pushPage("club-apply")
                }
            }
        }
    }

    /// The refusal is the account's event limit: its number, "" when the answer names none; nil for any other.
    private static func eventLimit(_ reason: String?) -> String? {
        guard let reason, reason.contains("数量上限") else { return nil }
        let digits = reason.drop { !$0.isNumber }.prefix { $0.isNumber }
        return String(digits)
    }

    // MARK: wizard

    /// Step 1 is the cover's root; steps 2 and 3 are pushes, so the system back is 上一步.
    private var wizard: some View { wizardPage(0) }

    /// Steps 2 and 3. They hang on the page itself, not on the wizard: the result, sign-in and permission screens take
    /// the wizard's place, and a push whose destination has gone never closes (QA-463: 正在发布 stayed after a send).
    private var laterSteps: some View {
        popups(1) { wizardPage(1) }
            .navigationDestination(isPresented: stepShown(2)) {
                popups(2) { wizardPage(2) }
            }
    }

    private func stepShown(_ index: Int) -> Binding<Bool> {
        Binding(
            get: { step >= index },
            set: { shown in
                if !shown, step >= index { go(index - 1) }
            }
        )
    }

    private func wizardPage(_ index: Int) -> some View {
        // Steps 2 and 3 are pages of their own: no swipe back while sending or under a pop-up (step 1: `l18SwipeGuard`).
        let held: Bool = busy || (index > 0 && (sheet != nil || ask != nil))
        return L18PAPad { (pad: FocusState<Field?>.Binding) in ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Group {
                        if index == 0 { stepBasic }
                        else if index == 1 { stepContent(pad) }
                        else { stepTicket(pad) }
                    }
                    .opacity(busy ? 0.5 : 1)
                    .allowsHitTesting(!busy)
                }
                .padding(.bottom, CheinSpace.titleToContent)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // 发布 never rides up over the ticket form: while a ticket is typed the pad has 完成 instead.
                if !(index == 2 && pad.wrappedValue != nil) { stepDock(index, pad) }
            }
            .toolbar {
                if index == 2 {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button(CheinCopy(zh: "完成", en: "Done").text(lang)) {
                            pad.wrappedValue = nil
                            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                        }
                    }
                }
            }
            .onAppear { scrollIfAsked(index, proxy, animated: false) }
            .onChange(of: scrollAsk) { _, _ in scrollIfAsked(index, proxy, animated: true) }
        } }
        .background(CheinColor.ground.ignoresSafeArea())
        .navigationTitle(Self.stepTitles[index].text(lang))
        .l18TitleMode(large: true)
        .navigationBarBackButtonHidden(busy)
        .cheinSystemSwipeBack(held ? false : nil)
    }

    /// Prototype r2 `.topic-template-pa-bar`: one 52 pt cream capsule docked at the bottom over a fade into the ground;
    /// muted (40 %) until the step is complete, still tappable so it can point at what is missing. While publishing
    /// the label gives way to a spinner and the note sits above it.
    private func stepDock(_ index: Int, _ pad: FocusState<Field?>.Binding) -> some View {
        let ready = stepErrors(index).isEmpty
        let title: CheinCopy = index < 2 ? CheinCopy(zh: "下一步", en: "Next") : isEdit ? CheinCopy(zh: "保存", en: "Save")
            : (live == "failed" ? answer : L18ActivityAnswer.refused).publish
        let sending: CheinCopy = isEdit ? CheinCopy(zh: "正在保存，请稍候", en: "Saving, please wait") : CheinCopy(zh: "正在发布，请稍候", en: "Publishing, please wait")
        return VStack(spacing: CheinRadius.xs) {
            if busy && index == 2 {
                L18Label(copy: sending, style: .caption, color: CheinColor.textSecondary, align: .center)
                    .frame(maxWidth: .infinity)
                    .transition(.opacity)
            }
            ZStack {
                CheinButton(busy ? "" : title.text(lang), haptic: ready ? .medium : .warning) {
                    pad.wrappedValue = nil
                    if index < 2 { go(index + 1) } else { submit() }
                }
                .opacity(ready || busy ? 1 : 0.4)
                // Kept enabled while publishing for the full-brightness spinner: no tap (and no haptic) reaches it,
                // and VoiceOver reads the publishing line instead of an empty title.
                .allowsHitTesting(!busy)
                .accessibilityLabel(Text((busy ? sending : title).text(lang)))
                if busy {
                    ProgressView()
                        .tint(CheinColor.primaryText)
                        .allowsHitTesting(false)
                }
            }
            .accessibilityLabel(Text(title.text(lang)))
            .accessibilityHint(ready ? Text("") : Text(CheinCopy(zh: "还有必填项没填", en: "Some required fields are empty").text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side - 2)
        .padding(.bottom, CheinRadius.xs)
        .cheinBottomFade(overlapping: CheinSpace.side - 2)
        .animation(CheinMotion.glass, value: busy)
    }

    /// Only the step on top scrolls: a covered step would use up the request.
    private func scrollIfAsked(_ index: Int, _ proxy: ScrollViewProxy, animated: Bool) {
        guard step == index, let target = scrollTarget else { return }
        scrollTarget = nil
        if target == "answer" {
            // The message comes in with this change; the page can go to it once it is laid out.
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 350_000_000)
                withAnimation(CheinMotion.sheet) { proxy.scrollTo(target, anchor: .center) }
            }
            return
        }
        if animated {
            withAnimation(CheinMotion.sheet) { proxy.scrollTo(target, anchor: .center) }
        } else {
            proxy.scrollTo(target, anchor: .center)
        }
    }

    /// `bump: false` when the step changes too: the new step's reader scrolls on appear instead.
    private func requestScroll(_ target: String?, bump: Bool = true) {
        guard let target else { return }
        scrollTarget = target
        if bump { scrollAsk += 1 }
    }

    // MARK: step 1 · 基本信息

    private var stepBasic: some View {
        VStack(alignment: .leading, spacing: 0) {
            field("name", CheinCopy(zh: "活动标题", en: "Event title"), focused: focus == .name) {
                TextField(CheinCopy(zh: "活动标题", en: "Event title").text(lang), text: edited($name, limit: 30, clear: "name", showEnglish: true))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .focused($focus, equals: .name)
                    .submitLabel(.done)
                    .accessibilityLabel(Text(CheinCopy(zh: "活动标题", en: "Event title").text(lang)))
            }
            choice("addr", CheinCopy(zh: "活动地点", en: "Event location"), icon: "", a11y: CheinCopy(zh: "选择活动地点", en: "Choose an event location")) {
                if place.isEmpty {
                    placeholder(CheinCopy(zh: "选择活动地点", en: "Choose an event location"))
                } else {
                    value(placeCopy(place))
                }
            } go: {
                focus = nil
                guard seed?.locked != true else {
                    warnTick += 1
                    report(CheinCopy(zh: "已售出，地点不可改", en: "Tickets are sold, so the place can't change"))
                    return
                }
                sheet = .place
            }
            choice("date", CheinCopy(zh: "活动日期", en: "Event date"), icon: "calendar", a11y: CheinCopy(zh: "设置活动时间", en: "Set activity time")) {
                HStack(spacing: CheinRadius.xs) {
                    dateSide(start, CheinCopy(zh: "开始日期", en: "Start date"))
                    Text("–")
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textTertiary)
                    dateSide(end, CheinCopy(zh: "结束日期", en: "End date"))
                }
            } go: {
                focus = nil
                guard seed?.locked != true else {
                    warnTick += 1
                    report(CheinCopy(zh: "已售出，时间不可改", en: "Tickets are sold, so the time can't change"))
                    return
                }
                openTime()
            }
            choice("cats", CheinCopy(zh: "活动类型", en: "Event type"), icon: "chevron.right", a11y: CheinCopy(zh: "选择活动类型", en: "Choose an event type")) {
                if cats.isEmpty {
                    placeholder(CheinCopy(zh: "请选择活动类型", en: "Choose an event type"))
                } else {
                    value(CheinCopy(zh: cats.joined(separator: "、"), en: cats.map(L18PAData.catEN).joined(separator: ", ")))
                }
            } go: {
                focus = nil
                catPick = cats
                sheet = .cats
            }
        }
    }

    private func dateSide(_ stamp: L18PAClock.Stamp?, _ empty: CheinCopy) -> some View {
        Text(stamp.map { L18PAClock.format($0, lang: lang, zone: timeZone) } ?? empty.text(lang))
            .font(.chein(.body))
            .foregroundStyle(stamp == nil ? CheinColor.textTertiary : CheinColor.textPrimary)
            .monospacedDigit()
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity)
    }

    // MARK: step 2 · 活动内容

    private func stepContent(_ pad: FocusState<Field?>.Binding) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            field("desc", CheinCopy(zh: "活动说明", en: "About this event"), focused: pad.wrappedValue == .desc) {
                TextField(CheinCopy(zh: "活动说明", en: "About this event").text(lang), text: edited($about, limit: 0, clear: "desc", showEnglish: true), axis: .vertical)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(5...12)
                    .focused(pad, equals: .desc)
                    .padding(.vertical, CheinRadius.s + 1)
                    .frame(minHeight: CheinSpace.rowHeight * 2 + CheinRadius.xs, alignment: .topLeading)
                    .accessibilityLabel(Text(CheinCopy(zh: "活动说明", en: "About this event").text(lang)))
            }
            coverField(pad)
            choice("tpl", CheinCopy(zh: "选择模板", en: "Choose a template"), required: false, icon: "chevron.right", a11y: CheinCopy(zh: "选择模板", en: "Choose a template")) {
                if let game = gameList.first(where: { $0.id == template }) {
                    HStack(spacing: CheinRadius.s - 2) {
                        L18PACover(path: game.cover)
                            .frame(width: CheinSpace.hit - CheinRadius.xs, height: CheinSpace.hit - CheinRadius.xs)
                            .clipShape(CheinRadius.continuous(CheinRadius.xs))
                        value(game.title)
                    }
                } else {
                    placeholder(CheinCopy(zh: "请选择模板", en: "Choose a template"))
                }
            } go: {
                pad.wrappedValue = nil
                tplPick = template
                tplQuery = ""
                sheet = .templates
            }
        }
    }

    /// Wider at the largest text sizes, where 上传封面 does not fit the tile.
    private var coverSide: CGFloat {
        typeSize.isAccessibilitySize ? CheinSpace.rowHeight * 3 + CheinSpace.side : CheinSpace.rowHeight * 2 - CheinRadius.xs / 2
    }

    private func coverField(_ pad: FocusState<Field?>.Binding) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L18Req(copy: CheinCopy(zh: "活动封面", en: "Event cover"), style: .subhead, color: CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.xs / 4)
            ZStack(alignment: .topTrailing) {
                Button {
                    pad.wrappedValue = nil
                    sheet = .cover
                } label: {
                    ZStack {
                        if coverUploading {
                            ProgressView()
                                .accessibilityLabel(Text(CheinCopy(zh: "封面上传中", en: "Uploading cover").text(lang)))
                        } else if let cover {
                            L18PACoverPicture(path: cover, previewURL: coverPreviewURL, previewData: coverPreviewData)
                                .id(cover)
                                .transition(.opacity.combined(with: .scale(scale: 0.97)))
                        } else {
                            VStack(spacing: CheinRadius.xs * 0.75) {
                                Image(systemName: "camera")
                                    .font(.chein(.title2))
                                L18Label(copy: CheinCopy(zh: "上传封面", en: "Upload cover"), style: .footnote, color: CheinColor.textSecondary, align: .center)
                            }
                            .foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                    .frame(width: coverSide, height: coverSide)
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                    .overlay {
                        CheinRadius.continuous(CheinRadius.m)
                            .strokeBorder(errors["cover"] != nil ? CheinColor.destructive.opacity(0.8) : CheinColor.textPrimary.opacity(cover == nil ? 0.25 : 0), style: StrokeStyle(lineWidth: errors["cover"] != nil ? 1.5 : 1, dash: errors["cover"] != nil ? [] : [5, 4]))
                    }
                    .contentShape(CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L18PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: cover == nil ? "上传活动封面" : "更换活动封面", en: cover == nil ? "Upload event cover" : "Change event cover").text(lang)))
                .l18Stage(item: coverMenuItem, kind: { _ in .menu }) { sheetBody($0) }
                if cover != nil {
                    Button { removeCover() } label: {
                        Image(systemName: "xmark")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                            .background(CheinColor.ground.opacity(0.6), in: Circle())
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L18PressStyle(scale: 0.88))
                    .offset(x: CheinRadius.xs / 2, y: -CheinRadius.xs / 2)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                    .accessibilityLabel(Text(CheinCopy(zh: "删除活动封面", en: "Delete event cover").text(lang)))
                }
            }
            .frame(width: coverSide, alignment: .leading)
            if let err = errors["cover"] { L18ErrorLine(copy: err).transition(.opacity) }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s + 2)
        .animation(CheinMotion.pop, value: cover)
        .id("cover")
    }

    // MARK: step 3 · 票务与合作

    private func stepTicket(_ pad: FocusState<Field?>.Binding) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            collabBox(pad)
            ForEach(tickets) { ticket in
                ticketCard(ticket, pad)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .offset(y: CheinRadius.s - 2)).combined(with: .scale(scale: 0.97)),
                        removal: .opacity.combined(with: .offset(x: -CheinSpace.titleToContent))
                    ))
            }
            // r2 `.tb-pa`: the 发布前摘要 box is hidden; 添加票单 is a leading accent pill on the card fill.
            addTicketButton
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
                .padding(.bottom, CheinRadius.m + 2)
            // With live data the publish request carries no real name or ID number: the page asks for neither.
            if liveData == nil {
            L18Label(copy: CheinCopy(zh: "发布者实名", en: "Publisher's real name"), style: .subhead, weight: .bold)
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                .padding(.top, CheinSpace.side + CheinRadius.xs * 0.75)
                .padding(.bottom, CheinRadius.xs)
                .accessibilityAddTraits(.isHeader)
            if registered {
                L18Label(copy: CheinCopy(zh: "已登记。如需变更实名信息，请联系平台客服。", en: "Registered. To change your verified identity, contact platform support."), style: .footnote, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                    .padding(.bottom, CheinRadius.s + 2)
            } else {
                field("realName", CheinCopy(zh: "真实姓名", en: "Real name"), focused: pad.wrappedValue == .realName) {
                    TextField(CheinCopy(zh: "与身份证一致", en: "Matches your ID card").text(lang), text: edited($realName, limit: 20, clear: "realName"))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .focused(pad, equals: .realName)
                        .accessibilityLabel(Text(CheinCopy(zh: "真实姓名，必填", en: "Real name, required").text(lang)))
                }
                field("idCard", CheinCopy(zh: "身份证号", en: "ID number"), focused: pad.wrappedValue == .idCard) {
                    TextField(CheinCopy(zh: "18 位", en: "18 digits").text(lang), text: edited($idCard, limit: 18, clear: "idCard"))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .monospacedDigit()
                        .focused(pad, equals: .idCard)
                        .autocorrectionDisabled()
                        .accessibilityLabel(Text(CheinCopy(zh: "身份证号，必填", en: "ID number, required").text(lang)))
                }
                consentRow
            }
            }
            if live == "failed" || live == "net-fail" { failedBanner.id("answer") }
        }
    }

    private func collabBox(_ pad: FocusState<Field?>.Binding) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L18Req(copy: CheinCopy(zh: "合作者", en: "Collaborators"), style: .subhead, color: CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.xs / 4)
            VStack(spacing: 0) {
                if liveData != nil {
                    collabRow(name: myName, avatar: nil, photo: me?.avatarData, remove: nil)
                } else {
                    collabRow(name: CheinCopy(zh: "探索者", en: "Explorer"), avatar: L18PAData.meAvatar, remove: nil)
                }
                ForEach(collabs, id: \.self) { id in
                    VStack(spacing: 0) {
                        hairline
                        collabRow(name: personName(id), avatar: nil) { removeCollab(id) }
                    }
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .offset(y: CheinRadius.s - 2)).combined(with: .scale(scale: 0.97)),
                        removal: .opacity.combined(with: .offset(x: -CheinSpace.titleToContent))
                    ))
                }
                Button {
                    pad.wrappedValue = nil
                    collabQuery = ""
                    sheet = .collab
                } label: {
                    HStack(spacing: CheinRadius.xs * 0.75) {
                        Image(systemName: "plus").font(.chein(.footnote, weight: .semibold))
                        L18Label(copy: CheinCopy(zh: "添加合作者", en: "Add collaborator"), style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .overlay(CheinRadius.continuous(CheinRadius.s).strokeBorder(CheinColor.textPrimary.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
                    .contentShape(Rectangle())
                }
                .buttonStyle(L18PressStyle())
                .padding(.horizontal, CheinRadius.m - 2)
                .padding(.top, CheinRadius.xs / 2)
                .padding(.bottom, CheinRadius.s - 2)
            }
            .padding(.vertical, CheinRadius.xs / 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .animation(CheinMotion.pop, value: collabs)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s + 2)
        .id("co")
    }

    private var hairline: some View {
        Rectangle()
            .fill(CheinColor.textPrimary.opacity(0.08))
            .frame(height: 0.5)
            .padding(.leading, CheinRadius.m - 2)
    }

    /// `avatarEl(p, 'av')`: the person's picture, or a hue disc with their first letter (36 pt, r16).
    /// The signed-in host's own nickname (live); 我 when the profile has none.
    private var myName: CheinCopy {
        let nickname = me?.nickname ?? ""
        return nickname.isEmpty ? CheinCopy(zh: "我", en: "Me") : CheinCopy(zh: nickname, en: nickname)
    }

    private func collabRow(name: CheinCopy, avatar: String?, photo: Data? = nil, remove: (() -> Void)?) -> some View {
        HStack(spacing: CheinRadius.s) {
            L18PAAvatar(name: name, avatar: avatar, photo: photo, size: CheinSpace.hit - CheinRadius.xs, radius: CheinRadius.m, style: .footnote)
            L18Label(copy: name, style: .subhead, weight: .medium)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let remove {
                Button(action: remove) {
                    Image(systemName: "xmark")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.destructive)
                        .frame(width: CheinSpace.hit - CheinRadius.s, height: CheinSpace.hit - CheinRadius.s)
                        .background(CheinColor.textPrimary.opacity(0.08), in: Circle())
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L18PressStyle(scale: 0.88))
                .accessibilityLabel(Text(CheinCopy(zh: "移除合作者 \(name.zh)", en: "Remove collaborator \(name.en)").text(lang)))
            } else {
                L18Label(copy: CheinCopy(zh: "主理人", en: "Host"), style: .caption, color: CheinColor.warning)
                    .padding(.horizontal, CheinRadius.xs + 1)
                    .padding(.vertical, CheinRadius.xs / 2 - 1)
                    .background(CheinColor.warning.opacity(0.16), in: CheinRadius.continuous(CheinRadius.xs))
            }
        }
        .padding(.horizontal, CheinRadius.m - 2)
        .padding(.vertical, CheinRadius.xs / 4)
        .frame(minHeight: CheinSpace.fieldHeight)
    }

    private func ticketCard(_ ticket: Ticket, _ pad: FocusState<Field?>.Binding) -> some View {
        let index = tickets.firstIndex(where: { $0.id == ticket.id }) ?? 0
        let bad = errors["tn\(index)"] != nil || errors["tp\(index)"] != nil || errors["ts\(index)"] != nil
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack(alignment: .center) {
                L18Req(copy: CheinCopy(zh: "票单名称\(index + 1)", en: "Ticket name \(index + 1)"), style: .subhead, color: CheinColor.textPrimary)
                Spacer(minLength: CheinSpace.side)
                if index > 0 {
                    L18PASmallButton(title: L18Copy.delete, tone: .danger, haptic: .warning) { askRemove(ticket.id) }
                }
            }
            TextField(CheinCopy(zh: "请输入票单名称", en: "Enter a ticket list name").text(lang), text: ticketName(ticket.id, index: index))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .focused(pad, equals: .ticket(ticket.id))
                .padding(.horizontal, CheinRadius.m - 2)
                .frame(minHeight: CheinSpace.hit + CheinRadius.xs / 2)
                .background(errors["tn\(index)"] != nil ? CheinColor.destructive.opacity(0.12) : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                .overlay {
                    CheinRadius.continuous(CheinRadius.s).strokeBorder(
                        errors["tn\(index)"] != nil ? CheinColor.destructive.opacity(0.8) : CheinColor.textPrimary.opacity(pad.wrappedValue == .ticket(ticket.id) ? 0.35 : 0),
                        lineWidth: 1.5
                    )
                }
                .accessibilityLabel(Text(CheinCopy(zh: "票单名称\(index + 1)", en: "Ticket name \(index + 1)").text(lang)))
            if let err = errors["tn\(index)"] { L18ErrorLine(copy: err) }
            // Price and stock stand under each other at the largest text sizes; side by side the number is cut.
            let numbers: AnyLayout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))
                : AnyLayout(HStackLayout(alignment: .top, spacing: CheinRadius.s - 2))
            numbers {
                VStack(alignment: .leading, spacing: CheinRadius.xs * 0.75) {
                    L18Label(copy: CheinCopy(zh: "票面价格（元）*", en: "Face value (¥) *"), style: .caption, weight: .medium, color: CheinColor.textSecondary)
                    numberBox(ticket.id, pad, key: \.price, field: .price(ticket.id), err: "tp\(index)", label: CheinCopy(zh: "票面价格", en: "Face value"))
                    if let err = errors["tp\(index)"] { L18ErrorLine(copy: err) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: CheinRadius.xs * 0.75) {
                    L18Label(copy: CheinCopy(zh: "票单库存 *", en: "Ticket stock *"), style: .caption, weight: .medium, color: CheinColor.textSecondary)
                    numberBox(ticket.id, pad, key: \.stock, field: .stock(ticket.id), err: "ts\(index)", label: CheinCopy(zh: "票单库存", en: "Ticket stock"))
                    if let err = errors["ts\(index)"] { L18ErrorLine(copy: err) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, CheinRadius.xs / 4)
        }
        .padding(CheinRadius.m - 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .overlay {
            if bad { CheinRadius.continuous(CheinRadius.m).strokeBorder(CheinColor.destructive.opacity(0.7), lineWidth: 1.5) }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s + 2)
        .id("tk-\(ticket.id.uuidString)")
    }

    private func numberBox(_ id: UUID, _ pad: FocusState<Field?>.Binding, key: WritableKeyPath<Ticket, String>, field: Field, err: String, label: CheinCopy) -> some View {
        HStack(spacing: 0) {
            Button { stepNumber(id, key: key, err: err, delta: -1) } label: {
                Text("−")
                    .font(.chein(.title3))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L18PressStyle(scale: 0.88))
            .accessibilityLabel(Text(CheinCopy(zh: "减少\(label.zh)", en: "Reduce \(label.en)").text(lang)))
            TextField(label.text(lang), text: ticketText(id, key: key, err: err))
                .font(.chein(.subhead, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .focused(pad, equals: field)
                .l18PADecimalKeyboard()
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .accessibilityLabel(Text(label.text(lang)))
            Button { stepNumber(id, key: key, err: err, delta: 1) } label: {
                Text("+")
                    .font(.chein(.title3))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L18PressStyle(scale: 0.88))
            .accessibilityLabel(Text(CheinCopy(zh: "增加\(label.zh)", en: "Increase \(label.en)").text(lang)))
        }
        .foregroundStyle(CheinColor.textPrimary)
        .background(errors[err] != nil ? CheinColor.destructive.opacity(0.12) : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .contain)
    }

    private var addTicketButton: some View {
        Button {
            addTicketTaps += 1
            addTicket()
        } label: {
            HStack(spacing: CheinRadius.xs / 2) {
                Image(systemName: "plus").font(.chein(.subhead, weight: .semibold))
                L18Label(copy: CheinCopy(zh: "添加票单", en: "Add ticket"), style: .body, weight: .medium, color: CheinColor.accent)
            }
            .foregroundStyle(CheinColor.accent)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.fieldHeight - 4)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card + 2))
            .contentShape(CheinRadius.continuous(CheinRadius.card + 2))
        }
        .buttonStyle(L18PressStyle())
        .cheinHaptic(.light, trigger: addTicketTaps)
    }

    private var consentRow: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Button {
                selectTick += 1
                withAnimation(CheinMotion.pop) { consent.toggle() }
                dirty = true
                errors["consent"] = nil
            } label: {
                HStack(alignment: .top, spacing: CheinRadius.s - 2) {
                    ZStack {
                        Circle()
                            .strokeBorder(consent ? CheinColor.success : CheinColor.textPrimary.opacity(0.35), lineWidth: 1.5)
                            .background(Circle().fill(consent ? CheinColor.success : Color.clear))
                        if consent {
                            Image(systemName: "checkmark")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                                .transition(.scale(scale: 0.6).combined(with: .opacity))
                        }
                    }
                    .frame(width: CheinSpace.titleToContent - 2, height: CheinSpace.titleToContent - 2)
                    L18Label(copy: CheinCopy(zh: "同意向城瘾提供真实姓名与身份证号，仅用于发布人身份核验，不对外展示", en: "I agree to give Chein my real name and ID number, used only to verify the publisher's identity and never shown publicly"), style: .footnote, color: CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: CheinHit.minimum, alignment: .top)
                .contentShape(Rectangle())
            }
            .buttonStyle(L18PressStyle(scale: 0.98))
            .accessibilityAddTraits(consent ? [.isButton, .isSelected] : .isButton)
            if let err = errors["consent"] { L18ErrorLine(copy: err) }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs / 2)
        .padding(.bottom, CheinRadius.s + 2)
        .id("consent")
    }

    private var failedBanner: some View {
        // A lost answer and an earlier event are no errors: grey, not red.
        let quiet: Bool = live == "failed" && answer != .refused
        return HStack(alignment: .top, spacing: CheinRadius.s - 2) {
            Image(systemName: quiet ? "clock" : "exclamationmark.triangle")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(quiet ? CheinColor.textSecondary : CheinColor.destructive)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                if quiet {
                    L18Label(copy: answer.title, style: .subhead, weight: .semibold)
                    L18Label(copy: answer.note, style: .footnote, color: CheinColor.textSecondary)
                    Group {
                        if answer == .earlier {
                            L18PASmallButton(title: CheinCopy(zh: "去我的项目", en: "Go to My projects"), action: { pushPage("my-projects", state: "activities") })
                        } else {
                            L18PASmallButton(title: L18Copy.retry, action: submit)
                        }
                    }
                    .padding(.top, CheinRadius.xs / 2)
                } else {
                L18Label(copy: live == "net-fail" || isEdit ? CheinCopy(zh: "保存失败，请重试", en: "Save failed. Please try again") : L18ActivityAnswer.refused.title, style: .subhead, weight: .semibold)
                // An edit without a reason says so once, in the title.
                if live == "net-fail" || !isEdit || failNote != nil {
                L18Label(copy: live == "net-fail" ? CheinCopy(zh: "还没确认是否保存成功，再提交一次即可，不会重复保存", en: "Save isn't confirmed yet. Submit again — it won't be saved twice.") : (failNote ?? L18ActivityAnswer.refused.note), style: .footnote, color: CheinColor.destructive)
                }
                L18PASmallButton(title: L18Copy.retry, tone: .danger, haptic: .warning, action: submit)
                    .padding(.top, CheinRadius.xs / 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, CheinRadius.m - 2)
        .padding(.vertical, CheinRadius.s)
        .background(quiet ? CheinColor.raised : CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs / 2)
        .padding(.bottom, CheinRadius.s - 2)
        .accessibilityElement(children: .contain)
    }

    // MARK: result · success / review

    private var result: some View {
        let ok = live == "success" || live == "updated"
        return ScrollView {
            VStack(spacing: 0) {
                VStack(spacing: CheinRadius.xs) {
                    Image(systemName: ok ? "checkmark" : "clock")
                        .font(.chein(.largeTitle, weight: .semibold))
                        .foregroundStyle(ok ? CheinColor.success : CheinColor.warning)
                        .frame(width: CheinSpace.rowHeight + CheinSpace.titleToContent - 2, height: CheinSpace.rowHeight + CheinSpace.titleToContent - 2)
                        .background((ok ? CheinColor.success : CheinColor.warning).opacity(0.16), in: Circle())
                        .padding(.top, CheinSpace.side + 2)
                        .padding(.bottom, CheinRadius.xs * 0.75)
                        .scaleEffect(arrived ? 1 : 0.97)
                        .offset(y: arrived ? 0 : CheinRadius.s - 2)
                        .opacity(arrived ? 1 : 0)
                        .accessibilityHidden(true)
                    L18Label(copy: live == "updated" ? CheinCopy(zh: "活动已更新", en: "Event updated") : (ok ? CheinCopy(zh: "活动已发布", en: "Event published") : CheinCopy(zh: "活动已提交审核", en: "Event submitted for review")), style: .title2, weight: .bold, align: .center)
                        .accessibilityAddTraits(.isHeader)
                    L18Label(copy: live == "updated" ? CheinCopy(zh: "保存成功，活动已进入项目列表。", en: "Saved. The event is now in your project list.") : (ok ? CheinCopy(zh: "发布成功，活动已进入项目列表。", en: "Published. The event is now in your project list.") : CheinCopy(zh: "审核通过后在活动列表展示，结果会通过消息通知你。", en: "Once approved, it appears in the event list, and you'll be notified of the result.")), style: .subhead, color: CheinColor.textSecondary, align: .center)
                        .frame(maxWidth: CheinSpace.rowHeight * 5)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                .padding(.top, CheinSpace.side + CheinRadius.xs / 2)
                Button {
                    lightTick += 1
                    // Live: the submit result carries no activity id, so open the activity list instead of a demo id.
                    if isEdit {
                        leave()
                    } else if liveData != nil {
                        pushPage("my-projects", state: "activities")
                    } else {
                        pushPage("activity-detail", params: ["id": "a1"])
                    }
                } label: {
                    HStack(spacing: CheinRadius.s) {
                        L18PACoverPicture(path: cover ?? L18PAData.fallbackCover, previewURL: coverPreviewURL, previewData: coverPreviewData)
                            .frame(width: CheinSpace.rowHeight + CheinRadius.s - 2, height: CheinSpace.rowHeight + CheinRadius.s - 2)
                            .background(CheinColor.secondaryFill)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                        VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                            L18Label(copy: CheinCopy(zh: name.isEmpty ? "外滩夜行 · 周五场" : name, en: name.isEmpty ? "Bund Night Walk · Friday session" : L18English.of(name)), style: .subhead, weight: .semibold)
                            L18Label(copy: resultMeta, style: .caption, color: CheinColor.textTertiary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.right")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .padding(CheinRadius.s)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .contentShape(CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L18PressStyle(scale: 0.98))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side + 2)
                VStack(spacing: CheinRadius.s - 2) {
                    CheinButton(L18Copy.projects.text(lang)) {
                        // An edit was opened from 我的项目: back to it, not a second list on top.
                        if isEdit { leave() } else { pushPage("my-projects", state: "activities") }
                    }
                    if !isEdit {
                        CheinButton(CheinCopy(zh: "再发一场", en: "Host another").text(lang), kind: .secondary, haptic: .light) {
                            // A new event: a lost answer of the one just published is not this form's.
                            answer = .refused
                            apply("normal")
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.titleToContent - 2)
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .onAppear {
            arrived = false
            withAnimation(CheinMotion.pop.delay(0.05)) { arrived = true }
        }
    }

    private var resultMeta: CheinCopy {
        let whenZH = start.map { L18PAClock.format($0, lang: .zh, zone: timeZone) } ?? "12月18日 19:30"
        let whenEN = start.map { L18PAClock.format($0, lang: .en, zone: timeZone) } ?? "Dec 18, 19:30"
        return CheinCopy(zh: "\(whenZH) · \(tickets.count) 个票种", en: "\(whenEN) · \(tickets.count) ticket types")
    }

    // MARK: field shells (`topic-template-pa-f` / `-pa-c`)

    private func field<Inner: View>(_ id: String, _ title: CheinCopy, required: Bool = true, focused: Bool, @ViewBuilder inner: () -> Inner) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            fieldLabel(title, required: required)
            inner()
                .padding(.horizontal, CheinRadius.m)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.fieldHeight - 2, alignment: .leading)
                .modifier(L18PABox(bad: errors[id] != nil, focused: focused))
            if let err = errors[id] { L18ErrorLine(copy: err).padding(.horizontal, CheinRadius.m).transition(.opacity) }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.titleToContent)
        .animation(CheinMotion.glass, value: errors[id] != nil)
        .animation(CheinMotion.glass, value: focused)
        .id(id)
    }

    private func choice<Inner: View>(_ id: String, _ title: CheinCopy, required: Bool = true, icon: String, a11y: CheinCopy, @ViewBuilder inner: () -> Inner, go: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            fieldLabel(title, required: required)
            Button(action: go) {
                HStack(spacing: CheinRadius.s - 2) {
                    inner()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if !icon.isEmpty {
                        Image(systemName: icon)
                            .font(.chein(icon == "chevron.right" ? .footnote : .subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, CheinRadius.m)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.fieldHeight - 2, alignment: .leading)
                .modifier(L18PABox(bad: errors[id] != nil, focused: false))
                .contentShape(CheinRadius.continuous(CheinRadius.m))
            }
            .buttonStyle(L18PressStyle(scale: 0.98))
            .accessibilityLabel(Text(a11y.text(lang)))
            if let err = errors[id] { L18ErrorLine(copy: err).padding(.horizontal, CheinRadius.m).transition(.opacity) }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.titleToContent)
        .animation(CheinMotion.glass, value: errors[id] != nil)
        .id(id)
    }

    @ViewBuilder
    private func fieldLabel(_ title: CheinCopy, required: Bool) -> some View {
        Group {
            if required {
                L18Req(copy: title, style: .subhead, color: CheinColor.textPrimary)
            } else {
                L18Label(copy: title, style: .subhead, weight: .semibold, color: CheinColor.textPrimary)
            }
        }
        .padding(.horizontal, CheinRadius.m)
        .padding(.bottom, 2)
    }

    private func placeholder(_ copy: CheinCopy) -> some View {
        L18Label(copy: copy, style: .body, color: CheinColor.textTertiary)
    }

    private func value(_ copy: CheinCopy) -> some View {
        L18Label(copy: copy, style: .body)
    }

    // MARK: sheets

    @ViewBuilder
    private func sheetBody(_ kind: Sheet) -> some View {
        switch kind {
        case .place: placeSheet
        case .cats: catSheet
        case .time: timeSheet
        case .templates: templateSheet
        case .collab: collabSheet
        case .cover: coverMenu
        }
    }

    /// `openChoice` — radio rows with a tick; picking closes the sheet. Live: rows come from the place search.
    @ViewBuilder
    private var placeSheet: some View {
        if liveData != nil {
            livePlaceSheet
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    L18SheetHeader(title: CheinCopy(zh: "选择活动地点", en: "Choose an event location"), onClose: { sheet = nil })
                        .padding(.bottom, CheinRadius.s)
                    ForEach(L18PAData.places, id: \.key) { poi in
                        placeRow(key: poi.key, title: poi.title, sub: poi.sub)
                    }
                }
                .padding(.bottom, CheinSpace.side)
            }
            .l18Sheet(full: false)
        }
    }

    private var livePlaceSheet: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L18SheetHeader(title: CheinCopy(zh: "选择活动地点", en: "Choose an event location"), onClose: { sheet = nil })
            TextField(CheinCopy(zh: "搜索地点名称或地址", en: "Search a place name or address").text(lang), text: $placeQuery)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
                .accessibilityLabel(Text(CheinCopy(zh: "搜索活动地点", en: "Search event locations").text(lang)))
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    switch placeResults {
                    case .loaded(let rows):
                        ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                            placeRow(key: row.name, title: CheinCopy(zh: row.name, en: row.name), sub: CheinCopy(zh: row.address, en: row.address), pick: row)
                        }
                    case .loading:
                        ProgressView()
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    case .empty:
                        placeNote(CheinCopy(zh: "未找到相关地点", en: "No matching places"))
                    case .failed:
                        placeNote(CheinCopy(zh: "地点搜索失败，请重试", en: "Place search failed. Try again."))
                    case nil:
                        placeNote(CheinCopy(zh: "输入地点名称或地址开始搜索", en: "Type a place name or address to search"))
                    }
                }
                .padding(.bottom, CheinSpace.side)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .task(id: placeQuery) { await searchPlaces() }
        .l18Sheet(full: true)
    }

    private func placeNote(_ copy: CheinCopy) -> some View {
        L18Label(copy: copy, style: .subhead, color: CheinColor.textSecondary)
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
    }

    private func placeRow(key: String, title: CheinCopy, sub: CheinCopy, pick: L18PublishPlace? = nil) -> some View {
        // Two search rows can carry one name: the picked row itself has the tick.
        let on = pick == nil ? place == key : placePick == pick
        return Button {
            selectTick += 1
            place = key
            placePick = pick
            dirty = true
            errors["addr"] = nil
            sheet = nil
        } label: {
            HStack(spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L18Label(copy: title, style: .subhead, weight: .medium)
                    L18Label(copy: sub, style: .caption, color: CheinColor.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "checkmark")
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .opacity(on ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s + 1)
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L18PARowPress())
        .padding(.horizontal, CheinRadius.xs)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    /// Debounced: each keystroke restarts the task, so only a settled query reaches the search.
    private func searchPlaces() async {
        let query = placeQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = liveData, !query.isEmpty else { placeResults = nil; return }
        try? await Task.sleep(nanoseconds: 350_000_000)
        guard !Task.isCancelled else { return }
        placeResults = .loading
        let result = await data.l18SearchPlaces(query)
        guard !Task.isCancelled else { return }
        placeResults = result
    }

    private var catSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L18SheetHeader(title: CheinCopy(zh: "选择活动类型", en: "Choose an event type"), complete: true, missing: L18Copy.gotIt, onClose: { sheet = nil }, onConfirm: {
                    cats = catPick
                    dirty = true
                    if !cats.isEmpty { errors["cats"] = nil }
                    sheet = nil
                })
                L18Label(copy: CheinCopy(zh: "可多选 · 已选 \(catPick.count) 个", en: "Multi-select · Selected \(catPick.count)"), style: .footnote, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity)
                    .contentTransition(.numericText())
                    .animation(CheinMotion.glass, value: catPick.count)
                if liveData != nil, catList.isEmpty {
                    // Live: a failed read can be read again; an empty one says so.
                    L18PAStateBox(
                        icon: catsFailed ? "exclamationmark.triangle" : "tray",
                        title: catsFailed ? CheinCopy(zh: "加载失败", en: "Couldn’t load") : CheinCopy(zh: "暂无活动类型", en: "No event types"),
                        detail: nil,
                        button: catsFailed ? L18Copy.retry : L18Copy.back,
                        busy: optionsRetrying,
                        primary: catsFailed
                    ) {
                        if catsFailed { retryOptions() } else { sheet = nil }
                    }
                }
                L18Flow(spacing: CheinRadius.s - 2) {
                    ForEach(catList, id: \.zh) { item in
                        let on = catPick.contains(item.zh)
                        Button {
                            selectTick += 1
                            withAnimation(CheinMotion.glass) {
                                if on { catPick.removeAll { $0 == item.zh } } else { catPick.append(item.zh) }
                            }
                        } label: {
                            HStack(spacing: CheinRadius.xs * 0.75) {
                                L18Label(copy: item, style: .subhead, weight: .medium, color: on ? CheinColor.success : CheinColor.textPrimary)
                                if on {
                                    Image(systemName: "checkmark")
                                        .font(.chein(.footnote, weight: .bold))
                                        .foregroundStyle(CheinColor.success)
                                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                                }
                            }
                            .padding(.horizontal, CheinRadius.m - 2)
                            .frame(minHeight: CheinHit.minimum)
                            .background(on ? CheinColor.success.opacity(0.16) : CheinColor.textPrimary.opacity(0.08), in: Capsule())
                            .overlay(Capsule().strokeBorder(on ? CheinColor.success.opacity(0.5) : CheinColor.textPrimary.opacity(0.16), lineWidth: 0.5))
                            .contentShape(Capsule())
                        }
                        .buttonStyle(L18PressStyle())
                        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.bottom, CheinSpace.side)
        }
        .l18Sheet(full: false)
    }

    private var timeSheet: some View {
        let current = time.active == "start" ? time.start : (time.end ?? time.start)
        let endValue: CheinCopy = {
            if time.unlocked, let e = time.end {
                return CheinCopy(zh: L18PAClock.format(e, lang: .zh, zone: timeZone), en: L18PAClock.format(e, lang: .en, zone: timeZone))
            }
            return CheinCopy(zh: "下一步后自动建议", en: "Suggested after the next step")
        }()
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L18SheetHeader(title: CheinCopy(zh: "设置活动时间", en: "Set activity time"), onClose: { sheet = nil })
                // At accessibility sizes the two time cards stack instead of squeezing their dates.
                let timeLayout: AnyLayout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
                    : AnyLayout(HStackLayout(alignment: .top, spacing: CheinRadius.xs))
                timeLayout {
                    timeCard("start", CheinCopy(zh: "开始", en: "Start"), value: CheinCopy(zh: L18PAClock.format(time.start, lang: .zh, zone: timeZone), en: L18PAClock.format(time.start, lang: .en, zone: timeZone)), locked: false)
                    timeCard("end", time.unlocked ? CheinCopy(zh: "结束", en: "End") : CheinCopy(zh: "结束（下一步）", en: "End (next step)"), value: endValue, locked: !time.unlocked)
                }
                .padding(.horizontal, CheinSpace.side)
                if let problem = time.problem {
                    L18ErrorLine(copy: problem)
                        .padding(.horizontal, CheinSpace.side)
                        .transition(.opacity)
                }
                L18PARatioRow(weights: [1.6, 1, 1], spacing: CheinRadius.xs / 2) {
                    wheelLabel(CheinCopy(zh: "日期", en: "Date"))
                    wheelLabel(CheinCopy(zh: "时", en: "Hour"))
                    wheelLabel(CheinCopy(zh: "分", en: "Min"))
                }
                .padding(.horizontal, CheinSpace.side)
                L18PARatioRow(weights: [1.6, 1, 1], spacing: CheinRadius.xs / 2) {
                    L18PAWheel(count: max(L18PAClock.dayCount, current.day + 1), selected: max(0, current.day), scope: time.active) { index in
                        L18PAClock.dayLabel(index, lang: lang)
                    } pick: { setWheel(\.day, $0) }
                    L18PAWheel(count: 24, selected: current.hour, scope: time.active) { index in
                        lang == .en ? String(format: "%02d", index) : String(format: "%02d时", index)
                    } pick: { setWheel(\.hour, $0) }
                    L18PAWheel(count: 12, selected: current.minute, scope: time.active) { index in
                        let mm = index * 5
                        return lang == .en ? String(format: "%02d", mm) : String(format: "%02d分", mm)
                    } pick: { setWheel(\.minute, $0) }
                }
                .background {
                    CheinRadius.continuous(CheinRadius.xs)
                        .fill(CheinColor.textPrimary.opacity(0.1))
                        .frame(height: L18PAWheel.row(scaled: wheelRow))
                        .allowsHitTesting(false)
                }
                .padding(.horizontal, CheinSpace.side)
                CheinButton((time.active == "start" ? CheinCopy(zh: "下一步", en: "Next") : L18Copy.done).text(lang), haptic: time.active == "start" ? .selection : .success) {
                    confirmTime()
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side - CheinRadius.s)
            }
            .padding(.bottom, CheinSpace.side)
        }
        // Scrolls only when large type makes it taller than the sheet, so 下一步 / 完成 stays reachable.
        .scrollBounceBehavior(.basedOnSize)
        .l18Sheet(full: false)
    }

    private func wheelLabel(_ copy: CheinCopy) -> some View {
        L18Label(copy: copy, style: .caption, color: CheinColor.textTertiary, align: .center)
            .frame(maxWidth: .infinity)
    }

    private func timeCard(_ key: String, _ title: CheinCopy, value: CheinCopy, locked: Bool) -> some View {
        let on = time.active == key
        return Button {
            if key == "end", !time.unlocked {
                warnTick += 1
                report(CheinCopy(zh: "请先完成开始时间", en: "Set a start time first"))
                return
            }
            selectTick += 1
            withAnimation(CheinMotion.glass) {
                time.active = key
                time.problem = nil
            }
        } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                L18Label(copy: title, style: .caption, color: CheinColor.textTertiary)
                L18Label(copy: value, style: .subhead, weight: .semibold)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.s - 2)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.fieldHeight, alignment: .leading)
            .background(CheinColor.textPrimary.opacity(on ? 0.1 : 0.06), in: CheinRadius.continuous(CheinRadius.s))
            .overlay {
                CheinRadius.continuous(CheinRadius.s).strokeBorder(on ? CheinColor.textPrimary : Color.clear, lineWidth: 1.5)
            }
            .opacity(locked ? 0.5 : 1)
            .contentShape(CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(L18PressStyle(scale: 0.98))
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(locked ? Text(CheinCopy(zh: "请先完成开始时间", en: "Set a start time first").text(lang)) : Text(""))
    }

    private func setWheel(_ key: WritableKeyPath<L18PAClock.Stamp, Int>, _ value: Int) {
        time.problem = nil
        if time.active == "start" {
            let before: Int = L18PAClock.minutes(time.start)
            time.start[keyPath: key] = value
            if key == \.minute { time.start.extra = 0 }
            // The end moves along: the event keeps its length (QA-462).
            if let end = time.end {
                let length: Int = L18PAClock.minutes(end) - before
                time.end = L18PAClock.stamp(minutes: L18PAClock.minutes(time.start) + (length > 0 ? length : 180))
            }
        } else if time.end != nil {
            time.end?[keyPath: key] = value
            if key == \.minute { time.end?.extra = 0 }
        }
    }

    private var templateSheet: some View {
        let list = gameList.filter { item in
            let q = tplQuery.trimmingCharacters(in: .whitespaces)
            return q.isEmpty || item.title.zh.contains(q) || item.title.en.localizedCaseInsensitiveContains(q)
        }
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L18SheetHeader(title: CheinCopy(zh: "我的模板", en: "My templates"), onClose: { sheet = nil })
                searchField(CheinCopy(zh: "搜索关键字", en: "Search keyword"), a11y: CheinCopy(zh: "搜索模板", en: "Search templates"), text: $tplQuery)
                if live == "tpl-loading" {
                    L18PASkeletonCard()
                        .padding(.horizontal, CheinSpace.side)
                } else if liveData != nil, gamesFailed, gameList.isEmpty {
                    L18PAStateBox(
                        icon: "exclamationmark.triangle",
                        title: CheinCopy(zh: "加载失败", en: "Couldn’t load"),
                        detail: nil,
                        button: L18Copy.retry,
                        busy: optionsRetrying
                    ) { retryOptions() }
                } else if live == "tpl-error" {
                    L18PAStateBox(
                        icon: "exclamationmark.triangle",
                        title: CheinCopy(zh: "模板加载失败", en: "Couldn't load templates"),
                        detail: CheinCopy(zh: "网络异常，请重试", en: "Network error. Please try again"),
                        button: L18Copy.retry,
                        busy: false
                    ) { sheet = .templates }
                } else if list.isEmpty || live == "tpl-empty" {
                    L18PAStateBox(
                        icon: "tray",
                        title: CheinCopy(zh: "还没有可用模板", en: "No templates available yet"),
                        detail: nil,
                        button: CheinCopy(zh: "创建节点玩法", en: "Create stop game"),
                        busy: false
                    ) {
                        sheet = nil
                        pushPage("publish-template")
                    }
                    .transition(.opacity)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: CheinRadius.s - 2), GridItem(.flexible())], spacing: CheinRadius.s - 2) {
                        ForEach(list) { item in templateCard(item) }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                CheinButton(L18Copy.done.text(lang), haptic: .success) {
                    template = tplPick
                    dirty = true
                    sheet = nil
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs / 2)
            }
            .padding(.bottom, CheinSpace.side)
            .animation(CheinMotion.glass, value: list.map(\.id))
        }
        .l18Sheet()
        .task { await reloadTemplates() }
    }

    private func templateCard(_ item: L18PAData.Game) -> some View {
        let on = tplPick == item.id
        return Button {
            if item.review {
                warnTick += 1
                report(CheinCopy(zh: "审核通过后才能选用", en: "Available once approved"))
                return
            }
            selectTick += 1
            withAnimation(CheinMotion.glass) { tplPick = item.id }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .topLeading) {
                    L18PACover(path: item.cover)
                        .aspectRatio(4 / 3, contentMode: .fit)
                        .frame(maxWidth: .infinity)
                    if item.review {
                        L18Label(copy: CheinCopy(zh: "审核中", en: "Under review"), style: .caption, weight: .semibold, color: CheinColor.primaryText)
                            .padding(.horizontal, CheinRadius.xs)
                            .padding(.vertical, CheinRadius.xs / 4)
                            .background(CheinColor.warning.opacity(0.9), in: CheinRadius.continuous(CheinRadius.xs))
                            .padding(CheinRadius.xs)
                    }
                }
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L18Label(copy: item.title, style: .footnote, weight: .semibold)
                    L18Label(copy: L18PALive.caption(people: CheinCopy(zh: item.peopleZH, en: item.peopleEN), minutes: item.mins), style: .caption, color: CheinColor.textTertiary)
                }
                .padding(.horizontal, CheinRadius.s - 2)
                .padding(.top, CheinRadius.xs)
                .padding(.bottom, CheinRadius.s - 2)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(CheinColor.surface)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .overlay {
                CheinRadius.continuous(CheinRadius.m).strokeBorder(on ? CheinColor.textPrimary : Color.clear, lineWidth: 2)
            }
            .opacity(item.review ? 0.6 : 1)
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L18PressStyle())
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(item.review ? Text(CheinCopy(zh: "审核通过后才能选用", en: "Available once approved").text(lang)) : Text(""))
    }

    private func searchField(_ prompt: CheinCopy, a11y: CheinCopy, text: Binding<String>) -> some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textTertiary)
                .accessibilityHidden(true)
            TextField(prompt.text(lang), text: text)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .autocorrectionDisabled()
                .accessibilityLabel(Text(a11y.text(lang)))
            if !text.wrappedValue.isEmpty {
                Button { text.wrappedValue = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "清除搜索", en: "Clear search").text(lang)))
            }
        }
        .padding(.leading, CheinRadius.s)
        .frame(minHeight: CheinHit.minimum)
        .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
    }

    private var collabSheet: some View {
        let list = peopleList.filter { person in
            let q = collabQuery.trimmingCharacters(in: .whitespaces)
            return q.isEmpty || person.name.zh.localizedCaseInsensitiveContains(q) || person.name.en.localizedCaseInsensitiveContains(q)
        }
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L18SheetHeader(title: CheinCopy(zh: "选择合作者", en: "Choose a partner"), onClose: { sheet = nil })
                L18Label(copy: CheinCopy(zh: "合作者可编辑内容，不参与结算", en: "Collaborators can edit content and don't take part in settlement"), style: .footnote, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, CheinSpace.side)
                searchField(L18Copy.search, a11y: CheinCopy(zh: "搜索合作者", en: "Search collaborators"), text: $collabQuery)
                if live == "collab-more" {
                    L18Label(copy: CheinCopy(zh: "更多合作者加载失败", en: "Couldn't load more collaborators"), style: .footnote, color: CheinColor.destructive)
                        .padding(.horizontal, CheinSpace.side)
                }
                if liveData != nil, peopleFailed, peopleList.isEmpty {
                    L18PAStateBox(
                        icon: "exclamationmark.triangle",
                        title: CheinCopy(zh: "加载失败", en: "Couldn’t load"),
                        detail: nil,
                        button: L18Copy.retry,
                        busy: optionsRetrying
                    ) { retryOptions() }
                } else if live == "collab-error" {
                    L18PAStateBox(
                        icon: "exclamationmark.triangle",
                        title: CheinCopy(zh: "合作者列表加载失败", en: "Couldn't load the collaborator list"),
                        detail: nil,
                        button: CheinCopy(zh: "稍后添加", en: "Add later"),
                        busy: false,
                        primary: false
                    ) { sheet = nil }
                } else if list.isEmpty || live == "collab-empty" {
                    L18PAStateBox(
                        icon: "person.2",
                        title: CheinCopy(zh: "暂无可邀请用户", en: "No users to invite"),
                        detail: nil,
                        button: CheinCopy(zh: "稍后添加", en: "Add later"),
                        busy: false,
                        primary: false
                    ) { sheet = nil }
                    .transition(.opacity)
                } else {
                    VStack(spacing: 0) {
                        ForEach(list) { person in
                            collabPick(person)
                        }
                    }
                }
            }
            .padding(.bottom, CheinSpace.side)
            .animation(CheinMotion.glass, value: list.map(\.id))
        }
        .scrollDismissesKeyboard(.interactively)
        .l18Sheet()
    }

    /// `topic-template-pt-cpli`: 40 pt round avatar.
    private func collabPick(_ person: L18PAData.Person) -> some View {
        let on = collabs.contains(person.id)
        return HStack(spacing: CheinRadius.s) {
            L18PAAvatar(name: person.name, avatar: nil, size: CheinSpace.hit - CheinRadius.xs / 2, radius: CheinSpace.hit / 2, style: .subhead)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                L18Label(copy: person.name, style: .subhead, weight: .medium)
                // No follow count from the server: no line (never `关注：—`).
                if !person.follow.zh.isEmpty {
                    L18Label(copy: CheinCopy(zh: "关注：\(person.follow.zh)", en: "Following: \(person.follow.en)"), style: .caption, color: CheinColor.textTertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if person.blocked {
                L18PASmallButton(title: CheinCopy(zh: "无法邀请", en: "Can't invite"), tone: .secondary, dim: true, haptic: .warning) {
                    report(CheinCopy(zh: "该用户暂时无法邀请", en: "This user can't be invited right now"))
                }
                .accessibilityHint(Text(CheinCopy(zh: "该用户暂时无法邀请", en: "This user can't be invited right now").text(lang)))
            } else {
                L18PASmallButton(title: on ? CheinCopy(zh: "已邀请", en: "Invited") : CheinCopy(zh: "邀请", en: "Invite"), tone: .secondary, haptic: on ? .selection : .light) {
                    withAnimation(CheinMotion.pop) {
                        if on {
                            collabs.removeAll { $0 == person.id }
                        } else {
                            collabs.append(person.id)
                        }
                    }
                    dirty = true
                    // Live: the invitation goes out with the publish, so nothing claims it was sent now.
                    if liveData == nil {
                        report(on ? CheinCopy(zh: "已取消邀请", en: "Invite canceled") : CheinCopy(zh: "已邀请", en: "Invited"))
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.xs)
        .frame(minHeight: CheinSpace.fieldHeight)
    }

    /// `P.openActionSheet({ title: '活动封面', items: [拍照, 从相册选择] })`.
    private var coverMenu: some View {
        L18ActionList(
            title: CheinCopy(zh: "活动封面", en: "Event cover"),
            // Live opens the photo library only: no 拍照 item that would open it too.
            items: liveData != nil
                ? [L18MenuItem(id: "shanghai-slice.jpg", title: CheinCopy(zh: "从相册选择", en: "Choose from Photos"))]
                : [
                    L18MenuItem(id: "fe-night.jpg", title: CheinCopy(zh: "拍照", en: "Take photo")),
                    L18MenuItem(id: "shanghai-slice.jpg", title: CheinCopy(zh: "从相册选择", en: "Choose from Photos"))
                ],
            onPick: { item in
                if liveData != nil {
                    // Live: the real photo picker, then the activity cover upload (old ActivityCoverAuthoringOwner).
                    sheet = nil
                    guard !coverUploading else { return }
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 350_000_000)
                        coverPicking = true
                    }
                    return
                }
                withAnimation(CheinMotion.pop) { cover = item.id }
                dirty = true
                errors["cover"] = nil
                sheet = nil
                lightTick += 1
                report(CheinCopy(zh: "封面已上传", en: "Cover uploaded"))
            },
            onCancel: { sheet = nil }
        )
    }

    // MARK: toast + undo

    @ViewBuilder private var sheetToast: some View {
        if sheet != nil, let toast {
            L18Toast(copy: toast)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .id("sheet-toast-\(toastSeq)")
                .allowsHitTesting(false)
                .padding(.bottom, CheinSpace.cta + CheinSpace.titleToContent)
        }
    }

    @ViewBuilder
    private var toastLayer: some View {
        VStack(spacing: CheinRadius.xs) {
            if let undo {
                L18PAUndoToast(copy: undoCopy(undo)) { performUndo(undo) }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .id("undo-\(undoSeq)")
            }
            if let toast {
                L18Toast(copy: toast)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .id("toast-\(toastSeq)")
                    .allowsHitTesting(false)
            }
        }
        .padding(.bottom, editing || busy ? CheinSpace.cta + CheinSpace.sectionTop + CheinRadius.s : CheinSpace.sectionTop)
    }

    private func undoCopy(_ undo: Undo) -> CheinCopy {
        switch undo {
        case .cover: return CheinCopy(zh: "已删除封面", en: "Cover deleted")
        case .collab: return CheinCopy(zh: "已移除合作者", en: "Collaborator removed")
        }
    }

    private func performUndo(_ item: Undo) {
        lightTick += 1
        withAnimation(CheinMotion.pop) {
            switch item {
            case .cover(let previous):
                cover = previous
                errors["cover"] = nil
            case .collab(let id, let index):
                if !collabs.contains(id) { collabs.insert(id, at: min(index, collabs.count)) }
            }
            undo = nil
        }
        report(CheinCopy(zh: "已撤销", en: "Undone"))
    }

    private func removeCover() {
        guard let previous = cover else { return }
        lightTick += 1
        withAnimation(CheinMotion.pop) { cover = nil }
        dirty = true
        toast = nil
        undo = .cover(previous)
        undoSeq += 1
    }

    private func removeCollab(_ id: String) {
        guard let index = collabs.firstIndex(of: id) else { return }
        lightTick += 1
        withAnimation(CheinMotion.push) { collabs.removeAll { $0 == id } }
        dirty = true
        toast = nil
        undo = .collab(id, index)
        undoSeq += 1
    }

    // MARK: actions

    private func stepErrors(_ step: Int) -> [String: CheinCopy] {
        var next: [String: CheinCopy] = [:]
        if step == 0 {
            if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { next["name"] = CheinCopy(zh: "请填写活动标题", en: "Enter an event title") }
            if place.isEmpty { next["addr"] = CheinCopy(zh: "请填写活动地点", en: "Enter an event location") }
            if start == nil { next["date"] = CheinCopy(zh: "请选择开始日期", en: "Choose a start date") }
            else if let start, start != seedStart, L18PAClock.isPast(start, zone: timeZone) { next["date"] = CheinCopy(zh: "开始时间不能早于现在", en: "The start can’t be in the past") }
            else if end == nil { next["date"] = CheinCopy(zh: "请选择结束日期", en: "Choose an end date") }
            if cats.isEmpty { next["cats"] = CheinCopy(zh: "请选择至少一个活动类型", en: "Choose at least one event type") }
        } else if step == 1 {
            if about.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { next["desc"] = CheinCopy(zh: "请填写活动说明", en: "Enter an event description") }
            if cover == nil { next["cover"] = CheinCopy(zh: "请上传活动封面", en: "Upload an event cover") }
        } else {
            for (index, ticket) in tickets.enumerated() {
                if ticket.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { next["tn\(index)"] = CheinCopy(zh: "请填写票单名称", en: "Enter a ticket list name") }
                if Double(ticket.price) == nil || (Double(ticket.price) ?? -1) < 0 { next["tp\(index)"] = CheinCopy(zh: "请填写不小于 0 的有效票价", en: "Enter a valid ticket price of 0 or more") }
                if (Double(ticket.stock) ?? 0) <= 0 { next["ts\(index)"] = CheinCopy(zh: "请填写有效的库存数量", en: "Enter a valid stock quantity") }
            }
            if !registered, liveData == nil {
                if realName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { next["realName"] = CheinCopy(zh: "请填写真实姓名", en: "Enter your real name") }
                if !Self.validID(idCard) { next["idCard"] = CheinCopy(zh: "请填写 18 位身份证号", en: "Enter your 18-digit ID number") }
                if !consent { next["consent"] = CheinCopy(zh: "请先同意实名核验说明", en: "Please agree to the real-name verification notice first") }
            }
        }
        return next
    }

    private func errorOrder(_ step: Int) -> [String] {
        if step == 0 { return ["name", "addr", "date", "cats"] }
        if step == 1 { return ["desc", "cover"] }
        var keys: [String] = []
        for index in tickets.indices { keys += ["tn\(index)", "tp\(index)", "ts\(index)"] }
        return keys + ["realName", "idCard", "consent"]
    }

    /// Scroll anchor of the first field in error (ticket keys map to their card).
    private func firstErrorAnchor(_ step: Int, in found: [String: CheinCopy]) -> String? {
        guard let key = errorOrder(step).first(where: { found[$0] != nil }) else { return nil }
        if key.hasPrefix("tn") || key.hasPrefix("tp") || key.hasPrefix("ts"), let index = Int(key.dropFirst(2)), tickets.indices.contains(index) {
            return "tk-\(tickets[index].id.uuidString)"
        }
        return key
    }

    /// `acgo`: forward jumps validate every step on the way and stop at the first one with gaps.
    private func go(_ to: Int) {
        guard !busy else { return }
        let from = step
        focus = nil
        if to > from {
            for index in from..<to {
                let found = stepErrors(index)
                if !found.isEmpty {
                    warnTick += 1
                    withAnimation(CheinMotion.glass) { errors = found }
                    if index != from { live = ["normal", "step2", "step3"][index] }
                    report(CheinCopy(zh: "请先填写必填项", en: "Fill in the required fields first"))
                    requestScroll(firstErrorAnchor(index, in: found), bump: index == from)
                    return
                }
            }
        }
        errors = [:]
        live = ["normal", "step2", "step3"][to]
    }

    private func back() {
        focus = nil
        if editing && dirty {
            warnTick += 1
            if isEdit {
                ask = L18Ask(title: CheinCopy(zh: "放弃未保存的修改？", en: "Discard unsaved changes?"),
                             message: CheinCopy(zh: "这次改动不会写回活动。", en: "These edits won't be written back to the event."),
                             confirm: CheinCopy(zh: "放弃", en: "Give up"), cancel: CheinCopy(zh: "继续编辑", en: "Continue editing"),
                             danger: true, action: .discard)
                return
            }
            ask = L18Ask(title: CheinCopy(zh: "放弃未发布的活动？", en: "Discard unpublished event?"), message: CheinCopy(zh: "已填写的内容不会保存。", en: "What you've entered won't be saved."), confirm: L18Copy.giveUp, cancel: L18Copy.keepEditing, danger: true, action: .discard)
        } else {
            leave()
        }
    }

    /// Leaving never toasts; the pop is the outcome.
    private func leave() {
        opened = CheinLink.to("back")
        l18Leave(popAction, dismiss)
    }

    private func submit() {
        guard !busy else { return }
        focus = nil
        let found = stepErrors(2)
        if !found.isEmpty {
            warnTick += 1
            withAnimation(CheinMotion.glass) { errors = found }
            let message = errorOrder(2).compactMap { found[$0] }.first ?? CheinCopy(zh: "请先填写必填项", en: "Fill in the required fields first")
            ask = L18Ask(title: CheinCopy(zh: "还有必填项没填好", en: "Some required fields are still missing"), message: message, confirm: L18Copy.fillIn, cancel: nil, danger: false, action: .missing)
            return
        }
        flow = true
        errors = [:]
        live = "submitting"
        // Sent from here, not from a `.task` of step 1: step 3 covers that page.
        Task { @MainActor in await finishSubmit() }
    }

    private func finishSubmit() async {
        guard flow, live == "submitting" else { return }
        if let data = liveData {
            let result: L18PublishWriteResult
            if let editID { result = await data.l18SaveActivity(id: editID, draft: liveDraft()) } else { result = await data.l18SubmitActivity(liveDraft()) }
            guard !Task.isCancelled, flow, live == "submitting" else { return }
            flow = false
            applySubmit(result)
            return
        }
        try? await Task.sleep(nanoseconds: 1_300_000_000)
        guard !Task.isCancelled, flow, live == "submitting" else { return }
        flow = false
        dirty = false
        successTick += 1
        live = "success"
    }

    // MARK: live data (L18PublishData)

    /// Loads the picked photo and uploads it as the activity cover; the uploaded URL becomes `cover`.
    private func uploadLiveCover(_ item: PhotosPickerItem) async {
        guard let data = liveData, !coverUploading else { return }
        let raw: Data?
        do {
            raw = try await item.loadTransferable(type: Data.self)
        } catch {
            raw = nil
        }
        guard let raw, !raw.isEmpty else {
            coverFailed(CheinCopy(zh: "这张照片读取失败，请换一张", en: "Couldn't read that photo. Try another one"))
            return
        }
        errors["cover"] = nil
        coverUploading = true
        let result: L18CoverUploadResult = await data.l18UploadActivityCover(raw)
        coverUploading = false
        switch result {
        case .uploaded(let url):
            coverPreviewURL = url
            coverPreviewData = raw
            withAnimation(CheinMotion.pop) { cover = url }
            dirty = true
            errors["cover"] = nil
            lightTick += 1
            report(CheinCopy(zh: "封面已上传", en: "Cover uploaded"))
        case .signedOut:
            signInResume = live
            live = "signed-out"
        case .unavailable:
            coverFailed(CheinCopy(zh: "当前账号暂不能上传活动封面", en: "This account can't upload event covers yet"))
        case .locked:
            coverFailed(CheinCopy(zh: "封面上传失败，请重试", en: "Cover upload failed. Try again"))
        case .failed(let message):
            coverFailed(L18Reason.words(message, else: CheinCopy(zh: "封面上传失败，请重试", en: "Cover upload failed. Try again")))
        }
    }

    /// Stands under the box until the next try (QA-461); a tap on the box chooses again.
    private func coverFailed(_ copy: CheinCopy) {
        warnTick += 1
        withAnimation(CheinMotion.glass) { errors["cover"] = copy }
    }

    private var liveData: L18PublishData? { CheinData.resolve(L18PublishData.self) }

    /// The zone the times are picked in: the place's, else the event's own; nil = the phone's, as today.
    private var timeZone: TimeZone? {
        placeTimes ? CheinPlaceTime.zone(placePick?.timeZone ?? seed?.draft.timeZone) : nil
    }

    private var catList: [CheinCopy] {
        guard let liveCats = Self.joined(liveCats, seed?.categories ?? []) else { return liveData != nil ? [] : L18PAData.cats }
        return liveCats.map { CheinCopy(zh: $0.name, en: $0.name) }
    }

    private var gameList: [L18PAData.Game] {
        let own: [L18PublishOption] = (seed?.template).map { [$0] } ?? []
        guard let liveGames = Self.joined(liveGames, own) else { return liveData != nil ? [] : L18PAData.games }
        // The row's own cover, players, minutes and 审核中, as the server sends them.
        return liveGames.map { option in
            L18PAData.Game(id: String(option.id), title: option.name.isEmpty ? CheinCopy(zh: "当前模板", en: "Current template") : CheinCopy(zh: option.name, en: option.name),
                           peopleZH: option.detail, peopleEN: option.detail, mins: option.minutes ?? 0, review: option.reviewing,
                           cover: option.picture ?? "")
        }
    }

    private var peopleList: [L18PAData.Person] {
        guard let livePeople = Self.joined(livePeople, seed?.collaborators ?? []) else { return liveData != nil ? [] : L18PAData.people }
        return livePeople.map { option in
            L18PAData.Person(id: String(option.id), name: L18PALive.name(option.name),
                             follow: CheinCopy(zh: option.detail, en: option.detail))
        }
    }

    private func personName(_ id: String) -> CheinCopy {
        peopleList.first { $0.id == id }?.name ?? L18PALive.name("")
    }

    /// Live gate: publish_precheck decides normal / no-permission / signed-out / error, then the pickers load.
    /// Only the plain `normal` entry checks; prototype states keep their samples.
    private func loadLive() async {
        guard let data = liveData, state == "normal" else { return }
        guard live != "region" else { return }
        // Step 1 comes back into view when the result closes steps 2 and 3: the result, or the filled form, stays.
        // A refused send closes them too: the refusal stays until the host comes back from 申请成为主理人.
        guard !gateOpen || (live == "no-permission" && applied) else { return }
        applied = false
        // Prototype `checking`: the identity / permission precheck; then `loading` while the pickers load.
        live = "checking"
        // The precheck is for a new event (role, event limit). Whether an event may be edited, its own read says (QA-486).
        if !isEdit {
            let access = await data.l18ActivityAccess()
            guard access == .allowed else { return applyAccess(access) }
        }
        live = "loading"
        placeTimes = await data.l18PlaceTimes()
        await loadOptions(data)
        if let editID {
            let read: L18ActivityLoad = await data.l18LoadActivity(id: editID)
            guard !Task.isCancelled else { return }
            switch read {
            case .loaded(let event): fill(event)
            case .signedOut: return applyAccess(.signedOut)
            case .failed:
                live = "load-error"
                return
            }
        }
        applyAccess(.allowed)
    }

    /// 编辑: the form holds the event as the server has it.
    private func fill(_ event: L18ActivitySeed) {
        let draft: L18ActivityDraft = event.draft
        seed = event
        if draft.timeZone != nil { placeTimes = true }
        name = draft.name
        place = draft.placeName
        placePick = draft.place
        start = L18PAClock.stamp(draft.start)
        end = L18PAClock.stamp(draft.end)
        seedStart = start
        cats = draft.categoryIDs.compactMap { id in catRows.first { $0.id == id }?.name }
        about = draft.about
        cover = draft.coverURL
        template = draft.templateID.map { String($0) } ?? ""
        collabs = draft.collaboratorIDs.map { String($0) }
        if !draft.tickets.isEmpty {
            tickets = draft.tickets.map { Ticket(serverID: $0.serverID, name: $0.name, price: $0.price, stock: $0.stock) }
        }
        dirty = false
        errors = [:]
    }

    /// The picker's rows, then the event's own ones the list does not carry.
    private static func joined(_ rows: [L18PublishOption]?, _ own: [L18PublishOption]) -> [L18PublishOption]? {
        guard let rows else { return own.isEmpty ? nil : own }
        return rows + own.filter { mine in !rows.contains { $0.id == mine.id } }
    }

    private var catRows: [L18PublishOption] { Self.joined(liveCats, seed?.categories ?? []) ?? [] }

    #if DEBUG
    /// `@live-sent`: 发布 from step 3, so the picture shows whether the result comes to the front.
    /// `@live-cover` / `@live-partner`: the scripted lists, then the pop-up once the step's push has settled.
    /// Not a `.task` of step 1: steps 2 and 3 cover that page, and a covered page's task can be cancelled.
    private func openForPicture() {
        guard !pictureAsked, opens != nil || sends || state == "failed", let data = liveData else { return }
        pictureAsked = true
        Task { @MainActor in
            await loadOptions(data)
            // Step 3 is two pushes away; a sheet asked for during a push is dropped.
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if sends { submit() } else if let opens { sheet = opens } else { requestScroll("answer") }
        }
    }
    #endif

    private func applyAccess(_ access: L18PublishAccess) {
        switch access {
        case .allowed:
            gateOpen = true
            live = "normal"
        case .signedOut:
            live = "signed-out"
        case .denied(let reason):
            denyReason = reason
            live = "no-permission"
        case .failed:
            live = "error"
        }
    }

    /// A failed or empty read leaves the picker empty (its own empty state), never the samples.
    private func loadOptions(_ data: L18PublishData) async {
        let catsRead: CheinLoad<[L18PublishOption]> = await data.l18Options(.activityCategories)
        liveCats = Self.rows(catsRead)
        catsFailed = Self.failed(catsRead)
        let gamesRead: CheinLoad<[L18PublishOption]> = await data.l18Options(.templates(keyword: ""))
        liveGames = Self.rows(gamesRead)
        gamesFailed = Self.failed(gamesRead)
        let peopleRead: CheinLoad<[L18PublishOption]> = await data.l18Options(.collaborators(keyword: ""))
        livePeople = Self.rows(peopleRead)
        peopleFailed = Self.failed(peopleRead)
    }

    /// Each time 选择模板 opens: a template made from this sheet, or approved meanwhile, is there without leaving the
    /// form (QA-447). The rows already shown stay while it reads, and when the read fails.
    private func reloadTemplates() async {
        guard let data = liveData, !optionsRetrying else { return }
        let read: CheinLoad<[L18PublishOption]> = await data.l18Options(.templates(keyword: ""))
        guard !Task.isCancelled, !Self.failed(read) else { return }
        liveGames = Self.rows(read)
        gamesFailed = false
    }

    /// 重试 in a sheet whose live list did not load: the three lists are read again.
    private func retryOptions() {
        guard let data = liveData, !optionsRetrying else { return }
        optionsRetrying = true
        Task { @MainActor in
            await loadOptions(data)
            optionsRetrying = false
        }
    }

    private static func failed(_ load: CheinLoad<[L18PublishOption]>) -> Bool {
        switch load {
        case .failed, .loading: return true
        case .loaded, .empty: return false
        }
    }

    private static func rows(_ load: CheinLoad<[L18PublishOption]>) -> [L18PublishOption] {
        if case .loaded(let rows) = load { return rows }
        return []
    }

    private func liveDraft() -> L18ActivityDraft {
        var catIDs: [Int] = []
        for name in cats {
            if let id = catRows.first(where: { $0.name == name })?.id { catIDs.append(id) }
        }
        // A category the event has but no list names has no row to take it off: it stays.
        catIDs += (seed?.draft.categoryIDs ?? []).filter { id in !catRows.contains { $0.id == id } }
        // 编辑: the stored cover goes back as the server spelled it while the user leaves it alone.
        let storedCover: String? = seed?.draft.coverURL
        let coverURL: String? = cover.flatMap { (value: String) -> String? in value.hasPrefix("http") || value == storedCover ? value : nil }
        return L18ActivityDraft(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            about: about.trimmingCharacters(in: .whitespacesAndNewlines),
            placeName: place,
            start: start.map(L18PAClock.wire) ?? "",
            end: end.map(L18PAClock.wire) ?? "",
            categoryIDs: catIDs,
            templateID: Int(template),
            collaboratorIDs: collabs.compactMap { Int($0) },
            tickets: tickets.map { L18ActivityTicket(name: $0.name, price: $0.price, stock: $0.stock, serverID: $0.serverID) },
            coverURL: coverURL,
            place: placePick,
            timeZone: timeZone?.identifier
        )
    }

    private func applySubmit(_ result: L18PublishWriteResult) {
        switch result {
        case .published:
            dirty = false
            successTick += 1
            live = isEdit ? "updated" : "success"
        case .changed:
            failNote = CheinCopy(zh: "活动已在别处更新，请重新打开", en: "The event changed elsewhere. Open it again.")
            warnTick += 1
            live = "failed"
        case .review:
            dirty = false
            successTick += 1
            live = "review"
        case .signedOut:
            signInResume = "step3"
            live = "signed-out"
        case .denied(let reason):
            denyReason = reason
            live = "no-permission"
        case .failed(let message):
            if isEdit {
                failNote = message.flatMap { $0.isEmpty ? nil : L18Reason.words($0, else: CheinCopy(zh: "", en: "")) }
                if let note = failNote, note.text(lang).isEmpty { failNote = nil }
                warnTick += 1
                // Not sent this time; what became of the save before it is still open.
                live = answer == .lost && message == nil ? "net-fail" : "failed"
                if live == "failed" { answer = .refused }
                break
            }
            // This send never left the phone or gave no reason: what became of the one before is still open.
            if answer == .lost, message == nil {
                warnTick += 1
                live = "failed"
                break
            }
            // Why it was refused, when the answer says so; else 发布失败，请重试.
            failNote = L18Reason.words(message, else: L18ActivityAnswer.refused.note)
            answer = .refused
            warnTick += 1
            live = "failed"
        case .unknown:
            failNote = nil
            answer = .lost
            warnTick += 1
            live = isEdit ? "net-fail" : "failed"
        case .earlierCreated:
            failNote = nil
            answer = .earlier
            warnTick += 1
            live = "failed"
        }
        // The answer stands under the last ticket: with two tickets it is off the screen.
        if live == "failed" || live == "net-fail" { requestScroll("answer") }
    }

    private func retry() {
        guard !retrying else { return }
        retrying = true
        if let data = liveData {
            Task { @MainActor in
                // An event being edited is read again; the precheck is only for a new one.
                if isEdit {
                    retrying = false
                    await loadLive()
                    return
                }
                let access = await data.l18ActivityAccess()
                // The lists first, as on the way in: an open picker never says 暂无 before its read has answered.
                if access == .allowed { await loadOptions(data) }
                retrying = false
                applyAccess(access)
                if access == .allowed { successTick += 1 }
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            retrying = false
            successTick += 1
            live = "normal"
        }
    }

    private func openTime() {
        time.start = start ?? L18PAClock.Stamp(day: 1, hour: 19, minute: 6)
        time.end = end
        time.unlocked = end != nil
        time.active = "start"
        time.problem = nil
        sheet = .time
    }

    /// `tpok`: from 开始 it suggests 结束 = start + 3 h and unlocks it; 完成 checks the order.
    private func confirmTime() {
        if time.active == "start", time.start != seedStart, L18PAClock.isPast(time.start, zone: timeZone) {
            warnTick += 1
            time.problem = CheinCopy(zh: "开始时间不能早于现在", en: "The start can’t be in the past")
            return
        }
        if time.active == "start" {
            withAnimation(CheinMotion.glass) {
                if !time.unlocked || time.end == nil {
                    time.end = L18PAClock.Stamp(day: time.start.day, hour: min(23, time.start.hour + 3), minute: time.start.minute)
                }
                time.unlocked = true
                time.active = "end"
            }
            return
        }
        guard let endStamp = time.end else { return }
        if L18PAClock.key(endStamp) <= L18PAClock.key(time.start) {
            warnTick += 1
            time.problem = CheinCopy(zh: "结束时间要晚于开始时间", en: "End time must be after the start time")
            return
        }
        start = time.start
        end = endStamp
        dirty = true
        errors["date"] = nil
        sheet = nil
    }

    private func addTicket() {
        let ticket = Ticket(name: "", price: "", stock: "20")
        withAnimation(CheinMotion.pop) { tickets.append(ticket) }
        dirty = true
        requestScroll("tk-\(ticket.id.uuidString)")
    }

    private func askRemove(_ id: UUID) {
        guard let index = tickets.firstIndex(where: { $0.id == id }) else { return }
        let ticket = tickets[index]
        pendingDelete = id
        let shown = lang == .en ? L18English.of(ticket.name) : ticket.name
        ask = L18Ask(
            title: CheinCopy(zh: "删除票单\(index + 1)？", en: "Delete ticket list \(index + 1)?"),
            message: CheinCopy(zh: ticket.name.isEmpty ? "这个票单会被删除。" : "「\(ticket.name)」会被删除。", en: ticket.name.isEmpty ? "This ticket list will be deleted." : "“\(shown)” will be deleted."),
            confirm: L18Copy.delete,
            cancel: L18Copy.cancel,
            danger: true,
            action: .deleteTicket
        )
    }

    private func askCard(_ box: L18Ask<Ask>) -> some View {
        Group {
            L18DialogCard(title: box.title, message: box.message, confirm: box.confirm, cancel: box.cancel, danger: box.danger, onConfirm: {
                ask = nil
                switch box.action {
                case .deleteTicket:
                    if let id = pendingDelete {
                        withAnimation(CheinMotion.push) {
                            tickets.removeAll { $0.id == id }
                            errors = [:]
                        }
                        dirty = true
                        report(CheinCopy(zh: "已删除票单", en: "Ticket list removed"))
                    }
                    pendingDelete = nil
                case .discard, .abandon:
                    apply("normal")
                    leave()
                case .missing:
                    requestScroll(firstErrorAnchor(2, in: errors))
                }
            }, onCancel: {
                pendingDelete = nil
                ask = nil
            })
        }
    }

    // MARK: bindings

    private func edited(_ source: Binding<String>, limit: Int, clear: String, showEnglish: Bool = false) -> Binding<String> {
        Binding(
            get: { showEnglish && lang == .en ? L18English.of(source.wrappedValue) : source.wrappedValue },
            set: { new in
                if showEnglish, lang == .en, new == L18English.of(source.wrappedValue) { return }
                source.wrappedValue = limit > 0 ? String(new.prefix(limit)) : new
                dirty = true
                if errors[clear] != nil {
                    withAnimation(CheinMotion.glass) { errors[clear] = nil }
                }
            }
        )
    }

    private func ticketName(_ id: UUID, index: Int) -> Binding<String> {
        Binding(
            get: {
                guard let at = tickets.firstIndex(where: { $0.id == id }) else { return "" }
                let name = tickets[at].name
                return lang == .en ? L18English.of(name) : name
            },
            set: { new in
                guard let at = tickets.firstIndex(where: { $0.id == id }) else { return }
                if lang == .en, new == L18English.of(tickets[at].name) { return }
                tickets[at].name = new
                dirty = true
                if errors["tn\(at)"] != nil {
                    withAnimation(CheinMotion.glass) { errors["tn\(at)"] = nil }
                }
            }
        )
    }

    private func ticketText(_ id: UUID, key: WritableKeyPath<Ticket, String>, err: String) -> Binding<String> {
        Binding(
            get: { tickets.first(where: { $0.id == id })?[keyPath: key] ?? "" },
            set: { new in
                guard let at = tickets.firstIndex(where: { $0.id == id }) else { return }
                tickets[at][keyPath: key] = String(new.filter { $0.isNumber || $0 == "." }.prefix(8))
                dirty = true
                if errors[err] != nil {
                    withAnimation(CheinMotion.glass) { errors[err] = nil }
                }
            }
        )
    }

    /// `acnum`: ± 1, never below 0, and the field's error clears.
    private func stepNumber(_ id: UUID, key: WritableKeyPath<Ticket, String>, err: String, delta: Int) {
        guard let at = tickets.firstIndex(where: { $0.id == id }) else { return }
        let current = Double(tickets[at][keyPath: key]) ?? 0
        let next = max(0, current + Double(delta))
        tickets[at][keyPath: key] = next == floor(next) ? String(Int(next)) : String(next)
        dirty = true
        selectTick += 1
        if errors[err] != nil {
            withAnimation(CheinMotion.glass) { errors[err] = nil }
        }
    }

    private func placeCopy(_ key: String) -> CheinCopy {
        L18PAData.places.first { $0.key == key }?.title ?? CheinCopy(zh: key, en: key)
    }

    // MARK: state seeding (sampleAC / sampleAC2 / sampleAC3)

    private func apply(_ new: String) {
        let seeded = Self.seed(new)
        live = new
        name = seeded.name
        place = seeded.place
        placePick = nil
        start = seeded.start
        end = seeded.end
        cats = seeded.cats
        about = seeded.about
        cover = seeded.cover
        template = seeded.template
        collabs = []
        tickets = seeded.tickets
        realName = ""
        idCard = ""
        consent = false
        registered = seeded.registered
        dirty = false
        errors = [:]
        flow = false
        retrying = false
        undo = nil
        sheet = nil
        ask = nil
    }

    /// Catalog states that open a sheet or the abandon dialog after `apply` clears them.
    private func presentAudit(_ new: String) {
        switch new {
        case "editing":
            let published = registered
            ask = L18Ask(
                title: published
                    ? CheinCopy(zh: "放弃未保存的修改？", en: "Discard unsaved changes?")
                    : CheinCopy(zh: "放弃未发布的活动？", en: "Discard unpublished event?"),
                message: published
                    ? CheinCopy(zh: "这次改动不会写回活动。", en: "These edits won't be written back to the event.")
                    : CheinCopy(zh: "已填写的活动内容不会保留。", en: "The event details you entered won't be kept."),
                confirm: CheinCopy(zh: "放弃", en: "Give up"),
                cancel: CheinCopy(zh: "继续编辑", en: "Continue editing"),
                danger: true,
                action: .abandon
            )
        case "tpl-loading", "tpl-error", "tpl-empty":
            sheet = .templates
        case "collab-error", "collab-empty", "collab-more":
            sheet = .collab
        default:
            break
        }
    }

    private func report(_ copy: CheinCopy) {
        toast = copy
        toastSeq += 1
    }

    private static func validID(_ value: String) -> Bool {
        guard value.count == 18 else { return false }
        let head = value.dropLast()
        guard let last = value.last else { return false }
        return head.allSatisfy(\.isNumber) && (last.isNumber || last == "X" || last == "x")
    }

    private struct Seed {
        var name = ""
        var place = ""
        var start: L18PAClock.Stamp?
        var end: L18PAClock.Stamp?
        var cats: [String] = []
        var about = ""
        var cover: String?
        var template = ""
        var tickets = [Ticket(name: "", price: "", stock: "20")]
        var registered = false
    }

    private static func seed(_ state: String) -> Seed {
        var seed = Seed()
        // Prototype `identity` is step 3 on a fresh draft (freshAC) with the real-name check required.
        let basic = ["step2", "step3", "submitting", "failed", "success", "review"].contains(state)
        let deep = ["step3", "submitting", "failed", "success", "review"].contains(state)
        if basic {
            seed.name = "外滩夜行 · 周五场"
            seed.place = "外滩源"
            seed.start = L18PAClock.Stamp(day: 7, hour: 19, minute: 6)
            seed.end = L18PAClock.Stamp(day: 7, hour: 22, minute: 0)
            seed.cats = ["夜游", "城市漫步"]
        }
        if deep {
            seed.about = "沿着外滩源走一圈老建筑，每到一处解开一条线索，最后在信号塔下集合合影。"
            seed.cover = L18PAData.fallbackCover
            seed.template = "g1"
            seed.tickets = [Ticket(name: "早鸟票", price: "68", stock: "20"), Ticket(name: "双人票", price: "120", stock: "10")]
            seed.registered = true
        }
        // Prototype `identity`: step 3 with the real-name check still to fill.
        if state == "identity" {
            seed.registered = false
            seed.tickets = [Ticket(name: "", price: "", stock: "0")]
        }
        return seed
    }
}

// MARK: - helpers (this file only)

fileprivate enum L18PAClock {
    struct Stamp: Equatable {
        var day: Int
        var hour: Int
        /// Steps of five minutes, as the wheel turns.
        var minute: Int
        /// Minutes past the step (0–4) of an event published elsewhere, kept until the wheel turns.
        var extra = 0
    }

    static let dayCount = 60

    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    /// Day 0 of the wheel: today on the device for a live session; the prototype's fixed day for samples, so
    /// pictures stay comparable.
    private static var origin: Date {
        if CheinData.samplesAllowed {
            return calendar.date(from: DateComponents(year: 2026, month: 12, day: 11)) ?? Date()
        }
        let today: DateComponents = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return calendar.date(from: DateComponents(year: today.year, month: today.month, day: today.day)) ?? Date()
    }

    private static let weekSource = "日一二三四五六"
    private static let weekZH = [""] + weekSource.map(String.init)
    private static let weekEN = ["", "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    private static let months = ["", "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    static func key(_ stamp: Stamp) -> Int { stamp.day * 10000 + stamp.hour * 100 + stamp.minute * 5 + stamp.extra }

    static func minutes(_ stamp: Stamp) -> Int { (stamp.day * 24 + stamp.hour) * 60 + stamp.minute * 5 + stamp.extra }

    static func stamp(minutes: Int) -> Stamp {
        let day: Int = Int((Double(minutes) / 1440).rounded(.down))
        let rest: Int = minutes - day * 1440
        return Stamp(day: day, hour: rest / 60, minute: rest % 60 / 5, extra: rest % 5)
    }

    /// `yyyy-MM-dd HH:mm` as the event holds it; nil when it is not in that form.
    static func stamp(_ wire: String) -> Stamp? {
        let parts: [Int] = wire.split(whereSeparator: { "- :".contains($0) }).compactMap { Int($0) }
        guard parts.count == 5, (0...23).contains(parts[3]), (0...59).contains(parts[4]),
              let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
              let day = calendar.dateComponents([.day], from: origin, to: date).day else { return nil }
        return Stamp(day: day, hour: parts[3], minute: parts[4] / 5, extra: parts[4] % 5)
    }

    /// A live start before now (the device's clock, read at `zone` when the times are the place's). Samples sit on
    /// the prototype's fixed day and are never past.
    static func isPast(_ stamp: Stamp, zone: TimeZone? = nil) -> Bool {
        if CheinData.samplesAllowed { return false }
        if let zone { return wire(stamp) <= CheinPlaceTime.wallNow(Date(), in: zone) }
        let now: DateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: Date())
        let current: String = String(format: "%04d-%02d-%02d %02d:%02d", now.year ?? 0, now.month ?? 0, now.day ?? 0, now.hour ?? 0, now.minute ?? 0)
        return wire(stamp) <= current
    }

    /// `yyyy-MM-dd HH:mm` for the publish request.
    static func wire(_ stamp: Stamp) -> String {
        let date = calendar.date(byAdding: .day, value: stamp.day, to: origin) ?? origin
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)
        let day = calendar.component(.day, from: date)
        return String(format: "%04d-%02d-%02d %02d:%02d", year, month, day, stamp.hour, stamp.minute * 5 + stamp.extra)
    }

    static func parts(_ day: Int) -> (month: Int, day: Int, weekday: Int) {
        let date = calendar.date(byAdding: .day, value: day, to: origin) ?? origin
        return (calendar.component(.month, from: date), calendar.component(.day, from: date), calendar.component(.weekday, from: date))
    }

    /// With `zone` (the place's), the short zone name follows when the phone is in another offset then.
    static func format(_ stamp: Stamp, lang: CheinLang, zone: TimeZone? = nil) -> String {
        let part = parts(stamp.day)
        let hh = String(format: "%02d", stamp.hour)
        let mm = String(format: "%02d", stamp.minute * 5 + stamp.extra)
        let text: String = lang == .en ? "\(months[part.month]) \(part.day), \(hh):\(mm)" : "\(part.month)月\(part.day)日 \(hh):\(mm)"
        guard let zone, let name = CheinPlaceTime.pickedZoneName(wall: wire(stamp), place: zone, phone: .current) else { return text }
        return "\(text) \(name)"
    }

    static func dayLabel(_ day: Int, lang: CheinLang) -> String {
        let part = parts(day)
        let week = min(max(part.weekday, 1), 7)
        if lang == .en { return "\(weekEN[week]), \(months[part.month]) \(part.day)" }
        return "\(part.month)月\(part.day)日 周\(weekZH[week])"
    }
}

/// A snapping picker column (`topic-template-pa-col`: 40 pt rows, scroll-snap center, faded top and bottom).
/// The centered row is the value; each detent ticks a selection haptic. A tap on a row scrolls it to center.
fileprivate struct L18PAWheel: View {
    /// The design's row: 44 pt at the usual sizes.
    static let row: CGFloat = CheinHit.minimum

    /// The row height for this text size: the design's 44 pt, taller once large text needs it.
    static func row(scaled: CGFloat) -> CGFloat { Swift.max(row, scaled) }

    @ScaledMetric(relativeTo: .body) private var scaledRow: CGFloat = L18PAWheel.row
    private var rowHeight: CGFloat { Self.row(scaled: scaledRow) }

    var count: Int
    var selected: Int
    /// Which stamp (start / end) the column edits; switching re-centers without a haptic.
    var scope: String
    var label: (Int) -> String
    var pick: (Int) -> Void
    @State private var position: Int?
    @State private var ticks = 0
    @State private var ready = false

    var body: some View {
        ScrollView(.vertical) {
            LazyVStack(spacing: 0) {
                ForEach(0..<count, id: \.self) { index in
                    Button {
                        withAnimation(CheinMotion.sheet) { position = index }
                    } label: {
                        Text(label(index))
                            .font(.chein(index == selected ? .body : .subhead, weight: index == selected ? .semibold : .medium))
                            .monospacedDigit()
                            .foregroundStyle(index == selected ? CheinColor.textPrimary : CheinColor.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity, minHeight: rowHeight, maxHeight: rowHeight)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .id(index)
                    .accessibilityAddTraits(index == selected ? .isSelected : [])
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $position, anchor: .center)
        .contentMargins(.vertical, rowHeight * 2, for: .scrollContent)
        .frame(height: rowHeight * 5)
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black, location: 0.3),
                    .init(color: .black, location: 0.7),
                    .init(color: .clear, location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .onAppear {
            position = selected
            ready = true
        }
        .onChange(of: position) { _, new in
            guard ready, let new, new != selected else { return }
            ticks += 1
            pick(min(max(new, 0), count - 1))
        }
        .onChange(of: scope) { _, _ in
            position = selected
        }
        .cheinHaptic(.selection, trigger: ticks)
    }
}

/// Lays children out side by side at weighted widths (date column 1.6 : hour 1 : minute 1).
fileprivate struct L18PARatioRow: Layout {
    var weights: [CGFloat]
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? CheinSpace.rowHeight * 6
        let widths = columns(width, count: subviews.count)
        var height: CGFloat = 0
        for (index, view) in subviews.enumerated() {
            height = max(height, view.sizeThatFits(ProposedViewSize(width: widths[index], height: proposal.height)).height)
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = columns(bounds.width, count: subviews.count)
        var x = bounds.minX
        for (index, view) in subviews.enumerated() {
            view.place(at: CGPoint(x: x, y: bounds.minY), anchor: .topLeading, proposal: ProposedViewSize(width: widths[index], height: bounds.height))
            x += widths[index] + spacing
        }
    }

    private func columns(_ total: CGFloat, count: Int) -> [CGFloat] {
        guard count > 0 else { return [] }
        let w = (0..<count).map { $0 < weights.count ? weights[$0] : 1 }
        let sum = max(w.reduce(0, +), 0.001)
        let available = max(0, total - spacing * CGFloat(count - 1))
        return w.map { available * $0 / sum }
    }
}

/// The keyboard focus of one step. Steps 2 and 3 are pushed pages, and a focus held by the page under them stays nil
/// there: 发布 did not give way to the keyboard and 完成 closed nothing (QA-466).
private struct L18PAPad<Value: Hashable, Page: View>: View {
    @FocusState private var focus: Value?
    @ViewBuilder let page: (FocusState<Value?>.Binding) -> Page

    var body: some View { page($focus) }
}

/// `topic-template-pa-c`: elevated 12 pt box; focus rings white .35, an error rings red and tints the fill.
fileprivate struct L18PABox: ViewModifier {
    var bad: Bool
    var focused: Bool

    func body(content: Content) -> some View {
        content
            .background(bad ? CheinColor.fieldError : focused ? CheinColor.raised : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .overlay {
                CheinRadius.continuous(CheinRadius.m).strokeBorder(
                    bad ? CheinColor.destructive.opacity(0.8) : CheinColor.textPrimary.opacity(focused ? 0.35 : 0),
                    lineWidth: 1.5
                )
            }
    }
}

fileprivate struct L18PARowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(CheinColor.textPrimary.opacity(configuration.isPressed ? 0.08 : 0), in: CheinRadius.continuous(CheinRadius.s))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.glass-btn` back.
fileprivate struct L18PAGlassButton: View {
    @Environment(\.cheinLang) private var lang
    var system: String
    var label: CheinCopy
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(L18PressStyle(scale: 0.88))
        .accessibilityLabel(label.text(lang))
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// `.btn.small` — 36 pt pill on a 44 pt hit area. Danger is the red-tinted `.btn.danger`.
fileprivate struct L18PASmallButton: View {
    enum Tone { case primary, secondary, danger }

    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var icon: String? = nil
    var tone: Tone = .secondary
    var dim = false
    var haptic: CheinHaptic = .selection
    var action: () -> Void
    @State private var taps = 0

    private var ink: Color {
        switch tone {
        case .primary: return CheinColor.primaryText
        case .secondary: return CheinColor.textPrimary
        case .danger: return CheinColor.destructive
        }
    }

    private var fill: Color {
        switch tone {
        case .primary: return CheinColor.primaryFill
        case .secondary: return CheinColor.textPrimary.opacity(0.08)
        case .danger: return CheinColor.destructive.opacity(0.16)
        }
    }

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.xs * 0.75) {
                if let icon {
                    Image(systemName: icon).font(.chein(.footnote, weight: .semibold))
                }
                Text(title.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(ink)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.hit - CheinRadius.xs)
            .background(fill, in: Capsule())
            .overlay {
                if tone == .secondary {
                    Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
                }
            }
            .opacity(dim ? 0.4 : 1)
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L18PressStyle())
        .cheinHaptic(haptic, trigger: taps)
    }
}

/// `.state-box`: hairline card, round icon well, title, detail, one action (spinner while busy).
fileprivate struct L18PAStateBox: View {
    @Environment(\.cheinLang) private var lang
    var icon: String
    var title: CheinCopy
    var detail: CheinCopy?
    var button: CheinCopy
    var busy: Bool
    var primary = true
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        VStack(spacing: CheinRadius.s - 2) {
            Image(systemName: icon)
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.fieldHeight - 2, height: CheinSpace.fieldHeight - 2)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
            L18Label(copy: title, style: .title3, weight: .bold, align: .center)
            if let detail {
                L18Label(copy: detail, style: .subhead, color: CheinColor.textSecondary, align: .center)
                    .frame(maxWidth: CheinSpace.rowHeight * 5)
            }
            Button {
                guard !busy else { return }
                taps += 1
                action()
            } label: {
                ZStack {
                    Text(button.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .opacity(busy ? 0 : 1)
                    if busy { ProgressView().tint(primary ? CheinColor.primaryText : CheinColor.textPrimary) }
                }
                .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs * 0.75)
                .frame(minHeight: CheinHit.minimum)
                .background(primary ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.08), in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(L18PressStyle())
            .padding(.top, CheinRadius.s - 2)
            .cheinHaptic(.medium, trigger: taps)
        }
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
        .padding(.vertical, CheinSpace.sectionTop + CheinRadius.xs * 0.75)
        .frame(maxWidth: .infinity)
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.vertical, CheinSpace.sectionTop + CheinRadius.s - 2)
        .animation(CheinMotion.glass, value: busy)
    }
}

/// Pulsing `.sk` card (180 pt). Reduce Motion keeps it still.
fileprivate struct L18PASkeletonCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dim = false

    var body: some View {
        CheinRadius.continuous(CheinRadius.s)
            .fill(CheinColor.surface)
            .frame(maxWidth: .infinity)
            .frame(height: CheinSpace.rowHeight * 3 - CheinRadius.xs * 0.75)
            .opacity(dim ? 0.55 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.push.speed(0.25).repeatForever(autoreverses: true)) { dim = true }
            }
    }
}

/// `avatarEl(p, cls)`: a picture when the person has one, else a hue well (seeded by the name, like
/// `avatarHue`) with the first letter.
fileprivate struct L18PAAvatar: View {
    @Environment(\.cheinLang) private var lang
    var name: CheinCopy
    var avatar: String?
    /// The host-approved avatar thumbnail (live self row); wins over `avatar`.
    var photo: Data? = nil
    var size: CGFloat
    var radius: CGFloat
    var style: CheinTextStyle

    var body: some View {
        Group {
            if let image = photo.flatMap(Self.image) {
                image.resizable().scaledToFill()
            } else if let avatar {
                L18LivePicture(path: avatar)
            } else {
                Text(String(name.text(lang).prefix(1)))
                    .font(.chein(style, weight: .semibold))
                    .minimumScaleFactor(0.5)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(L18PAData.face(name.zh))
            }
        }
        .frame(width: size, height: size)
        .clipShape(CheinRadius.continuous(radius))
        .accessibilityHidden(true)
    }

    private static func image(_ data: Data) -> Image? {
        #if canImport(UIKit)
        return UIImage(data: data).map { Image(uiImage: $0) }
        #else
        return nil
        #endif
    }
}

/// 4 s undo toast (`P.undoToast`).
fileprivate struct L18PAUndoToast: View {
    @Environment(\.cheinLang) private var lang
    var copy: CheinCopy
    var undo: () -> Void
    @State private var taps = 0

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            L18Label(copy: copy, style: .footnote, weight: .semibold)
            Button {
                taps += 1
                undo()
            } label: {
                Text(CheinCopy(zh: "撤销", en: "Undo").text(lang))
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minHeight: CheinSpace.hit - CheinRadius.s)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L18PressStyle())
        }
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, CheinRadius.xs)
        .background(CheinColor.surface, in: Capsule())
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
    }
}

fileprivate extension View {
    @ViewBuilder
    func l18PADecimalKeyboard() -> some View {
        #if os(iOS)
        keyboardType(.decimalPad)
        #else
        self
        #endif
    }
}

fileprivate enum L18PAData {
    struct Place {
        var key: String
        var title: CheinCopy
        var sub: CheinCopy
    }

    struct Game: Identifiable {
        var id: String
        var title: CheinCopy
        var peopleZH: String
        var peopleEN: String
        var mins: Int
        var review: Bool
        /// `tt.cover(...)` path from `D.games`.
        var cover: String
    }

    struct Person: Identifiable {
        var id: String
        var name: CheinCopy
        var follow: CheinCopy
        var blocked = false
    }

    static let places: [Place] = [
        Place(key: "外滩源", title: CheinCopy(zh: "外滩源", en: "Rockbund"), sub: CheinCopy(zh: "黄浦区圆明园路 169 号", en: "169 Yuanmingyuan Road, Huangpu District")),
        Place(key: "武康大楼", title: CheinCopy(zh: "武康大楼", en: "Wukang Mansion"), sub: CheinCopy(zh: "徐汇区淮海中路 1850 号", en: "1850 Middle Huaihai Road, Xuhui District")),
        Place(key: "豫园", title: CheinCopy(zh: "豫园", en: "Yu Garden"), sub: CheinCopy(zh: "黄浦区福佑路 168 号", en: "168 Fuyou Road, Huangpu District")),
        Place(key: "思南公馆", title: CheinCopy(zh: "思南公馆", en: "Sinan Mansions"), sub: CheinCopy(zh: "黄浦区复兴中路 505 号", en: "505 Middle Fuxing Road, Huangpu District")),
        Place(key: "苏州河 · 四行仓库", title: CheinCopy(zh: "苏州河 · 四行仓库", en: "Suzhou Creek · Sihang Warehouse"), sub: CheinCopy(zh: "静安区光复路 1 号", en: "1 Guangfu Road, Jing'an District"))
    ]

    static let cats: [CheinCopy] = [
        CheinCopy(zh: "城市漫步", en: "City stroll"),
        CheinCopy(zh: "解谜探案", en: "Mystery investigation"),
        CheinCopy(zh: "美食探店", en: "Food shop hunting"),
        CheinCopy(zh: "摄影外拍", en: "Photo outing"),
        CheinCopy(zh: "户外运动", en: "Outdoor sports"),
        CheinCopy(zh: "亲子活动", en: "Family events"),
        CheinCopy(zh: "文化讲座", en: "Cultural talks"),
        CheinCopy(zh: "夜游", en: "Night tours"),
        CheinCopy(zh: "手作体验", en: "Hands-on craft")
    ]

    static func catEN(_ zh: String) -> String { cats.first { $0.zh == zh }?.en ?? zh }

    static let games: [Game] = [
        Game(id: "g1", title: CheinCopy(zh: "细节观察", en: "Detail spotting"), peopleZH: "1-4 人", peopleEN: "1–4 people", mins: 20, review: false, cover: "topic-template/covers/game-detail-observation.jpg"),
        Game(id: "g2", title: CheinCopy(zh: "秘密问答", en: "Secret Q&A"), peopleZH: "1-6 人", peopleEN: "1–6 people", mins: 15, review: false, cover: "topic-template/covers/game-secret-question.jpg"),
        Game(id: "g3", title: CheinCopy(zh: "暗号接头", en: "Secret code meetup"), peopleZH: "2-6 人", peopleEN: "2–6 people", mins: 10, review: false, cover: "topic-template/covers/game-secret-code.jpg"),
        Game(id: "g4", title: CheinCopy(zh: "街头拼图", en: "Street puzzle"), peopleZH: "1-4 人", peopleEN: "1–4 people", mins: 30, review: false, cover: "topic-template/covers/game-street-puzzle.jpg"),
        Game(id: "g5", title: CheinCopy(zh: "拍照时刻", en: "Photo moment"), peopleZH: "1-8 人", peopleEN: "1–8 people", mins: 15, review: false, cover: "topic-template/covers/game-photo-moment.jpg"),
        Game(id: "g6", title: CheinCopy(zh: "盲品挑战", en: "Blind tasting challenge"), peopleZH: "2-6 人", peopleEN: "2–6 people", mins: 20, review: false, cover: "topic-template/covers/game-blind-taste.jpg"),
        Game(id: "g7", title: CheinCopy(zh: "城市接力", en: "City relay"), peopleZH: "4-12 人", peopleEN: "4–12 people", mins: 40, review: false, cover: "topic-template/covers/game-relay.jpg"),
        Game(id: "g8", title: CheinCopy(zh: "分支剧情", en: "Branching story"), peopleZH: "1-4 人", peopleEN: "1–4 people", mins: 35, review: true, cover: "topic-template/covers/game-branch-story.jpg")
    ]

    static let people: [Person] = [
        Person(id: "u1", name: CheinCopy(zh: "阿柚", en: "Ayou"), follow: CheinCopy(zh: "互相关注", en: "Mutual follows")),
        Person(id: "u2", name: CheinCopy(zh: "小林同学", en: "Classmate Xiao Lin"), follow: CheinCopy(zh: "已关注", en: "Following")),
        Person(id: "u3", name: CheinCopy(zh: "Momo", en: "Momo"), follow: CheinCopy(zh: "互相关注", en: "Mutual follows")),
        Person(id: "u4", name: CheinCopy(zh: "城市漫步者", en: "City stroller"), follow: CheinCopy(zh: "已关注", en: "Following")),
        Person(id: "u5", name: CheinCopy(zh: "陈一", en: "Chen Yi"), follow: CheinCopy(zh: "粉丝", en: "Followers")),
        Person(id: "u6", name: CheinCopy(zh: "老周的相机", en: "Lao Zhou’s camera"), follow: CheinCopy(zh: "互相关注", en: "Mutual follows")),
        Person(id: "u7", name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), follow: CheinCopy(zh: "已关注", en: "Following"), blocked: true)
    ]

    static func personCopy(_ id: String) -> CheinCopy {
        people.first { $0.id == id }?.name ?? CheinCopy(zh: id, en: id)
    }

    /// `P.data.me.avatar`.
    static let meAvatar = "avatar.jpg"
    /// `AC.cover || 'assets/fe-night.jpg'`; also the sampled cover (`sampleAC2`).
    static let fallbackCover = "fe-night.jpg"

    /// Avatar wells for `avatarHue(name)`: the same `h = h * 31 + code` hash picks a well per name.
    static func face(_ name: String) -> Color {
        let wells: [Color] = [
            CheinColor.warning.opacity(0.55),
            CheinColor.accent.opacity(0.4),
            CheinColor.success.opacity(0.3),
            CheinColor.textTertiary.opacity(0.5),
            CheinColor.secondaryFill
        ]
        var hash = 0
        for unit in name.utf16 {
            hash = (hash * 31 + Int(unit)) % 360
        }
        return wells[hash % wells.count]
    }
}

#Preview("publish-activity") {
    PublishActivityScreen(state: "normal")
}

#Preview("publish-activity · checking") {
    NavigationStack { PublishActivityScreen(state: "checking") }
}

#Preview("publish-activity · identity") {
    NavigationStack { PublishActivityScreen(state: "identity") }
}


/// The activity cover: the uploaded picture's own bytes while `path` is that upload's URL, otherwise the
/// picture at `path`: the server's address, or a bundled prototype picture.
private struct L18PACoverPicture: View {
    var path: String
    var previewURL: String?
    var previewData: Data?

    var body: some View {
        #if canImport(UIKit)
        if path == previewURL, let previewData, let image = UIImage(data: previewData) {
            Color.clear.overlay {
                Image(uiImage: image).resizable().aspectRatio(contentMode: .fill)
            }
            .clipped()
            .accessibilityHidden(true)
        } else {
            L18LivePicture(path: path)
        }
        #else
        L18LivePicture(path: path)
        #endif
    }
}

/// What a send of 发布活动 came to when the form stays open, and its words on step 3.
enum L18ActivityAnswer: Equatable {
    /// Not stored: 活动尚未发布 with the reason.
    case refused
    /// No clear answer. 重试 sends the same request, which the server stores once.
    case lost
    /// An earlier send had stored its event; this form was not stored.
    case earlier

    var title: CheinCopy {
        switch self {
        case .refused: return CheinCopy(zh: "活动尚未发布", en: "Event not published yet")
        case .lost: return CheinCopy(zh: "发布结果暂未确认", en: "Result not confirmed yet")
        case .earlier: return CheinCopy(zh: "上次提交的活动已创建", en: "Your earlier event was created")
        }
    }

    var note: CheinCopy {
        switch self {
        case .refused: return CheinCopy(zh: "发布失败，请重试", en: "Couldn't publish. Please try again.")
        // The approved `net-fail` line.
        case .lost: return CheinCopy(zh: "还没确认是否保存成功，再提交一次即可，不会重复保存", en: "Save isn't confirmed yet. Submit again — it won't be saved twice.")
        case .earlier: return CheinCopy(zh: "本次内容未提交", en: "This version wasn't submitted.")
        }
    }

    /// The bar of step 3.
    var publish: CheinCopy {
        self == .earlier ? CheinCopy(zh: "发布为新活动", en: "Publish as a new event") : CheinCopy(zh: "发布", en: "Publish")
    }
}

/// publish-activity's live rows: our own words where the server sends none.
enum L18PALive {
    /// A person without a nickname is 城瘾玩家 / Chein player.
    static func name(_ raw: String) -> CheinCopy {
        let text: String = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? CheinCopy(zh: "城瘾玩家", en: "Chein player") : CheinCopy(zh: text, en: text)
    }

    /// `2-4 人 · 30分钟` as the approved card writes it; a missing part is left out (no leftover dot).
    static func caption(people: CheinCopy, minutes: Int) -> CheinCopy {
        func line(_ parts: [String]) -> String { parts.filter { !$0.isEmpty }.joined(separator: " · ") }
        let zh: String = line([people.zh, minutes > 0 ? "\(minutes)分钟" : ""])
        let en: String = line([people.en, minutes > 0 ? "\(minutes) min" : ""])
        return CheinCopy(zh: zh, en: en)
    }
}

/// A template cover: the server's picture, the bundled one, or (none) a quiet dark tile with the template symbol,
/// never an empty bright box.
struct L18PACover: View {
    var path: String

    var body: some View {
        if path.isEmpty {
            ZStack {
                CheinColor.raised
                Image(systemName: "sparkles")
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .accessibilityHidden(true)
        } else {
            L18LivePicture(path: path)
        }
    }
}
