import CheinDesign
import CheinRoute
import SwiftUI

/// studio2-public · 公开 (ui2-1222; HTML `proto/pages/studio2/zz-studio2-public.js`, drawing PR #744).
///
/// An author puts a free story in front of everyone in three steps: 1 the permission (30 days), 2 the review of this
/// version, 3 who sees it. The step you are on is big, finished steps shrink to a tile, later ones are a quiet row.
/// There is one primary button, always for the next thing. The large title changes with the step: 公开, 审核, 给谁看, 已公开.
///
/// Route params: `draftID` (the work), `version` (this version's number), optional `title` (the story's name).
/// Opened from the row 公开 on studio2-versions.
struct Studio2PublicScreen: View {
    var state: String
    var title: String
    @StateObject private var store: Studio2PublicStore
    @State private var sheet: Studio2PublicSheet?
    @State private var route: L18Route?
    @State private var successTick = 0
    @State private var failTick = 0
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @Environment(\.dynamicTypeSize) private var typeSize
    /// This view sets the light author side on its own root (`.studio2AuthorSide()` / `.cheinMerchantSide()`), so its
    /// environment palette is the presenter's; the roles it draws itself come from the side it sets.
    private var palette: CheinPalette { .merchant }

    init(state: String, params: [String: String]) {
        self.state = state
        let source = Self.makeSource(state: state)
        #if DEBUG
        let sample = source is Studio2PublicSampleSource
        let work = params["draftID"] ?? (sample ? "sample" : "")
        let version = Int(params["version"] ?? "") ?? (sample ? Studio2PublicSampleSource.version : 0)
        self.title = params["title"] ?? (sample ? Studio2PublicSampleSource.work : "")
        #else
        let work = params["draftID"] ?? ""
        let version = Int(params["version"] ?? "") ?? 0
        self.title = params["title"] ?? ""
        #endif
        _store = StateObject(wrappedValue: Studio2PublicStore(work: work, version: version, source: source))
    }

    /// The registered live source; in Debug without a session, the sample for `state`; otherwise "not open yet".
    @MainActor
    static func makeSource(state: String) -> Studio2PublicSource {
        switch CheinData.source(Studio2PublicSource.self, page: "studio2-public") {
        case .live(let source):
            return source
        case .sample:
            #if DEBUG
            return Studio2PublicSampleSource(state: state)
            #else
            return Studio2PublicClosedSource()
            #endif
        case .unavailable:
            return Studio2PublicClosedSource()
        }
    }

    private var en: Bool { lang == .en }
    private func t(_ zh: String, _ en: String) -> String { self.en ? en : zh }
    private var now: Date { store.date }

