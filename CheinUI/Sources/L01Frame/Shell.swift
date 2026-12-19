import CheinAssets
import CheinDesign
import SwiftUI

enum L01BackSwipe {
    static func accepts(_ movement: CGSize) -> Bool {
        movement.width > abs(movement.height)
    }
}

// proto/proto.js projects the release velocity 200 ms forward in points.
enum L01SheetRelease {
    case dismiss, expand, restore

    static func action(_ offset: CGFloat, velocity: CGFloat, height: CGFloat) -> Self {
        let projected = offset + velocity * 0.2
        if projected > height * 0.45 { return .dismiss }
        return projected < -40 ? .expand : .restore
    }
}

struct L01ShellBody: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l01Account) private var account
    @State private var dragY: CGFloat = 0
    @State private var sheetShown = false
    @State private var sheetHeight: CGFloat = 1
    // rv-grab: 10 pt above, 5 pt high and 14 pt to the badge.
    private let accountHeaderHeight: CGFloat = 29
    @State private var accountContentHeight: CGFloat = 440
    @State private var lift: L01ChanLift?
    @State private var backX: CGFloat = 0
    @State private var innerNavigation = false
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
                    .padding(.bottom, session.hidesDock ? CheinSpace.side : CheinSpace.rowHeight * 2)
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
            if !session.hidesDock { dock }
            else if session.plusVisible && session.stack.isEmpty && session.rootID == "template" { plusButton }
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
        // A presented layer is modal for VoiceOver: the page, dock and lower layers leave the tree while it is up.
        .accessibilityHidden(session.sheet != nil || session.ask != nil || session.menu != nil)
        .overlay {
            sheetLayer.accessibilityHidden(session.ask != nil || session.menu != nil)
        }
        .overlay {
            if let ask = session.ask {
                askOverlay(ask).transition(.scale).accessibilityAddTraits(.isModal)
            }
        }
        .overlay {
            if let menu = session.menu {
                menuOverlay(menu).transition(.scale).accessibilityAddTraits(.isModal)
            }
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
        .animation(CheinMotion.pop, value: session.menu?.id)
        .animation(CheinMotion.pop, value: session.ask?.id)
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
        .onChange(of: session.sheet?.id) { old, new in
            if new == nil {
                session.sheetFull = false
                session.coveredSheets.removeAll()
                dragY = 0
                sheetShown = false
                session.sheetDismissing = false
                return
            }
            let stacked = old != nil && session.coveredSheets.contains { $0.id == old }
            if old == nil || stacked {
                dragY = 0
                sheetShown = false
                DispatchQueue.main.async {
                    guard session.sheet?.id == new, !session.sheetDismissing else { return }
                    withAnimation(CheinMotion.sheet) { sheetShown = true }
                }
            }
        }
        .onChange(of: session.sheetDismissing) { _, on in
            guard on else { return }
            if reduceMotion {
                dragY = 0
                session.finishSheetDismiss()
                return
            }
            let closing = session.sheet
            withAnimation(CheinMotion.sheet) { dragY = max(sheetHeight, 1) }
            DispatchQueue.main.asyncAfter(deadline: .now() + L01Time.sheetTravel) {
                guard session.sheetDismissing, session.sheet == closing else { return }
                dragY = 0
                session.finishSheetDismiss()
            }
        }
    }

    private var underID: String {
        if session.stack.count >= 2 { return session.stack[session.stack.count - 2] }
        return session.rootID
    }

    private var screenStack: some View {
        GeometryReader { geo in
            let travel = min(1, max(0, backX) / max(geo.size.width, 1))
            ZStack {
                if !session.stack.isEmpty {
                    page(underID)
                        .scaleEffect(session.cardOrigin ? 0.94 + 0.06 * travel : 1)
                        .offset(x: session.cardOrigin ? 0 : -geo.size.width * 0.3 * (1 - travel))
                        .overlay { CheinColor.settingsGround.opacity(0.2 * (1 - travel)).ignoresSafeArea() }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                // A pushed page is opaque (prototype `.page` has its own ground); without it the page
                // underneath, parked 30 % to the left, showed through the pushed page.
                page(session.currentID)
                    .onPreferenceChange(CheinInnerNavigation.self) { active in
                        innerNavigation = active
                        if active { backX = 0 }
                    }
                    .environment(\.cheinPosts, session.posts)
                    .environment(\.cheinRootTab) { [weak target = session, origin = session.currentID] id, state, message in
                        guard let target, target.currentID == origin else { return }
                        target.switchRoot(id, state, message)
                    }
                    .background { if !session.stack.isEmpty { ground } }
                    .offset(x: backX)
                    .transition(session.cardOrigin ? .scale : .move(edge: .trailing))
            }
            // Edge swipe-back runs alongside the page's own controls. The old 44 pt hit strip over
            // the leading edge swallowed every tap on the back buttons that sit there.
            .simultaneousGesture(edgeSwipe(width: geo.size.width), including: session.stack.isEmpty || innerNavigation ? .subviews : .all)
        }
    }

    private func page(_ id: String) -> some View {
        L01Screen(id: id, state: session.state(for: id))
            .id(id + session.state(for: id))
    }

    private func edgeSwipe(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: CheinSpace.side)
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
                    withAnimation(CheinMotion.swipeBackFinish) { backX = width }
                    DispatchQueue.main.asyncAfter(deadline: .now() + L01Time.sheetTravel) {
                        if !innerNavigation && session.stack == origin { session.back() }
                        backX = 0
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
        } else if id == "widgets-gallery" {
            widgetWash.ignoresSafeArea()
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

    private var widgetWash: some View {
        let tint: Color
        switch session.widgetSky {
        case "dawn": tint = CheinColor.warning
        case "dusk": tint = CheinColor.sealInk
        case "night": tint = CheinColor.accent
        default: tint = CheinColor.accent
        }
        return ZStack {
            CheinColor.ground
            tint.opacity(session.widgetLook == "tinted" ? 0.45 : 0.22)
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
        .padding(.bottom, CheinSpace.side)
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
            session.select(tab: .home)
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
        L01Hold(hold: L01Time.statusHold, action: { session.statusOpen = true }) {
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
                    if account != .signedOut {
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
        .overlay(alignment: .topTrailing) {
            if session.statusOpen {
                statusMenu
                    .offset(y: -CheinSpace.rowHeight * 4)
                    .transition(.scale)
            }
        }
    }

    private var presenceColor: Color {
        switch session.presence {
        case .online: CheinColor.success
        case .idle: CheinColor.warning
        case .dnd: CheinColor.destructive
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
        case .dnd: CheinColor.destructive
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
            .padding(CheinSpace.side)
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

    private func askOverlay(_ ask: L01Ask) -> some View {
        ZStack {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
                .onTapGesture { session.ask = nil }
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01Text(ask.title)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(ask.message)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                L01Button(
                    title: ask.confirm,
                    kind: .primary,
                    haptic: ask.destructive ? .warning : .success
                ) {
                    session.ask = nil
                    ask.action()
                }
                L01Button(title: CheinCopy(zh: "取消", en: "Cancel"), kind: .secondary, haptic: .light) {
                    session.ask = nil
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(CheinSpace.side)
        }
    }

    private func menuOverlay(_ menu: L01Menu) -> some View {
        ZStack(alignment: .bottom) {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
                .onTapGesture { session.menu = nil }
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Capsule().fill(CheinColor.textTertiary).frame(width: CheinSpace.cta, height: CheinRadius.xs)
                    .frame(maxWidth: .infinity)
                if let title = menu.title {
                    L01Text(title)
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                if let message = menu.message {
                    L01Text(message)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                ForEach(menu.items) { item in
                    Button {
                        session.menu = nil
                        item.action()
                    } label: {
                        L01Text(item.title)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(item.destructive ? CheinColor.destructive : CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(L01PressStyle())
                }
                L01Button(title: CheinCopy(zh: "取消", en: "Cancel"), kind: .secondary, haptic: .light) {
                    session.menu = nil
                }
            }
            .padding(CheinSpace.side)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        }
    }

    private var sheetLayer: some View {
        Group {
            if session.sheet != nil {
                GeometryReader { geo in
                    let isAccount = session.currentID == "onb-account"
                    let bottom = isAccount ? 10 - geo.safeAreaInsets.bottom : 0
                    let height = max(geo.size.height - bottom, 1)
                    let activeHeight = session.sheet.map { sheetLimit($0, available: height) } ?? height
                    let progress = sheetShown ? max(0, 1 - max(0, dragY) / activeHeight) : 0
                    let layers = session.coveredSheets + (session.sheet.map { [$0] } ?? [])
                    ZStack(alignment: .bottom) {
                        (isAccount ? Color.black : CheinColor.ground).opacity(0.72 * progress)
                            .ignoresSafeArea()
                            .onTapGesture { session.dismissSheet() }
                            .accessibilityHidden(true)
                        ForEach(Array(layers.enumerated()), id: \.element.id) { index, item in
                            let top = index == layers.count - 1
                            sheetCard(item, height: height, draggable: top, safeBottom: geo.safeAreaInsets.bottom)
                                .padding(.bottom, bottom)
                                .scaleEffect(top ? 1 : 0.92)
                                .opacity(top ? 1 : 0.85)
                                .offset(y: top ? (sheetShown ? dragY : height) : CheinRadius.xs)
                                .allowsHitTesting(top)
                                .accessibilityHidden(!top)
                                .accessibilityAddTraits(top ? .isModal : [])
                                .animation(CheinMotion.sheet, value: top)
                        }
                    }
                    .onAppear { sheetHeight = activeHeight }
                    .onChange(of: activeHeight) { _, next in sheetHeight = next }
                }
            }
        }
    }

    private func sheetIsTall(_ sheet: L01Sheet) -> Bool {
        if session.sheetFull { return true }
        switch sheet {
        case .invite, .userBg, .account, .widgetEdit: return true
        default: return false
        }
    }

    private func sheetLimit(_ sheet: L01Sheet, available: CGFloat) -> CGFloat {
        if case .account = sheet, !session.sheetFull {
            return min(available, accountContentHeight + accountHeaderHeight)
        }
        return sheetIsTall(sheet) ? available : available * 0.72
    }

    @ViewBuilder
    private func sheetCard(_ sheet: L01Sheet, height: CGFloat, draggable: Bool, safeBottom: CGFloat) -> some View {
        if case .account(let key) = sheet {
            VStack(spacing: 0) {
                Color.clear.frame(height: accountHeaderHeight)
                ScrollView {
                    AccountSheet(trigger: key)
                        .padding(.horizontal, 18)
                        .padding(.bottom, max(18, safeBottom - 10))
                        .background {
                            GeometryReader { proxy in
                                Color.clear
                                    .onAppear { accountContentHeight = proxy.size.height }
                                    .onChange(of: proxy.size.height) { _, h in accountContentHeight = h }
                            }
                        }
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .frame(height: sheetLimit(sheet, available: height))
            .background(Color(red: 44 / 255, green: 44 / 255, blue: 47 / 255))
            .clipShape(CheinRadius.continuous(CheinRadius.sheet))
            .overlay(alignment: .top) {
                // Extend the 44 pt target into the dismissible scrim, clear of the scrollable badge.
                let extra = CheinHit.minimum - accountHeaderHeight
                Capsule()
                    .fill(CheinColor.textPrimary.opacity(0.22))
                    .frame(width: 40, height: 5)
                    .padding(.top, 10 + extra)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .top)
                    .contentShape(Rectangle())
                    .gesture(sheetDrag(limit: sheetHeight))
                    .onTapGesture { session.dismissSheet() }
                    .accessibilityElement()
                    .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { session.dismissSheet() }
                    .offset(y: -extra)
            }
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape) { session.dismissSheet() }
            .padding(.horizontal, 10)
            .allowsHitTesting(draggable)
        } else {
            standardSheetCard(sheet, height: height, draggable: draggable)
        }
    }

    private func standardSheetCard(_ sheet: L01Sheet, height: CGFloat, draggable: Bool) -> some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: CheinSpace.cta, height: CheinRadius.xs)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
                .gesture(sheetDrag(limit: sheetHeight))
            sheetBody(sheet)
        }
        .frame(maxWidth: .infinity, maxHeight: sheetIsTall(sheet) ? height : height * 0.72, alignment: .bottom)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        .allowsHitTesting(draggable)
    }

    private func sheetOffset(_ raw: CGFloat) -> CGFloat {
        raw < 0 ? -CGFloat(pow(Double(-raw), 0.7)) : raw
    }

    private func sheetDrag(limit: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: CheinSpace.side, coordinateSpace: .global)
            .onChanged { value in
                dragY = sheetOffset(value.translation.height)
            }
            .onEnded { value in
                guard !session.sheetDismissing else { return }
                let action = L01SheetRelease.action(sheetOffset(value.translation.height), velocity: value.velocity.height, height: limit)
                if action == .dismiss {
                    session.dismissSheet()
                } else {
                    withAnimation(CheinMotion.sheet) {
                        if action == .expand { session.sheetFull = true }
                        dragY = 0
                    }
                }
            }
    }

    @ViewBuilder
    private func sheetBody(_ sheet: L01Sheet) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    if sheet == .server || sheet == .invite {
                        Button { session.sheetFull.toggle() } label: {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(L01PressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "调整弹层大小", en: "Resize popup").text(lang)))
                    }
                    Spacer()
                    CheinGlassClose { session.dismissSheet() }
                }
                .simultaneousGesture(sheetDrag(limit: sheetHeight))
                switch sheet {
                case .qr: qrSheet
                case .share: shareSheet
                case .impactCard: ImpactCardSheet()
                case .account: EmptyView() // Handled by sheetCard.
                case .playerCode: playerCodeSheet
                case .shareProfile: shareProfileSheet
                case .widgetEdit: WidgetEditSheet()
                case .standby: StandbySheet()
                case .server: ServerInfoSheet()
                case .invite: InviteSheet()
                case .userBg: userBgSheet
                case .collab: collabSheet
                }
            }
            .padding(CheinSpace.side)
        }
        .cheinGround(.content)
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
                session.toast(CheinCopy(zh: "已保存到相册", en: "Saved to Photos"))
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
                    session.toast(CheinCopy(zh: "玩家码已复制", en: "Player code copied"))
                }
                L01Button(title: CheinCopy(zh: "发给好友", en: "Send to friends")) {
                    session.presentSheet(.share)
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
                    session.toast(CheinCopy(zh: "已保存到相册", en: "Saved to Photos"))
                }
                L01Button(title: CheinCopy(zh: "分享", en: "Share")) { session.presentSheet(.share) }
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
                    .fill(session.showAllChannels ? CheinColor.success : CheinColor.secondaryFill)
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
                        session.toast(CheinCopy(zh: "已发送邀请", en: "Invite sent"))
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
                session.toast(CheinCopy(zh: "链接已复制", en: "Link copied"))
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
