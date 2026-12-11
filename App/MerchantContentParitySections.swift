import SwiftUI

// pq-merchant 12-10 (group A): the structure of the mini-program `pages/topic/merchantinfo/merchantinfo` that the
// native project workspace (`MerchantContentDocumentView(.project)`) was missing. Host view = MP
// `components/project-host`, join view = MP `components/project-join`. Everything here renders data the app already
// reads (`api/project/home`, `api/project/players`, `api/registration/merchant/info`) and opens existing native
// routes. Writes the native app has no reviewed route for (invite clubs, tier / shop invites, broadcast send,
// circle-role save, self-supply withdraw, ledger, scan, editor) stay gated: disabled rows or the explainer card.

// MARK: - Workspace state

/// Every MP merchantinfo action the native page can trigger. The last four have no native route yet (gated).
enum MerchantInfoAction: Hashable {
    case club, merchant, customer, more, qr, finance, circle
    case scan, addStations, ledger, support
}

struct MerchantInfoNotice: Equatable {
    let title: String
    let message: String
}

/// One per `MerchantContentDocumentView`: which MP drawer is open, the bottom-bar rules toggle, and the join view's
/// registration detail (MP `loadDetail` = `api/registration/merchant/info`, the existing `.registration(id:)` read).
@MainActor final class MerchantInfoWorkspace: ObservableObject {
    @Published var club = false
    @Published var merchant = false
    @Published var customers = false
    @Published var more = false
    @Published var qr = false
    @Published var profit = false
    @Published var circle = false
    @Published var rulesOpen = false
    @Published var notice: MerchantInfoNotice?
    /// pq-last (MP merchantinfo.js:2024-2029 switchStation): the registration the join view shows when the merchant
    /// runs several stations on the topic; nil = the `project/home` registration (the first station).
    @Published var activeStationID: Int?
    @Published private(set) var joinDetail: MerchantContentValue?
    @Published private(set) var joinDetailFailed = false
    private var joinDetailKey: String?
    /// An action picked inside a drawer; it opens once that drawer has gone (one presentation at a time).
    private var queued: MerchantInfoAction?

    func open(_ action: MerchantInfoAction) {
        switch action {
        case .club: club = true
        case .merchant: merchant = true
        case .customer: customers = true
        case .more: more = true
        case .qr: qr = true
        case .finance: profit = true
        case .circle: circle = true
        case .scan, .addStations, .ledger, .support:
            notice = MerchantInfoNotice(title: "pqm.merchantinfo.gated.title", message: "pqm.merchantinfo.gated.message")
        }
    }

    /// MP quick-action cell: a gated cell explains why (MP `app.tips(disabledReason)`), the rest open their drawer.
    func tap(_ item: MerchantInfoQuickAction) {
        if let reason = item.disabledReason {
            notice = MerchantInfoNotice(title: "pqm.merchantinfo.gate.title", message: reason)
        } else {
            open(item.action)
        }
    }

    /// Closes every drawer and opens `action` after the drawer's dismissal (`flushQueued`).
    func queue(_ action: MerchantInfoAction) {
        queued = action
        club = false; merchant = false; more = false; qr = false; profit = false; circle = false
    }

    func flushQueued() {
        guard let action = queued else { return }
        queued = nil
        open(action)
    }

    /// Pull to refresh: read the registration detail again even when it already loaded.
    func reloadJoinDetail(service: any MerchantContentServing, registrationID: Int) async {
        joinDetailKey = nil
        await loadJoinDetail(service: service, registrationID: registrationID)
    }

    func loadJoinDetail(service: any MerchantContentServing, registrationID: Int) async {
        let key = service.scope.uuidString + ":" + String(registrationID)
        guard joinDetailKey != key || joinDetailFailed else { return }
        joinDetailKey = key
        joinDetailFailed = false
        joinDetail = nil
        do {
            let snapshot = try await service.load(.registration(id: registrationID))
            guard joinDetailKey == key else { return }
            if Task.isCancelled { joinDetailKey = nil; return }
            guard snapshot.scope == service.scope else { joinDetailFailed = true; return }
            joinDetail = snapshot.value
        } catch {
            guard joinDetailKey == key else { return }
            if Task.isCancelled { joinDetailKey = nil } else { joinDetailFailed = true }
        }
    }
}

// MARK: - Facts (MP merchantinfo.js / project-host / utils/project-progress.js, render-only)

struct MerchantInfoQuickAction: Identifiable {
    let id: String
    let title: LocalizedStringKey
    let systemImage: String
    let action: MerchantInfoAction
    /// Catalog key of the MP `disabledReason`; nil when the cell works.
    let disabledReason: String?
}

struct MerchantInfoTimelineSub: Identifiable {
    let id: String
    let text: Text
    let ok: Bool
    let action: MerchantInfoAction?
    let actionTitle: LocalizedStringKey?
}

struct MerchantInfoTimelineItem: Identifiable {
    enum Mark { case done, now, wait, bad }
    let id: String
    let title: LocalizedStringKey
    let mark: Mark
    var status: LocalizedStringKey? = nil
    var lock: LocalizedStringKey? = nil
    var time: Text? = nil
    var detail: Text? = nil
    var subs: [MerchantInfoTimelineSub] = []
}

enum MerchantInfoPrimaryAction {
    case open(MerchantInfoAction)
    case editRegistration(Int)
    case registration(Int)
    case none
}

struct MerchantInfoPrimary {
    let title: LocalizedStringKey
    let action: MerchantInfoPrimaryAction
    let enabled: Bool
}

enum MerchantInfoDates {
    static let zone = TimeZone(secondsFromGMT: 8 * 3600) ?? .current

    /// China civil day of a `yyyy-MM-dd…` wire value.
    static func day(_ raw: String?) -> Date? {
        guard let raw, raw.count >= 10 else { return nil }
        return parse(String(raw.prefix(10)), format: "yyyy-MM-dd")
    }

    /// `yyyy-MM-dd HH:mm(:ss)` / ISO stamps the registration rows carry (createTime, auditTime).
    static func stamp(_ raw: String?) -> Date? {
        guard let raw, raw.count >= 16 else { return nil }
        let normalized = raw.replacingOccurrences(of: "T", with: " ")
        return parse(String(normalized.prefix(16)), format: "yyyy-MM-dd HH:mm")
    }

    static func todayStart(_ now: Date = Date()) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.startOfDay(for: now)
    }

    static func days(from start: Date, to end: Date) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }

    private static func parse(_ text: String, format: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = zone
        formatter.dateFormat = format
        return formatter.date(from: text)
    }
}

/// Host-side facts over `api/project/home`.
struct MerchantInfoFacts {
    let value: MerchantContentValue
    var topic: MerchantContentValue { value["topic"] }
    var host: MerchantContentValue { value["host"] }
    var freeExplore: Bool { topic["productType"].integer == 2 }
    var lifecycle: Int? {
        guard let raw = topic["lifecycle"].integer, (0...7).contains(raw) else { return nil }
        return raw
    }
    /// MP `isPublishedOrdinaryCity`: a published CITY topic may legally rest at lifecycle 0.
    var publishedOrdinaryCity: Bool {
        topic["productType"].integer == 1 && topic["status"].integer == 1 && topic["userStatus"].integer == 1 && topic["lifecycle"].integer == 0
    }
    var coverURL: URL? { Self.firstImage(topic["imgUrl"]) ?? Self.firstImage(topic["imgArr"]) }
    var nodeTotal: Int { max(0, host["recruit"]["nodeTotal"].integer ?? 0) }
    var nodeFilled: Int { max(0, host["recruit"]["nodeFilled"].integer ?? 0) }
    var pendingCount: Int { max(0, host["recruit"]["pendingCount"].integer ?? 0) }
    var paidCount: Int { max(0, host["players"]["paidCount"].integer ?? 0) }
    var clubs: [MerchantContentValue] { host["clubs"].array ?? [] }
    var acceptedClubs: Int { clubs.filter { $0["status"].integer == 1 }.count }
    var kindKey: LocalizedStringKey { freeExplore ? "mp.library.kind.free" : "mp.library.kind.city" }

    static func firstImage(_ raw: MerchantContentValue) -> URL? {
        let first: String?
        if let text = raw.text { first = text.split(separator: ",").first.map(String.init) }
        else if let list = raw.array { first = list.first?.text ?? list.first?["url"].text }
        else { first = nil }
        guard let trimmed = first?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return URL(string: trimmed)
    }

    /// MP `buildQuickActions('host', …)` + `hostRecruitGate` (the workspace is always read with scope MERCHANT).
    var hostQuickActions: [MerchantInfoQuickAction] {
        let clubHost = host["ownerType"].text == "club"
        var clubGate: String?
        var merchantGate: String?
        if topic["productType"].integer == 1 {
            clubGate = "pqm.merchantinfo.gate.merchantCity"
            merchantGate = "pqm.merchantinfo.gate.merchantCity"
        } else if freeExplore, host["recruitChapterCount"].integer == 0 {
            merchantGate = "pqm.merchantinfo.gate.noRecruitChapter"
        }
        var items: [MerchantInfoQuickAction] = []
        if !clubHost {
            items.append(.init(id: "club", title: "pqm.merchantinfo.qa.club", systemImage: "person.3", action: .club, disabledReason: clubGate))
        }
        items.append(.init(id: "merchant", title: "pqm.merchantinfo.qa.merchant", systemImage: "storefront", action: .merchant, disabledReason: merchantGate))
        items.append(.init(id: "customer", title: "pqm.merchantinfo.qa.customer", systemImage: "person.crop.circle", action: .customer, disabledReason: nil))
        items.append(.init(id: "themeQr", title: "pqm.merchantinfo.qa.qr", systemImage: "qrcode", action: .qr, disabledReason: nil))
        items.append(.init(id: "more", title: "pqm.merchantinfo.qa.more", systemImage: "ellipsis", action: .more, disabledReason: nil))
        return items
    }

