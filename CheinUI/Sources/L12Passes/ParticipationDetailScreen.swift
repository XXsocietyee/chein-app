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

    /// participation.js `detailBody`: `.xm-pd-top` (badge + 700 28 name), `.xm-pd-card` (91×85 cover, mode / status
    /// tags, 13 px description), `.xm-pd-link` rows, the exit rule, then the docked `.xm-pd-bar`.
    private var detail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L12Metric.none) {
                pageTitle
                    .padding(.bottom, L12Metric.tight)
                VStack(alignment: .leading, spacing: L12Metric.none) {
                    if live == "soon" {
                        // `.xm-pd-badge`: 24 pt, 8 pt radius, #D58300 on ink, 700 12.
                        Text(L12PDCopy.startsIn.text(lang))
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, L12Metric.tight)
                            .padding(.vertical, 4)
                            .frame(minHeight: L12PDMetric.badge)
                            .background(CheinColor.warning, in: CheinRadius.continuous(CheinRadius.xs))
                            .padding(.bottom, L12Metric.tight)
                    }
                    Text(record.shortName.text(lang))
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, L12Metric.tight)
                .padding(.bottom, CheinRadius.s)
                progressCard
                    .padding(.bottom, CheinRadius.s)
                if showsLinks {
                    VStack(spacing: 10) {
                        pdLink(L12Copy.myCharacter) { session.open(CheinLink.to("character")) }
                        pdLink(L12Copy.orientScoreLink) { session.open(CheinLink.to("orient-score")) }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                if live == "entry-error" {
                    L12Status(symbol: "exclamationmark.triangle", title: L12Copy.entryUnavailable.text(lang))
                        .padding(.top, CheinSpace.side)
                }
                if live == "soon" || live == "cancel-confirm" {
                    // `.xm-pd-rule`: info 18 + 14 px #C7C7C7, 10 pt gap.
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: "info.circle")
                            .font(.chein(.body))
                            .accessibilityHidden(true)
                        Text(L12Copy.leaveRules.text(lang))
                            .font(.chein(.subhead))
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(L12PDMetric.key)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 6)
                }
                if live == "host" {
                    hostStats
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom) { bar }
    }

    private var showsLinks: Bool {
        ["normal", "completed", "links"].contains(live)
    }

    /// `.xm-pd-link`: full width, 16 pt padding, 16 pt radius, #1C1C1E, 600 16 px.
    private func pdLink(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L12LibraryPressStyle())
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

    /// `.xm-pd-card`: 12 pt padding, 16 pt radius; 91×85 r8 cover, 12 pt gap; tags (22 pt capsules, 600 12:
    /// mode on accent with a pin, status on #3A3A3C), 6 apart; `.ds` 13 px #C7C7C7, 8 pt down.
    private var progressLabel: some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            ZStack {
                CheinColor.secondaryFill
                L12Cover(path: record.img)
            }
            .frame(width: L12PDMetric.coverWidth, height: L12PDMetric.coverHeight)
            .clipShape(CheinRadius.continuous(CheinRadius.xs))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: L12Metric.none) {
                HStack(spacing: 6) {
                    HStack(spacing: 3) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.chein(.caption))
                            .accessibilityHidden(true)
                        Text(record.type.text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, L12Metric.tight)
                    .frame(minHeight: L12PDMetric.tag)
                    .background(CheinColor.accent, in: Capsule())
                    Text(statusLabel.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, L12Metric.tight)
                        .frame(minHeight: L12PDMetric.tag)
                        .background(CheinColor.textPrimary.opacity(0.2), in: Capsule())
                }
                if let description {
                    Text(description)
                        .font(.chein(.footnote))
                        .foregroundStyle(L12PDMetric.key)
                        .lineSpacing(3)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, L12Metric.tight)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(CheinRadius.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .accessibilityElement(children: .combine)
    }

    /// `status`: 未开始 for soon / cancel, 需修改 for modify, otherwise the record's own.
    private var statusLabel: CheinCopy {
        switch live {
        case "soon", "cancel-confirm": L12PDCopy.notStarted
        case "modify": L12PDCopy.needsEdit
        default: record.status
        }
    }

    /// `.ds` shows in normal / completed / links / entry-error / host. Live: the address (no description read).
    private var description: String? {
        guard ["normal", "completed", "links", "entry-error", "host"].contains(live) else { return nil }
        if let feed { return feed.address.isEmpty ? nil : feed.address }
        return L12Copy.alongRiver.text(lang)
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

    /// `.xm-pd-bar`: black, 8 16 28 padding, 8 pt gap; host adds 核验扫码 above. `.xm-pd-pair`: 开始游戏
    /// (white, flex 1.35) + 联系客服 (#3A3A3C) / 取消参与 (red outline) / 去修改 (white); 44 pt, 10 pt radius, 600 15.
    private var bar: some View {
        VStack(spacing: L12Metric.tight) {
            if live == "host" {
                pdButton(L12Copy.scanRedeem, style: .primary) {
                    session.report(L12Copy.redeemedOne, lang: lang, haptic: .success)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: L12Metric.tight) { pairButtons }
                VStack(spacing: L12Metric.tight) { pairButtons }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, L12Metric.tight)
        .padding(.bottom, L12Metric.tight)
        .background {
            CheinColor.primaryText.ignoresSafeArea()
        }
    }

    @ViewBuilder
    private var pairButtons: some View {
        pdButton(L12Copy.startGame, style: .primary) {
            session.open(CheinLink.to("play-session"), params: ["id": record.id])
        }
        .layoutPriority(1.35)
        switch live {
        case "cancel-confirm" where cancelAllowed:
            pdButton(L12Copy.cancelParticipation, style: .danger) { confirmCancel = true }
                .layoutPriority(1)
        case "modify":
            pdButton(L12Copy.goEdit, style: .primary) { session.open(CheinLink.to("address-edit")) }
                .layoutPriority(1)
        default:
            pdButton(L12Copy.support, style: .secondary) { sheet = .contactNote }
                .layoutPriority(1)
        }
    }

    private enum PDStyle { case primary, secondary, danger }

    private func pdButton(_ title: CheinCopy, style: PDStyle, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(style == .primary ? CheinColor.primaryText : style == .danger ? CheinColor.destructive : CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(
                    style == .primary ? CheinColor.primaryFill : style == .danger ? Color.clear : CheinColor.textPrimary.opacity(0.2),
                    in: CheinRadius.continuous(L12PDMetric.buttonRadius)
                )
                .overlay {
                    if style == .danger {
                        CheinRadius.continuous(L12PDMetric.buttonRadius)
                            .strokeBorder(CheinColor.destructive, lineWidth: 1)
                    }
                }
                .contentShape(CheinRadius.continuous(L12PDMetric.buttonRadius))
        }
        .buttonStyle(L12LibraryPressStyle())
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
