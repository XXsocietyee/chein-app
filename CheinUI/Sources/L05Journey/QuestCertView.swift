import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

// MARK: - quest-cert (通关凭证): the ticket stub a player keeps after finishing a story
//
// HTML: proto/pages/roam-journey/zz-quest-cert.js (spec handoff/ui2-1222/r3-phones.html #ct).
// 1 after the finish: hold 0.8 s to keep (holding is the consent to save the three numbers and the time); with
//   VoiceOver, Switch Control or Reduce Motion a normal button opens the same confirmation.
// 2 the stubs: newest first, tap one to pull it out, 给人看 pushes 3, the bin asks once.
// 3 show it: a 24 h link, other people see the three numbers only; 收回链接 closes it at once.
// Params: `teamId` + `roomId` open the finish (1); without them the page opens on the stubs (2).
// Never says that somebody was at a place: the card does not prove that.

struct QuestCertView: View {
    @Binding var state: String
    let params: [String: String]
    @StateObject private var store: QuestCertStore

    init(state: Binding<String>, params: [String: String] = [:]) {
        _state = state
        self.params = params
        let initial = state.wrappedValue
        _store = StateObject(wrappedValue: QuestCertStore(source: QuestCertSources.current(state: initial)))
    }

    static let finishStates: Set<String> = ["normal", "holding", "kept", "already-kept"]

    private var finish: (team: Int, room: String)? {
        if params["view"] == "stubs" { return nil }
        if let team = params["teamId"].flatMap(Int.init), let room = params["roomId"], !room.isEmpty { return (team, room) }
        #if DEBUG
        if CheinData.samplesAllowed && CheinData.resolve(QuestCertSource.self) == nil && Self.finishStates.contains(state) {
            return (QuestCertSample.finished.teamID, QuestCertSample.finished.roomID)
        }
        #endif
        return nil
    }

    var body: some View {
        Group {
            if let finish {
                QuestCertFinish(store: store, teamID: finish.team, roomID: finish.room, seed: state)
            } else {
                QuestCertStubs(store: store, seed: state)
            }
        }
        .environment(\.colorScheme, .dark)
        .cheinPageColorScheme(.dark)
        .cheinRoleBoundary(fixed: .dark)
        .preferredColorScheme(.dark)
    }
}

// MARK: - copy

enum QuestCertCopy {
    static let title = CheinCopy(zh: "通关凭证", en: "Certificate")
    static let onlyYou = CheinCopy(zh: "仅自己可见", en: "Private")
    static let onlyYouList = CheinCopy(zh: "仅自己可见", en: "Private")
    static let hold = CheinCopy(zh: "长按收藏", en: "Hold to collect")
    static let keep = CheinCopy(zh: "收藏", en: "Collect")
    static let keepAsk = CheinCopy(zh: "收藏这张凭证？", en: "Collect this certificate?")
    static let saving = CheinCopy(zh: "正在收藏", en: "Collecting")
    static let kept = CheinCopy(zh: "已收藏", en: "Collected")
    static let already = CheinCopy(zh: "已收藏", en: "Collected")
    static let mine = CheinCopy(zh: "我的凭证", en: "My certificates")
    static let unconfirmed = CheinCopy(zh: "未确认", en: "Not confirmed")
    static let notOpen = CheinCopy(zh: "暂未开放", en: "Not available yet")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let back = CheinCopy(zh: "返回", en: "Back")
    static let signIn = CheinCopy(zh: "登录", en: "Sign in")
    static let signedOut = CheinCopy(zh: "请先登录", en: "Sign in first")
    static let failed = CheinCopy(zh: "加载失败", en: "Couldn't load")
    static let notFinished = CheinCopy(zh: "故事未完成", en: "Story not finished")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let noStubs = CheinCopy(zh: "暂无凭证", en: "No certificates")
    static let show = CheinCopy(zh: "分享", en: "Share")
    static let older = CheinCopy(zh: "加载更多", en: "Load more")
    static let removeDetail = CheinCopy(zh: "删除后无法恢复", en: "This can't be undone")
    static let remove = CheinCopy(zh: "删除", en: "Delete")
    static let removed = CheinCopy(zh: "已删除", en: "Deleted")
    static let others = CheinCopy(zh: "分享预览", en: "Preview")
    static let brand = CheinCopy(zh: "通关凭证", en: "Certificate")
    static let finished = CheinCopy(zh: "已通关", en: "Completed")
    static let revokedTitle = CheinCopy(zh: "链接已撤回", en: "Link revoked")
    static let revokedLine = CheinCopy(zh: "已分享的链接已失效", en: "Shared links no longer work")
    static let expiredTitle = CheinCopy(zh: "链接已过期", en: "Link expired")
    static let noLink = CheinCopy(zh: "暂无链接", en: "No link")
    /// Opens the system share sheet (which has Copy in it).
    static let send = CheinCopy(zh: "发送链接", en: "Send link")
    static let revoke = CheinCopy(zh: "撤回链接", en: "Revoke link")
    static let open = CheinCopy(zh: "创建链接", en: "Create link")
    static let renew = CheinCopy(zh: "重新生成", en: "New link")
    static let stages = CheinCopy(zh: "章", en: "chapters")
    static let partners = CheinCopy(zh: "题", en: "puzzles")
    static let decisions = CheinCopy(zh: "个分支", en: "branches")

