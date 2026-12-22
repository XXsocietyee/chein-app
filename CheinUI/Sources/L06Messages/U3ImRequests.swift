import SwiftUI
import CheinDesign
import CheinRoute

// u3 · 私信请求 (im-requests) — new page id (handoff/u3/im-requests.md, prototype pages/zzzzzz-u3/im-requests.js).
// One stranger at a time: a deck of cards, the next two peek out below. Card: 96 pt picture, name, what you share or
// the city, the one text message, 忽略 and 接受; ⋯ = 查看主页 / 举报并拉黑 (alert names the person). The card follows the
// finger and tilts up to 14°; past 90 pt or a fast flick it leaves at the finger's speed, otherwise it springs back;
// the deck moves up (.45, .8). Haptics: light at the threshold, success on accept. More than five: 列表 switches to a
// plain list with the same actions. The sender's locked chat is the `waiting` state (U3ImRequestsWaiting.swift).
// Data and rules are the existing gate's (IMRequests.swift, L06IMListSeed request rows, L06LiveConversation.isRequest).
// No endpoint yet: behind `U3ImRequestsCapability.messageRequests` (`CheinData.samplesAllowed`), hidden otherwise, not faked.

@MainActor
struct U3ImRequestsPage: View {
    let state: String
    var params: [String: String] = [:]

    @Environment(\.cheinLang) private var lang

    var body: some View {
        if !U3ImRequestsCapability.messageRequests {
            // Covers `waiting` too: without the endpoint no request can have been sent, so a link must not draw one.
            L06Page(title: CheinCopy(zh: "私信请求", en: "Message requests"), large: false) {
                ContentUnavailableView(CheinCopy(zh: "暂时无法查看私信请求", en: "Message requests aren't available yet").text(lang), systemImage: "tray")
            }
        } else if state == "waiting" || state == "declined-silent" {
            // declined-silent looks exactly like waiting: the sender never learns the request was ignored.
            U3ImRequestsWaiting(params: params)
        } else {
            U3ImRequestsInbox(state: state)
        }
    }
}

