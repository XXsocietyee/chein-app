import CheinDesign
import CheinRoute
import SwiftUI

/// 邀请记录 (`proto/pages/zz-bets-clubs/zz-invite-log.js`, spec `handoff/ui2-1222/r3-phones.html` #ml), a page of the
/// director desk: who was asked for every station of one session and what came of it.
/// - The title counts the stations nobody has taken yet; each station is a relay (earlier merchants grey and struck
///   through, the current one last: filled = 已接受, ring = 已邀请 · 等回复), the status word always written.
/// - An untouched station's 找一家 opens the existing merchant picker (`club-director` · `merchant-invite`).
/// - A station opens a D sheet: who, when, what happened, newest first; 撤回 only on a waiting invitation (first tap
///   arms 确定撤回 for 3 s); 再提醒一次 once a day (only once the server has a remind route).
/// Only the host and admins with the 导演台 right see it; a merchant never reaches this page.
/// Dark operator page; own surfaces use the system's semantic black / white / grey.
struct InviteLogScreen: View {
    static let states = [
        "normal", "all-taken", "none-asked", "waiting", "withdraw-armed", "withdrawn", "reminded", "declined",
        "no-permission", "loading", "error", "not-open", "long-names", "many-attempts", "signed-out", "missing-param"
    ]
    /// Review states that draw the log itself (the rest are status pages).
    static let contentStates: Set<String> = [
        "normal", "all-taken", "none-asked", "waiting", "withdraw-armed", "withdrawn", "reminded", "declined",
        "long-names", "many-attempts"
    ]

    let state: String
    let topicID: Int?

    @State private var phase: String
    @State private var snapshot: InviteLogSnapshot?
    @State private var sheet: InviteLogSheetItem?
    @State private var armed: Int?
    @State private var armToken = 0
    @State private var busy: Int?
    @State private var sheetNotice: CheinCopy?
    @State private var doneTick = 0
    @State private var failTick = 0
    @State private var sampleNow: Date?
    @Environment(\.cheinLang) private var lang
    @Environment(\.office) private var office
    @Environment(\.cheinPushedPage) private var pushed
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    /// The host's signed-in account: it changes on sign-in, sign-out and account switch, which re-renders the page so
    /// `readKey` (and the read) follows the source's account.
    @Environment(\.cheinMe) private var me
    /// The session and account the shown log belongs to.
    @State private var shownKey: String?

    private var source: InviteLogSource? { InviteLogLive.source }
    private var now: Date { sampleNow ?? Date() }

    init(state: String, topicID: Int? = nil) {
        self.state = state
        self.topicID = topicID
        if InviteLogLive.source != nil {
            _phase = State(initialValue: "loading")
            return
        }
        #if DEBUG
        if CheinData.samplesAllowed {
            _sampleNow = State(initialValue: InviteLogFixture.now)
            if Self.contentStates.contains(state) {
                let sample = InviteLogFixture.snapshot(for: state)
                _phase = State(initialValue: "normal")
                _snapshot = State(initialValue: sample.0)
                _sheet = State(initialValue: sample.open.map { InviteLogSheetItem(id: $0) })
                if state == "withdraw-armed" { _armed = State(initialValue: 6) }
            } else {
                _phase = State(initialValue: Self.states.contains(state) ? state : "normal")
                if !Self.states.contains(state) { _snapshot = State(initialValue: InviteLogFixture.snapshot(for: "normal").0) }
            }
            return
        }
        #endif
        // Release without a live source: the server part is not open yet.
        _phase = State(initialValue: "not-open")
    }

