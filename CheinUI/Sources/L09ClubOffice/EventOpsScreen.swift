import CheinDesign
import CheinRoute
import Foundation
import SwiftUI

/// `club-event-ops` (活动运营). With a registered `L09EventOpsData` (signed in) the hub reads the club's real topics,
/// series, leaders and — for the session the link names (`activityId`) — its cancellation and roster, as the old
/// `ClubOpsEventView` did, and sends the series create / edit, the session cancel and arrival marks to the server.
/// A write this build may not send says 暂未开放 before the form is filled in.
struct EventOpsScreen: View {
    private struct Person: Identifiable {
        let id: Int
        let name: CheinCopy
        let phone: CheinCopy
        var wait: CheinCopy?
        /// Live: the row's `correctionVersion`.
        var version: Int? = nil
    }

    private struct TopicChoice: Identifiable {
        let id: Int
        let name: CheinCopy
        let range: CheinCopy
        let source: CheinCopy
        let facts: CheinCopy
        let tickets: Int
        let pay: CheinCopy?
        var label: CheinCopy {
            CheinCopy(
                zh: [name.zh, range.zh, source.zh].filter { (part: String) -> Bool in !part.isEmpty }.joined(separator: " · "),
                en: [name.en, range.en, source.en].filter { (part: String) -> Bool in !part.isEmpty }.joined(separator: " · ")
            )
        }
    }

    private struct Occurrence: Identifiable {
        let id: String
        let when: CheinCopy
        let meta: CheinCopy
        let badge: CheinCopy
        let tone: Color
        /// Live: the session's own activity, opened by the row.
        var activityID: Int? = nil
    }

    private struct Series: Identifiable {
        let id: String
        var title: CheinCopy
        var from: CheinCopy
        var waitlist: Bool
        var occurrences: [Occurrence]
        /// Live rows: the series' topic and recurrence (the hub list carries no dates; the 日期清单 row is hidden).
        var topicID: Int? = nil
        var recurrence: String? = nil
        /// Live: the row as read (version and the fields update-future sends back unchanged).
        var source: L09EventSeries? = nil
        /// Live: the 日期清单 was read.
        var datesLoaded = false
    }

    private enum ActiveSheet: String, Identifiable {
        case topic, lead, date, time, zone
        var id: String { rawValue }
    }

    private enum Recur: String, CaseIterable {
        case once = "ONCE"
        case weekly = "WEEKLY"
        case custom = "CUSTOM_DATES"
        var copy: CheinCopy {
            switch self {
            case .once: CheinCopy(zh: "单次", en: "Once")
            case .weekly: CheinCopy(zh: "每周", en: "Weekly")
            case .custom: CheinCopy(zh: "自定义日期", en: "Custom dates")
            }
        }
    }

    private let rosterTabs: [(String, CheinCopy)] = [
        ("registered", CheinCopy(zh: "已报名", en: "Signed up")),
        ("waitlist", CheinCopy(zh: "候补", en: "Waitlist")),
        ("arrived", CheinCopy(zh: "已到场", en: "Arrived")),
        ("noShow", CheinCopy(zh: "未到场", en: "No-show"))
    ]

    private static let reasonLimit = 255
    private static let dateLimit = 64
    /// Weekly sessions that fit in the server's 90 days from the first date (90 / 7 + 1).
    private static let weeklyLimit = 13

    @State private var mode: String
    @State private var tab = "registered"
    @State private var roster: [String: [Person]]
    @State private var topics: [TopicChoice]
    @State private var topicIndex = 0
    @State private var recur: Recur
    @State private var startDate: String
    @State private var customDates: [L09EventOpsDay]
    @State private var count: String
    @State private var time: String
    @State private var leads: [CheinCopy]
    /// Parallel to `leads`: the member id each choice sends (nil = the club's owner).
    @State private var leadIDs: [Int?]
    @State private var lead = 0
    /// The zone the dates and times are typed in (the row shows only off China time).
    @State private var zoneInput: L09EventOpsZone.Input = .phone
    /// The server's `clubEventTimezone` switch.
    @State private var zoneSwitch = false
    /// Editing with the switch on: the series' own zone from `series/detail` (update-future sends it back).
    @State private var editingZone: String?
    /// Which writes this build may send (live); the prototype lane simulates every one.
    @State private var writes: L09EventOpsWrites = .closed
    @State private var clubID: Int?
    @State private var flow = L09EventOpsSubmit()
    @State private var cancelFlow = L09EventOpsSubmit()
    @State private var markFlow = L09EventOpsSubmit()
    @State private var cancelFailure: CheinCopy?
    @State private var correctionOpen = false
    /// What the last series write was about, for 查看结果.
    @State private var pendingTopicID: Int?
    @State private var pendingEdit: L09EventSeries?
    /// The write 查看结果 asks about (exactly what was sent).
    @State private var pendingWrite: L09EventOpsWrite?
    @State private var capacity = ""
    @State private var waitlist = true
    @State private var offer = "30"
    @State private var pickIndex = -1
    @State private var draftDate: String
    @State private var draftHour = "19"
    @State private var draftMinute = "30"
    @State private var series: [Series]
    @State private var expanded: String?
    @State private var editingID: String?
    @State private var sheet: ActiveSheet?
    @State private var cancelOpen = false
    @State private var askCancelConfirm = false
    @State private var cancelReason = ""
    @State private var cancelNote = false
    @State private var cancelling = false
    @State private var discard = false
    @State private var phone: Person?
    @State private var markingID: Int?
    @State private var leaving = false
    @State private var submitting = false
    @State private var undo: L09EventOpsUndo?
    @State private var removals = 0
    @State private var liveRun = 0
    @State private var liveLoaded = false
    /// Where an ended edit returns: the open session, else the hub.
    @State private var restMode = "hub"
    /// The schedule form as it was first shown (`formStamp`).
    @State private var formStart: String?
    @State private var liveCancelReason: String?
    @State private var liveCorrection: L09EventOpsCorrection?
    @State private var correctionInfo = false
    @State private var signingIn = false
    @Namespace private var recurThumb
    @Environment(\.office) private var office
    @Environment(\.officeParams) private var params
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The number field the pad is open for (完成 closes it).
    @FocusState private var numberFocus: L09NumberSlot?

    /// `openSeries`: a series whose 日期清单 opens once the hub is read (DEBUG `club-event-ops@live` only).
    init(state: String, openSeries: String? = nil) {
        _mode = State(initialValue: state)
        #if DEBUG
        _expanded = State(initialValue: openSeries)
        #endif
        // Live (a provider registered) and Release: every block starts empty and is filled only by `applyLive`.
        let emptyRoster: [String: [Person]] = ["registered": [], "waitlist": [], "arrived": [], "noShow": []]
        let defaultLeads: [CheinCopy] = [Self.ownerLead]
        let liveSeed: L09EventOpsSeed = L09EventOpsSeed.live(now: Date(), zone: TimeZone.current)
        #if DEBUG
        // Preview / CheinHost prototype lane only (no provider registered): the approved prototype's sample seed.
        let prototype: Bool = L09EventOpsLive.data == nil && L09Live.data == nil
        let seedRoster: [String: [Person]] = prototype ? Self.prototypeRoster : emptyRoster
        let seedTopics: [TopicChoice] = prototype ? Self.prototypeTopics : []
        let seedSeries: [Series] = prototype ? Self.prototypeSeries : []
        let seedLeads: [CheinCopy] = prototype ? Self.prototypeLeads : defaultLeads
        let seed: L09EventOpsSeed = prototype ? .prototype : liveSeed
        #else
        let seedRoster: [String: [Person]] = emptyRoster
        let seedTopics: [TopicChoice] = []
        let seedSeries: [Series] = []
        let seedLeads: [CheinCopy] = defaultLeads
        let seed: L09EventOpsSeed = liveSeed
        #endif
        _recur = State(initialValue: Recur(rawValue: seed.recurrence) ?? .once)
        _startDate = State(initialValue: seed.startDate)
        _customDates = State(initialValue: seed.customDates.map { (day: String) -> L09EventOpsDay in L09EventOpsDay(day) })
        _count = State(initialValue: seed.count)
        _time = State(initialValue: seed.time)
        _draftDate = State(initialValue: seed.startDate)
        _leadIDs = State(initialValue: Array(repeating: nil, count: seedLeads.count))
        _editingID = State(initialValue: state == "editing" && !seedSeries.isEmpty ? seedSeries[0].id : nil)
        _roster = State(initialValue: seedRoster)
        _topics = State(initialValue: seedTopics)
        _series = State(initialValue: seedSeries)
        _leads = State(initialValue: seedLeads)
    }

    private static let ownerLead = CheinCopy(zh: "主理人（默认）", en: "Club host (default)")

    #if DEBUG
    // MARK: - Preview-only prototype seed (no provider registered: #Preview / CheinHost)

    private static var prototypeLeads: [CheinCopy] {
        [
            CheinCopy(zh: "主理人（默认）", en: "Club host (default)"),
            CheinCopy(zh: "林夏", en: "Lin Xia"),
            CheinCopy(zh: "阿柚", en: "A-You")
        ]
    }

    private static var prototypeRoster: [String: [Person]] {
        [
            "registered": [
                Person(id: 1, name: CheinCopy(zh: "林夏", en: "Lin Xia"), phone: CheinCopy(zh: "138****5621", en: "138****5621")),
                Person(id: 2, name: CheinCopy(zh: "阿柚", en: "A-You"), phone: CheinCopy(zh: "139****0218", en: "139****0218")),
                Person(id: 3, name: CheinCopy(zh: "周一一", en: "Mon Mon"), phone: CheinCopy(zh: "", en: ""))
            ],
            "waitlist": [
                Person(id: 4, name: CheinCopy(zh: "Momo", en: "Momo"), phone: CheinCopy(zh: "", en: ""), wait: CheinCopy(zh: "候补第 1 位 · 等待空位", en: "Waitlist spot 1 · Waiting for an opening")),
                Person(id: 5, name: CheinCopy(zh: "老陈", en: "Lao Chen"), phone: CheinCopy(zh: "", en: ""), wait: CheinCopy(zh: "已发放名额 · 30 分钟内认领", en: "Spots issued · Claim within 30 minutes"))
            ],
            "arrived": [
                Person(id: 6, name: CheinCopy(zh: "小鹿", en: "Xiao Lu"), phone: CheinCopy(zh: "186****3321", en: "186****3321"))
            ],
            "noShow": []
        ]
    }

    private static var prototypeTopics: [TopicChoice] {
        [
            TopicChoice(id: 0, name: CheinCopy(zh: "外滩夜行 · 霓虹拾光", en: "Bund Night Walk · Neon Glow"), range: CheinCopy(zh: "8月2日–8月16日", en: "Aug 2–Aug 16"), source: CheinCopy(zh: "自有", en: "Own"), facts: CheinCopy(zh: "票价 ¥128 · 集合点 外滩信号台", en: "Ticket price ¥128 · Meet-up point Bund Signal Station"), tickets: 1, pay: nil),
            TopicChoice(id: 1, name: CheinCopy(zh: "苏州河夜航", en: "Suzhou Creek night cruise"), range: CheinCopy(zh: "9月1日–9月30日", en: "Sep 1–Sep 30"), source: CheinCopy(zh: "合作", en: "Collaboration"), facts: CheinCopy(zh: "票价 ¥88 · 集合点 四行仓库", en: "Ticket price ¥88 · Meet-up point Sihang Warehouse"), tickets: 2, pay: CheinCopy(zh: "这个主题暂不能在线收款，玩家无法在线报名付费场次", en: "This theme can't take online payments yet, so players can't sign up for paid sessions online"))
        ]
    }

    private static var prototypeSeries: [Series] {
        [
            Series(id: "s1", title: CheinCopy(zh: "外滩夜行 · 霓虹拾光 · 每周", en: "Bund Night Walk · Neon Glow · Weekly"), from: CheinCopy(zh: "12月13日起", en: "From Dec 13"), waitlist: true, occurrences: [
                Occurrence(id: "a", when: CheinCopy(zh: "12月6日 周六 19:30", en: "Sat, Dec 6 19:30"), meta: CheinCopy(zh: "12 人已报名 · 不可编辑", en: "12 signed up · Can't edit"), badge: CheinCopy(zh: "已锁定", en: "Locked"), tone: CheinColor.textSecondary),
                Occurrence(id: "b", when: CheinCopy(zh: "12月13日 周六 19:30", en: "Sat, Dec 13 19:30"), meta: CheinCopy(zh: "8 人已报名", en: "8 signed up"), badge: CheinCopy(zh: "可编辑", en: "Editable"), tone: CheinColor.success),
                Occurrence(id: "c", when: CheinCopy(zh: "12月20日 周六 19:30", en: "Sat, Dec 20 19:30"), meta: CheinCopy(zh: "0 人已报名", en: "0 signed up"), badge: CheinCopy(zh: "可编辑", en: "Editable"), tone: CheinColor.success),
                Occurrence(id: "d", when: CheinCopy(zh: "11月29日 周六 19:30", en: "Sat, Nov 29 19:30"), meta: CheinCopy(zh: "已退款 6 单", en: "6 orders refunded"), badge: CheinCopy(zh: "本场已取消", en: "This session canceled"), tone: CheinColor.textSecondary)
            ]),
            Series(id: "s2", title: CheinCopy(zh: "苏州河夜航 · 自定义日期", en: "Suzhou Creek night cruise · custom dates"), from: CheinCopy(zh: "12月14日起", en: "From Dec 14"), waitlist: false, occurrences: [
                Occurrence(id: "e", when: CheinCopy(zh: "12月14日 周日 20:00", en: "Sun, Dec 14 20:00"), meta: CheinCopy(zh: "3 人已报名", en: "3 signed up"), badge: CheinCopy(zh: "可编辑", en: "Editable"), tone: CheinColor.success)
            ])
        ]
    }
    #endif

