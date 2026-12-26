import CheinRoute
import CheinAssets
import CheinDesign
import SwiftUI

struct CheckinScreen: View {
    private struct Stage {
        let text: CheinCopy
        let time: String
        let step: Int
        let verify: CheinCopy
        let verifyOK: Bool
        let canRefund: Bool
        let tone: Color
    }

    private enum ActiveSheet: String, Identifiable {
        case more, phone, refund
        var id: String { rawValue }
    }

    @State private var state: String
    @State private var sheet: ActiveSheet?
    @State private var checkingRefund = false
    @State private var reloading = false
    @State private var reloaded = 0
    @State private var queried = 0
    /// Live (`L09CheckinData` registered): the record read for this registration, and a reload counter.
    @State private var record: L09CheckinRecord?
    /// The club the live record was read for (查看客户 opens the customer in that club).
    @State private var liveClubID: Int?
    @State private var liveRun = 0
    @State private var signingIn = false
    /// 扫码签到 (CheckinScan.swift) and the session the record belongs to (本场带队 / 通知本场成员).
    @State private var scanning = false
    @State private var checkinSession: L09CheckinSession?
    /// Counts the reads that answered: a failed read again must not settle a scan with the old record.
    @State private var recordReads = 0
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang
    @Environment(\.officeParams) private var params
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    init(state: String) {
        _state = State(initialValue: state)
    }

    @MainActor private var live: L09CheckinData? { L09CheckinLiveMap.data }

    /// What the page shows: the live record, or (DEBUG previews only) the prototype's fixture.
    private struct Shown {
        let name: String
        let nameEn: String
        let avatar: String
        let avatarURL: String?
        let session: String
        let phone: String
        let callable: Bool
        let topic: CheinCopy
        let coverURL: String?
        let orderLine: CheinCopy
        let orderNo: String
        let ticket: CheinCopy
        let orderTime: String
        let paid: String
        let store: CheinCopy
        let operatorName: CheinCopy?
        let memberID: Int?
        let topicID: Int?
    }

    private var shown: Shown {
        if let record {
            let name: (zh: String, en: String) = L09OfficeName.person(record.displayName)
            let orderNo: String = L09OfficeTime.present(record.orderNo) ?? ""
            return Shown(
                name: name.zh, nameEn: name.en, avatar: "", avatarURL: record.avatarURL,
                session: L09CheckinText.session(record), phone: L09OfficeTime.present(record.phoneText) ?? "",
                callable: record.phoneCallable,
                topic: L09Live.server(L09OfficeTime.present(record.topicName) ?? ""), coverURL: record.coverURL,
                orderLine: orderNo.isEmpty ? CheinCopy(zh: "", en: "") : CheinCopy(zh: "单号 \(orderNo)", en: "Order \(orderNo)"),
                orderNo: orderNo,
                ticket: L09Live.server(record.ticketText), orderTime: L09CheckinText.orderTime(record), paid: record.paidAmountText,
                store: L09Live.server(record.storeName), operatorName: L09Live.server(record.operatorName),
                memberID: record.memberID, topicID: record.topicID
            )
        }
        #if DEBUG
        // Prototype lane only (no `L09CheckinData` registered — #Preview / CheinHost): the 林夏 fixture.
        if live == nil { return Self.prototypeShown }
        #endif
        // Live without a record: the body shows the loading / missing state, never a sample person.
        return Self.blankShown
    }

    /// No record yet: every field empty (the live body never renders `detail` in this case).
    private static var blankShown: Shown {
        let none = CheinCopy(zh: "", en: "")
        return Shown(
            name: "", nameEn: "", avatar: "", avatarURL: nil,
            session: "", phone: "", callable: false,
            topic: none, coverURL: nil,
            orderLine: none, orderNo: "",
            ticket: none, orderTime: "", paid: "",
            store: none, operatorName: nil,
            memberID: nil, topicID: nil
        )
    }