    /// MP `projectProgress.buildHostSteps`.
    var hostSteps: [MerchantInfoTimelineItem] {
        let stageByLifecycle: [Int: Int] = [0: 1, 7: 1, 1: 2, 2: 3, 3: 4, 4: 5, 5: 6, 6: 7]
        let stage = publishedOrdinaryCity ? 2 : (lifecycle.flatMap { stageByLifecycle[$0] } ?? 1)
        let clubs = acceptedClubs
        let filled = nodeFilled, total = nodeTotal, pending = pendingCount, paid = paidCount
        var merchantsText = freeExplore
            ? Text("pqm.merchantinfo.progress.merchantsChapters \(filled) \(total)")
            : Text("pqm.merchantinfo.progress.merchantsStops \(filled) \(total)")
        if pending > 0 { merchantsText = merchantsText + Text("pqm.merchantinfo.progress.pendingSuffix \(pending)") }
        let reviewing = lifecycle == 7
        struct Step { let key: String; let title: LocalizedStringKey; let status: LocalizedStringKey?; let lock: LocalizedStringKey?; let subs: [MerchantInfoTimelineSub] }
        let steps: [Step] = [
            Step(key: "config", title: "pqm.merchantinfo.progress.config", status: nil, lock: nil, subs: []),
            Step(key: "publish", title: "pqm.merchantinfo.progress.publish",
                 status: reviewing ? "pqm.merchantinfo.progress.publish.reviewing" : "pqm.merchantinfo.progress.publish.pending", lock: nil,
                 subs: [.init(id: "publish", text: reviewing ? Text("pqm.merchantinfo.progress.publish.subReviewing") : Text("pqm.merchantinfo.progress.publish.sub"),
                              ok: false, action: .addStations, actionTitle: "pqm.merchantinfo.progress.edit")]),
            Step(key: "recruit", title: "pqm.merchantinfo.progress.recruit", status: "pqm.merchantinfo.progress.recruit.status", lock: nil,
                 subs: [.init(id: "clubs", text: Text("pqm.merchantinfo.progress.clubs \(clubs)"), ok: clubs > 0, action: .club,
                              actionTitle: clubs > 0 ? "pqm.merchantinfo.progress.viewClubs" : "pqm.merchantinfo.progress.inviteClubs"),
                        .init(id: "merchants", text: merchantsText, ok: total > 0 && filled >= total && pending == 0, action: .merchant,
                              actionTitle: pending > 0 ? "pqm.merchantinfo.progress.handle" : "pqm.merchantinfo.progress.recruitMerchants")]),
            Step(key: "ticket", title: "pqm.merchantinfo.progress.ticket", status: "pqm.merchantinfo.progress.ticket.status", lock: nil,
                 subs: [.init(id: "ticket", text: Text("pqm.merchantinfo.progress.ticket.sub"), ok: false, action: .addStations,
                              actionTitle: "pqm.merchantinfo.progress.configure")]),
            Step(key: "sale", title: "pqm.merchantinfo.progress.sale", status: "pp7.merchantInfo.status.lifecycle3", lock: nil,
                 subs: [.init(id: "sale", text: Text("pqm.merchantinfo.progress.sold \(paid)"), ok: paid > 0, action: .customer,
                              actionTitle: "pqm.merchantinfo.progress.viewCustomers")]),
            Step(key: "verify", title: "pqm.merchantinfo.progress.verify", status: "pp7.merchantInfo.verify.pending", lock: nil,
                 subs: [.init(id: "verify", text: Text("pqm.merchantinfo.progress.verify.sub"), ok: false, action: .scan,
                              actionTitle: "pqm.merchantinfo.progress.scan")]),
            Step(key: "settle", title: "pqm.merchantinfo.progress.settle", status: "pp7.merchantInfo.status.lifecycle5", lock: "pqm.merchantinfo.progress.settle.lock",
                 subs: [.init(id: "settle", text: Text("pqm.merchantinfo.progress.settle.sub"), ok: false, action: .finance,
                              actionTitle: "pqm.merchantinfo.profit.title")]),
        ]
        let mapped = steps.enumerated().map { index, step -> MerchantInfoTimelineItem in
            let mark: MerchantInfoTimelineItem.Mark = index < stage ? .done : (index == stage ? .now : .wait)
            var item = MerchantInfoTimelineItem(id: step.key, title: step.title, mark: mark)
            if mark == .now { item.status = step.status; item.subs = step.subs }
            if mark == .wait { item.lock = step.lock }
            return item
        }
        return publishedOrdinaryCity ? Array(mapped.prefix(2)) : mapped
    }

    /// MP `projectProgress.hostPrimary`.
    var hostPrimary: MerchantInfoPrimary? {
        if publishedOrdinaryCity { return .init(title: "pqm.merchantinfo.primary.viewCustomers", action: .open(.customer), enabled: true) }
        switch lifecycle {
        case 7?: return .init(title: "pqm.merchantinfo.primary.awaitingReview", action: .none, enabled: false)
        case 0?: return .init(title: "pqm.merchantinfo.primary.continueEditing", action: .open(.addStations), enabled: true)
        case 1?: return .init(title: "pqm.merchantinfo.primary.recruit", action: .open(.merchant), enabled: true)
        case 2?: return .init(title: "pqm.merchantinfo.primary.configureTickets", action: .open(.addStations), enabled: true)
        case 3?, 4?: return .init(title: "pqm.merchantinfo.primary.verify", action: .open(.scan), enabled: true)
        case 5?, 6?: return .init(title: "pqm.merchantinfo.primary.viewSettlement", action: .open(.finance), enabled: true)
        default: return nil
        }
    }
}

/// Join-side facts: MP `processData` / `deriveState` / `derivePrimaryAction` / `buildProgress` over the registration
/// detail (falling back to the `project/home` registration projection until the detail arrives).
struct MerchantInfoJoinFacts {
    enum State: Equatable { case pending, rejected, confirmed, running, ended, cooped }
    let home: MerchantContentValue
    let detail: MerchantContentValue
    let today: Date
    /// pq-last (MP js:2105-2116): every station on this topic when there are two or more; empty otherwise.
    let stations: [MerchantInfoStation]
    /// The switched-to station, only when it is one of `stations`.
    let activeStationID: Int?

    init(home: MerchantContentValue, detail: MerchantContentValue?, activeStationID: Int? = nil, now: Date = Date()) {
        self.home = home
        let stations = MerchantInfoStation.list(home: home)
        let active = activeStationID.flatMap { id in stations.contains(where: { $0.id == id }) ? id : nil }
        self.stations = stations
        self.activeStationID = active
        // Until the switched station's detail arrives, its `join.registrations` row stands in (as the first station's
        // `join.registration` projection does).
        let projection = active.flatMap { id in home["join"]["registrations"].array?.first(where: { $0["id"].integer == id }) }
        self.detail = detail ?? projection ?? home["join"]["registration"]
        self.today = MerchantInfoDates.todayStart(now)
    }

    var registrationID: Int? {
        if let activeStationID { return activeStationID }
        guard let id = home["join"]["registration"]["id"].integer, id > 0 else { return nil }
        return id
    }
    /// pq-last (MP js:2120-2150): a chapter merchant with `join.chapterApplications` and no registration.
    var chapterApplications: [MerchantContentValue] { home["join"]["chapterApplications"].array ?? [] }
    var isChapterProject: Bool {
        (home["join"]["registration"]["id"].integer ?? 0) <= 0 && !chapterApplications.isEmpty
    }
    var coopInvite: MerchantContentValue { home["join"]["coopInvite"] }
    var coopOnly: Bool { registrationID == nil && !isChapterProject && (coopInvite["inviteId"].integer ?? 0) > 0 }
    var status: Int? { detail["status"].integer }
    var auditStatus: Int { detail["auditStatus"].integer ?? 0 }
    var startDate: Date? { MerchantInfoDates.day(detail["topicStartDate"].text ?? home["topic"]["startDate"].text) }
    var endDate: Date? { MerchantInfoDates.day(detail["topicEndDate"].text ?? home["topic"]["endDate"].text) }
    var total: Int { max(0, detail["totalOrderNum"].integer ?? 0) }
    var verified: Int { max(0, detail["verifiedNum"].integer ?? 0) }
    var nodeID: Int? {
        guard let id = detail["nodeId"].integer, id > 0 else { return nil }
        return id
    }
    var name: String? {
        let candidates = [detail["topicName"].text, home["topic"]["name"].text, detail["addressName"].text]
        return candidates.compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
    }
    var coverURL: URL? {
        MerchantInfoFacts.firstImage(detail["topicImgUrl"]) ?? MerchantInfoFacts.firstImage(home["topic"]["imgUrl"])
            ?? MerchantInfoFacts.firstImage(detail["topicImgArr"]) ?? MerchantInfoFacts.firstImage(detail["picUrl"])
    }
    var badgeURL: URL? { MerchantInfoFacts.firstImage(detail["picUrl"]) ?? MerchantInfoFacts.firstImage(detail["nodeImgUrl"]) }
    var chapterImageURL: URL? {
        MerchantInfoFacts.firstImage(detail["chapterImgUrl"]) ?? MerchantInfoFacts.firstImage(detail["nodeImgUrl"]) ?? MerchantInfoFacts.firstImage(detail["picUrl"])
    }

    var state: State {
        if coopOnly { return .cooped }
        if status == 2 || (status == 3 && auditStatus == 2) { return .rejected }
        if status != 1 { return .pending }
        if let end = endDate, today > end { return .ended }
        if let start = startDate, today >= start { return .running }
        return .confirmed
    }

    var stateKey: String {
        switch state {
        case .rejected: return "pqm.merchantinfo.join.state.rejected"
        case .pending: return "pqm.merchantinfo.join.state.pending"
        case .confirmed: return "pqm.merchantinfo.join.state.confirmed"
        case .running: return "pp7.merchantInfo.status.lifecycle4"
        case .ended: return "pqm.merchantinfo.join.state.ended"
        case .cooped: return "pqm.merchantinfo.join.state.cooped"
        }
    }

    var stateTone: CYStatusTone {
        switch state {
        case .rejected: return .danger
        case .pending, .ended: return .neutral
        case .confirmed, .cooped: return .success
        case .running: return .info
        }
    }

    var daysToStart: Int? { startDate.map { MerchantInfoDates.days(from: today, to: $0) } }
    var daysToEnd: Int? {
        guard let end = endDate else { return nil }
        let days = MerchantInfoDates.days(from: today, to: end)
        return days > 0 ? days : nil
    }

    var reasonText: Text {
        if let reason = detail["reason"].text?.trimmingCharacters(in: .whitespacesAndNewlines), !reason.isEmpty { return Text(verbatim: reason) }
        return Text("pqm.merchantinfo.join.noReason")
    }

    /// MP `state.sub` (the head chip and the 开始接待 line); nil where the MP leaves it out.
    var stateSub: Text? {
        switch state {
        case .rejected: return reasonText
        case .pending: return Text("pqm.merchantinfo.join.sub.pending")
        case .confirmed:
            if let days = daysToStart { return Text("pqm.merchantinfo.join.daysLeft \(days)") }
            return Text("pqm.merchantinfo.join.sub.startTBD")
        case .running: return Text("pqm.merchantinfo.join.sub.running")
        case .ended, .cooped: return nil
        }
    }

    /// MP `buildQuickActions('join')`; a coop-only partner gets none (its one action is the bottom 扫码核销).
    var quickActions: [MerchantInfoQuickAction] {
        if coopOnly { return [] }
        return [
            .init(id: "scan", title: "pqm.merchantinfo.qa.scan", systemImage: "qrcode.viewfinder", action: .scan, disabledReason: nil),
            .init(id: "stationQr", title: "pqm.merchantinfo.qa.qr", systemImage: "qrcode", action: .qr, disabledReason: nil),
            .init(id: "customer", title: "pqm.merchantinfo.qa.customer", systemImage: "person.crop.circle", action: .customer, disabledReason: nil),
            .init(id: "more", title: "pqm.merchantinfo.qa.more", systemImage: "ellipsis", action: .more, disabledReason: nil),
        ]
    }

    var canEdit: Bool { MerchantRegistrationEditEligibility.allows(status: status, auditStatus: detail["auditStatus"].integer) }

    /// MP `derivePrimaryAction` (coop partner: 扫码核销).
    var primary: MerchantInfoPrimary {
        switch state {
        case .cooped: return .init(title: "pqm.merchantinfo.primary.scanVerify", action: .open(.scan), enabled: true)
        case .pending: return .init(title: "pqm.merchantinfo.primary.awaitingReview", action: .none, enabled: false)
        case .rejected:
            if let id = registrationID, canEdit { return .init(title: "pqm.merchantinfo.primary.editResubmit", action: .editRegistration(id), enabled: true) }
            return .init(title: "pqm.merchantinfo.primary.editResubmit", action: .none, enabled: false)
        case .ended: return .init(title: "pqm.merchantinfo.primary.settlementReport", action: .open(.finance), enabled: true)
        case .running: return .init(title: "pqm.merchantinfo.primary.verify", action: .open(.scan), enabled: true)
        case .confirmed:
            if auditStatus == 1 { return .init(title: "pqm.merchantinfo.primary.contactToQuit", action: .open(.support), enabled: true) }
            if let id = registrationID { return .init(title: "pqm.merchantinfo.primary.cancel", action: .registration(id), enabled: true) }
            return .init(title: "pqm.merchantinfo.primary.cancel", action: .none, enabled: false)
        }
    }

