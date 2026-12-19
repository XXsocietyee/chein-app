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

    private var cardVisible: Bool { model.poster || model.seal != nil }
    private var pageCovered: Bool { model.sheet != nil || model.dialog != nil || cardVisible }

    @State private var edgeOrigin: CGFloat = 0
    @State private var edgeTracking = false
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
                L19SheetLevel(layers: model.covered + (model.sheet.map { [$0] } ?? []), depth: 0)
                L19DialogCard()
                if model.poster {
                    L19PosterCard()
                }
            }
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
        .cheinCover(isPresented: Binding(get: { model.seal != nil }, set: { if !$0 { model.hideSeal() } })) {
            L19SealCard().environmentObject(model)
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

/// One L19 sheet as a native sheet (C, or D-height when it prefers large), presenting the next from inside it.
private struct L19SheetLevel: View {
    @EnvironmentObject private var model: L19Session
    let layers: [L19Sheet]
    let depth: Int

    var body: some View {
        if depth < layers.count {
            let sheet = layers[depth]
            CheinSheetHost(kind: sheet.prefersLarge ? .tall : .medium, onClose: { if depth == layers.count - 1 { model.sheet = nil } }) {
                Group {
                    if sheet == .stop, model.arrived, let stop = model.currentStop {
                        L19NodeKit(stop: stop).id(stop.id)
                    } else if sheet == .stop {
                        L19AheadStop()
                    } else {
                        L19SheetHost(sheet: sheet)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(CheinColor.ground)
                .environmentObject(model)
                .overlay { L19SheetLevel(layers: layers, depth: depth + 1) }
            }
            .id("\(depth)-\(sheet.rawValue)")
        }
    }
}