    #if DEBUG
    /// Preview-only sample record (the approved prototype's 林夏 order).
    private static var prototypeShown: Shown {
        Shown(
            name: "林夏", nameEn: "Lin Xia", avatar: OfficeAvatar.linXia, avatarURL: nil,
            session: "2026-08-31 14:00", phone: "138****5621", callable: true,
            topic: CheinCopy(zh: "外滩夜行 · 霓虹拾光", en: "Bund Night Walk · Neon Glow"), coverURL: nil,
            orderLine: CheinCopy(zh: "单号 CY083101", en: "Order CY083101"), orderNo: "CY083101",
            ticket: CheinCopy(zh: "标准单人票 ×1", en: "Standard single ticket ×1"), orderTime: "08-28 20:16", paid: "¥128.00",
            store: CheinCopy(zh: "巷屿咖啡 · 老城店", en: "Xiangyu Coffee · Old Town store"), operatorName: nil,
            memberID: 41, topicID: 9
        )
    }
    #endif

    /// A record to show: the live read, or (preview builds without a provider) the prototype fixture.
    private var hasDetail: Bool {
        if record != nil { return true }
        #if DEBUG
        if live == nil { return true }
        #endif
        return false
    }

    private var shownName: CheinCopy { CheinCopy(zh: shown.name, en: shown.nameEn) }

    /// The live record's stage: the server's status text, time and rail step. Refund stays off (read only).
    private func liveStage(_ record: L09CheckinRecord) -> Stage {
        let verified: Bool = record.statusCode == "VERIFIED" || record.railStep >= 2
        let verifyText: String = L09CheckinText.verifyTime(record)
        return Stage(
            text: L09CheckinText.status(record),
            time: L09CheckinText.statusTime(record),
            step: record.railStep,
            verify: L09Live.server(verifyText),
            verifyOK: verified && !record.refunded && verifyText != "—",
            canRefund: false,
            tone: L09CheckinLiveMap.tone(record.statusCode)
        )
    }

    private var stage: Stage {
        if let record { return liveStage(record) }
        #if DEBUG
        if live == nil { return Self.prototypeStage(state) }
        #endif
        // Live without a record: nothing lit, no sample time (the body shows loading / missing instead).
        let none = CheinCopy(zh: "", en: "")
        return Stage(text: none, time: "", step: -1, verify: none, verifyOK: false, canRefund: false, tone: CheinColor.textTertiary)
    }

    #if DEBUG
    /// Preview-only prototype stages (sample times from the approved HTML prototype).
    private static func prototypeStage(_ state: String) -> Stage {
        let base: String
        switch state {
        case "refunding", "refund-failed", "refund-unknown": base = "pending"
        default: base = state
        }
        switch base {
        case "pending":
            return Stage(text: CheinCopy(zh: "待核销", en: "Awaiting redemption"), time: "", step: 0, verify: CheinCopy(zh: "未核销", en: "Not redeemed"), verifyOK: false, canRefund: true, tone: CheinColor.warning)
        case "contacted":
            return Stage(text: CheinCopy(zh: "已接洽", en: "Contacted"), time: "08-30 18:20", step: 1, verify: CheinCopy(zh: "未核销", en: "Not redeemed"), verifyOK: false, canRefund: true, tone: CheinColor.warning)
        case "refunded":
            return Stage(text: CheinCopy(zh: "已退款", en: "Refunded"), time: "08-30 21:02", step: -1, verify: CheinCopy(zh: "—", en: "—"), verifyOK: false, canRefund: false, tone: CheinColor.textTertiary)
        case "reviewed":
            return Stage(text: CheinCopy(zh: "已评价", en: "Rated"), time: "09-01 10:12", step: 3, verify: CheinCopy(zh: "08-31 14:08", en: "08-31 14:08"), verifyOK: true, canRefund: false, tone: CheinColor.success)
        default:
            return Stage(text: CheinCopy(zh: "已核销", en: "Redeemed"), time: "14:08", step: 2, verify: CheinCopy(zh: "08-31 14:08", en: "08-31 14:08"), verifyOK: true, canRefund: false, tone: CheinColor.success)
        }
    }
    #endif