    /// Read at `now`: a waiting invitation whose time has passed is already 已过期 here.
    private var stations: [InviteLogStation] { snapshot.map { InviteLogGrouping.stations($0, now: now) } ?? [] }
    private var titleCopy: CheinCopy {
        phase == "normal" && snapshot != nil ? InviteLogGrouping.title(stations) : CheinCopy(zh: "邀请记录", en: "Invitations")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 40)
        }
        .scrollContentBackground(.hidden)
        .background(Color.black.ignoresSafeArea())
        .navigationTitle(titleCopy.text(lang))
        .officeTitleMode(large: true)
        .toolbar {
            if !pushed {
                ToolbarItem(placement: .officeLead) {
                    CheinBackButton { office.back() }
                }
            }
        }
        .officeSheet(item: $sheet, kind: { _ in .tall }, onDismiss: { disarm() }) { item in
            stationSheet(item.id)
        }
        .cheinHaptic(.warning, trigger: armToken)
        .cheinHaptic(.success, trigger: doneTick)
        .cheinHaptic(.error, trigger: failTick)
        .onAppear { if let armed { scheduleDisarm(armed) } }
        .task(id: taskKey) {
            guard source != nil else { return }
            await reload()
        }
        .environment(\.colorScheme, .dark)
        .cheinPageColorScheme(.dark)
        .cheinRoleBoundary(fixed: .dark)
        .preferredColorScheme(.dark)
    }

    // MARK: Live

    /// Which session, for which account. Another account never sees the log read for the previous one.
    private var readKey: String {
        InviteLogRules.readKey(topicID: topicID, account: source?.inviteLogSignedIn == true ? source?.inviteLogAccountKey : nil)
    }
    private var taskKey: String { "\(readKey)|\(me?.nickname ?? "")" }

    private func reload() async {
        guard let source else { return }
        let key = readKey
        if shownKey != key {
            // Signed in, signed out or switched account (or another session): drop everything shown for the old one.
            snapshot = nil
            sheet = nil
            armed = nil
            sheetNotice = nil
            shownKey = nil
            phase = "loading"
        }
        guard source.inviteLogSignedIn else {
            phase = "signed-out"
            return
        }
        guard let topicID, topicID > 0 else {
            phase = "missing-param"
            return
        }
        let result = await source.inviteLog(topicID: topicID)
        // The account or session changed while this read was out: its answer belongs to the old one.
        guard key == readKey else { return }
        switch result {
        case .loaded(let value):
            snapshot = value
            shownKey = key
            phase = value.canDirect ? "normal" : "no-permission"
        case .empty:
            phase = "not-open"
        case .loading:
            break
        case .failed(let message):
            // Keep the last confirmed log on a failed refresh; only a first read shows the error state.
            if snapshot == nil || message == L09LoadMessage.noPermission {
                switch message {
                case L09LoadMessage.noPermission: phase = "no-permission"
                case L09LoadMessage.missingParam: phase = "missing-param"
                default: phase = "error"
                }
            }
        }
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        switch phase {
        case "loading":
            OfficeLoading(label: CheinCopy(zh: "正在加载", en: "Loading"), showsLabel: false)
        case "error":
            OfficeStatus(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "加载失败", en: "Couldn’t load"),
                actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                action: retry
            )
        case "no-permission":
            OfficeStatus(
                symbol: "lock",
                title: CheinCopy(zh: "无权限", en: "No access"),
                actionTitle: CheinCopy(zh: "返回", en: "Back"),
                primary: false,
                hugAction: true,
                action: { office.back() }
            )
        case "not-open":
            OfficeStatus(
                symbol: "clock",
                title: CheinCopy(zh: "暂未开放", en: "Not available yet"),
                actionTitle: CheinCopy(zh: "返回", en: "Back"),
                primary: false,
                hugAction: true,
                action: { office.back() }
            )
        case "missing-param":
            OfficeStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "无场次", en: "No session"))
        case "signed-out":
            OfficeStatus(
                symbol: "person",
                title: CheinCopy(zh: "未登录", en: "Not signed in"),
                actionTitle: CheinCopy(zh: "返回", en: "Back"),
                primary: false,
                hugAction: true,
                action: { office.back() }
            )
        default:
            if let snapshot { log(snapshot) }
        }
    }

    private func retry() {
        if source != nil {
            phase = "loading"
            Task { @MainActor in await reload() }
            return
        }
        #if DEBUG
        snapshot = InviteLogFixture.snapshot(for: "normal").0
        withAnimation(CheinMotion.push) { phase = "normal" }
        #endif
    }

    @ViewBuilder private func log(_ snapshot: InviteLogSnapshot) -> some View {
        Text(CheinCopy(zh: "邀请记录 · \(snapshot.sessionText)", en: "Invitations · \(snapshot.sessionText)").text(lang))
            .font(.chein(.subhead))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.top, 4)
        LazyVStack(spacing: 8) {
            ForEach(stations) { station in
                InviteLogStationCard(station: station, pickerOpen: pickerOpen) {
                    if station.isUntouched && pickerOpen { findMerchant(station.id) } else { sheet = InviteLogSheetItem(id: station.id) }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 16)
    }

    /// A real picker exists: the CheinHost sample, or a live source that says the director's picker reads the session.
    private var pickerOpen: Bool { source?.inviteLogPickerOpen ?? true }

    /// 找一家 / 再找一家: the director's existing merchant picker for this session and station. One presentation at a
    /// time: the sheet closes first.
    private func findMerchant(_ stationID: Int) {
        guard pickerOpen else { return }
        sheet = nil
        office.open(CheinLink.to(InviteLogRules.pickerLink(topicID: topicID, stationID: stationID)))
    }

    // MARK: Station sheet

    @ViewBuilder private func stationSheet(_ stationID: Int) -> some View {
        let station = stations.first { $0.id == stationID }
        CheinNavigationRoot {
            Group {
                if let station, let snapshot {
                    InviteLogStationSheet(
                        station: station,
                        snapshot: snapshot,
                        now: now,
                        armed: armed,
                        busy: busy,
                        notice: sheetNotice,
                        remindOpen: source?.inviteLogRemindOpen ?? (source == nil),
                        pickerOpen: pickerOpen,
                        onWithdraw: { withdraw($0) },
                        onRemind: { remind($0) },
                        onFind: { findMerchant(station.id) }
                    )
                } else {
                    OfficeStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "无此站点", en: "Stop not found"))
                }
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle(CheinCopy(zh: "第 \(station?.number ?? 0) 站", en: "Stop \(station?.number ?? 0)").text(lang))
            .officeTitleMode(large: false)
            .cheinSheetClose(CheinCopy(zh: "关闭", en: "Close").text(lang)) { sheet = nil }
        }
        .cheinOwnsNavigation()
        .environment(\.colorScheme, .dark)
        .cheinPageColorScheme(.dark)
        .cheinRoleBoundary(fixed: .dark)
        .preferredColorScheme(.dark)
    }

    /// 确定撤回 falls back after 3 s unless tapped. Kept while VoiceOver is on (no timed controls for it).
    private func scheduleDisarm(_ id: Int) {
        let token = armToken
        guard !voiceOver else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(InviteLogRules.armedSeconds))
            if armToken == token, armed == id { withAnimation(CheinMotion.push) { armed = nil } }
        }
    }

    private func disarm() {
        armed = nil
        sheetNotice = nil
    }

    /// First tap arms 确定撤回 (back after 3 s, kept while VoiceOver is on); the second tap withdraws.
    private func withdraw(_ record: InviteLogRecord) {
        guard let snapshot, InviteLogRules.canWithdraw(record, canDirect: snapshot.canDirect), busy == nil else { return }
        guard armed == record.id else {
            armed = record.id
            armToken += 1
            sheetNotice = nil
            scheduleDisarm(record.id)
            return
        }
        armed = nil
        guard let source else {
            // CheinHost sample: the record changes in place.
            self.snapshot = Self.replacing(record, in: snapshot, status: .withdrawn, at: now)
            doneTick += 1
            L09LiveAnnounce.post(CheinCopy(zh: "已撤回", en: "Withdrawn").text(lang))
            return
        }
        busy = record.id
        Task { @MainActor in
            let result = await source.inviteLogWithdraw(inviteID: record.id)
            busy = nil
            await finish(result, done: CheinCopy(zh: "已撤回", en: "Withdrawn"),
                         failed: CheinCopy(zh: "未成功，请重试", en: "Failed. Try again"))
        }
    }

    private func remind(_ record: InviteLogRecord) {
        guard let snapshot, busy == nil,
              InviteLogRules.canRemind(record, reminders: snapshot.reminders, now: now, timeZone: snapshot.timeZone,
                                       canDirect: snapshot.canDirect) else { return }
        guard let source else {
            self.snapshot = InviteLogSnapshot(
                sessionText: snapshot.sessionText, timeZone: snapshot.timeZone, stations: snapshot.stations,
                records: snapshot.records,
                reminders: snapshot.reminders + [InviteLogReminder(inviteID: record.id, at: now, by: "林然")],
                canDirect: snapshot.canDirect
            )
            doneTick += 1
            return
        }
        guard source.inviteLogRemindOpen else { return }
        busy = record.id
        Task { @MainActor in
            let result = await source.inviteLogRemind(inviteID: record.id)
            busy = nil
            await finish(result, done: CheinCopy(zh: "已提醒", en: "Reminded"),
                         failed: CheinCopy(zh: "未成功，请重试", en: "Failed. Try again"))
        }
    }

    /// Only the server's answer changes the page: a success re-reads the log; a refusal re-reads and says why.
    private func finish(_ result: InviteLogWriteResult, done: CheinCopy, failed: CheinCopy) async {
        switch result {
        case .done:
            doneTick += 1
            L09LiveAnnounce.post(done.text(lang))
            await reload()
        case .refused(let message):
            failTick += 1
            // The server's sentence is Chinese: the English app shows its own line.
            sheetNotice = CheinCopy(zh: message.isEmpty ? failed.zh : message, en: failed.en)
            await reload()
        case .failed:
            failTick += 1
            sheetNotice = failed
        case .notOpen:
            failTick += 1
            sheetNotice = CheinCopy(zh: "暂未开放", en: "Not available yet")
        }
    }

    static func replacing(_ record: InviteLogRecord, in snapshot: InviteLogSnapshot, status: InviteLogRecord.Status,
                          at date: Date) -> InviteLogSnapshot {
        let records = snapshot.records.map { row -> InviteLogRecord in
            guard row.id == record.id else { return row }
            return InviteLogRecord(id: row.id, stationID: row.stationID, merchantName: row.merchantName, status: status,
                                   sentAt: row.sentAt, sentBy: row.sentBy, handledAt: date, handledBy: row.sentBy,
                                   reason: row.reason, expiresAt: row.expiresAt)
        }
        return InviteLogSnapshot(sessionText: snapshot.sessionText, timeZone: snapshot.timeZone, stations: snapshot.stations,
                                 records: records, reminders: snapshot.reminders, canDirect: snapshot.canDirect)
    }
}

