import CheinDesign
import CheinRoute
import SwiftUI

struct ParticipationDetailScreen: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    let recordID: String?
    @State private var live: String
    @State private var sheet: L12Sheet?
    @State private var confirmCancel = false
    @State private var askedCancel = false
    @State private var scanBusy = false
    @State private var saveBusy = false
    @State private var dangerTaps = 0
    /// Live participation; nil keeps the sample record (previews, CheinHost, tests).
    @State private var feed: L12LiveRecord?
    /// Live 我的角色卡: the theme id once this record's role card is found (one probe per record id); nil hides the row.
    @State private var characterTopic: String?

    init(state: String, showsBack: Bool, recordID: String?) {
        self.state = state
        self.showsBack = showsBack
        self.recordID = recordID
        // Live: loading until the first read lands, so no sample row renders first.
        _live = State(initialValue: L12Live.data != nil && state == "normal" ? "loading" : state)
    }

    private var record: L12Record {
        if let feed { return L12Live.record(feed) }
        return L12Data.record(recordID)
    }

    /// Ticket / order ids for the linked pages: the registration id when live, the sample ids otherwise.
    private var ticketID: String { feed?.id ?? "k1" }
    private var orderID: String { feed?.id ?? "o1" }

    /// 开始游戏: the play reads only a vetted `activityId` / `topicId` (`L19RootParams`). Live, only an upcoming or
    /// ongoing record with a source id offers it; previews keep the sample record.
    private var playParams: [String: String]? {
        guard let feed else { return ["id": record.id] }
        return L12ParticipationPlay.params(feed)
    }

    /// The dock holds one real action; a live record that can no longer play has none, so no empty dock is drawn.
    private var showsDock: Bool { live == "host" || live == "modify" || playParams != nil }

    /// Live: cancelling goes through the order's lifecycle page (the reviewed cancel / cancel-refund writes).
    private var cancelAllowed: Bool { feed?.canCancel ?? true }

    /// False only when the read failed. A record already on screen stays (`feed`).
    @discardableResult
    private func loadLive() async -> Bool {
        guard let data = L12Live.data else { return true }
        guard let id = recordID, !id.isEmpty else {
            live = "missing-param"
            return true
        }
        guard data.isSignedIn else {
            // A reminder or shared link opened while signed out: show the signed-out state.
            feed = nil
            live = "signed-out"
            return true
        }
        if feed == nil { live = "loading" }
        let result = await data.participation(id: id)
        switch result {
        case .loaded(let value):
            feed = value
            // An upcoming record that can still be cancelled is the prototype's `cancel` state (未开始, the
            // 取消报名 row and the 退出与暂停规则 note).
            // QA-584: a pass started with one tap (`playStarted`, tab 进行中) keeps the cancel row it had as 未开始.
            let upcoming: Bool = value.tab == 1 || value.state == "playStarted"
            live = value.tab == 3 ? "completed" : (upcoming && value.canCancel ? "cancel" : "normal")
        case .empty:
            live = "missing-param"
        case .failed:
            if feed == nil { live = "error" }
            return false
        case .loading:
            break
        }
        return true
    }

    /// Pull to refresh (native rule): awaits the real read; what is shown stays while it reads and after a failed
    /// read, which says 刷新失败，请重试 once in the page's toast. No success message.
    private func pull() async {
        guard L12Live.data != nil else { return }
        let read = await loadLive()
        if !read, live != "error" { session.report(L12Copy.refreshFailed, lang: lang, haptic: .error) }
    }

    /// Live: the hero opens its event or theme only when the record names one; else it is not a button.
    private var canOpenSource: Bool {
        if let feed { return !feed.sourceID.isEmpty }
        return !record.activityID.isEmpty
    }

    private func openSource() {
        if let feed, feed.isTopic {
            guard !feed.sourceID.isEmpty else { return }
            session.open(CheinLink.to("topic-detail"), params: ["id": feed.sourceID])
        } else {
            guard !record.activityID.isEmpty else { return }
            session.open(CheinLink.to("activity-detail"), params: ["id": record.activityID])
        }
    }

    @ViewBuilder
    var body: some View {
        L12ParticipationNav(showsBack: showsBack) {
            Group {
                if live == "missing-param" {
                    L12Unavailable(
                        symbol: "link",
                        title: L12Copy.linkDead.text(lang),
                        actionTitle: L12Copy.myParticipation.text(lang)
                    ) { session.back() }
                } else if live == "signed-out" {
                    L12Unavailable(
                        symbol: "person.fill",
                        title: L12Copy.recordSignedOutTitle.text(lang),
                        detail: L12Copy.recordSignedOutDetail.text(lang),
                        actionTitle: L12Copy.r2SignIn.text(lang)
                    ) { session.signIn() }
                } else if live == "loading" {
                    ScrollView {
                        VStack(alignment: .leading, spacing: L12Metric.none) {
                            L12PaperTitle(text: L12Copy.r2DetailTitle.text(lang))
                            L12PaperSkeleton(kind: .detail)
                        }
                    }
                    .scrollDisabled(true)
                } else if live == "error" {
                    ScrollView {
                        VStack(alignment: .leading, spacing: L12Metric.none) {
                            L12PaperTitle(text: L12Copy.r2DetailTitle.text(lang))
                            L12RetryStatus(
                                symbol: "wifi.slash",
                                title: L12Copy.r2DetailFailed.text(lang),
                                detail: L12Copy.r2CheckNetwork.text(lang),
                                retryTitle: L12Copy.r2TryAgain.text(lang)
                            ) {
                                if L12Live.data != nil {
                                    return await loadLive()
                                }
                                live = "normal"
                                return true
                            }
                        }
                    }
                } else if live == "cancelled" {
                    L12Unavailable(
                        seal: "退",
                        title: L12Copy.signupCanceled.text(lang),
                        detail: L12Copy.refundSoon.text(lang),
                        actionTitle: L12Copy.viewOrder.text(lang)
                    ) { session.open(CheinLink.to("order-detail"), params: ["id": orderID]) }
                } else if showsRecord {
                    detail
                }
            }
        }
        .task { await loadLive() }
        .task(id: feed?.id) {
            characterTopic = nil
            guard let asked = feed?.id, let data = L12Live.data else { return }
            let topic: String? = await data.characterCardTopic(recordID: asked)
            guard !Task.isCancelled, feed?.id == asked else { return }
            characterTopic = topic
        }
        .task {
            guard live == "cancel-confirm", !askedCancel else { return }
            askedCancel = true
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            confirmCancel = true
        }
        .overlay {
            if let item = sheet {
                L12LibraryDragSheet(onDismiss: { sheet = nil }) { dismiss in
                    sheetSurface(item, dismiss: dismiss)
                }
            }
        }
        .overlay {
            if confirmCancel {
                L12CancelSignupDialog(
                    message: feed != nil ? L12Copy.liveCancelBody : L12Copy.cancelSignupBody,
                    onConfirm: {
                        confirmCancel = false
                        if feed != nil {
                            session.open(CheinLink.to("order-detail"), params: ["id": orderID])
                        } else {
                            live = "cancelled"
                        }
                    },
                    onCancel: { confirmCancel = false }
                )
            }
        }
    }

    @ViewBuilder
    private func sheetSurface(_ item: L12Sheet, dismiss: @escaping () -> Void) -> some View {
        switch item {
        case .share: L12ShareSheet { sheet = nil }
        case .redeemQR:
            L12SheetTitle(title: L12Copy.showCodeTitle.text(lang), dismiss: dismiss)
            codeSheet
        case .scanVenue:
            L12SheetTitle(
                title: L12Copy.scanTitle.text(lang), dismiss: dismiss,
                primary: L12Live.data == nil ? (L12Copy.simulateScan.text(lang), scanBusy, simulateScan) : nil
            )
            scanSheet
        case .editSignup:
            L12SheetTitle(
                title: L12Copy.editSignup.text(lang), dismiss: dismiss,
                primary: (L12Copy.saveEdits.text(lang), saveBusy, saveEdits)
            )
            editSheet
        case .support:
            L12SheetTitle(title: L12Copy.support.text(lang), dismiss: dismiss)
            supportSheet
        case .contactNote:
            L12SheetTitle(title: L12Copy.support.text(lang), dismiss: dismiss)
            contactNote(dismiss: dismiss)
        default: EmptyView()
        }
    }

    private var showsRecord: Bool {
        switch live {
        case "normal", "completed", "cancel", "cancel-confirm", "soon", "modify", "contact", "host", "links", "entry-error":
            true
        default:
            false
        }
    }

    /// Previews follow the prototype (`normal` renders the finished record); live shows the score block only once
    /// the record is completed.
    private var finished: Bool {
        if feed != nil { return live == "completed" }
        return ["normal", "completed", "links", "entry-error", "host"].contains(live)
    }

    /// 本次定向成绩 (MP `scoreEntry`, `_openResult('score')`): live only for a completed record that carries both ids
    /// and only where the app can draw the score page; otherwise no row.
    private var liveScore: (topic: String, activity: String)? {
        guard let feed, live == "completed", let params = feed.scoreParams else { return nil }
        guard L12OrientScore.canOpen(params) else { return nil }
        return (feed.scoreTopicID, feed.scoreActivityID)
    }

    /// The hero seal: the record name's first character (圣诞颂歌 → 圣).
    private var sealGlyph: String {
        let name = record.shortName.text(.zh)
        return name.isEmpty ? "印" : String(name.prefix(1))
    }

    private var kickerDot: Color {
        switch live {
        case "soon": return CheinPaper.warn
        case "modify": return CheinPaper.coral
        case "cancel", "cancel-confirm": return feed == nil ? CheinPaper.ink3 : CheinPaper.warn
        default: return record.tab == 1 ? CheinPaper.warn : (record.tab == 0 ? CheinPaper.ink3 : CheinPaper.jade)
        }
    }

    private var kickerWord: String {
        switch live {
        case "soon": return L12Copy.soonLeft.text(lang)
        case "modify": return L12PDCopy.needsEdit.text(lang)
        case "cancel", "cancel-confirm": return feed == nil ? L12PDCopy.notStarted.text(lang) : record.status.text(lang)
        default: return record.status.text(lang)
        }
    }

    /// `pd` (zzz-r2): stamp hero, the result stats, 角色与成绩, 现场与自助, rules, then the docked 开始游戏.
    private var detail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L12Metric.none) {
                Button {
                    openSource()
                } label: {
                    L12PaperHero(title: record.name.text(lang), sub: record.address.text(lang), seal: sealGlyph) {
                        L12Cover(path: record.img)
                    } kicker: {
                        L12Kicker(dot: kickerDot, parts: [kickerWord, record.type.text(lang)])
                    }
                    .multilineTextAlignment(.leading)
                }
                .buttonStyle(L12LibraryPressStyle(scale: 0.99))
                .disabled(!canOpenSource)
                .accessibilityHint((feed?.isTopic == true ? L12Copy.openTopicSource : L12Copy.openSource).text(lang))
                if live == "modify" {
                    L12PaperList {
                        CheinPaperA1Row(lead: .icon("exclamationmark.triangle", tint: CheinPaper.leadWell), title: L12Copy.needsChanges.text(lang),
                                        sub: L12Copy.hostSentBack.text(lang), chevron: false)
                    }
                    .padding(.top, 24)
                }
                if finished {
                    if feed == nil {
                        L12PaperStats(items: [
                            CheinPaperStat(L12Copy.timeUsed.text(lang), value: "1:48"),
                            CheinPaperStat(L12Copy.rank.text(lang), value: "12"),
                            CheinPaperStat(L12Copy.seals.text(lang), value: "5")
                        ])
                        .padding(.top, 24)
                    }
                    // Live has no read for the role or the score of a record: the sample role (夜行侦探) and the
                    // id-less 定向成绩 stay in previews only.
                    if feed == nil {
                        L12PaperSection(title: L12Copy.roleScore.text(lang))
                        L12PaperList {
                            CheinPaperA1Row(lead: .seal("侦", angle: -4), title: L12Copy.nightDetective.text(lang), sub: L12Copy.yourRole.text(lang),
                                            action: { session.open(CheinLink.to("character")) })
                            CheinPaperA1Row(lead: .well("flag.fill"), title: L12Copy.orientScoreLink.text(lang), divider: true,
                                            action: { session.open(CheinLink.to("orient-score")) })
                            if live == "links" {
                                CheinPaperA1Row(lead: .well("safari"), title: L12Copy.freeExploreAccess.text(lang), divider: true,
                                                action: { session.open(CheinLink.to("free-explore")) })
                            }
                        }
                    }
                    if live == "entry-error" {
                        L12PaperList {
                            CheinPaperA1Row(lead: .icon("exclamationmark.triangle", tint: CheinPaper.leadWell), title: L12Copy.entryUnavailable.text(lang),
                                            chevron: false)
                        }
                        .padding(.top, 10)
                    }
                }
                // Live: MP participation-detail shows 我的角色卡 for the viewer's own themed record whose card exists,
                // whatever the record's state; `character` takes the theme id. 定向成绩 follows for a finished
                // city-orienteering record that names its theme and activity (`scoreParams`).
                if feed != nil, characterTopic != nil || liveScore != nil {
                    L12PaperSection(title: L12Copy.roleScore.text(lang))
                    L12PaperList {
                        if let topic = characterTopic {
                            CheinPaperA1Row(lead: .well("person.fill"), title: L12Copy.myCharacter.text(lang),
                                            action: { session.open(CheinLink.to("character"), params: ["param": topic]) })
                        }
                        if let score = liveScore {
                            CheinPaperA1Row(lead: .well("flag.fill"), title: L12Copy.orientScoreLink.text(lang),
                                            divider: characterTopic != nil,
                                            action: {
                                                session.open(L12OrientScore.pageID,
                                                             params: ["topicId": score.topic, "activityId": score.activity])
                                            })
                        }
                    }
                }
                if !record.stops.isEmpty {
                    route
                }
                onSite
                if live == "soon" || live == "cancel" || live == "cancel-confirm" {
                    L12PaperNote(text: L12Copy.leaveRules.text(lang))
                        .padding(.top, 10)
                }
                if live == "host" {
                    hostStats
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .refreshable { await pull() }
        .safeAreaInset(edge: .bottom, spacing: L12Metric.none) {
            // QA-150: inside a stack the absent dock takes no height.
            VStack(spacing: 0) { if showsDock { bar } }
        }
    }

    /// proto `pd` 路线: the numbered stops (起点 / 终点), done count, then the gift line. Sample records only — the
    /// live read carries no stops.
    private var route: some View {
        VStack(alignment: .leading, spacing: L12Metric.none) {
            L12PaperSection(title: L12Copy.route.text(lang), trailing: finished ? "\(record.stops.count)/\(record.stops.count)" : "0/\(record.stops.count)")
            L12PaperList {
                VStack(alignment: .leading, spacing: L12Metric.none) {
                    ForEach(Array(record.stops.enumerated()), id: \.offset) { index, stop in
                        L12RouteStop(
                            number: index + 1,
                            title: stop.text(lang),
                            sub: index == 0 ? L12Copy.routeStart.text(lang) : (index == record.stops.count - 1 ? L12Copy.routeFinish.text(lang) : nil),
                            done: finished,
                            last: index == record.stops.count - 1
                        )
                    }
                }
                .padding(.vertical, 12)
            }
            L12PaperList {
                CheinPaperA1Row(lead: .icon("gift.fill", tint: CheinPaper.leadWell), title: L12Copy.xmasGift.text(lang),
                                sub: L12Copy.xmasGiftSub.text(lang), chevron: false)
            }
            .padding(.top, 10)
        }
    }

    /// `现场与自助`: code, venue scan, edit, support, cancel (live: the code lives on the ticket; the venue scan,
    /// edit and support sheets have no live read).
    /// 出示核销码: live only for a confirmed sign-up (`voucher`), the only kind the wallet holds; without one,
    /// ticket-detail would open on 没找到这张票.
    private var showsCode: Bool {
        guard !finished else { return false }
        guard let feed else { return true }
        return L12ParticipationPlay.isActive(feed) && feed.voucher
    }

    private var onSite: some View {
        VStack(alignment: .leading, spacing: L12Metric.none) {
            L12PaperSection(title: L12Copy.onSite.text(lang))
            L12PaperList {
                if showsCode {
                    CheinPaperA1Row(lead: .well("qrcode"), title: L12Copy.showCode.text(lang), sub: L12Copy.staffScan.text(lang), action: {
                        if feed != nil {
                            session.open(CheinLink.to("ticket-detail"), params: ["id": ticketID])
                        } else {
                            sheet = .redeemQR
                        }
                    })
                    if feed == nil {
                        CheinPaperA1Row(lead: .well("camera"), title: L12Copy.scanVenue.text(lang), sub: L12Copy.gpsOff.text(lang), divider: true,
                                        action: { sheet = .scanVenue })
                        CheinPaperA1Row(lead: .well("pencil"), title: L12Copy.editSignup.text(lang), sub: L12Copy.editFields.text(lang), divider: true,
                                        action: { sheet = .editSignup })
                    }
                }
                CheinPaperA1Row(lead: .well("bubble.left"), title: L12Copy.support.text(lang), sub: L12Support.hours?.text(lang), divider: showsCode,
                                action: { sheet = feed == nil ? .support : .contactNote })
                if !finished && cancelAllowed {
                    // The same `r2-lead.ic` as the rows above it (36 pt well, 68 pt rule inset); the word stays red.
                    CheinPaperA1Row(lead: .well("trash"), title: L12Copy.cancelSignup.text(lang),
                                    sub: (feed != nil ? L12Copy.liveCancelVia : L12Copy.fullRefund).text(lang),
                                    destructive: true, chevron: false, divider: true,
                                    action: {
                                        dangerTaps += 1
                                        // Live: the cancel and the refund are the order's writes. The row opens the
                                        // order; no confirm here claims a cancel that this page does not make.
                                        if feed != nil {
                                            session.open(CheinLink.to("order-detail"), params: ["id": orderID])
                                        } else {
                                            confirmCancel = true
                                        }
                                    })
                    .cheinHaptic(.light, trigger: dangerTaps)
                }
            }
        }
    }

    private var hostStats: some View {
        L12PaperStats(items: [
            CheinPaperStat(L12Copy.awaitingRedeem.text(lang), value: "3"),
            CheinPaperStat(L12Copy.redeemedTotal.text(lang), value: "12/15")
        ])
        .padding(.top, 24)
    }

    /// `.r2-cta`: one white capsule — 核验扫码 for the host, 去修改 for a returned sign-up, 开始游戏 otherwise.
    private var bar: some View {
        L12PaperDock {
            if live == "host" {
                Button {
                    session.report(L12Copy.redeemedOne, lang: lang, haptic: .success)
                } label: {
                    Label(L12Copy.scanRedeem.text(lang), systemImage: "qrcode")
                }
                .buttonStyle(CheinDockButtonStyle(.primary))
            } else if live == "modify" {
                Button(L12Copy.goEdit.text(lang)) {
                    session.open(CheinLink.to("topic-merchant-apply"), params: ["id": record.id, "mode": "1"])
                }
                .buttonStyle(CheinDockButtonStyle(.primary))
            } else if let params = playParams {
                Button {
                    session.open(CheinLink.to("play-session"), params: params)
                } label: {
                    Label(L12Copy.startGame.text(lang), systemImage: "play.fill")
                }
                .buttonStyle(CheinDockButtonStyle(.primary))
            }
        }
    }

    private func contactNote(dismiss: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            // The fixed 3-day rule is sample text; a live record carries no rule, so the live sheet shows only the
            // ways to reach support (投诉建议 always among them).
            if feed == nil {
                Text(L12Copy.contactFixture.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
            }
            supportRows
            if let toast = session.toast { L12ToastBanner(text: toast) }
            CheinButton(L12Copy.closeSheet.text(lang), kind: .secondary, action: dismiss)
                .padding(.horizontal, CheinSpace.side)
        }
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinRadius.sheet)
    }

    private var codeSheet: some View {
        VStack(spacing: L12PassMetric.gap) {
            Image(systemName: "qrcode")
                .resizable()
                .scaledToFit()
                .padding(CheinSpace.side)
                .frame(width: L12PassMetric.qr, height: L12PassMetric.qr)
                .foregroundStyle(CheinColor.primaryText)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
                .accessibilityLabel(CheinCopy(zh: "核销二维码，每 30 秒刷新", en: "Redeem QR code, refreshes every 30 seconds").text(lang))
            Text(L12Copy.codeDigits.text(lang))
                .font(.chein(.title3, weight: .bold))
                .monospacedDigit()
                .tracking(2)
                .foregroundStyle(CheinColor.textPrimary)
            Text(L12Copy.codeHelp.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            CheinButton(L12Copy.brighter.text(lang), kind: .secondary) {
                session.report(L12Copy.brighterDone, lang: lang, haptic: .success)
            }
            if let toast = session.toast { L12ToastBanner(text: toast) }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.card)
        .padding(.bottom, CheinRadius.sheet)
    }

    private var scanSheet: some View {
        VStack(spacing: L12PassMetric.gap) {
            Image(systemName: "camera")
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: L12PassMetric.qr, height: L12PassMetric.qr)
                .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.card))
                .overlay {
                    CheinRadius.continuous(CheinRadius.card)
                        .stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 2, dash: [L12Metric.tight, L12Metric.tight]))
                }
                .accessibilityLabel(CheinCopy(zh: "相机取景框", en: "Camera frame").text(lang))
            Text(L12Copy.scanHelp.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if L12Live.data == nil {
                if scanBusy {
                    L12BusyButton()
                } else {
                    CheinButton(L12Copy.simulateScan.text(lang)) { simulateScan() }
                }
            }
            if let toast = session.toast { L12ToastBanner(text: toast) }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.card)
        .padding(.bottom, CheinRadius.sheet)
    }

    private var editSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L12Group {
                L12Cell(title: L12Copy.attendee.text(lang), value: L12Copy.linYe.text(lang), chevron: true) {
                    sheet = nil
                    session.open(CheinLink.to("participant-pick"))
                }
                Divider().padding(.leading, CheinSpace.side)
                L12Cell(title: L12Copy.phone.text(lang), value: L12Copy.maskedPhone.text(lang), chevron: true) {
                    session.report(L12Copy.codeSent, lang: lang, haptic: .success)
                }
                Divider().padding(.leading, CheinSpace.side)
                L12Cell(title: L12Copy.session.text(lang), value: L12Copy.sessionWhen.text(lang), chevron: true) {
                    session.report(L12Copy.samePrice, lang: lang, haptic: .warning)
                }
            }
            Text(L12Copy.editFoot.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
            if saveBusy {
                L12BusyButton().padding(.horizontal, CheinSpace.side)
            } else {
                CheinButton(L12Copy.saveEdits.text(lang)) { saveEdits() }
                    .padding(.horizontal, CheinSpace.side)
            }
            if let toast = session.toast { L12ToastBanner(text: toast) }
        }
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinHit.minimum)
    }

    private var supportSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            supportRows
            if let toast = session.toast { L12ToastBanner(text: toast) }
        }
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinHit.minimum)
    }

    /// 联系客服: only the ways the player can use now; a divider between two rows, none above the first.
    private var supportRows: some View {
        let rows = L12Support.rows
        return L12Group {
            ForEach(rows) { item in
                if item != rows.first {
                    Divider().padding(.leading, CheinSpace.side + CheinHit.minimum + L12Metric.tight)
                }
                supportCell(item)
                    .padding(.vertical, L12Metric.tight)
            }
        }
    }

    @ViewBuilder
    private func supportCell(_ item: CheinSupportContact.Row) -> some View {
        switch item {
        case .chat:
            L12Cell(title: L12Copy.liveSupport.text(lang), subtitle: L12Copy.replyTime.text(lang), symbol: "bubble.left", chevron: true) {
                sheet = nil
                session.open(CheinLink.to("im-chat"), params: ["id": "sys"])
            }
        case .phone:
            L12Cell(title: L12Copy.supportPhone.text(lang), subtitle: L12Copy.supportNumber.text(lang), symbol: "phone", chevron: true) {
                CheinSupportLine.call { session.supportCallFailed(lang: lang) }
            }
        case .email(let address):
            L12Cell(title: L12Copy.emailSupport.text(lang), subtitle: address, symbol: "envelope", chevron: true) {
                sheet = nil
                CheinSupportMail.open(address)
            }
        case .complaint:
            L12Cell(title: L12Copy.complaint.text(lang), symbol: "square.and.pencil", chevron: true) {
                sheet = nil
                session.open(CheinLink.to("complaint"))
            }
        }
    }

    private func simulateScan() {
        // Sample flow: it shows success without asking a server, so it is built in Debug only.
        #if DEBUG
        guard !scanBusy else { return }
        scanBusy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            scanBusy = false
            session.report(L12Copy.checkedIn, lang: lang, haptic: .success)
        }
        #endif
    }

    private func saveEdits() {
        // Sample flow: it shows success without asking a server, so it is built in Debug only.
        #if DEBUG
        guard !saveBusy else { return }
        saveBusy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            saveBusy = false
            session.report(L12Copy.editsSaved, lang: lang, haptic: .success)
        }
        #endif
    }
}