    var body: some View {
        content
            .navigationTitle(navTitle)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.large)
            #endif
            .task {
                await store.load()
                applyForcedState()
            }
            .refreshable { if !store.locked { await store.load() } }
            .l18Push($route)
            .onChange(of: route) { _, value in
                // Back from the real-name step or sign-in: read again.
                if value == nil { Task { await store.load() } }
            }
            .onChange(of: store.success) { _, value in if value != nil { successTick += 1 } }
            .onChange(of: store.note) { _, value in if value == .refused || value == .notApplied { failTick += 1 } }
            .cheinHaptic(.success, trigger: successTick)
            .cheinHaptic(.error, trigger: failTick)
            .sheet(item: $sheet) { which in
                Studio2PublicSheetView(which: which, store: store, english: en, title: title, open: { sheet = $0 })
            }
            .l18CloseWhenFirst { leave() }
            .accessibilityIdentifier("studio2-public")
            // Author look: light ground, white cards, black primary (Studio2Look; AGENT-RULES · Look; R3-RULES page root).
            .studio2AuthorSide()
    }

    private var navTitle: String {
        guard store.phase == .ready, let s = store.snapshot else { return t("公开", "Public") }
        switch Studio2PublicLogic.step(s, now: now) {
        case .pass: return t("公开", "Public")
        case .check: return t("审核", "Review")
        case .who: return Studio2PublicLogic.isOut(s) ? t("已公开", "Public now") : t("给谁看", "Who sees it")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch store.phase {
        case .loading:
            Studio2PublicLoading(english: en)
        case .signedOut:
            unavailable(title: CheinCopy(zh: "未登录", en: "Not signed in"), symbol: "person.crop.circle",
                        action: CheinCopy(zh: "登录", en: "Sign in")) { route = L18Route("login") }
        case .closed:
            unavailable(title: CheinCopy(zh: "暂未开放", en: "Not open yet"), symbol: "clock",
                        action: CheinCopy(zh: "返回", en: "Back")) { leave() }
        case .error:
            unavailable(title: CheinCopy(zh: "加载失败", en: "Couldn't load"), symbol: "exclamationmark.triangle",
                        action: CheinCopy(zh: "重试", en: "Try again")) { Task { await store.load() } }
        case .ready:
            if let s = store.snapshot { page(s) }
        }
    }

    /// Signed out / not open / failed read: the one studio2 state view (`L18Cuv`), the page's own words.
    private func unavailable(title: CheinCopy, symbol: String, action: CheinCopy, run: @escaping () -> Void) -> some View {
        L18Cuv(icon: symbol, title: title, button: action, action: run)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: the page

    private func page(_ s: Studio2PublicSnapshot) -> some View {
        let step = Studio2PublicLogic.step(s, now: now)
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinFormMetrics.buttonGap) {
                Text(subtitle(s, step: step))
                    .font(.chein(.subhead))
                    .foregroundStyle(palette.textSecondary)
                    .monospacedDigit()
                if let note = store.note { noteBanner(note) }
                if let done = store.success { successLine(done) }
                switch step {
                case .pass: passStep(s)
                case .check: checkStep(s)
                case .who: whoStep(s)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.titleToContent)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) { bottom(s, step: step) }
    }

    private func subtitle(_ s: Studio2PublicSnapshot, step: Studio2PublicLogic.Step) -> String {
        // In steps 1 and 2 a story can still be public (another version, or before a new review): say which.
        if step != .who && Studio2PublicLogic.isOut(s) {
            return t("已公开 · 第 \(s.release.version) 版", "Public · Version \(s.release.version)")
        }
        switch step {
        case .pass:
            let g = s.grant
            if !g.identityRegistered { return t("需实名登记", "Real-name registration required") }
            switch Studio2PublicLogic.passStatus(g, now: now) {
            case .expired, .revoked:
                // Say it stopped only when the read shows it.
                return s.release.revision > 0 && !Studio2PublicLogic.isOut(s)
                    ? t("已停止公开", "No longer public") : t("公开故事", "Publish story")
            case .pending: return t("资格审核中", "Permission in review")
            default: return t("公开故事", "Publish story")
            }
        case .check:
            switch Studio2PublicLogic.checkStatus(s) {
            case .pending: return t("\(day(s.review.appliedAt))送审", "Sent \(day(s.review.appliedAt))")
            case .rejected: return t("\(day(s.review.appliedAt))审核", "Reviewed \(day(s.review.appliedAt))")
            case .revoked:
                return s.release.revision > 0 && !Studio2PublicLogic.isOut(s)
                    ? t("已停止公开", "No longer public") : t("审核被收回", "Review taken back")
            case .invalidated: return t("需重新审核", "Review again")
            default: return t("第 \(store.version) 版", "Version \(store.version)")
            }
        case .who:
            if s.review.appealOf != nil && !Studio2PublicLogic.isOut(s) && s.release.revision > 0 {
                return t("申诉已通过", "Appeal accepted")
            }
            if !s.versionLive { return t("第 \(store.version) 版未上线", "Version \(store.version) not live") }
            if Studio2PublicLogic.isOut(s) {
                return Studio2PublicLogic.isMine(s, version: store.version)
                    ? "\(t("第 \(store.version) 版", "Version \(store.version)")) · \(Studio2PublicRegions.name(s.release.region, english: en))"
                    : t("已公开 · 第 \(s.release.version) 版", "Public · Version \(s.release.version)")
            }
            return s.release.revision > 0 ? t("已停止公开", "No longer public") : t("第 \(store.version) 版 · 可公开", "Version \(store.version) · Ready")
        }
    }

    private func day(_ ms: Int64?) -> String {
        guard let ms else { return "" }
        let date = Date(timeIntervalSince1970: Double(ms) / 1_000)
        return date.formatted(.dateTime.month(.defaultDigits).day().locale(Locale(identifier: en ? "en" : "zh-Hans")))
    }

    // MARK: notes after a write

    private func noteBanner(_ note: Studio2PublicStore.Note) -> some View {
        let text: String
        switch note {
        case .unknown: text = t("未确认", "Not confirmed")
        case .changed: text = t("内容已更新", "Updated")
        case .refused: text = t("未成功，请重试", "Failed. Try again")
        case .notApplied: text = t("未成功，请重试", "Failed. Try again")
        }
        return HStack(spacing: CheinFormMetrics.fieldGap) {
            Text(text)
                .font(.chein(.subhead, weight: .semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
            if note == .unknown {
                Button {
                    Task { await store.recheck() }
                } label: {
                    Text(store.checking ? t("查询中", "Checking") : t("再查一次", "Check again"))
                }
                .buttonStyle(.cheinSecondary)
                .disabled(store.checking)
            } else {
                Button(note == .changed ? t("查看", "View") : t("好", "OK")) { store.dismissNote() }
                    .buttonStyle(.cheinSecondary)
            }
        }
        // Ink on the primary fill (HTML `.ntc`: #111 card, white words, white pills).
        .foregroundStyle(palette.primaryText)
        .padding(.vertical, CheinFormMetrics.buttonGap)
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, CheinFormMetrics.buttonGap)
        .background(palette.primaryFill, in: CheinRadius.continuous(CheinRadius.fieldArea))
        .accessibilityElement(children: .contain)
    }

    private func successLine(_ done: Studio2PublicStore.Success) -> some View {
        let text: String
        switch done {
        case .asked: text = t("已提交", "Sent")
        case .askWithdrawn: text = t("申请已撤回", "Request withdrawn")
        case .passGivenBack: text = t("资格已放弃", "Permission given up")
        case .sent: text = t("已送审", "Sent for review")
        case .appealSent: text = t("已申请复核", "Review requested")
        case .sendWithdrawn: text = t("已撤回送审", "Review withdrawn")
        case .released(let n): text = t("已公开 · \(n)%", "Public · \(n)%")
        case .changed: text = t("已更新", "Updated")
        case .stopped: text = t("已停止公开", "No longer public")
        }
        return Label(text, systemImage: "checkmark.circle.fill")
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(palette.success)
            .accessibilityAddTraits(.isStaticText)
    }

    // MARK: step 1 · permission

    @ViewBuilder
    private func passStep(_ s: Studio2PublicSnapshot) -> some View {
        let status = Studio2PublicLogic.passStatus(s.grant, now: now)
        let open = status == .none || status == .withdrawn
        let words = passWords(s.grant, status: status)
        // HTML `.pass`: 374:392, 32 radius, black (white `.o` while nothing is asked), the ring at 78 % of the width.
        ZStack {
            CheinRadius.continuous(CheinRadius.l)
                .fill(open ? palette.surface : palette.primaryFill)
            Studio2PublicRing(on: 0, bright: open ? palette.textPrimary : palette.primaryText,
                              dim: open ? palette.strong : palette.primaryText.opacity(0.22))
                .scaleEffect(0.78)
            VStack(spacing: CheinFormMetrics.helperGap) {
                Text(words.big)
                    .font(.chein(.title1, weight: .heavy))
                    .monospacedDigit()
                Text(words.small)
                    .font(.chein(.subhead))
                    .monospacedDigit()
                    .opacity(0.72)
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(open ? palette.textPrimary : palette.primaryText)
            .padding(CheinSpace.titleToContent)
        }
        .aspectRatio(374 / 392, contentMode: .fit)
        .padding(.top, CheinFormMetrics.helperGap)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(words.big)，\(words.small)")
        if !s.grant.reason.isEmpty, status == .rejected || status == .revoked {
            Studio2PublicBubble(text: s.grant.reason, who: t("审核员", "Reviewer"))
        }
        Studio2PublicLater(rows: [(2, t("审核", "Review")), (3, t("公开范围", "Reach"))])
    }

    private func passWords(_ g: Studio2PublicGrant, status: Studio2PublicGrant.Status) -> (big: String, small: String) {
        switch status {
        case .withdrawn: return (t("30 天", "30 days"), t("申请已撤回", "Request withdrawn"))
        case .pending: return (t("审核中", "In review"), t("\(day(g.appliedAt))提交", "Sent \(day(g.appliedAt))"))
        case .rejected: return (t("没通过", "Not approved"), day(g.appliedAt))
        case .revoked: return (t("已停用", "Revoked"), t("公开资格", "Public permission"))
        case .expired: return (t("已到期", "Expired"), day(g.expiresAt))
        default: return (t("30 天", "30 days"), t("公开资格", "Public permission"))
        }
    }

    // MARK: step 2 · this version

    @ViewBuilder
    private func checkStep(_ s: Studio2PublicSnapshot) -> some View {
        let status = Studio2PublicLogic.checkStatus(s)
        Studio2PublicVersionCard(number: store.version, title: title, badge: checkBadge(status))
            .padding(.top, CheinFormMetrics.helperGap)
        if [.rejected, .revoked].contains(status), !s.review.reason.isEmpty {
            Studio2PublicBubble(text: s.review.reason, who: t("审核员", "Reviewer"))
        }
        if status != .pending {
            Studio2Card {
                VStack(spacing: 0) {
                    Toggle(t("素材都有授权", "All material is licensed"), isOn: $store.materials)
                        .toggleStyle(Studio2PublicTickStyle())
                    Studio2Hairline(inset: 0)
                    Toggle(t("没有真人的隐私", "No real person's privacy"), isOn: $store.privacy)
                        .toggleStyle(Studio2PublicTickStyle())
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .disabled(store.locked)
        }
        passTile(s)
        Studio2PublicLater(rows: [(3, t("公开范围", "Reach"))])
    }

    private func checkBadge(_ status: Studio2PublicReview.Status) -> String? {
        switch status {
        case .pending: return t("审核中", "In review")
        case .rejected: return t("没通过", "Not approved")
        case .revoked: return t("审核被收回", "Taken back")
        case .withdrawn: return t("已撤回", "Withdrawn")
        case .invalidated: return t("需重新审核", "Review again")
        default: return nil
        }
    }

    private func passTile(_ s: Studio2PublicSnapshot) -> some View {
        let left = Studio2PublicLogic.daysLeft(s.grant, now: now)
        return Studio2PublicTile(
            label: t("公开资格，还有 \(left) 天，\(day(s.grant.expiresAt))到期", "Public permission, \(left) days left, ends \(day(s.grant.expiresAt))"),
            title: t("剩余 \(left) 天", "\(left) days left"),
            detail: t("\(day(s.grant.expiresAt))到期", "Ends \(day(s.grant.expiresAt))")
        ) {
            Studio2PublicTileRing(left: left)
        } action: {
            sheet = .pass
        }
        .disabled(store.locked)
    }

    // MARK: step 3 · who sees it

    @ViewBuilder
    private func whoStep(_ s: Studio2PublicSnapshot) -> some View {
        // HTML `.who`: white, 32 radius, 20 / 16 / 16 inside, 14 between the disc and the share choice.
        VStack(spacing: CheinFormMetrics.fieldGap) {
            Studio2PublicWhoDisc(share: store.share, english: en)
            CheinSegmentedChoice(t("公开范围", "Reach"), selection: $store.share,
                                 options: Studio2PublicLogic.shares.map { ($0, "\($0)%") })
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinFormMetrics.fieldInset)
        .padding(.bottom, CheinSpace.side)
        .background(palette.surface, in: CheinRadius.continuous(CheinRadius.l))
        .padding(.top, CheinFormMetrics.helperGap)
        .disabled(store.locked)
        // HTML `.rw`: one white row, 地区 leading, the city and a chevron trailing.
        Studio2Card {
            Studio2Row(t("地区", "Region"), action: { sheet = .region }) {
                HStack(spacing: CheinRadius.xs) {
                    Text(Studio2PublicRegions.name(store.region, english: en))
                        .font(.chein(.body))
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.trailing)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(palette.textTertiary)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityLabel(t("地区", "Region"))
            .accessibilityValue(Studio2PublicRegions.name(store.region, english: en))
        }
        .disabled(store.locked)
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinFormMetrics.buttonGap))
            : AnyLayout(HStackLayout(spacing: CheinFormMetrics.buttonGap))
        layout {
            passTile(s)
            Studio2PublicTile(
                label: t("第 \(store.version) 版，审核已通过", "Version \(store.version), approved"),
                title: t("第 \(store.version) 版", "Version \(store.version)"),
                detail: t("已通过", "Approved")
            ) {
                Image(systemName: "doc.text.image")
                    .font(.chein(.title3))
                    .foregroundStyle(palette.primaryText)
            } action: {
                leave()
            }
        }
        Studio2PublicHistory(entries: historyRows(s))
    }

    private func historyRows(_ s: Studio2PublicSnapshot) -> [Studio2PublicHistory.Row] {
        let all = ([s.release] + s.history).filter { $0.revision > 0 }.sorted { $0.revision > $1.revision }
        return all.enumerated().map { index, r in
            let older = index + 1 < all.count ? all[index + 1] : nil
            let what: String
            if r.rollout == 0 {
                what = t("停止公开", "Stopped")
            } else if let older, older.rollout > 0, older.version != r.version {
                what = t("换成第 \(r.version) 版", "Switched to version \(r.version)")
            } else {
                what = "\(r.rollout)% · \(Studio2PublicRegions.name(r.region, english: en))"
            }
            return .init(id: r.revision, title: what, date: day(r.changedAt), reason: r.reason)
        }
    }

    // MARK: the bottom

    private func bottom(_ s: Studio2PublicSnapshot, step: Studio2PublicLogic.Step) -> some View {
        VStack(spacing: 4) {
            switch step {
            case .pass: passButtons(s)
            case .check: checkButtons(s)
            case .who: whoButtons(s)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinFormMetrics.dockTop)
        .padding(.bottom, CheinRadius.xs)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .background {
            // HTML `.studio2-public-btm`: the ground fading in over the top 28 %.
            LinearGradient(stops: [.init(color: palette.ground.opacity(0), location: 0), .init(color: palette.ground, location: 0.28)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
        }
    }

    /// The one black capsule (HTML `.kb`, 52 tall).
    private func primary(_ text: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.xs) {
                if store.busy { ProgressView() }
                Text(text)
            }
        }
        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        .disabled(!enabled || store.locked)
    }

    private func secondary(_ text: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(text, action: action)
            .buttonStyle(.cheinText)
            .frame(minHeight: CheinHit.minimum)
            .disabled(!enabled || store.locked)
    }

    @ViewBuilder
    private func passButtons(_ s: Studio2PublicSnapshot) -> some View {
        let status = Studio2PublicLogic.passStatus(s.grant, now: now)
        if !s.grant.identityRegistered {
            // The existing real-name step of the publish page. This page never sees a name or an ID number.
            primary(t("实名登记", "Verify identity")) { route = L18Route("publish-topic", state: "step3") }
        } else if status == .pending {
            primary(t("审核中", "In review"), enabled: false) {}
            secondary(t("撤回申请", "Withdraw")) { if store.makeGiveBack() != nil { sheet = .giveBack } }
        } else {
            primary(status == .none ? t("申请资格", "Apply") : t("重新申请", "Apply again"),
                    enabled: Studio2PublicLogic.canAsk(s.grant, now: now)) { sheet = .ask }
        }
        stopButton(s)
    }

    /// Stopping is always possible while something is public, in every step.
    @ViewBuilder
    private func stopButton(_ s: Studio2PublicSnapshot) -> some View {
        if Studio2PublicLogic.isOut(s) {
            secondary(t("停止公开", "Stop")) { sheet = .stop }
        }
    }

    @ViewBuilder
    private func checkButtons(_ s: Studio2PublicSnapshot) -> some View {
        let status = Studio2PublicLogic.checkStatus(s)
        let ready = store.materials && store.privacy
        if status == .pending {
            primary(t("审核中", "In review"), enabled: false) {}
            secondary(t("撤回送审", "Withdraw")) { Task { if let w = store.makeTakeBack() { await store.perform(w) } } }
        } else if Studio2PublicLogic.offersAppeal(s) {
            primary(t("编辑故事", "Edit story")) { route = L18Route("studio2-editor", params: ["draftID": store.work]) }
            secondary(t("申请复核", "Request another review"), enabled: ready) { send() }
        } else {
            let again = status == .revoked
            primary(again ? t("重新送审", "Send again") : t("送审", "Send for review"), enabled: ready) { send() }
        }
        stopButton(s)
    }

    private func send() {
        Task { if let w = store.makeSend() { await store.perform(w) } }
    }

    @ViewBuilder
    private func whoButtons(_ s: Studio2PublicSnapshot) -> some View {
        if store.note == .unknown {
            primary(t("待确认", "Pending"), enabled: false) {}
        } else if !s.versionLive {
            primary(t("上线第 \(store.version) 版", "Make version \(store.version) live")) { leave() }
        } else {
            let kind = Studio2PublicLogic.change(s, version: store.version, share: store.share, region: store.region)
            if kind != .same {
                primary(releaseTitle(s, kind: kind)) { sheet = .go }
            }
            if Studio2PublicLogic.isOut(s) {
                secondary(t("停止公开", "Stop")) { sheet = .stop }
            }
        }
    }

    private func releaseTitle(_ s: Studio2PublicSnapshot, kind: Studio2PublicLogic.Change) -> String {
        switch kind {
        case .first, .same: return t("公开", "Publish")
        case .swap: return t("换成第 \(store.version) 版", "Switch to version \(store.version)")
        case .edit:
            if store.region != Studio2PublicRegions.current(s.release.region) { return t("修改范围", "Change reach") }
            return store.share > s.release.rollout ? t("扩大范围", "Widen reach") : t("缩小范围", "Narrow reach")
        }
    }

    private func leave() { l18Leave(popAction, dismiss) }

    /// CheinHost / previews open a state from the catalogue. Live pages take their state from the data.
    private func applyForcedState() {
        #if DEBUG
        guard store.source is Studio2PublicSampleSource else { return }
        store.debugForce(state)
        switch state {
        case "pass-ask": sheet = .ask
        case "pass-drop": sheet = .giveBack
        case "region": sheet = .region
        case "confirm": sheet = .goWith("首次公开", own: false)
        case "reason-bad": sheet = .goWith("想聊剧情加微信号 yuye", own: true)
        case "stop": sheet = .stop
        default: break
        }
        #endif
    }
}

// MARK: - parts

/// A note under a card: the reviewer's words (HTML `.bub`: white, 16.5 semibold, 13 grey name).
struct Studio2PublicBubble: View {
    var text: String
    var who: String
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        Studio2Card(padded: true) {
            VStack(alignment: .leading, spacing: 3) {
                Text(text)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(who)
                    .font(.chein(.footnote))
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(.top, CheinFormMetrics.helperGap)
        .accessibilityElement(children: .combine)
    }
}

/// Later steps: a numbered quiet row each (HTML `.nx`: 26 pt ring, 16 pt grey words, 48 pt rows).
struct Studio2PublicLater: View {
    var rows: [(Int, String)]
    @Environment(\.cheinPalette) private var palette
    @ScaledMetric(relativeTo: .footnote) var mark: CGFloat = 26

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(rows.indices, id: \.self) { index in
                let row = rows[index]
                HStack(spacing: CheinFormMetrics.fieldGap) {
                    Text(verbatim: "\(row.0)")
                        .font(.chein(.footnote, weight: .bold))
                        .frame(minWidth: mark, minHeight: mark)
                        .overlay(Circle().strokeBorder(palette.textTertiary.opacity(0.5), lineWidth: 1.5))
                        .accessibilityHidden(true)
                    Text(row.1)
                        .font(.chein(.body))
                }
                .foregroundStyle(palette.textSecondary)
                .frame(minHeight: CheinHit.minimum)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.top, CheinFormMetrics.helperGap)
    }
}

/// This version: a black card with the number and the story's name, and its review status as a white badge
/// (HTML `.ver`: 32 radius, 32 pt heavy number, 14 pt name, 12.5 pt bold badge).
struct Studio2PublicVersionCard: View {
    var number: Int
    var title: String
    var badge: String?
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let badge {
                Text(badge)
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(palette.primaryFill)
                    .padding(.horizontal, CheinFormMetrics.buttonGap)
                    .padding(.vertical, CheinFormMetrics.helperGap)
                    .background(palette.primaryText, in: Capsule())
            }
            Spacer(minLength: 40)
            Text(lang == .en ? "Version \(number)" : "第 \(number) 版")
                .font(.chein(.title1, weight: .heavy))
            if !title.isEmpty {
                Text(title).font(.chein(.subhead)).opacity(0.85)
            }
        }
        .foregroundStyle(palette.primaryText)
        .frame(maxWidth: .infinity, minHeight: 200, alignment: .leading)
        .padding(CheinSpace.side)
        .background(palette.primaryFill, in: CheinRadius.continuous(CheinRadius.l))
        .accessibilityElement(children: .combine)
    }
}

/// The permission tile's mark: the 30-day ring and the days left, in ink on the primary fill (HTML `.tl .v`).
struct Studio2PublicTileRing: View {
    var left: Int
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        ZStack {
            Studio2PublicRing(on: left, bright: palette.primaryText, dim: palette.primaryText.opacity(0.22), width: 7)
                .padding(4)
            Text(verbatim: "\(left)")
                .font(.chein(.subhead, weight: .heavy))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .foregroundStyle(palette.primaryText)
        }
    }
}

/// A finished step, shrunk to a tile: a small dark square and two lines (HTML `.tl`: white, 54 pt mark at 17 radius,
/// 15.5 pt bold title, 13 pt grey line).
struct Studio2PublicTile<Mark: View>: View {
    var label: String
    var title: String
    var detail: String
    @ViewBuilder var mark: () -> Mark
    var action: () -> Void
    @ScaledMetric(relativeTo: .body) var side: CGFloat = 54
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        Button(action: action) {
            HStack(spacing: CheinFormMetrics.fieldGap) {
                mark()
                    .frame(width: side, height: side)
                    .background(palette.primaryFill, in: CheinRadius.continuous(CheinRadius.m))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.chein(.subhead, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                    Text(detail)
                        .font(.chein(.footnote))
                        .foregroundStyle(palette.textSecondary)
                        .monospacedDigit()
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, CheinFormMetrics.buttonGap)
            .padding(.horizontal, CheinFormMetrics.fieldGap)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.surface, in: CheinRadius.continuous(CheinRadius.card))
            .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
    }
}

/// 公开记录: every change, newest first, with its reason (HTML `.lg`: 15.5 semibold, 13 date, 13.5 reason, hairlines).
struct Studio2PublicHistory: View {
    struct Row: Identifiable {
        var id: Int
        var title: String
        var date: String
        var reason: String
    }

    var entries: [Row]
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { Studio2Hairline(inset: 0) }
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(row.title)
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(palette.textPrimary)
                                .monospacedDigit()
                            Spacer(minLength: CheinRadius.xs)
                            Text(row.date)
                                .font(.chein(.footnote))
                                .foregroundStyle(palette.textSecondary)
                        }
                        Text(row.reason)
                            .font(.chein(.footnote))
                            .foregroundStyle(palette.textSecondary)
                    }
                    .padding(.vertical, CheinRadius.xs)
                    .frame(minHeight: CheinSpace.cta)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.top, CheinFormMetrics.buttonGap)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(lang == .en ? "Public record" : "公开记录")
        }
    }
}