    @MainActor private var live: L09EventOpsData? { L09EventOpsLive.data }
    @MainActor private var office09: L09ClubOfficeData? { L09Live.data }

    /// The live editor's topic when the club has none yet (the form stays visible beside its series).
    private static let noTopic = TopicChoice(
        id: 0,
        name: CheinCopy(zh: "暂无可开场的主题", en: "No themes ready to open"),
        range: CheinCopy(zh: "日期未定", en: "Dates TBD"),
        source: CheinCopy(zh: "自有", en: "Own"),
        facts: CheinCopy(zh: "", en: ""),
        tickets: 1,
        pay: nil
    )

    /// The chosen theme left the list after a read of a touched form: the owner chooses again.
    private static let noChoice = TopicChoice(
        id: 0,
        name: CheinCopy(zh: "请选择主题", en: "Choose a theme"),
        range: CheinCopy(zh: "", en: ""),
        source: CheinCopy(zh: "", en: ""),
        facts: CheinCopy(zh: "", en: ""),
        tickets: 1,
        pay: nil
    )

    private var currentTopic: TopicChoice {
        if topics.indices.contains(topicIndex) { return topics[topicIndex] }
        return topics.isEmpty ? Self.noTopic : Self.noChoice
    }

    private var withActivity: Bool {
        mode != "hub" && mode != "editing" && mode != "series-error" && mode != "topics-error"
    }

    /// Every state that renders the scheduling form (and so the sticky CTA).
    private var showsEditor: Bool {
        !["loading", "missing-param", "no-permission", "error", "offline", "empty", "signed-out"].contains(mode)
    }

    /// Live: the session this page was opened for, and its date as the 日期清单 row wrote it.
    private var openSession: Int? { live == nil ? nil : L09Params.int(params, "activityId") }
    private var sessionDate: String? {
        guard openSession != nil, let text = params["when"], !text.isEmpty else { return nil }
        return text
    }

    private var formStamp: String {
        let days: String = customDates.map { (day: L09EventOpsDay) -> String in day.value }.joined(separator: ",")
        // Ids, not positions: a read in another order is not a touched form.
        let topicID: String = topics.indices.contains(topicIndex) ? String(topics[topicIndex].id) : "-"
        let leadID: String = leadIDs.indices.contains(lead) ? (leadIDs[lead].map { (id: Int) -> String in String(id) } ?? "owner") : "-"
        let fields: [String] = [topicID, recur.rawValue, startDate, days, count, time, leadID, capacity, String(waitlist), offer]
        return fields.joined(separator: "|")
    }

    /// 取消 and its question guard a schedule that can be sent: an open series edit, or a form that was touched. Until
    /// then the page keeps the system back and the edge swipe, as nothing would be lost.
    private var guardsForm: Bool {
        guard showsEditor, !formWriteClosed else { return false }
        if mode == "editing" { return true }
        return formStart != nil && formStart != formStamp
    }

    /// The phone's zone (the zone the page shows).
    private var phoneZone: TimeZone { TimeZone.current }

    /// The zone the form's dates and times are picked in (an edited series keeps its own).
    private var inputZone: TimeZone {
        L09EventOpsZone.pickZone(input: zoneInput, phone: phoneZone, editing: mode == "editing", seriesZone: editingZone)
    }

    /// Live with the server's switch on: the 时区 row.
    private var showsZoneRow: Bool {
        live != nil && L09EventOpsZone.showsZoneRow(zoneSwitch: zoneSwitch)
    }

    /// Live: the write the visible form would send may not leave this build, or the phone is off China time while
    /// the server still reads China time (暂未开放 before the form).
    /// Live: the phone is off China time while the server still reads China time.
    private var zoneWriteClosed: Bool {
        live != nil && liveLoaded && !L09EventOpsZone.seriesWritesOpen(phone: phoneZone, zoneSwitch: zoneSwitch, now: Date())
    }

    private var closedCopy: CheinCopy {
        zoneWriteClosed
            ? CheinCopy(zh: "当前时区暂不能新建或修改排期", en: "Schedules can't be created or changed in your time zone yet")
            : CheinCopy(zh: "暂未开放", en: "Not available yet")
    }

    private var formWriteClosed: Bool {
        guard live != nil, liveLoaded else { return false }
        if !L09EventOpsZone.seriesWritesOpen(phone: phoneZone, zoneSwitch: zoneSwitch, now: Date()) { return true }
        return mode == "editing" ? !writes.update : !writes.create
    }

