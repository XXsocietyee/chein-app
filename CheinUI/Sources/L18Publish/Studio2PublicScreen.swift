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
            // Author look: light ground, white cards, black primary (AGENT-RULES · Look; R3-RULES page root).
            .environment(\.colorScheme, .light)
            .cheinPageColorScheme(.light)
            .cheinRoleBoundary(fixed: .light)
            .preferredColorScheme(.light)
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
            .accessibilityIdentifier("studio2-public")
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
            unavailable(title: t("公开", "Public"), symbol: "person.crop.circle", detail: t("登录后才能公开故事。", "Sign in to make a story public."),
                        action: t("登录", "Sign in")) { route = L18Route("login") }
        case .closed:
            unavailable(title: t("公开", "Public"), symbol: "clock", detail: t("这里还没开放。", "This isn't open yet."),
                        action: t("返回", "Back")) { leave() }
        case .error:
            unavailable(title: t("读不到公开状态", "Unable to load"), symbol: "wifi.exclamationmark",
                        detail: t("网络断了，或者服务器没有回应。", "No connection, or the server didn't answer."),
                        action: t("重试", "Try again")) { Task { await store.load() } }
        case .ready:
            if let s = store.snapshot { page(s) }
        }
    }

    private func unavailable(title: String, symbol: String, detail: String, action: String, run: @escaping () -> Void) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            Text(detail)
        } actions: {
            Button(action, action: run)
                .buttonStyle(.cheinPrimary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background.secondary)
    }

    // MARK: the page

    private func page(_ s: Studio2PublicSnapshot) -> some View {
        let step = Studio2PublicLogic.step(s, now: now)
        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text(subtitle(s, step: step))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .padding(.horizontal, 4)
                if let note = store.note { noteBanner(note) }
                if let done = store.success { successLine(done) }
                switch step {
                case .pass: passStep(s)
                case .check: checkStep(s)
                case .who: whoStep(s)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 24)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(.background.secondary)
        .safeAreaInset(edge: .bottom, spacing: 0) { bottom(s, step: step) }
    }

    private func subtitle(_ s: Studio2PublicSnapshot, step: Studio2PublicLogic.Step) -> String {
        // In steps 1 and 2 a story can still be public (another version, or before a new review): say which.
        if step != .who && Studio2PublicLogic.isOut(s) {
            return t("现在公开的是第 \(s.release.version) 版", "Version \(s.release.version) is public now")
        }
        switch step {
        case .pass:
            let g = s.grant
            if !g.identityRegistered { return t("先做一次实名登记", "Register your real name once first") }
            switch Studio2PublicLogic.passStatus(g, now: now) {
            case .expired, .revoked:
                // Say it stopped only when the read shows it.
                return s.release.revision > 0 && !Studio2PublicLogic.isOut(s)
                    ? t("故事已停止公开", "The story is no longer public") : t("免费的故事，三步就能公开", "A free story, public in three steps")
            case .pending: return t("通过后就能送审故事", "Once approved, send the story for review")
            default: return t("免费的故事，三步就能公开", "A free story, public in three steps")
            }
        case .check:
            switch Studio2PublicLogic.checkStatus(s) {
            case .pending: return t("\(day(s.review.appliedAt))送审", "Sent \(day(s.review.appliedAt))")
            case .rejected: return t("\(day(s.review.appliedAt))审核", "Reviewed \(day(s.review.appliedAt))")
            case .revoked:
                return s.release.revision > 0 && !Studio2PublicLogic.isOut(s)
                    ? t("故事已停止公开", "The story is no longer public") : t("审核被收回", "Review taken back")
            case .invalidated: return t("换了新资格，旧的审核不能再用", "New permission: the old review no longer counts")
            default: return t("公开前再看一遍这一版", "Look over this version once more")
            }
        case .who:
            if s.review.appealOf != nil && !Studio2PublicLogic.isOut(s) && s.release.revision > 0 {
                return t("申诉已通过，再公开一次就好", "Appeal accepted. Make it public again")
            }
            if !s.versionLive { return t("第 \(store.version) 版还没上线", "Version \(store.version) isn't live yet") }
            if Studio2PublicLogic.isOut(s) {
                return Studio2PublicLogic.isMine(s, version: store.version)
                    ? "\(t("第 \(store.version) 版", "Version \(store.version)")) · \(Studio2PublicRegions.name(s.release.region, english: en))"
                    : t("现在公开的是第 \(s.release.version) 版", "Version \(s.release.version) is public now")
            }
            return s.release.revision > 0 ? t("已停止公开", "No longer public") : t("第 \(store.version) 版可以公开了", "Version \(store.version) can go public")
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
        case .unknown: text = t("还没收到结果", "No answer yet")
        case .changed: text = t("刚在别处改过，请再看一遍", "Changed somewhere else. Take another look")
        case .refused: text = t("没有改成，请再看一遍", "That didn't go through. Take another look")
        case .notApplied: text = t("没有改成，可以再试一次", "That didn't go through. You can try again")
        }
        return HStack(spacing: 12) {
            Text(text)
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
            if note == .unknown {
                Button {
                    Task { await store.recheck() }
                } label: {
                    Text(store.checking ? t("在查", "Checking") : t("再查一次", "Check again"))
                }
                .buttonStyle(.cheinSecondary)
                .disabled(store.checking)
            } else {
                Button(t("好", "OK")) { store.dismissNote() }
                    .buttonStyle(.cheinSecondary)
            }
        }
        .foregroundStyle(.background)
        .padding(.vertical, 10)
        .padding(.leading, 18)
        .padding(.trailing, 10)
        .background(Color.primary, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private func successLine(_ done: Studio2PublicStore.Success) -> some View {
        let text: String
        switch done {
        case .asked: text = t("已提交", "Sent")
        case .askWithdrawn: text = t("申请已撤回", "Request withdrawn")
        case .passGivenBack: text = t("资格已放弃", "Permission given back")
        case .sent: text = t("已送审", "Sent for review")
        case .appealSent: text = t("会换一位审核员看", "Another reviewer will look")
        case .sendWithdrawn: text = t("送审已撤回", "Review request withdrawn")
        case .released(let n): text = t("\(n)% 的队长看得到了", "\(n)% of team leaders can see it")
        case .changed: text = t("改好了", "Done")
        case .stopped: text = t("已停止公开", "No longer public")
        }
        return Label(text, systemImage: "checkmark.circle.fill")
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 4)
            .accessibilityAddTraits(.isStaticText)
    }

    // MARK: step 1 · permission

    @ViewBuilder
    private func passStep(_ s: Studio2PublicSnapshot) -> some View {
        let status = Studio2PublicLogic.passStatus(s.grant, now: now)
        let open = status == .none || status == .withdrawn
        let words = passWords(s.grant, status: status)
        ZStack {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(open ? AnyShapeStyle(.background) : AnyShapeStyle(Color.primary))
            Studio2PublicRing(on: 0, bright: open ? Color.primary : Color.white,
                              dim: open ? Color.primary.opacity(0.22) : Color.white.opacity(0.22))
                .padding(36)
            VStack(spacing: 5) {
                Text(words.big)
                    .font(.largeTitle.weight(.heavy))
                    .monospacedDigit()
                Text(words.small)
                    .font(.subheadline)
                    .monospacedDigit()
                    .opacity(0.72)
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(open ? Color.primary : Color.white)
            .padding(24)
        }
        .aspectRatio(374 / 392, contentMode: .fit)
        .padding(.top, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(words.big)，\(words.small)")
        if !s.grant.reason.isEmpty, status == .rejected || status == .revoked {
            Studio2PublicBubble(text: s.grant.reason, who: t("审核员", "Reviewer"))
        }
        Studio2PublicLater(rows: [(2, t("审核这一版", "Review this version")), (3, t("选给谁看", "Choose who sees it"))])
    }

    private func passWords(_ g: Studio2PublicGrant, status: Studio2PublicGrant.Status) -> (big: String, small: String) {
        switch status {
        case .withdrawn: return (t("30 天", "30 days"), t("申请已撤回", "Request withdrawn"))
        case .pending: return (t("审核中", "In review"), t("\(day(g.appliedAt))提交", "Sent \(day(g.appliedAt))"))
        case .rejected: return (t("没通过", "Not approved"), day(g.appliedAt))
        case .revoked: return (t("已停用", "Turned off"), t("公开资格", "Public permission"))
        case .expired: return (t("到期了", "Run out"), day(g.expiresAt))
        default: return (t("30 天", "30 days"), t("公开资格", "Public permission"))
        }
    }

    // MARK: step 2 · this version

    @ViewBuilder
    private func checkStep(_ s: Studio2PublicSnapshot) -> some View {
        let status = Studio2PublicLogic.checkStatus(s)
        Studio2PublicVersionCard(number: store.version, title: title, badge: checkBadge(status))
            .padding(.top, 6)
        if [.rejected, .revoked].contains(status), !s.review.reason.isEmpty {
            Studio2PublicBubble(text: s.review.reason, who: t("审核员", "Reviewer"))
        }
        if status != .pending {
            VStack(spacing: 0) {
                Toggle(t("素材都有授权", "All material is licensed"), isOn: $store.materials)
                    .toggleStyle(Studio2PublicTickStyle())
                Divider()
                Toggle(t("没有真人的隐私", "No real person's privacy"), isOn: $store.privacy)
                    .toggleStyle(Studio2PublicTickStyle())
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 4)
            .background(.background, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .disabled(store.locked)
        }
        passTile(s)
        Studio2PublicLater(rows: [(3, t("选给谁看", "Choose who sees it"))])
    }

    private func checkBadge(_ status: Studio2PublicReview.Status) -> String? {
        switch status {
        case .pending: return t("审核中", "In review")
        case .rejected: return t("没通过", "Not approved")
        case .revoked: return t("审核被收回", "Taken back")
        case .withdrawn: return t("已撤回", "Withdrawn")
        case .invalidated: return t("要重新送审", "Send again")
        default: return nil
        }
    }

    private func passTile(_ s: Studio2PublicSnapshot) -> some View {
        let left = Studio2PublicLogic.daysLeft(s.grant, now: now)
        return Studio2PublicTile(
            label: t("公开资格，还有 \(left) 天，\(day(s.grant.expiresAt))到期", "Public permission, \(left) days left, ends \(day(s.grant.expiresAt))"),
            title: t("还有 \(left) 天", "\(left) days left"),
            detail: t("\(day(s.grant.expiresAt))到期", "Ends \(day(s.grant.expiresAt))")
        ) {
            ZStack {
                Studio2PublicRing(on: left, bright: .white, dim: Color.white.opacity(0.22), width: 7)
                    .padding(4)
                Text(verbatim: "\(left)")
                    .font(.subheadline.weight(.heavy))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(.white)
            }
        } action: {
            sheet = .pass
        }
        .disabled(store.locked)
    }

    // MARK: step 3 · who sees it

    @ViewBuilder
    private func whoStep(_ s: Studio2PublicSnapshot) -> some View {
        VStack(spacing: 14) {
            Studio2PublicWhoDisc(share: store.share, english: en)
            CheinSegmentedChoice(t("给多少队长看", "How many team leaders"), selection: $store.share,
                                 options: Studio2PublicLogic.shares.map { ($0, "\($0)%") })
                .accessibilityHint(t("每 100 个队长里有几个看得到", "How many of every 100 team leaders see it"))
        }
        .padding(.horizontal, 16)
        .padding(.top, 20)
        .padding(.bottom, 16)
        .background(.background, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .padding(.top, 6)
        .disabled(store.locked)
        Button {
            sheet = .region
        } label: {
            HStack(spacing: 10) {
                Text(t("地区", "Region")).font(.body.weight(.semibold))
                Spacer(minLength: 8)
                Text(Studio2PublicRegions.name(store.region, english: en))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.leading, 18)
            .padding(.trailing, 14)
            .frame(minHeight: 58)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(.background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .disabled(store.locked)
        .accessibilityLabel(t("地区", "Region"))
        .accessibilityValue(Studio2PublicRegions.name(store.region, english: en))
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        layout {
            passTile(s)
            Studio2PublicTile(
                label: t("第 \(store.version) 版，审核已通过", "Version \(store.version), approved"),
                title: t("第 \(store.version) 版", "Version \(store.version)"),
                detail: t("已通过", "Approved")
            ) {
                Image(systemName: "doc.text.image")
                    .font(.title3)
                    .foregroundStyle(.white)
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
        .padding(.horizontal, 14)
        .padding(.top, 18)
        .padding(.bottom, 8)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .background {
            Rectangle()
                .fill(.background.secondary)
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.28)],
                                     startPoint: .top, endPoint: .bottom))
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func primary(_ text: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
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
            primary(t("去实名登记", "Register real name")) { route = L18Route("publish-topic", state: "step3") }
        } else if status == .pending {
            primary(t("审核中", "In review"), enabled: false) {}
            secondary(t("撤回申请", "Withdraw request")) { if store.makeGiveBack() != nil { sheet = .giveBack } }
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
            primary(t("去改故事", "Edit the story")) { route = L18Route("studio2-editor", params: ["draftID": store.work]) }
            secondary(t("不用改，换一位审核员看", "No changes: ask another reviewer"), enabled: ready) { send() }
        } else {
            let again = status == .revoked
            primary(ready ? (again ? t("重新送审", "Send again") : t("送审", "Send for review")) : t("先确认两件事", "Confirm both first"),
                    enabled: ready) { send() }
        }
        stopButton(s)
    }

    private func send() {
        Task { if let w = store.makeSend() { await store.perform(w) } }
    }

    @ViewBuilder
    private func whoButtons(_ s: Studio2PublicSnapshot) -> some View {
        if store.note == .unknown {
            primary(t("等结果", "Waiting for the answer"), enabled: false) {}
        } else if !s.versionLive {
            primary(t("先让这一版上线", "Make this version live first")) { leave() }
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
        case .first, .same: return t("公开", "Make public")
        case .swap: return t("换成第 \(store.version) 版", "Switch to version \(store.version)")
        case .edit:
            if store.region != Studio2PublicRegions.current(s.release.region) { return t("改范围", "Change who sees it") }
            return store.share > s.release.rollout ? t("放给更多人", "Show to more people") : t("放给少一点人", "Show to fewer people")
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
        case "confirm": sheet = .goWith("第一次公开", own: false)
        case "reason-bad": sheet = .goWith("想聊剧情加微信号 yuye", own: true)
        case "stop": sheet = .stop
        default: break
        }
        #endif
    }
}

// MARK: - parts

/// A note under a card: the reviewer's words.
struct Studio2PublicBubble: View {
    var text: String
    var who: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(text).font(.body.weight(.semibold))
            Text(who).font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
        .background(.background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.top, 6)
        .accessibilityElement(children: .combine)
    }
}

/// Later steps: a numbered quiet row each.
struct Studio2PublicLater: View {
    var rows: [(Int, String)]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(rows.indices, id: \.self) { index in
                let row = rows[index]
                HStack(spacing: 12) {
                    Text(verbatim: "\(row.0)")
                        .font(.footnote.weight(.bold))
                        .frame(minWidth: 26, minHeight: 26)
                        .overlay(Circle().strokeBorder(Color.primary.opacity(0.3), lineWidth: 1.5))
                        .accessibilityHidden(true)
                    Text(row.1)
                }
                .foregroundStyle(.secondary)
                .frame(minHeight: 48)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
    }
}

/// This version: a black card with the number and the story's name, and its review status as a white badge.
struct Studio2PublicVersionCard: View {
    var number: Int
    var title: String
    var badge: String?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let badge {
                Text(badge)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(.white, in: Capsule())
            }
            Spacer(minLength: 40)
            Text(lang == .en ? "Version \(number)" : "第 \(number) 版")
                .font(.largeTitle.weight(.heavy))
            if !title.isEmpty {
                Text(title).font(.subheadline).opacity(0.85)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, minHeight: 200, alignment: .leading)
        .padding(18)
        .background(Color.primary, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// A finished step, shrunk to a tile: a small dark square and two lines.
struct Studio2PublicTile<Mark: View>: View {
    var label: String
    var title: String
    var detail: String
    @ViewBuilder var mark: () -> Mark
    var action: () -> Void
    @ScaledMetric(relativeTo: .body) var side: CGFloat = 54

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                mark()
                    .frame(width: side, height: side)
                    .background(Color.primary, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.body.weight(.bold))
                    Text(detail).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(.background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
    }
}

/// 公开记录: every change, newest first, with its reason.
struct Studio2PublicHistory: View {
    struct Row: Identifiable {
        var id: Int
        var title: String
        var date: String
        var reason: String
    }

    var entries: [Row]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { Divider() }
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(row.title).font(.body.weight(.semibold)).monospacedDigit()
                            Spacer(minLength: 8)
                            Text(row.date).font(.footnote).foregroundStyle(.secondary)
                        }
                        Text(row.reason).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 8)
                    .frame(minHeight: 52)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 4)
            .padding(.top, 10)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(lang == .en ? "Public record" : "公开记录")
        }
    }
}

/// A round tick row: a Toggle, so VoiceOver reads it as one with its state.
struct Studio2PublicTickStyle: ToggleStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 12) {
                configuration.label
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ZStack {
                    Circle().strokeBorder(Color.primary.opacity(configuration.isOn ? 1 : 0.3), lineWidth: 2)
                    if configuration.isOn {
                        Circle().fill(Color.primary)
                        Image(systemName: "checkmark")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(.background)
                            .transition(reduceMotion ? .identity : .scale.combined(with: .opacity))
                    }
                }
                .frame(width: 28, height: 28)
                .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: configuration.isOn)
                .accessibilityHidden(true)
            }
            .frame(minHeight: 60)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(verbatim: "免费的故事，三步就能公开").font(.subheadline)
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(Color.primary.opacity(0.07))
                .aspectRatio(374 / 392, contentMode: .fit)
            Capsule().fill(Color.primary.opacity(0.07)).frame(height: 58)
        }
        .redacted(reason: .placeholder)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(.background.secondary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(english ? "Loading" : "加载中")
    }
}