@MainActor
struct U3ImRequestsInbox: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang

    let state: String
    @State private var queue: [U3ImRequestsCard]
    @State private var listMode: Bool
    @State private var phase: String
    @State private var blockTarget: U3ImRequestsCard?
    @State private var acceptTick = 0
    private let live: Bool

    init(state: String) {
        self.state = state
        live = state == "normal" && L06Live.data != nil
        _queue = State(initialValue: live ? [] : U3ImRequestsSamples.cards(for: state))
        _listMode = State(initialValue: state == "list")
        _phase = State(initialValue: state == "normal" && L06Live.data != nil ? "loading" : (["loading", "error", "offline"].contains(state) ? state : "normal"))
    }

    private var offline: Bool { phase == "offline" }

    var body: some View {
        L06Page(title: CheinCopy(zh: "私信请求", en: "Message requests"), large: false, trailing: { modeButton }) {
            ScrollView {
                VStack(spacing: 0) {
                    if offline { offlineBar }
                    switch phase {
                    case "loading":
                        U3ImRequestsCardView(card: .filler, depth: 0, disabled: true, actions: .none)
                            .redacted(reason: .placeholder)
                            .padding(.horizontal, CheinSpace.side + 4)
                            .padding(.top, CheinSpace.side + 2)
                            .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
                    case "error":
                        ContentUnavailableView {
                            Label(CheinCopy(zh: "请求没能加载", en: "Couldn't load requests").text(lang), systemImage: "exclamationmark.triangle")
                        } actions: {
                            Button(CheinCopy(zh: "重试", en: "Retry").text(lang), action: retry)
                                .buttonStyle(CheinButtonStyle(.primary))
                        }
                        .padding(.top, CheinSpace.sectionTop * 2)
                    default:
                        if listMode {
                            U3ImRequestsList(cards: queue, disabled: offline, actions: cardActions)
                        } else {
                            U3ImRequestsDeck(queue: $queue, disabled: offline, actions: cardActions)
                                .padding(.horizontal, CheinSpace.side + 4)
                                .padding(.top, CheinSpace.side + 2)
                        }
                    }
                    footer
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .cheinHaptic(.success, trigger: acceptTick)
        .alert(blockTarget.map { CheinCopy(zh: "举报并拉黑\($0.name.zh)？", en: "Report and block \($0.name.en)?").text(lang) } ?? "",
               isPresented: Binding(get: { blockTarget != nil }, set: { if !$0 { blockTarget = nil } }),
               presenting: blockTarget) { card in
            Button(CheinCopy(zh: "举报并拉黑", en: "Report and block").text(lang), role: .destructive) { block(card) }
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
        } message: { _ in
            Text(CheinCopy(zh: "对方不会收到通知，也不能再给你发消息。", en: "They won't be notified and can't message you again.").text(lang))
        }
        .task {
            guard live else { return }
            await loadLive()
        }
    }

    @ViewBuilder private var modeButton: some View {
        if (phase == "normal" || phase == "offline") && (queue.count > U3ImRequestsRules.showListAbove || listMode) {
            Button(listMode ? CheinCopy(zh: "卡片", en: "Cards").text(lang) : CheinCopy(zh: "列表", en: "List").text(lang)) {
                withAnimation(CheinMotion.glass) { listMode.toggle() }
                session.bump(.selection)
            }
        }
    }

    private var offlineBar: some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "wifi.slash").accessibilityHidden(true)
            L06Label(CheinCopy(zh: "没有网络连接", en: "No internet connection"), style: .subhead, color: CheinColor.textSecondary)
            Spacer(minLength: 0)
            Button(CheinCopy(zh: "重试", en: "Retry").text(lang), action: retry)
                .buttonStyle(CheinButtonStyle(.secondary))
        }
        .foregroundStyle(CheinColor.textSecondary)
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, CheinRadius.xs)
        .padding(.vertical, CheinRadius.xs - 2)
        .background(CheinColor.surface, in: Capsule())
        .padding(.horizontal, CheinSpace.side + 4)
        .padding(.top, CheinRadius.s)
        .accessibilityElement(children: .contain)
    }

    private var footer: some View {
        VStack(spacing: CheinRadius.s) {
            L06Label(CheinCopy(zh: "接受之前，对方不知道你看过", en: "They won't know you've seen it until you accept"), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            Button(CheinCopy(zh: "谁可以私信我", en: "Who can message me").text(lang)) {
                session.go("social-privacy")
            }
            .buttonStyle(CheinButtonStyle(.secondary))
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side + 4)
        .padding(.top, CheinSpace.sectionTop + 14)
    }

    private var cardActions: U3ImRequestsCardActions {
        U3ImRequestsCardActions(
            accept: { accept($0) },
            ignore: { ignore($0) },
            profile: { session.go("friend-profile", context: ["person": $0.id]) },
            reportBlock: { blockTarget = $0 }
        )
    }

    // MARK: decisions (the deck animates the card out; these update the queue's owner)

    private func remove(_ card: U3ImRequestsCard) -> Int? {
        guard let index = queue.firstIndex(where: { $0.id == card.id }) else { return nil }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { _ = queue.remove(at: index) }
        return index
    }

    /// 接受 opens nothing by itself: the card leaves and a toast says the chat is open now.
    private func accept(_ card: U3ImRequestsCard) {
        _ = remove(card)
        acceptTick += 1
        session.toast(CheinCopy(zh: "可以和\(card.name.zh)聊天了", en: "You can chat with \(card.name.en) now"), haptic: .success)
    }

    /// 忽略 removes the request without telling the sender (4 s to take it back).
    private func ignore(_ card: U3ImRequestsCard) {
        guard let index = remove(card) else { return }
        session.offerUndo(CheinCopy(zh: "已忽略", en: "Ignored")) {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { queue.insert(card, at: min(index, queue.count)) }
        }
    }

    private func block(_ card: U3ImRequestsCard) {
        _ = remove(card)
        blockTarget = nil
        session.toast(CheinCopy(zh: "已举报并拉黑", en: "Reported and blocked"), haptic: .warning)
    }

    private func retry() {
        if live {
            Task { await loadLive() }
        } else {
            queue = U3ImRequestsSamples.cards(for: "normal")
            withAnimation(CheinMotion.glass) { phase = "normal" }
        }
    }

    /// Live: the request rows of the conversation list (owner decision #33, `isRequest`). Accept / ignore still need
    /// their endpoint, which is why the page stays behind the capability switch.
    private func loadLive() async {
        guard let data = L06Live.data else { return }
        phase = "loading"
        switch await data.conversations() {
        case .loaded(let list):
            queue = list.filter { $0.kind == .direct && $0.isRequest }.map { conversation in
                let trimmed = conversation.title.trimmingCharacters(in: .whitespacesAndNewlines)
                let name = trimmed.isEmpty ? CheinCopy(zh: "城瘾玩家", en: "Chein player") : CheinCopy(zh: trimmed, en: trimmed)
                return U3ImRequestsCard(id: "live\(conversation.id)", name: name, letter: String(name.zh.prefix(1)), shared: nil, text: nil,
                                        time: "", conversation: conversation.id)
            }
            phase = "normal"
        case .empty, .loading:
            queue = []
            phase = "normal"
        case .failed:
            phase = "error"
        }
    }
}

