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

/// Mini-program rpx → pt (screen width / 750; 375 pt board fallback).
/// vf 12-11: every MP merchantinfo metric below (project-host / project-join wxss) goes through this.
fileprivate enum MIParityMP {
    static func rpx(_ v: CGFloat) -> CGFloat { v * scale }
    static var scale: CGFloat { MainActor.assumeIsolated { () -> CGFloat in
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let w = scenes.first.map { min($0.screen.bounds.width, $0.screen.bounds.height) } ?? 375
        return (w > 0 ? w : 375) / 750 } }
    /// `--cy-radius-md` 24rpx.
    static var radiusMd: CGFloat { rpx(24) }
    /// `--cy-radius-lg` 32rpx (`.card`, `.tcard`, `.dcard`).
    static var radiusLg: CGFloat { rpx(32) }
    /// `--cy-radius-xl` 40rpx (`.pg` progress card).
    static var radiusXl: CGFloat { rpx(40) }
    /// `.pg-ask` amber tag radius 12rpx.
    static var radiusTag: CGFloat { rpx(12) }
    /// `.hero` height 480rpx.
    static var heroHeight: CGFloat { rpx(480) }
}

/// MP `.hero`: full-bleed route cover (480rpx), top/bottom scrim, the status pill bottom-right and (join) the shop's
/// own photo overlapping the lower-left edge (`.ident`).
struct MerchantInfoHero: View {
    let imageURL: URL?
    let statusKey: String
    let tone: CYStatusTone
    var badgeURL: URL? = nil
    @Environment(\.cyPalette) private var palette

    /// MP `.hero-status-dot` state colours.
    private var dot: Color {
        switch tone {
        case .success: return palette.success
        case .danger: return palette.danger
        case .warning: return palette.warning
        case .info, .rare: return palette.info
        case .neutral: return CYDS.Tone.onMedia
        }
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            MerchantTopicRemoteImage(url: imageURL)
                .frame(maxWidth: .infinity)
                .frame(height: MIParityMP.heroHeight)
                .clipped()
            heroScrim
            statusPill
        }
        .frame(height: MIParityMP.heroHeight)
        .overlay(alignment: .bottomLeading) { badge }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("pqm.merchantinfo.hero")
    }

    private var statusPill: some View {
        HStack(spacing: MIParityMP.rpx(12)) {
            Circle().fill(dot).frame(width: MIParityMP.rpx(12), height: MIParityMP.rpx(12)).accessibilityHidden(true)
            Text(LocalizedStringKey(statusKey)).cyText(.caption, weight: .medium).foregroundStyle(CYDS.Tone.onMedia)
        }
        .padding(.vertical, MIParityMP.rpx(10))
        .padding(.horizontal, MIParityMP.rpx(24))
        .background(CYDS.Tone.scrim, in: Capsule(style: .continuous))
        .padding(.trailing, MIParityMP.rpx(24))
        .padding(.bottom, MIParityMP.rpx(76))
    }

    @ViewBuilder private var badge: some View {
        if let badgeURL {
            let shape = RoundedRectangle(cornerRadius: MIParityMP.radiusMd, style: .continuous)
            MerchantTopicRemoteImage(url: badgeURL)
                .frame(width: MIParityMP.rpx(128), height: MIParityMP.rpx(128))
                .clipShape(shape)
                .overlay { shape.strokeBorder(palette.bgPage, lineWidth: MIParityMP.rpx(4)) }
                .padding(.leading, MIParityMP.rpx(24))
                .offset(y: MIParityMP.rpx(32))
                .accessibilityHidden(true)
        }
    }

    /// MP `.hero-scrim`: rgba(0,0,0,.24) → 0 at 42% → rgba(0,0,0,.62).
    private var heroScrim: some View {
        LinearGradient(stops: [
            .init(color: CYDS.Tone.mediaScrim.opacity(0.4), location: 0),
            .init(color: Color.clear, location: 0.42),
            .init(color: CYDS.Tone.mediaScrim, location: 1),
        ], startPoint: .top, endPoint: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// MP `.head`: page-title name, the meta line (calendar · clock, trailing role chip) and the `.chip` row.
struct MerchantInfoHeadLayout<Title: View, Meta: View>: View {
    let hasBadge: Bool
    let chips: [Text]
    let title: Title
    let meta: Meta
    @Environment(\.cyPalette) private var palette

    init(hasBadge: Bool = true, chips: [Text] = [], @ViewBuilder title: () -> Title, @ViewBuilder meta: () -> Meta) {
        self.hasBadge = hasBadge
        self.chips = chips
        self.title = title()
        self.meta = meta()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            title
                .cyText(.pageTitle)
                .foregroundStyle(palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .center, spacing: MIParityMP.rpx(24)) { meta }
                .padding(.top, MIParityMP.rpx(16))
            if !chips.isEmpty {
                HStack(spacing: MIParityMP.rpx(12)) {
                    ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in MerchantInfoChip(text: chip) }
                }
                .padding(.top, MIParityMP.rpx(20))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, MIParityMP.rpx(32))
        // `.head` 68rpx clears the `.ident` badge; `.head--no-badge` 32rpx.
        .padding(.top, hasBadge ? MIParityMP.rpx(68) : MIParityMP.rpx(32))
    }
}

/// MP `.meta-chip`: icon + 24rpx secondary text.
struct MerchantInfoMetaLabel: View {
    let systemImage: String
    let text: Text
    @Environment(\.cyPalette) private var palette

    var body: some View {
        HStack(spacing: MIParityMP.rpx(8)) {
            Image(systemName: systemImage).accessibilityHidden(true)
            text.fixedSize(horizontal: false, vertical: true)
        }
        .cyText(.caption)
        .foregroundStyle(palette.textTertiary)
    }
}

/// MP `.chip` (pill on `--cy-bg-accent-weak`, 24rpx medium body text); `small` = `.chip--sm`.
struct MerchantInfoChip: View {
    let text: Text
    var small = false
    @Environment(\.cyPalette) private var palette

    var body: some View {
        text
            .cyText(.caption, weight: small ? .regular : .medium)
            .foregroundStyle(palette.textSecondary)
            .padding(.vertical, small ? MIParityMP.rpx(6) : MIParityMP.rpx(8))
            .padding(.horizontal, small ? MIParityMP.rpx(16) : MIParityMP.rpx(20))
            .background(palette.brandSoft, in: Capsule(style: .continuous))
    }
}

/// MP `.qa`: the relation-entry row — 104rpx white circles, 40rpx glyph, 24rpx medium label. Gated cells stay
/// visible at `.qa-btn--off` opacity and explain themselves.
struct MerchantInfoQuickActionGrid: View {
    let items: [MerchantInfoQuickAction]
    let onTap: (MerchantInfoQuickAction) -> Void
    @Environment(\.cyPalette) private var palette

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(items) { item in
                Button { onTap(item) } label: {
                    VStack(spacing: MIParityMP.rpx(12)) {
                        Image(systemName: item.systemImage)
                            .cyText(.sectionTitle, weight: .regular)
                            .foregroundStyle(palette.textPrimary)
                            .frame(width: MIParityMP.rpx(104), height: MIParityMP.rpx(104))
                            .background(palette.bgElevated, in: Circle())
                            .accessibilityHidden(true)
                        Text(item.title)
                            .cyText(.caption, weight: .medium)
                            .foregroundStyle(palette.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                    .opacity(item.disabledReason == nil ? 1 : 0.35)
                }
                .buttonStyle(CYLiquidPressStyle())
                .accessibilityHint(item.disabledReason.map { Text(LocalizedStringKey($0)) } ?? Text(""))
                .accessibilityIdentifier("pqm.merchantinfo.qa." + item.id)
            }
        }
        .padding(.horizontal, MIParityMP.rpx(32))
        .padding(.top, MIParityMP.rpx(32))
        .padding(.bottom, MIParityMP.rpx(8))
    }
}

/// MP `.sec-head`: 32rpx bold title outside the card, `.sec-action` (24rpx medium secondary + arrow) on the right.
struct MerchantInfoSectionHeader: View {
    let title: LocalizedStringKey
    var trailing: Text? = nil
    var actionTitle: LocalizedStringKey? = nil
    var action: (() -> Void)? = nil
    @Environment(\.cyPalette) private var palette

    var body: some View {
        HStack(alignment: .center, spacing: MIParityMP.rpx(16)) {
            Text(title)
                .cyText(.cardTitle, weight: .bold)
                .foregroundStyle(palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: MIParityMP.rpx(16))
            if let trailing { trailing.cyText(.caption, weight: .medium).foregroundStyle(palette.textTertiary) }
            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: MIParityMP.rpx(8)) {
                        Text(actionTitle)
                        Image(systemName: "arrow.right").imageScale(.small).accessibilityHidden(true)
                    }
                    .cyText(.caption, weight: .medium)
                    .foregroundStyle(palette.textTertiary)
                    .frame(minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(CYLiquidPressStyle())
            }
        }
    }
}

