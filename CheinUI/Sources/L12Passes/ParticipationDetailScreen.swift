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
    @State private var grown = false
    @State private var dangerTaps = 0
    @State private var zooming = false
    @State private var zoomFull = false
    @State private var cardFrame: CGRect = .zero
    /// Live participation; nil keeps the sample record (previews, CheinHost, tests).
    @State private var feed: L12LiveRecord?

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

    /// Live: cancelling goes through the order's lifecycle page (the reviewed cancel / cancel-refund writes).
    private var cancelAllowed: Bool { feed?.canCancel ?? true }

    private func loadLive() async {
        guard let data = L12Live.data else { return }
        guard let id = recordID, !id.isEmpty else {
            live = "missing-param"
            return
        }
        guard data.isSignedIn else {
            // A reminder or shared link opened while signed out: show the signed-out state.
            feed = nil
            live = "signed-out"
            return
        }
        if feed == nil { live = "loading" }
        let result = await data.participation(id: id)
        switch result {
        case .loaded(let value):
            feed = value
            live = value.tab == 3 ? "completed" : "normal"
        case .empty:
            live = "missing-param"
        case .failed:
            if feed == nil { live = "error" }
        case .loading:
            break
        }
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
    private var done: Bool { live == "completed" }

    @ViewBuilder
    var body: some View {
        L12ParticipationNav(showsBack: showsBack) {
            Group {
                if live == "missing-param" {
                    issue(
                        title: L12Copy.missingRecord.text(lang),
                        detail: L12Copy.linkIncomplete.text(lang),
                        action: L12Copy.backToList.text(lang)
                    ) { session.back() }
                } else if live == "signed-out" {
                    issue(
                        title: L12Copy.recordSignedOutTitle.text(lang),
                        detail: L12Copy.recordSignedOutDetail.text(lang),
                        symbol: "person",
                        action: L12Copy.login.text(lang)
                    ) { session.signIn() }
                } else if live == "loading" {
                    loading
                } else if live == "error" {
                    VStack(alignment: .leading, spacing: L12Metric.none) {
                        pageTitle
                            .padding(.bottom, CheinSpace.titleToContent)
                        L12RetryStatus(
                            symbol: "exclamationmark.triangle",
                            title: L12Copy.detailFailed.text(lang),
                            detail: L12Copy.networkLater.text(lang),
                            retryTitle: L12Copy.retry.text(lang)
                        ) {
                            if L12Live.data != nil {
                                Task { @MainActor in await loadLive() }
                            } else {
                                live = "normal"
                            }
                        }
                    }
                } else if live == "cancelled" {
                    issue(
                        title: L12Copy.signupCanceled.text(lang),
                        detail: L12Copy.refundSoon.text(lang),
                        symbol: "checkmark",
                        action: L12Copy.viewOrder.text(lang)
                    ) { session.open(CheinLink.to("order-detail"), params: ["id": orderID]) }
                } else if showsRecord {
                    detail
                }
            }
        }
        .onAppear { grow() }
        .task { await loadLive() }
        .task {
            guard live == "cancel-confirm", !askedCancel else { return }
            askedCancel = true
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            confirmCancel = true
        }
        .onChange(of: done) { _, _ in grow() }
        .scaleEffect(zoomFull ? 0.94 : 1)
        .animation(reduceMotion ? nil : CheinMotion.push, value: zoomFull)
        .coordinateSpace(name: "l12detail")
        .onPreferenceChange(L12FrameKey.self) { cardFrame = $0 }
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
        .overlay { zoomLayer }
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

    @ViewBuilder
    private var zoomLayer: some View {
        if zooming, cardFrame.width > 1 {
            GeometryReader { geo in
                progressLabel
                    .frame(
                        width: zoomFull ? geo.size.width : cardFrame.width,
                        height: zoomFull ? geo.size.height : cardFrame.height,
                        alignment: .topLeading
                    )
                    .background(CheinColor.ground)
                    .clipShape(CheinRadius.continuous(zoomFull ? L12Metric.none : CheinRadius.m))
                    .position(
                        x: zoomFull ? geo.size.width / 2 : cardFrame.midX,
                        y: zoomFull ? geo.size.height / 2 : cardFrame.midY
                    )
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }

    private var showsRecord: Bool {
        switch live {
        case "normal", "completed", "cancel-confirm", "soon", "modify", "contact", "host", "links", "entry-error":
            true
        default:
            false
        }
    }

    private var pageTitle: some View {
        L12LargeTitle(text: L12Copy.detailTitle.text(lang))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, L12Metric.tight)
    }

    private var loading: some View {
        VStack(alignment: .leading, spacing: L12Metric.none) {
            pageTitle
                .padding(.bottom, CheinSpace.titleToContent)
            Text(L12Copy.detailLoading.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
                .accessibilityAddTraits(.isHeader)
            Rectangle()
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.cta * 5)
            VStack(alignment: .leading, spacing: L12PassMetric.gap) {
                skeletonBar(fraction: 0.7, height: CheinSpace.titleToContent + L12Metric.hair)
                skeletonBar(fraction: 0.5, height: CheinSpace.side)
                skeletonBar(fraction: 1, height: L12PassMetric.thumb)
                skeletonBar(fraction: 1, height: L12PassMetric.thumb)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            Spacer(minLength: L12Metric.none)
        }
    }

    private func skeletonBar(fraction: CGFloat, height: CGFloat) -> some View {
        GeometryReader { geo in
            RoundedRectangle(cornerRadius: fraction == 1 ? CheinRadius.s : CheinRadius.xs, style: .continuous)
                .fill(CheinColor.surface)
                .frame(width: geo.size.width * fraction, height: height, alignment: .leading)
        }
        .frame(height: height)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func issue(title: String, detail: String?, symbol: String = "exclamationmark.triangle", action: String, run: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: L12Metric.none) {
            pageTitle
                .padding(.bottom, CheinSpace.titleToContent)
            L12Status(symbol: symbol, title: title, detail: detail, actionTitle: action, action: run)
            Spacer(minLength: L12Metric.none)
        }
    }

    private var detail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L12Metric.none) {
                pageTitle
                    .padding(.bottom, CheinSpace.titleToContent)
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                    Text(record.shortName.text(lang))
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinSpace.side)
                    Text((live == "soon" ? L12Copy.soonLeft : record.date).text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, L12Metric.tight)
                        .frame(minHeight: CheinSpace.titleToContent)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
                progressCard
                if live == "soon" {
                    soonNote
                }
                if live == "host" {
                    hostStats
                }
                if live == "links" {
                    scoreLinks
                } else if live == "entry-error" {
                    L12Status(symbol: "exclamationmark.triangle", title: L12Copy.entryUnavailable.text(lang))
                        .padding(.top, CheinSpace.side)
                }
                L12Group {
                    if feed == nil {
                        L12Cell(title: L12Copy.clues.text(lang), subtitle: (done ? L12Copy.cluesAll : L12Copy.cluesSome).text(lang), symbol: "point.topleft.down.to.point.bottomright.curvepath", chevron: true) {
                            session.open(CheinLink.to("roam-session"))
                        }
                        .frame(minHeight: 72)
                    }
                    L12Cell(title: L12Copy.receipt.text(lang), subtitle: feed != nil ? record.verify?.text(lang) : L12Copy.standardTicket.text(lang), symbol: "ticket", chevron: true) {
                        session.open(CheinLink.to("ticket-detail"), params: ["id": ticketID])
                    }
                    .frame(minHeight: 72)
                    L12Cell(title: L12Copy.orderDetail.text(lang), symbol: "bag", chevron: true) {
                        session.open(CheinLink.to("order-detail"), params: ["id": orderID])
                    }
                    .frame(minHeight: 72)
                    if done && feed == nil {
                        L12Cell(title: L12Copy.badges.text(lang), subtitle: L12Copy.nightWalker.text(lang), symbol: "medal", chevron: true) {
                            session.open(CheinLink.to("badges"))
                        }
                        .frame(minHeight: 72)
                    }
                }
                if done && feed == nil { score.padding(.top, CheinSpace.side) }
                Text(L12Copy.onSite.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side + L12Metric.hair)
                    .padding(.top, CheinSpace.sectionTop)
                    .padding(.bottom, CheinSpace.side)
                actions
                    .padding(.bottom, CheinSpace.titleToContent)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom) { bar }
    }

    private var progressCard: some View {
        Button {
            openActivity()
        } label: {
            progressLabel
        }
        .buttonStyle(L12LibraryPressStyle())
        .background {
            GeometryReader { geo in
                Color.clear.preference(key: L12FrameKey.self, value: geo.frame(in: .named("l12detail")))
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var progressLabel: some View {
        VStack(alignment: .leading, spacing: L12Metric.none) {
                HStack(spacing: L12Metric.tight) {
                    L12TintChip(title: (feed.map { L12Live.recordKind($0.kind) } ?? L12Copy.classic).text(lang), tint: CheinColor.accent, fill: CheinColor.accent.opacity(0.2))
                    Text(feed != nil ? record.status.text(lang) : done ? L12Copy.completed.text(lang) : L12Copy.inProgress.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // Live: the record carries an address, but no description, stop progress or play time.
                if let feed {
                    if !feed.address.isEmpty {
                        Text(feed.address)
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, L12Metric.tight + L12Metric.hair / 2)
                    }
                } else {
                    Text(L12Copy.alongRiver.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, L12Metric.tight + L12Metric.hair / 2)
                        .padding(.bottom, L12PassMetric.gap)
                    L12Progress(fraction: grown ? (done ? 1 : 0.4) : 0, fill: done ? CheinColor.success : CheinColor.primaryFill)
                    Text(done ? L12Copy.nodesDone.text(lang) : L12Copy.nodesOpen.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, L12Metric.tight - L12Metric.hair / 2)
                }
                if live == "soon" {
                    Text(L12Copy.finalNode.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, L12Metric.tight)
                    Text(L12Copy.receptionHours.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func openActivity() {
        guard !zooming else { return }
        guard cardFrame.width > 1 else {
            openSource()
            return
        }
        zooming = true
        Task { @MainActor in
            withAnimation(reduceMotion ? nil : CheinMotion.push) { zoomFull = true }
            if !reduceMotion { try? await Task.sleep(nanoseconds: 420_000_000) }
            openSource()
            zooming = false
            zoomFull = false
        }
    }

    private var score: some View {
        HStack(alignment: .center, spacing: L12PassMetric.tilePad) {
            Text("🕵️")
                .font(.chein(.title2))
                .frame(width: L12PassMetric.avatar, height: L12PassMetric.avatar)
                .background(CheinColor.ground.opacity(0.35), in: CheinRadius.continuous(CheinRadius.m))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: L12Metric.hair) {
                Text(L12Copy.roleTitle.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L12Copy.roleMeta.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [CheinColor.accent.opacity(0.35), CheinColor.accent.opacity(0.18)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: CheinRadius.continuous(CheinRadius.m)
        )
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L12Copy.roleScore.text(lang))
    }

    private var actions: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: L12PassMetric.gap), GridItem(.flexible(), spacing: L12PassMetric.gap)],
            spacing: L12PassMetric.gap
        ) {
            // Live: the real code lives on the ticket; the sample code, venue scan, signup edit, role score and
            // support sheets have no live read.
            tile(symbol: "qrcode", title: L12Copy.showCode, subtitle: L12Copy.staffScan, label: L12Copy.showCode) {
                if feed != nil {
                    session.open(CheinLink.to("ticket-detail"), params: ["id": ticketID])
                } else {
                    sheet = .redeemQR
                }
            }
            if feed == nil {
                tile(symbol: "camera", title: L12Copy.scanVenue, subtitle: L12Copy.gpsOff, label: L12Copy.scanCheckIn) { sheet = .scanVenue }
                if done {
                    tile(symbol: "star", title: L12Copy.roleScore, subtitle: L12Copy.thisRound) { session.open(CheinLink.to("character")) }
                } else {
                    tile(symbol: "pencil", title: L12Copy.editSignup, subtitle: L12Copy.editFields) { sheet = .editSignup }
                }
                tile(symbol: "bubble.left", title: L12Copy.support, subtitle: L12Copy.hours) { sheet = .support }
            }
            if !done && cancelAllowed {
                tile(symbol: "trash", title: L12Copy.cancelSignup, subtitle: feed != nil ? L12Copy.liveCancelVia : L12Copy.fullRefund, danger: true) {
                    dangerTaps += 1
                    confirmCancel = true
                }
                .cheinHaptic(.light, trigger: dangerTaps)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func tile(symbol: String, title: CheinCopy, subtitle: CheinCopy, label: CheinCopy? = nil, danger: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: L12Metric.tight - L12Metric.hair / 2) {
                Image(systemName: symbol)
                    .font(.chein(.title3))
                    .foregroundStyle(danger ? CheinColor.destructive : CheinColor.textPrimary)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .leading)
                    .accessibilityHidden(true)
                Text(title.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(danger ? CheinColor.destructive : CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: L12Metric.tile, alignment: .leading)
            .padding(L12PassMetric.tilePad)
            .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L12LibraryPressStyle(scale: 0.97))
        .modifier(L12SpokenLabel(text: label?.text(lang)))
    }

    private var soonNote: some View {
        Text(L12Copy.leaveRules.text(lang))
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
    }

    private var hostStats: some View {
        HStack(spacing: CheinSpace.side) {
            hostStat(L12Copy.awaitingRedeem, "3")
            hostStat(L12Copy.redeemedTotal, "12/15")
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    private func hostStat(_ title: CheinCopy, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: L12Metric.tight) {
            Text(title.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
            Text(value)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private var scoreLinks: some View {
        L12Group {
            L12Cell(title: L12Copy.myCharacter.text(lang), symbol: "person.crop.rectangle", chevron: true) {
                session.open(CheinLink.to("character"))
            }
            L12Cell(title: L12Copy.orientScoreLink.text(lang), symbol: "flag", chevron: true) {
                session.open(CheinLink.to("orient-score"))
            }
        }
        .padding(.top, CheinSpace.side)
    }

    private var startGame: some View {
        CheinButton(L12Copy.startGame.text(lang)) {
            session.open(CheinLink.to("play-session"), params: ["id": record.id])
        }
    }

    private func contactNote(dismiss: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(L12Copy.contactFixture.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            CheinButton(L12Copy.closeSheet.text(lang), kind: .secondary, action: dismiss)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinRadius.sheet)
    }

    private var bar: some View {
        HStack(spacing: L12PassMetric.gap) {
            if done {
                CheinButton(L12Copy.writeReview.text(lang), kind: .secondary) {
                    openSource()
                }
                if feed == nil {
                    CheinButton(L12Copy.shareScore.text(lang)) { sheet = .share }
                }
            } else if live == "modify" {
                CheinButton(L12Copy.goEdit.text(lang)) {
                    session.open(CheinLink.to("address-edit"))
                }
            } else if live == "soon" {
                CheinButton(L12Copy.cancelParticipation.text(lang), kind: .secondary) {
                    confirmCancel = true
                }
                startGame
            } else if live == "contact" {
                CheinButton(L12Copy.support.text(lang), kind: .secondary) {
                    sheet = .contactNote
                }
                startGame
            } else if live == "host" {
                CheinButton(L12Copy.scanRedeem.text(lang), kind: .secondary) {
                    session.report(L12Copy.redeemedOne, lang: lang, haptic: .success)
                }
                startGame
            } else {
                startGame
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, L12PassMetric.gap)
        .background {
            LinearGradient(
                colors: [CheinColor.ground.opacity(0), CheinColor.ground],
                startPoint: .top,
                endPoint: UnitPoint(x: 0.5, y: 0.35)
            )
            .ignoresSafeArea()
        }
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
            L12Group {
                L12Cell(title: L12Copy.liveSupport.text(lang), subtitle: L12Copy.replyTime.text(lang), symbol: "bubble.left", chevron: true) {
                    sheet = nil
                    session.open(CheinLink.to("im-chat"), params: ["id": "sys"])
                }
                .padding(.vertical, L12Metric.tight)
                Divider().padding(.leading, CheinSpace.side + CheinHit.minimum + L12Metric.tight)
                L12Cell(title: L12Copy.supportPhone.text(lang), subtitle: L12Copy.supportNumber.text(lang), symbol: "phone", chevron: true) {
                    session.clipboard = L12Data.supportDial
                    session.report(L12Copy.phoneCopied, lang: lang, haptic: .success)
                }
                .padding(.vertical, L12Metric.tight)
            }
            if let toast = session.toast { L12ToastBanner(text: toast) }
        }
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinHit.minimum)
    }

    private func grow() {
        guard !reduceMotion else {
            grown = true
            return
        }
        grown = false
        withAnimation(CheinMotion.push) { grown = true }
    }

    private func simulateScan() {
        guard !scanBusy else { return }
        scanBusy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            scanBusy = false
            session.report(L12Copy.checkedIn, lang: lang, haptic: .success)
        }
    }

    private func saveEdits() {
        guard !saveBusy else { return }
        saveBusy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            saveBusy = false
            session.report(L12Copy.editsSaved, lang: lang, haptic: .success)
        }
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