struct InviteLogSheetItem: Identifiable, Hashable {
    let id: Int
}

// MARK: - One station (relay row)

struct InviteLogStationCard: View {
    let station: InviteLogStation
    /// A real merchant picker can open: the empty slot reads 找一家, else 还没人接.
    let pickerOpen: Bool
    let action: () -> Void

    /// Tapping opens the merchant picker (an untouched station while a real picker can open).
    private var findsMerchant: Bool { station.isUntouched && pickerOpen }
    private var slot: CheinCopy {
        pickerOpen ? CheinCopy(zh: "邀请商家", en: "Invite merchant") : CheinCopy(zh: "待邀请", en: "To invite")
    }
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var dot: CGFloat = 44
    @ScaledMetric(relativeTo: .body) private var link: CGFloat = 14

    /// More than three earlier attempts fold into `+n` before the last two.
    private var shown: [InviteLogRecord] {
        let earlier = station.earlier
        return earlier.count > 3 ? Array(earlier.suffix(2)) : earlier
    }
    private var folded: Int {
        station.earlier.count > 3 ? station.earlier.count - 2 : 0
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(CheinCopy(zh: "第 \(station.number) 站", en: "Stop \(station.number)").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    Text(station.word.rowCopy.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 0) {
                        chain
                        name.padding(.leading, 12)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        chain
                        name
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.11), in: .rect(cornerRadius: 26, style: .continuous))
            .contentShape(.rect(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(OfficePressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityHint(Text(findsMerchant
            ? CheinCopy(zh: "打开商家选择", en: "Opens the merchant picker").text(lang)
            : CheinCopy(zh: "打开这一站的邀请记录", en: "Opens this stop’s invitations").text(lang)))
        .accessibilityAddTraits(.isButton)
    }

    private var label: String {
        let word = station.word.rowCopy.text(lang)
        let who = station.current?.merchantName ?? slot.text(lang)
        let before = station.earlier.count
        let zh = "第 \(station.number) 站，\(word)，\(who)" + (before > 0 ? "，此前 \(before) 家未成功" : "")
        let en = "Stop \(station.number), \(word), \(who)" + (before > 0 ? ", \(before) earlier not taken" : "")
        return lang == .en ? en : zh
    }

    private var chain: some View {
        HStack(spacing: 0) {
            if folded > 0 {
                InviteLogDot(text: "+\(folded)", kind: .struck(line: false), size: dot)
                connector
            }
            ForEach(shown) { record in
                InviteLogDot(text: InviteLogDot.initial(record.merchantName), kind: .struck(line: true), size: dot)
                connector
            }
            if let current = station.current {
                InviteLogDot(text: InviteLogDot.initial(current.merchantName),
                             kind: current.status == .accepted ? .accepted : .waiting, size: dot)
            } else {
                InviteLogDot(text: "", kind: .empty, size: dot)
            }
        }
        .accessibilityHidden(true)
    }

    private var connector: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.2))
            .frame(width: link, height: 2)
    }

