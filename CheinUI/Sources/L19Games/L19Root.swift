import CheinDesign
import CheinRoute
import SwiftUI

public struct L19GamesRoot: View {
    @StateObject private var model: L19Session

    /// `params`: play-session reads a live play only for an explicit `activityId` / `topicId` (wave 2). Beside them it
    /// takes the play's own registration and the invitation of a play link (`L19PlayEntry`).
    public init(pageID: String, state: String = "normal", cityID: String? = nil, params: [String: String] = [:]) {
        _model = StateObject(wrappedValue: L19Session(
            pageID: pageID, state: state, cityID: cityID,
            params: params.filter { ["activityId", "topicId", "tn", "registrationId", "inviteCode"].contains($0.key) }
        ))
    }

    init(session: @autoclosure @escaping () -> L19Session) {
        _model = StateObject(wrappedValue: session())
    }

    public var body: some View {
        if L19StoryHostPage.ids.contains(model.pageID) {
            // ui-1 play-story / play-chapter: reachable as host pages on their sample (L19StoryFork.swift).
            L19StoryHostPage()
                .environmentObject(model)
        } else {
            lane
        }
    }

    private var lane: some View {
        CheinLaneStack(path: $model.pushes) {
            L19Stage()
                .environmentObject(model)
                .cheinHaptic(model.haptic, trigger: model.hapticTick)
        } destination: { frame in
            L19Pushed(frame: frame, parent: model)
        }
        .preference(key: CheinInnerNavigation.self, value: !model.pushes.isEmpty)
    }
}

/// A step pushed from an L19 page: an L19 page gets its own session copied from the page that pushed it;
/// another lane's page is that lane's own root, with its own back.
private struct L19Pushed: View {
    let frame: L19Frame
    let parent: L19Session

    var body: some View {
        if L19Games.pages.contains(where: { $0.id == frame.pageID }) {
            L19GamesRoot(session: parent.child(frame))
        } else {
            CheinRoutedPage(id: frame.pageID, state: frame.state, params: frame.params) {
                L19GamesRoot(session: parent.child(frame))
            }
            .environment(\.cheinSystemBack, false)
            .environment(\.cheinLocalBack, { parent.pop(frame) })
        }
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

    private var pageCovered: Bool { model.sheet != nil || model.dialog != nil || model.seal != nil }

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
            // Pushed (by another lane or an earlier step): the system back pops this page, so the lane's own goes.
            stage
                .environment(\.cheinSystemBack, isPresented)
                // A recovery card has one way out (保存并退出 / 退出): no edge swipe while it stands; nil gives the page its own rule back.
                .cheinSystemSwipeBack(L19Recovery.of(model.state) == nil ? nil : false)
                .onAppear { adoptLeave() }
                .onChange(of: isPresented) { _, _ in adoptLeave() }
                .onChange(of: model.pageID, initial: true) { _, id in NotificationCenter.default.post(name: Notification.Name("chein.appUpdate.hold"), object: nil, userInfo: ["holder": "l19.stage", "on": ["play-session", "monopoly", "city-fog", "orienteering"].contains(id)]) }
                .onDisappear { NotificationCenter.default.post(name: Notification.Name("chein.appUpdate.hold"), object: nil, userInfo: ["holder": "l19.stage", "on": false]) }
        }
    }

    private func adoptLeave() {
        let dismiss = dismiss
        model.leave = isPresented ? { dismiss() } : nil
    }

    private var back: (@MainActor @Sendable () -> Void)? {
        guard isPresented else { return localBack }
        return { [weak model] in model?.back(quietly: true) }
    }

    private var stage: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                page
                    .scaleEffect(settled ? 1 : 0.92)
                L19SheetLevel(layers: model.covered + (model.sheet.map { [$0] } ?? []), depth: 0)
                L19DialogCard()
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
            // 切回前台的 loading → normal 仍是同一页，不再缩放整屏。
            guard !reduceMotion, model.visibleStory == nil else { settled = true; return }
            settled = false
            withAnimation(CheinMotion.push) { settled = true }
        }
        .onChange(of: model.pageID) { _, _ in
            guard !reduceMotion else { settled = true; return }
            settled = false
            withAnimation(CheinMotion.push) { settled = true }
        }
    }

    @ViewBuilder
    private var page: some View {
        switch model.pageID {
        case "play-session":
            if L19LiveSampleHost.shows(model.state) {
                // CheinHost / previews only: the real play's pages on the design's sample (L19LiveSamples.swift).
                L19LiveSampleHost()
            } else {
                Group {
                    if let recovery = L19Recovery.of(model.state) {
                        L19PlayRecoveryView(recovery: recovery)
                    } else if model.livePlayGated || model.state == "need-pass" {
                        L19LivePlayGate()
                    } else if model.liveRun {
                        L19LivePlay()
                    } else {
                        L19GameShell()
                    }
                }
                .modifier(L19StoryRunFork())
                .task(id: model.routeParams) {
                    if let story = model.ticketStory, story.consumeTicketRead() { return }
                    // O5: opening (or relaunching into) a real play reads the server first and settles a pending command.
                    if model.liveRegistered, L19PlayScope.from(params: model.routeParams) != nil {
                        await model.resumeLive(.relaunch)
                    } else {
                        await model.loadLivePlay()
                    }
                }
                .modifier(L19ScenePhaseResume())
                // The station page (a shop stop) shows the code of this registration only.
                .environment(\.l19PlayRegistration, L19PlayEntry.registration(model.routeParams))
                // The invitation of the opened link: once, after the play was read for a signed-in player.
                .task(id: model.livePlay?.scope) { model.joinInviteOnce() }
                .background { L19LiveRunHost() }
            }
        case "monopoly", "city-fog", "orienteering", "orient-world":
            if model.state == L19Recovery.web.rawValue {
                L19PlayRecoveryView(recovery: .web)
            } else if model.cityGameAllowed {
                // A new gate per page: an answer for one game never counts for the next one in the same stage.
                // The language notice first: its Not now must never end a paused game.
                L19LanguageNoticeGate { L19PausedGameGate { L19GameShell() } }
                    .id(model.pageID)
            } else {
                L19GamesClosed { model.back() }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        case "play-nav":
            // Every value on this page is a sample (L19NavPreset): previews and CheinHost only. No way in opens it in a
            // TestFlight or App Store build; this is the last net.
            if CheinData.samplesAllowed {
                L19PlayNavPage()
            } else {
                L19GamesClosed { model.back() }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        case "theme-picker":
            L19ThemePicker()
                .cheinPerfOpen(.themePicker)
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

#Preview("orient-world · normal") {
    L19GamesRoot(pageID: "orient-world", state: "normal")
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
            // 真的一局里的菜单和工具卡自己带高度、外形和底。
            let own = model.livePlay != nil && L19StoryToolsPlan.place(of: sheet) != nil
            CheinSheetHost(kind: own ? .cover : sheet.prefersLarge ? .tall : .medium, onClose: { if depth == layers.count - 1 { model.sheet = nil } }) {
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
                .background(own ? Color.clear : CheinColor.ground)
                .environmentObject(model)
                .overlay { L19SheetLevel(layers: layers, depth: depth + 1) }
            }
            .id("\(depth)-\(sheet.rawValue)")
        }
    }
}