    private var dates: [String] {
        if live != nil {
            // Today in the zone the form is typed in, and the 90 days after it (the server's horizon).
            return L09EventOpsZone.days(from: L09EventOpsZone.today(in: inputZone, now: Date()), count: 91)
        }
        var out: [String] = []
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? TimeZone.current
        let start = DateComponents(year: 2026, month: 12, day: 12)
        guard let origin = calendar.date(from: start) else { return out }
        for offset in 0..<60 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: origin) else { continue }
            let parts = calendar.dateComponents([.year, .month, .day], from: day)
            out.append(String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0))
        }
        return out
    }

    var body: some View {
        OfficePage(
            title: CheinCopy(zh: "活动运营", en: "Event operations"),
            // 取消 only guards an open editor; every other state keeps the system back (club-event-ops state references).
            onCancel: guardsForm ? ({ discard = true } as () -> Void) : nil,
            onRefresh: refreshAction
        ) {
            switch mode {
            case "loading":
                OfficeLoading(label: CheinCopy(zh: "正在加载活动运营", en: "Loading event operations"))
            case "missing-param":
                OfficeStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back"), primary: false, action: { office.back() })
            case "no-permission":
                OfficeStatus(symbol: "lock", title: CheinCopy(zh: "当前身份不能运营活动", en: "Your current role can't run events"), detail: CheinCopy(zh: "这个页面只对成员开放", en: "This page is open to members only"), actionTitle: CheinCopy(zh: "返回", en: "Back"), action: { office.back() })
            case "error":
                OfficeStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "活动运营暂时不可用", en: "Event operations are unavailable right now"), detail: CheinCopy(zh: "活动权限暂时不可用，请稍后重试", en: "Event permissions are temporarily unavailable. Please try again later"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), action: { reload() })
            case "offline":
                VStack(alignment: .leading, spacing: 0) {
                    // Only the prototype has a cached copy to keep showing.
                    if live == nil {
                        OfficeBanner(copy: CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "No connection; showing content cached last time"))
                    }
                    OfficeStatus(symbol: "wifi.slash", title: CheinCopy(zh: "网络连接失败", en: "Network connection failed"), detail: CheinCopy(zh: "网络没有连上", en: "Couldn’t connect to the network"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), action: { reload() })
                }
            case "signed-out":
                L09SignedOutStatus(
                    detail: CheinCopy(zh: "登录后运营俱乐部活动", en: "Sign in to run your club's events"),
                    onSignIn: { signingIn = true }
                )
            case "empty":
                OfficeStatus(symbol: "calendar", title: CheinCopy(zh: "暂无可开场的主题", en: "No themes ready to open"), actionTitle: CheinCopy(zh: "发布主题", en: "Publish theme"), action: { clubPush(office, page: "publish-topic", leaving: $leaving) })
            default:
                editor
                    .transition(L09EventOpsMotion.appear)
            }
        }
        .environment(\.officeEventOps, true)
        .interactiveDismissDisabled(guardsForm)
        .modifier(L09NumberPadDone(shown: numberFocus != nil, done: { numberFocus = nil }))
        .onAppear {
            // The prototype has no read: its form as first shown is the untouched one.
            if live == nil, formStart == nil { formStart = formStamp }
        }
        .task(id: liveRun) { await loadLive() }
        .officeSheet(isPresented: $signingIn, kind: .tall, onDismiss: { liveRun += 1 }) {
            if let office09 { office09.l09SignInView() }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // QA-150: inside a stack an absent bar takes no height.
            VStack(spacing: 0) {
                if showsEditor && !formWriteClosed && !noThemeToCreate {
                    ctaBar
                }
            }
        }
        .clubPushSettle(leaving)
        .clubSheet(item: $sheet) { sheetBody($0) }
        .officeActions(
            phone.map { CheinCopy(zh: "联系 \($0.name.zh)", en: "Contact \($0.name.en)") },
            isPresented: Binding(get: { phone != nil }, set: { if !$0 { phone = nil } }),
            actions: phone.map(phoneActions) ?? []
        )
        .officeAlert(isPresented: $discard) {
            OfficeDialog(
                title: CheinCopy(zh: "放弃未提交的排期？", en: "Discard unsubmitted schedule?"),
                message: CheinCopy(zh: "已填写的排期不会保留。", en: "The schedule you've entered won't be kept."),
                confirm: CheinCopy(zh: "放弃", en: "Discard"),
                destructive: true,
                cancelTitle: CheinCopy(zh: "继续编辑", en: "Continue editing"),
                onConfirm: {
                    discard = false
                    office.back()
                }
            )
        }
        .officeSheet(isPresented: $cancelOpen, kind: .tall) {
            cancelSheet
                .cheinDirtyGuard(Binding(get: { !cancelReason.isEmpty }, set: { if !$0 { cancelReason = "" } }))
                .officeAlert(isPresented: $askCancelConfirm) { cancelConfirm }
        }
        .onChange(of: count) { _, new in
            let digits = new.filter(\.isNumber)
            if digits != new { count = digits }
        }
        .onChange(of: capacity) { _, new in
            let digits = new.filter(\.isNumber)
            if digits != new { capacity = digits }
        }
        .onChange(of: offer) { _, new in
            let digits = new.filter(\.isNumber)
            if digits != new { offer = digits }
        }
        .onChange(of: cancelReason) { _, new in
            if new.count > Self.reasonLimit { cancelReason = String(new.prefix(Self.reasonLimit)) }
        }
        .onChange(of: zoneInput) { _, _ in keepDatesInRange() }
        .task(id: submitting) {
            // Prototype lane only: live writes run in `sendSeries`.
            guard submitting, live == nil else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.submit)
            guard !Task.isCancelled, submitting else { return }
            finishSubmit()
        }
        .task(id: cancelling) {
            guard cancelling, live == nil else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.cancel)
            guard !Task.isCancelled, cancelling else { return }
            cancelling = false
            withAnimation(CheinMotion.push) { mode = "cancelled" }
        }
        .task(id: markingID) {
            guard let id = markingID, live == nil else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.settle)
            guard !Task.isCancelled, markingID == id else { return }
            withAnimation(CheinMotion.push) {
                applyMark(id)
                markingID = nil
            }
        }
        .task(id: undo?.id) {
            guard let id = undo?.id else { return }
            try? await Task.sleep(nanoseconds: UInt64(CheinUndo.window * 1_000_000_000))
            guard !Task.isCancelled, undo?.id == id else { return }
            withAnimation(CheinMotion.push) { undo = nil }
        }
        .cheinHaptic(.light, trigger: removals)
    }

    // MARK: - Sticky CTA (`.clubs-b-cta`)

    private var ctaBar: some View {
        let create = mode != "editing"
        return VStack(spacing: CheinSpace.side) {
            if let undo {
                L09EventOpsUndoBar(undo: undo) { restore(undo) }
                    .transition(L09EventOpsMotion.appear)
            }
            flowNote
            if create {
                submitButton(
                    title: CheinCopy(zh: "创建系列场次", en: "Create series sessions"),
                    busy: CheinCopy(zh: "正在创建…", en: "Creating…")
                )
            } else {
                submitButton(
                    title: CheinCopy(zh: "保存未来场次", en: "Save future sessions"),
                    busy: CheinCopy(zh: "正在更新…", en: "Updating…")
                )
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .frame(maxWidth: .infinity)
        .cheinBottomFade(overlapping: CheinSpace.side)
        .animation(CheinMotion.push, value: undo)
        .animation(CheinMotion.push, value: flow)
    }

    /// The answer of the last series write, above the button. The typed values stay.
    @ViewBuilder private var flowNote: some View {
        switch flow.phase {
        case .refused(let message):
            OfficeInlineError(
                title: CheinCopy(zh: "提交没有完成", en: "Not submitted"),
                // Why it was refused, when the answer says so.
                detail: L09Reason.words(message, else: CheinCopy(zh: "请稍后重试", en: "Please try again later")),
                inset: false
            )
            .transition(L09EventOpsMotion.appear)
        case .network:
            OfficeInlineError(
                title: CheinCopy(zh: "网络连接失败", en: "Network connection failed"),
                detail: CheinCopy(zh: "请稍后重试", en: "Please try again later"),
                warning: true,
                inset: false
            )
            .transition(L09EventOpsMotion.appear)
        case .signedOut:
            OfficeInlineError(
                title: CheinCopy(zh: "登录已失效", en: "Signed out"),
                actionTitle: CheinCopy(zh: "登录", en: "Sign in"),
                inset: false,
                action: { signingIn = true }
            )
            .transition(L09EventOpsMotion.appear)
        case .unavailable:
            OfficeInlineError(title: CheinCopy(zh: "暂不可用", en: "Not available"), inset: false)
                .transition(L09EventOpsMotion.appear)
        case .conflict:
            OfficeInlineError(title: CheinCopy(zh: "内容已更新，请重新确认", en: "Updated elsewhere. Check again"), inset: false)
                .transition(L09EventOpsMotion.appear)
        case .notConfirmed, .checking:
            OfficeInlineError(
                title: CheinCopy(zh: "未确认", en: "Not confirmed"),
                actionTitle: CheinCopy(zh: "查看结果", en: "Check result"),
                busy: flow.phase == .checking,
                inset: false,
                action: { checkResult() }
            )
            .transition(L09EventOpsMotion.appear)
        case .idle, .sending, .done:
            EmptyView()
        }
    }

    private func submitButton(title: CheinCopy, busy: CheinCopy) -> some View {
        Group {
            if submitting || flow.busy {
                HStack(spacing: CheinSpace.side) {
                    ProgressView()
                        .tint(CheinColor.primaryText)
                    Text(busy.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(CheinColor.primaryText)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Capsule())
                .opacity(0.72)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text(busy.text(lang)))
            } else {
                CheinButton(title.text(lang)) { submit() }
            }
        }
        .animation(CheinMotion.glass, value: submitting)
        .animation(CheinMotion.glass, value: flow.busy)
    }

    // MARK: - Phone action sheet (`B.phoneSheet`)

    private func phoneActions(_ person: Person) -> [(CheinCopy, () -> Void)] {
        [
            (CheinCopy(zh: "呼叫 \(person.phone.zh)", en: "Call \(person.phone.en)"), {
                phone = nil
                office.report(CheinCopy(zh: "正在拨号…", en: "Dialing…"), .success)
            }),
            (CheinCopy(zh: "复制号码", en: "Copy number"), {
                OfficePasteboard.copy(person.phone.zh)
                phone = nil
                office.report(CheinCopy(zh: "号码已复制", en: "Number copied"), .success)
            })
        ]
    }

    private var cancelConfirm: OfficeDialog {
        OfficeDialog(
            title: CheinCopy(zh: "确认取消本场？", en: "Cancel this session?"),
            message: CheinCopy(zh: "会下架本场、处理退款并终止候补。已核销的部分不退。", en: "This unpublishes the session, processes refunds and ends the waitlist. Redeemed portions aren't refunded."),
            confirm: CheinCopy(zh: "取消本场", en: "Cancel this session"),
            destructive: true,
            cancelTitle: CheinCopy(zh: "再想想", en: "Not now"),
            onConfirm: {
                askCancelConfirm = false
                confirmCancel()
            }
        )
    }

    // MARK: - Editor

    private var editor: some View {
        let topic = editedTopic ?? currentTopic
        let editingNow = mode == "editing"
        return VStack(alignment: .leading, spacing: 0) {
            if withActivity {
                VStack(alignment: .leading, spacing: 0) {
                    if let sessionDate {
                        OfficeText(copy: CheinCopy(zh: sessionDate, en: sessionDate), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                            .padding(.horizontal, CheinSpace.side)
                    }
                    if sessionHasRow { sessionBlock }
                    rosterBlock
                }
                .transition(L09EventOpsMotion.appear)
            }
            OfficeSection(CheinCopy(zh: "日期清单", en: "Date list"))
            seriesCard(editingNow: editingNow)
            OfficeSection(editingNow ? CheinCopy(zh: "编辑未来场次", en: "Edit future sessions") : CheinCopy(zh: "重复方式", en: "Repeat pattern"))
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if mode == "topics-error" {
                    OfficeInlineError(
                        title: CheinCopy(zh: "可开场主题加载失败", en: "Couldn't load themes available to open"),
                        detail: CheinCopy(zh: "网络异常，请重试", en: "Network error. Please try again"),
                        actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                        action: { retry(to: "hub") }
                    )
                    .transition(L09EventOpsMotion.appear)
                }
                if editingNow {
                    L09EventOpsEditBanner { exitEditing() }
                        .transition(L09EventOpsMotion.appear)
                }
                if formWriteClosed && !noThemeToCreate {
                    OfficeBanner(copy: closedCopy, symbol: "lock", tint: CheinColor.textSecondary)
                        .transition(L09EventOpsMotion.appear)
                }
            }
            .padding(.bottom, mode == "topics-error" || editingNow || formWriteClosed ? CheinSpace.side : 0)
            if formWriteClosed && !noThemeToCreate {
                // Nothing can be sent: no form to fill in, only the line above.
                EmptyView()
            } else if noThemeToCreate {
                // Series stay editable above; only the create form gives way to 发布主题.
                OfficeStatus(
                    symbol: "calendar",
                    title: CheinCopy(zh: "暂无可开场的主题", en: "No themes ready to open"),
                    actionTitle: CheinCopy(zh: "发布主题", en: "Publish theme"),
                    action: { clubPush(office, page: "publish-topic", leaving: $leaving) }
                )
                .transition(L09EventOpsMotion.appear)
            } else {
                formFields(topic: topic, editingNow: editingNow)
            }
        }
    }

    private func seriesCard(editingNow: Bool) -> some View {
        OfficeCard {
            if mode == "series-error" {
                OfficeInlineError(
                    title: CheinCopy(zh: "系列列表加载失败", en: "Couldn’t load series list"),
                    detail: CheinCopy(zh: "系列列表加载失败", en: "Couldn’t load series list"),
                    actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                    inset: false,
                    action: { retry(to: "hub") }
                )
                .padding(.bottom, CheinRadius.s)
            } else {
                ForEach(series) { item in
                    seriesBlock(item, editingNow: editingNow)
                        .transition(L09EventOpsMotion.appear)
                }
            }
            // No new schedule while nothing can be sent (no button without effect).
            if !formWriteClosed {
                Divider()
                    .padding(.leading, CheinSpace.side)
                Button {
                    startNewSchedule()
                } label: {
                    HStack(spacing: CheinSpace.side) {
                        OfficeText(copy: CheinCopy(zh: "添加日期", en: "Add date"), style: .body)
                        Spacer(minLength: CheinSpace.side)
                        Image(systemName: "plus")
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .padding(.leading, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(ClubPressStyle())
            }
        }
    }

    private func seriesBlock(_ item: Series, editingNow: Bool) -> some View {
        let open = expanded == item.id
        let current = editingID == item.id && editingNow
        return VStack(alignment: .leading, spacing: 0) {
            if series.first?.id != item.id {
                Divider()
                    .padding(.leading, CheinSpace.side)
            }
            OfficeLine(
                title: item.title.text(lang),
                // A live series that does not say whether 候补 is on shows neither.
                subtitle: item.source != nil && item.source?.waitlistEnabled == nil
                    ? nil
                    : (item.waitlist ? CheinCopy(zh: "候补开启", en: "Waitlist on") : CheinCopy(zh: "候补关闭", en: "Waitlist off")).text(lang),
                value: (current ? CheinCopy(zh: "编辑中", en: "Editing") : CheinCopy(zh: "编辑未来场次", en: "Edit future sessions")).text(lang),
                valueColor: current ? CheinColor.success : CheinColor.textSecondary,
                showsChevron: true
            ) { beginEdit(item) }
            Divider()
                .padding(.leading, CheinSpace.side)
            Button {
                withAnimation(CheinMotion.push) {
                    expanded = open ? nil : item.id
                }
                if !open { loadDates(item) }
            } label: {
                HStack(spacing: CheinRadius.s) {
                    OfficeText(
                        copy: CheinCopy(zh: "全部日期", en: "All dates"),
                        style: .footnote,
                        color: CheinColor.textTertiary
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .rotationEffect(.degrees(open ? 180 : 0))
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(ClubPressStyle())
            .accessibilityLabel(Text((open ? CheinCopy(zh: "收起日期清单", en: "Collapse date list") : CheinCopy(zh: "展开日期清单", en: "Expand date list")).text(lang)))
            if open {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    ForEach(item.occurrences) { occ in
                        occurrenceRow(occ)
                    }
                    if live != nil, item.occurrences.isEmpty {
                        datesNote(loaded: item.datesLoaded)
                    }
                }
                .padding(.leading, CheinSpace.side + CheinRadius.s)
                .padding(.trailing, CheinSpace.side)
                .padding(.bottom, CheinRadius.s)
                .transition(L09EventOpsMotion.appear)
            }
        }
        .clipped()
    }

    /// The dates are being read, or the series has none.
    @ViewBuilder private func datesNote(loaded: Bool) -> some View {
        if loaded {
            OfficeText(copy: CheinCopy(zh: "暂无场次", en: "No sessions yet"), style: .footnote, color: CheinColor.textTertiary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
    }

    /// A live date opens its session. The session already open, a date without an activity and the prototype's rows
    /// open nothing: plain rows.
    @ViewBuilder private func occurrenceRow(_ occ: Occurrence) -> some View {
        if let clubID, let target = L09EventOpsSession.target(activityID: occ.activityID, open: openSession) {
            Button {
                guard !leaving else { return }
                let query: String = L09EventOpsSession.query(clubID: clubID, activityID: target, when: occ.when.text(lang))
                clubPush(office, page: CheinLink.to("club-event-ops") + query, leaving: $leaving)
            } label: {
                occurrenceLabel(occ, opens: true)
            }
            .buttonStyle(ClubPressStyle())
        } else {
            occurrenceLabel(occ, opens: false)
                .accessibilityElement(children: .combine)
        }
    }

    private func occurrenceLabel(_ occ: Occurrence, opens: Bool) -> some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                OfficeText(copy: occ.when, style: .body, weight: .medium)
                OfficeText(copy: occ.meta, style: .caption, color: CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(occ.badge.text(lang))
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(occ.tone)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinRadius.xs)
                .padding(.vertical, CheinRadius.xs / 2)
                .background(occ.tone.opacity(0.16), in: Capsule())
            if opens {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
    }

    private var offersCancel: Bool {
        live == nil || (writes.canCancel && !writes.cancelPending && cancelFlow.offersCancel)
    }

    /// 本场管理 holds only the cancel and its result; without either (a US leader) there is no section.
    private var sessionHasRow: Bool {
        offersCancel || ["cancelled", "cancel-readback", "cancel-failed"].contains(mode)
    }

    private var sessionBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            OfficeSection(CheinCopy(zh: "本场管理", en: "Session management"))
            OfficeCard {
                // No 主持小费 row: a feature that is closed has no entry (owner, 12-23).
                if mode == "cancelled" {
                    OfficeLine(
                        title: CheinCopy(zh: "本场已取消", en: "This session canceled").text(lang),
                        subtitle: cancelledSubtitle.text(lang),
                        value: CheinCopy(zh: "已取消", en: "Canceled").text(lang),
                        // Cancelled is closed, not an error: grey.
                        valueColor: CheinColor.textTertiary
                    )
                    .transition(L09EventOpsMotion.appear)
                } else if mode == "cancel-readback" {
                    OfficeInlineError(
                        title: live != nil
                            ? CheinCopy(zh: "结果待确认", en: "Pending confirmation")
                            : CheinCopy(zh: "本场取消未完成", en: "This session's cancellation not completed"),
                        detail: live != nil
                            ? cancelFailure
                            : CheinCopy(zh: "取消状态刷新失败，请重试", en: "Couldn't refresh the cancel status. Try again."),
                        actionTitle: CheinCopy(zh: "刷新", en: "Refresh"),
                        inset: false
                    ) {
                        if live != nil {
                            liveRun += 1
                        } else {
                            withAnimation(CheinMotion.push) { mode = "cancelled" }
                        }
                    }
                    .padding(CheinSpace.side)
                } else if mode == "cancel-failed" {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        OfficeInlineError(
                            title: CheinCopy(zh: "本场取消未完成", en: "This session's cancellation not completed"),
                            detail: cancelFailure ?? CheinCopy(zh: "取消失败，请稍后重试", en: "Couldn't cancel. Try again shortly."),
                            inset: false
                        )
                        // Prototype only: live never sends a second cancel (结果待确认 instead).
                        if live == nil {
                            OfficeDangerButton(title: CheinCopy(zh: "重试取消本场", en: "Retry canceling this session").text(lang)) { openCancel() }
                        }
                    }
                    .padding(CheinSpace.side)
                } else if offersCancel {
                    OfficeLine(title: CheinCopy(zh: "取消本场", en: "Cancel this session").text(lang), showsChevron: true, titleColor: CheinColor.destructive) {
                        openCancel()
                    }
                }
            }
        }
    }

    private var rosterBlock: some View {
        let list = roster[tab] ?? []
        let total = (roster["registered"]?.count ?? 0) + (roster["arrived"]?.count ?? 0) + (roster["noShow"]?.count ?? 0)
        return VStack(alignment: .leading, spacing: 0) {
            OfficeSection(mode == "roster-error"
                ? CheinCopy(zh: "本场名册", en: "This session's roster")
                : rosterHeading(total)
            ) {
                Button { clubPush(office, page: L09EventOpsLink.customers(clubID: live == nil ? nil : clubID), leaving: $leaving) } label: {
                    HStack(spacing: CheinRadius.xs / 4) {
                        OfficeText(copy: CheinCopy(zh: "全部客户", en: "All customers"), style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(maxWidth: typeSize > .large ? nil : 80, minHeight: CheinHit.minimum, alignment: .trailing)
                    .contentShape(Rectangle())
                }
                .buttonStyle(ClubPressStyle())
                .padding(.vertical, typeSize.isAccessibilitySize ? 0 : -10)
            }
            // `.seg.cyt-segmented`: the four roster buckets as one equal-width segmented track (not a chip row).
            CheinPaperSegmented(
                rosterTabs.map { (item: (String, CheinCopy)) -> String in
                    let n: Int = roster[item.0]?.count ?? 0
                    return n > 0 ? "\(item.1.text(lang)) \(n)" : item.1.text(lang)
                },
                selected: rosterTabs.firstIndex(where: { $0.0 == tab }) ?? 0,
                select: { index in
                    guard rosterTabs.indices.contains(index) else { return }
                    withAnimation(CheinMotion.push) { tab = rosterTabs[index].0 }
                }
            )
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.s)
            Group {
                if mode == "roster-error" {
                    OfficeInlineError(
                        title: CheinCopy(zh: "名册加载失败", en: "Couldn't load roster"),
                        detail: CheinCopy(zh: "网络异常，请重试", en: "Network error. Please try again"),
                        actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                        action: { retry(to: "normal") }
                    )
                } else if list.isEmpty {
                    OfficeCard {
                        OfficeText(copy: CheinCopy(zh: "暂无成员", en: "No members"), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                            .frame(maxWidth: .infinity)
                            .padding(CheinSpace.titleToContent)
                    }
                    .transition(L09EventOpsMotion.appear)
                } else {
                    OfficeCard {
                        ForEach(Array(list.enumerated()), id: \.element.id) { index, person in
                            memberRow(person, first: index == 0)
                                .transition(L09EventOpsMotion.row)
                        }
                    }
                    .id(tab)
                    .transition(L09EventOpsMotion.appear)
                }
            }
            if let correction = correctionCaption, mode != "roster-error" {
                correctionNote(correction)
            }
        }
    }

    /// `.clubs-b-note` under the roster: 可更正至 <end> and an ⓘ that opens the 48-hour rule (A alert, 知道了).
    private func correctionNote(_ correction: L09EventOpsCorrection) -> some View {
        HStack(alignment: .center, spacing: CheinRadius.xs / 2) {
            OfficeText(
                copy: CheinCopy(zh: "可更正至 \(correction.until.zh)", en: "Correctable until \(correction.until.en)"),
                style: .footnote,
                color: CheinColor.textTertiary
            )
            Button { correctionInfo = true } label: {
                Image(systemName: "info.circle")
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ClubPressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "签到更正规则", en: "Check-in correction rule").text(lang)))
        }
        .padding(.leading, CheinSpace.side + CheinSpace.side)
        .padding(.trailing, CheinSpace.side)
        .padding(.vertical, -CheinRadius.s)
        .padding(.top, CheinRadius.xs)
        .cheinAlert(
            CheinCopy(zh: "签到更正", en: "Check-in corrections").text(lang),
            message: CheinCopy(
                zh: "活动开始至结束后 48 小时内可更正。本场：\(correction.window.zh)",
                en: "Corrections are allowed from the start until 48 hours after the end. This session: \(correction.window.en)"
            ).text(lang),
            isPresented: $correctionInfo,
            actions: [],
            cancel: CheinCopy(zh: "知道了", en: "Got it").text(lang)
        )
    }

    private func memberRow(_ person: Person, first: Bool) -> some View {
        let arrivedTab = tab == "arrived"
        let locked = mode == "cancelled"
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(spacing: person.phone.zh.isEmpty ? CheinRadius.s : 7))
        return layout {
            // B.mark uses the original first character even when the full name is localized.
            OfficeMark(name: person.name.zh, diameter: 38)
                .padding(.trailing, person.phone.zh.isEmpty || typeSize.isAccessibilitySize ? 0 : 5)
            // HTML `.tx` → 客户详情 of this member (in the club the roster was read for).
            Button {
                clubPush(office, page: L09EventOpsLink.customer(memberID: person.id, clubID: live == nil ? nil : clubID), leaving: $leaving)
            } label: {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    OfficeText(copy: person.name, style: .subhead, weight: .medium)
                    OfficeText(
                        copy: tab == "waitlist" ? (person.wait ?? CheinCopy(zh: "", en: "")) : (person.phone.zh.isEmpty ? CheinCopy(zh: "未留号码", en: "No number") : person.phone),
                        style: .caption,
                        color: CheinColor.textSecondary
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(ClubPressStyle())
            .accessibilityHint(Text(CheinCopy(zh: "查看客户", en: "View customer").text(lang)))
            // Live numbers are masked and nothing dials them: no call action there.
            if !person.phone.zh.isEmpty && live == nil {
                OfficeCallButton(label: CheinCopy(zh: "拨打 \(person.name.zh) 的电话", en: "Call \(person.name.en)")) {
                    phone = person
                }
            }
            if tab != "waitlist" && (live == nil || writes.mark) {
                if markingID == person.id {
                    L09EventOpsBusyPill(prominent: !arrivedTab)
                        .transition(.opacity)
                } else {
                    OfficeMiniButton(
                        title: (arrivedTab ? CheinCopy(zh: "更正未到", en: "Mark no-show") : CheinCopy(zh: "标记到场", en: "Mark as arrived")).text(lang),
                        prominent: !arrivedTab,
                        enabled: !locked && markingID == nil && (live == nil || (correctionOpen && person.version != nil))
                    ) { beginMark(person) }
                    .layoutPriority(1)
                    .opacity(locked ? 0.4 : 1)
                    .transition(.opacity)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 7)
        .overlay(alignment: .top) {
            if !first {
                Divider()
                    .padding(.leading, 64)
            }
        }
        .animation(CheinMotion.glass, value: markingID)
    }

    // MARK: - Form

    private func formFields(topic: TopicChoice, editingNow: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            topicFields(topic: topic, editingNow: editingNow)
            scheduleFields
            Group {
                OfficeFieldLabel(
                    title: CheinCopy(zh: "集合时刻", en: "Meetup time"),
                    required: true,
                    hint: CheinCopy(zh: "集合前 24 小时停止退款", en: "Refunds stop 24 hours before meetup")
                )
                .padding(.horizontal, CheinSpace.side)
                Button {
                    let parts = time.split(separator: ":")
                    draftHour = parts.first.map(String.init) ?? "19"
                    draftMinute = parts.last.map(String.init) ?? "30"
                    sheet = .time
                } label: { pickerLabel(time) }
                    .buttonStyle(ClubPressStyle())
                if !editingNow {
                    OfficeFieldLabel(title: CheinCopy(zh: "默认负责人", en: "Default lead"))
                        .padding(.horizontal, CheinSpace.side)
                    Button { sheet = .lead } label: { pickerLabel((leads.indices.contains(lead) ? leads[lead] : Self.ownerLead).text(lang)) }
                        .buttonStyle(ClubPressStyle())
                }
            }
            if !editingNow {
                capacityFields(topic: topic)
                    .transition(L09EventOpsMotion.appear)
            } else if let source = editingSource {
                editingFacts(source)
                    .transition(L09EventOpsMotion.appear)
            }
        }
    }

    /// Editing a live series whose theme is no longer in the list: its own theme name, locked.
    private var editedTopic: TopicChoice? {
        guard let source = editingSource, !topics.contains(where: { (choice: TopicChoice) -> Bool in choice.id == source.topicID }) else { return nil }
        let name: CheinCopy = topicName(source.topicName, topicID: source.topicID)
        return TopicChoice(id: source.topicID, name: name, range: CheinCopy(zh: "日期未定", en: "Dates TBD"),
                           source: CheinCopy(zh: "自有", en: "Own"), facts: CheinCopy(zh: "", en: ""), tickets: 1, pay: nil)
    }

    /// Live: the club has series but no theme that can be scheduled, so the create form gives way to 发布主题.
    private var noThemeToCreate: Bool {
        live != nil && liveLoaded && topics.isEmpty && mode != "editing"
    }

    /// The series being edited, as read (live).
    private var editingSource: L09EventSeries? {
        guard mode == "editing", let editingID else { return nil }
        return series.first(where: { (item: Series) -> Bool in item.id == editingID })?.source
    }

    /// Editing: what update-future can't change, read only.
    private func editingFacts(_ source: L09EventSeries) -> some View {
        let leadName: CheinCopy = {
            guard let id = source.leadMemberID, let index = leadIDs.firstIndex(of: id), leads.indices.contains(index) else {
                return Self.ownerLead
            }
            return leads[index]
        }()
        let capacityText: CheinCopy = source.capacity.map { (n: Int) -> CheinCopy in CheinCopy(zh: "\(n)", en: "\(n)") }
            ?? CheinCopy(zh: "沿用票种", en: "Reuse ticket types")
        let waitText: CheinCopy = source.waitlistEnabled == true ? CheinCopy(zh: "开启", en: "On") : CheinCopy(zh: "关闭", en: "Off")
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            OfficeSection(CheinCopy(zh: "容量与候补", en: "Capacity & waitlist"))
                .padding(.bottom, -CheinSpace.side)
            OfficeCard {
                OfficeLine(title: CheinCopy(zh: "默认负责人", en: "Default lead").text(lang), value: leadName.text(lang))
                Divider()
                    .padding(.leading, CheinSpace.side)
                OfficeLine(title: CheinCopy(zh: "容量", en: "Capacity").text(lang), value: capacityText.text(lang))
                Divider()
                    .padding(.leading, CheinSpace.side)
                OfficeLine(title: CheinCopy(zh: "满员后开启候补", en: "Waitlist opens when full").text(lang), value: waitText.text(lang))
                if source.waitlistEnabled == true, let minutes = source.offerMinutes {
                    Divider()
                        .padding(.leading, CheinSpace.side)
                    OfficeLine(title: CheinCopy(zh: "候补认领时长", en: "Waitlist claim time").text(lang),
                               value: CheinCopy(zh: "\(minutes) 分钟", en: "\(minutes) min").text(lang))
                }
            }
            .opacity(0.7)
        }
    }

    @ViewBuilder
    private func topicFields(topic: TopicChoice, editingNow: Bool) -> some View {
        OfficeFieldLabel(title: CheinCopy(zh: "主题", en: "Theme"), required: true)
            .padding(.horizontal, CheinSpace.side)
        if editingNow {
            HStack(spacing: CheinSpace.side) {
                OfficeText(copy: topic.name, style: .body)
                    .frame(maxWidth: .infinity, alignment: .leading)
                OfficeText(copy: CheinCopy(zh: "已锁定", en: "Locked"), style: .caption, color: CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.fieldHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            .opacity(0.7)
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .combine)
        } else {
            Button { sheet = .topic } label: { pickerLabel(topic.label.text(lang)) }
                .buttonStyle(ClubPressStyle())
        }
        OfficeText(copy: topic.facts, style: .caption, color: CheinColor.textTertiary)
            .padding(.horizontal, CheinSpace.side)
        if let pay = topic.pay {
            OfficeText(copy: pay, style: .caption, color: CheinColor.warning)
                .padding(.horizontal, CheinSpace.side)
                .transition(L09EventOpsMotion.appear)
        }
    }

    @ViewBuilder
    private var scheduleFields: some View {
        OfficeFieldLabel(title: CheinCopy(zh: "重复方式", en: "Repeat pattern"), required: true)
            .padding(.horizontal, CheinSpace.side)
        recurSegment
        if showsZoneRow {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                OfficeFieldLabel(title: CheinCopy(zh: "时区", en: "Time zone"), required: true)
                    .padding(.horizontal, CheinSpace.side)
                if mode == "editing" {
                    // update-future keeps the series' own zone.
                    pickerLabel(seriesZoneCopy.text(lang))
                        .opacity(0.7)
                        .accessibilityElement(children: .combine)
                } else {
                    Button { sheet = .zone } label: { pickerLabel(zoneCopy(zoneInput).text(lang)) }
                        .buttonStyle(ClubPressStyle())
                }
            }
            .transition(L09EventOpsMotion.appear)
        }
        if recur != .custom {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                OfficeFieldLabel(title: CheinCopy(zh: "首次日期", en: "First date"), required: true)
                    .padding(.horizontal, CheinSpace.side)
                Button {
                    pickIndex = -1
                    draftDate = startDate
                    sheet = .date
                } label: {
                    pickerLabel(startDate)
                }
                .buttonStyle(ClubPressStyle())
            }
            .transition(L09EventOpsMotion.appear)
        }
        if recur == .weekly {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                OfficeFieldLabel(title: CheinCopy(zh: "场次数", en: "Session count"), required: true)
                    .padding(.horizontal, CheinSpace.side)
                HStack(spacing: CheinRadius.s) {
                    TextField(CheinCopy(zh: "1–64", en: "1–64").text(lang), text: $count)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l09EventOpsNumeric()
                        .focused($numberFocus, equals: L09NumberSlot.count)
                        .frame(minHeight: CheinSpace.fieldHeight)
                        .padding(.horizontal, CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                        .accessibilityLabel(Text(CheinCopy(zh: "场次数", en: "Session count").text(lang)))
                    L09EventOpsStepper(
                        canDecrease: (Int(count) ?? 0) != 1,
                        canIncrease: (Int(count) ?? 0) < Self.dateLimit
                    ) { stepCount($0) }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .transition(L09EventOpsMotion.appear)
        }
        if recur == .custom {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                OfficeFieldLabel(title: CheinCopy(zh: "日期清单", en: "Date list"), required: true)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.xs)
                ForEach(customDates) { day in
                    customDateRow(day)
                        .transition(L09EventOpsMotion.row)
                }
                Button {
                    addCustomDate()
                } label: {
                    HStack(spacing: CheinRadius.xs / 2) {
                        Image(systemName: "plus")
                            .font(.chein(.footnote, weight: .semibold))
                        Text(CheinCopy(zh: "添加日期", en: "Add date").text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(OfficePressStyle())
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs)
            }
            .transition(L09EventOpsMotion.appear)
        }
    }

    private func customDateRow(_ day: L09EventOpsDay) -> some View {
        let removable = customDates.count > 1
        return HStack(spacing: CheinRadius.s) {
            Button {
                pickIndex = customDates.firstIndex(where: { $0.id == day.id }) ?? 0
                draftDate = day.value
                sheet = .date
            } label: {
                pickerField(day.value)
            }
            .buttonStyle(ClubPressStyle())
            Button {
                removeDate(day)
            } label: {
                Text(CheinCopy(zh: "移除", en: "Remove").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.destructive)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
                    .opacity(removable ? 1 : 0.4)
            }
            .buttonStyle(OfficePressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "移除 \(day.value)", en: "Remove \(day.value)").text(lang)))
            .accessibilityHint(removable ? Text(verbatim: "") : Text(CheinCopy(zh: "至少保留 1 个日期", en: "Keep at least 1 date").text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func capacityFields(topic: TopicChoice) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            OfficeSection(CheinCopy(zh: "容量与候补", en: "Capacity & waitlist"))
                .padding(.bottom, -CheinSpace.side)
            if topic.tickets <= 1 {
                OfficeFieldLabel(title: CheinCopy(zh: "容量（可选）", en: "Capacity (optional)"))
                    .padding(.horizontal, CheinSpace.side)
                    .transition(L09EventOpsMotion.appear)
                numberField(
                    placeholder: CheinCopy(zh: "沿用票种", en: "Reuse ticket types"),
                    text: $capacity,
                    label: CheinCopy(zh: "容量", en: "Capacity"),
                    slot: .capacity
                )
                .transition(L09EventOpsMotion.appear)
            }
            OfficeCard {
                HStack(spacing: CheinSpace.side) {
                    OfficeText(copy: CheinCopy(zh: "满员后开启候补", en: "Waitlist opens when full"), style: .body, weight: .medium)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Toggle("", isOn: Binding(
                        get: { waitlist },
                        set: { new in withAnimation(CheinMotion.push) { waitlist = new } }
                    ))
                    .labelsHidden()
                    .toggleStyle(CheinToggleStyle())
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .accessibilityLabel(Text(CheinCopy(zh: "满员后开启候补", en: "Waitlist opens when full").text(lang)))
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
            }
            .padding(.top, CheinRadius.xs)
            if waitlist {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    OfficeFieldLabel(title: CheinCopy(zh: "候补认领时长", en: "Waitlist claim time"), required: true, hint: offerHint)
                        .padding(.horizontal, CheinSpace.side)
                    numberField(
                        placeholder: CheinCopy(zh: "5 分钟 – 1 天", en: "5 min – 1 day"),
                        text: $offer,
                        label: CheinCopy(zh: "候补认领时长（分钟）", en: "Waitlist claim time (minutes)"),
                        slot: .offer
                    )
                }
                .transition(L09EventOpsMotion.appear)
            }
        }
    }

    private func numberField(placeholder: CheinCopy, text: Binding<String>, label: CheinCopy, slot: L09NumberSlot) -> some View {
        TextField(placeholder.text(lang), text: text)
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .l09EventOpsNumeric()
            .focused($numberFocus, equals: slot)
            .frame(minHeight: CheinSpace.fieldHeight)
            .padding(.horizontal, CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            .padding(.horizontal, CheinSpace.side)
            .accessibilityLabel(Text(label.text(lang)))
    }

    /// `.seg` with its sliding white thumb (`left/width .34s var(--spring)`).
    private var recurSegment: some View {
        HStack(spacing: 0) {
            ForEach(Recur.allCases, id: \.rawValue) { item in
                let on = recur == item
                Button {
                    guard !on else { return }
                    withAnimation(CheinMotion.push) { recur = item }
                } label: {
                    Text(item.copy.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinRadius.xs / 2)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background {
                            if on {
                                Capsule()
                                    .fill(CheinColor.primaryFill)
                                    .matchedGeometryEffect(id: "recur-thumb", in: recurThumb)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(L09EventOpsDimPress())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(CheinRadius.xs / 2)
        .background(CheinColor.surface, in: Capsule())
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: recur)
    }

    private func choiceRow(title: String, subtitle: String? = nil, selected: Bool, action: @escaping () -> Void) -> some View {
        let mark = selected ? CheinCopy(zh: "已选", en: "Selected") : CheinCopy(zh: "选择", en: "Select")
        return Button(action: action) {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    Text(title)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(mark.text(lang))
                    .font(.chein(.footnote, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? CheinColor.textPrimary : CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinRadius.s)
            .frame(minHeight: CheinSpace.rowHeight)
            .background(selected ? CheinColor.secondaryFill.opacity(0.5) : CheinColor.ground.opacity(0), in: CheinRadius.continuous(CheinRadius.s))
            .contentShape(Rectangle())
        }
        .buttonStyle(ClubPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func pickerField(_ text: String) -> some View {
        HStack(spacing: CheinSpace.side) {
            Text(text)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.down")
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textTertiary)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.fieldHeight)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
        .contentShape(Rectangle())
    }

    private func pickerLabel(_ text: String) -> some View {
        pickerField(text)
            .padding(.horizontal, CheinSpace.side)
    }

    // MARK: - Copy helpers

    /// 本机时区 · <zone> or 北京时间.
    private func zoneCopy(_ input: L09EventOpsZone.Input) -> CheinCopy {
        switch input {
        case .china:
            return CheinCopy(zh: "北京时间", en: "China time")
        case .phone:
            let zh: String = phoneZone.localizedName(for: .generic, locale: Locale(identifier: "zh_CN")) ?? phoneZone.identifier
            let en: String = phoneZone.localizedName(for: .generic, locale: Locale(identifier: "en_US")) ?? phoneZone.identifier
            return CheinCopy(zh: "本机时区 · \(zh)", en: "This phone · \(en)")
        }
    }

    /// The edited series' zone, by name.
    private var seriesZoneCopy: CheinCopy {
        guard let editingZone, let zone = TimeZone(identifier: editingZone) else { return CheinCopy(zh: "—", en: "—") }
        if zone.identifier == L09EventOpsZone.china.identifier { return CheinCopy(zh: "北京时间", en: "China time") }
        let zh: String = zone.localizedName(for: .generic, locale: Locale(identifier: "zh_CN")) ?? zone.identifier
        let en: String = zone.localizedName(for: .generic, locale: Locale(identifier: "en_US")) ?? zone.identifier
        return CheinCopy(zh: zh, en: en)
    }

    private var offerHint: CheinCopy {
        let n = Int(offer) ?? 0
        guard n > 0 else { return CheinCopy(zh: "", en: "") }
        if n % 60 == 0 {
            let hours = n / 60
            return CheinCopy(zh: "\(hours) 小时", en: "\(hours) h")
        }
        return CheinCopy(zh: "\(n) 分钟", en: "\(n) min")
    }

    private var formMissing: CheinCopy? {
        if recur == .weekly {
            let n = Int(count) ?? 0
            if !(n >= 1 && n <= 64) {
                return CheinCopy(zh: "每周场次数需为 1–64", en: "Sessions per week must be 1-64")
            }
        }
        if !capacity.isEmpty {
            let n = Int(capacity) ?? 0
            if !(n >= 1 && n <= 10000) {
                return CheinCopy(zh: "容量需为 1–10000", en: "Capacity must be 1–10000")
            }
        }
        if waitlist {
            let n = Int(offer) ?? 0
            if !(n >= 5 && n <= 1440) {
                return CheinCopy(zh: "候补窗口需为 5–1440 分钟", en: "Waitlist window must be 5–1440 minutes")
            }
        }
        return nil
    }

    private func rosterHeading(_ total: Int) -> CheinCopy {
        CheinCopy(zh: "本场名册 · \(total) 人", en: "This session's roster · \(total) \(total == 1 ? "person" : "people")")
    }

    private func markToast(_ name: CheinCopy, arrived: Bool) -> CheinCopy {
        if arrived {
            return CheinCopy(zh: "已标记 \(name.zh) 到场", en: "Marked \(name.en) as arrived")
        }
        return CheinCopy(zh: "已更正 \(name.zh) 为未到", en: "Corrected \(name.en) to no-show")
    }

    private func sessionWhen(_ iso: String, _ clock: String) -> CheinCopy {
        let parts = iso.split(separator: "-")
        guard parts.count == 3, let month = Int(parts[1]), let day = Int(parts[2]), (1...12).contains(month) else {
            return CheinCopy(zh: "\(iso) \(clock)", en: "\(iso) \(clock)")
        }
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return CheinCopy(zh: "\(parts[1])月\(parts[2])日 \(clock)", en: "\(months[month - 1]) \(day) \(clock)")
    }

    // MARK: - Live

    /// Pull to refresh for the whole life of a live page (never switched by a mode, which would rebuild the page).
    @MainActor private var refreshAction: (@MainActor () async -> Void)? {
        guard live != nil else { return nil }
        return {
            // An open edit or a running write is never re-read by a pull: a new version under typed fields would let
            // 保存 overwrite another host's change without 内容已更新，请重新确认.
            guard !holdsPull else { return }
            await loadLive(pulled: true)
        }
    }

    private var holdsPull: Bool { mode == "editing" || flow.busy || flow.awaitsCheck || cancelFlow.busy }

    /// `pulled`: a read started by a pull. Its answer is dropped when an edit or a write began in the meantime.
    @MainActor private func loadLive(pulled: Bool = false) async {
        guard let live, let office09 else { return }
        guard office09.l09SignedIn else {
            mode = "signed-out"
            return
        }
        if !liveLoaded { mode = "loading" }
        let club: CheinLoad<Int> = await L09ClubResolve.clubID(params, live: office09)
        guard !Task.isCancelled, !(pulled && holdsPull) else { return }
        let clubID: Int
        switch club {
        case .loading:
            return
        case .empty:
            mode = "missing-param"
            return
        case .failed(let message):
            if L09RefreshKeep.keepsPage(message, shown: liveLoaded) {
                office.report(L09RefreshKeep.failed, .error)
                return
            }
            mode = L09ClubResolve.state(for: message)
            return
        case .loaded(let id):
            clubID = id
        }
        self.clubID = clubID
        let activityID: Int? = L09Params.int(params, "activityId")
        let result: CheinLoad<L09EventOpsHub> = await live.l09EventOpsHub(clubID: clubID, activityID: activityID)
        guard !Task.isCancelled, !(pulled && holdsPull) else { return }
        switch result {
        case .loading:
            return
        case .empty:
            mode = "error"
        case .failed(let message):
            if L09RefreshKeep.keepsPage(message, shown: liveLoaded) {
                office.report(L09RefreshKeep.failed, .error)
                return
            }
            mode = L09ClubResolve.state(for: message)
        case .loaded(let hub):
            applyLive(hub, withSession: activityID != nil)
        }
    }

    @MainActor private func applyLive(_ hub: L09EventOpsHub, withSession: Bool) {
        let liveTopics: [TopicChoice] = (hub.topics ?? []).map { (topic: L09EventTopic) -> TopicChoice in Self.topicChoice(topic) }
        let liveSeries: [Series] = (hub.series ?? []).map { (row: L09EventSeries) -> Series in
            let name: CheinCopy = topicName(row.topicName, topicID: row.topicID)
            let recurrence: CheinCopy = Recur(rawValue: row.recurrence)?.copy ?? CheinCopy(zh: row.recurrence, en: row.recurrence)
            return Series(
                id: String(row.id),
                title: CheinCopy(zh: "\(name.zh) · \(recurrence.zh)", en: "\(name.en) · \(recurrence.en)"),
                from: CheinCopy(zh: "", en: ""),
                waitlist: row.waitlistEnabled == true,
                occurrences: [],
                topicID: row.topicID,
                recurrence: row.recurrence,
                source: row
            )
        }
        let liveLeads: [CheinCopy] = [Self.ownerLead] + hub.leads.map { (person: L09EventLead) -> CheinCopy in
            L09EventOpsLink.person(person.name)
        }
        let liveLeadIDs: [Int?] = [nil] + hub.leads.map { (person: L09EventLead) -> Int? in person.id }
        let chosenLead: Int? = leadIDs.indices.contains(lead) ? leadIDs[lead] : nil
        var liveRoster: [String: [Person]] = ["registered": [], "waitlist": [], "arrived": [], "noShow": []]
        if let roster = hub.roster {
            for (key, people) in roster.buckets {
                liveRoster[key] = people.map { (person: L09RosterPerson) -> Person in
                    let phone: String = person.phone ?? ""
                    return Person(
                        id: person.id,
                        name: L09EventOpsLink.person(person.name),
                        phone: CheinCopy(zh: phone, en: phone),
                        wait: person.waitState.map { (state: String) -> CheinCopy in Self.waitCopy(state) },
                        version: person.correctionVersion
                    )
                }
            }
            if let window = L09EventOpsLink.correction(start: roster.correctionStart, end: roster.correctionEnd) {
                liveCorrection = window
            } else {
                liveCorrection = nil
            }
        } else {
            liveCorrection = nil
        }
        liveCancelReason = hub.cancelReason
        correctionOpen = hub.roster?.correctionOpen == true
        writes = hub.writes
        zoneSwitch = hub.zoneSwitch
        // A cancel that was sent and not seen done is settled only by the session's own status.
        if hub.cancelled, !cancelFlow.offersCancel, !cancelFlow.busy {
            cancelFlow = L09EventOpsSubmit()
            cancelFailure = nil
        }
        // An edit re-read after a conflict stays open on the same series with its new version.
        let keepEditing: String? = mode == "editing" ? editingID : nil
        let reopen: String? = expanded
        // The theme is kept by its id: a read in another order never moves the form to another theme.
        let chosenTopic: Int? = topics.indices.contains(topicIndex) ? topics[topicIndex].id : nil
        let untouched: Bool = formStart == nil || formStart == formStamp
        var nextTopic: Int = L09RefreshKeep.topicIndex(
            of: chosenTopic,
            in: liveTopics.map { (choice: TopicChoice) -> Int in choice.id },
            untouched: untouched
        ) ?? -1
        // A link that names a theme (`topicId`) opens the form on it, once, before the form is touched.
        if formStart == nil, let linked = L09EventOpsLink.topicIndex(
            L09Params.int(params, "topicId"), in: liveTopics.map { (choice: TopicChoice) -> Int in choice.id }
        ) {
            nextTopic = linked
        }
        let leadGone: Bool = L09RefreshKeep.leadLeft(chosen: chosenLead, in: liveLeadIDs) && !untouched
        withAnimation(CheinMotion.push) {
            topics = liveTopics
            topicIndex = nextTopic
            series = liveSeries
            roster = liveRoster
            leads = liveLeads
            leadIDs = liveLeadIDs
            lead = liveLeadIDs.firstIndex(of: chosenLead) ?? 0
            expanded = nil
            liveLoaded = true
            let next: String = liveMode(hub, withSession: withSession)
            restMode = withSession && (hub.canCheckin || hub.canManage) ? next : "hub"
            if let keepEditing, next == restMode, liveSeries.contains(where: { (item: Series) -> Bool in item.id == keepEditing }) {
                editingID = keepEditing
                mode = "editing"
            } else {
                editingID = nil
                mode = next
            }
        }
        if leadGone {
            // The chosen 负责人 left the club's list on a touched form: the owner stands in, and the host is told.
            office.report(CheinCopy(zh: "原负责人已不在成员名单中，已改为主理人，请确认", en: "The chosen lead is no longer a member. The club host leads now; please check"), .warning)
        }
        if formStart == nil { formStart = formStamp }
        // Back from a session, or read again: an open 日期清单 stays open and is read again.
        if let reopen, let item = liveSeries.first(where: { (entry: Series) -> Bool in entry.id == reopen }) {
            withAnimation(CheinMotion.push) { expanded = reopen }
            loadDates(item)
        }
    }

    /// The page state for a live hub, in the old hub's order: a whole-page empty only when both reads answered empty.
    private func liveMode(_ hub: L09EventOpsHub, withSession: Bool) -> String {
        let sessionShown: Bool = withSession && (hub.canCheckin || hub.canManage)
        if sessionShown {
            if hub.cancelled { return "cancelled" }
            if L09EventOpsSubmit.cancelPendingShown(cancelled: hub.cancelled, lockHeld: hub.writes.cancelPending,
                                                    sentHere: !cancelFlow.offersCancel) { return "cancel-readback" }
            if hub.canCheckin && hub.rosterFailed { return "roster-error" }
            return "normal"
        }
        if !hub.canManage { return "no-permission" }
        if hub.topics == nil { return "topics-error" }
        if hub.series == nil { return "series-error" }
        // No theme and no series: the page's own empty state (发布主题). Series without a theme stay editable.
        if hub.topics?.isEmpty == true && hub.series?.isEmpty == true { return "empty" }
        return "hub"
    }

    /// The old roster's waitlist labels (`ClubRosterWaitlistLabel`); server codes are never shown.
    private static func waitCopy(_ state: String) -> CheinCopy {
        switch state {
        case "WAITING": return CheinCopy(zh: "候补排队中", en: "On the waitlist")
        case "OFFERED": return CheinCopy(zh: "名额已发放，待支付", en: "Spot offered, awaiting payment")
        case "CLAIMED": return CheinCopy(zh: "已生成报名订单", en: "Registration order created")
        default: return CheinCopy(zh: "候补中", en: "Waitlisted")
        }
    }

    private func topicName(_ name: String?, topicID: Int) -> CheinCopy {
        if let name { return CheinCopy(zh: name, en: name) }
        return CheinCopy(zh: "未命名主题", en: "Untitled theme")
    }

    private static func topicChoice(_ topic: L09EventTopic) -> TopicChoice {
        let name: CheinCopy = topic.name.map { (text: String) -> CheinCopy in CheinCopy(zh: text, en: text) }
            ?? CheinCopy(zh: "未命名主题", en: "Untitled theme")
        let range: CheinCopy = CheinCopy(zh: topic.rangeZh ?? "日期未定", en: topic.rangeEn ?? "Dates TBD")
        let source: CheinCopy = topic.ownClub ? CheinCopy(zh: "自有", en: "Own") : CheinCopy(zh: "合作", en: "Collaboration")
        var zhParts: [String] = []
        var enParts: [String] = []
        // No CNY price for a US leader.
        if let price = topic.priceText, CheinRoutePrice.market() != "US" {
            zhParts.append("票价 ¥\(price)")
            enParts.append("Ticket price ¥\(price)")
        } else if topic.free {
            zhParts.append("免费")
            enParts.append("Free")
        }
        if let point = topic.meetingPoint {
            zhParts.append("集合点 \(point)")
            enParts.append("Meet-up point \(point)")
        }
        // Our own words for the server's notice (the HTML's line).
        let pay: CheinCopy? = topic.paymentNotice.isEmpty
            ? nil
            : CheinCopy(zh: "这个主题暂不能在线收款，玩家无法在线报名付费场次", en: "This theme can't take online payments yet, so players can't sign up for paid sessions online")
        return TopicChoice(
            id: topic.id,
            name: name,
            range: range,
            source: source,
            facts: CheinCopy(zh: zhParts.joined(separator: " · "), en: enParts.joined(separator: " · ")),
            tickets: topic.sessionTicketCount,
            pay: pay
        )
    }

    // MARK: - Actions

    private func reload() {
        if live != nil {
            liveRun += 1
            return
        }
        withAnimation(CheinMotion.push) { mode = "normal" }
    }

    private func retry(to next: String) {
        if live != nil {
            liveRun += 1
            return
        }
        withAnimation(CheinMotion.push) { mode = next }
    }

    /// Live: a write this build may not send.
    private func reportLiveWriteClosed() {
        office.report(CheinCopy(zh: "暂不可用", en: "Not available"), .warning)
    }

    /// The correction-window caption: the roster's own window when live (hidden when the server sent none).
    private var correctionCaption: L09EventOpsCorrection? {
        if liveLoaded || live != nil || office09 != nil { return liveCorrection }
        #if DEBUG
        return L09EventOpsCorrection(
            until: CheinCopy(zh: "12月15日 22:30", en: "Dec 15 22:30"),
            window: CheinCopy(zh: "12月13日 19:30 – 12月15日 22:30", en: "Dec 13 19:30 – Dec 15 22:30")
        )
        #else
        return nil
        #endif
    }

    private var cancelledSubtitle: CheinCopy {
        #if DEBUG
        if !liveLoaded, live == nil, office09 == nil {
            return CheinCopy(zh: "原因：讲解员临时生病\n退款任务已受理；通知已进入队列", en: "Reason: Guide suddenly ill\nRefunds accepted; notices queued")
        }
        #endif
        guard let reason = liveCancelReason else { return CheinCopy(zh: "本场已取消", en: "This session canceled") }
        return CheinCopy(zh: "原因：\(reason)", en: "Reason: \(reason)")
    }

    private func beginEdit(_ item: Series) {
        if let topicID = item.topicID {
            guard !flow.busy else { return }
            if editingID != item.id { flow.reset() }
            let pool: [String] = dates
            withAnimation(CheinMotion.push) {
                editingID = item.id
                topicIndex = topics.firstIndex(where: { (choice: TopicChoice) -> Bool in choice.id == topicID }) ?? topicIndex
                let next: Recur
                switch item.recurrence {
                case "ONCE": next = .once
                case "CUSTOM_DATES": next = .custom
                default: next = .weekly
                }
                recur = next
                // update-future moves dates from tomorrow on.
                if pool.count > 1, startDate <= pool[0] { startDate = pool[1] }
                if let offerMinutes = item.source?.offerMinutes { offer = String(offerMinutes) }
                editingZone = nil
                mode = "editing"
            }
            loadSeriesZone(item)
            return
        }
        withAnimation(CheinMotion.push) {
            editingID = item.id
            topicIndex = item.id == "s2" ? 1 : 0
            recur = item.id == "s2" ? .custom : .weekly
            mode = "editing"
        }
        office.report(CheinCopy(zh: "已载入系列，修改只影响明天及之后的场次", en: "Series loaded; edits only affect tomorrow's and later sessions"), .success)
    }

    private func exitEditing() {
        flow.reset()
        withAnimation(CheinMotion.push) {
            mode = restMode
            editingID = nil
        }
    }

    private func startNewSchedule() {
        guard !formWriteClosed else { return }
        let pool = dates
        flow.reset()
        withAnimation(CheinMotion.push) {
            recur = .custom
            if pool.count > 1 { customDates = [L09EventOpsDay(pool[1])] }
            if mode == "editing" {
                mode = restMode
                editingID = nil
            }
            undo = nil
        }
        office.report(CheinCopy(zh: "已开始新的排期", en: "New schedule started"), .success)
    }

    private func beginMark(_ person: Person) {
        guard mode != "cancelled" else {
            office.report(CheinCopy(zh: "本场已取消，不能再标记到场或更正", en: "This session is canceled, so check-ins can't be marked or corrected"), .warning)
            return
        }
        guard markingID == nil else { return }
        if live != nil {
            sendMark(person)
            return
        }
        markingID = person.id
    }

    /// Live 到场 / 未到场 inside the server's correction window.
    private func sendMark(_ person: Person) {
        guard let live, let clubID, let activityID = L09Params.int(params, "activityId") else { return }
        guard writes.mark else {
            reportLiveWriteClosed()
            return
        }
        guard correctionOpen, let version = person.version else { return }
        // One mark at a time (`markingID`); each member's mark is its own request.
        markFlow = L09EventOpsSubmit()
        guard let requestID = markFlow.begin() else { return }
        let arrived: Bool = tab != "arrived"
        let from: String = tab
        markingID = person.id
        Task { @MainActor in
            let result: L09EventOpsWriteResult = await live.l09EventOpsSend(
                .mark(activityID: activityID, memberID: person.id, arrived: arrived, expectedVersion: version),
                clubID: clubID,
                requestID: requestID
            )
            markFlow.finish(result)
            withAnimation(CheinMotion.push) {
                if case .done = result, tab == from { applyMark(person.id) }
                markingID = nil
            }
            switch result {
            case .done:
                break
            case .notConfirmed:
                // 查看结果 for a mark is the roster read again; a clear answer frees the member for another mark.
                let write: L09EventOpsWrite = .mark(activityID: activityID, memberID: person.id, arrived: arrived, expectedVersion: version)
                let answer: L09EventOpsCheck = await live.l09EventOpsCheck(write, clubID: clubID, requestID: requestID)
                if case .current(true) = answer {
                    office.report(CheinCopy(zh: "内容已更新，请重新确认", en: "Updated elsewhere. Check again"), .warning)
                } else {
                    office.report(resultCopy(result), .warning)
                }
            default:
                office.report(resultCopy(result), .warning)
            }
            // The roster is read again: it shows what the server holds.
            liveRun += 1
        }
    }

    private func applyMark(_ id: Int) {
        let from = tab
        let to = from == "arrived" ? "noShow" : "arrived"
        guard var source = roster[from], let index = source.firstIndex(where: { $0.id == id }) else { return }
        let moved = source.remove(at: index)
        roster[from] = source
        var dest = roster[to] ?? []
        dest.insert(moved, at: 0)
        roster[to] = dest
        office.report(markToast(moved.name, arrived: to == "arrived"), .success)
    }

    private func stepCount(_ delta: Int) -> Bool {
        let current = Int(count) ?? 0
        let next = min(Self.dateLimit, max(1, current + delta))
        guard next != current else {
            office.report(
                delta < 0
                    ? CheinCopy(zh: "场次数最少 1 场", en: "At least 1 session")
                    : CheinCopy(zh: "场次数最多 64 场", en: "Up to 64 sessions"),
                .warning
            )
            return false
        }
        count = String(next)
        return true
    }

    private func addCustomDate() {
        if customDates.count >= Self.dateLimit {
            office.report(CheinCopy(zh: "最多 64 个日期", en: "Up to 64 dates"), .warning)
            return
        }
        let pool = dates
        let next = pool[min(pool.count - 1, customDates.count * 7)]
        withAnimation(CheinMotion.push) {
            customDates.append(L09EventOpsDay(next))
        }
    }

    private func removeDate(_ day: L09EventOpsDay) {
        guard customDates.count > 1 else {
            office.report(CheinCopy(zh: "至少保留 1 个日期", en: "Keep at least 1 date"), .warning)
            return
        }
        guard let index = customDates.firstIndex(where: { $0.id == day.id }) else { return }
        withAnimation(CheinMotion.push) {
            customDates.remove(at: index)
            undo = L09EventOpsUndo(
                message: CheinCopy(zh: "已移除 \(day.value)", en: "Removed \(day.value)"),
                index: index,
                day: day
            )
        }
        removals += 1
    }

    private func restore(_ item: L09EventOpsUndo) {
        guard undo?.id == item.id else { return }
        withAnimation(CheinMotion.push) {
            if customDates.count < Self.dateLimit, !customDates.contains(where: { $0.id == item.day.id }) {
                customDates.insert(item.day, at: min(item.index, customDates.count))
            }
            undo = nil
        }
        office.report(CheinCopy(zh: "已恢复 \(item.day.value)", en: "Restored \(item.day.value)"), .success)
    }

    private func submit() {
        if live != nil {
            sendSeries()
            return
        }
        if let missing = formMissing {
            office.report(missing, .warning)
            return
        }
        withAnimation(CheinMotion.push) { undo = nil }
        submitting = true
    }

    /// The fields the visible form sends, in the server's China time unless the server reads a zone.
    private func seriesBody(topicID: Int, editing: L09EventSeries?, seriesZone: String?) -> L09EventSeriesBody? {
        L09EventOpsBody.series(
            topicID: topicID,
            recurrence: recur.rawValue,
            startDate: startDate,
            time: time,
            count: count,
            customDates: customDates.map(\.value),
            capacity: editing.map { (row: L09EventSeries) -> String in row.capacity.map { (n: Int) -> String in String(n) } ?? "" } ?? capacity,
            leadMemberID: editing.map { (row: L09EventSeries) -> Int? in row.leadMemberID } ?? (leadIDs.indices.contains(lead) ? leadIDs[lead] : nil),
            waitlist: editing.map { (row: L09EventSeries) -> Bool in row.waitlistEnabled == true } ?? waitlist,
            offer: editing.map { (row: L09EventSeries) -> String in row.offerMinutes.map { (n: Int) -> String in String(n) } ?? offer } ?? offer,
            zoneName: L09EventOpsZone.sentZone(zoneSwitch: zoneSwitch, input: zoneInput, phone: phoneZone,
                                               editing: editing != nil, seriesZone: seriesZone)
        )
    }

    /// Editing with the switch on: the series' zone from `series/detail`, for the read-only row.
    private func loadSeriesZone(_ item: Series) {
        guard let live, let clubID, let source = item.source, zoneSwitch else { return }
        let id: String = item.id
        Task { @MainActor in
            let result: CheinLoad<String> = await live.l09EventOpsSeriesZone(clubID: clubID, topicID: source.topicID, seriesID: source.id)
            guard editingID == id, case .loaded(let zone) = result else { return }
            editingZone = zone
        }
    }

    /// Live create / update-future: one send at a time; the typed values stay whatever the answer.
    private func sendSeries() {
        guard let live, let clubID else { return }
        if flow.awaitsCheck {
            office.report(CheinCopy(zh: "未确认", en: "Not confirmed"), .warning)
            return
        }
        guard !flow.busy else { return }
        let editing: L09EventSeries? = editingSource
        if mode == "editing" && editing == nil { return }
        guard formWriteClosed == false else {
            reportLiveWriteClosed()
            return
        }
        guard topics.indices.contains(topicIndex) || editing != nil else {
            office.report(topics.isEmpty
                ? CheinCopy(zh: "暂无可开场的主题", en: "No themes ready to open")
                : CheinCopy(zh: "请选择主题", en: "Choose a theme"), .warning)
            return
        }
        if let missing = formMissing ?? liveMissing(editing: editing) {
            office.report(missing, .warning)
            return
        }
        let topicID: Int = editing?.topicID ?? currentTopic.id
        guard seriesBody(topicID: topicID, editing: editing, seriesZone: nil) != nil else {
            office.report(CheinCopy(zh: "日期或时间无效", en: "That date or time doesn't exist"), .warning)
            return
        }
        if let editing, editing.version == nil || editing.leadMemberID == nil {
            office.report(CheinCopy(zh: "内容已更新，请重新确认", en: "Updated elsewhere. Check again"), .warning)
            liveRun += 1
            return
        }
        guard let requestID = flow.begin() else { return }
        pendingTopicID = topicID
        pendingEdit = editing
        withAnimation(CheinMotion.push) { undo = nil }
        let readsZone: Bool = editing != nil && zoneSwitch
        Task { @MainActor in
            // update-future with the switch on sends the zone `series/detail` holds now, never the phone's.
            var seriesZone: String? = nil
            if readsZone, let editing {
                switch await live.l09EventOpsSeriesZone(clubID: clubID, topicID: editing.topicID, seriesID: editing.id) {
                case .loaded(let zone): seriesZone = zone
                case .empty: seriesZone = nil
                case .loading, .failed:
                    withAnimation(CheinMotion.push) { flow.finish(.network) }
                    return
                }
                editingZone = seriesZone
            }
            guard let body = seriesBody(topicID: topicID, editing: editing, seriesZone: seriesZone) else {
                withAnimation(CheinMotion.push) { flow.finish(.refused(message: "")) }
                return
            }
            let write: L09EventOpsWrite
            if let editing, let version = editing.version {
                write = .update(seriesID: editing.id, expectedVersion: version, body: body)
            } else {
                write = .create(body)
            }
            pendingWrite = write
            let result: L09EventOpsWriteResult = await live.l09EventOpsSend(write, clubID: clubID, requestID: requestID)
            withAnimation(CheinMotion.push) { flow.finish(result) }
            switch result {
            case .done:
                finishLiveSeries(edited: editing != nil)
            case .conflict:
                // The series is read again; the form stays on it with its new version.
                liveRun += 1
            case .signedOut, .refused, .network, .unavailable, .notConfirmed, .pending:
                break
            }
        }
    }

    private func finishLiveSeries(edited: Bool) {
        office.report(
            edited ? CheinCopy(zh: "未来场次已更新", en: "Upcoming sessions updated") : CheinCopy(zh: "系列场次已创建", en: "Series session created"),
            .success
        )
        flow.settle()
        if edited {
            withAnimation(CheinMotion.push) {
                mode = restMode
                editingID = nil
            }
        }
        formStart = formStamp
        // The list is read again: the new event is in it.
        liveRun += 1
    }

    /// 查看结果: reads the answer, never sends the write again.
    private func checkResult() {
        guard let live, let clubID, let write = pendingWrite, flow.beginCheck() else { return }
        let requestID: String = flow.requestID
        Task { @MainActor in
            let answer: L09EventOpsCheck = await live.l09EventOpsCheck(write, clubID: clubID, requestID: requestID)
            switch answer {
            case .created(let id):
                withAnimation(CheinMotion.push) { flow.finishCheck(created: true, id: id) }
                finishLiveSeries(edited: false)
            case .absent:
                // Not created: the form may send again, with the same request.
                withAnimation(CheinMotion.push) { flow.checkFoundNothing() }
                office.report(CheinCopy(zh: "未创建，可重新提交", en: "Not created. You can submit again"), .warning)
            case .current(let changed):
                if changed {
                    // The edit applied, or someone else changed the series: read it again.
                    withAnimation(CheinMotion.push) {
                        flow.finishCheck(created: false, id: nil)
                        flow.finish(.conflict)
                    }
                    liveRun += 1
                } else {
                    withAnimation(CheinMotion.push) { flow.checkFoundNothing() }
                    office.report(CheinCopy(zh: "未更新，可重新提交", en: "Not updated. You can submit again"), .warning)
                }
            case .earlierCreated:
                // The lock held an older request for this theme: it is created, this form was never sent. The form
                // keeps what was typed and goes out with a new requestId.
                withAnimation(CheinMotion.push) {
                    flow.checkFoundNothing()
                    flow.reset()
                }
                office.report(CheinCopy(zh: "上一次提交的场次已创建", en: "Your earlier event was created"), .success)
                liveRun += 1
            case .listOnly:
                // Nothing about the old request beyond the normal line; the list is read again and shown, the form
                // keeps what was typed and the next create is a new request.
                withAnimation(CheinMotion.push) {
                    flow.checkFoundNothing()
                    flow.reset()
                }
                office.report(CheinCopy(zh: "未更新，可重新提交", en: "Not updated. You can submit again"), .warning)
                liveRun += 1
            case .exists:
                // The first request arrived: show its series, never create another.
                withAnimation(CheinMotion.push) { flow.finishCheck(created: true, id: nil) }
                flow.settle()
                office.report(CheinCopy(zh: "该系列已创建", en: "This series was already created"), .success)
                liveRun += 1
            case .unknown:
                withAnimation(CheinMotion.push) { flow.finishCheck(created: false, id: nil) }
                office.report(CheinCopy(zh: "结果待确认", en: "Pending confirmation"), .warning)
            }
        }
    }

    /// Live checks the old page made before sending: the server's horizon, tomorrow on for an edit, a moment ahead.
    private func liveMissing(editing: L09EventSeries?) -> CheinCopy? {
        if recur == .weekly, (Int(count) ?? 0) > Self.weeklyLimit {
            return CheinCopy(
                zh: "首次日期起 90 天内最多可排 \(Self.weeklyLimit) 期",
                en: "Up to \(Self.weeklyLimit) sessions within 90 days of the first date"
            )
        }
        let first: String = recur == .custom ? (customDates.map(\.value).sorted().first ?? startDate) : startDate
        guard let moment = L09EventOpsZone.instant(date: first, time: time, zone: inputZone) else {
            return CheinCopy(zh: "日期或时间无效", en: "That date or time doesn't exist")
        }
        if editing != nil {
            if first <= L09EventOpsZone.today(in: inputZone, now: Date()) {
                return CheinCopy(zh: "只能修改明天及以后的场次", en: "Only sessions from tomorrow on can be changed")
            }
        } else if moment <= Date() {
            return CheinCopy(zh: "集合时刻已过", en: "That time has passed")
        }
        return nil
    }

    /// The answer of a write as one line (marks and cancel).
    private func resultCopy(_ result: L09EventOpsWriteResult) -> CheinCopy {
        switch result {
        case .done: return CheinCopy(zh: "已完成", en: "Done")
        case .refused(let message):
            return L09Reason.words(message, else: CheinCopy(zh: "提交没有完成", en: "Not submitted"))
        case .conflict: return CheinCopy(zh: "内容已更新，请重新确认", en: "Updated elsewhere. Check again")
        case .notConfirmed: return CheinCopy(zh: "未确认", en: "Not confirmed")
        case .pending(let message):
            return L09Reason.words(message, else: CheinCopy(zh: "结果待确认", en: "Pending confirmation"))
        case .network: return CheinCopy(zh: "网络连接失败", en: "Network connection failed")
        case .signedOut: return CheinCopy(zh: "登录已失效", en: "Signed out")
        case .unavailable: return CheinCopy(zh: "暂不可用", en: "Not available")
        }
    }

    /// The first date and custom dates stay inside the zone's own range after the zone changes.
    private func keepDatesInRange() {
        let pool: [String] = dates
        guard let first = pool.first, let last = pool.last else { return }
        if startDate < first || startDate > last { startDate = first }
        for index in customDates.indices where customDates[index].value < first || customDates[index].value > last {
            customDates[index].value = first
        }
    }

    /// Live 日期清单: read once when first opened; times in the session's own zone when the server names one.
    private func loadDates(_ item: Series) {
        guard let live, let clubID, let source = item.source, !item.datesLoaded else { return }
        let phone: TimeZone = phoneZone
        Task { @MainActor in
            let result: CheinLoad<[L09EventOccurrence]> = await live.l09EventOpsOccurrences(
                clubID: clubID, topicID: source.topicID, seriesID: source.id
            )
            let rows: [L09EventOccurrence]
            switch result {
            case .loaded(let list): rows = list
            case .empty: rows = []
            case .loading: return
            case .failed:
                // Never an open list with nothing in it and no word.
                withAnimation(CheinMotion.push) { if expanded == item.id { expanded = nil } }
                office.report(CheinCopy(zh: "日期加载失败，请重试", en: "Couldn't load the dates. Try again"), .error)
                return
            }
            let mapped: [Occurrence] = rows.map { (row: L09EventOccurrence) -> Occurrence in Self.occurrence(row, phone: phone) }
            guard let index = series.firstIndex(where: { (entry: Series) -> Bool in entry.id == item.id }) else { return }
            withAnimation(CheinMotion.push) {
                series[index].occurrences = mapped
                series[index].datesLoaded = true
            }
        }
    }

    private static func occurrence(_ row: L09EventOccurrence, phone: TimeZone) -> Occurrence {
        let when: CheinCopy
        if let at = row.at {
            let zone: TimeZone = L09EventOpsZone.displayZone(sessionZone: row.timeZoneID, phone: phone)
            let text = L09EventOpsZone.sessionText(at, zone: zone, phone: phone)
            when = CheinCopy(zh: text.zh, en: text.en)
        } else {
            // No readable moment: our own words, never the server's raw text or a dash.
            when = CheinCopy(zh: "时间待定", en: "Time TBD")
        }
        var zh: [String] = []
        var en: [String] = []
        if row.cancelled, let refunded = row.refundedCount, refunded > 0 {
            zh.append("已退款 \(refunded) 单")
            en.append("\(refunded) \(refunded == 1 ? "order" : "orders") refunded")
        } else if let signups = row.signupCount {
            zh.append("\(signups) 人已报名")
            en.append("\(signups) signed up")
        }
        if !row.cancelled && row.editable == false {
            zh.append("不可编辑")
            en.append("Can't edit")
        }
        let badge: CheinCopy
        let tone: Color
        if row.cancelled {
            badge = CheinCopy(zh: "本场已取消", en: "This session canceled")
            tone = CheinColor.textSecondary
        } else if row.editable == true {
            badge = CheinCopy(zh: "可编辑", en: "Editable")
            tone = CheinColor.success
        } else {
            badge = CheinCopy(zh: "已锁定", en: "Locked")
            tone = CheinColor.textSecondary
        }
        return Occurrence(
            id: "\(row.id)-\(row.activityID ?? 0)",
            when: when,
            meta: CheinCopy(zh: zh.joined(separator: " · "), en: en.joined(separator: " · ")),
            badge: badge,
            tone: tone,
            activityID: row.activityID
        )
    }

    private func finishSubmit() {
        if mode == "editing" {
            withAnimation(CheinMotion.push) {
                mode = "hub"
                editingID = nil
                submitting = false
            }
            office.report(CheinCopy(zh: "未来场次已更新", en: "Upcoming sessions updated"), .success)
            return
        }
        let topic = currentTopic
        let created = Series(
            id: "s\(series.count + 1)-\(UUID().uuidString)",
            title: CheinCopy(zh: "\(topic.name.zh) · \(recur.copy.zh)", en: "\(topic.name.en) · \(recur.copy.en)"),
            from: CheinCopy(zh: startDate, en: startDate),
            waitlist: waitlist,
            occurrences: [
                Occurrence(
                    id: UUID().uuidString,
                    when: sessionWhen(startDate, time),
                    meta: CheinCopy(zh: "0 人已报名", en: "0 signed up"),
                    badge: CheinCopy(zh: "可编辑", en: "Editable"),
                    tone: CheinColor.success
                )
            ]
        )
        withAnimation(CheinMotion.push) {
            series.insert(created, at: 0)
            submitting = false
        }
        office.report(CheinCopy(zh: "系列场次已创建", en: "Series session created"), .success)
    }

    // MARK: - Sheets

    @ViewBuilder
    private func sheetBody(_ item: ActiveSheet) -> some View {
        switch item {
        case .topic:
            OfficeSheet(title: CheinCopy(zh: "主题", en: "Theme"), fitsContent: true, onClose: { sheet = nil }) {
                ForEach(Array(topics.enumerated()), id: \.offset) { index, topic in
                    choiceRow(title: topic.label.text(lang), subtitle: topic.facts.text(lang), selected: index == topicIndex) {
                        withAnimation(CheinMotion.push) { topicIndex = index }
                        sheet = nil
                    }
                }
            }
        case .lead:
            OfficeSheet(title: CheinCopy(zh: "默认负责人", en: "Default lead"), fitsContent: true, onClose: { sheet = nil }) {
                ForEach(Array(leads.enumerated()), id: \.offset) { index, item in
                    choiceRow(title: item.text(lang), selected: index == lead) {
                        lead = index
                        sheet = nil
                    }
                }
            }
        case .date:
            OfficeSheet(title: CheinCopy(zh: "选择日期", en: "Choose a date"), fitsContent: true, onClose: { sheet = nil }) {
                L09EventOpsWheel(label: CheinCopy(zh: "选择日期", en: "Choose a date"), items: dates, selection: $draftDate)
                CheinButton(CheinCopy(zh: "确定", en: "OK").text(lang)) {
                    if pickIndex < 0 {
                        startDate = draftDate
                    } else if customDates.indices.contains(pickIndex) {
                        customDates[pickIndex].value = draftDate
                    }
                    sheet = nil
                }
            }
        case .zone:
            OfficeSheet(title: CheinCopy(zh: "时区", en: "Time zone"), fitsContent: true, onClose: { sheet = nil }) {
                ForEach(L09EventOpsZone.choices(phone: phoneZone, now: Date()), id: \.rawValue) { (choice: L09EventOpsZone.Input) in
                    choiceRow(title: zoneCopy(choice).text(lang), selected: choice == zoneInput) {
                        zoneInput = choice
                        sheet = nil
                    }
                }
            }
        case .time:
            OfficeSheet(title: CheinCopy(zh: "集合时刻", en: "Meetup time"), fitsContent: true, onClose: { sheet = nil }) {
                HStack(alignment: .center, spacing: CheinRadius.xs / 2) {
                    L09EventOpsWheel(label: CheinCopy(zh: "时", en: "Hour"), items: (0..<24).map { String(format: "%02d", $0) }, selection: $draftHour)
                    L09EventOpsWheel(label: CheinCopy(zh: "分", en: "Minute"), items: stride(from: 0, through: 55, by: 5).map { String(format: "%02d", $0) }, selection: $draftMinute)
                }
                CheinButton(CheinCopy(zh: "确定", en: "OK").text(lang)) {
                    time = "\(draftHour):\(draftMinute)"
                    sheet = nil
                }
            }
        }
    }

    /// The prototype's cancel sheet holds a textarea, so it is the kit D sheet with its actions in the dock.
    private var cancelSheet: some View {
        let missing = CheinCopy(zh: "取消原因 2–255 字必填", en: "Cancellation reason required, 2–255 characters")
        return OfficeTallSheet(title: CheinCopy(zh: "取消本场活动", en: "Cancel this session")) {
            VStack(alignment: .trailing, spacing: CheinRadius.xs) {
                TextField(CheinCopy(zh: "请输入取消原因（至少 2 个字）", en: "Enter a reason (at least 2 characters)").text(lang), text: $cancelReason, axis: .vertical)
                    .lineLimit(3...8)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta + CheinSpace.titleToContent, alignment: .topLeading)
                    .padding(CheinRadius.s)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                    .accessibilityLabel(Text(CheinCopy(zh: "取消原因", en: "Cancellation reason").text(lang)))
                Text(verbatim: "\(cancelReason.count)/\(Self.reasonLimit)")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            if cancelNote && !cancelReady {
                OfficeText(copy: missing, style: .footnote, color: CheinColor.destructive)
                    .transition(L09EventOpsMotion.appear)
            }
        } dock: {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                OfficeDangerButton(title: CheinCopy(zh: "确认取消", en: "Confirm cancellation").text(lang)) {
                    guard cancelReady else {
                        cancelNote = true
                        office.report(missing, .warning)
                        return
                    }
                    askCancelConfirm = true
                }
                    .opacity(cancelReady ? 1 : 0.5)
            }
        }
        .animation(CheinMotion.push, value: cancelNote)
        .animation(CheinMotion.glass, value: cancelReady)
    }

    private var cancelReady: Bool {
        cancelReason.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2
    }

    private func openCancel() {
        if live != nil {
            guard writes.canCancel else {
                reportLiveWriteClosed()
                return
            }
            guard cancelFlow.offersCancel, !writes.cancelPending else { return }
            // A retry keeps the reason typed before.
            cancelNote = false
            cancelOpen = true
            return
        }
        cancelReason = ""
        cancelNote = false
        cancelOpen = true
    }

    private func confirmCancel() {
        guard cancelReady else { return }
        cancelOpen = false
        if live != nil {
            sendCancel()
            return
        }
        office.report(CheinCopy(zh: "正在提交取消…", en: "Submitting cancellation…"), .light)
        cancelling = true
    }

    /// Live `event-ops/cancel` (refunds the session's orders).
    private func sendCancel() {
        guard let live, let clubID, let activityID = L09Params.int(params, "activityId") else { return }
        guard writes.canCancel else {
            reportLiveWriteClosed()
            return
        }
        let reason: String = cancelReason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cancelFlow.offersCancel, let requestID = cancelFlow.begin() else { return }
        office.report(CheinCopy(zh: "正在提交取消…", en: "Submitting cancellation…"), .light)
        Task { @MainActor in
            let result: L09EventOpsWriteResult = await live.l09EventOpsSend(
                .cancel(activityID: activityID, reason: reason), clubID: clubID, requestID: requestID
            )
            cancelFlow.finish(result)
            switch result {
            case .done:
                cancelFailure = nil
                liveCancelReason = reason
                cancelReason = ""
                withAnimation(CheinMotion.push) { mode = "cancelled" }
                liveRun += 1
            default:
                if L09EventOpsSubmit.cancelStillOffered(after: result) {
                    // Nothing left this phone (no lock): say why and keep 取消本场 with the typed reason.
                    cancelFlow = L09EventOpsSubmit()
                    cancelReason = reason
                    if result == .signedOut { signingIn = true }
                    office.report(resultCopy(result), .warning)
                } else {
                    // Sent and held: the first cancel may still be carried out. No second cancel; 结果待确认 and 刷新.
                    cancelFailure = nil
                    withAnimation(CheinMotion.push) { mode = "cancel-readback" }
                }
            }
        }
    }
}

#Preview("club-event-ops") {
    OfficeStateGallery(states: ["normal", "hub", "editing", "cancelled", "cancel-failed", "roster-error", "series-error", "topics-error", "empty", "loading", "error", "offline", "no-permission", "missing-param", "cancel-readback"]) {
        EventOpsScreen(state: $0)
    }
}