    func stampText(_ raw: String?, locale: Locale) -> Text? {
        guard let date = MerchantInfoDates.stamp(raw) else { return nil }
        return Text(verbatim: LocaleDisplay.monthDayTime(date, locale: locale, timeZone: MerchantInfoDates.zone))
    }

    func dayText(_ date: Date?, locale: Locale) -> Text {
        guard let date else { return Text("pqm.merchantinfo.join.tbd") }
        return Text(verbatim: LocaleDisplay.monthDay(date, locale: locale, timeZone: MerchantInfoDates.zone))
    }

    /// MP `buildProgress`: 报名已提交 → 审核 → 开始接待 → 结束 (→ 结算).
    func progress(locale: Locale) -> [MerchantInfoTimelineItem] {
        var rows = [MerchantInfoTimelineItem(id: "submitted", title: "pqm.merchantinfo.join.progress.submitted", mark: .done,
                                             time: stampText(detail["createTime"].text, locale: locale))]
        switch state {
        case .cooped: return []
        case .rejected:
            rows.append(.init(id: "audit", title: "pqm.merchantinfo.join.progress.rejected", mark: .bad, status: "pqm.merchantinfo.join.state.rejected",
                              time: stampText(detail["auditTime"].text, locale: locale), detail: reasonText))
            rows.append(.init(id: "start", title: "pqm.merchantinfo.join.progress.start", mark: .wait, time: Text(verbatim: "—"),
                              detail: Text("pqm.merchantinfo.join.progress.resubmitFirst")))
        case .pending:
            rows.append(.init(id: "audit", title: "pqm.merchantinfo.join.progress.reviewing", mark: .now, status: "pp7.merchantInfo.status.lifecycle4",
                              detail: Text("pqm.merchantinfo.join.progress.reviewEta")))
            rows.append(.init(id: "start", title: "pqm.merchantinfo.join.progress.start", mark: .wait, time: Text("pqm.merchantinfo.join.tbd")))
            rows.append(.init(id: "end", title: "pqm.merchantinfo.join.progress.end", mark: .wait, time: Text("pqm.merchantinfo.join.tbd")))
        case .confirmed, .running, .ended:
            rows.append(.init(id: "audit", title: "pqm.merchantinfo.join.progress.approved", mark: .done, status: "pqm.merchantinfo.join.progress.approvedTag",
                              time: stampText(detail["auditTime"].text, locale: locale)))
            let start = dayText(startDate, locale: locale), end = dayText(endDate, locale: locale)
            if state == .confirmed {
                rows.append(.init(id: "start", title: "pqm.merchantinfo.join.progress.start", mark: .wait, status: "pqm.merchantinfo.join.progress.notStarted",
                                  time: start, detail: stateSub))
                rows.append(.init(id: "end", title: "pqm.merchantinfo.join.progress.end", mark: .wait, time: end))
            } else if state == .running {
                rows.append(.init(id: "start", title: "pqm.merchantinfo.join.progress.start", mark: .now, status: "pp7.merchantInfo.status.lifecycle4",
                                  time: start, detail: verified > 0 ? Text("pqm.merchantinfo.join.progress.verified \(verified)") : nil))
                rows.append(.init(id: "end", title: "pqm.merchantinfo.join.progress.end", mark: .wait, time: end,
                                  detail: daysToEnd.map { Text("pqm.merchantinfo.join.daysLeft \($0)") }))
            } else {
                rows.append(.init(id: "start", title: "pqm.merchantinfo.join.progress.start", mark: .done, time: start))
                rows.append(.init(id: "end", title: "pqm.merchantinfo.join.progress.end", mark: .done, status: "pqm.merchantinfo.join.state.ended",
                                  time: end, detail: verified > 0 ? Text("pqm.merchantinfo.join.progress.verifiedTotal \(verified)") : nil))
                if let settlement = detail["isSettlement"].integer {
                    let settled = settlement == 1
                    rows.append(.init(id: "settle", title: "pqm.merchantinfo.progress.settle", mark: settled ? .done : .wait,
                                      status: settled ? "pqm.merchantinfo.join.progress.settled" : "pqm.merchantinfo.join.progress.unsettled",
                                      detail: settled ? Text("pqm.merchantinfo.join.progress.reportReady") : nil))
                }
            }
        }
        return rows
    }
}

// MARK: - Page pieces

/// MP `.hero`: route cover, status pill, and (join) the shop's own photo in the corner.
struct MerchantInfoHero: View {
    let imageURL: URL?
    let statusKey: String
    let tone: CYStatusTone
    var badgeURL: URL? = nil

    private var dot: Color {
        switch tone {
        case .success: return CYColor.successText
        case .danger: return CYColor.dangerText
        case .warning: return CYColor.warningText
        case .info, .rare: return CYDS.Tone.link
        case .neutral: return CYDS.Tone.text2
        }
    }

    var body: some View {
        CYPhotoCard(aspectRatio: 16 / 9) {
            MerchantTopicRemoteImage(url: imageURL)
        } caption: {
            HStack(spacing: CYDS.Space.x2) {
                Circle().fill(dot).frame(width: 8, height: 8).accessibilityHidden(true)
                Text(LocalizedStringKey(statusKey)).cyText(.meta, weight: .semibold)
            }
        }
        .overlay(alignment: .topTrailing) {
            if let badgeURL {
                MerchantTopicRemoteImage(url: badgeURL)
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: CYRadius.inner, style: .continuous))
                    .padding(CYDS.Space.x4)
            }
        }
        .listRowInsets(EdgeInsets())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("pqm.merchantinfo.hero")
    }
}

/// MP `.qa`: the relation-entry grid. Gated cells stay visible and explain themselves.
struct MerchantInfoQuickActionGrid: View {
    let items: [MerchantInfoQuickAction]
    let onTap: (MerchantInfoQuickAction) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: CYDS.Space.x2) {
            ForEach(items) { item in
                Button { onTap(item) } label: {
                    VStack(spacing: CYDS.Space.x2) {
                        Image(systemName: item.systemImage)
                            .cyText(.sectionTitle, weight: .medium)
                            .frame(width: 52, height: 52)
                            .background(Color(uiColor: .tertiarySystemFill), in: Circle())
                            .accessibilityHidden(true)
                        Text(item.title)
                            .cyText(.caption, weight: .medium)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                    .opacity(item.disabledReason == nil ? 1 : 0.45)
                }
                .buttonStyle(CYLiquidPressStyle())
                .accessibilityHint(item.disabledReason.map { Text(LocalizedStringKey($0)) } ?? Text(""))
                .accessibilityIdentifier("pqm.merchantinfo.qa." + item.id)
            }
        }
        .padding(.vertical, CYDS.Space.x2)
    }
}

/// Section header with the MP `sec-action` on the right (结算 / 台账 / 主办 line).
struct MerchantInfoSectionHeader: View {
    let title: LocalizedStringKey
    var trailing: Text? = nil
    var actionTitle: LocalizedStringKey? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
            Text(title)
            Spacer(minLength: CYDS.Space.x2)
            if let trailing { trailing.foregroundStyle(.secondary) }
            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: CYDS.Space.x1) {
                        Text(actionTitle)
                        Image(systemName: "chevron.right").accessibilityHidden(true)
                    }
                    .foregroundStyle(CYDS.Tone.link)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// MP `.tcard` 主题: cover, route name, structure line, 打开剧情与玩法.
struct MerchantInfoTopicCard: View {
    let name: String?
    let structure: Text?
    let imageURL: URL?

    var body: some View {
        HStack(spacing: CYDS.Space.x3) {
            MerchantTopicRemoteImage(url: imageURL)
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: CYRadius.inner, style: .continuous))
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                if let name, !name.isEmpty { Text(verbatim: name).cyText(.cardTitle) }
                else { Text("pp7.merchantInfo.unnamedRoute").cyText(.cardTitle) }
                if let structure { structure.cyText(.meta).foregroundStyle(.secondary) }
                Text("pqm.merchantinfo.topic.open").cyText(.meta, weight: .medium).foregroundStyle(CYDS.Tone.link)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// MP `.pg` 进度: a dot on a rail per step, the current step's blue status, and its "still missing" sub-items with
/// the inline link that opens the matching drawer.
struct MerchantInfoTimeline: View {
    let items: [MerchantInfoTimelineItem]
    var actionsEnabled = true
    let onAction: (MerchantInfoAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                row(item, isLast: index == items.count - 1)
            }
        }
        .padding(.vertical, CYDS.Space.x2)
    }

    private func symbol(_ mark: MerchantInfoTimelineItem.Mark) -> String {
        switch mark {
        case .done: return "checkmark.circle.fill"
        case .now: return "smallcircle.filled.circle"
        case .wait: return "circle"
        case .bad: return "xmark.circle.fill"
        }
    }

    private func tint(_ mark: MerchantInfoTimelineItem.Mark) -> Color {
        switch mark {
        case .done, .now: return CYDS.Tone.link
        case .wait: return CYDS.Tone.text2
        case .bad: return CYColor.dangerText
        }
    }

    @ViewBuilder private func row(_ item: MerchantInfoTimelineItem, isLast: Bool) -> some View {
        HStack(alignment: .top, spacing: CYDS.Space.x3) {
            VStack(spacing: 0) {
                Image(systemName: item.lock != nil ? "lock.circle" : symbol(item.mark))
                    .cyText(.body, weight: .medium)
                    .foregroundStyle(tint(item.mark))
                    .accessibilityHidden(true)
                if !isLast {
                    Rectangle()
                        .fill(item.mark == .done ? CYDS.Tone.link : CYDS.Tone.hairline)
                        .frame(width: 1)
                        .frame(maxHeight: .infinity)
                }
            }
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                    Text(item.title).cyText(.body, weight: item.mark == .now ? Font.Weight.semibold : Font.Weight.regular)
                    if let time = item.time { time.cyText(.meta, monospacedDigit: true).foregroundStyle(.secondary) }
                    Spacer(minLength: CYDS.Space.x2)
                    if let status = item.status {
                        Text(status).cyText(.meta, weight: .medium).foregroundStyle(item.mark == .bad ? CYColor.dangerText : CYDS.Tone.link)
                    } else if let lock = item.lock {
                        Text(lock).cyText(.meta).foregroundStyle(.secondary)
                    }
                }
                if let detail = item.detail {
                    detail.cyText(.meta).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                ForEach(item.subs) { sub in
                    HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                        Image(systemName: sub.ok ? "checkmark" : "circle.fill")
                            .cyText(.caption)
                            .foregroundStyle(sub.ok ? CYDS.Tone.link : CYDS.Tone.text2)
                            .accessibilityHidden(true)
                        sub.text.cyText(.meta).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: CYDS.Space.x2)
                        if actionsEnabled, let action = sub.action, let title = sub.actionTitle {
                            Button { onAction(action) } label: {
                                Text(title).cyText(.meta, weight: .medium).foregroundStyle(CYDS.Tone.link)
                                    .frame(minHeight: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("pqm.merchantinfo.progress." + sub.id)
                        }
                    }
                }
            }
            .padding(.bottom, isLast ? 0 : CYDS.Space.x4)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
    }
}

/// Three-up MP `.metrics` / `.cs-sum` figures (number over label).
struct MerchantInfoMetricRow: View {
    let cells: [(id: String, title: LocalizedStringKey, value: String)]