// MARK: - card

struct U3ImRequestsCardActions {
    var accept: (U3ImRequestsCard) -> Void
    var ignore: (U3ImRequestsCard) -> Void
    var profile: (U3ImRequestsCard) -> Void
    var reportBlock: (U3ImRequestsCard) -> Void

    static var none: U3ImRequestsCardActions { U3ImRequestsCardActions(accept: { _ in }, ignore: { _ in }, profile: { _ in }, reportBlock: { _ in }) }
}

struct U3ImRequestsCardView: View {
    let card: U3ImRequestsCard
    /// 0 = the top card; 1 and 2 peek out below.
    let depth: Int
    let disabled: Bool
    let actions: U3ImRequestsCardActions

    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var picture: CGFloat = 96
    @ScaledMetric(relativeTo: .body) private var minHeight: CGFloat = 440

    var body: some View {
        VStack(spacing: 0) {
            U3ImNewAvatar(letter: card.letter, picture: card.picture, size: picture)
                .padding(.top, CheinRadius.s + 14)
            L06Label(card.name, style: .title2, weight: .bold, alignment: .center)
                .padding(.top, CheinRadius.s + 2)
            if let shared = card.shared {
                L06Label(shared, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                    .padding(.top, 3)
            }
            if let text = card.text {
                L06Label(text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinRadius.s)
                    .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.card))
                    .padding(.top, CheinSpace.titleToContent - 2)
            }
            Spacer(minLength: CheinSpace.titleToContent)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CheinRadius.s - 2) { ignoreButton; acceptButton }
                VStack(spacing: CheinRadius.s - 2) { acceptButton; ignoreButton }
            }
        }
        .padding(.horizontal, CheinSpace.side + 4)
        .padding(.bottom, CheinSpace.side + 4)
        .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .top)
        .background(CheinColor.surface, in: CheinRadius.continuous(32))
        .overlay(alignment: .topTrailing) { more }
        .overlay { CheinRadius.continuous(32).strokeBorder(CheinColor.separator, lineWidth: 0.5) }
        // VoiceOver: the card's own actions, swiping is never the only way
        .accessibilityElement(children: depth == 0 ? .contain : .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "\(card.name.zh)的私信请求", en: "Message request from \(card.name.en)").text(lang)))
        .accessibilityHidden(depth > 0)
        .accessibilityActions {
            if depth == 0 && !disabled {
                Button(CheinCopy(zh: "接受", en: "Accept").text(lang)) { actions.accept(card) }
                Button(CheinCopy(zh: "忽略", en: "Ignore").text(lang)) { actions.ignore(card) }
                Button(CheinCopy(zh: "举报并拉黑", en: "Report and block").text(lang)) { actions.reportBlock(card) }
            }
        }
    }

    private var acceptButton: some View {
        Button(CheinCopy(zh: "接受", en: "Accept").text(lang)) { actions.accept(card) }
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            .disabled(disabled)
    }

    private var ignoreButton: some View {
        Button(CheinCopy(zh: "忽略", en: "Ignore").text(lang)) { actions.ignore(card) }
            .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
            .disabled(disabled)
    }

    private var more: some View {
        Menu {
            Button { actions.profile(card) } label: {
                Label(CheinCopy(zh: "查看主页", en: "View profile").text(lang), systemImage: "person.crop.circle")
            }
            Button(role: .destructive) { actions.reportBlock(card) } label: {
                Label(CheinCopy(zh: "举报并拉黑", en: "Report and block").text(lang), systemImage: "hand.raised")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum - 10, height: CheinHit.minimum - 10)
                .background(CheinColor.raised, in: Circle())
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Circle())
        }
        .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
        .padding(CheinRadius.xs - 2)
    }
}

// MARK: - deck