/// MP `.sec`: padding 32rpx page-x / 32rpx top, `.sec-head` (margin-bottom 20rpx), then the content — in a white
/// `.card` (24rpx padding, 32rpx radius) unless `carded` is false (metrics, tcard and the progress card draw their own).
struct MerchantInfoSec<Content: View>: View {
    let title: LocalizedStringKey?
    let trailing: Text?
    let actionTitle: LocalizedStringKey?
    let action: (() -> Void)?
    let carded: Bool
    let content: Content
    @Environment(\.cyPalette) private var palette

    init(_ title: LocalizedStringKey? = nil, trailing: Text? = nil, actionTitle: LocalizedStringKey? = nil,
         action: (() -> Void)? = nil, carded: Bool = true, @ViewBuilder content: () -> Content) {
        self.title = title
        self.trailing = trailing
        self.actionTitle = actionTitle
        self.action = action
        self.carded = carded
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                MerchantInfoSectionHeader(title: title, trailing: trailing, actionTitle: actionTitle, action: action)
                    .padding(.bottom, MIParityMP.rpx(20))
            }
            if carded {
                VStack(alignment: .leading, spacing: MIParityMP.rpx(20)) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(MIParityMP.rpx(24))
                    .background(palette.bgElevated, in: RoundedRectangle(cornerRadius: MIParityMP.radiusLg, style: .continuous))
            } else {
                content
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, MIParityMP.rpx(32))
        .padding(.top, MIParityMP.rpx(32))
    }
}

/// One MP `.metric` cell.
struct MerchantInfoMetricCell: Identifiable {
    let id: String
    let title: LocalizedStringKey
    let value: String
    /// `.metric-n--pending` (danger) / `--done` (success); nil = title colour.
    var tint: Color? = nil
    var identifier: String? = nil
}

/// MP `.metrics`: one white `.metric` card per figure (24rpx radius, 60rpx medium number over a 22rpx label), 16rpx gap.
struct MerchantInfoMetricCells: View {
    let cells: [MerchantInfoMetricCell]
    @Environment(\.cyPalette) private var palette