    var body: some View {
        HStack(alignment: .top, spacing: CYDS.Space.x2) {
            ForEach(cells, id: \.id) { cell in
                VStack(spacing: CYDS.Space.x1) {
                    Text(verbatim: cell.value).cyText(.sectionTitle, monospacedDigit: true)
                    Text(cell.title).cyText(.meta).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, CYDS.Space.x2)
    }
}

// MARK: - Join view sections (MP components/project-join)

/// Upper half of the join view: head, rejection notice, quick actions, 核销, 承接的章节, 这一站玩什么, 主题, 进度.
@MainActor struct MerchantInfoJoinSections: View {
    let service: any MerchantContentServing
    @ObservedObject var workspace: MerchantInfoWorkspace
    let value: MerchantContentValue
    let topicID: Int?
    let readOnly: Bool
    @Environment(\.locale) private var locale

    private var facts: MerchantInfoJoinFacts { MerchantInfoJoinFacts(home: value, detail: workspace.joinDetail, activeStationID: workspace.activeStationID) }
    private var routeTopicID: Int? { topicID ?? value["topic"]["id"].integer }

    var body: some View {
        let facts = self.facts
        if !facts.stations.isEmpty {
            // pq-last (MP project-join wxml:12-21): 你在本主题承接了 N 站 + the station chips, above the hero.
            Section {
                MerchantInfoStationSwitcher(stations: facts.stations, activeID: facts.registrationID) { id in
                    workspace.activeStationID = id
                }
            }
        }
        Section {
            MerchantInfoHero(imageURL: facts.coverURL, statusKey: facts.stateKey, tone: facts.stateTone, badgeURL: facts.badgeURL)
        }
        .task(id: facts.registrationID) {
            if let id = facts.registrationID { await workspace.loadJoinDetail(service: service, registrationID: id) }
        }
        Section { head(facts) }
        if workspace.joinDetailFailed, let id = facts.registrationID {
            Section {
                Text("pqm.merchantinfo.join.detailFailed").cyText(.meta)
                Button("action.retry") { Task { await workspace.loadJoinDetail(service: service, registrationID: id) } }
                    .accessibilityIdentifier("pqm.merchantinfo.join.retry")
            }
        }
        if facts.state == .rejected {
            Section {
                facts.reasonText.cyText(.body).fixedSize(horizontal: false, vertical: true)
            } header: { Text("pqm.merchantinfo.join.rejectTitle") }
            .accessibilityIdentifier("pqm.merchantinfo.join.reject")
        }
        if !readOnly, !facts.quickActions.isEmpty {
            Section { MerchantInfoQuickActionGrid(items: facts.quickActions) { workspace.tap($0) } }
        }
        if facts.isChapterProject {
            // pq-last (MP project-join wxml:80-128): 我的节点 + 我的章节供给 replace the registration sections.
            MerchantInfoChapterProjectSections(service: service, workspace: workspace, applications: facts.chapterApplications,
                                               topicID: routeTopicID, readOnly: readOnly)
        } else if !facts.coopOnly {
            if facts.state == .running || facts.state == .ended { fulfillment(facts) }
            assigned(facts)
            play(facts)
            topicSection(facts)
            let steps = facts.progress(locale: locale)
            if !steps.isEmpty {
                Section {
                    MerchantInfoTimeline(items: steps, actionsEnabled: !readOnly) { workspace.open($0) }
                } header: { Text("pqm.merchantinfo.progress") }
            }
        }
    }

    @ViewBuilder private func head(_ facts: MerchantInfoJoinFacts) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Group {
                if let name = facts.name { Text(verbatim: name) } else { Text("pp7.merchantInfo.unnamedRoute") }
            }
            .cyText(.cardTitle)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("merchant.content.field.name"))
            .accessibilityValue(facts.name.map { Text(verbatim: $0) } ?? Text("pp7.merchantInfo.unnamedRoute"))
            .accessibilityIdentifier("merchant.content.readField.name")
            Label {
                if let start = facts.startDate, let end = facts.endDate {
                    Text(verbatim: appLocalized("pp7.merchantInfo.schedule \(LocaleDisplay.monthDay(start, locale: locale, timeZone: MerchantInfoDates.zone)) \(LocaleDisplay.monthDay(end, locale: locale, timeZone: MerchantInfoDates.zone))", locale: locale))
                } else { Text("pp7.merchantInfo.scheduleTBD") }
            } icon: { Image(systemName: "calendar").accessibilityHidden(true) }
                .cyText(.meta).foregroundStyle(.secondary)
            if facts.state != .rejected, let sub = facts.stateSub {
                Label { sub } icon: { Image(systemName: "clock").accessibilityHidden(true) }
                    .cyText(.meta).foregroundStyle(.secondary)
            }
            if facts.total > 0 {
                Text("pqm.merchantinfo.join.headcount \(facts.total)").cyText(.meta).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private func fulfillment(_ facts: MerchantInfoJoinFacts) -> some View {
        Section {
            MerchantInfoMetricRow(cells: [
                (id: "pending", title: "pqm.merchantinfo.join.metric.pending", value: LocaleDisplay.number(max(0, facts.total - facts.verified), locale: locale)),
                (id: "verified", title: "pqm.merchantinfo.join.metric.verified", value: LocaleDisplay.number(facts.verified, locale: locale)),
                (id: "total", title: "pqm.merchantinfo.join.metric.total", value: LocaleDisplay.number(facts.total, locale: locale)),
            ])
            if facts.nodeID != nil, facts.state == .running, !readOnly {
                Text("pqm.merchantinfo.qr.stationDesc").cyText(.meta).foregroundStyle(.secondary)
                Button("pqm.merchantinfo.join.showQr") { workspace.open(.qr) }
                    .accessibilityIdentifier("pqm.merchantinfo.join.showQr")
            }
        } header: {
            if readOnly { Text("pp7.merchantInfo.verify") }
            else { MerchantInfoSectionHeader(title: "pp7.merchantInfo.verify", actionTitle: "pqm.merchantinfo.ledger", action: { workspace.open(.ledger) }) }
        }
    }

    @ViewBuilder private func assigned(_ facts: MerchantInfoJoinFacts) -> some View {
        let chapter = facts.detail["chapterName"].text ?? ""
        let node = facts.detail["nodeName"].text ?? ""
        let value = chapter.isEmpty ? node : chapter
        Section {
            HStack(alignment: .top, spacing: CYDS.Space.x3) {
                MerchantTopicRemoteImage(url: facts.chapterImageURL)
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: CYRadius.inner, style: .continuous))
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    (!chapter.isEmpty && !node.isEmpty ? Text("pqm.merchantinfo.join.currentChapter") : Text("pqm.merchantinfo.join.currentNode"))
                        .cyText(.meta).foregroundStyle(.secondary)
                    if value.isEmpty { Text("pqm.merchantinfo.join.unassigned").cyText(.cardTitle) }
                    else { Text(verbatim: value).cyText(.cardTitle) }
                    if !chapter.isEmpty, !node.isEmpty { Text(verbatim: node).cyText(.bodyCompact) }
                    shareLine(facts).cyText(.meta).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            if facts.state == .confirmed, !readOnly {
                Button("pqm.merchantinfo.join.startHosting") { workspace.open(.scan) }
                    .accessibilityIdentifier("pqm.merchantinfo.join.startHosting")
            }
        } header: { chapter.isEmpty ? Text("pqm.merchantinfo.join.assignedNode") : Text("pqm.merchantinfo.join.assignedChapter") }
    }

    private func shareLine(_ facts: MerchantInfoJoinFacts) -> Text {
        let rate = facts.detail["sharingRate"].display.flatMap { Double($0) }
        var line = Text("pqm.merchantinfo.join.shareRate") + Text(verbatim: " ")
        if let rate, rate > 0 { line = line + Text(verbatim: LocaleDisplay.percent(rate / 100, locale: locale)) }
        else { line = line + Text("pqm.merchantinfo.join.tbdShort") }
        if let amount = facts.detail["sharingAmount"].display, let number = Double(amount), number > 0 {
            line = line + Text(verbatim: " · ") + Text("pqm.merchantinfo.join.shared") + Text(verbatim: " ")
                + Text(verbatim: LocaleDisplay.money(text: amount, locale: locale))
        }
        return line
    }

    @ViewBuilder private func play(_ facts: MerchantInfoJoinFacts) -> some View {
        let template = facts.detail["templateDetail"]
        let templateReady = (facts.detail["templateId"].integer ?? 0) > 0 || facts.detail["templateId"].text?.isEmpty == false
        Section {
            if template.object != nil {
                MerchantInfoPlayCard(template: template, fallbackName: facts.detail["templateName"].text,
                                     isCreator: template["memberId"].display != nil && template["memberId"].display == facts.detail["memberId"].display)
            } else if !templateReady {
                Text("pqm.merchantinfo.play.notConfigured").cyText(.body).foregroundStyle(.secondary)
            } else if let name = facts.detail["templateName"].text, !name.isEmpty {
                Text(verbatim: name).cyText(.body)
            } else {
                Text("pqm.merchantinfo.play.unnamedTemplate").cyText(.body).foregroundStyle(.secondary)
            }
        } header: { Text("pqm.merchantinfo.play.title") }
        .accessibilityIdentifier("pqm.merchantinfo.play")
    }

    @ViewBuilder private func topicSection(_ facts: MerchantInfoJoinFacts) -> some View {
        Section {
            let card = MerchantInfoTopicCard(name: facts.name, structure: nil, imageURL: facts.coverURL)
            if let id = routeTopicID, id > 0 {
                NavigationLink { MerchantContentDocumentView(service: service, query: .chapters(topicID: id)) } label: { card }
                    .accessibilityIdentifier("pqm.merchantinfo.topicCard")
            } else { card }
        } header: { Text("pqm.merchantinfo.topic") }
    }
}

/// MP `.game` card: template photo, name, chips, how the shop verifies, the answer (only when the server sent it),
/// 玩家可获得, and the creator note.
struct MerchantInfoPlayCard: View {
    let template: MerchantContentValue
    let fallbackName: String?
    let isCreator: Bool

    private var verifyKey: LocalizedStringKey? {
        switch template["validationMethod"].integer {
        case 1?: return "pqm.merchantinfo.play.verify.text"
        case 2?: return "pqm.merchantinfo.play.verify.photo"
        case 3?: return "pqm.merchantinfo.play.verify.choice"
        default: return nil
        }
    }