/// The deck: the top card follows the finger; past 90 pt or a fast flick it leaves with the finger's speed, otherwise
/// it springs back. Thrown cards keep flying above the deck while the next one moves up.
private struct U3ImRequestsDeck: View {
    @Binding var queue: [U3ImRequestsCard]
    let disabled: Bool
    let actions: U3ImRequestsCardActions

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    /// At accessibility text sizes the card is taller than the screen: no drag, so the page scrolls to the buttons.
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var drag: CGSize = .zero
    @State private var past = false
    @State private var thresholdTick = 0
    @State private var thrown: [U3ImRequestsThrown] = []

    var body: some View {
        ZStack {
            VStack(spacing: CheinRadius.s - 2) {
                Image(systemName: "checkmark")
                    .font(.chein(.largeTitle))
                L06Label(CheinCopy(zh: "都处理完了", en: "All caught up"), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            }
            .foregroundStyle(CheinColor.textSecondary)
            .opacity(queue.isEmpty ? 1 : 0)
            .accessibilityHidden(!queue.isEmpty)

            ForEach(Array(queue.prefix(3).enumerated()), id: \.element.id) { depth, card in
                U3ImRequestsCardView(card: card, depth: depth, disabled: disabled, actions: deckActions)
                    .overlay { if depth > 0 { CheinRadius.continuous(32).fill(Color.black.opacity(Double(depth) * 0.22)).allowsHitTesting(false) } }
                    .scaleEffect(1 - CGFloat(depth) * 0.06, anchor: .bottom)
                    .offset(y: CGFloat(depth) * 13)
                    .offset(depth == 0 ? drag : .zero)
                    .rotationEffect(.degrees(depth == 0 ? tilt(drag.width) : 0))
                    .zIndex(Double(10 - depth))
                    .allowsHitTesting(depth == 0)
                    .gesture(dragGesture(card), including: depth == 0 && !disabled && !typeSize.isAccessibilitySize ? .all : .subviews)
                    .transition(.opacity)
            }

            ForEach(thrown) { item in
                U3ImRequestsCardView(card: item.card, depth: 0, disabled: true, actions: .none)
                    .offset(item.offset)
                    .rotationEffect(.degrees(item.tilt))
                    .opacity(item.opacity)
                    .zIndex(20)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: queue.map(\.id))
        .cheinHaptic(.light, trigger: thresholdTick)
    }

    private func tilt(_ dx: CGFloat) -> Double {
        max(-U3ImRequestsRules.maxTilt, min(U3ImRequestsRules.maxTilt, Double(dx / 150) * U3ImRequestsRules.maxTilt))
    }

    /// Buttons and VoiceOver actions throw the card too, at a standard speed.
    private var deckActions: U3ImRequestsCardActions {
        U3ImRequestsCardActions(
            accept: { throwCard($0, accept: true, speed: nil) },
            ignore: { throwCard($0, accept: false, speed: nil) },
            profile: actions.profile,
            reportBlock: actions.reportBlock
        )
    }

    private func dragGesture(_ card: U3ImRequestsCard) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                drag = CGSize(width: value.translation.width, height: value.translation.height * 0.35)
                let isPast = abs(drag.width) > U3ImRequestsRules.flyDistance
                if isPast != past {
                    past = isPast
                    if isPast { thresholdTick += 1 }
                }
            }
            .onEnded { value in
                past = false
                let dx = value.translation.width
                let vx = value.velocity.width
                let flick = abs(vx) > U3ImRequestsRules.flickSpeed && abs(dx) > 16
                if abs(dx) > U3ImRequestsRules.flyDistance || flick {
                    throwCard(card, accept: (flick ? vx : dx) > 0, speed: abs(vx))
                } else {
                    withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.45, dampingFraction: 0.8)) {
                        drag = .zero
                    }
                }
            }
    }

    private func throwCard(_ card: U3ImRequestsCard, accept: Bool, speed: CGFloat?) {
        let direction: CGFloat = accept ? 1 : -1
        let start = drag
        let item = U3ImRequestsThrown(card: card, offset: start, tilt: tilt(start.width))
        thrown.append(item)
        drag = .zero
        // the owner removes the card from the queue (the deck moves up) and records the decision
        if accept { actions.accept(card) } else { actions.ignore(card) }
        let id = item.id
        if reduceMotion {
            withAnimation(.easeOut(duration: 0.22)) { update(id) { $0.opacity = 0 } }
        } else {
            let distance = max(80, 520 - abs(start.width))
            let pace = max(speed ?? 0, 1400)
            let duration = min(0.42, max(0.16, Double(distance / pace)))
            withAnimation(.easeOut(duration: duration)) {
                update(id) {
                    $0.offset = CGSize(width: direction * 560, height: start.height + 30)
                    $0.tilt = Double(direction) * U3ImRequestsRules.maxTilt
                    $0.opacity = 0.2
                }
            }
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            thrown.removeAll { $0.id == id }
        }
    }

    private func update(_ id: UUID, _ change: (inout U3ImRequestsThrown) -> Void) {
        guard let index = thrown.firstIndex(where: { $0.id == id }) else { return }
        change(&thrown[index])
    }
}