    /// "N 张票根" only when every stub is loaded; while older pages remain the count would be wrong, so 通关凭证.
    static func heading(ready: Bool, count n: Int, hasMore: Bool) -> CheinCopy {
        ready && n > 0 && !hasMore ? Self.count(n) : title
    }
    static func count(_ n: Int) -> CheinCopy { CheinCopy(zh: "\(n) 张凭证", en: n == 1 ? "1 certificate" : "\(n) certificates") }
    static func hoursLeft(_ h: Int) -> CheinCopy { CheinCopy(zh: "\(h) 小时后失效", en: h == 1 ? "Expires in 1 hour" : "Expires in \(h) hours") }
    static func removeAsk(_ title: String) -> CheinCopy { CheinCopy(zh: "删除「\(title)」？", en: "Delete “\(title)”?") }
    /// `X 章 · X 题 · X 个分支` (VoiceOver and the share text): the server's own numbers only.
    static func numbers(_ s: Int, _ p: Int, _ d: Int) -> CheinCopy {
        CheinCopy(zh: "\(s) 章 · \(p) 题 · \(d) 个分支",
                  en: "\(s) \(s == 1 ? "chapter" : "chapters") · \(p) \(p == 1 ? "puzzle" : "puzzles") · \(d) \(d == 1 ? "branch" : "branches")")
    }
}

// MARK: - the three numbers

struct QuestCertNumbers: View {
    let stages: Int
    let partners: Int
    let decisions: Int
    var ink: Color = CheinColor.textPrimary
    var muted: Color = CheinColor.textSecondary
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 0) { cells }
            VStack(spacing: 14) { cells }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(QuestCertCopy.numbers(stages, partners, decisions).text(lang)))
    }

    @ViewBuilder private var cells: some View {
        cell(stages, QuestCertCopy.stages)
        cell(partners, QuestCertCopy.partners)
        cell(decisions, QuestCertCopy.decisions)
    }

    private func cell(_ value: Int, _ label: CheinCopy) -> some View {
        VStack(spacing: 6) {
            Text(verbatim: "\(value)")
                .font(.chein(.largeTitle, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(ink)
            Text(label.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }
}

/// The lower half of the ticket: bottom corners rounded, two half-circle notches on the tear line.
struct QuestCertStubShape: Shape {
    var radius: CGFloat = 26
    var notch: CGFloat = 10

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let r = min(radius, rect.height / 2, rect.width / 2)
        path.move(to: CGPoint(x: rect.minX + notch, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - notch, y: rect.minY))
        path.addArc(center: CGPoint(x: rect.maxX, y: rect.minY), radius: notch, startAngle: .degrees(180), endAngle: .degrees(90), clockwise: true)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        path.addArc(center: CGPoint(x: rect.maxX - r, y: rect.maxY - r), radius: r, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        path.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        path.addArc(center: CGPoint(x: rect.minX + r, y: rect.maxY - r), radius: r, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + notch))
        path.addArc(center: CGPoint(x: rect.minX, y: rect.minY), radius: notch, startAngle: .degrees(90), endAngle: .degrees(0), clockwise: true)
        path.closeSubpath()
        return path
    }
}

/// The ticket: cover above, the three numbers below a dotted tear line.
struct QuestCertTicket: View {
    let title: String
    let cover: String?
    let stages: Int
    let partners: Int
    let decisions: Int
    let torn: Bool
    @ScaledMetric(relativeTo: .largeTitle) private var coverHeight: CGFloat = 340
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                if let cover { CheinPicture(cover) } else { CheinColor.surface }
                LinearGradient(colors: [.clear, .black.opacity(0.66)], startPoint: .center, endPoint: .bottom)
                Text(verbatim: title)
                    .font(.chein(.largeTitle, weight: .heavy))
                    .foregroundStyle(.white)
                    .padding(20)
            }
            .frame(maxWidth: .infinity)
            .frame(height: coverHeight)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26, style: .continuous))
            .offset(y: torn ? -10 : 0)

            QuestCertNumbers(stages: stages, partners: partners, decisions: decisions,
                             ink: CheinColor.primaryText, muted: CheinColor.primaryText.opacity(0.58))
                .padding(.vertical, 30)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity)
                .background(CheinColor.primaryFill, in: QuestCertStubShape())
                .overlay(alignment: .top) {
                    Line()
                        .stroke(CheinColor.primaryText.opacity(0.25), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                        .frame(height: 2)
                        .padding(.horizontal, 18)
                        .accessibilityHidden(true)
                }
                .rotationEffect(.degrees(torn && !reduceMotion ? 2.6 : 0), anchor: .topLeading)
                .offset(y: torn ? 16 : 0)
        }
        .animation(reduceMotion ? nil : .spring(response: 0.7, dampingFraction: 0.8), value: torn)
        .accessibilityElement(children: .combine)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        }
    }
}

