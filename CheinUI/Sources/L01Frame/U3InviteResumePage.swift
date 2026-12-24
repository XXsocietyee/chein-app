import CheinAssets
import CheinDesign
import SwiftUI

// u3b · invite-resume (proto/pages/zzzzzz-u3/invite-resume.js, drawing handoff/u3b/invite-resume.html).
// 有人邀请你吗: an empty dashed card with the system paste button turns over (0.8 s) into the invitation that was pasted.
// States: empty, reading, found-team, found-event, found-theme, not-ours, expired, full, already-joined, error.
// Motion: one card turn; Reduce Motion: a cross-fade, no shake. Haptics: success on found, error on not ours.
// The clipboard is read only through `PasteButton`, so iOS asks nothing and nothing is read before the tap.

struct U3InviteResumePage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinLoginHost) private var loginHost
    @Environment(\.u3InviteResumeService) private var liveService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @StateObject private var model: U3InviteResumeModel
    /// 加入 / 以后再说 / 没有邀请 already decided where the invitation goes; leaving after that keeps nothing.
    @State private var settled = false

    init(state: String) {
        self.state = state
        _model = StateObject(wrappedValue: U3InviteResumeModel(phase: U3InviteResumeFixtures.phase(for: state)))
    }

    private var service: U3InviteResumeService? {
        liveService ?? (loginHost.isPreview ? U3InviteResumeFixtures.service : nil)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                U3InviteResumeCard(
                    turned: model.phase.invite != nil,
                    misses: model.misses,
                    front: { front },
                    back: { back }
                )
                .padding(.top, CheinSpace.titleToContent)
                if typeSize.isAccessibilitySize, let invite = model.phase.invite {
                    // At accessibility sizes the words leave the picture so nothing is cut off.
                    U3InviteResumeCaption(invite: invite, onPicture: false)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinSpace.side)
                }
            }
            .padding(.top, U3InviteResumeMetrics.top)
            .padding(.bottom, CheinSpace.side)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) { foot }
        .background(CheinColor.ground.ignoresSafeArea())
        .cheinHaptic(.success, trigger: model.finds)
        .cheinHaptic(.error, trigger: model.misses)
        .task {
            model.attach(service)
            if case .host = loginHost { U3InviteResumeOnce().markShown() }
        }
        .onDisappear(perform: keepIfLeaving)
    }

    // MARK: header

    private var header: some View {
        VStack(spacing: 6) {
            L01Text(title)
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                L01Text(subtitle)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, U3InviteResumeMetrics.headerInset)
    }

    private var title: CheinCopy {
        switch model.phase {
        case .empty, .reading: CheinCopy(zh: "粘贴邀请链接", en: "Paste your invitation link")
        case .found, .joining: CheinCopy(zh: "已找到邀请", en: "Invitation found")
        case .alreadyJoined: CheinCopy(zh: "已加入该小队", en: "Already on this team")
        case .full: CheinCopy(zh: "小队已满", en: "Team is full")
        case .expired: CheinCopy(zh: "邀请已过期", en: "Invitation expired")
        case .notOurs: CheinCopy(zh: "无效的邀请链接", en: "Invalid invitation link")
        case .error: CheinCopy(zh: "没有网络连接", en: "No internet connection")
        }
    }

    /// What was found, or who to ask for a new invitation. The other states say it all in the title.
    private var subtitle: CheinCopy? {
        switch model.phase {
        case .empty, .reading, .notOurs, .error: return nil
        case .found(let invite), .joining(let invite), .alreadyJoined(let invite): return U3InviteResumeCopy.detail(invite.detail)
        case .full(let invite):
            return CheinCopy(zh: "请联系\(invite.inviter)", en: "Contact \(invite.inviter)")
        case .expired(let inviter):
            guard let inviter, !inviter.isEmpty else { return CheinCopy(zh: "请对方重新发送", en: "Ask for a new invitation") }
            return CheinCopy(zh: "请\(inviter)重新发送", en: "Ask \(inviter) for a new invitation")
        }
    }

    // MARK: card faces

    @ViewBuilder private var front: some View {
        VStack(spacing: CheinSpace.titleToContent) {
            switch model.phase {
            case .reading:
                clipboardSymbol
                ProgressView()
                    .controlSize(.large)
                    .tint(CheinColor.textPrimary)
                    .accessibilityLabel(L01Text.string(CheinCopy(zh: "正在读取", en: "Reading"), lang))
            case .error:
                Text(model.pasted)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(4)
                    .accessibilityLabel(L01Text.string(CheinCopy(zh: "已粘贴的内容", en: "Pasted text"), lang) + ", " + model.pasted)
                Button {
                    Task { await model.retry() }
                } label: {
                    L01Text(CheinCopy(zh: "重试", en: "Retry"))
                        .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
                }
                .buttonStyle(CheinButtonStyle(.primary))
            default:
                clipboardSymbol
                PasteButton(payloadType: String.self) { strings in
                    Task { @MainActor in await model.paste(strings) }
                }
                .buttonBorderShape(.capsule)
                .labelStyle(.titleAndIcon)
                .tint(CheinColor.strong)
                .accessibilityHint(L01Text.string(CheinCopy(zh: "粘贴邀请链接", en: "Pastes the invitation link"), lang))
            }
        }
        .padding(.horizontal, U3InviteResumeMetrics.faceInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            CheinRadius.continuous(U3InviteResumeMetrics.cardRadius)
                .strokeBorder(CheinColor.strong, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                .accessibilityHidden(true)
        }
    }

    private var clipboardSymbol: some View {
        Image(systemName: "doc.on.clipboard")
            .font(.largeTitle)
            .foregroundStyle(CheinColor.textSecondary)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var back: some View {
        if let invite = model.phase.invite {
            Button {
                // Turn the card back over to paste another link.
                if case .joining = model.phase { return }
                model.reset()
            } label: {
                ZStack(alignment: .bottomLeading) {
                    U3InviteResumeCoverView(cover: invite.cover)
                    LinearGradient(
                        stops: [.init(color: .black.opacity(0.1), location: 0.3), .init(color: .black.opacity(0.86), location: 1)],
                        startPoint: .top, endPoint: .bottom
                    )
                    if !typeSize.isAccessibilitySize {
                        U3InviteResumeCaption(invite: invite, onPicture: true)
                            .padding(U3InviteResumeMetrics.captionInset)
                    }
                }
                .clipShape(CheinRadius.continuous(U3InviteResumeMetrics.cardRadius))
                .contentShape(CheinRadius.continuous(U3InviteResumeMetrics.cardRadius))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L01Text.string(U3InviteResumeCopy.who(invite), lang) + ", " + U3InviteResumeCopy.what(invite))
            .accessibilityHint(L01Text.string(CheinCopy(zh: "粘贴其他链接", en: "Paste another link"), lang))
        } else {
            CheinColor.surface.clipShape(CheinRadius.continuous(U3InviteResumeMetrics.cardRadius))
        }
    }

    // MARK: bottom actions

    @ViewBuilder private var foot: some View {
        VStack(spacing: 10) {
            switch model.phase {
            case .found(let invite), .joining(let invite):
                L01Button(title: U3InviteResumeCopy.go(invite.link.kind), enabled: !isJoining) { accept() }
                laterButton
            case .alreadyJoined:
                L01Button(title: CheinCopy(zh: "查看小队", en: "View team"), enabled: !isJoining) { accept() }
                laterButton
            case .full, .expired:
                L01Button(title: CheinCopy(zh: "完成", en: "Done"), kind: .secondary, haptic: .light) { noInvitation() }
            default:
                L01Button(title: CheinCopy(zh: "没有邀请", en: "No invitation"), kind: .secondary, haptic: .light) { noInvitation() }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, U3InviteResumeMetrics.footTop)
        .padding(.bottom, 8)
        .background {
            LinearGradient(
                stops: [.init(color: CheinColor.ground.opacity(0), location: 0), .init(color: CheinColor.ground, location: 0.32)],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()
            .accessibilityHidden(true)
        }
    }

    private var laterButton: some View {
        Button(action: later) {
            L01Text(CheinCopy(zh: "以后再说", en: "Not now"))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var isJoining: Bool {
        if case .joining = model.phase { return true }
        return false
    }

    // MARK: actions

    private func accept() {
        Task { @MainActor in
            let before = model.phase
            guard let target = await model.accept() else {
                if model.phase == before, before.invite != nil, service != nil {
                    session.toast(CheinCopy(zh: "打开失败，请稍后重试", en: "Couldn’t open. Try again later."))
                }
                return
            }
            settled = true
            session.open(target.page, params: target.params)
        }
    }

    private func later() {
        settled = true
        if let invite = model.phase.invite, let service {
            session.open(CheinLink.to("home"))
            Task { @MainActor in
                // Say where it is only once the server has it.
                if await service.keep(invite) {
                    session.toast(CheinCopy(zh: "已保存到消息", en: "Saved in Messages"))
                } else {
                    session.toast(CheinCopy(zh: "保存失败", en: "Couldn’t save"))
                }
            }
        } else {
            session.open(CheinLink.to("home"))
        }
    }

    private func noInvitation() {
        settled = true
        session.open(CheinLink.to("home"))
    }

    /// Leaving with a found invitation (swipe back, another tab) keeps it in 消息 › 通知, like 以后再说.
    private func keepIfLeaving() {
        guard !settled, let invite = model.phase.invite, let service else { return }
        Task { _ = await service.keep(invite) }
    }
}

// MARK: - Pieces

/// The card that turns over. `front` is the empty dashed side, `back` the invitation.
private struct U3InviteResumeCard<Front: View, Back: View>: View {
    let turned: Bool
    let misses: Int
    @ViewBuilder let front: Front
    @ViewBuilder let back: Back
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            front.modifier(U3InviteResumeTurn(angle: angle, isBack: false, fade: reduceMotion, turned: turned))
            back.modifier(U3InviteResumeTurn(angle: angle, isBack: true, fade: reduceMotion, turned: turned))
        }
        .aspectRatio(U3InviteResumeMetrics.cardAspect, contentMode: .fit)
        .containerRelativeFrame(.horizontal) { length, _ in length * U3InviteResumeMetrics.cardWidthShare }
        .animation(reduceMotion ? .easeInOut(duration: 0.35) : U3InviteResumeMetrics.turn, value: turned)
        .keyframeAnimator(initialValue: CGFloat(0), trigger: misses) { content, x in
            content.offset(x: reduceMotion ? 0 : x)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(-7, duration: 0.08)
                CubicKeyframe(6, duration: 0.08)
                CubicKeyframe(-4, duration: 0.08)
                CubicKeyframe(2, duration: 0.08)
                SpringKeyframe(0, duration: 0.1)
            }
        }
    }

    private var angle: Double { turned && !reduceMotion ? 180 : 0 }
}

/// One face of the card. The visible face is chosen from the animated angle, so the switch happens at 90°.
/// Reduce Motion: no rotation, the faces cross-fade.
private struct U3InviteResumeTurn: ViewModifier, Animatable {
    var angle: Double
    let isBack: Bool
    let fade: Bool
    let turned: Bool

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        let showsBack = fade ? turned : angle >= 90
        let visible = isBack == showsBack
        content
            .rotation3DEffect(.degrees(isBack ? angle - 180 : angle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .opacity(visible ? 1 : 0)
            .allowsHitTesting(visible)
            .accessibilityHidden(!visible)
    }
}

private struct U3InviteResumeCaption: View {
    let invite: U3InviteResumeInvite
    let onPicture: Bool
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: onPicture ? .leading : .center, spacing: 3) {
            L01Text(U3InviteResumeCopy.who(invite))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Text(U3InviteResumeCopy.what(invite))
                .font(.chein(.subhead))
                .foregroundStyle(onPicture ? CheinColor.textPrimary.opacity(0.85) : CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(onPicture ? .leading : .center)
        .frame(maxWidth: .infinity, alignment: onPicture ? .leading : .center)
        .accessibilityElement(children: .combine)
    }
}

private struct U3InviteResumeCoverView: View {
    let cover: U3InviteResumeInvite.Cover?

    var body: some View {
        switch cover {
        case .bundle(let path):
            CheinPicture(path)
        case .remote(let url):
            AsyncImage(url: url) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                CheinColor.surface
            }
        case nil:
            CheinColor.surface
        }
    }
}

enum U3InviteResumeCopy {
    static func detail(_ detail: U3InviteResumeInvite.Detail) -> CheinCopy {
        switch detail {
        case .team(let name, let joined): CheinCopy(zh: "\(name) · \(joined) 人已加入", en: "\(name) · \(joined) joined")
        case .event(let signedUp): CheinCopy(zh: "活动 · \(signedUp) 人已报名", en: "Event · \(signedUp) signed up")
        case .theme(let stops): CheinCopy(zh: "主题 · \(stops) 个点位", en: "Theme · \(stops) stops")
        }
    }

    static func who(_ invite: U3InviteResumeInvite) -> CheinCopy {
        switch invite.link.kind {
        case .team: CheinCopy(zh: "\(invite.inviter)邀请你加入小队", en: "\(invite.inviter) invited you to a team")
        case .event: CheinCopy(zh: "\(invite.inviter)邀请你参加活动", en: "\(invite.inviter) invited you to an event")
        case .theme: CheinCopy(zh: "\(invite.inviter)分享了主题", en: "\(invite.inviter) shared a theme")
        }
    }

    /// Title · time, as the server sent them.
    static func what(_ invite: U3InviteResumeInvite) -> String {
        guard let when = invite.when, !when.isEmpty else { return invite.title }
        return "\(invite.title) · \(when)"
    }

    static func go(_ kind: U3InviteResumeLink.Kind) -> CheinCopy {
        switch kind {
        case .team: CheinCopy(zh: "加入小队", en: "Join team")
        case .event: CheinCopy(zh: "查看活动", en: "View event")
        case .theme: CheinCopy(zh: "查看主题", en: "View theme")
        }
    }
}

/// Measured from the drawing (320 pt screen): card 248 × 330, 32 pt corners, 26 pt below the status bar.
enum U3InviteResumeMetrics {
    static let top: CGFloat = 26
    static let headerInset: CGFloat = 24
    static let cardWidthShare: CGFloat = 248 / 320
    static let cardAspect: CGFloat = 248 / 330
    static let cardRadius: CGFloat = 40
    static let faceInset: CGFloat = 22
    static let captionInset: CGFloat = 22
    static let footTop: CGFloat = 28
    /// `.b-card3 .in` transition: transform .8s cubic-bezier(.3,.9,.25,1).
    static let turn = Animation.timingCurve(0.3, 0.9, 0.25, 1, duration: 0.8)
}

extension L01Text {
    /// The copy as a plain string, for accessibility labels.
    static func string(_ copy: CheinCopy, _ lang: CheinLang) -> String { copy.text(lang) }
}

// MARK: - Sample data (previews and the review host only)

enum U3InviteResumeFixtures {
    /// Not a real domain: previews and tests only.
    static let host = "links.example"

    static func phase(for state: String) -> U3InviteResumeModel.Phase {
        #if DEBUG
        switch state {
        case "reading": return .reading
        case "found-team": return .found(team)
        case "found-event": return .found(event)
        case "found-theme": return .found(theme)
        case "not-ours": return .notOurs
        case "expired": return .expired(inviter: "阿柚")
        case "full": return .full(team)
        case "already-joined": return .alreadyJoined(team)
        case "error": return .error
        default: return .empty
        }
        #else
        return .empty
        #endif
    }

    static var service: U3InviteResumeService? {
        #if DEBUG
        return U3InviteResumeService(
            hosts: [host],
            lookUp: { link in
                try? await Task.sleep(nanoseconds: 450_000_000)
                switch link.kind {
                case .team: return .found(team)
                case .event: return .found(event)
                case .theme: return .found(theme)
                }
            },
            accept: { invite in
                try? await Task.sleep(nanoseconds: 520_000_000)
                switch invite.link.kind {
                case .team: return .open(page: "team-detail", params: ["id": "tm1"])
                case .event: return .open(page: "club-event", params: ["activityId": "7301", "clubId": "9001"])
                case .theme: return .open(page: "topic-detail", params: ["id": "t1"])
                }
            },
            keep: { _ in true }
        )
        #else
        return nil
        #endif
    }

    #if DEBUG
    static let team = U3InviteResumeInvite(
        link: U3InviteResumeLink(kind: .team, value: "7K3QMP"), inviter: "阿柚", title: "老建筑年份线索", when: "周六 14:00",
        detail: .team(name: "周末小队", joined: 3), cover: .bundle("gameplay/cover-9914301.jpg")
    )
    static let event = U3InviteResumeInvite(
        link: U3InviteResumeLink(kind: .event, value: "AbC9"), inviter: "阿柚", title: "外滩夜走", when: "周六 19:30",
        detail: .event(signedUp: 12), cover: .bundle("fe-night.jpg")
    )
    static let theme = U3InviteResumeInvite(
        link: U3InviteResumeLink(kind: .theme, value: "12"), inviter: "阿柚", title: "老城厢半日", when: nil,
        detail: .theme(stops: 6), cover: .bundle("midlife-day.jpg")
    )
    #endif
}

#if DEBUG
#Preview("empty") { U3InviteResumePreview(state: "empty") }
#Preview("reading") { U3InviteResumePreview(state: "reading") }
#Preview("found-team") { U3InviteResumePreview(state: "found-team") }
#Preview("found-event") { U3InviteResumePreview(state: "found-event") }
#Preview("found-theme") { U3InviteResumePreview(state: "found-theme") }
#Preview("not-ours") { U3InviteResumePreview(state: "not-ours") }
#Preview("expired") { U3InviteResumePreview(state: "expired") }
#Preview("full") { U3InviteResumePreview(state: "full") }
#Preview("already-joined") { U3InviteResumePreview(state: "already-joined") }
#Preview("error") { U3InviteResumePreview(state: "error") }
#Preview("found-team AX5") {
    U3InviteResumePreview(state: "found-team").environment(\.dynamicTypeSize, .accessibility5)
}

private struct U3InviteResumePreview: View {
    let state: String
    @StateObject private var session = L01Session()

    var body: some View {
        U3InviteResumePage(state: state)
            .environmentObject(session)
            .environment(\.cheinLoginHost, .preview)
            .preferredColorScheme(.dark)
    }
}
#endif