    var body: some View {
        HStack(alignment: .top, spacing: MIParityMP.rpx(16)) {
            ForEach(cells) { cell in
                VStack(spacing: MIParityMP.rpx(8)) {
                    Text(verbatim: cell.value)
                        .cyText(.pageTitle, weight: .medium, monospacedDigit: true)
                        .foregroundStyle(cell.tint ?? palette.textPrimary)
                    Text(cell.title)
                        .cyText(.caption)
                        .foregroundStyle(palette.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.vertical, MIParityMP.rpx(24))
                .padding(.horizontal, MIParityMP.rpx(8))
                .background(palette.bgElevated, in: RoundedRectangle(cornerRadius: MIParityMP.radiusMd, style: .continuous))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(cell.identifier ?? "pqm.merchantinfo.metric." + cell.id)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// MP `.tcard` 主题: 192rpx cover (only when there is one), 32rpx bold name, structure line, 打开剧情与玩法 →.
struct MerchantInfoTopicCard: View {
    let name: String?
    let structure: Text?
    let imageURL: URL?
    @Environment(\.cyPalette) private var palette

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: MIParityMP.radiusLg, style: .continuous)
        HStack(alignment: .top, spacing: MIParityMP.rpx(24)) {
            if let imageURL {
                MerchantTopicRemoteImage(url: imageURL)
                    .frame(width: MIParityMP.rpx(192), height: MIParityMP.rpx(192))
                    .clipShape(RoundedRectangle(cornerRadius: MIParityMP.radiusMd, style: .continuous))
            }
            VStack(alignment: .leading, spacing: MIParityMP.rpx(12)) {
                Group {
                    if let name, !name.isEmpty { Text(verbatim: name) } else { Text("pp7.merchantInfo.unnamedRoute") }
                }
                .cyText(.cardTitle, weight: .bold)
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                if let structure { structure.cyText(.caption).foregroundStyle(palette.textTertiary) }
                HStack(spacing: MIParityMP.rpx(8)) {
                    Text("pqm.merchantinfo.topic.open")
                    Image(systemName: "arrow.right").imageScale(.small).accessibilityHidden(true)
                }
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(palette.textPrimary)
            }
            .frame(maxWidth: .infinity, minHeight: MIParityMP.rpx(152), alignment: .topLeading)
            .padding(.top, MIParityMP.rpx(4))
        }
        .padding(.vertical, MIParityMP.rpx(20))
        .padding(.leading, MIParityMP.rpx(20))
        .padding(.trailing, MIParityMP.rpx(24))
        .background(palette.bgElevated, in: shape)
        .contentShape(shape)
        .accessibilityElement(children: .combine)
    }
}

/// MP `.pg` 进度 rows: a 36rpx dot on a 4rpx rail per step (done = filled magenta with a white tick, current = magenta
/// ring with a soft halo, to-do = white, locked = blue ring + lock), the label, the current step's blue status or the
/// amber lock tag, and its "still missing" sub-items with the blue inline link that opens the matching drawer.
struct MerchantInfoTimeline: View {
    let items: [MerchantInfoTimelineItem]
    var actionsEnabled = true
    let onAction: (MerchantInfoAction) -> Void
    @Environment(\.cyPalette) private var palette

    /// MP progress magenta (`.pg-dot--done`, owner reference video). No semantic token carries it; the nearest palette
    /// colour is the sticker play-kit pink.
    private var magenta: Color { palette.playkitSticker }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                row(item, isLast: index == items.count - 1)
            }
        }
    }