/// The hold's own state, kept pure so it can be tested: press fills, release springs back unless held, a save that
/// ends without success resets it so the next hold fills again.
struct QuestCertHold: Equatable {
    private(set) var progress: CGFloat
    private(set) var held = false

    init(seed: CGFloat = 0) { progress = min(1, max(0, seed)) }

    /// Start of a press: the bar animates to full (unless the hold already completed).
    mutating func press() { if !held { progress = 1 } }
    /// Letting go early: springs back.
    mutating func release() { if !held { progress = 0 } }
    /// 0.8 s reached: the hold is the consent.
    mutating func complete() { held = true; progress = 1 }
    /// The save ended without success (没有确认, not open, signed out).
    mutating func reset() { held = false; progress = 0 }
}

/// Press and hold for 0.8 s. Letting go early springs back. VoiceOver's activate opens the same confirmation.
struct QuestCertHoldButton: View {
    let title: String
    let hint: String
    let disabled: Bool
    let onHeld: () -> Void
    let onAccessible: () -> Void
    /// Bumped by the page when a save ends without success.
    var resets: Int = 0
    var seed: CGFloat = 0
    @State private var hold = QuestCertHold()
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 56
    private var progress: CGFloat { hold.progress }

    var body: some View {
        ZStack {
            Capsule(style: .continuous).fill(CheinColor.secondaryFill)
            Capsule(style: .continuous).fill(CheinColor.primaryFill)
                .scaleEffect(x: max(0.0001, progress), y: 1, anchor: .leading)
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(.white)
                .blendMode(.difference)
                .padding(.horizontal, 16)
        }
        .compositingGroup()
        // A fixed height: the capsules take every height they are offered, and the bottom inset offers the whole page.
        .frame(maxWidth: .infinity, minHeight: max(height, CheinSpace.hit), maxHeight: max(height, CheinSpace.hit))
        .contentShape(Capsule(style: .continuous))
        .opacity(disabled ? 0.6 : 1)
        .onAppear { if hold.progress == 0 && !hold.held { hold = QuestCertHold(seed: seed) } }
        .onChange(of: resets) { _, _ in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { hold.reset() }
        }
        .onLongPressGesture(minimumDuration: 0.8, maximumDistance: 40) {
            guard !disabled, !hold.held else { return }
            hold.complete()
            onHeld()
        } onPressingChanged: { pressing in
            guard !disabled, !hold.held else { return }
            if pressing {
                withAnimation(.linear(duration: 0.8)) { hold.press() }
            } else {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { hold.release() }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityHint(Text(hint))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if !disabled { onAccessible() } }
    }
}

// MARK: - 1 after the finish

/// What the finish shows for a run reply. Not finished is its own state (走完这个故事才能收 + 返回), never the error.
enum QuestCertFinishPhase: Equatable {
    case loading, ready, notFinished, signedOut, notOpen, failed