    /// MP `buildAnswerText`: text answer, or the option letter plus its wording. Photo checks have none.
    private var answer: String? {
        switch template["validationMethod"].integer {
        case 1?: return template["questionAnswer"].text.flatMap { $0.isEmpty ? nil : $0 }
        case 3?:
            guard let key = template["correctAnswer"].text, !key.isEmpty else { return nil }
            let option = template["question" + key.uppercased()].text ?? ""
            return option.isEmpty ? key : key + ". " + option
        default: return nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(alignment: .top, spacing: CYDS.Space.x3) {
                MerchantTopicRemoteImage(url: MerchantInfoFacts.firstImage(template["imgUrl"]))
                    .frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: CYRadius.inner, style: .continuous))
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    if let name = template["title"].text ?? fallbackName, !name.isEmpty { Text(verbatim: name).cyText(.cardTitle) }
                    else { Text("pqm.merchantinfo.play.unnamedTemplate").cyText(.cardTitle) }
                    HStack(spacing: CYDS.Space.x2) {
                        if let players = template["players"].display, !players.isEmpty { Text(verbatim: players) }
                        if let minutes = template["duration"].integer, minutes > 0 { Text("merchant.wire2.template.minutes \(minutes)") }
                        if let difficulty = template["difficulty"].display, !difficulty.isEmpty { Text("pqm.merchantinfo.play.difficulty \(difficulty)") }
                    }
                    .cyText(.meta).foregroundStyle(.secondary)
                    if let verifyKey { Text(verifyKey).cyText(.meta) }
                }
            }
            if let answer {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    if let question = template["questionName"].text, !question.isEmpty { Text(verbatim: question).cyText(.meta).foregroundStyle(.secondary) }
                    HStack(spacing: CYDS.Space.x2) {
                        Text("pqm.merchantinfo.play.answer").cyText(.meta, weight: .medium)
                        Text(verbatim: answer).cyText(.body, weight: .semibold).textSelection(.enabled)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            let medal = template["medalName"].text ?? ""
            let xp = template["xpValue"].integer ?? 0
            if !medal.isEmpty || xp > 0 {
                HStack(alignment: .top, spacing: CYDS.Space.x3) {
                    Image(systemName: "rosette").cyText(.sectionTitle).foregroundStyle(CYDS.Tone.link).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        Text("pqm.merchantinfo.play.reward").cyText(.bodyCompact, weight: .medium)
                        HStack(spacing: CYDS.Space.x2) {
                            if !medal.isEmpty { Text(verbatim: medal) }
                            if xp > 0 { Text("pqm.merchantinfo.play.xp \(xp)") }
                        }
                        .cyText(.meta).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            if isCreator {
                Label { Text("pqm.merchantinfo.play.creator") } icon: { Image(systemName: "sparkles").accessibilityHidden(true) }
                    .cyText(.meta, weight: .medium)
            }
        }
    }
}

/// Lower half of the join view: 开场前要准备 (confirmed / running) and the coop-only partner card.
@MainActor struct MerchantInfoJoinPrepSections: View {
    @ObservedObject var workspace: MerchantInfoWorkspace
    let value: MerchantContentValue

    var body: some View {
        let facts = MerchantInfoJoinFacts(home: value, detail: workspace.joinDetail, activeStationID: workspace.activeStationID)
        if facts.state == .confirmed || facts.state == .running {
            let detail = facts.detail
            let template = detail["templateDetail"]
            let hasTemplate = !(detail["templateName"].text ?? "").isEmpty || (detail["templateId"].integer ?? 0) > 0
            let hasPerk = (detail["validationMethod"].integer ?? 0) > 0 || (detail["couponId"].integer ?? 0) > 0
            let hasImage = !(detail["picUrl"].text ?? "").isEmpty || !(detail["nodeImgUrl"].text ?? "").isEmpty
            Section {
                if let materials = template["requiredMaterials"].text, !materials.isEmpty {
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        Text("pqm.merchantinfo.prep.materials").cyText(.meta).foregroundStyle(.secondary)
                        Text(verbatim: materials).cyText(.body).fixedSize(horizontal: false, vertical: true)
                    }
                }
                todo(hasTemplate, done: "pqm.merchantinfo.prep.templateDone", missing: "pqm.merchantinfo.prep.templateMissing")
                todo(hasPerk, done: "pqm.merchantinfo.prep.perkDone", missing: "pqm.merchantinfo.prep.perkMissing")
                todo(hasImage, done: "pqm.merchantinfo.prep.imageDone", missing: "pqm.merchantinfo.prep.imageMissing")
                Text("pqm.merchantinfo.prep.hint").cyText(.meta).foregroundStyle(.secondary)
            } header: { Text("pqm.merchantinfo.prep.title") }
            .accessibilityIdentifier("pqm.merchantinfo.prep")
        }
        if facts.coopOnly {
            Section {
                if let terms = facts.coopInvite["terms"].text, !terms.isEmpty {
                    LabeledContent("pqm.merchantinfo.coop.terms") { Text(verbatim: terms) }
                }
                if let accepted = facts.coopInvite["handleTime"].text, !accepted.isEmpty {
                    LabeledContent("pqm.merchantinfo.coop.accepted") { Text(verbatim: accepted) }
                }
            } header: { Text("pqm.merchantinfo.coop.title") }
            .accessibilityIdentifier("pqm.merchantinfo.coop")
        }
    }

    private func todo(_ done: Bool, done doneKey: LocalizedStringKey, missing: LocalizedStringKey) -> some View {
        Label {
            Text(done ? doneKey : missing).foregroundStyle(done ? Color.secondary : Color.primary)
        } icon: {
            Image(systemName: done ? "checkmark.square.fill" : "square")
                .foregroundStyle(done ? CYDS.Tone.link : CYColor.dangerText)
                .accessibilityHidden(true)
        }
        .cyText(.bodyCompact)
    }
}

// MARK: - Bottom bar (MP .bottom-bar: rules line over the one primary)

@MainActor struct MerchantInfoBottomBar: View {
    let service: any MerchantContentServing
    @ObservedObject var workspace: MerchantInfoWorkspace
    let value: MerchantContentValue

    var body: some View {
        if value["host"].object != nil {
            if let primary = MerchantInfoFacts(value: value).hostPrimary {
                bar(primary: primary, rulesShort: "pqm.merchantinfo.rules.host.short", rulesFull: "pqm.merchantinfo.rules.host.full")
            }
        } else if value["join"].object != nil {
            let facts = MerchantInfoJoinFacts(home: value, detail: workspace.joinDetail, activeStationID: workspace.activeStationID)
            if facts.isChapterProject {
                // pq-last (MP project-join wxml:363 `wx:if="{{!chapterProject}}"`): no bottom bar for a chapter merchant.
                EmptyView()
            } else if facts.coopOnly {
                bar(primary: facts.primary, rulesShort: nil, rulesFull: nil)
            } else {
                bar(primary: facts.primary, rulesShort: "pqm.merchantinfo.rules.join.short", rulesFull: "pqm.merchantinfo.rules.join.full")
            }
        }
    }

    @ViewBuilder private func bar(primary: MerchantInfoPrimary, rulesShort: LocalizedStringKey?, rulesFull: LocalizedStringKey?) -> some View {
        VStack(spacing: CYDS.Space.x2) {
            if let rulesShort, let rulesFull {
                Button { workspace.rulesOpen.toggle() } label: {
                    HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                        Image(systemName: "info.circle").accessibilityHidden(true)
                        Text(workspace.rulesOpen ? rulesFull : rulesShort)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        if !workspace.rulesOpen { Image(systemName: "chevron.right").accessibilityHidden(true) }
                    }
                    .cyText(.meta)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue(workspace.rulesOpen ? Text("pqm.merchantinfo.rules.expanded") : Text("pqm.merchantinfo.rules.collapsed"))
                .accessibilityIdentifier("pqm.merchantinfo.rules")
            }
            primaryButton(primary)
        }
        .padding(.horizontal, CYSpacing.pageHorizontal)
        .padding(.vertical, CYDS.Space.x2)
        .background(.bar)
    }

    @ViewBuilder private func primaryButton(_ primary: MerchantInfoPrimary) -> some View {
        switch primary.action {
        case .editRegistration(let id):
            NavigationLink { MerchantContentEditView(service: service, query: .registration(id: id), kind: .registrationEdit(id)) } label: { Text(primary.title) }
                .buttonStyle(.cy(.primary))
                .accessibilityIdentifier("pqm.merchantinfo.primary")
        case .registration(let id):
            NavigationLink { MerchantContentDocumentView(service: service, query: .registration(id: id)) } label: { Text(primary.title) }
                .buttonStyle(.cy(.primary))
                .accessibilityIdentifier("pqm.merchantinfo.primary")
        case .open(let action):
            Button { workspace.open(action) } label: { Text(primary.title) }
                .buttonStyle(.cy(.primary))
                .disabled(!primary.enabled)
                .accessibilityIdentifier("pqm.merchantinfo.primary")
        case .none:
            Button {} label: { Text(primary.title) }
                .buttonStyle(.cy(.primary))
                .disabled(true)
                .accessibilityIdentifier("pqm.merchantinfo.primary")
        }
    }
}

// MARK: - Drawers (presented once, from the document's List)

@MainActor struct MerchantInfoDrawerHost: ViewModifier {
    let service: any MerchantContentServing
    @ObservedObject var model: MerchantContentViewModel
    @ObservedObject var workspace: MerchantInfoWorkspace
    let value: MerchantContentValue?
    let topicID: Int?
    @Environment(\.locale) private var locale

    private var home: MerchantContentValue { value ?? .null }
    private var routeTopicID: Int? { topicID ?? home["topic"]["id"].integer }
    private var isHost: Bool { home["host"].object != nil }
    private var noticeShown: Binding<Bool> {
        Binding(get: { workspace.notice != nil }, set: { if !$0 { workspace.notice = nil } })
    }

    func body(content: Content) -> some View {
        content
            .cyLayeredSheet(isPresented: $workspace.club, onDismiss: { workspace.flushQueued() }) {
                MerchantInfoClubDrawer(value: home, isHost: isHost)
            }
            .cyLayeredSheet(isPresented: $workspace.merchant, detents: [.large], onDismiss: { workspace.flushQueued() }) {
                MerchantInfoMerchantDrawer(service: service, model: model, value: home, topicID: routeTopicID)
            }
            .cyCardSheet(isPresented: $workspace.customers, expandable: true) {
                MerchantInfoCustomersCard(service: service, topicID: routeTopicID, lifecycle: MerchantInfoFacts(value: home).lifecycle)
            }
            .cyLayeredSheet(isPresented: $workspace.more, detents: [.large], onDismiss: { workspace.flushQueued() }) {
                MerchantInfoMoreDrawer(service: service, workspace: workspace, value: home, topicID: routeTopicID)
            }
            .cyLayeredSheet(isPresented: $workspace.qr, onDismiss: { workspace.flushQueued() }) {
                MerchantInfoQRDrawer(service: service, isHost: isHost,
                                     nodeID: MerchantInfoJoinFacts(home: home, detail: workspace.joinDetail, activeStationID: workspace.activeStationID).nodeID)
            }
            .cyLayeredSheet(isPresented: $workspace.profit, onDismiss: { workspace.flushQueued() }) {
                MerchantInfoProfitDrawer()
            }
            .cyLayeredSheet(isPresented: $workspace.circle, detents: [.large], onDismiss: { workspace.flushQueued() }) {
                MerchantInfoCircleRolesDrawer(themeCode: home["topic"]["circleThemeCode"].text)
            }
            .cyRevolutBottomInfoCard(isPresented: noticeShown,
                                     title: appLocalized(String.LocalizationValue(workspace.notice?.title ?? "pqm.merchantinfo.gated.title"), locale: locale),
                                     message: appLocalized(String.LocalizationValue(workspace.notice?.message ?? "pqm.merchantinfo.gated.message"), locale: locale))
    }
}

/// Shared row of the MP `project-drawer` lists: avatar initial, name, status word, sub line, phone.
struct MerchantInfoPartyRow: View {
    let name: String
    var status: LocalizedStringKey? = nil
    var statusTone: CYStatusTone = .neutral
    var sub: String? = nil
    var phone: String? = nil
    var showsMissingPhone = false