private struct U3ImRequestsThrown: Identifiable {
    let id = UUID()
    let card: U3ImRequestsCard
    var offset: CGSize
    var tilt: Double
    var opacity: Double = 1
}

// MARK: - list (more than five requests)

private struct U3ImRequestsList: View {
    let cards: [U3ImRequestsCard]
    let disabled: Bool
    let actions: U3ImRequestsCardActions

    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 44

    var body: some View {
        LazyVStack(spacing: 0) {
            if cards.isEmpty {
                VStack(spacing: CheinRadius.s - 2) {
                    Image(systemName: "checkmark").font(.chein(.largeTitle))
                    L06Label(CheinCopy(zh: "都处理完了", en: "All caught up"), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                }
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.vertical, CheinSpace.sectionTop * 3)
            }
            ForEach(cards) { card in
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs)) : AnyLayout(HStackLayout(spacing: CheinRadius.xs))
                layout {
                    Menu {
                        Button { actions.profile(card) } label: {
                            Label(CheinCopy(zh: "查看主页", en: "View profile").text(lang), systemImage: "person.crop.circle")
                        }
                        Button(role: .destructive) { actions.reportBlock(card) } label: {
                            Label(CheinCopy(zh: "举报并拉黑", en: "Report and block").text(lang), systemImage: "hand.raised")
                        }
                    } label: {
                        HStack(spacing: CheinRadius.s) {
                            U3ImNewAvatar(letter: card.letter, picture: card.picture, size: size)
                            VStack(alignment: .leading, spacing: 1) {
                                L06Label(card.name, weight: .semibold)
                                if let text = card.text {
                                    L06Label(text, style: .subhead, color: CheinColor.textSecondary, lines: typeSize.isAccessibilitySize ? nil : 2)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .accessibilityHint(Text(CheinCopy(zh: "查看主页或举报", en: "View profile or report").text(lang)))
                    HStack(spacing: CheinRadius.xs) {
                        Button(CheinCopy(zh: "忽略", en: "Ignore").text(lang)) { actions.ignore(card) }
                            .buttonStyle(CheinButtonStyle(.secondary))
                        Button(CheinCopy(zh: "接受", en: "Accept").text(lang)) { actions.accept(card) }
                            .buttonStyle(CheinButtonStyle(.primary))
                    }
                    .disabled(disabled)
                    .frame(minHeight: CheinHit.minimum)
                }
                .padding(.horizontal, CheinSpace.side + 2)
                .padding(.vertical, CheinRadius.xs)
                .transition(.opacity.combined(with: .move(edge: .trailing)))
                .accessibilityElement(children: .contain)
            }
        }
        .padding(.top, CheinRadius.s)
    }
}

// MARK: - previews (one per state)

private struct U3ImRequestsPreview: View {
    let state: String
    var body: some View {
        U3ImRequestsPage(state: state)
            .environmentObject(L06Session(pageID: "im-requests", state: state))
            .preferredColorScheme(.dark)
    }
}

#Preview("私信请求 · normal") { U3ImRequestsPreview(state: "normal") }
#Preview("私信请求 · one") { U3ImRequestsPreview(state: "one") }
#Preview("私信请求 · many") { U3ImRequestsPreview(state: "many") }
#Preview("私信请求 · list") { U3ImRequestsPreview(state: "list") }
#Preview("私信请求 · empty") { U3ImRequestsPreview(state: "empty") }
#Preview("私信请求 · loading") { U3ImRequestsPreview(state: "loading") }
#Preview("私信请求 · error") { U3ImRequestsPreview(state: "error") }
#Preview("私信请求 · offline") { U3ImRequestsPreview(state: "offline") }
#Preview("私信请求 · waiting") { U3ImRequestsPreview(state: "waiting") }
#Preview("私信请求 · declined-silent") { U3ImRequestsPreview(state: "declined-silent") }