    static func after(_ reply: QuestCertRunReply) -> QuestCertFinishPhase {
        switch reply {
        case .ready: .ready
        case .notFinished: .notFinished
        case .signedOut: .signedOut
        case .notOpen: .notOpen
        case .failed: .failed
        }
    }

    /// Only a failed read offers 重试; the other states offer their own way on.
    var retries: Bool { self == .failed }
}

struct QuestCertFinish: View {
    @ObservedObject var store: QuestCertStore
    let teamID: Int
    let roomID: String
    let seed: String

    private typealias Phase = QuestCertFinishPhase
    private enum Keep: Equatable { case can, saving, kept, already }

    @State private var phase: Phase = .loading
    @State private var run: QuestCertRun?
    @State private var keep: Keep = .can
    @State private var confirming = false
    @State private var keptCount = 0
    @State private var holdResets = 0
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl

    /// A hold is not offered where it is hard to do or to see: a normal button with the same confirmation instead.
    private var plainButton: Bool { reduceMotion || voiceOver || switchControl }

    var body: some View {
        // proto `nav: false`: only the round back button over the ticket, no title in the bar.
        L05Screen(title: QuestCertCopy.title, showsLargeTitle: false, overImage: true) {
            switch phase {
            case .loading:
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            case .notOpen:
                CheinUnavailable(.notOpen, actionTitle: QuestCertCopy.back) { l05.back() }
            case .signedOut:
                QuestCertPlain(title: QuestCertCopy.signedOut, action: QuestCertCopy.signIn) { l05.open("login") }
            case .notFinished:
                // Not an error: the story is not finished yet, so there is nothing to keep and nothing to retry.
                QuestCertPlain(title: QuestCertCopy.notFinished, action: QuestCertCopy.back) { l05.back() }
            case .failed:
                QuestCertPlain(title: QuestCertCopy.failed, action: QuestCertCopy.retry) { Task { await loadRun() } }
            case .ready:
                if let run { ready(run) }
            }
        }
        .task { await loadRun() }
        .cheinHaptic(.success, trigger: keptCount)
        .cheinActions(
            QuestCertCopy.keepAsk.text(lang),
            message: QuestCertCopy.onlyYou.text(lang),
            isPresented: $confirming,
            actions: [CheinPopupAction(QuestCertCopy.keep.text(lang)) { save() }],
            cancel: QuestCertCopy.cancel.text(lang)
        )
    }

    private func ready(_ run: QuestCertRun) -> some View {
        ScrollView {
            QuestCertTicket(title: run.title, cover: run.cover, stages: run.stages, partners: run.partners,
                            decisions: run.decisions, torn: keep == .kept || keep == .already)
                .padding(.horizontal, 26)
                .padding(.top, 12)
                .padding(.bottom, 40)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 14) {
                Text(line.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.updatesFrequently)
                if keep == .kept || keep == .already {
                    Button(QuestCertCopy.mine.text(lang)) { l05.open("quest-cert?view=stubs") }
                        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                } else if plainButton {
                    Button(QuestCertCopy.keep.text(lang)) { confirming = true }
                        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                        .disabled(keep == .saving)
                } else {
                    QuestCertHoldButton(title: QuestCertCopy.hold.text(lang), hint: QuestCertCopy.onlyYou.text(lang),
                                        disabled: keep == .saving, onHeld: save, onAccessible: { confirming = true },
                                        resets: holdResets, seed: seed == "holding" ? 0.5 : 0)
                }
            }
            .padding(.horizontal, 26)
            .padding(.bottom, 12)
        }
    }

    private var line: CheinCopy {
        switch keep {
        case .can: QuestCertCopy.onlyYou
        case .saving: QuestCertCopy.saving
        case .kept: QuestCertCopy.kept
        case .already: QuestCertCopy.already
        }
    }