// proto.css .dialog and proto.js rvIcon("warn"), scoped to participation-detail.
private struct L12CancelSignupDialog: View {
    @Environment(\.cheinLang) private var lang
    let message: CheinCopy
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        CheinAlertHost(
            L12Copy.cancelSignupTitle.text(lang),
            message: message.text(lang),
            actions: [CheinPopupAction(L12Copy.cancelAndRefund.text(lang), role: .destructive, action: onConfirm)],
            cancel: L12Copy.cancel.text(lang),
            onClose: onCancel
        )
    }
}

/// participation.js `#xm-cy` detail geometry.
enum L12PDMetric {
    static let coverWidth: CGFloat = 91
    static let coverHeight: CGFloat = 85
    static let tag: CGFloat = 22
    static let badge: CGFloat = 24
    static let buttonRadius: CGFloat = 10
    /// #C7C7C7
    static let key = CheinColor.textPrimary.opacity(0.78)
}

enum L12PDCopy {
    static let startsIn = CheinCopy(zh: "距离路线开始还剩2天", en: "Route starts in 2 days")
    static let notStarted = CheinCopy(zh: "未开始", en: "Not started")
    static let needsEdit = CheinCopy(zh: "需修改", en: "Needs changes")
}

/// `c7.timeline({ numbers: true })` row: a 32 pt number well (seal square once done), the title and one line,
/// joined to the next stop by a 2 pt rail.
private struct L12RouteStop: View {
    let number: Int
    let title: String
    var sub: String?
    let done: Bool
    let last: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                Text("\(number)")
                    .font(.chein(.footnote, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(done ? CheinPaper.onSeal : CheinPaper.ink2)
                    .frame(minWidth: 32, minHeight: 32)
                    .background {
                        if done {
                            RoundedRectangle(cornerRadius: 7, style: .continuous).fill(CheinPaper.seal)
                        } else {
                            Circle().fill(CheinPaper.raised)
                        }
                    }
                if !last {
                    Rectangle()
                        .fill(done ? CheinPaper.seal : CheinPaper.line)
                        .frame(width: 2)
                        .frame(minHeight: 22, maxHeight: .infinity)
                        .padding(.vertical, 4)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(done ? CheinPaper.ink : CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                if let sub {
                    Text(sub)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink3)
                }
            }
            .padding(.top, 5)
            .padding(.bottom, last ? 0 : 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .accessibilityElement(children: .combine)
    }
}

/// 我的参与 › 联系客服: only the ways the player can use now (`CheinSupportLine.contact`).
enum L12Support {
    /// The approved sheet of this page has two rows, 在线客服 and the phone; 投诉建议 joins them in the live app.
    @MainActor static var rows: [CheinSupportContact.Row] {
        let contact = CheinSupportLine.contact
        return contact == .sample ? [.chat, .phone] : contact.rows
    }
    /// 工作时间 belongs to the phone: no phone, no hours.
    @MainActor static var hours: CheinCopy? { CheinSupportLine.contact.phone ? L12Copy.hours : nil }
}

/// What a live participation may still start: only 未开始 / 进行中 records play or show a code; a cancelled, refunded,
/// expired or unpaid one does not.
enum L12ParticipationPlay {
    static func isActive(_ record: L12LiveRecord) -> Bool {
        record.tab == 1 || record.tab == 2
    }

    static func params(_ record: L12LiveRecord) -> [String: String]? {
        guard isActive(record), let id = Int(record.sourceID), id > 0 else { return nil }
        var params = [record.isTopic ? "topicId" : "activityId": String(id)]
        // play-session reads `registrationId` (batch 29) so the finish page can show 同行席位: plain digits only.
        if let registration = registrationID(record.id) { params["registrationId"] = registration }
        return params
    }

    /// The record's registration id when it is plain ASCII digits; missing, empty or with any other character: nil.
    static func registrationID(_ raw: String) -> String? {
        guard !raw.isEmpty, raw.unicodeScalars.allSatisfy({ ("0"..."9").contains($0) }) else { return nil }
        return raw
    }
}
