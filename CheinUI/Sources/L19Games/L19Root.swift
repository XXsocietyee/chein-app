import CheinDesign
import CheinRoute
import SwiftUI

public struct L19GamesRoot: View {
    @StateObject private var model: L19Session

    /// `params`: play-session reads a live play only for an explicit `activityId` / `topicId` (wave 2).
    public init(pageID: String, state: String = "normal", cityID: String? = nil, params: [String: String] = [:]) {
        _model = StateObject(wrappedValue: L19Session(
            pageID: pageID, state: state, cityID: cityID,
            params: params.filter { ["activityId", "topicId", "tn"].contains($0.key) }
        ))
    }

    public var body: some View {
        L19Stage()
            .environmentObject(model)
            .background { Color.clear.preference(key: CheinInnerNavigation.self, value: model.canGoBack) }
            .cheinHaptic(model.haptic, trigger: model.hapticTick)
    }
}

struct L19Stage: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLocalBack) private var localBack
    @EnvironmentObject private var model: L19Session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    @Environment(\.isPresented) private var isPresented
    @Environment(\.dismiss) private var dismiss

    @AccessibilityFocusState private var handleFocused: Bool
    private var cardVisible: Bool { model.poster || model.seal != nil }
    private var pageCovered: Bool { model.sheet != nil || model.dialog != nil || cardVisible }

    @State private var drag: CGFloat = 0
    @State private var dragOrigin: CGFloat = 0
    @State private var dragging = false
    @State private var dismissArmed = false
    @State private var expandArmed = false
    @State private var edgeOrigin: CGFloat = 0
    @State private var edgeTracking = false
    @State private var largeOverride: Bool?
    private var large: Bool { largeOverride ?? (model.sheet?.prefersLarge == true) }
    @State private var shown = false
    @State private var edge: CGFloat = 0
    @State private var pageHandlesBack = false
    @State private var settled = true

    var body: some View {
        if let sessionPage, let entry = L19Games.entry(for: model.pageID, state: model.state, hosted: true) {
            if let path = CheinSessionPage.pathUnlessNative(for: entry) {
                sessionPage(path)
                    .environment(\.cheinLocalBack, back.map { action in { @MainActor @Sendable in action() } })
            } else if let native = L19Games.nativeEntry(entry) {
                // Signed in with live data: the owning lane's native page (journey-xmas → L05, live), not the old screen.
                native
                    .environment(\.cheinLocalBack, back.map { action in { @MainActor @Sendable in action() } })
            } else {
                L19Empty(title: L19Copy.noCity.text(lang), detail: "", actionTitle: L19Copy.back.text(lang), icon: "tree.fill") {
                    if let back { back() } else { model.back(quietly: true) }
                }
            }
        } else {
            // Pushed by another lane: its root keeps the system back (pops to the pushing lane) and drops the lane's
            // own; an in-lane step keeps the lane's back, which steps the lane, so the bar's would be a second one.
            stage
                .environment(\.cheinSystemBack, isPresented && model.stack.isEmpty)
                .navigationBarBackButtonHidden(isPresented && !model.stack.isEmpty)
                .onAppear { adoptLeave() }
                .onChange(of: isPresented) { _, _ in adoptLeave() }
        }
    }

    private func adoptLeave() {
        let dismiss = dismiss
        model.leave = isPresented ? { dismiss() } : nil
    }

    private var back: (@MainActor @Sendable () -> Void)? {
        guard model.canGoBack else { return localBack }
        return { [weak model] in
            guard model?.canGoBack == true else { return }
            model?.back(quietly: true)
        }
    }

    private var stage: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                page
                    .offset(x: edge)
                    .scaleEffect(settled ? 1 : 0.92)
                    .onPreferenceChange(CheinInnerNavigation.self) { pageHandlesBack = $0 }
                    .simultaneousGesture(edgeSwipe(width: geo.size.width), including: pageHandlesBack ? .subviews : .all)
                    .allowsHitTesting(!pageCovered)
                    .accessibilityHidden(pageCovered)
                if let behind = model.covered.last, model.sheet != nil {
                    panel(behind, height: panelHeight(behind, in: geo.size.height), scrim: false)
                        .scaleEffect(0.92)
                        .offset(y: CheinSpace.side)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                if let sheet = model.sheet {
                    let height = panelHeight(sheet, in: geo.size.height)
                    let open = shown ? drag : height
                    CheinColor.settingsGround
                        .opacity((shown ? max(0, 1 - max(0, drag) / max(height, 1)) : 0) * 0.55)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { model.sheet = nil }
                        .allowsHitTesting(!cardVisible)
                        .accessibilityHidden(true)
                    panel(sheet, height: height, scrim: true)
                        .accessibilityElement(children: .contain)
                        .accessibilityAction(.escape) { model.sheet = nil }
                        .allowsHitTesting(!cardVisible)
                        .accessibilityHidden(cardVisible)
                        .offset(y: open)
                        .scaleEffect(sheet.pops ? (shown ? 1 : 0.92) : 1)
                }
                if model.sheet == nil, model.dialog != nil {
                    L19DialogCard()
                        .accessibilityElement(children: .contain)
                        .accessibilityAction(.escape) { model.dismissDialog() }
                        .allowsHitTesting(!cardVisible)
                        .accessibilityHidden(cardVisible)
                        .transition(.scale(scale: 0.92).combined(with: .opacity))
                }
                if model.poster {
                    L19PosterCard()
                        .accessibilityElement(children: .contain)
                        .accessibilityAction(.escape) { model.poster = false }
                        .allowsHitTesting(model.seal == nil)
                        .accessibilityHidden(model.seal != nil)
                }
                if model.seal != nil {
                    L19SealCard().accessibilityAction(.escape) { model.hideSeal() }
                }
            }
            .animation(dragging || reduceMotion ? nil : (model.sheet?.pops == true ? CheinMotion.pop : CheinMotion.sheet), value: model.sheet?.id)
            .animation(dragging || reduceMotion ? nil : CheinMotion.sheet, value: shown)
            .animation(reduceMotion ? nil : CheinMotion.sheet, value: model.covered.count)
            .animation(reduceMotion ? nil : CheinMotion.pop, value: model.dialog?.id)
            .animation(reduceMotion ? nil : CheinMotion.push, value: settled)
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        .overlay(alignment: .bottom) {
            if model.sheet == nil, model.seal == nil {
                L19OutcomeBanner()
                    .allowsHitTesting(false)
                    .accessibilityHidden(pageCovered)
            }
        }
        .animation(reduceMotion ? nil : CheinMotion.sheet, value: model.outcomeTick)
        .onChange(of: model.sheet?.id) { _, id in
            drag = 0
            dragging = false
            dismissArmed = false
            expandArmed = false
            largeOverride = nil
            if id == nil {
                shown = false
            } else if reduceMotion {
                shown = true
            } else {
                shown = false
                withAnimation(model.sheet?.pops == true ? CheinMotion.pop : CheinMotion.sheet) {
                    shown = true
                }
            }
        }
        .onChange(of: model.state) { _, _ in
            guard !reduceMotion else { settled = true; return }
            settled = false
            withAnimation(CheinMotion.push) { settled = true }
        }
        .onChange(of: model.pageID) { _, _ in
            guard !reduceMotion else { settled = true; return }
            settled = false
            withAnimation(CheinMotion.push) { settled = true }
        }
    }

    private func panelHeight(_ sheet: L19Sheet, in height: CGFloat) -> CGFloat {
        if sheet.pops { return height * 0.5 }
        // proto.css .sheet and .sheet.large
        let expanded = sheet == model.sheet ? large : sheet.prefersLarge
        return height * (expanded ? 0.92 : 0.62)
    }

    private func panel(_ sheet: L19Sheet, height: CGFloat, scrim: Bool) -> some View {
        VStack(spacing: 0) {
            if !sheet.pops { grabber(height: height, live: scrim) }
            Group {
                if sheet == .stop, model.arrived, let stop = model.currentStop {
                    L19NodeKit(stop: stop).id(stop.id)
                } else if sheet == .stop {
                    L19AheadStop()
                } else {
                    L19SheetHost(sheet: sheet)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height, alignment: .top)
        .background(CheinColor.ground, in: UnevenRoundedRectangle(topLeadingRadius: CheinRadius.sheet, topTrailingRadius: CheinRadius.sheet))
        .overlay(alignment: .top) {
            if scrim && !sheet.pops {
                HStack(spacing: 0) {
                    Color.clear
                        .frame(width: CheinHit.minimum + CheinSpace.side)
                        .allowsHitTesting(false)
                    Color.clear
                        .frame(height: CheinHit.minimum)
                        .contentShape(Rectangle())
                        .gesture(sheetDrag(height: height))
                    Color.clear
                        .frame(width: CheinHit.minimum)
                        .allowsHitTesting(false)
                }
                .padding(.top, CheinHit.minimum)
            }
        }
    }

    @ViewBuilder
    private func grabber(height: CGFloat, live: Bool) -> some View {
        let bar = Capsule()
            .fill(CheinColor.secondaryFill)
            .frame(width: CheinHit.minimum, height: CheinRadius.xs / 2)
            .padding(.top, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        if live {
            let tap = TapGesture().onEnded { toggleHeight() }
            bar.gesture(sheetDrag(height: height).exclusively(before: tap))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(CheinCopy(zh: "调整高度", en: "Adjust height").text(lang)))
                .accessibilityValue(Text((large ? CheinCopy(zh: "展开", en: "Expanded") : CheinCopy(zh: "收起", en: "Collapsed")).text(lang)))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(.default) { toggleHeight() }
                .accessibilityFocused($handleFocused)
                .task(id: cardVisible ? nil : model.sheet?.id) {
                    handleFocused = false
                    await Task.yield()
                    if !Task.isCancelled && !cardVisible { handleFocused = true }
                }
        } else {
            bar
        }
    }

    private func toggleHeight(pulse: Bool = true) {
        withAnimation(reduceMotion ? nil : CheinMotion.sheet) { largeOverride = !large }
        if pulse { model.pulse(.selection) }
    }

    private func sheetSpring(_ velocity: CGFloat) -> Animation? {
        reduceMotion ? nil : (velocity == 0 ? CheinMotion.sheet : L19Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity))
    }

    private func sheetDrag(height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                if dragging == false {
                    dragging = true
                    dragOrigin = drag
                }
                let raw = dragOrigin + value.translation.height
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = raw < 0 ? -pow(-raw, 0.7) : raw
                }
                let inDismiss = raw > height * 0.45
                if inDismiss, dismissArmed == false {
                    dismissArmed = true
                    model.pulse(.light)
                } else if inDismiss == false {
                    dismissArmed = false
                }
                let inExpand = raw < -40 && !large
                if inExpand, expandArmed == false {
                    expandArmed = true
                    model.pulse(.selection)
                } else if inExpand == false {
                    expandArmed = false
                }
            }
            .onEnded { value in
                dragging = false
                let raw = dragOrigin + value.predictedEndTranslation.height
                let velocity = value.velocity.height
                if raw > height * 0.45, let sheet = model.sheet {
                    if dismissArmed == false { model.pulse(.light) }
                    dismissArmed = false
                    expandArmed = false
                    withAnimation(sheetSpring(velocity)) {
                        drag = height + 40
                    } completion: {
                        guard model.sheet == sheet, drag == height + 40 else { return }
                        model.sheet = nil
                    }
                } else {
                    if raw < -40 && !large { toggleHeight(pulse: expandArmed == false) }
                    dismissArmed = false
                    expandArmed = false
                    withAnimation(sheetSpring(velocity)) { drag = 0 }
                }
            }
    }

    private func edgeSwipe(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .onChanged { value in
                guard !model.stack.isEmpty, !pageCovered else { return }
                guard value.startLocation.x <= CheinSpace.titleToContent else { return }
                if edgeTracking == false {
                    edgeTracking = true
                    edgeOrigin = edge
                }
                let raw = edgeOrigin + value.translation.width
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    edge = L19Feel.resist(raw, range: 0...CGFloat.greatestFiniteMagnitude)
                }
            }
            .onEnded { value in
                let wasTracking = edgeTracking
                edgeTracking = false
                let velocity = value.velocity.width
                guard wasTracking, !model.stack.isEmpty, !pageCovered else {
                    if edge != 0 {
                        let motion = velocity == 0 ? CheinMotion.swipeBackCancel : L19Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity)
                        withAnimation(motion) { edge = 0 }
                    }
                    return
                }
                let traveled = edgeOrigin + value.translation.width
                let projected = edgeOrigin + value.predictedEndTranslation.width
                // Past half the width, or a flick whose projected end clears the screen.
                let flick = projected > width && traveled > CheinSpace.titleToContent
                let go = traveled > width * 0.5 || flick
                if go {
                    let motion = velocity == 0 ? CheinMotion.swipeBackFinish : L19Feel.spring(response: 0.32, dampingFraction: 1, velocity: velocity)
                    withAnimation(motion) { edge = width }
                    model.back()
                    var reset = Transaction()
                    reset.disablesAnimations = true
                    withTransaction(reset) { edge = 0 }
                } else {
                    let motion = velocity == 0 ? CheinMotion.swipeBackCancel : L19Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity)
                    withAnimation(motion) { edge = 0 }
                }
            }
    }

    @ViewBuilder
    private var page: some View {
        switch model.pageID {
        case "play-session":
            Group {
                if model.livePlayGated {
                    L19LivePlayGate()
                } else if model.liveRun {
                    L19LivePlay()
                } else {
                    L19GameShell()
                }
            }
            .task(id: model.routeParams) { await model.loadLivePlay() }
        case "monopoly", "city-fog", "orienteering":
            if model.localGameAllowed {
                L19GameShell()
            } else {
                CheinUnavailable(actionTitle: L19Copy.back) { model.back() }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        case "play-nav":
            L19PlayNavPage()
        case "theme-picker":
            L19ThemePicker()
        case "theme-editor":
            L19ThemeEditor()
        case "xmas-intro":
            L19XmasIntro()
        case "xmas-hunt":
            L19XmasHunt()
        default:
            L19Handoff(pageID: model.pageID)
        }
    }
}

#Preview("Themes") {
    L19GamesRoot(pageID: "theme-picker", state: "normal")
}

#Preview("Look") {
    L19GamesRoot(pageID: "theme-editor", state: "normal")
}

#Preview("Monopoly") {
    L19GamesRoot(pageID: "monopoly", state: "normal")
}

#Preview("City fog") {
    L19GamesRoot(pageID: "city-fog", state: "normal")
}

#Preview("Orienteering") {
    L19GamesRoot(pageID: "orienteering", state: "normal")
}

#Preview("Play") {
    L19GamesRoot(pageID: "play-session", state: "intro")
}

#Preview("Play story") {
    L19GamesRoot(pageID: "play-session", state: "normal")
}

#Preview("Play free") {
    L19GamesRoot(pageID: "play-session", state: "free")
}

#Preview("Play done") {
    L19GamesRoot(pageID: "play-session", state: "success")
}

#Preview("Christmas") {
    L19GamesRoot(pageID: "xmas-intro", state: "normal")
}