    private func loadRun() async {
        phase = .loading
        let reply = await store.source.run(teamID: teamID, roomID: roomID)
        if case .ready(let value, let alreadyKept) = reply {
            run = value
            keep = alreadyKept ? .already : .can
        }
        phase = QuestCertFinishPhase.after(reply)
        if phase == .ready && seed == "kept" && keep == .can { save() }
    }

    /// Holding (or the confirmation) is the consent. Success only after the card was read back.
    private func save() {
        guard let run, keep == .can else { return }
        keep = .saving
        Task {
            switch await store.keep(run) {
            case .done:
                keep = .kept
                keptCount += 1
            case .alreadyKept:
                keep = .already
            case .signedOut:
                keep = .can
                holdResets += 1
                phase = .signedOut
            case .notOpen:
                keep = .can
                holdResets += 1
                l05.notice(QuestCertCopy.notOpen)
            case .unconfirmed:
                keep = .can
                holdResets += 1
                l05.notice(QuestCertCopy.unconfirmed)
            }
        }
    }
}

// MARK: - 2 the stubs

struct QuestCertStubs: View {
    @ObservedObject var store: QuestCertStore
    let seed: String

    @State private var pulled: UUID?
    /// The stub the removal is about. It stays after the dialog closed: its title and choice are drawn until then.
    @State private var asking: QuestCertCard?
    @State private var askShown = false
    @State private var showing: QuestCertShowTarget?
    @State private var seeded = false
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private var title: CheinCopy {
        QuestCertCopy.heading(ready: store.phase == .ready, count: store.cards.count, hasMore: store.hasMore)
    }

    var body: some View {
        L05Screen(title: title) {
            content
        }
        .task {
            guard !seeded else { return }
            seeded = true
            await store.load()
            await applySeed()
        }
        // Another account signed in while the app was away: drop the old account's stubs and read again.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await store.syncAccount() } }
        }
        .onChange(of: store.account) { _, _ in
            pulled = nil
            askShown = false
            asking = nil
            showing = nil
        }
        .navigationDestination(item: $showing) { target in
            QuestCertShow(store: store, cardID: target.id, seed: target.seed)
        }
        .cheinActions(
            asking.map { QuestCertCopy.removeAsk(label($0).title).text(lang) },
            message: QuestCertCopy.removeDetail.text(lang),
            isPresented: $askShown,
            actions: removeActions,
            cancel: QuestCertCopy.cancel.text(lang)
        )
    }

    private var removeActions: [CheinPopupAction] {
        guard let card = asking else { return [] }
        return [CheinPopupAction(QuestCertCopy.remove.text(lang), role: .destructive) { remove(card) }]
    }

    private func ask(_ card: QuestCertCard) {
        asking = card
        askShown = true
    }

    @ViewBuilder private var content: some View {
        switch store.phase {
        case .loading:
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(0..<4, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 26, style: .continuous).fill(CheinColor.surface).frame(height: 84)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 18)
            }
            .accessibilityLabel(Text(lang == .en ? "Loading" : "正在加载"))
        case .notOpen:
            CheinUnavailable(.notOpen, actionTitle: QuestCertCopy.back) { l05.back() }
        case .signedOut:
            QuestCertPlain(title: QuestCertCopy.signedOut, action: QuestCertCopy.signIn) { l05.open("login") }
        case .failed:
            QuestCertPlain(title: QuestCertCopy.failed, action: QuestCertCopy.retry) { Task { await store.load() } }
        case .ready:
            if store.cards.isEmpty {
                QuestCertPlain(title: QuestCertCopy.noStubs, action: nil) {}
            } else {
                list
            }
        }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(QuestCertCopy.onlyYouList.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                LazyVStack(spacing: 8) {
                    ForEach(store.cards) { card in stub(card) }
                }
                .padding(.horizontal, 14)
                .padding(.top, 18)
                if store.hasMore {
                    Button(QuestCertCopy.older.text(lang)) { Task { await older() } }
                        .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
                        .disabled(store.pending)
                        .padding(.horizontal, 14)
                        .padding(.top, 16)
                }
            }
            .padding(.bottom, 40)
        }
    }

    private func label(_ card: QuestCertCard) -> QuestCertLabels.Label {
        store.label(card.id) ?? .init(title: QuestCertCopy.title.text(lang), cover: nil)
    }

    private func stub(_ card: QuestCertCard) -> some View {
        let open = pulled == card.id
        let name = label(card)
        return VStack(spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.85)) { pulled = open ? nil : card.id }
            } label: {
                ZStack(alignment: .leading) {
                    if let cover = name.cover { CheinPicture(cover) } else { CheinColor.raised }
                    LinearGradient(colors: [.black.opacity(0.66), .black.opacity(0.2)], startPoint: .leading, endPoint: .trailing)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: name.title).font(.chein(.title3, weight: .bold))
                        Text(QuestCertRules.dayLabel(card, now: store.now(), en: lang == .en)).font(.chein(.caption))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 16)
                }
                .frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(Text(open ? (lang == .en ? "Expanded" : "已展开") : ""))
            .accessibilityHint(Text(open ? (lang == .en ? "Collapse" : "收起") : (lang == .en ? "Expand" : "展开")))

            if open {
                VStack(spacing: 24) {
                    QuestCertNumbers(stages: card.stages, partners: card.partners, decisions: card.decisions)
                    HStack(spacing: 8) {
                        Button(QuestCertCopy.show.text(lang)) { showing = QuestCertShowTarget(id: card.id, seed: "") }
                            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                        Button { ask(card) } label: {
                            Image(systemName: "trash")
                                .font(.chein(.body, weight: .semibold))
                                .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
                        }
                        .buttonStyle(.cheinSecondary)
                        .accessibilityLabel(Text(QuestCertCopy.remove.text(lang) + name.title))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 24)
                .transition(.opacity)
            }
        }
        .background(CheinColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .disabled(store.pending)
    }

    private func older() async {
        if !(await store.loadOlder()) { l05.notice(QuestCertCopy.unconfirmed) }
    }

    private func remove(_ card: QuestCertCard) {
        Task {
            switch await store.remove(card) {
            case .done:
                pulled = store.cards.first?.id
                l05.notice(QuestCertCopy.removed)
            case .notOpen: l05.notice(QuestCertCopy.notOpen)
            case .signedOut: await store.load()
            case .alreadyKept, .unconfirmed:
                l05.notice(QuestCertCopy.unconfirmed)
                await store.reread(card.id)
            }
        }
    }

    /// Review states of the HTML page, on the sample source only.
    private func applySeed() async {
        guard let first = store.cards.first else { return }
        switch seed {
        case "pulled": pulled = first.id
        case "delete": pulled = first.id; ask(first)
        case "link-open", "link-expired", "no-link", "link-new", "link-revoked": showing = QuestCertShowTarget(id: first.id, seed: seed)
        case "stubs", "many": pulled = nil
        default: pulled = first.id
        }
    }
}