    var body: some View {
        HStack(alignment: .top, spacing: CYDS.Space.x3) {
            Text(verbatim: String(name.prefix(1)))
                .cyText(.bodyCompact, weight: .semibold)
                .frame(width: 40, height: 40)
                .background(Color(uiColor: .tertiarySystemFill), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                    Text(verbatim: name).cyText(.bodyCompact, weight: .medium)
                    if let status { CYStatusChip(status, tone: statusTone) }
                }
                if let sub, !sub.isEmpty { Text(verbatim: sub).cyText(.meta).foregroundStyle(.secondary) }
                if let phone, !phone.isEmpty {
                    Text(verbatim: phone).cyText(.meta, monospacedDigit: true).textSelection(.enabled)
                } else if showsMissingPhone {
                    Text("pqm.merchantinfo.noPhone").cyText(.meta).foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// MP 俱乐部抽屉 (host: 合作俱乐部 with the 已合作 / 等回复 / 可邀约 summary; join: 本项目的俱乐部).
struct MerchantInfoClubDrawer: View {
    let value: MerchantContentValue
    let isHost: Bool

    private var clubs: [MerchantContentValue] {
        (isHost ? value["host"]["clubs"].array : value["join"]["clubs"].array) ?? []
    }

    var body: some View {
        let clubs = self.clubs
        let accepted = clubs.filter { $0["status"].integer == 1 }.count
        List {
            if isHost {
                Section {
                    MerchantInfoMetricRow(cells: [
                        (id: "accepted", title: "pqm.merchantinfo.club.accepted", value: String(accepted)),
                        (id: "waiting", title: "pqm.merchantinfo.club.waiting", value: String(max(0, clubs.count - accepted))),
                        (id: "candidates", title: "pqm.merchantinfo.club.candidates", value: "—"),
                    ])
                }
            }
            if !clubs.isEmpty {
                Section {
                    ForEach(Array(clubs.enumerated()), id: \.offset) { _, club in
                        MerchantInfoPartyRow(name: club["name"].text ?? "—", status: statusKey(club), statusTone: club["status"].integer == 1 ? .success : .warning,
                                             sub: subLine(club), phone: club["phone"].text, showsMissingPhone: true)
                    }
                } header: { if isHost { Text("pqm.merchantinfo.club.invited") } }
            }
            if isHost {
                Section {
                    Text("pqm.merchantinfo.gated.message").cyText(.meta).foregroundStyle(.secondary)
                } header: { Text("pqm.merchantinfo.club.candidatesTitle") }
            } else if clubs.isEmpty {
                CYEmptyState(systemImage: "person.3", "pqm.merchantinfo.club.emptyJoin")
            }
        }
        .listStyle(.insetGrouped)
        .safeAreaInset(edge: .top) {
            (isHost ? Text("publisherPricing.partnerClub") : Text("pqm.merchantinfo.club.titleJoin"))
                .cyText(.sheetTitle)
                .frame(maxWidth: .infinity)
                .padding(.top, CYDS.Space.x4)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private func statusKey(_ club: MerchantContentValue) -> LocalizedStringKey? {
        switch club["status"].integer {
        case 1?: return "pqm.merchantinfo.club.status.cooped"
        case 2?: return "club.inviteFeedback.status.2"
        default: return "pqm.merchantinfo.club.status.waiting"
        }
    }

    private func subLine(_ club: MerchantContentValue) -> String? {
        let parts = [club["leaderName"].text, club["terms"].text].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// MP 招商抽屉 (host only): summary, stations, chapter reviews, node reviews, confirmed shops, own supply, open stops.
@MainActor struct MerchantInfoMerchantDrawer: View {
    let service: any MerchantContentServing
    @ObservedObject var model: MerchantContentViewModel
    let value: MerchantContentValue
    let topicID: Int?
    @Environment(\.locale) private var locale
    /// R11-PC-B-3: free-explore 自己承接 sheet (MP merchantinfo.js:3232-3274), moved here with the open-stop rows.
    @Environment(\.topicSelfSupplyService) private var selfSupplyService
    @State private var selfSupplyNode: TopicSelfSupplyNode?

    private var recruit: MerchantContentValue { value["host"]["recruit"] }
    private var stations: [MerchantContentValue] { (value["host"]["recruitChapters"].array ?? []).filter { ($0["chapterId"].integer ?? 0) > 0 } }
    private var confirmed: [MerchantContentValue] {
        (value["host"]["merchants"].array ?? []).filter { $0["auditStatus"].integer == 1 || $0["status"].integer == 1 }
    }
    private var selfSupplied: [MerchantContentValue] { recruit["selfSupplied"].array ?? [] }
    private var openNodes: [TopicSelfSupplyNode] { TopicSelfSupplyNode.openNodes(recruit) }
    private var freeExplore: Bool { value["topic"]["productType"].integer == 2 }

    var body: some View {
        NavigationStack {
            List {
                summary
                if !stations.isEmpty { stationSection }
                if let topicID {
                    Section {
                        NavigationLink("merchant.content.reviews") { MerchantContentDocumentView(service: service, query: .ownerApplications(topicID: topicID)) }
                        NavigationLink("merchant.content.nodeReviews") { MerchantContentDocumentView(service: service, query: .pendingNodes(topicID: topicID)) }
                    } header: { Text("pqm.merchantinfo.merchant.reviews") }
                }
                if !confirmed.isEmpty { confirmedSection }
                if !selfSupplied.isEmpty { selfSuppliedSection }
                if !openNodes.isEmpty { openSection }
                if stations.isEmpty && confirmed.isEmpty && openNodes.isEmpty {
                    CYEmptyState(systemImage: "mappin.slash", "pqm.merchantinfo.merchant.empty", detail: "pqm.merchantinfo.merchant.emptyDetail")
                }
                footerSection
            }
            .listStyle(.insetGrouped)
            .appNavigationTitle("pqm.merchantinfo.merchant.title")
            .navigationBarTitleDisplayMode(.inline)
        }
        .cySheet(item: $selfSupplyNode) { node in
            if let topicID, let chapterID = node.chapterID, let selfSupplyService {
                TopicSelfSupplySheet(topicID: topicID, node: node, chapterID: chapterID, makeService: selfSupplyService,
                                     onDone: { Task { await model.load() } })
            }
        }
    }

    private var summary: some View {
        let total = stations.isEmpty ? max(0, recruit["nodeTotal"].integer ?? 0) : stations.count
        let taken = stations.isEmpty ? max(0, recruit["nodeFilled"].integer ?? 0) : stations.filter { ($0["liveOffers"].integer ?? 0) > 0 }.count
        let open = stations.isEmpty ? openNodes.count : stations.filter { ($0["liveOffers"].integer ?? 0) == 0 && $0["recruitEnabled"].flag == true }.count
        return Section {
            MerchantInfoMetricRow(cells: [
                (id: "taken", title: "pqm.merchantinfo.merchant.taken", value: LocaleDisplay.number(taken, locale: locale) + "/" + LocaleDisplay.number(total, locale: locale)),
                (id: "pending", title: "pqm.merchantinfo.merchant.pending", value: LocaleDisplay.number(max(0, recruit["pendingCount"].integer ?? 0), locale: locale)),
                (id: "open", title: "pqm.merchantinfo.merchant.open", value: LocaleDisplay.number(open, locale: locale)),
            ])
        }
    }

    private var stationSection: some View {
        Section {
            ForEach(Array(stations.enumerated()), id: \.offset) { _, station in
                HStack(alignment: .top, spacing: CYDS.Space.x3) {
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        if let name = station["name"].text, !name.isEmpty { Text(verbatim: name).cyText(.bodyCompact, weight: .medium) }
                        else { Text("pqm.merchantinfo.merchant.unnamedStation").cyText(.bodyCompact, weight: .medium) }
                        stationTerms(station).cyText(.meta).foregroundStyle(.secondary)
                        if (station["liveOffers"].integer ?? 0) > 0, let taker = station["takerName"].text, !taker.isEmpty {
                            Text(verbatim: taker).cyText(.meta).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: CYDS.Space.x2)
                    if (station["liveOffers"].integer ?? 0) > 0 {
                        CYStatusChip("pqm.merchantinfo.merchant.stationTaken", tone: .success)
                    } else if station["recruitEnabled"].flag != true {
                        CYStatusChip("pqm.merchantinfo.merchant.stationOff", tone: .neutral)
                    } else {
                        CYStatusChip("pqm.merchantinfo.gated.tag", tone: .neutral)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        } header: { Text("pqm.merchantinfo.merchant.stations") } footer: { Text("pqm.merchantinfo.merchant.stationsGated") }
    }

    /// MP `stationTermsText`: tier word, then the shop cap.
    private func stationTerms(_ station: MerchantContentValue) -> Text {
        let mode = ["PERK", "TRAFFIC", "REVSHARE"].contains(station["termsMode"].text ?? "") ? (station["termsMode"].text ?? "PERK") : "PERK"
        let cap = station["maxMerchant"].integer ?? 0
        let capText = cap > 0 ? Text("pqm.merchantinfo.merchant.cap \(cap)") : Text("pqm.merchantinfo.merchant.capUnlimited")
        return Text(LocalizedStringKey("pqm.merchantinfo.tier." + mode)) + Text(verbatim: " · ") + capText
    }

    private var confirmedSection: some View {
        Section {
            ForEach(Array(confirmed.enumerated()), id: \.offset) { _, shop in
                MerchantInfoPartyRow(name: shop["name"].text ?? "—", status: confirmedStatus(shop), statusTone: .neutral,
                                     sub: shop["nodeName"].text, phone: shop["phone"].text)
            }
        } header: { Text("pqm.merchantinfo.merchant.confirmed") }
    }

    private func confirmedStatus(_ shop: MerchantContentValue) -> LocalizedStringKey {
        if shop["auditStatus"].integer == 1 {
            switch shop["inviteState"].text {
            case "none"?: return "pqm.merchantinfo.merchant.inviteNone"
            case "sent"?: return "pqm.merchantinfo.merchant.inviteSent"
            default: return "pqm.merchantinfo.merchant.awarded"
            }
        }
        return "pqm.merchantinfo.merchant.approved"
    }

    private var selfSuppliedSection: some View {
        Section {
            ForEach(Array(selfSupplied.enumerated()), id: \.offset) { _, row in
                HStack {
                    if let name = row["nodeName"].text, !name.isEmpty { Text(verbatim: name).cyText(.bodyCompact) }
                    else { Text("topicSelfSupply.unnamedNode").cyText(.bodyCompact) }
                    Spacer(minLength: CYDS.Space.x2)
                    CYStatusChip("pqm.merchantinfo.gated.tag", tone: .neutral)
                }
                .accessibilityElement(children: .combine)
            }
        } header: { Text("pqm.merchantinfo.merchant.selfSupplied") }
    }

    /// R11-PC-B-3 (MP project-host/index.wxml:383; merchantinfo.js:3232-3249): 自己承接 per unclaimed node. A free-explore
    /// host with a chapter opens the perk sheet; otherwise it opens the registration form for that node (MP merchantapply).
    private var openSection: some View {
        Section {
            ForEach(openNodes) { node in
                let label = node.nodeName.isEmpty ? appLocalized("topicSelfSupply.unnamedNode", locale: locale) : node.nodeName
                if freeExplore, node.chapterID != nil, selfSupplyService != nil {
                    Button { selfSupplyNode = node } label: { Text(verbatim: appLocalized("topicSelfSupply.openNode \(label)", locale: locale)) }
                        .accessibilityIdentifier("merchant.content.selfTake." + String(node.nodeID))
                } else if !freeExplore, let topicID {
                    NavigationLink {
                        MerchantContentEditView(service: service, query: .chapters(topicID: topicID), kind: .registrationCreate(topicID: topicID, nodeID: node.nodeID))
                    } label: { Text(verbatim: appLocalized("topicSelfSupply.openNode \(label)", locale: locale)) }
                        .accessibilityIdentifier("merchant.content.selfTake." + String(node.nodeID))
                } else {
                    Text(verbatim: label).cyText(.bodyCompact)
                }
            }
        } header: { Text("pqm.merchantinfo.merchant.openStops") }
    }

    /// MP `merchantActions`: 去找商家 (free explore without stations) → the existing invitable list; 去加节点 stays gated.
    @ViewBuilder private var footerSection: some View {
        if let topicID {
            Section {
                NavigationLink("merchant.content.invitable") { MerchantContentDocumentView(service: service, query: .invitable(topicID: topicID)) }
                    .accessibilityIdentifier("pqm.merchantinfo.merchant.invitable")
                if (recruit["nodeTotal"].integer ?? 0) == 0 && stations.isEmpty && !freeExplore {
                    HStack {
                        Text("pqm.merchantinfo.merchant.addStops").cyText(.bodyCompact).foregroundStyle(.secondary)
                        Spacer(minLength: CYDS.Space.x2)
                        CYStatusChip("pqm.merchantinfo.gated.tag", tone: .neutral)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// MP 客户抽屉: summary cells, the 全部 / 还没到店 / 已接洽 / 已核销 filter as tabs, rows grouped by arrival, and the
/// 定向广播 entry. Tabs ⇒ v3 floating card (`CYFloatingCard` + `.cyCardSheet`).
@MainActor struct MerchantInfoCustomersCard: View {
    let service: any MerchantContentServing
    let topicID: Int?
    let lifecycle: Int?
    @Environment(\.locale) private var locale
    @State private var snapshot: MerchantContentSnapshot?
    @State private var failed = false
    @State private var filter = "all"
    @State private var broadcast = false

    private struct Player: Identifiable {
        let id: Int
        let row: MerchantContentValue
        let state: String
    }

    var body: some View {
        CYFloatingCard("pqm.merchantinfo.customers.title") {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                if failed {
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        Text("pqm.merchantinfo.customers.failed").cyText(.bodyCompact, weight: .medium)
                        Button("action.retry") { Task { await load() } }
                            .buttonStyle(.cy(.secondary))
                            .accessibilityIdentifier("pqm.merchantinfo.customers.retry")
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                } else if let snapshot {
                    content(snapshot)
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(CYDS.Space.x6)
                        .accessibilityLabel(Text("merchant.loading"))
                }
            }
        } footer: {
            Button { broadcast = true } label: { Text("pqm.merchantinfo.broadcast.title") }
                .buttonStyle(.cy(.secondary))
                .disabled(snapshot == nil)
                .accessibilityIdentifier("pqm.merchantinfo.broadcast.open")
        }
        .task { await load() }
        .cyLayeredSheet(isPresented: $broadcast) {
            MerchantInfoBroadcastSheet(summary: snapshot?.value["summary"] ?? .null)
        }
    }

    private func load() async {
        failed = false
        let captured = service.scope
        do {
            let result = try await service.load(.players(topicID: topicID))
            guard !Task.isCancelled, captured == service.scope else { return }
            snapshot = result
        } catch {
            if !Task.isCancelled, captured == service.scope { failed = true }
        }
    }

    /// MP `buildPlayerSheet` state words (shop-day roster: NOT_ARRIVED ⇒ pending, served ⇒ redeemed).
    private func players(_ snapshot: MerchantContentSnapshot) -> [Player] {
        let rows = snapshot.rows
        let shopDay = snapshot.value["viewType"].text == "SHOP_DAY_MERCHANT_ROSTER" || rows.contains { $0["entitlementStatus"].text != nil }
        return rows.enumerated().map { index, row in
            let state: String
            if shopDay {
                state = row["serviceStartedAt"].text != nil ? "redeemed" : (row["entitlementStatus"].text == "NOT_ARRIVED" ? "pending" : "arrived")
            } else {
                state = row["state"].text ?? (row["arrived"].flag == true ? "arrived" : "pending")
            }
            return Player(id: index, row: row, state: state)
        }
    }

    private func content(_ snapshot: MerchantContentSnapshot) -> some View {
        let summary = snapshot.value["summary"]
        let contacted = summary["contactedCount"].integer ?? 0
        var cells: [(id: String, title: LocalizedStringKey, value: String)] = [
            (id: "paid", title: "pqm.merchantinfo.customers.sold", value: LocaleDisplay.number(summary["paidCount"].integer ?? 0, locale: locale)),
            (id: "pending", title: "pqm.merchantinfo.customers.notArrived", value: LocaleDisplay.number(summary["pendingCount"].integer ?? 0, locale: locale)),
        ]
        if contacted > 0 { cells.append((id: "contacted", title: "pqm.merchantinfo.customers.contacted", value: LocaleDisplay.number(contacted, locale: locale))) }
        cells.append((id: "arrived", title: "pp7.merchantInfo.verify.done", value: LocaleDisplay.number(summary["arrivedCount"].integer ?? 0, locale: locale)))
        if let refunded = summary["refundedCount"].integer, refunded > 0 {
            cells.append((id: "refunded", title: "pqm.merchantinfo.customers.refunded", value: LocaleDisplay.number(refunded, locale: locale)))
        }
        let all = players(snapshot)
        var segments: [CYSegment<String>] = [CYSegment("all", "pqm.merchantinfo.customers.filter.all"),
                                             CYSegment("pending", "pqm.merchantinfo.customers.notArrived")]
        if contacted > 0 { segments.append(CYSegment("contacted", "pqm.merchantinfo.customers.contacted")) }
        segments.append(CYSegment("arrived", "pp7.merchantInfo.verify.done"))
        return VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            MerchantInfoMetricRow(cells: cells).padding(.horizontal, CYDS.Space.pageX)
            if let hint = snapshot.value["contactHint"].text, !hint.isEmpty {
                Text(verbatim: hint).cyText(.meta).foregroundStyle(.secondary).padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier("merchant.content.contactHint")
            }
            CYCardTabs(segments, selection: $filter) { key in
                page(all: all, filter: key)
            }
        }
    }

    private func kept(_ all: [Player], filter: String) -> [Player] {
        all.filter { player in
            switch filter {
            case "arrived": return player.state == "arrived" || player.state == "redeemed"
            case "contacted": return player.state == "contacted"
            case "pending": return player.state == "pending"
            default: return true
            }
        }
    }

    @ViewBuilder private func page(all: [Player], filter: String) -> some View {
        let rows = kept(all, filter: filter)
        let notSelling = all.isEmpty && [0, 7, 1, 2].contains(lifecycle ?? -1)
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            if notSelling {
                Text("pqm.merchantinfo.customers.notSelling").cyText(.bodyCompact).foregroundStyle(.secondary)
            } else if rows.isEmpty {
                Text(LocalizedStringKey(emptyKey(filter: filter, hasAny: !all.isEmpty))).cyText(.bodyCompact).foregroundStyle(.secondary)
            } else if filter == "all" {
                group("pqm.merchantinfo.customers.notArrived", rows.filter { $0.state == "pending" || $0.state == "contacted" })
                group("pp7.merchantInfo.verify.done", rows.filter { $0.state == "arrived" || $0.state == "redeemed" })
                group("pqm.merchantinfo.customers.refunded", rows.filter { $0.state == "refunded" })
            } else {
                ForEach(rows) { player in playerRow(player) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CYDS.Space.pageX)
    }

    private func emptyKey(filter: String, hasAny: Bool) -> String {
        if !hasAny { return filter == "all" ? "pqm.merchantinfo.customers.empty.none" : "pqm.merchantinfo.customers.empty.noneTab" }
        switch filter {
        case "pending": return "pqm.merchantinfo.customers.empty.pending"
        case "contacted": return "pqm.merchantinfo.customers.empty.contacted"
        case "arrived": return "pqm.merchantinfo.customers.empty.arrived"
        default: return "pqm.merchantinfo.customers.empty.filtered"
        }
    }

    @ViewBuilder private func group(_ title: LocalizedStringKey, _ rows: [Player]) -> some View {
        if !rows.isEmpty {
            HStack {
                Text(title).cyText(.meta, weight: .medium)
                Spacer(minLength: CYDS.Space.x2)
                Text(verbatim: LocaleDisplay.number(rows.count, locale: locale)).cyText(.meta, monospacedDigit: true).foregroundStyle(.secondary)
            }
            ForEach(rows) { player in playerRow(player) }
        }
    }

    private func playerRow(_ player: Player) -> some View {
        let row = player.row
        let name = row["name"].text ?? row["ticketName"].text ?? ""
        let session = row["sessionLabel"].text ?? row["participateDate"].text
        return HStack(alignment: .top, spacing: CYDS.Space.x3) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                if name.isEmpty { Text("pqm.merchantinfo.customers.noName").cyText(.bodyCompact, weight: .medium) }
                else { Text(verbatim: name).cyText(.bodyCompact, weight: .medium) }
                if let session, !session.isEmpty { Text(verbatim: session).cyText(.meta).foregroundStyle(.secondary) }
                else { Text("pqm.merchantinfo.customers.noSession").cyText(.meta).foregroundStyle(.secondary) }
                if let phone = row["phone"].text, !phone.isEmpty {
                    Text(verbatim: phone).cyText(.meta, monospacedDigit: true).textSelection(.enabled)
                }
            }
            Spacer(minLength: CYDS.Space.x2)
            CYStatusChip(LocalizedStringKey(stateKey(player.state)), tone: player.state == "pending" ? .warning : (player.state == "refunded" ? .neutral : .success))
        }
        .accessibilityElement(children: .combine)
    }

    private func stateKey(_ state: String) -> String {
        switch state {
        case "redeemed", "arrived": return "pp7.merchantInfo.verify.done"
        case "refunded": return "pqm.merchantinfo.customers.refunded"
        case "contacted": return "pqm.merchantinfo.customers.contacted"
        default: return "pqm.merchantinfo.customers.state.notArrived"
        }
    }
}

/// MP 定向广播 layer: recipients count, scope chips, a 50-character message, and 发送. Sending has no native route.
struct MerchantInfoBroadcastSheet: View {
    let summary: MerchantContentValue
    @Environment(\.locale) private var locale
    @State private var scope = "all"
    @State private var message = ""

    private var count: Int {
        switch scope {
        case "pending": return summary["pendingCount"].integer ?? 0
        case "arrived": return summary["arrivedCount"].integer ?? 0
        default: return summary["paidCount"].integer ?? 0
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                Text("pqm.merchantinfo.broadcast.title").cyText(.sheetTitle).frame(maxWidth: .infinity).accessibilityAddTraits(.isHeader)
                HStack {
                    Text("pqm.merchantinfo.broadcast.to").cyText(.bodyCompact, weight: .medium)
                    Spacer(minLength: CYDS.Space.x2)
                    Text("pqm.merchantinfo.broadcast.people \(count)").cyText(.bodyCompact, monospacedDigit: true)
                }
                HStack(spacing: CYDS.Space.x2) {
                    chip("all", "pqm.merchantinfo.broadcast.scope.all")
                    chip("pending", "pqm.merchantinfo.customers.notArrived")
                    chip("arrived", "pp7.merchantInfo.verify.done")
                }
                CYField(label: appLocalized("pqm.merchantinfo.broadcast.field", locale: locale),
                        placeholder: appLocalized("pqm.merchantinfo.broadcast.placeholder", locale: locale),
                        text: $message, maxLength: 50, multiline: true)
                Text("pqm.merchantinfo.gated.message").cyText(.meta).foregroundStyle(.secondary)
                Button {} label: { Text("pqm.merchantinfo.broadcast.send") }
                    .buttonStyle(.cy(.primary))
                    .disabled(true)
                    .accessibilityIdentifier("pqm.merchantinfo.broadcast.send")
            }
            .padding(CYDS.Space.pageX)
        }
    }

    private func chip(_ id: String, _ title: LocalizedStringKey) -> some View {
        Button { scope = id } label: {
            Text(title)
                .cyText(.meta, weight: scope == id ? Font.Weight.semibold : Font.Weight.regular)
                .padding(.horizontal, CYDS.Space.x3)
                .frame(minHeight: 44)
                .background(scope == id ? CYDS.Tone.raised : Color.clear, in: Capsule())
                .overlay(Capsule().strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
        }
        .buttonStyle(CYLiquidPressStyle())
        .accessibilityAddTraits(scope == id ? .isSelected : [])
    }
}

/// MP 更多 drawer, grouped by role and stage (`buildMoreGroups`). Rows with a native route open it; the rest are
/// listed with the gated tag.
@MainActor struct MerchantInfoMoreDrawer: View {
    let service: any MerchantContentServing
    @ObservedObject var workspace: MerchantInfoWorkspace
    let value: MerchantContentValue
    let topicID: Int?
    @Environment(\.merchantGameNodeDestination) private var gameNodeDestination
    @Environment(\.merchantCouponManagementDestination) private var couponManagementDestination

    private var isHost: Bool { value["host"].object != nil }

    var body: some View {
        NavigationStack {
            List {
                if isHost { hostGroups } else { joinGroups }
            }
            .listStyle(.insetGrouped)
            .appNavigationTitle("pqm.merchantinfo.qa.more")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    @ViewBuilder private var hostGroups: some View {
        let canEdit = value["host"]["canEdit"].flag != false
        Section {
            if let couponManagementDestination {
                NavigationLink { couponManagementDestination() } label: { MerchantInfoMoreRow(title: "pqm.merchantinfo.more.perk") }
            } else { MerchantInfoMoreRow(title: "pqm.merchantinfo.more.perk", tag: "pqm.merchantinfo.gated.tag") }
            MerchantInfoMoreRow(title: "pqm.merchantinfo.more.topic", sub: canEdit ? "pqm.merchantinfo.more.topicSub" : "pqm.merchantinfo.more.noEditRight",
                                tag: canEdit ? "pqm.merchantinfo.gated.tag" : "pqm.merchantinfo.more.unavailable")
        } header: { Text("pqm.merchantinfo.more.group.edit") }
        Section {
            MerchantInfoMoreRow(title: "pqm.merchantinfo.more.chapterOpen", tag: "pqm.merchantinfo.gated.tag")
        } header: { Text("pqm.merchantinfo.more.group.chapter") }
        Section { opsRows } header: { Text("pqm.merchantinfo.more.group.hostOps") }
        Section {
            MerchantInfoMoreRow(title: "pqm.merchantinfo.more.chapterFinish", tag: "pqm.merchantinfo.gated.tag", danger: true)
        } header: { Text("pqm.merchantinfo.more.group.finish") }
    }

    /// MP OPS rows: 这一站怎么接待 / 服务时段与接待容量 / 客户 / 暂停接待.
    @ViewBuilder private var opsRows: some View {
        if let topicID, let gameNodeDestination {
            NavigationLink { gameNodeDestination(service, .entries(topicID: topicID, focusPause: false)) } label: { MerchantInfoMoreRow(title: "pqm.merchantinfo.more.howto", sub: "pqm.merchantinfo.more.howtoSub") }
                .accessibilityIdentifier("merchant.content.gameNode.entries")
        } else { MerchantInfoMoreRow(title: "pqm.merchantinfo.more.howto", sub: "pqm.merchantinfo.more.howtoSub", tag: "pqm.merchantinfo.gated.tag") }
        MerchantInfoMoreRow(title: "pqm.merchantinfo.more.service", tag: "pqm.merchantinfo.gated.tag")
        Button { workspace.queue(.customer) } label: { MerchantInfoMoreRow(title: "pqm.merchantinfo.more.customer") }
            .accessibilityIdentifier("pqm.merchantinfo.more.customer")
        if let topicID, let gameNodeDestination {
            NavigationLink { gameNodeDestination(service, .entries(topicID: topicID, focusPause: true)) } label: { MerchantInfoMoreRow(title: "pqm.merchantinfo.more.pause", sub: "pqm.merchantinfo.more.pauseSub") }
                .accessibilityIdentifier("merchant.content.gameNode.pause")
        } else { MerchantInfoMoreRow(title: "pqm.merchantinfo.more.pause", sub: "pqm.merchantinfo.more.pauseSub", tag: "pqm.merchantinfo.gated.tag") }
    }

    @ViewBuilder private var joinGroups: some View {
        let facts = MerchantInfoJoinFacts(home: value, detail: workspace.joinDetail, activeStationID: workspace.activeStationID)
        switch facts.state {
        case .ended:
            Section {
                MerchantInfoMoreRow(title: "pqm.merchantinfo.more.review", tag: "pqm.merchantinfo.gated.tag")
                Button { workspace.queue(.finance) } label: { MerchantInfoMoreRow(title: "pqm.merchantinfo.primary.settlementReport") }
            } header: { Text("pqm.merchantinfo.more.group.ops") }
            Section { MerchantInfoMoreRow(title: "pqm.merchantinfo.more.support", tag: "pqm.merchantinfo.gated.tag") } header: { Text("pqm.merchantinfo.more.group.other") }
        case .pending, .rejected:
            Section {
                if let id = facts.registrationID, facts.canEdit {
                    NavigationLink { MerchantContentEditView(service: service, query: .registration(id: id), kind: .registrationEdit(id)) } label: {
                        MerchantInfoMoreRow(title: "pqm.merchantinfo.more.editRegistration", tag: "pqm.merchantinfo.more.editable")
                    }
                } else { MerchantInfoMoreRow(title: "pqm.merchantinfo.more.editRegistration", tag: "pqm.merchantinfo.more.unavailable") }
            } header: { Text("pqm.merchantinfo.more.group.registration") }
            Section { MerchantInfoMoreRow(title: "pqm.merchantinfo.more.service", tag: "pqm.merchantinfo.gated.tag") } header: { Text("pqm.merchantinfo.more.group.prepare") }
            Section {
                MerchantInfoMoreRow(title: "pqm.merchantinfo.more.support", tag: "pqm.merchantinfo.gated.tag")
                if let id = facts.registrationID {
                    NavigationLink { MerchantContentDocumentView(service: service, query: .registration(id: id)) } label: {
                        MerchantInfoMoreRow(title: "pqm.merchantinfo.primary.cancel", danger: true)
                    }
                }
            } header: { Text("pqm.merchantinfo.more.group.other") }
        case .confirmed, .running:
            Section {
                MerchantInfoMoreRow(title: "pqm.merchantinfo.more.editRegistration", sub: "pqm.merchantinfo.more.editLocked", tag: "pqm.merchantinfo.more.unavailable")
            } header: { Text("pqm.merchantinfo.more.group.registration") }
            Section { opsRows } header: { Text("pqm.merchantinfo.more.group.ops") }
            Section {
                MerchantInfoMoreRow(title: "pqm.merchantinfo.more.support", sub: "pqm.merchantinfo.more.supportSub", tag: "pqm.merchantinfo.gated.tag")
                MerchantInfoMoreRow(title: "pqm.merchantinfo.primary.contactToQuit", sub: "pqm.merchantinfo.more.quitSub", tag: "pqm.merchantinfo.gated.tag", danger: true)
            } header: { Text("pqm.merchantinfo.more.group.other") }
        case .cooped:
            Section { MerchantInfoMoreRow(title: "pqm.merchantinfo.more.support", tag: "pqm.merchantinfo.gated.tag") } header: { Text("pqm.merchantinfo.more.group.other") }
        }
    }
}

struct MerchantInfoMoreRow: View {
    let title: LocalizedStringKey
    var sub: LocalizedStringKey? = nil
    var tag: LocalizedStringKey? = nil
    var danger = false

    var body: some View {
        HStack(spacing: CYDS.Space.x3) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(title).cyText(.bodyCompact).foregroundStyle(danger ? CYColor.dangerText : Color.primary)
                if let sub { Text(sub).cyText(.meta).foregroundStyle(.secondary) }
            }
            Spacer(minLength: CYDS.Space.x2)
            if let tag { CYStatusChip(tag, tone: .neutral) }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}

/// MP `cy-qr-voucher`: join = 本站打卡码 (the existing node poster read); host = 本主题二维码 (no native route).
@MainActor struct MerchantInfoQRDrawer: View {
    let service: any MerchantContentServing
    let isHost: Bool
    let nodeID: Int?

    var body: some View {
        NavigationStack {
            Group {
                if !isHost, let nodeID {
                    MerchantContentDocumentView(service: service, query: .poster(nodeID: nodeID))
                } else {
                    List {
                        CYEmptyState(systemImage: "qrcode", isHost ? "pqm.merchantinfo.qr.hostTitle" : "pqm.merchantinfo.qr.stationTitle",
                                     detail: isHost ? "pqm.merchantinfo.qr.hostDesc" : "pqm.merchantinfo.qr.unavailable")
                        Text("pqm.merchantinfo.gated.message").cyText(.meta).foregroundStyle(.secondary)
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .appNavigationTitle(isHost ? "pqm.merchantinfo.qr.hostTitle" : "pqm.merchantinfo.qr.stationTitle")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// MP 分润明细 sheet. The finance read it needs is not a native route yet, so the sheet explains that.
struct MerchantInfoProfitDrawer: View {
    var body: some View {
        NavigationStack {
            List {
                CYEmptyState(systemImage: "chart.pie", "pqm.merchantinfo.profit.unavailable", detail: "pqm.merchantinfo.profit.detail")
                MerchantInfoMoreRow(title: "pqm.merchantinfo.profit.all", tag: "pqm.merchantinfo.gated.tag")
            }
            .listStyle(.insetGrouped)
            .appNavigationTitle("pqm.merchantinfo.profit.title")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// MP 选择供给角色 drawer (BL-183): pick 3–4 candidates of the theme, one of each role. Never pre-selects (there is no
/// read of the current choice). Saving has no route in the merchant workspace, so 保存 stays disabled.
struct MerchantInfoCircleRolesDrawer: View {
    let themeCode: String?
    @Environment(\.locale) private var locale
    @State private var picked: [String] = []

    private var issue: CircleThemeCatalog.Issue? { CircleThemeCatalog.validate(themeCode: themeCode, codes: picked) }

    var body: some View {
        NavigationStack {
            List {
                if let candidates = CircleThemeCatalog.theme(themeCode) {
                    Section {
                        ForEach(candidates) { candidate in
                            Button { toggle(candidate.code) } label: {
                                HStack(spacing: CYDS.Space.x3) {
                                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                        Text(verbatim: candidate.name).cyText(.bodyCompact, weight: .medium)
                                        (Text(LocalizedStringKey("parityB.circle.role." + candidate.role.rawValue)) + Text(verbatim: " · " + candidate.merchant))
                                            .cyText(.meta).foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: CYDS.Space.x2)
                                    CYStatusChip(picked.contains(candidate.code) ? "parityB.circle.picked" : "parityB.circle.unpicked",
                                                 tone: picked.contains(candidate.code) ? .success : .neutral)
                                }
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(picked.contains(candidate.code) ? .isSelected : [])
                        }
                    } header: { Text("parityB.circle.subtitle") } footer: { hint }
                } else {
                    Text("parityB.circle.unsupported").cyText(.bodyCompact).foregroundStyle(.secondary)
                }
                Section {
                    Button {} label: { Text("parityB.circle.save") }
                        .buttonStyle(.cy(.primary))
                        .disabled(true)
                        .listRowBackground(Color.clear)
                    Text("pqm.merchantinfo.gated.message").cyText(.meta).foregroundStyle(.secondary)
                }
            }
            .listStyle(.insetGrouped)
            .appNavigationTitle("parityB.circle.pick")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func toggle(_ code: String) {
        if let index = picked.firstIndex(of: code) { picked.remove(at: index) } else { picked.append(code) }
    }

    @ViewBuilder private var hint: some View {
        if !picked.isEmpty, let issue {
            switch issue {
            case .count: Text("parityB.circle.count")
            case .foreign: Text("parityB.circle.foreign")
            case .unknownTheme: Text("parityB.circle.unsupported")
            case .missing(let roles):
                let names = roles.map { appLocalized(String.LocalizationValue("parityB.circle.role." + $0.rawValue), locale: locale) }
                Text("parityB.circle.missing \(LocaleDisplay.list(names, locale: locale))")
            }
        }
    }
}
