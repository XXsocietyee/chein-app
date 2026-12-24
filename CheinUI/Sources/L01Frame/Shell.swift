import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

enum L01BackSwipe {
    static func accepts(_ movement: CGSize) -> Bool {
        movement.width > abs(movement.height)
    }
}

// proto/proto.js projects the release velocity 200 ms forward in points.
struct L01ShellBody: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l01Account) private var account
    /// QA-349: the app's tab switch from the frame below; a hosted frame hands it to its pages unchanged.
    @Environment(\.cheinRootTab) private var outerRootTab
    @State private var lift: L01ChanLift?
    @State private var backX: CGFloat = 0
    /// QA-349: true while an edge drag is under way; it resets on its own when SwiftUI drops the drag without `onEnded`
    /// (the gesture's mask changed mid-drag, a system alert), so a cancelled drag never leaves the page off screen.
    @GestureState private var edgeDragging = false
    /// A finished swipe is animating the page off; its own delayed pop puts `backX` back.
    @State private var swipeFinishing = false
    @State private var innerNavigation = false
    /// A chat pushed inside a root's own stack (im-list → chat, club → 群聊): the dock steps aside like it does
    /// for shell pushes, so the composer docks to the bottom / keyboard instead of sitting under it (QA-168).
    /// QA-181: held only while a chat is on screen (appear/disappear), never a sticky preference, so popping the
    /// chat brings the dock back.
    @StateObject private var dockHiders = CheinDockHiders()
    /// The screen's bottom safe area (home indicator), read outside the dock's inset and without the keyboard.
    @State private var safeBottom: CGFloat = 0
    @State private var postActions = false

    var body: some View {
        ZStack(alignment: .bottom) {
            ground
            VStack(spacing: 0) {
                if showsInlineTitle {
                    L01Text(L01Copy.title(session.currentID))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: CheinHit.minimum)
                        .background(.ultraThinMaterial)
                }
                screenStack
            }
            if let outcome = session.outcome {
                L01Text(outcome)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .padding(.bottom, hidesDock ? CheinSpace.side : CheinSpace.rowHeight * 2)
                    .allowsHitTesting(false)
                    .accessibilityAddTraits(.isStaticText)
            }
        }
        .task(id: session.outcome?.zh) {
            guard session.outcome != nil,
                  (try? await Task.sleep(for: .seconds(CheinUndo.window / 2))) != nil else { return }
            session.outcome = nil
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !hidesDock { dock }
            else if !chatOnScreen && session.plusVisible && session.stack.isEmpty && session.rootID == "template" { plusButton }
        }
        // Outside the inset: the safe area of the screen itself. The probe ignores the keyboard, so only the home
        // indicator counts (L01DockInset).
        .background {
            Color.clear
                .ignoresSafeArea(.keyboard)
                .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { safeBottom = $0 }
        }
        .disabled(postActions)
        .allowsHitTesting(!postActions)
        .accessibilityHidden(postActions)
        .overlay {
            if session.plusVisible && session.stack.isEmpty && session.rootID == "post-feed" {
                L01PostLauncher(expanded: $postActions)
                    .onDisappear { postActions = false }
            }
        }
        .animation(reduceMotion ? nil : CheinMotion.pop, value: session.rootID == "post-feed" && session.plusVisible)
        .modifier(L01SheetStack(depth: 0, kind: sheetKind) { AnyView(sheetBody($0)) })
        .sheet(isPresented: $session.composePresented) {
            composeSheet
        }
        .overlay { if let undo = session.undo { undoBar(undo) } }
        .environment(\.l01Lift, $lift)
        .accessibilityHidden(lift != nil)
        .overlay {
            if let lift {
                L01ChanLiftLayer(lift: lift) {
                    self.lift = nil
                    session.suppressTap = false
                }
            }
        }
        .coordinateSpace(name: L01ChanSpace.name)
        .onChange(of: session.statusOpen) { _, open in
            if !open { session.suppressTap = false }
        }
        .onChange(of: session.menu?.id) { _, active in
            if active == nil { session.suppressTap = false }
        }
        .animation(CheinMotion.pop, value: session.dockCollapsed)
        .animation(CheinMotion.glass, value: session.menuExpanded)
        .animation(CheinMotion.sheet, value: session.outcome?.zh)
        .animation(CheinMotion.pop, value: session.statusOpen)
        .animation(CheinMotion.sheet, value: session.undo?.id)
        .animation(CheinMotion.push, value: session.currentID)
        .animation(CheinMotion.push, value: session.cardOrigin)
        .transaction { transaction in
            if reduceMotion {
                transaction.animation = nil
                transaction.disablesAnimations = true
            }
        }
        .cheinHaptic(.rigid, trigger: session.shareStops)
        .task(id: session.shareEnds) { @MainActor in
            guard let ends = session.shareEnds else { return }
            try? await Task.sleep(for: .seconds(max(0, ends.timeIntervalSinceNow)))
            guard !Task.isCancelled, session.shareEnds == ends else { return }
            session.stopSharing(CheinCopy(zh: "已共享满 1 小时，自动结束", en: "Sharing ended after 1 hour"))
        }
        .onChange(of: session.sheet?.id) { _, new in
            if new == nil { session.coveredSheets.removeAll() }
        }
        // Decision 5: an account that ends anywhere (other device, deleted) signs the frame out like 退出登录; an
        // expired sign-in whose pages the app holds keeps them (`L01FrameData.l01HoldsExpiredPages`).
        .onChange(of: account) { old, new in
            session.accountChanged(from: old, to: new, pagesHeld: L01Live.provider?.l01HoldsExpiredPages ?? false)
        }
    }

    private var chatOnScreen: Bool { dockHiders.hidesDock }

    /// A pushed page never shows the bar (`L01Session.hidesDock`, R2 named exception 12-24).
    /// QA-349: a hosted frame (a frame page inside a lane's stack) never shows a dock of its own.
    private var hidesDock: Bool { session.hosted || session.hidesDock || chatOnScreen }

    /// QA-349: the page under the top one. A hosted frame's first page has none: it leaves the page around it, and
    /// the root under it (a second Home) is never shown.
    private var showsUnderPage: Bool {
        guard !session.stack.isEmpty else { return false }
        return !(session.hosted && session.stack.count == 1 && !session.hostsRoot)
    }

    /// QA-349: a hosted frame has no edge swipe of its own: the stack around it owns the swipe (one swipe, one pop).
    private var edgeSwipeOff: Bool { session.hosted || session.stack.isEmpty || innerNavigation }

    /// Leaves the pushed page, in the cases where the edge swipe would.
    private func voiceOverBack() {
        guard !edgeSwipeOff else { return }
        session.back()
    }

    private var underID: String {
        if session.stack.count >= 2 { return session.stack[session.stack.count - 2] }
        return session.rootID
    }

    private var screenStack: some View {
        GeometryReader { geo in
            let travel = min(1, max(0, backX) / max(geo.size.width, 1))
            ZStack {
                if showsUnderPage {
                    page(underID)
                        .scaleEffect(session.cardOrigin ? 0.94 + 0.06 * travel : 1)
                        .offset(x: session.cardOrigin ? 0 : -geo.size.width * 0.3 * (1 - travel))
                        .overlay { CheinColor.settingsGround.opacity(0.2 * (1 - travel)).ignoresSafeArea() }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        // U10d: the parallax page under the pushed one never sets the window's scheme.
                        .cheinRoleCovered()
                        // QA-227: nor does its stack count as the one showing the app's top banner.
                        .cheinCoveredForTopBanner()
                }
                // A pushed page is opaque (prototype `.page` has its own ground); without it the page
                // underneath, parked 30 % to the left, showed through the pushed page.
                page(session.currentID)
                    .onPreferenceChange(CheinInnerNavigation.self) { active in
                        innerNavigation = active
                        if active { backX = 0 }
                    }
                    .environment(\.cheinDockHiders, dockHiders)
                    .environment(\.cheinPosts, session.posts)
                    .environment(\.cheinRootTab, session.hosted ? (outerRootTab ?? ownRootTab) : ownRootTab)
                    .background { if !session.stack.isEmpty { ground } }
                    // VoiceOver's two-finger back: these pages are not system pushes, so the frame answers it.
                    .accessibilityElement(children: .contain)
                    .accessibilityAction(.escape) { voiceOverBack() }
                    .offset(x: backX)
                    .transition(session.cardOrigin ? .scale : .move(edge: .trailing))
            }
            // Edge swipe-back runs alongside the page's own controls. The old 44 pt hit strip over
            // the leading edge swallowed every tap on the back buttons that sit there.
            .simultaneousGesture(edgeSwipe(width: geo.size.width), including: edgeSwipeOff ? .subviews : .all)
            .simultaneousGesture(TapGesture().onEnded { session.menuExpanded = false }, including: session.menuExpanded ? .all : .subviews)
            .onChange(of: edgeDragging) { _, dragging in
                guard !dragging else { return }
                // `onEnded` of the same drag runs in this turn when the drag really ended; only a dropped drag is left.
                DispatchQueue.main.async {
                    guard !swipeFinishing, backX != 0 else { return }
                    withAnimation(CheinMotion.swipeBackCancel) { backX = 0 }
                }
            }
        }
    }

    private var ownRootTab: @MainActor @Sendable (String, String?, CheinCopy?) -> Void {
        { [weak target = session, origin = session.currentID] id, state, message in
            guard let target, target.currentID == origin else { return }
            target.switchRoot(id, state, message)
        }
    }

    private func page(_ id: String) -> some View {
        L01Screen(id: id, state: session.state(for: id))
            .id(id + session.state(for: id))
    }

    private func edgeSwipe(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: CheinSpace.side)
            .updating($edgeDragging) { _, dragging, _ in dragging = true }
            .onChanged { value in
                // Only drags that start at the screen edge, and only over a pushed page.
                guard !session.stack.isEmpty, value.startLocation.x < CheinSpace.side + CheinRadius.xs else { return }
                backX = L01BackSwipe.accepts(value.translation) ? value.translation.width : 0
            }
            .onEnded { value in
                guard !session.stack.isEmpty, value.startLocation.x < CheinSpace.side + CheinRadius.xs else { return }
                // Finish or cancel by projected position (position + velocity × 0.2 s), per the motion rules.
                let projected = backX + value.velocity.width * 0.2
                if L01BackSwipe.accepts(value.translation), projected > width * 0.5 {
                    let origin = session.stack
                    swipeFinishing = true
                    withAnimation(CheinMotion.swipeBackFinish) { backX = width }
                    DispatchQueue.main.asyncAfter(deadline: .now() + L01Time.sheetTravel) {
                        if !innerNavigation && session.stack == origin { session.back() }
                        backX = 0
                        swipeFinishing = false
                    }
                } else {
                    withAnimation(CheinMotion.swipeBackCancel) { backX = 0 }
                }
            }
    }

    private var showsInlineTitle: Bool {
        session.contentScrolled && session.stack.isEmpty && session.rootID != "home" && !session.rootID.hasPrefix("onb-")
    }

    @ViewBuilder
    private var ground: some View {
        let id = session.currentID
        if id == "privacy-nearby" || id == "safety-share" || (id == "roam" && session.roamTab == 1) {
            CheinColor.settingsGround.ignoresSafeArea()
        } else if id == "me" || id == "post-feed" {
            ZStack {
                CheinColor.ground
                CheinColor.accent.opacity(0.22)
            }
            .ignoresSafeArea()
        } else if id == "clubs" {
            ZStack {
                CheinColor.ground
                CheinColor.success.opacity(0.2)
            }
            .ignoresSafeArea()
        } else if id == "roam" || id.hasPrefix("onb-") || id == "impact-memory" {
            ZStack {
                CheinColor.ground
                CheinColor.accent.opacity(0.18)
            }
            .ignoresSafeArea()
        } else {
            CheinColor.ground.ignoresSafeArea()
        }
    }

    private var dock: some View {
        // `.miniplayer` bottom 72 = dock 62 + 10.
        VStack(spacing: 10) {
            if session.showsMiniPlayer && !session.dockCollapsed { miniPlayer }
            HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                if session.dockCollapsed {
                    collapsedTab
                    if session.showsMiniPlayer { miniPlayer }
                } else if session.menuExpanded {
                    collapsedTab
                } else {
                    L01Dock(
                        selection: ["home", "roam", "clubs", "post-feed"].contains(session.rootID) ? session.tab : nil,
                        select: { session.select(tab: $0) }
                    )
                }
                if session.menuExpanded && !session.dockCollapsed {
                    menuButtons
                } else {
                    avatar
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, L01DockInset.barBottom(safeBottom: safeBottom))
    }

    private func resumeGame() {
        session.setState("play-session", "leg")
        session.open("play-session")
    }

    private var miniPlayer: some View {
        ZStack(alignment: .trailing) {
            Button { resumeGame() } label: {
                // The gradient sizes to the text (background, not a ZStack layer): a bare gradient in a
                // ZStack takes every point of height it is offered and the pill filled the screen.
                VStack(alignment: .leading, spacing: 0) {
                        if !session.dockCollapsed {
                            Text(L01Fixtures.continueChapter.text(lang))
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(CheinColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Text(L01Fixtures.continueTitle.text(lang))
                            .font(.chein(.subhead, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if !session.dockCollapsed {
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(CheinColor.secondaryFill)
                                    Capsule().fill(CheinColor.accent).frame(width: geo.size.width * 0.42)
                                }
                            }
                            // `.mp-prog`: 84 × 3, 22 % white track, #0A84FF fill, 4 pt under the title.
                            .frame(width: 84, height: 3)
                            .padding(.top, 4)
                        }
                }
                .padding(.leading, CheinSpace.side)
                .padding(.trailing, CheinSpace.rowHeight)
                .shadow(color: CheinColor.ground.opacity(0.6), radius: 4, y: 1)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta + 4, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .background(alignment: .trailing) {
                    // `.mp-art`: the cover on the right 72 %, masked to the left (#000 30 % → .55 at 60 % → clear).
                    GeometryReader { geo in
                        CheinPicture("fe-night.jpg")
                            .frame(width: geo.size.width * 0.72, height: geo.size.height)
                            .mask(
                                LinearGradient(
                                    stops: [
                                        .init(color: CheinColor.ground, location: 0),
                                        .init(color: CheinColor.ground, location: 0.3),
                                        .init(color: CheinColor.ground.opacity(0.55), location: 0.6),
                                        .init(color: Color.clear, location: 1)
                                    ],
                                    startPoint: .trailing,
                                    endPoint: .leading
                                )
                            )
                            .opacity(0.95)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .accessibilityHidden(true)
                }
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5))
            }
            .buttonStyle(L01PressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "继续上次的游戏：外滩夜行计划 第 3 章", en: "Continue your last game: Bund Night Walk Plan, Chapter 3").text(lang)))
            // Prototype: a white disc with a black glyph; ▶ sits ~8 % toward its light side (capsule rule).
            Button {
                session.playing.toggle()
                if session.playing {
                    resumeGame()
                } else {
                    session.toast(CheinCopy(zh: "已暂停计时", en: "Timer paused"))
                }
            } label: {
                Image(systemName: session.playing ? "pause.fill" : "play.fill")
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .offset(x: session.playing ? 0 : CheinRadius.xs / 4)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Circle())
            }
            .buttonStyle(L01PressStyle(scale: 0.9))
            .accessibilityLabel(Text((session.playing ? CheinCopy(zh: "暂停", en: "Pause") : CheinCopy(zh: "继续", en: "Continue")).text(lang)))
            .cheinHaptic(.medium, trigger: session.playing)
            .padding(.trailing, CheinSpace.cardGap / 2)
        }
    }

    private var collapsedTab: some View {
        Button {
            // Folded by scrolling: the tap opens the bar. Beside the open avatar menu it is 首页.
            if session.dockCollapsed { session.dockCollapsed = false } else { session.select(tab: .home) }
        } label: {
            Image(systemName: icon(for: session.rootID))
                .font(.chein(.title3))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(.ultraThinMaterial, in: Circle())
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text(L01Copy.title(session.menuExpanded ? "home" : session.rootID).text(lang)))
    }

    private var menuButtons: some View {
        HStack(spacing: 0) {
            menuLink("channel", CheinCopy(zh: "频道", en: "Channels"), "bubble.left.and.bubble.right")
            menuLink("publish", CheinCopy(zh: "发布", en: "Publish"), "paperplane")
            avatar
        }
        .background(.ultraThinMaterial, in: Capsule())
    }

    private func menuLink(_ id: String, _ title: CheinCopy, _ symbol: String) -> some View {
        let selected = session.rootID == (id == "publish" ? "template" : id)
        return Button {
            let stay = session.menuExpanded
            session.open(id)
            session.menuExpanded = stay
        } label: {
            VStack(spacing: 0) {
                Image(systemName: symbol)
                    .font(.chein(.caption, weight: .semibold))
                Text(title.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .foregroundStyle(selected ? CheinColor.accent : CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta + 2)
            .background(CheinColor.ground.opacity(selected ? 0.55 : 0), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(L01PressStyle())
        #if os(iOS)
        .accessibilityShowsLargeContentViewer()
        #endif
        .accessibilityLabel(Text(title.text(lang)))
        .accessibilityIdentifier(id == "channel" ? "dock.channel" : "dock.publish")
    }

    private var avatar: some View {
        Group {
            if L01Presence.offered {
                L01Hold(hold: L01Time.statusHold, action: { session.statusOpen = true }) { avatarButton }
            } else {
                avatarButton
            }
        }
        .overlay(alignment: .topTrailing) {
            if session.statusOpen && L01Presence.offered {
                statusMenu
                    .offset(y: -CheinSpace.rowHeight * 4)
                    .transition(.scale)
            }
        }
    }

    private var avatarButton: some View {
        Button {
            session.consumeTap { session.tapAvatar() }
        } label: {
            ZStack(alignment: .bottomTrailing) {
                // `#tab-avatar img`: assets/avatar.jpg, 40 pt, 2 pt white-22 % ring.
                L01CurrentAvatar(size: 40)
                    .overlay(Circle().stroke(CheinColor.textPrimary.opacity(0.22), lineWidth: 2))
                    // The dock's right capsule matches the left (owner 12-12): same glass, same height.
                    .frame(width: CheinSpace.cta + 10, height: CheinSpace.cta + 10)  // `.capsule` height 62
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(CheinColor.textPrimary.opacity(0.12), lineWidth: 0.5))
                if account != .signedOut && L01Presence.offered {
                    Circle()
                        .fill(presenceColor)
                        .frame(width: CheinRadius.s, height: CheinRadius.s)
                        .overlay(Circle().stroke(CheinColor.ground, lineWidth: 1.5))
                        // Sits on the avatar's lower-right edge, inside the glass circle.
                        .offset(x: -CheinRadius.s, y: -CheinRadius.s)
                }
            }
        }
        .buttonStyle(L01PressStyle(scale: 0.9))
        .accessibilityLabel(Text(CheinCopy(zh: "我的", en: "Profile").text(lang)))
        .accessibilityIdentifier("dock.avatar")
    }

    private var presenceColor: Color {
        switch session.presence {
        case .online: CheinColor.success
        case .idle: CheinColor.warning
        case .dnd: CheinColor.textSecondary
        case .invisible: CheinColor.textTertiary
        }
    }

    private var statusMenu: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(L01Presence.allCases) { item in
                Button {
                    session.presence = item
                    session.statusOpen = false
                    session.toast(CheinCopy(zh: "状态：\(item.title.zh)", en: "Status: \(item.title.en)"))
                } label: {
                    HStack {
                        Circle().fill(color(item)).frame(width: CheinRadius.s, height: CheinRadius.s)
                        Text(item.title.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: CheinSpace.side)
                        if session.presence == item {
                            Image(systemName: "checkmark")
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                    }
                    .frame(minHeight: CheinHit.minimum)
                    .padding(.horizontal, CheinSpace.side)
                }
                .buttonStyle(L01PressStyle())
            }
            Button {
                session.statusOpen = false
                session.menuExpanded = false
                session.open("me")
            } label: {
                Text(CheinCopy(zh: "查看我的主页", en: "View my profile").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
            }
            .buttonStyle(L01PressStyle())
        }
        .frame(width: CheinSpace.rowHeight * 4)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func color(_ item: L01Presence) -> Color {
        switch item {
        case .online: CheinColor.success
        case .idle: CheinColor.warning
        case .dnd: CheinColor.textSecondary
        case .invisible: CheinColor.textTertiary
        }
    }

    private var plusButton: some View {
        HStack {
            Spacer()
            Button {
                session.menu = session.publishMenu()
            } label: {
                Image(systemName: "plus")
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Circle())
            }
            .buttonStyle(L01PressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "发布模板", en: "Publish").text(lang)))
            .cheinMenuSource()
            .padding([.horizontal, .top], CheinSpace.side)
            .padding(.bottom, L01DockInset.plusBottom(safeBottom: safeBottom))
        }
    }

    private func icon(for id: String) -> String {
        switch id {
        case "home": "house.fill"
        case "roam": "safari"
        case "clubs": "person.2.fill"
        case "post-feed": "text.bubble"
        default: "house.fill"
        }
    }

    private func undoBar(_ undo: L01Undo) -> some View {
        VStack {
            Spacer()
            HStack(spacing: CheinSpace.side) {
                L01Text(undo.message)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer(minLength: CheinSpace.side)
                Button {
                    session.performUndo()
                } label: {
                    Text(CheinCopy(zh: "撤销", en: "Undo").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .padding(.horizontal, CheinSpace.side)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L01PressStyle())
            }
            .padding(CheinSpace.side)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.rowHeight * 2)
        }
        .transition(.move(edge: .bottom))
    }

    /// invite / userBg hold long content or a form: D. The rest are short cards: C.
    private func sheetKind(_ sheet: L01Sheet) -> CheinPresentationKind {
        switch sheet {
        case .invite, .userBg: .tall
        default: .medium
        }
    }

    @ViewBuilder
    private var composeSheet: some View {
        let state = session.state(for: "post-compose")
        if let view = CheinRoute.view("post-compose", state: state, params: session.composeParams) {
            view
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        } else {
            L01LinkedPage(id: "post-compose")
                .presentationDetents([.large])
        }
    }

    @ViewBuilder
    private func sheetBody(_ sheet: L01Sheet) -> some View {
        if case .account(let key) = sheet {
            ScrollView {
                AccountSheet(trigger: key)
                    .padding(.horizontal, 18)
                    .padding(.top, CheinSpace.sectionTop)
            }
            .scrollBounceBehavior(.basedOnSize)
        } else {
            standardSheetBody(sheet)
        }
    }

    private func standardSheetBody(_ sheet: L01Sheet) -> some View {
        L01SheetScroll(fits: sheet == .share) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    // Close on the leading side for every sheet height, as the kit's sheets have it (batch 29).
                    CheinRoundButton(systemName: "xmark", label: CheinCopy(zh: "关闭", en: "Close").text(lang)) { session.dismissSheet() }
                    Spacer()
                }
                switch sheet {
                case .qr: qrSheet
                case .share: shareSheet
                case .impactCard: ImpactCardSheet()
                case .account: EmptyView()
                case .playerCode: playerCodeSheet
                case .shareProfile: shareProfileSheet
                case .server: ServerInfoSheet()
                case .invite: InviteSheet()
                case .userBg: userBgSheet
                case .collab: collabSheet
                }
            }
            .padding(CheinSpace.side)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var qrSheet: some View {
        VStack(spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "我的城瘾码", en: "My Chein code"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Image(systemName: "qrcode")
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
                .accessibilityLabel(Text(CheinCopy(zh: "城瘾二维码", en: "Chein QR code").text(lang)))
            L01Text(CheinCopy(zh: "让朋友扫一扫，加你为好友", en: "Let a friend scan to add you"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
            L01Button(title: CheinCopy(zh: "保存图片", en: "Save image"), haptic: .success) {
                session.toast(CheinData.samplesAllowed ? CheinCopy(zh: "已保存到相册", en: "Saved to Photos") : CheinCopy(zh: "暂时不能保存图片", en: "The image can't be saved right now"))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var shareSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "分享", en: "Share"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            let items: [(CheinCopy, String)] = [
                (CheinCopy(zh: "微信好友", en: "WeChat friends"), "bubble.left"),
                (CheinCopy(zh: "朋友圈", en: "Moments"), "sparkles"),
                (CheinCopy(zh: "复制链接", en: "Copy link"), "link"),
                (CheinCopy(zh: "生成海报", en: "Create poster"), "photo"),
                (CheinCopy(zh: "保存图片", en: "Save image"), "square.and.arrow.down")
            ]
            if !CheinData.samplesAllowed {
                // Release and live sessions: the system share sheet and a real copy; the toast-only targets stay in previews.
                // A post shares its own name and link (`pages/square/detail/index?id=`); otherwise the app.
                let name = session.shareTarget?.name ?? CheinCopy(zh: "城瘾", en: "Chein").text(lang)
                let text = session.shareTarget?.text ?? name
                let link = session.shareTarget.map { $0.link } ?? CheinShareLink.link()
                CheinShareTargets(title: name, text: text, link: link) {
                    session.sheet = nil
                    session.toast(CheinShareTargets.copied)
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        ForEach(items.indices, id: \.self) { i in
                            Button {
                                session.shareOutcome(i)
                            } label: {
                                VStack(spacing: CheinSpace.cardGap) {
                                    Image(systemName: items[i].1)
                                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                                    Text(items[i].0.text(lang))
                                        .font(.chein(.caption))
                                        .foregroundStyle(CheinColor.textSecondary)
                                        .multilineTextAlignment(.center)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(width: CheinSpace.rowHeight)
                            }
                            .buttonStyle(L01PressStyle())
                        }
                    }
                }
            }
        }
    }

    private var playerCodeSheet: some View {
        VStack(spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "我的玩家码", en: "My player code"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Image(systemName: "qrcode")
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
                .accessibilityLabel(Text(CheinCopy(zh: "玩家二维码", en: "Player QR code").text(lang)))
            Text(L01Fixtures.playerCode)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(CheinCopy(zh: "好友扫码或输入玩家码注册，你们各得 200 积分。已邀请 3 人。", en: "Friends who sign up by scanning your code or entering your player code each get 200 points. 3 invited."))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
            HStack(spacing: CheinSpace.cardGap) {
                L01Button(title: CheinCopy(zh: "复制玩家码", en: "Copy player code"), kind: .secondary, haptic: .success) {
                    session.toast(CheinData.samplesAllowed ? CheinCopy(zh: "玩家码已复制", en: "Player code copied") : CheinCopy(zh: "暂时不能复制玩家码", en: "The player code can't be copied right now"))
                }
                L01Button(title: CheinCopy(zh: "发给好友", en: "Send to friends")) {
                    session.presentShare()
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var shareProfileSheet: some View {
        VStack(spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "分享我的主页", en: "Share my profile"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01Text(L01Fixtures.meName).font(.chein(.title3, weight: .bold))
                L01Text(CheinCopy(zh: "Lv.6 城市探索者 · 上海", en: "Lv.6 City Explorer · Shanghai"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                HStack(spacing: CheinSpace.side) {
                    stat("18", CheinCopy(zh: "印章", en: "Stamps"))
                    stat("12.9%", CheinCopy(zh: "城市点亮", en: "City lit"))
                    stat("42.6", CheinCopy(zh: "公里", en: "km"))
                }
                L01Text(CheinCopy(zh: "CHEIN-7Q4K · 城瘾 CHEIN", en: "CHEIN-7Q4K · CHEIN"))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "主页分享卡片", en: "Profile share card").text(lang)))
            HStack(spacing: CheinSpace.cardGap) {
                L01Button(title: CheinCopy(zh: "保存图片", en: "Save image"), kind: .secondary, haptic: .success) {
                    session.toast(CheinData.samplesAllowed ? CheinCopy(zh: "已保存到相册", en: "Saved to Photos") : CheinCopy(zh: "暂时不能保存图片", en: "The image can't be saved right now"))
                }
                L01Button(title: CheinCopy(zh: "分享", en: "Share")) { session.presentShare() }
            }
        }
    }

    /// zz-bg.js 主页背景 — the same sheet 主页 opens (presets, upload, reset; applies to 主页 + 帖文).
    private var userBgSheet: some View {
        let shown = Binding<Bool>(get: { true }, set: { isShown in if !isShown { session.dismissSheet() } })
        return L01BUserBgSheet(shown: shown, showsClose: false)
    }

    private var collabSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "合作邀请", en: "Collaboration invite"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(CheinCopy(zh: "待确认", en: "Pending")).font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
            L01Text(CheinCopy(zh: "来自 外滩夜行俱乐部", en: "From Bund Night Walk Club")).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            Button { session.open("topic-detail") } label: {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L01Text(CheinCopy(zh: "12月20日 起", en: "From Dec 20")).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                    L01Text(CheinCopy(zh: "外滩夜行", en: "Bund Night Walk")).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                }
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2, alignment: .bottomLeading)
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L01PressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "查看主题 外滩夜行", en: "View theme Bund Night Walk").text(lang)))
            L01Text(CheinCopy(zh: "想邀请你作为第 3 站的 NPC，一起把这条线跑起来。", en: "I'd like you to be the NPC for stop 3 so we can get this route running together."))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
            HStack(spacing: CheinSpace.cardGap) {
                L01Button(title: CheinCopy(zh: "拒绝", en: "Decline"), kind: .secondary) {
                    session.toast(CheinCopy(zh: "已拒绝邀请", en: "Invite declined"))
                    session.dismissSheet()
                }
                L01Button(title: CheinCopy(zh: "接受合作", en: "Accept collaboration")) {
                    session.toast(CheinCopy(zh: "已接受合作，主办方会收到通知", en: "Collaboration accepted. The host will be notified"))
                    session.dismissSheet()
                }
            }
        }
    }

    private func stat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            L01Text(label).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ServerInfoSheet: View {
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    private var server: L01Fixtures.Server? { session.server(id: session.channelServer) }

    var body: some View {
        if let server {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                hero(server)
                L01Text(server.name).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                L01Text(server.blurb).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary)
                HStack(spacing: CheinSpace.side) {
                    L01Text(server.id == "c1" ? CheinCopy(zh: "4 在线", en: "4 online") : CheinCopy(zh: "\(server.online) 在线", en: "\(server.online) online")).font(.chein(.footnote)).foregroundStyle(CheinColor.success)
                    L01Text(server.id == "c1" ? CheinCopy(zh: "6 位成员", en: "6 members") : CheinCopy(zh: "\(server.members) 位成员", en: "\(server.members) \(server.members == 1 ? "member" : "members")")).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
                if server.hasClub {
                    L01Button(title: CheinCopy(zh: "查看俱乐部主页", en: "View club page")) { session.open("club-detail") }
                }
                HStack(spacing: CheinSpace.cardGap) {
                    quick(CheinCopy(zh: "邀请", en: "Invite")) { session.presentSheet(.invite) }
                    quick(CheinCopy(zh: "通知", en: "Notifications")) { notifyMenu() }
                        .cheinMenuSource()
                    quick(CheinCopy(zh: "设置", en: "Settings")) { session.open("channel-info", params: ["id": server.id]) }
                }
                group([
                    row(CheinCopy(zh: "标记为已读", en: "Mark as read")) { session.markServerRead(server.id) },
                    row(CheinCopy(zh: "活动与日历", en: "Events and calendar"), value: server.id == "c1" ? CheinCopy(zh: "4 个", en: "4") : CheinCopy(zh: "\(server.events) 个", en: "\(server.events)")) { session.open("dc-events", params: ["id": server.id]) },
                    row(CheinCopy(zh: "频道和身份组", en: "Channels and roles")) { session.open("dc-roles") },
                    row(CheinCopy(zh: "编辑服务器个人资料", en: "Edit server profile")) { session.open("dc-server-profile") },
                    channelToggle()
                ])
                group([
                    row(CheinCopy(zh: "创建频道", en: "Create channel")) { session.open("dc-channel-create") },
                    row(CheinCopy(zh: "创建分类", en: "Create category")) { session.open("dc-category-create") },
                    row(CheinCopy(zh: "创建活动", en: "Create event")) { session.open("dc-event-create") }
                ])
                Button {
                    session.dismissSheet()
                    session.askConfirm(L01Ask(
                        title: server.id == "c1" ? CheinCopy(zh: "离开「外滩夜行俱乐部」？", en: "Leave “ Bund Night Walk Club”?") : CheinCopy(zh: "离开「\(server.name.zh)」？", en: "Leave “\(server.name.en)”?"),
                        message: CheinCopy(zh: "离开后不会再收到这个服务器的消息，可以随时通过邀请重新加入。", en: "You’ll stop receiving messages from this server and can rejoin anytime with an invite."),
                        confirm: CheinCopy(zh: "离开", en: "Leave"),
                        destructive: true,
                        action: { session.leaveServer(server.id) }
                    ))
                } label: {
                    L01Text(CheinCopy(zh: "离开服务器", en: "Leave server"))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.destructive)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                }
                .buttonStyle(L01PressStyle())
            }
        }
    }

    /// `.dcx-sh .hero` (120 pt banner, 22 pt radius, 45 % bottom wash) with the 64 pt `.logo` tile overlapping it by 28 pt
    /// (4 pt sheet-coloured border); a server without an icon photo keeps its letter.
    private func hero(_ server: L01Fixtures.Server) -> some View {
        let radius: CGFloat = 22
        return VStack(alignment: .leading, spacing: 0) {
            ZStack {
                CheinPicture(L01Pictures.cServerBanner(server.id))
                LinearGradient(colors: [Color.clear, CheinColor.settingsGround.opacity(0.45)], startPoint: .top, endPoint: .bottom)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 120)
            .background(CheinColor.surface)
            .clipShape(CheinRadius.continuous(radius))
            ZStack {
                if let icon = L01Pictures.cServerIcon(server.id) {
                    CheinPicture(icon)
                } else {
                    CheinColor.accent
                    Text(verbatim: server.mark)
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
            }
            .frame(width: 64, height: 64)
            .clipShape(CheinRadius.continuous(radius))
            .overlay(CheinRadius.continuous(radius).stroke(CheinColor.surface, lineWidth: 4))
            .padding(.leading, 14)
            .padding(.top, -28)
        }
        .accessibilityHidden(true)
    }

    private func notifyMenu() {
        session.menu = L01Menu(
            title: CheinCopy(zh: "通知设置", en: "Notification settings"),
            items: [
                L01MenuItem(title: CheinCopy(zh: "所有消息", en: "All messages")) { session.toast(CheinCopy(zh: "已设为所有消息", en: "Set to all messages")) },
                L01MenuItem(title: CheinCopy(zh: "仅 @提及", en: "@mentions only")) { session.toast(CheinCopy(zh: "已设为仅 @提及", en: "Set to @mentions only")) },
                L01MenuItem(title: CheinCopy(zh: "无", en: "None")) { session.toast(CheinCopy(zh: "已关闭通知", en: "Notifications turned off")) }
            ]
        )
    }

    private func channelToggle() -> AnyView {
        AnyView(Button(action: toggleChannels) {
            HStack(spacing: CheinSpace.side) {
                L01Text(CheinCopy(zh: "显示所有频道", en: "Show all channels"))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer(minLength: CheinSpace.side)
                Capsule()
                    .fill(session.showAllChannels ? CheinPaper.switchOn : CheinColor.secondaryFill)
                    .frame(width: CheinSpace.rowHeight, height: CheinRadius.l)
                    .overlay(alignment: session.showAllChannels ? .trailing : .leading) {
                        Circle()
                            .fill(CheinColor.primaryFill)
                            .padding(CheinRadius.xs)
                    }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(L01PressStyle())
        .accessibilityValue(Text(session.showAllChannels
            ? CheinCopy(zh: "已显示所有频道", en: "Showing all channels").text(lang)
            : CheinCopy(zh: "已关闭显示所有频道", en: "Off Show all channels").text(lang))))
    }

    private func toggleChannels() {
        session.showAllChannels.toggle()
        if session.showAllChannels {
            session.toast(CheinCopy(zh: "已显示所有频道", en: "Showing all channels"))
        } else {
            session.toast(CheinCopy(zh: "已关闭显示所有频道", en: "Off Show all channels"))
        }
    }

    private func quick(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L01PressStyle())
    }

    private func group(_ rows: [AnyView]) -> some View {
        VStack(spacing: 0) { ForEach(rows.indices, id: \.self) { rows[$0] } }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func row(_ title: CheinCopy, value: CheinCopy? = nil, action: @escaping () -> Void) -> AnyView {
        AnyView(Button(action: action) {
            HStack {
                L01Text(title).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                Spacer(minLength: CheinSpace.side)
                if let value { L01Text(value).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary) }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(L01PressStyle()))
    }
}

struct InviteSheet: View {
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    private var serverName: CheinCopy {
        session.server(id: session.channelServer)?.name ?? CheinCopy(zh: "频道", en: "Channels")
    }

    private var people: [L01Fixtures.Contact] {
        let query = session.inviteQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return L01Fixtures.invitees }
        return L01Fixtures.invitees.filter {
            [$0.name.zh, $0.name.en].joined(separator: " ").localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "邀请好友加入 外滩夜行俱乐部", en: "Invite friends to join Bund Night Walk Club"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            CheinField(CheinCopy(zh: "搜索好友", en: "Search friends").text(lang), text: $session.inviteQuery)
            ForEach(people) { person in
                HStack(spacing: CheinSpace.side) {
                    Text(person.glyph)
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Circle())
                    L01Text(person.name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    Spacer(minLength: CheinSpace.side)
                    Button {
                        session.toast(CheinData.samplesAllowed ? CheinCopy(zh: "已发送邀请", en: "Invite sent") : CheinCopy(zh: "暂时不能发送邀请", en: "Invites can't be sent right now"))
                    } label: {
                        Text(CheinCopy(zh: "邀请", en: "Invite").text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .padding(.horizontal, CheinSpace.side)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(L01PressStyle())
                }
                .frame(minHeight: CheinSpace.rowHeight)
            }
            Button {
                session.toast(CheinData.samplesAllowed ? CheinCopy(zh: "链接已复制", en: "Link copied") : CheinCopy(zh: "暂无邀请链接", en: "No invite link yet"))
            } label: {
                HStack {
                    L01Text(CheinCopy(zh: "chein.cn/i/\(session.channelServer)x7Kz", en: "chein.cn/i/\(session.channelServer)x7Kz"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    Spacer(minLength: CheinSpace.side)
                    L01Text(CheinCopy(zh: "复制", en: "Copy"))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            }
            .buttonStyle(L01PressStyle())
            HStack(spacing: CheinSpace.cardGap) {
                L01Text(CheinCopy(zh: "邀请链接 7 天后失效 ·", en: "Invite link expires in 7 days ·"))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                Button {
                    session.toast(CheinCopy(zh: "已设为永不过期", en: "Set to never expire"))
                } label: {
                    Text(CheinCopy(zh: "设为永久", en: "Make permanent").text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L01PressStyle())
            }
        }
    }
}

// proto.js uses the dock button in place of the earlier in-feed FAB.
private struct L01PostLauncher: View {
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.dynamicTypeSize) private var size
    @Binding var expanded: Bool
    @State private var activations = 0
    @AccessibilityFocusState private var focused: Int?

    private var diameter: CGFloat { CheinSpace.postLauncher }
    private var step: CGFloat { size.isAccessibilitySize ? CheinSpace.postShortcutAX : CheinSpace.postShortcut }
    private var label: String { CheinCopy(zh: "发帖", en: "Post").text(lang) }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.clear.allowsHitTesting(false)
            if expanded {
                Rectangle()
                    .fill(opaque ? AnyShapeStyle(CheinColor.ground) : AnyShapeStyle(.ultraThinMaterial))
                    .overlay(CheinColor.ground.opacity(0.35))
                    .onTapGesture { toggle(false) }
                    .accessibilityHidden(true)
            }
            ZStack(alignment: .trailing) {
                if expanded {
                    let actions = session.fabMenu().items
                    ForEach(actions.indices, id: \.self) { index in
                        shortcut(actions[index], index: index)
                    }
                    Button { toggle(false) } label: {
                        Image(systemName: "xmark")
                            .font(.chein(.body, weight: .semibold))
                            .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                            .background(CheinColor.textPrimary.opacity(0.2), in: Circle())
                    }
                    .buttonStyle(L01PressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                    .accessibilityAction(.escape) { toggle(false) }
                    .padding(.trailing, (diameter - CheinSpace.cta) / 2)
                } else {
                    trigger
                }
            }
            .frame(minHeight: diameter)
            .padding(.trailing, CheinSpace.postLauncherSide)
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .foregroundStyle(CheinColor.textPrimary)
        .ignoresSafeArea(.container)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(expanded ? .isModal : [])
        .onChange(of: expanded) { _, open in focused = open ? 0 : -1 }
        .cheinHaptic(.medium, trigger: activations)
    }

    private var trigger: some View {
        Button {
            if !expanded { session.open("post-compose") }
        } label: {
            Image(systemName: "plus")
                .font(.chein(.title3, weight: .bold))
                .frame(width: diameter, height: diameter)
                .background(opaque ? AnyShapeStyle(CheinColor.surface) : AnyShapeStyle(.ultraThinMaterial), in: CheinRadius.continuous(CheinRadius.l))
                .overlay(CheinRadius.continuous(CheinRadius.l).strokeBorder(CheinColor.textPrimary.opacity(0.2), lineWidth: 0.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(L01PressStyle(scale: reduce ? 1 : 0.96))
        .simultaneousGesture(
            LongPressGesture(minimumDuration: L01Time.fanHold, maximumDistance: CheinRadius.xs)
                .onEnded { _ in toggle(true) }
        )
        .accessibilityLabel(Text(label))
        .accessibilityAction(named: Text(CheinCopy(zh: "更多操作", en: "More actions").text(lang))) { toggle(true) }
        .accessibilityFocused($focused, equals: -1)
    }

    private func shortcut(_ item: L01MenuItem, index: Int) -> some View {
        let distance = step * CGFloat(index + 1)
        return Button {
            expanded = false
            item.action()
        } label: {
            HStack(spacing: CheinRadius.s) {
                Text(item.title.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: item.symbol ?? "pencil")
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Circle())
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(L01PressStyle())
        .accessibilityFocused($focused, equals: index)
        .accessibilityAction(.escape) { toggle(false) }
        .padding(.trailing, (diameter - CheinSpace.cta) / 2)
        .padding(.leading, CheinSpace.side)
        .offset(y: -distance)
        .transition(reduce ? .opacity : .offset(y: distance)
            .combined(with: .scale(scale: 0.4, anchor: .trailing))
            .combined(with: .opacity)
            .animation(CheinMotion.postShortcut(index)))
    }

    private func toggle(_ open: Bool) {
        if open { activations += 1 }
        withAnimation(reduce ? nil : CheinMotion.glass) { expanded = open }
    }
}

/// The shell's pop-ups on the CheinDesign kit. Each sheet presents the one stacked on it, so the session's covered
/// sheets are the iOS card stack; asks (A) and menus (B) present from the top-most layer.
private struct L01SheetStack: ViewModifier {
    let depth: Int
    let kind: (L01Sheet) -> CheinPresentationKind
    let sheet: (L01Sheet) -> AnyView
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        content
            .modifier(L01Popups(active: layers.count == depth))
            .sheet(item: layer) { item in
                sheet(item)
                    .cheinPresentation(kind(item))
                    .modifier(L01SheetStack(depth: depth + 1, kind: kind, sheet: sheet))
                    .environmentObject(session)
                    .environment(\.cheinLang, lang)
            }
    }

    private var layers: [L01Sheet] {
        session.coveredSheets + (session.sheet.map { [$0] } ?? [])
    }

    private var layer: Binding<L01Sheet?> {
        Binding(
            get: { layers.indices.contains(depth) ? layers[depth] : nil },
            set: { if $0 == nil { session.popSheets(to: depth) } }
        )
    }
}

struct L01Popups: ViewModifier {
    let active: Bool
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        let ask = session.ask
        let menu = session.menu
        content
            .cheinAlert(
                ask?.title.text(lang) ?? "",
                message: ask?.message.text(lang),
                isPresented: Binding(get: { active && ask != nil }, set: { if !$0, session.ask?.id == ask?.id { session.ask = nil } }),
                actions: ask.map { ask in
                    [CheinPopupAction(ask.confirm.text(lang), role: ask.destructive ? .destructive : .standard) {
                        session.ask = nil
                        ask.action()
                    }]
                } ?? []
            )
            .overlay {
                // The kit's hosted menu (B), so a menu opened from a `cheinMenuSource()` control opens at that control.
                if active, let menu {
                    CheinActionsHost(
                        menu.title?.text(lang),
                        message: menu.message?.text(lang),
                        actions: menu.items.map { item in
                            CheinPopupAction(item.title.text(lang), role: item.destructive ? .destructive : .standard) {
                                session.menu = nil
                                item.action()
                            }
                        },
                        onClose: { if session.menu?.id == menu.id { session.menu = nil } }
                    )
                    .id(menu.id)
                }
            }
    }
}