    private var name: some View {
        Text(station.current?.merchantName ?? slot.text(lang))
            .font(.chein(.title3, weight: .bold))
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A merchant's circle: struck (grey, crossed), accepted (filled), waiting (ring), empty (＋).
struct InviteLogDot: View {
    enum Kind: Equatable { case struck(line: Bool), accepted, waiting, empty }
    let text: String
    let kind: Kind
    let size: CGFloat

    static func initial(_ name: String) -> String { name.first.map(String.init) ?? "" }

    var body: some View {
        ZStack {
            switch kind {
            case .struck(let line):
                Circle().fill(Color.primary.opacity(0.16))
                label.foregroundStyle(.secondary)
                if line {
                    Rectangle()
                        .fill(Color.secondary)
                        .frame(width: size - 10, height: 2)
                        .rotationEffect(.degrees(-45))
                }
            case .accepted:
                Circle().fill(Color.primary)
                label.foregroundStyle(.background)
            case .waiting:
                Circle().fill(Color.black)
                Circle().strokeBorder(Color.primary, lineWidth: 2)
                label.foregroundStyle(.primary)
            case .empty:
                Circle().strokeBorder(Color.primary.opacity(0.3), lineWidth: 1.5)
                Image(systemName: "plus").font(.chein(.body, weight: .medium)).foregroundStyle(.primary)
            }
        }
        .frame(width: size, height: size)
        .opacity(kind == .struck(line: true) ? 0.75 : 1)
    }

    private var label: some View {
        Text(text).font(.chein(.body, weight: .semibold))
    }
}

// MARK: - Station sheet (who, when, what happened)

struct InviteLogStationSheet: View {
    let station: InviteLogStation
    let snapshot: InviteLogSnapshot
    let now: Date
    let armed: Int?
    let busy: Int?
    let notice: CheinCopy?
    let remindOpen: Bool
    let pickerOpen: Bool
    let onWithdraw: (InviteLogRecord) -> Void
    let onRemind: (InviteLogRecord) -> Void
    let onFind: () -> Void
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var dot: CGFloat = 44

    private var entries: [InviteLogEntry] { InviteLogTimeline.entries(station, reminders: snapshot.reminders) }
    private var withdrawID: String? {
        InviteLogRules.withdrawEntryID(entries, station: station, canDirect: snapshot.canDirect)
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if entries.isEmpty {
                    Text(CheinCopy(zh: "暂无邀请", en: "No invitations").text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                }
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    row(entry, newest: index == 0, last: index == entries.count - 1)
                }
                if let notice {
                    Text(notice.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .safeAreaInset(edge: .bottom) {
            foot
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, 8)
        }
    }

    private func row(_ entry: InviteLogEntry, newest: Bool, last: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Text(InviteLogDot.initial(entry.record.merchantName))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(newest ? AnyShapeStyle(.background) : AnyShapeStyle(.secondary))
                    .frame(width: dot, height: dot)
                    .background(newest ? Color.primary : Color.primary.opacity(0.16), in: Circle())
                if !last {
                    Rectangle()
                        .fill(Color.primary.opacity(0.2))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                }
            }
            .frame(width: dot)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(entry.record.merchantName)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(entry.word.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(.secondary)
                }
                if let reason = entry.reason {
                    Text(verbatim: "「\(reason)」")
                        .font(.chein(.subhead))
                        .foregroundStyle(.secondary)
                }
                Text(byline(entry))
                    .font(.chein(.footnote))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 2)
            .padding(.bottom, last ? 0 : 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if entry.id == withdrawID {
                withdrawButton(entry.record)
            }
        }
    }

    private func byline(_ entry: InviteLogEntry) -> String {
        let who = entry.who.text(lang)
        guard let time = InviteLogTime.text(entry.at, now: now, timeZone: snapshot.timeZone) else { return who }
        return "\(who) · \(time.text(lang))"
    }

    @ViewBuilder private func withdrawButton(_ record: InviteLogRecord) -> some View {
        let sure = armed == record.id
        Button {
            onWithdraw(record)
        } label: {
            if busy == record.id {
                ProgressView()
            } else {
                Text(sure ? CheinCopy(zh: "撤回邀请？", en: "Withdraw invitation?").text(lang) : CheinCopy(zh: "撤回", en: "Withdraw").text(lang))
            }
        }
        .buttonStyle(CheinButtonStyle(sure ? .primary : .secondary))
        .controlSize(.large)
        .disabled(busy != nil)
        .accessibilityLabel(Text(sure
            ? CheinCopy(zh: "撤回邀请？\(record.merchantName)，再点一次撤回", en: "Withdraw invitation? \(record.merchantName). Tap again to withdraw").text(lang)
            : CheinCopy(zh: "撤回\(record.merchantName)", en: "Withdraw \(record.merchantName)").text(lang)))
    }

    @ViewBuilder private var foot: some View {
        if let current = station.current, current.status == .pending {
            if remindOpen {
                let can = InviteLogRules.canRemind(current, reminders: snapshot.reminders, now: now,
                                                   timeZone: snapshot.timeZone, canDirect: snapshot.canDirect)
                Button {
                    onRemind(current)
                } label: {
                    Text(can
                        ? CheinCopy(zh: "再提醒一次", en: "Remind again").text(lang)
                        : CheinCopy(zh: "今日已提醒", en: "Reminded today").text(lang))
                }
                .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
                .disabled(!can || busy != nil)
            }
        } else if station.current == nil, snapshot.canDirect, pickerOpen {
            Button(action: onFind) {
                Text(station.attempts.isEmpty
                    ? CheinCopy(zh: "邀请商家", en: "Invite merchant").text(lang)
                    : CheinCopy(zh: "再邀一家", en: "Invite another").text(lang))
            }
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        }
    }
}

#if DEBUG
#Preview("invite-log") {
    NavigationStack { InviteLogScreen(state: "normal") }
}

#Preview("invite-log · waiting") {
    NavigationStack { InviteLogScreen(state: "waiting") }
}
#endif