struct QuestCertShowTarget: Hashable, Identifiable {
    let id: UUID
    let seed: String
}

// MARK: - 3 show it

struct QuestCertShow: View {
    @ObservedObject var store: QuestCertStore
    let cardID: UUID
    let seed: String
    @State private var seeded = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L05Screen(title: QuestCertCopy.others) {
            if let card = store.card(cardID) {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    page(card, now: context.date)
                }
            } else {
                QuestCertPlain(title: QuestCertCopy.failed, action: QuestCertCopy.back) { dismiss() }
            }
        }
        .task {
            guard !seeded, let card = store.card(cardID) else { return }
            seeded = true
            if seed == "link-new" { await act { await store.share(card) } }
            if seed == "link-revoked" {
                await act { await store.share(card) }
                if let fresh = store.card(cardID) { await act { await store.revoke(fresh) } }
            }
        }
    }

    private func page(_ card: QuestCertCard, now: Date) -> some View {
        let state = QuestCertRules.linkState(card, now: now, revoked: store.revoked.contains(card.id))
        let isOpen: Bool = { if case .open = state { return true } else { return false } }()
        return ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 0) {
                    Label(QuestCertCopy.brand.text(lang), systemImage: "link")
                        .font(.chein(.caption))
                        .foregroundStyle(isOpen ? CheinColor.primaryText.opacity(0.58) : CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 38)
                    Divider().overlay(isOpen ? CheinColor.primaryText.opacity(0.1) : CheinColor.separator)
                    VStack(spacing: 34) {
                        Text(heading(state).text(lang))
                            .font(.chein(isOpen ? .title2 : .title3, weight: .heavy))
                            .foregroundStyle(isOpen ? CheinColor.primaryText : CheinColor.textSecondary)
                            .multilineTextAlignment(.center)
                        if isOpen {
                            // What other people see: the three numbers and nothing else.
                            QuestCertNumbers(stages: card.stages, partners: card.partners, decisions: card.decisions,
                                             ink: CheinColor.primaryText, muted: CheinColor.primaryText.opacity(0.58))
                        }
                    }
                    .padding(.vertical, 40)
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, minHeight: 220)
                }
                .background(isOpen ? CheinColor.primaryFill : CheinColor.surface,
                            in: RoundedRectangle(cornerRadius: 30, style: .continuous))
                .padding(.horizontal, 40)
                .padding(.top, 22)
                .accessibilityElement(children: .combine)

                Text(line(state).text(lang))
                    .font(.chein(.subhead))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textSecondary)
                    .accessibilityAddTraits(.updatesFrequently)
            }
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom) {
            actions(card, state: state)
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
                .disabled(store.pending)
        }
    }

    private func heading(_ state: QuestCertLinkState) -> CheinCopy {
        switch state {
        case .open: QuestCertCopy.finished
        case .revoked: QuestCertCopy.revokedTitle
        case .expired: QuestCertCopy.expiredTitle
        case .noLink: QuestCertCopy.noLink
        }
    }

    private func line(_ state: QuestCertLinkState) -> CheinCopy {
        switch state {
        case .open(let hours): QuestCertCopy.hoursLeft(hours)
        case .revoked: QuestCertCopy.revokedLine
        case .expired: CheinCopy(zh: "", en: "")
        case .noLink: CheinCopy(zh: "", en: "")
        }
    }

    @ViewBuilder private func actions(_ card: QuestCertCard, state: QuestCertLinkState) -> some View {
        VStack(spacing: 8) {
            if case .open = state {
                if let link = store.link, link.cardID == card.id, link.version == card.shareVersion {
                    ShareLink(item: link.url,
                              subject: Text(QuestCertCopy.brand.text(lang)),
                              message: Text(verbatim: QuestCertRules.shared(card, en: lang == .en))) {
                        Label(QuestCertCopy.send.text(lang), systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                } else {
                    // The token of a link opened in an earlier visit is gone: it can be replaced or taken back, not copied.
                    Button { Task { await act { await store.share(card) } } } label: {
                        Label(QuestCertCopy.renew.text(lang), systemImage: "link")
                    }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                }
                Button(QuestCertCopy.revoke.text(lang)) { Task { await act { await store.revoke(card) } } }
                    .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
            } else {
                Button { Task { await act { await store.share(card) } } } label: {
                    Label((state == .noLink ? QuestCertCopy.open : QuestCertCopy.renew).text(lang), systemImage: "link")
                }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            }
            if store.pending { ProgressView() }
        }
    }

    /// After a link action that was not confirmed, read this one card again: reloading the list would drop the
    /// older pages, and a card from page 2 would then have nothing to show.
    private func act(_ write: () async -> QuestCertStore.Outcome) async {
        switch await write() {
        case .done: break
        case .notOpen: l05.notice(QuestCertCopy.notOpen)
        case .signedOut: await store.load()
        case .alreadyKept, .unconfirmed:
            l05.notice(QuestCertCopy.unconfirmed)
            await store.reread(cardID)
        }
    }
}

#if DEBUG
#Preview("quest-cert normal") { QuestCertPreview(state: "normal") }
#Preview("quest-cert stubs") { QuestCertPreview(state: "pulled") }
#Preview("quest-cert link-new") { QuestCertPreview(state: "link-new") }
#Preview("quest-cert not-open") { QuestCertPreview(state: "not-open") }

private struct QuestCertPreview: View {
    @State var state: String
    var body: some View {
        NavigationStack { QuestCertView(state: $state) }
    }
}
#endif

/// proto `.qc-plain`: one 22 pt bold line and the white capsule 18 pt below, centred on the black page.
private struct QuestCertPlain: View {
    let title: CheinCopy
    /// Nil: the line only (暂无凭证).
    let action: CheinCopy?
    let run: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 28) {
            Text(title.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let action {
                Button(action.text(lang), action: run)
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            }
        }
        .padding(.horizontal, 30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