/// A round tick row: a Toggle, so VoiceOver reads it as one with its state (HTML `.ck`: 16.5 semibold, 28 pt ring).
struct Studio2PublicTickStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Studio2PublicTickRow(configuration: configuration)
    }
}

struct Studio2PublicTickRow: View {
    var configuration: ToggleStyleConfiguration
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinPalette) private var palette
    @ScaledMetric(relativeTo: .body) var box: CGFloat = 28

    var body: some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: CheinFormMetrics.fieldGap) {
                configuration.label
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ZStack {
                    Circle().strokeBorder(configuration.isOn ? palette.primaryFill : palette.textTertiary.opacity(0.5), lineWidth: 2)
                    if configuration.isOn {
                        Circle().fill(palette.primaryFill)
                        Image(systemName: "checkmark")
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(palette.primaryText)
                            .transition(reduceMotion ? .identity : .scale.combined(with: .opacity))
                    }
                }
                .frame(width: box, height: box)
                .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: configuration.isOn)
                .accessibilityHidden(true)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cheinHaptic(.selection, trigger: configuration.isOn)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(configuration.isOn ? [.isToggle, .isSelected] : [.isToggle])
    }
}

/// Loading: the shape of step 1.
private struct Studio2PublicLoading: View {
    var english: Bool
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
            Text(verbatim: "免费的故事，三步就能公开").font(.chein(.subhead))
            CheinRadius.continuous(CheinRadius.l)
                .fill(palette.systemFill)
                .aspectRatio(374 / 392, contentMode: .fit)
            Capsule().fill(palette.systemFill).frame(height: CheinFormMetrics.fieldHeight)
        }
        .redacted(reason: .placeholder)
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(english ? "Loading" : "加载中")
    }
}
