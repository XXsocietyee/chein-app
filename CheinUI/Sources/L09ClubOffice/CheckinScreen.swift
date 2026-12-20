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
    @State private var liveRun = 0
    @State private var signingIn = false
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang
    @Environment(\.officeParams) private var params
    @Environment(\.openURL) private var openURL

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
            return Shown(
                name: record.displayName, nameEn: record.displayName, avatar: "", avatarURL: record.avatarURL,
                session: record.sessionTimeText, phone: record.phoneText, callable: record.phoneCallable,
                topic: L09Live.server(record.topicName), coverURL: record.coverURL,
                orderLine: CheinCopy(zh: "单号 \(record.orderNo)", en: "Order \(record.orderNo)"), orderNo: record.orderNo,
                ticket: L09Live.server(record.ticketText), orderTime: record.orderTimeText, paid: record.paidAmountText,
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
        let time: String = record.statusTimeText == "—" ? "" : record.statusTimeText
        return Stage(
            text: L09Live.server(record.statusText),
            time: time,
            step: record.railStep,
            verify: L09Live.server(record.verifyTimeText),
            verifyOK: verified && !record.refunded && record.verifyTimeText != "—",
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
            return Stage(text: CheinCopy(zh: "已退款", en: "Refunded"), time: "08-30 21:02", step: -1, verify: CheinCopy(zh: "—", en: "—"), verifyOK: false, canRefund: false, tone: CheinColor.destructive)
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
            trailing: AnyView(OfficeIconButton(
                systemName: "ellipsis",
                label: CheinCopy(zh: "更多", en: "More"),
                action: { sheet = .more }
            ))
        ) {
            switch state {
            case "signed-out":
                L09SignedOutStatus(
                    detail: CheinCopy(zh: "请登录后查看", en: "Log in to view"),
                    onSignIn: { signingIn = true }
                )
            case "loading":
                L09CheckinSkeleton(label: CheinCopy(zh: "正在加载核销详情", en: "Loading redemption details"), kind: .cards)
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
                    L09CheckinSkeleton(label: CheinCopy(zh: "正在加载核销详情", en: "Loading redemption details"), kind: .cards)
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
                en: "Cancellation accepted. Refresh the order to see the result."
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
    @MainActor private func loadLive() async {
        guard let live, let officeData = L09Live.data else { return }
        guard officeData.l09SignedIn else {
            state = "signed-out"
            return
        }
        guard let registrationID = L09Params.int(params, "registrationId") else {
            state = "expired"
            return
        }
        state = "loading"
        let club: CheinLoad<Int> = await L09ClubResolve.clubID(params, live: officeData)
        guard !Task.isCancelled else { return }
        let clubID: Int
        switch club {
        case .loaded(let id):
            clubID = id
        case .failed(let message):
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
            withAnimation(CheinMotion.glass) { state = "normal" }
        case .failed(let message):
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
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                L09CheckinRemoteImage(url: person.avatarURL) {
                    OfficeMark(name: person.name, diameter: CheinSpace.cta, avatar: person.avatar)
                }
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                .clipShape(Circle())
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                    OfficeText(copy: shownName, style: .subhead, weight: .semibold)
                    OfficeText(copy: L09Live.server(person.session), style: .footnote, color: CheinColor.textTertiary)
                    HStack(alignment: .center, spacing: CheinSpace.xsSpace) {
                        OfficeText(
                            copy: masked
                                ? CheinCopy(zh: "已退款订单不展示号码", en: "Refunded orders don't show numbers")
                                : L09Live.server(person.phone),
                            style: .footnote,
                            color: masked ? CheinColor.textTertiary : CheinColor.textSecondary
                        )
                        // `.row{gap:8px}`: the call button sits right after the number, not pinned to the edge.
                        if !masked, person.callable {
                            OfficeCallButton(label: CheinCopy(zh: "拨打 \(person.name) 的电话", en: "Call \(person.nameEn)")) {
                                sheet = .phone
                            }
                        }
                        Spacer(minLength: 0)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: CheinSpace.xsSpace) {
                    Text(current.text.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(current.tone)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                    if !current.time.isEmpty {
                        Text(current.time)
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: CheinSpace.rowHeight + CheinSpace.fieldHeight, alignment: .trailing)
            }
            .padding(.horizontal, CheinSpace.side)

            OfficeCard(raised: true) {
                Button {
                    if let topicID = person.topicID {
                        office.open(CheinLink.to("club-topic-detail") + "?topicId=\(topicID)")
                    }
                } label: {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        // `<img src="assets/fe-night.jpg">` 125 × 86, radius 12, object-fit:cover.
                        L09CheckinRemoteImage(url: person.coverURL) {
                            if record == nil {
                                CheinPicture("fe-night.jpg")
                            } else {
                                Image(systemName: "photo")
                                    .font(.chein(.body))
                                    .foregroundStyle(CheinColor.textTertiary)
                            }
                        }
                            .frame(
                                width: CheinSpace.rowHeight + CheinSpace.rowHeight,
                                height: CheinSpace.rowHeight + CheinSpace.side + CheinRadius.xs
                            )
                            .background(CheinColor.secondaryFill)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                        VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                            OfficeText(copy: L09Live.server(person.session), style: .caption, color: CheinColor.textTertiary)
                            OfficeText(copy: person.topic, style: .subhead, weight: .semibold)
                            OfficeText(copy: person.orderLine, style: .caption, color: CheinColor.textTertiary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(CheinSpace.side)
                }
                .buttonStyle(L09CheckinPressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "查看活动", en: "View event").text(lang)))
                .accessibilityAddTraits(.isLink)

                Divider().padding(.horizontal, CheinSpace.side)

                VStack(alignment: .leading, spacing: 0) {
                    OfficeKV(key: CheinCopy(zh: "票种", en: "Ticket type").text(lang), value: person.ticket.text(lang), tall: false, keyColor: CheinColor.textTertiary)
                    OfficeKV(key: CheinCopy(zh: "下单时间", en: "Order time").text(lang), value: person.orderTime, tall: false, keyColor: CheinColor.textTertiary)
                    OfficeKV(
                        key: CheinCopy(zh: "实付", en: "Paid").text(lang),
                        value: person.paid,
                        valueColor: masked ? CheinColor.textTertiary : CheinColor.textPrimary,
                        strike: masked,
                        strong: !masked,
                        tall: false, keyColor: CheinColor.textTertiary
                    )
                    OfficeKV(
                        key: CheinCopy(zh: "核销时间", en: "Redemption time").text(lang),
                        value: current.verify.text(lang),
                        valueColor: current.verifyOK ? CheinColor.success : CheinColor.textPrimary,
                        tall: false, keyColor: CheinColor.textTertiary
                    )
                    OfficeKV(key: CheinCopy(zh: "核销门店", en: "Redemption store").text(lang), value: person.store.text(lang), tall: false, keyColor: CheinColor.textTertiary)
                    OfficeKV(
                        key: CheinCopy(zh: "操作人", en: "Operator").text(lang),
                        value: operatorText(person, step: current.step),
                        tall: false, keyColor: CheinColor.textTertiary
                    )
                }
                .padding(.horizontal, CheinSpace.side)

                Divider().padding(.horizontal, CheinSpace.side)

                railView(step: current.step)
                    .padding(CheinSpace.side)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(Text(CheinCopy(zh: "履约轨迹", en: "Fulfillment trail").text(lang)))
            }

            if current.canRefund {
                refundFoot
                    .padding(.top, CheinRadius.s)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    private func railView(step: Int) -> some View {
        // Dot slot = halo diameter, so the dashed track runs through every dot's centre.
        let slot = CheinSpace.titleToContent
        return ZStack(alignment: .top) {
            GeometryReader { geo in
                OfficeRailDash()
                    .stroke(CheinColor.textTertiary.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [CheinRadius.xs / 2, CheinRadius.xs / 2]))
                    .frame(height: 1)
                    .padding(.horizontal, geo.size.width * 0.12)
                    .padding(.top, slot / 2)
            }
            .frame(height: slot)
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(rail.enumerated()), id: \.offset) { index, item in
                    let lit = step >= 0 && index <= step
                    let current = lit && index == step
                    let color = lit ? (item.1 ? CheinColor.success : CheinColor.warning) : CheinColor.textTertiary
                    VStack(spacing: CheinSpace.xsSpace) {
                        ZStack {
                            if current {
                                // Prototype: 0 0 0 7px <tone>33 halo around the current step.
                                Circle()
                                    .fill(color.opacity(0.2))
                                    .frame(width: slot, height: slot)
                                    .transition(.scale.combined(with: .opacity))
                            }
                            // 0 0 0 4px var(--elev) ring that cuts the track around each dot.
                            Circle()
                                .fill(CheinColor.surface)
                                .frame(width: CheinRadius.s + CheinRadius.xs, height: CheinRadius.s + CheinRadius.xs)
                            Circle()
                                .fill(color)
                                .frame(width: CheinRadius.s, height: CheinRadius.s)
                        }
                        .frame(width: slot, height: slot)
                        .animation(CheinMotion.pop, value: step)
                        Text(item.0.text(lang))
                            .font(.chein(.caption, weight: lit && index == step ? .semibold : .regular))
                            .foregroundStyle(color)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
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
                office.report(CheinCopy(zh: "正在拨号…", en: "Dialing…"), .success)
                if record != nil { dial(person.phone) }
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
                office.open(CheinLink.to("club-customer-detail") + "?memberId=\(memberID)")
            }))
        }
        actions.append((CheinCopy(zh: "复制单号", en: "Copy order number"), {
            OfficePasteboard.copy(person.orderNo)
            office.report(CheinCopy(zh: "单号已复制", en: "Order number copied"), .success)
        }))
        return actions
    }

    /// A server-callable number opens the phone app (the old screen's `ClubPhoneCall`).
    private func dial(_ phone: String) {
        let digits: String = phone.filter { (character: Character) -> Bool in character.isNumber || character == "+" }
        guard !digits.isEmpty, let url = URL(string: "tel:\(digits)") else { return }
        openURL(url)
    }
}

private struct OfficeRailDash: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

#Preview("club-checkin") {
    OfficeStateGallery(states: ["normal", "pending", "contacted", "refunded", "reviewed", "refunding", "refund-failed", "refund-unknown", "loading", "no-permission", "expired", "error", "signed-out"]) {
        CheckinScreen(state: $0)
    }
}