    @ViewBuilder private func dot(_ item: MerchantInfoTimelineItem) -> some View {
        let size = MIParityMP.rpx(36)
        ZStack {
            if item.lock != nil && item.mark == .wait {
                Circle().fill(palette.bgElevated)
                Circle().strokeBorder(CYDS.Tone.link, lineWidth: MIParityMP.rpx(3))
                Image(systemName: "lock.fill").cyText(.caption, weight: .bold).imageScale(.small).foregroundStyle(CYDS.Tone.link)
            } else {
                switch item.mark {
                case .done:
                    Circle().fill(magenta)
                    Image(systemName: "checkmark").cyText(.caption, weight: .bold).imageScale(.small).foregroundStyle(CYDS.Tone.onMedia)
                case .now:
                    Circle().fill(magenta.opacity(0.14)).frame(width: size + MIParityMP.rpx(16), height: size + MIParityMP.rpx(16))
                    Circle().fill(palette.bgElevated).frame(width: size, height: size)
                    Circle().strokeBorder(magenta, lineWidth: MIParityMP.rpx(4)).frame(width: size, height: size)
                case .wait:
                    Circle().fill(palette.bgElevated)
                    Circle().strokeBorder(palette.borderSubtle, lineWidth: MIParityMP.rpx(2))
                case .bad:
                    Circle().fill(palette.danger)
                    Image(systemName: "xmark").cyText(.caption, weight: .bold).imageScale(.small).foregroundStyle(CYDS.Tone.onMedia)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func titleWeight(_ item: MerchantInfoTimelineItem) -> Font.Weight {
        if item.lock != nil { return .semibold }
        switch item.mark {
        case .now, .bad: return .semibold
        case .done, .wait: return .medium
        }
    }

    private func titleColor(_ item: MerchantInfoTimelineItem) -> Color {
        if item.lock != nil { return palette.textPrimary }
        switch item.mark {
        case .now, .bad: return palette.textPrimary
        case .done, .wait: return palette.textTertiary
        }
    }

    private func row(_ item: MerchantInfoTimelineItem, isLast: Bool) -> some View {
        HStack(alignment: .top, spacing: MIParityMP.rpx(24)) {
            dot(item)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: MIParityMP.rpx(16)) {
                    Text(item.title).cyText(.bodyCompact, weight: titleWeight(item)).foregroundStyle(titleColor(item))
                    if let time = item.time { time.cyText(.caption, monospacedDigit: true).foregroundStyle(palette.textTertiary) }
                    Spacer(minLength: MIParityMP.rpx(16))
                    if let status = item.status {
                        Text(status).cyText(.caption, weight: .semibold).foregroundStyle(item.mark == .bad ? palette.danger : CYDS.Tone.link)
                    } else if let lock = item.lock {
                        Text(lock)
                            .cyText(.caption, weight: .semibold)
                            .foregroundStyle(palette.warning)
                            .padding(.vertical, MIParityMP.rpx(4))
                            .padding(.horizontal, MIParityMP.rpx(18))
                            .background(palette.warningSoft, in: RoundedRectangle(cornerRadius: MIParityMP.radiusTag, style: .continuous))
                    }
                }
                .frame(minHeight: MIParityMP.rpx(36))
                if let detail = item.detail {
                    detail.cyText(.caption).foregroundStyle(palette.textTertiary).fixedSize(horizontal: false, vertical: true)
                        .padding(.top, MIParityMP.rpx(8))
                }
                if !item.subs.isEmpty {
                    VStack(alignment: .leading, spacing: MIParityMP.rpx(16)) {
                        ForEach(item.subs) { sub in subRow(sub) }
                    }
                    .padding(.top, MIParityMP.rpx(16))
                }
            }
            .padding(.bottom, isLast ? 0 : MIParityMP.rpx(48))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // `.pg-line`: 4rpx rail from under the dot to the next row, magenta once the step is done.
        .background(alignment: .topLeading) {
            if !isLast {
                Rectangle()
                    .fill(item.mark == .done ? magenta : palette.bgSurfaceSubtle)
                    .frame(width: MIParityMP.rpx(4))
                    .padding(.top, MIParityMP.rpx(40))
                    .padding(.leading, MIParityMP.rpx(16))
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func subRow(_ sub: MerchantInfoTimelineSub) -> some View {
        HStack(alignment: .center, spacing: MIParityMP.rpx(16)) {
            Circle()
                .fill(sub.ok ? CYDS.Tone.disabledFill : magenta)
                .frame(width: MIParityMP.rpx(10), height: MIParityMP.rpx(10))
                .accessibilityHidden(true)
            sub.text
                .cyText(.caption)
                .foregroundStyle(sub.ok ? palette.textTertiary : palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if actionsEnabled, let action = sub.action, let title = sub.actionTitle {
                Button { onAction(action) } label: {
                    HStack(spacing: MIParityMP.rpx(4)) {
                        Text(title)
                        Image(systemName: "chevron.right").imageScale(.small).accessibilityHidden(true)
                    }
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.link)
                    .frame(minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(CYLiquidPressStyle())
                .accessibilityIdentifier("pqm.merchantinfo.progress." + sub.id)
            }
        }
    }
}

/// MP `.pg` card: white, 40rpx radius, padding 32 / 32 / 8rpx. Host puts its `.pg-h` (36rpx bold 进度 + 22rpx
/// `.pg-hr`) inside the card and sits it 48rpx below the last section; join titles it with a `.sec-head` outside.
struct MerchantInfoProgressCard: View {
    var title: LocalizedStringKey? = nil
    var trailing: Text? = nil
    let items: [MerchantInfoTimelineItem]
    var actionsEnabled = true
    /// Host `.pg` margin: 48rpx top, page-x sides, 64rpx bottom.
    var standalone = false
    let onAction: (MerchantInfoAction) -> Void
    @Environment(\.cyPalette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                HStack(alignment: .firstTextBaseline, spacing: MIParityMP.rpx(16)) {
                    Text(title).cyText(.sectionTitle, weight: .bold).foregroundStyle(palette.textPrimary).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: MIParityMP.rpx(16))
                    if let trailing { trailing.cyText(.caption).foregroundStyle(palette.textTertiary) }
                }
                .padding(.bottom, MIParityMP.rpx(24))
            }
            MerchantInfoTimeline(items: items, actionsEnabled: actionsEnabled, onAction: onAction)
        }
        .padding(.top, MIParityMP.rpx(32))
        .padding(.horizontal, MIParityMP.rpx(32))
        .padding(.bottom, MIParityMP.rpx(8))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.bgElevated, in: RoundedRectangle(cornerRadius: MIParityMP.radiusXl, style: .continuous))
        .padding(.horizontal, standalone ? MIParityMP.rpx(32) : 0)
        .padding(.top, standalone ? MIParityMP.rpx(48) : 0)
        .padding(.bottom, standalone ? MIParityMP.rpx(64) : 0)
    }
}

/// A navigation row inside an MP white `.card` (label + chevron, 44pt tap target), for the native-only links the MP
/// page reaches through its drawers.
struct MerchantInfoCardLink<RowLabel: View>: View {
    let label: RowLabel
    @Environment(\.cyPalette) private var palette

    init(@ViewBuilder label: () -> RowLabel) { self.label = label() }

    var body: some View {
        HStack(spacing: MIParityMP.rpx(16)) {
            label
                .cyText(.bodyCompact, weight: .medium)
                .foregroundStyle(palette.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(palette.textTertiary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: CYDS.Size.touch)
        .contentShape(Rectangle())
    }
}

/// MP `.bottom-bar` content padding / `.foot-space`, exposed for the document's scroll page.
enum MerchantInfoPageMetrics {
    /// `--cy-page-x` 32rpx.
    static var pageX: CGFloat { MIParityMP.rpx(32) }
    /// `.page-pad` + spacing under the last section.
    static var footPad: CGFloat { MIParityMP.rpx(48) }
    /// `.card-cover` 296rpx.
    static var assignedCoverHeight: CGFloat { MIParityMP.rpx(296) }
    /// `.card-hr` / `.prep-hint` 20rpx gaps.
    static var hairlineGap: CGFloat { MIParityMP.rpx(20) }
    /// `.game-img` 160rpx.
    static var playImage: CGFloat { MIParityMP.rpx(160) }
    /// `.reward` / `.creator` 20rpx padding and gap.
    static var rewardGap: CGFloat { MIParityMP.rpx(20) }
    /// `.todo-box` 36rpx, `--cy-radius-sm` corner.
    static var todoBox: CGFloat { MIParityMP.rpx(36) }
    static var todoRadius: CGFloat { MIParityMP.rpx(8) }
    /// `.contact-host` 96rpx pill.
    static var contactHeight: CGFloat { MIParityMP.rpx(96) }
    /// `.bottom-bar` bottom padding (`--cy-space-3` over the safe area).
    static var barBottom: CGFloat { MIParityMP.rpx(24) }
    /// `.rules` min height 88rpx.
    static var rulesHeight: CGFloat { MIParityMP.rpx(88) }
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

/// Upper half of the join view: hero, head, rejection notice, quick actions, 核销, 承接的章节, 这一站玩什么, 主题, 进度.
/// vf 12-11: MP `.sec` blocks on the flat page (titles outside white cards), not list sections.
@MainActor struct MerchantInfoJoinSections: View {
    let service: any MerchantContentServing
    @ObservedObject var workspace: MerchantInfoWorkspace
    let value: MerchantContentValue
    let topicID: Int?
    let readOnly: Bool
    @Environment(\.locale) private var locale
    @Environment(\.cyPalette) private var palette

    private var facts: MerchantInfoJoinFacts { MerchantInfoJoinFacts(home: value, detail: workspace.joinDetail, activeStationID: workspace.activeStationID) }
    private var routeTopicID: Int? { topicID ?? value["topic"]["id"].integer }
    private var ledgerAction: (() -> Void)? { readOnly ? nil : { workspace.open(.ledger) } }
    private var ledgerTitle: LocalizedStringKey? { readOnly ? nil : "pqm.merchantinfo.ledger" }

    var body: some View {
        let facts = self.facts
        if !facts.stations.isEmpty {
            // pq-last (MP project-join wxml:12-21): 你在本主题承接了 N 站 + the station chips, above the hero.
            MerchantInfoStationSwitcher(stations: facts.stations, activeID: facts.registrationID) { id in
                workspace.activeStationID = id
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
        MerchantInfoHero(imageURL: facts.coverURL, statusKey: facts.stateKey, tone: facts.stateTone, badgeURL: facts.badgeURL)
            .task(id: facts.registrationID) {
                if let id = facts.registrationID { await workspace.loadJoinDetail(service: service, registrationID: id) }
            }
        head(facts)
        if workspace.joinDetailFailed, let id = facts.registrationID {
            MerchantInfoSec {
                Text("pqm.merchantinfo.join.detailFailed").cyText(.caption).foregroundStyle(palette.textTertiary)
                Button("action.retry") { Task { await workspace.loadJoinDetail(service: service, registrationID: id) } }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("pqm.merchantinfo.join.retry")
            }
        }
        if facts.state == .rejected {
            // MP `.reject`: danger-soft strip, 24rpx bold danger title over 28rpx title-colour reason.
            MerchantInfoSec(carded: false) {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text("pqm.merchantinfo.join.rejectTitle").cyText(.caption, weight: .bold).foregroundStyle(palette.danger)
                    facts.reasonText.cyText(.bodyCompact).foregroundStyle(palette.textPrimary).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYDS.Space.x3)
                .background(palette.dangerSoft, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("pqm.merchantinfo.join.reject")
        }
        if !readOnly, !facts.quickActions.isEmpty {
            MerchantInfoQuickActionGrid(items: facts.quickActions) { workspace.tap($0) }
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
                MerchantInfoSec("pqm.merchantinfo.progress", carded: false) {
                    MerchantInfoProgressCard(items: steps, actionsEnabled: !readOnly) { workspace.open($0) }
                }
            }
        }
    }

    @ViewBuilder private func head(_ facts: MerchantInfoJoinFacts) -> some View {
        let chips: [Text] = facts.total > 0 ? [Text("pqm.merchantinfo.join.headcount \(facts.total)")] : []
        MerchantInfoHeadLayout(hasBadge: facts.badgeURL != nil, chips: chips) {
            Group {
                if let name = facts.name { Text(verbatim: name) } else { Text("pp7.merchantInfo.unnamedRoute") }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("merchant.content.field.name"))
            .accessibilityValue(facts.name.map { Text(verbatim: $0) } ?? Text("pp7.merchantInfo.unnamedRoute"))
            .accessibilityIdentifier("merchant.content.readField.name")
        } meta: {
            MerchantInfoMetaLabel(systemImage: "calendar", text: scheduleText(facts))
            if facts.state != .rejected, let sub = facts.stateSub {
                MerchantInfoMetaLabel(systemImage: "clock", text: sub)
            }
        }
    }

    private func scheduleText(_ facts: MerchantInfoJoinFacts) -> Text {
        guard let start = facts.startDate, let end = facts.endDate else { return Text("pp7.merchantInfo.scheduleTBD") }
        return Text(verbatim: appLocalized("pp7.merchantInfo.schedule \(LocaleDisplay.monthDay(start, locale: locale, timeZone: MerchantInfoDates.zone)) \(LocaleDisplay.monthDay(end, locale: locale, timeZone: MerchantInfoDates.zone))", locale: locale))
    }

    @ViewBuilder private func fulfillment(_ facts: MerchantInfoJoinFacts) -> some View {
        MerchantInfoSec("pp7.merchantInfo.verify", actionTitle: ledgerTitle, action: ledgerAction, carded: false) {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                MerchantInfoMetricCells(cells: [
                    .init(id: "pending", title: "pqm.merchantinfo.join.metric.pending",
                          value: LocaleDisplay.number(max(0, facts.total - facts.verified), locale: locale), tint: palette.danger),
                    .init(id: "verified", title: "pqm.merchantinfo.join.metric.verified",
                          value: LocaleDisplay.number(facts.verified, locale: locale), tint: palette.success),
                    .init(id: "total", title: "pqm.merchantinfo.join.metric.total", value: LocaleDisplay.number(facts.total, locale: locale)),
                ])
                // MP `.checkin-actions`: hint, then the QR button (the page's one primary stays in the bottom bar).
                if facts.nodeID != nil, facts.state == .running, !readOnly {
                    Text("pqm.merchantinfo.qr.stationDesc").cyText(.caption).foregroundStyle(palette.textTertiary)
                    Button("pqm.merchantinfo.join.showQr") { workspace.open(.qr) }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("pqm.merchantinfo.join.showQr")
                }
            }
        }
    }

    /// MP `.card--flush` 我承接的: 296rpx chapter cover with a bottom scrim, then eyebrow / 36rpx bold value / node,
    /// a hairline, and the 分润比例 · 已分润 tail.
    @ViewBuilder private func assigned(_ facts: MerchantInfoJoinFacts) -> some View {
        let chapter = facts.detail["chapterName"].text ?? ""
        let node = facts.detail["nodeName"].text ?? ""
        let value = chapter.isEmpty ? node : chapter
        let header: LocalizedStringKey = chapter.isEmpty ? "pqm.merchantinfo.join.assignedNode" : "pqm.merchantinfo.join.assignedChapter"
        MerchantInfoSec(header, carded: false) {
            VStack(alignment: .leading, spacing: 0) {
                if let cover = facts.chapterImageURL {
                    MerchantTopicRemoteImage(url: cover)
                        .frame(maxWidth: .infinity)
                        .frame(height: MerchantInfoPageMetrics.assignedCoverHeight)
                        .clipped()
                        .overlay {
                            LinearGradient(stops: [
                                .init(color: Color.clear, location: 0.4),
                                .init(color: CYDS.Tone.mediaScrim, location: 1),
                            ], startPoint: .top, endPoint: .bottom)
                            .accessibilityHidden(true)
                        }
                }
                VStack(alignment: .leading, spacing: 0) {
                    Group {
                        (!chapter.isEmpty && !node.isEmpty ? Text("pqm.merchantinfo.join.currentChapter") : Text("pqm.merchantinfo.join.currentNode"))
                            .cyText(.caption, weight: .medium).foregroundStyle(palette.textPlaceholder)
                        Group {
                            if value.isEmpty { Text("pqm.merchantinfo.join.unassigned") } else { Text(verbatim: value) }
                        }
                        .cyText(.sectionTitle, weight: .bold)
                        .foregroundStyle(palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, CYDS.Space.x1)
                        if !chapter.isEmpty, !node.isEmpty {
                            Text(verbatim: node).cyText(.caption, weight: .medium).foregroundStyle(palette.textSecondary)
                                .padding(.top, CYDS.Space.x1)
                        }
                        Divider().overlay(palette.borderSubtle).padding(.vertical, MerchantInfoPageMetrics.hairlineGap)
                        shareLine(facts).cyText(.caption).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                    if facts.state == .confirmed, !readOnly {
                        Button("pqm.merchantinfo.join.startHosting") { workspace.open(.scan) }
                            .buttonStyle(.cy(.secondary))
                            .padding(.top, CYDS.Space.x3)
                            .accessibilityIdentifier("pqm.merchantinfo.join.startHosting")
                    }
                }
                .padding(CYDS.Space.x3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.bgElevated)
            .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        }
    }

    /// MP `.fact-tail`: secondary keys, title-colour semibold values.
    private func shareLine(_ facts: MerchantInfoJoinFacts) -> Text {
        let key = palette.textTertiary, strong = palette.textPrimary
        let rate = facts.detail["sharingRate"].display.flatMap { Double($0) }
        var line = Text("pqm.merchantinfo.join.shareRate").foregroundStyle(key) + Text(verbatim: " ")
        if let rate, rate > 0 { line = line + Text(verbatim: LocaleDisplay.percent(rate / 100, locale: locale)).foregroundStyle(strong).fontWeight(.semibold) }
        else { line = line + Text("pqm.merchantinfo.join.tbdShort").foregroundStyle(strong).fontWeight(.semibold) }
        if let amount = facts.detail["sharingAmount"].display, let number = Double(amount), number > 0 {
            line = line + Text(verbatim: " · ").foregroundStyle(key) + Text("pqm.merchantinfo.join.shared").foregroundStyle(key) + Text(verbatim: " ")
                + Text(verbatim: LocaleDisplay.money(text: amount, locale: locale)).foregroundStyle(strong).fontWeight(.semibold)
        }
        return line
    }

    @ViewBuilder private func play(_ facts: MerchantInfoJoinFacts) -> some View {
        let template = facts.detail["templateDetail"]
        let templateReady = (facts.detail["templateId"].integer ?? 0) > 0 || facts.detail["templateId"].text?.isEmpty == false
        MerchantInfoSec("pqm.merchantinfo.play.title") {
            if template.object != nil {
                MerchantInfoPlayCard(template: template, fallbackName: facts.detail["templateName"].text,
                                     isCreator: template["memberId"].display != nil && template["memberId"].display == facts.detail["memberId"].display)
            } else if !templateReady {
                // MP `.sec-empty--todo`: danger, semibold.
                Text("pqm.merchantinfo.play.notConfigured").cyText(.caption, weight: .semibold).foregroundStyle(palette.danger)
            } else if let name = facts.detail["templateName"].text, !name.isEmpty {
                Text(verbatim: name).cyText(.caption).foregroundStyle(palette.textTertiary)
            } else {
                Text("pqm.merchantinfo.play.unnamedTemplate").cyText(.caption).foregroundStyle(palette.textTertiary)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pqm.merchantinfo.play")
    }

    @ViewBuilder private func topicSection(_ facts: MerchantInfoJoinFacts) -> some View {
        MerchantInfoSec("pqm.merchantinfo.topic", carded: false) {
            let card = MerchantInfoTopicCard(name: facts.name, structure: nil, imageURL: facts.coverURL)
            if let id = routeTopicID, id > 0 {
                NavigationLink { MerchantContentDocumentView(service: service, query: .chapters(topicID: id)) } label: { card }
                    .buttonStyle(CYLiquidPressStyle())
                    .accessibilityIdentifier("pqm.merchantinfo.topicCard")
            } else { card }
        }
    }
}

/// MP `.game` card: 160rpx template photo, 28rpx semibold name, small chips, how the shop verifies, the answer box
/// (only when the server sent it), the 玩家可获得 strip and the creator note.
struct MerchantInfoPlayCard: View {
    let template: MerchantContentValue
    let fallbackName: String?
    let isCreator: Bool
    @Environment(\.cyPalette) private var palette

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

    private var chips: [Text] {
        var chips: [Text] = []
        if let players = template["players"].display, !players.isEmpty { chips.append(Text(verbatim: players)) }
        if let minutes = template["duration"].integer, minutes > 0 { chips.append(Text("merchant.wire2.template.minutes \(minutes)")) }
        if let difficulty = template["difficulty"].display, !difficulty.isEmpty { chips.append(Text("pqm.merchantinfo.play.difficulty \(difficulty)")) }
        return chips
    }

    var body: some View {
        let inner = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(alignment: .top, spacing: CYDS.Space.x3) {
                MerchantTopicRemoteImage(url: MerchantInfoFacts.firstImage(template["imgUrl"]))
                    .frame(width: MerchantInfoPageMetrics.playImage, height: MerchantInfoPageMetrics.playImage)
                    .clipShape(inner)
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Group {
                        if let name = template["title"].text ?? fallbackName, !name.isEmpty { Text(verbatim: name) }
                        else { Text("pqm.merchantinfo.play.unnamedTemplate") }
                    }
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    let chips = self.chips
                    if !chips.isEmpty {
                        HStack(spacing: CYDS.Space.x2) {
                            ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in MerchantInfoChip(text: chip, small: true) }
                        }
                    }
                    if let verifyKey { Text(verifyKey).cyText(.caption).foregroundStyle(palette.textTertiary).fixedSize(horizontal: false, vertical: true) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let answer {
                // MP `.game-answer`: subtle box, 24rpx placeholder label, 28rpx semibold value.
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    if let question = template["questionName"].text, !question.isEmpty {
                        Text(verbatim: question).cyText(.caption).foregroundStyle(palette.textTertiary).fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                        Text("pqm.merchantinfo.play.answer").cyText(.caption).foregroundStyle(palette.textPlaceholder)
                        Text(verbatim: answer).cyText(.bodyCompact, weight: .semibold).foregroundStyle(palette.textPrimary).textSelection(.enabled)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYDS.Space.x3)
                .background(palette.bgPage, in: inner)
                .accessibilityElement(children: .combine)
            }
            let medal = template["medalName"].text ?? ""
            let xp = template["xpValue"].integer ?? 0
            if !medal.isEmpty || xp > 0 {
                // MP `.reward`: card-2 strip, medal glyph, 24rpx semibold title over the medal · 探索值 line.
                HStack(alignment: .center, spacing: MerchantInfoPageMetrics.rewardGap) {
                    Image(systemName: "rosette").cyText(.sectionTitle).foregroundStyle(palette.textPrimary).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CYDS.Space.x1 / 2) {
                        Text("pqm.merchantinfo.play.reward").cyText(.caption, weight: .semibold).foregroundStyle(palette.textPrimary)
                        HStack(spacing: CYDS.Space.x3) {
                            if !medal.isEmpty { Text(verbatim: medal).foregroundStyle(palette.textSecondary) }
                            if xp > 0 { Text("pqm.merchantinfo.play.xp \(xp)").foregroundStyle(palette.textTertiary) }
                        }
                        .cyText(.caption)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, MerchantInfoPageMetrics.rewardGap)
                .padding(.horizontal, CYDS.Space.x3)
                .background(palette.bgSurfaceSubtle, in: inner)
                .accessibilityElement(children: .combine)
            }
            if isCreator {
                Label { Text("pqm.merchantinfo.play.creator") } icon: { Image(systemName: "sparkles").accessibilityHidden(true) }
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(palette.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(MerchantInfoPageMetrics.rewardGap)
                    .background(palette.bgSurfaceSubtle, in: inner)
            }
        }
    }
}

/// Lower half of the join view: 开场前要准备 (confirmed / running) and the coop-only partner card.
@MainActor struct MerchantInfoJoinPrepSections: View {
    @ObservedObject var workspace: MerchantInfoWorkspace
    let value: MerchantContentValue
    @Environment(\.cyPalette) private var palette

    var body: some View {
        let facts = MerchantInfoJoinFacts(home: value, detail: workspace.joinDetail, activeStationID: workspace.activeStationID)
        if facts.state == .confirmed || facts.state == .running {
            let detail = facts.detail
            let template = detail["templateDetail"]
            let hasTemplate = !(detail["templateName"].text ?? "").isEmpty || (detail["templateId"].integer ?? 0) > 0
            let hasPerk = (detail["validationMethod"].integer ?? 0) > 0 || (detail["couponId"].integer ?? 0) > 0
            let hasImage = !(detail["picUrl"].text ?? "").isEmpty || !(detail["nodeImgUrl"].text ?? "").isEmpty
            MerchantInfoSec("pqm.merchantinfo.prep.title") {
                if let materials = template["requiredMaterials"].text, !materials.isEmpty {
                    prepField("pqm.merchantinfo.prep.materials", Text(verbatim: materials))
                    Divider().overlay(palette.borderSubtle)
                }
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    todo(hasTemplate, done: "pqm.merchantinfo.prep.templateDone", missing: "pqm.merchantinfo.prep.templateMissing")
                    todo(hasPerk, done: "pqm.merchantinfo.prep.perkDone", missing: "pqm.merchantinfo.prep.perkMissing")
                    todo(hasImage, done: "pqm.merchantinfo.prep.imageDone", missing: "pqm.merchantinfo.prep.imageMissing")
                }
                Divider().overlay(palette.borderSubtle)
                Text("pqm.merchantinfo.prep.hint").cyText(.caption).foregroundStyle(palette.textTertiary).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("pqm.merchantinfo.prep")
        }
        if facts.coopOnly {
            MerchantInfoSec("pqm.merchantinfo.coop.title") {
                if let terms = facts.coopInvite["terms"].text, !terms.isEmpty {
                    prepField("pqm.merchantinfo.coop.terms", Text(verbatim: terms))
                }
                if let accepted = facts.coopInvite["handleTime"].text, !accepted.isEmpty {
                    prepField("pqm.merchantinfo.coop.accepted", Text(verbatim: accepted))
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("pqm.merchantinfo.coop")
        }
    }

    /// MP `.prep-label` (24rpx secondary) over `.prep-text` (28rpx title colour).
    private func prepField(_ label: LocalizedStringKey, _ text: Text) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text(label).cyText(.caption).foregroundStyle(palette.textTertiary)
            text.cyText(.bodyCompact).foregroundStyle(palette.textPrimary).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// MP `.todo`: 36rpx box (title-colour fill + tick when done), danger text when missing, struck placeholder when done.
    private func todo(_ done: Bool, done doneKey: LocalizedStringKey, missing: LocalizedStringKey) -> some View {
        let box = RoundedRectangle(cornerRadius: MerchantInfoPageMetrics.todoRadius, style: .continuous)
        return HStack(alignment: .center, spacing: CYDS.Space.x2) {
            ZStack {
                if done {
                    box.fill(palette.textPrimary)
                    Image(systemName: "checkmark").cyText(.caption, weight: .bold).imageScale(.small).foregroundStyle(palette.textInverse)
                } else {
                    box.strokeBorder(palette.borderStrong, lineWidth: 1)
                }
            }
            .frame(width: MerchantInfoPageMetrics.todoBox, height: MerchantInfoPageMetrics.todoBox)
            .accessibilityHidden(true)
            Text(done ? doneKey : missing)
                .cyText(.caption)
                .strikethrough(done)
                .foregroundStyle(done ? palette.textPlaceholder : palette.danger)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Bottom bar (MP .bottom-bar: rules line over the one primary)

@MainActor struct MerchantInfoBottomBar: View {
    let service: any MerchantContentServing
    @ObservedObject var workspace: MerchantInfoWorkspace
    let value: MerchantContentValue
    @Environment(\.cyPalette) private var palette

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

    /// MP `.bottom-bar`: opaque page-colour strip (no blur), `.rules` line (88rpx, 24rpx secondary, info glyph,
    /// arrow while collapsed) right above the one primary.
    @ViewBuilder private func bar(primary: MerchantInfoPrimary, rulesShort: LocalizedStringKey?, rulesFull: LocalizedStringKey?) -> some View {
        VStack(spacing: 0) {
            if let rulesShort, let rulesFull {
                Button { workspace.rulesOpen.toggle() } label: {
                    HStack(alignment: .center, spacing: CYDS.Space.x1) {
                        Image(systemName: "info.circle").accessibilityHidden(true)
                        Text(workspace.rulesOpen ? rulesFull : rulesShort)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        if !workspace.rulesOpen { Image(systemName: "arrow.right").imageScale(.small).accessibilityHidden(true) }
                    }
                    .cyText(.caption)
                    .foregroundStyle(palette.textTertiary)
                    .frame(maxWidth: .infinity, minHeight: max(CYDS.Size.touch, MerchantInfoPageMetrics.rulesHeight))
                    .contentShape(Rectangle())
                }
                .buttonStyle(CYLiquidPressStyle())
                .accessibilityValue(workspace.rulesOpen ? Text("pqm.merchantinfo.rules.expanded") : Text("pqm.merchantinfo.rules.collapsed"))
                .accessibilityIdentifier("pqm.merchantinfo.rules")
            }
            primaryButton(primary)
        }
        .padding(.horizontal, MerchantInfoPageMetrics.pageX)
        .padding(.top, rulesShort == nil ? CYDS.Space.x3 : 0)
        .padding(.bottom, MerchantInfoPageMetrics.barBottom)
        .background(palette.bgPage.ignoresSafeArea(edges: .bottom))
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
                .background(CYColor.bgSurfaceSubtle, in: Circle())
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