    /// 操作人: the record's operator; the preview prototype keeps its 阿沐 sample; live never invents one.
    private func operatorText(_ person: Shown, step: Int) -> String {
        if let name = person.operatorName { return name.text(lang) }
        #if DEBUG
        if live == nil { return step >= 2 ? CheinCopy(zh: "阿沐", en: "A-Mu").text(lang) : "—" }
        #endif
        return ""
    }

    private let rail: [(CheinCopy, Bool)] = [
        (CheinCopy(zh: "已报名", en: "Signed up"), true),
        (CheinCopy(zh: "已接洽", en: "Contacted"), false),
        (CheinCopy(zh: "已核销", en: "Redeemed"), true),
        (CheinCopy(zh: "已评价", en: "Rated"), true)
    ]

    private var showsActionCard: Bool { sheet == .more || sheet == .phone }

    var body: some View {
        OfficePage(
            title: CheinCopy(zh: "核销详情", en: "Redemption details"),
            // ⋯ belongs to a shown record: no 复制单号 over a status box.
            trailing: ["signed-out", "loading", "no-permission", "expired", "error"].contains(state) ? nil : AnyView(OfficeIconButton(
                systemName: "ellipsis",
                label: CheinCopy(zh: "更多", en: "More"),
                action: { sheet = .more }
            )),
            onRefresh: refreshAction
        ) {
            switch state {
            case "signed-out":
                L09SignedOutStatus(
                    detail: CheinCopy(zh: "请登录后查看", en: "Sign in to view"),
                    onSignIn: { signingIn = true }
                )
            case "loading":
                OfficeLoading(label: CheinCopy(zh: "正在加载核销详情", en: "Loading redemption details"), kind: .cards)
            case "no-permission":
                OfficeStatus(
                    symbol: "lock",
                    title: CheinCopy(zh: "核销记录不可见", en: "Redemption history not visible"),
                    detail: CheinCopy(zh: "当前身份不能查看核销记录", en: "Your current role can't view redemption records"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    hugAction: true,
                    action: { office.back() }
                )
            case "expired":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "链接已失效", en: "Link has expired"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    primary: false,
                    hugAction: true,
                    action: { office.back() }
                )
            case "error":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "核销凭证加载失败", en: "Couldn't load redemption proof"),
                    detail: CheinCopy(zh: "网络不稳定，请检查连接后重试", en: "Unstable network. Check your connection and try again"),
                    actionTitle: CheinCopy(zh: "重新加载", en: "Reload"),
                    busy: reloading,
                    hugAction: true,
                    action: { reloading = true }
                )
            default:
                if live != nil, record == nil {
                    // Live: never flash the sample record before the first read lands.
                    OfficeLoading(label: CheinCopy(zh: "正在加载核销详情", en: "Loading redemption details"), kind: .cards)
                } else if hasDetail {
                    detail
                } else {
                    // No provider and no record outside a preview build: an honest empty state, never a sample.
                    OfficeStatus(
                        symbol: "doc.text.magnifyingglass",
                        title: CheinCopy(zh: "暂无核销记录", en: "No redemption record"),
                        actionTitle: CheinCopy(zh: "返回", en: "Back"),
                        primary: false,
                        hugAction: true,
                        action: { office.back() }
                    )
                }
            }
        }
        .officeActions(
            sheet == .phone ? CheinCopy(zh: "联系 \(shown.name)", en: "Contact \(shown.nameEn)") : nil,
            isPresented: Binding(get: { showsActionCard }, set: { if !$0 { sheet = nil } }),
            actions: sheet == .phone ? phoneActions(shown) : moreActions(shown)
        )
        .officeAlert(isPresented: Binding(get: { sheet == .refund }, set: { if !$0 { sheet = nil } })) {
            OfficeDialog(
                title: CheinCopy(zh: "取消「\(shown.name)」的报名？", en: "Cancel \(shown.nameEn)'s sign-up?"),
                message: CheinCopy(zh: "原路退还 \(shown.paid)，对方从本团名册移出。此操作不可撤销。", en: "Refund \(shown.paid) to the original method, and remove them from this group's roster. This can't be undone."),
                confirm: CheinCopy(zh: "退款并清退", en: "Refund and remove"),
                destructive: true,
                onConfirm: { withAnimation(CheinMotion.glass) { state = "refunding" } }
            )
        }
        .task(id: liveRun) { await loadLive() }
        .officeSheet(isPresented: $scanning, kind: .tall) { scanSheet }
        .officeSheet(isPresented: $signingIn, kind: .tall, onDismiss: { liveRun += 1 }) {
            if let officeData = L09Live.data {
                officeData.l09SignInView()
            }
        }
        .task(id: state) {
            guard state == "refunding" else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.refund)
            guard !Task.isCancelled, state == "refunding" else { return }
            withAnimation(CheinMotion.glass) { state = "refunded" }
            office.report(CheinCopy(
                zh: "取消请求已受理，请刷新订单查看结果",
                en: "Cancellation accepted. Refresh the order to see the result"
            ), .success)
        }
        .task(id: checkingRefund) {
            guard checkingRefund else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, checkingRefund else { return }
            checkingRefund = false
            queried += 1
            withAnimation(CheinMotion.glass) { state = "refunded" }
        }
        .task(id: reloading) {
            guard reloading else { return }
            if live != nil {
                reloading = false
                liveRun += 1
                return
            }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, reloading else { return }
            reloading = false
            reloaded += 1
            withAnimation(CheinMotion.glass) { state = "normal" }
        }
        .cheinHaptic(.success, trigger: reloaded)
        .cheinHaptic(.success, trigger: queried)
    }

    /// Live: signed out → the deferred sign-in; no real registration → 链接已失效; otherwise the `.checkin` read.
    /// Pull to refresh for the whole life of a live page (never switched by a mode, which would rebuild the page).
    @MainActor private var refreshAction: (@MainActor () async -> Void)? {
        guard live != nil else { return nil }
        return { await loadLive(quiet: true) }
    }

    /// `quiet`: a pull to refresh; the record on screen stays until the read answers.
    @MainActor private func loadLive(quiet: Bool = false) async {
        guard let live, let officeData = L09Live.data else { return }
        guard officeData.l09SignedIn else {
            scanning = false
            checkinSession = nil
            state = "signed-out"
            return
        }
        guard let registrationID = L09Params.int(params, "registrationId") else {
            state = "expired"
            return
        }
        if !(quiet && record != nil) { state = "loading" }
        let club: CheinLoad<Int> = await L09ClubResolve.clubID(params, live: officeData)
        guard !Task.isCancelled else { return }
        let clubID: Int
        switch club {
        case .loaded(let id):
            clubID = id
            liveClubID = id
        case .failed(let message):
            if L09RefreshKeep.keepsPage(message, shown: record != nil) {
                office.report(L09RefreshKeep.failed, .error)
                return
            }
            // No club to read for: this page has no missing-param state, so 链接已失效 (one way back) stands in.
            let resolved: String = L09ClubResolve.state(for: message)
            state = resolved == "no-permission" ? "no-permission" : (resolved == "missing-param" ? "expired" : "error")
            return
        case .loading, .empty:
            state = "error"
            return
        }
        let result: CheinLoad<L09CheckinRecord> = await live.l09Checkin(clubID: clubID, registrationID: registrationID)
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let value):
            record = value
            recordReads += 1
            withAnimation(CheinMotion.glass) { state = "normal" }
            if !quiet { checkinSession = await L09CheckinScanLive.data?.l09CheckinSession(clubID: clubID, registrationID: registrationID) }
        case .failed(let message):
            if L09RefreshKeep.keepsPage(message, shown: record != nil) {
                office.report(L09RefreshKeep.failed, .error)
                return
            }
            state = L09CheckinLiveMap.state(for: message)
        case .empty:
            state = "expired"
        case .loading:
            return
        }
    }

    private var detail: some View {
        let current = stage
        let masked = record.map { (value: L09CheckinRecord) -> Bool in value.refunded } ?? (current.text.zh == "已退款")
        let person = shown
        return VStack(alignment: .leading, spacing: 0) {
            memberCard(person, masked: masked)

            // `P.r3.dot(tone, text)` left, the stage time right (margin 14 pt above).
            HStack(alignment: .center, spacing: CheinSpace.side) {
                L09Dot(tone: current.tone, word: current.text)
                Spacer(minLength: 0)
                OfficeText(copy: L09Live.server(current.time.isEmpty ? person.session : current.time), style: .footnote, color: CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s + 2)

            L09SettlementSection(CheinCopy(zh: "订单", en: "Order"))
            orderCard(person)
                .padding(.top, CheinRadius.s)

            L09KVCard(rows: [
                L09KVItem(key: CheinCopy(zh: "票种", en: "Ticket type"), value: person.ticket.text(lang)),
                L09KVItem(key: CheinCopy(zh: "下单时间", en: "Order time"), value: person.orderTime),
                L09KVItem(
                    key: CheinCopy(zh: "实付", en: "Paid"),
                    value: person.paid,
                    valueColor: masked ? CheinColor.textTertiary : CheinColor.textPrimary,
                    strike: masked,
                    strong: !masked
                ),
                L09KVItem(
                    key: CheinCopy(zh: "核销时间", en: "Redemption time"),
                    value: current.verify.text(lang),
                    valueColor: current.verifyOK ? CheinColor.success : CheinColor.textPrimary
                ),
                L09KVItem(key: CheinCopy(zh: "核销门店", en: "Redemption store"), value: person.store.text(lang)),
                L09KVItem(key: CheinCopy(zh: "操作人", en: "Operator"), value: operatorText(person, step: current.step))
            ])
            .padding(.top, CheinRadius.s)

            L09SettlementSection(CheinCopy(zh: "履约", en: "Fulfillment"))
            L09SettlementCard {
                if current.step < 0 {
                    L09Dot(tone: CheinColor.textTertiary, word: CheinCopy(
                        zh: current.time.isEmpty ? "已退款" : "已退款 · \(current.time)",
                        en: current.time.isEmpty ? "Refunded" : "Refunded · \(current.time)"
                    ))
                    .padding(CheinSpace.side)
                } else {
                    // c7.steps: the step after the record's stage is the current one.
                    L09Steps(labels: rail.map { $0.0 }, current: current.step + 1)
                        .padding(.top, 18)
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.bottom, 14)
                }
            }
            .padding(.top, CheinRadius.s)

            if current.canRefund {
                refundFoot
                    .padding(.top, CheinSpace.sectionTop)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    /// `B.row({ html: name, sub: phone, lead: avatar 48, right: call })` → 客户详情.
    private func memberCard(_ person: Shown, masked: Bool) -> some View {
        // A live number shown masked can't be dialled from here: no call button for it.
        let callable = !masked && person.callable && !person.phone.isEmpty && (record == nil || !person.phone.contains("*"))
        return L09SettlementCard {
            Button {
                if let memberID = person.memberID {
                    office.open(customerLink(memberID))
                }
            } label: {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    L09CheckinRemoteImage(url: person.avatarURL) {
                        OfficeMark(name: person.name, diameter: 48, avatar: person.avatar)
                    }
                    .frame(width: 48, height: 48)
                    .clipShape(Circle())
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                        OfficeText(copy: shownName, style: .subhead, weight: .semibold)
                        if masked || !person.phone.isEmpty {
                            OfficeText(
                                copy: masked
                                    ? CheinCopy(zh: "号码已隐藏", en: "Number hidden")
                                    : L09Live.server(person.phone),
                                style: .footnote,
                                color: CheinColor.textTertiary
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if callable {
                        // Room for the call button laid over this row.
                        Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    if person.memberID != nil {
                        Image(systemName: "chevron.right")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinRadius.xs)
                .contentShape(Rectangle())
            }
            .buttonStyle(L09SettlementRowPress())
            .disabled(person.memberID == nil)
            .accessibilityLabel(Text(shownName.text(lang)))
            .accessibilityHint(Text(CheinCopy(zh: "查看客户", en: "View customer").text(lang)))
            .overlay(alignment: .trailing) {
                if callable {
                    HStack(spacing: CheinRadius.s) {
                        OfficeCallButton(label: CheinCopy(zh: "拨打 \(person.name) 的电话", en: "Call \(person.nameEn)")) {
                            sheet = .phone
                        }
                        .environment(\.officeEventOps, true)
                        Image(systemName: "chevron.right")
                            .font(.chein(.footnote, weight: .semibold))
                            .hidden()
                    }
                    .padding(.trailing, CheinSpace.side)
                }
            }
        }
    }

    /// `B.row({ html: topic, sub: 'session · 单号', lead: cover 64 × 48 r10 })` → 主题详情.
    private func orderCard(_ person: Shown) -> some View {
        L09SettlementCard {
            Button {
                if let topicID = person.topicID {
                    // The real theme id; club-topic-detail opens the live theme page (#935).
                    office.open(CheinLink.to("club-topic-detail") + "?topicId=\(topicID)")
                }
            } label: {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    L09CheckinRemoteImage(url: person.coverURL) {
                        if record == nil {
                            CheinPicture("fe-night.jpg")
                        } else {
                            // The page's own mark: the theme's first character on the quiet fill.
                            Text(String((person.topic.text(lang).isEmpty ? "城" : person.topic.text(lang)).prefix(1)))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                    }
                    .frame(width: 64, height: 48)
                    .background(CheinColor.secondaryFill)
                    .clipShape(CheinRadius.continuous(10))
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                        OfficeText(copy: person.topic, style: .subhead, weight: .semibold)
                        Text(orderSub(person))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // A record without its theme opens nothing: no chevron, no link (as the customer row above).
                    if person.topicID != nil {
                        Image(systemName: "chevron.right")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinRadius.xs)
                .contentShape(Rectangle())
            }
            .buttonStyle(L09SettlementRowPress())
            .disabled(person.topicID == nil)
            .accessibilityLabel(Text([person.topic.text(lang), orderSub(person)].filter { (part: String) -> Bool in !part.isEmpty }.joined(separator: ", ")))
            .accessibilityHint(person.topicID == nil ? Text("") : Text(CheinCopy(zh: "查看活动", en: "View event").text(lang)))
            .accessibilityAddTraits(person.topicID == nil ? [] : .isLink)
        }
    }

    /// `2026-08-31 14:00 · 单号 CY083101`, without a part the record does not carry.
    private func orderSub(_ person: Shown) -> String {
        [person.session, person.orderLine.text(lang)].filter { (part: String) -> Bool in !part.isEmpty }.joined(separator: " · ")
    }

    private var refundFoot: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            if state == "refund-unknown" {
                OfficeInlineError(
                    title: CheinCopy(zh: "退款结果待确认", en: "Refund result pending"),
                    detail: CheinCopy(zh: "退款结果仍未确认，请稍后刷新，请勿重复提交", en: "Refund result still unconfirmed. Refresh later and don't submit again"),
                    actionTitle: CheinCopy(zh: "重新查询", en: "Check again"),
                    warning: true,
                    busy: checkingRefund,
                    action: { checkingRefund = true }
                )
            } else if state == "refund-failed" {
                OfficeInlineError(
                    title: CheinCopy(zh: "退款没有完成", en: "Refund didn't complete"),
                    detail: CheinCopy(zh: "退款没有完成，请重试", en: "Refund didn't complete. Try again"),
                    actionTitle: CheinCopy(zh: "重试", en: "Retry"),
                    action: { sheet = .refund }
                )
            }
            let busy = state == "refunding"
            let locked = state == "refund-unknown" || busy
            ZStack {
                OfficeDangerButton(
                    title: busy
                        ? CheinCopy(zh: "正在退款…", en: "Refunding…").text(lang)
                        : CheinCopy(zh: "清退并退款", en: "Remove and refund").text(lang),
                    enabled: !locked,
                    busy: busy,
                    action: { sheet = .refund }
                )
                .allowsHitTesting(!locked)
                .accessibilityLabel(Text(CheinCopy(zh: "清退并退款给 \(shown.name)", en: "Remove and refund \(shown.nameEn)").text(lang)))
                .accessibilityHint(locked ? Text(lockedReason.text(lang)) : Text(""))
                if locked {
                    // Disabled actions still explain themselves on tap.
                    Color.clear
                        .contentShape(Capsule())
                        .onTapGesture {
                            office.report(lockedReason, .warning)
                        }
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var lockedReason: CheinCopy {
        if state == "refunding" {
            return CheinCopy(zh: "正在退款，请稍候", en: "Refund in progress. Please wait")
        }
        return CheinCopy(zh: "退款结果确认前请勿重复提交", en: "Don't submit again until the refund result is confirmed")
    }

    private func phoneActions(_ person: Shown) -> [(CheinCopy, () -> Void)] {
        [
            (CheinCopy(zh: "呼叫 \(person.phone)", en: "Call \(person.phone)"), {
                if record == nil {
                    office.report(CheinCopy(zh: "正在拨号…", en: "Dialing…"), .success)
                } else {
                    dial(person.phone)
                }
            }),
            (CheinCopy(zh: "复制号码", en: "Copy number"), {
                OfficePasteboard.copy(person.phone)
                office.report(CheinCopy(zh: "号码已复制", en: "Number copied"), .success)
            })
        ]
    }

    /// 更多: 查看客户 only when the record names the member; 复制单号 always.
    private func moreActions(_ person: Shown) -> [(CheinCopy, () -> Void)] {
        var actions: [(CheinCopy, () -> Void)] = []
        if let memberID = person.memberID {
            actions.append((CheinCopy(zh: "查看客户", en: "View customer"), {
                office.open(customerLink(memberID))
            }))
        }
        actions.append(contentsOf: scanActions)
        if !person.orderNo.isEmpty {
            actions.append((CheinCopy(zh: "复制单号", en: "Copy order number"), {
                OfficePasteboard.copy(person.orderNo)
                office.report(CheinCopy(zh: "单号已复制", en: "Order number copied"), .success)
            }))
        }
        return actions
    }

    /// 扫码签到 for a live record that is neither refunded nor checked in; 本场带队 / 通知本场成员 when the record names its session and the viewer may do each. Hidden otherwise.
    private var scanActions: [(CheinCopy, () -> Void)] {
        guard let scan = L09CheckinScanLive.data, let record, let clubID = liveClubID else { return [] }
        var actions: [(CheinCopy, () -> Void)] = []
        if scan.l09ScanOpen, L09ScanRules.offersScan(refunded: record.refunded, statusCode: record.statusCode) {
            actions.append((CheinCopy(zh: "扫码签到", en: "Scan ticket"), { scanning = true }))
        }
        if scan.l09SessionToolsOpen, let open = checkinSession, open.managesLeads {
            actions.append((CheinCopy(zh: "本场带队", en: "Session leads"), {
                office.open(L09CheckinSessionLinks.roles(clubID: clubID, activityID: open.activityID))
            }))
        }
        if scan.l09SessionToolsOpen, let open = checkinSession, open.notifiesMembers {
            actions.append((CheinCopy(zh: "通知本场成员", en: "Notify session members"), {
                office.open(L09CheckinSessionLinks.notify(clubID: clubID, activityID: open.activityID))
            }))
        }
        return actions
    }

    @ViewBuilder private var scanSheet: some View {
        if let scan = L09CheckinScanLive.data, let clubID = liveClubID, let registrationID = record?.registrationID {
            L09CheckinScanSheet(data: scan, clubID: clubID, registrationID: registrationID) {
                let before: Int = recordReads
                await loadLive(quiet: true)
                return L09ScanRules.reread(answered: recordReads != before && record?.registrationID == registrationID, statusCode: record?.statusCode)
            }
        }
    }

    /// 客户详情 of this record's member, in the club the record was read for.
    private func customerLink(_ memberID: Int) -> String {
        L09CheckinText.customerLink(memberID: memberID, clubID: liveClubID)
    }

    /// A server-callable number opens the phone app (the old screen's `ClubPhoneCall`).
    private func dial(_ phone: String) {
        // A masked number is never dialled as its visible digits.
        guard !phone.contains("*") else { return }
        let digits: String = phone.filter { (character: Character) -> Bool in character.isNumber || character == "+" }
        guard !digits.isEmpty, let url = URL(string: "tel:\(digits)") else { return }
        openURL(url)
    }
}

#Preview("club-checkin") {
    OfficeStateGallery(states: ["normal", "pending", "contacted", "refunded", "reviewed", "refunding", "refund-failed", "refund-unknown", "loading", "no-permission", "expired", "error", "signed-out"]) {
        CheckinScreen(state: $0)
    }
}

/// The live 核销详情 texts, in the approved HTML's forms (`2026-08-31 14:00`, `08-28 20:16`, `14:08`) and our own
/// status words. Times are the server's China time. The session and what happens at it are shown in the place's
/// zone when the record names one (`timezone`), else they follow `CheinZone.eventFallback`; the order's time the phone's zone.
enum L09CheckinText {
    static func session(_ record: L09CheckinRecord, zone: TimeZone? = nil) -> String {
        let shown: TimeZone = placeOr(record, zone)
        if record.placeZone != nil, L09OfficeTime.present(record.sessionTimeText) != nil,
           let instant = CheinPlaceTime.utcMoment(record.sessionStartUtc) {
            return L09OfficeTime.full(L09OfficeTime.Moment(instant: instant, hasClock: true), in: shown)
        }
        return L09OfficeTime.fullText(record.sessionTimeText, zone: shown) ?? ""
    }

    /// A zone the caller passes, else the record's place zone, else the rule for events.
    private static func placeOr(_ record: L09CheckinRecord, _ zone: TimeZone?) -> TimeZone {
        zone ?? record.placeZone ?? CheinZone.eventFallback()
    }

    static func orderTime(_ record: L09CheckinRecord, zone: TimeZone = .current) -> String {
        L09OfficeTime.shortText(record.orderTimeText, zone: zone) ?? "—"
    }

    /// 核销时间: `08-31 14:08`, the server's 未核销 kept, `—` when there is none.
    static func verifyTime(_ record: L09CheckinRecord, zone: TimeZone? = nil) -> String {
        L09OfficeTime.shortText(record.verifyTimeText, zone: placeOr(record, zone)) ?? "—"
    }

    /// The status time beside the dot: `14:08` on the session's day, else `08-30 18:20`; empty when unknown.
    static func statusTime(_ record: L09CheckinRecord, zone: TimeZone? = nil) -> String {
        guard let shown = L09OfficeTime.present(record.statusTimeText) else { return "" }
        guard let moment = L09OfficeTime.parse(shown) else { return shown }
        return L09OfficeTime.clockOrShort(moment, sameDayAs: L09OfficeTime.parse(record.sessionTimeText), in: placeOr(record, zone))
    }

    /// Our own word for the status code; the server's text only for a code we do not know.
    static func status(_ record: L09CheckinRecord) -> CheinCopy {
        switch record.statusCode {
        case "VERIFIED": return CheinCopy(zh: "已核销", en: "Redeemed")
        case "PENDING": return CheinCopy(zh: "待核销", en: "Awaiting redemption")
        case "CONTACTED": return CheinCopy(zh: "已接洽", en: "Contacted")
        case "REVIEWED": return CheinCopy(zh: "已评价", en: "Rated")
        case "REFUNDED": return CheinCopy(zh: "已退款", en: "Refunded")
        case "CANCELLED": return CheinCopy(zh: "已取消", en: "Canceled")
        default:
            let text: String = L09OfficeTime.present(record.statusText) ?? ""
            return CheinCopy(zh: text, en: text)
        }
    }

    static func customerLink(memberID: Int, clubID: Int?) -> String {
        var link: String = CheinLink.to("club-customer-detail") + "?memberId=\(memberID)"
        if let clubID { link += "&clubId=\(clubID)" }
        return link
    }
}
