import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

enum SessionSheet: Identifiable {
    case layers, safety, people, list, shareCard, shareMenu
    case poi(String), runner(String)
    var id: String {
        switch self {
        case .layers: "layers"
        case .safety: "safety"
        case .people: "people"
        case .list: "list"
        case .shareCard: "share"
        case .shareMenu: "share-menu"
        case .poi(let id): "poi-\(id)"
        case .runner(let id): "runner-\(id)"
        }
    }
    var tall: Bool {
        switch self {
        case .safety, .list, .shareCard, .people: true
        default: false
        }
    }
}

struct RoamSessionPage: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinRootTab) private var rootTab
    var state: String
    var isRoot: Bool
    /// lane-back-1224: this lane was pushed by another lane (the frame), so the first page can be swiped back too.
    @Environment(\.cheinPushedPage) private var pushed
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var live = L03Live()
    @State private var mode: String?
    @State private var sheet: SessionSheet?
    @State private var cover: SessionSheet?
    @State private var prepared = false
    @State private var stamp: String?
    @State private var stampTaps = 0
    @State private var speedTaps = 0
    @State private var contact = 0
    @State private var duration = 0
    @State private var seeBattery = true
    @State private var seeETA = true
    @State private var previewSharing = false
    private var sharing: Bool { sessionPage == nil && previewSharing }
    @State private var shareLeft = 60
    @State private var sharingBusy = false
    @State private var savingCard = false
    @State private var livePulse = false
    @State private var shareAcc = 0.0
    @State private var seal: L03SealRequest?
    @State private var sealing: String?
    @State private var dimDot = false
    @State private var showRecapTitle = false

    /// `nav` and `nav-*` are the same fog session. The prototype forces them back to normal.
    private var shown: String {
        let value = mode ?? state
        if value == "nav" || value.hasPrefix("nav-") { return "normal" }
        return value
    }
    private static let holds: Set<String> = ["signed-out", "recap", "no-permission"]

    var body: some View {
        Group {
            if shown == "signed-out" {
                VStack(spacing: 0) {
                    topBar
                    ScrollView {
                        RoamStatusPanel()
                            .padding(.vertical, 28)
                    }
                }
                .background(CheinAmbientGround())
                .l03HideBar()
            } else if shown == "recap" {
                recap
            } else {
                liveMap.l03HideBar()
            }
        }
        .l03HideSystemBack()
        // The walk's back asks first (离开): there the swipe is held; signed out and on the recap it pops.
        .cheinSystemSwipeBack(L03Back.swipe(isRoot: isRoot, pushed: pushed, asks: L03Back.sessionAsks(shown)))
        .l03Sheet(item: $sheet, tall: { $0.tall }) { item in
            sheetBody(item).l03Sheet(item: $cover, tall: { $0.tall }) { sheetBody($0) }
        }
        .onAppear(perform: prepare)
        .onAppear { NotificationCenter.default.post(name: Notification.Name("chein.appUpdate.hold"), object: nil, userInfo: ["holder": "l03.session", "on": true]) }
        .onDisappear { NotificationCenter.default.post(name: Notification.Name("chein.appUpdate.hold"), object: nil, userInfo: ["holder": "l03.session", "on": false]) }
        .onChange(of: shown) { _, value in syncHold(value) }
        .onChange(of: live.challengeAccepted) { _, _ in syncHold(shown) }
        .task { await loop() }
        .cheinHaptic(.heavy, trigger: stampTaps)
        .l03SealStage($seal) {
            if let id = sealing {
                sealing = nil
                checkIn(id)
            }
        }
    }

    private var liveMap: some View {
        ZStack(alignment: .top) {
            L03Map(
                lit: live.lit,
                showFog: live.layers.fog,
                showLabels: live.layers.labels,
                showRoute: live.layers.route,
                routeProgress: live.progress,
                pins: live.layers.pins ? L03Data.livePOIs.map(L03Data.poi) : [],
                livePinTargets: true,
                done: live.done,
                dot: shown == "no-permission" ? nil : dotPoint,
                dimDot: dimDot,
                runners: (live.visible && shown != "no-permission") ? L03Data.runners : [],
                mist: shown != "no-permission",
                arriving: shown == "approx" ? nil : live.waiting,
                onPin: { openSheet(.poi($0.id)) },
                onRunner: { openSheet(.runner($0.id)) }
            )
            .ignoresSafeArea()
            if shown != "no-permission" {
                // Prototype `.gp-mist-ring` on roam-session: left 16, top 352 (under the chip rows).
                L03MistRing(pct: min(99.9, 12.4 + live.km * 11.3))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, CheinSpace.side)
                    .padding(.top, 290)
                    .allowsHitTesting(false)
            }
            VStack(spacing: L03Measure.tight) {
                VStack(spacing: 0) {
                    hud
                    chips
                }
                if shown == "offline" {
                    L03Banner(text: L03Text.offlineTrack.text(lang), symbol: "wifi.slash", tone: .error)
                }
                if shown == "no-permission" {
                    permissionBox
                }
                Spacer(minLength: 0)
                dock
            }
            // Prototype: HUD top 110, dock 26 above the screen edge.
            .padding(.top, 48)
            .padding(.bottom, 26)
            .ignoresSafeArea(.container, edges: .bottom)
            controls
            cardOverlay
            if let stamp, let poi = L03Data.pois.first(where: { $0.id == stamp }) {
                stampView(poi)
            }
        }
        .background(CheinColor.surface.ignoresSafeArea())
    }

    private var dotPoint: (Double, Double) {
        let pts = L03Data.liveRoute
        guard pts.count > 1 else { return pts[0] }
        let t = min(1, max(0, live.progress))
        let index = min(pts.count - 2, Int(t * Double(pts.count - 1)))
        let local = t * Double(pts.count - 1) - Double(index)
        let a = pts[index]
        let b = pts[min(pts.count - 1, index + 1)]
        return (a.0 + (b.0 - a.0) * local, a.1 + (b.1 - a.1) * local)
    }

    private var hud: some View {
        HStack(spacing: L03Measure.tight) {
            stat(L03Data.clock(live.elapsed), L03Text.time.text(lang), onMap: true)
            stat(String(format: "%.2f", live.km), L03Text.km.text(lang), onMap: true)
            stat("\(live.lit.count)", L03Text.litBlocks.text(lang), onMap: true)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func stat(_ value: String, _ label: String, onMap: Bool) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.chein(.title3, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
            Text(label)
                .font(.chein(.caption))
                // Labels under the numbers on the glass card: full white, 70 % was too weak over the light map (review 12-22).
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: onMap ? CheinSpace.rowHeight + L03Measure.tight / 2 : CheinSpace.cta)
        .background(CheinColor.surface.opacity(onMap ? 0.28 : 0), in: CheinRadius.continuous(CheinRadius.card))
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.primaryFill.opacity(0.14), lineWidth: 0.5))
    }

    private var chipBackground: some View {
        CheinRadius.continuous(CheinRadius.m)
            .fill(CheinColor.surface.opacity(0.62))
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
    }

    private var chips: some View {
        L03FlowRow(spacing: L03Measure.tight) {
                Button { openSheet(.people) } label: {
                    HStack(spacing: L03Measure.tight) {
                        HStack(spacing: -(L03Measure.tight / 2)) {
                            ForEach(L03Data.runners) { runner in
                                // Prototype ro-chip: 18 pt avatars, 1.5 pt dark ring, overlapping by 5.
                                L03Face(path: runner.avatar, size: CheinSpace.side + L03Measure.tight / 4, ring: CheinColor.surface, ringWidth: L03Measure.tight * 3 / 16)
                            }
                        }
                        Text(peopleChip)
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minHeight: CheinHit.minimum)
                    .background { chipBackground }
                }
                .buttonStyle(L03PressStyle())
                .accessibilityLabel(nearbyA11y)
                Button { mode = "challenge" } label: {
                    Text(challengeChip)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(live.challengeAccepted || shown == "challenge" ? CheinColor.primaryText : CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minHeight: CheinHit.minimum)
                        .background {
                            if live.challengeAccepted || shown == "challenge" {
                                CheinRadius.continuous(CheinRadius.m).fill(CheinColor.warning)
                            } else {
                                chipBackground
                            }
                        }
                }
                .buttonStyle(L03PressStyle())
                .accessibilityLabel((live.challengeAccepted || shown == "challenge" ? L03Text.challengeOn : L03Text.challenge).text(lang))
                .disabled(shown == "approx")
                if CheinData.samplesAllowed {
                    Button { mode = "event" } label: {
                        Text(L03Text.festival.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinRadius.s)
                            .frame(minHeight: CheinHit.minimum)
                            .background { chipBackground }
                    }
                    .buttonStyle(L03PressStyle())
                    .disabled(shown == "approx")
                }
                Button { openSheet(.list) } label: {
                    Label(L03Text.list.text(lang), systemImage: "line.3.horizontal.decrease")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minHeight: CheinHit.minimum)
                        .background { chipBackground }
                }
                .buttonStyle(L03PressStyle())
                .accessibilityLabel(L03Text.listSee.text(lang))
                if !live.visible {
                    Text(L03Text.hiddenChip.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.warning, in: CheinRadius.continuous(CheinRadius.m))
                }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var peopleChip: String {
        if L03Data.runners.count == 3 { return L03Text.nearbyThree.text(lang) }
        return lang == .en ? "\(L03Data.runners.count) \(L03Data.runners.count == 1 ? "person" : "people") nearby" : "附近 \(L03Data.runners.count) 人"
    }

    private var nearbyA11y: String {
        if L03Data.runners.count == 3 { return L03Text.nearbyThreeA11y.text(lang) }
        return lang == .en ? "\(L03Data.runners.count) \(L03Data.runners.count == 1 ? "explorer" : "explorers") nearby" : "附近 \(L03Data.runners.count) 位探索者"
    }

    private var challengeChip: String {
        if shown == "challenge" || live.challengeAccepted {
            return "⏱ " + L03Data.countdown(live.challengeLeft)
        }
        return "⏱ " + L03Text.challenge.text(lang)
    }

    private var permissionBox: some View {
        VStack(spacing: CheinSpace.cardGap) {
            RoamStatusPanel(onPermission: {
                chrome.ask(L03Dialog(title: L03Text.allowTitle, message: L03Text.allowRoam, confirm: L03Text.allow, destructive: false) {
                    mode = "normal"
                })
            })
        }
    }

    @ViewBuilder private var cardOverlay: some View {
        let bottom = shown == "challenge" || shown == "reward" || shown == "nearby"
        if bottom || shown == "recover" || shown == "event" || shown == "bg-denied" || shown == "approx" {
            GeometryReader { area in
                // zz-roam-opt.js positions these panels against the full map.
                let top: CGFloat = shown == "recover" ? area.size.height * 0.3 : shown == "event" ? 170.0 : 186.0
                ViewThatFits(in: .vertical) {
                    overlayCard.fixedSize(horizontal: false, vertical: true)
                    ScrollView { overlayCard }
                }
                .frame(maxHeight: .infinity, alignment: bottom ? .bottom : .top)
                .padding(.top, bottom ? 110 : top)
                .padding(.bottom, 150)
            }
            .ignoresSafeArea(.container, edges: .vertical)
        }
    }

    @ViewBuilder private var overlayCard: some View {
        switch shown {
        case "recover": recoverCard
        case "bg-denied": backgroundCard
        case "approx": approxCard
        case "challenge": challengeCard
        case "event":
            if CheinData.samplesAllowed { eventCard }
        case "reward": rewardCard
        case "nearby": nearbyCard
        default: EmptyView()
        }
    }

    private var cardActions: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: L03Measure.tight))
            : AnyLayout(HStackLayout(spacing: CheinSpace.cardGap))
    }

    private var recoverCard: some View {
        card(title: L03Text.recoverTitle.text(lang), detail: L03Text.recoverMsg.text(lang)) {
            cardActions {
                CheinButton(L03Text.endSave.text(lang), kind: .secondary) {
                    chrome.ask(L03Dialog(title: L03Text.recoverEndTitle, message: L03Text.recoverEndMsg, confirm: L03Text.endSave, destructive: false) {
                        live.progress = 0
                        live.elapsed = 0
                        live.lit = []
                        live.arrived = []
                        live.done = []
                        live.waiting = nil
                        mode = "normal"
                    })
                }
                CheinButton(L03Text.resume.text(lang)) { mode = "normal" }
            }
        }
    }

    private var backgroundCard: some View {
        card(title: L03Text.bgTitle.text(lang), detail: L03Text.bgMsg.text(lang)) {
            cardActions {
                CheinButton(L03Text.fine.text(lang), kind: .secondary) { mode = "normal" }
                CheinButton(L03Text.goSettings.text(lang)) {
                    chrome.ask(L03Dialog(title: L03Text.settingsTitle, message: L03Text.settingsMsg, confirm: L03Text.goSettings, destructive: false) {
                        mode = "normal"
                    })
                }
            }
        }
    }

    private var approxCard: some View {
        card(title: L03Text.approxTitle.text(lang), detail: L03Text.approxMsg.text(lang)) {
            CheinButton(L03Text.precise.text(lang)) {
                chrome.ask(L03Dialog(title: L03Text.preciseTitle, message: L03Text.allowRoam, confirm: L03Text.allow, destructive: false) {
                    mode = "normal"
                })
            }
        }
    }

    private var challengeCard: some View {
        card(title: L03Text.challengeTitle.text(lang), detail: L03Text.challengeMsg.text(lang)) {
            progressBar(Double(900 - live.challengeLeft) / 900)
            cardActions {
                CheinButton(live.challengeAccepted ? L03Text.collapse.text(lang) : L03Text.notNow.text(lang), kind: .secondary) { mode = "normal" }
                CheinButton(live.challengeAccepted ? L03Text.getDirections.text(lang) : L03Text.acceptChallenge.text(lang), haptic: .light) {
                    if live.challengeAccepted {
                        chrome.say(L03Text.walkingOpened, lang)
                    } else {
                        live.challengeAccepted = true
                        mode = "normal"
                        chrome.say(L03Text.challengeStart, lang)
                    }
                }
            }
        }
    }

    private var eventCard: some View {
        card(title: L03Text.eventTitle.text(lang), detail: L03Text.eventMsg.text(lang)) {
            progressBar(0.68)
            VStack(spacing: 0) {
                ForEach(Array(L03Data.eventTasks.enumerated()), id: \.offset) { index, task in
                    HStack(spacing: 10) {
                        Image(systemName: live.eventDone[index] ? "checkmark.circle.fill" : "circle")
                            .font(.chein(.title2))
                            .foregroundStyle(live.eventDone[index] ? CheinColor.success : CheinColor.textSecondary)
                        Text(task.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: L03Measure.tight)
                        if !live.eventDone[index] {
                            Button {
                                live.eventDone[index] = true
                                chrome.say(L03Text.taskDone, lang)
                            } label: {
                                Text(L03Text.goFinish.text(lang))
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinColor.accent)
                                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .trailing)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(L03PressStyle())
                        }
                    }
                    .frame(minHeight: CheinHit.minimum)
                    .overlay(alignment: .top) {
                        Rectangle().fill(CheinColor.textPrimary.opacity(0.1)).frame(height: 0.5)
                    }
                }
            }
            cardActions {
                CheinButton(L03Text.collapse.text(lang), kind: .secondary) { mode = "normal" }
                CheinButton(L03Text.eventPage.text(lang)) { chrome.go(CheinLink.to("official-detail")) }
            }
        }
    }

    private var rewardCard: some View {
        card(title: rewardTitle, detail: L03Text.pickOne.text(lang)) {
            HStack(spacing: L03Measure.tight) {
                ForEach(L03Data.rewards) { reward in
                    Button {
                        live.rewardID = reward.id
                    } label: {
                        VStack(spacing: L03Measure.tight) {
                            Text(reward.mark)
                                .font(.chein(.title2))
                            Text(reward.title.text(lang))
                                .font(.chein(.caption, weight: .semibold))
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                        .padding(L03Measure.tight)
                        .background(live.rewardID == reward.id ? CheinColor.accent.opacity(0.35) : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                        .overlay {
                            if live.rewardID == reward.id {
                                CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.accent, lineWidth: 2)
                            }
                        }
                        .scaleEffect(live.rewardID == reward.id ? 1.04 : 1)
                        .animation(reduceMotion ? nil : CheinMotion.pop, value: live.rewardID)
                    }
                    .buttonStyle(L03PressStyle())
                    .accessibilityLabel(reward.title.text(lang))
                }
            }
            CheinButton(L03Text.acceptReward.text(lang), haptic: .light) {
                let picked = L03Data.rewards.first { $0.id == live.rewardID }
                // Prototype toasts the chosen tile's whole text: mark + title ("已收下 · ✦城币 +20").
                let title = picked.map { $0.mark + $0.title.text(lang) } ?? ""
                chrome.say(L03Text.acceptedPrefix.text(lang) + title)
                mode = "normal"
            }
        }
    }

    private var rewardTitle: String {
        let name = L03Data.poi(live.lastFind).name.text(lang)
        return lang == .en ? "Discovered \(name). \(L03Text.pickReward.text(lang))" : "发现了 \(name)，\(L03Text.pickReward.text(lang))"
    }

    private var nearbyCard: some View {
        card(title: nearbyA11y, detail: L03Text.fuzz.text(lang)) {
            ForEach(L03Data.runners) { runner in
                runnerRow(runner)
            }
        }
    }

    private func runnerRow(_ runner: L03Runner) -> some View {
        HStack(spacing: CheinSpace.cardGap) {
            L03Face(path: runner.avatar, size: CheinSpace.sectionTop)
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(runner.name.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                Text(lang == .en ? "\(runner.note.text(lang)) · lit up \(runner.pct)%" : "\(runner.note.text(lang)) · 点亮 \(runner.pct)%")
                    .font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: L03Measure.tight)
            Button(live.greeted.contains(runner.id) ? L03Text.saidHi.text(lang) : L03Text.sayHi.text(lang)) {
                greet(runner.id)
            }
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(minHeight: CheinHit.minimum)
            .padding(.horizontal, CheinSpace.side)
            .background(CheinColor.secondaryFill, in: Capsule())
            .buttonStyle(L03PressStyle())
            .disabled(live.greeted.contains(runner.id))
        }
    }

    private var dock: some View {
        let paused = live.paused || shown == "approx"
        let arrival = shown == "approx" ? nil : live.waiting
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            if let arrival {
                arrive(arrival)
            }
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: L03Measure.tight) {
                    HStack(spacing: L03Measure.tight) {
                        Circle()
                            .fill(paused ? CheinColor.textTertiary : CheinColor.textPrimary)
                            .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                            .opacity(paused || reduceMotion ? 1 : (livePulse ? 1 : 0.35))
                            .onAppear {
                                guard !reduceMotion else { return }
                                withAnimation(CheinMotion.glass.repeatForever(autoreverses: true)) {
                                    livePulse = true
                                }
                            }
                        Text(paused ? L03Text.paused.text(lang) : L03Text.liveChip.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(paused ? CheinColor.textSecondary : CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.vertical, 6)
                    .background(paused ? CheinColor.secondaryFill : CheinColor.textPrimary.opacity(0.07), in: Capsule())
                    Text(nextLine)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                L03RoundButton(symbol: "xmark", label: L03Text.end.text(lang), danger: true) { askEnd(L03Text.endSaved) }
                L03RoundButton(symbol: paused ? "play" : "pause.fill", label: paused ? L03Text.play.text(lang) : L03Text.pause.text(lang), primary: true, prominent: true) {
                    live.paused.toggle()
                    chrome.say(live.paused ? L03Text.pausedRec : L03Text.resume, lang)
                }
                .disabled(shown == "approx")
            }
            .frame(minHeight: L03Measure.thumb)
        }
        // The empty arrival slot in the prototype still reserves the dock's 12 pt gap.
        .padding(.top, arrival == nil ? CheinRadius.s : 0)
        .padding(14)
        .background(CheinColor.surface.opacity(0.64), in: CheinRadius.continuous(32))
        .background(.regularMaterial, in: CheinRadius.continuous(32))
        .overlay(CheinRadius.continuous(32).strokeBorder(CheinColor.primaryFill.opacity(0.14), lineWidth: 0.5))
        .padding(.horizontal, CheinRadius.s)
    }

    private var nextLine: String {
        if let id = live.nextID() {
            return L03Text.next.text(lang) + L03Data.poi(id).name.text(lang)
        }
        return L03Text.almost.text(lang)
    }

    private func arrive(_ id: String) -> some View {
        let poi = L03Data.poi(id)
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                // `.§arr .ic`: a 40 pt icon tile with the pin, in the kit's tile grey (pictures 27: the glyph stood bare,
                // the dark seal fill did not show on the card).
                Image(systemName: "mappin")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(CheinPaper.leadWell, in: CheinRadius.continuous(CheinRadius.s))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                    Text(lang == .en ? "Arrived at \(poi.name.text(lang))" : "到达 \(poi.name.text(lang))")
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(poi.sub.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            // Prototype `.§arracts`: 稍后 flex 1, 打卡 flex 2, both 52 tall.
            GeometryReader { row in
                let unit: CGFloat = max(0, row.size.width - 10) / 3
                HStack(spacing: 10) {
                    CheinButton(L03Text.later.text(lang), kind: .secondary) {
                        live.waiting = nil
                        chrome.say(L03Text.laterToast, lang)
                    }
                    .frame(width: unit)
                    L03SealHoldButton(title: L03Text.checkShort.text(lang), plain: true) { beginSeal(id) }
                        .frame(width: unit * 2)
                }
            }
            .frame(height: CheinSpace.cta)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.primaryFill.opacity(0.08), in: CheinRadius.continuous(CheinRadius.card))
        .transition(.offset(y: 30).combined(with: .opacity))
    }

    private var topBar: some View {
        HStack {
            L03GlassButton(symbol: "chevron.left", label: L03Text.back.text(lang)) {
                chrome.ask(L03Dialog(title: L03Text.leaveTitle, message: L03Text.leaveMsg, confirm: L03Text.leave, destructive: false) {
                    chrome.pop()
                })
            }
            Spacer()
            L03GlassButton(symbol: "ellipsis", label: L03Text.more.text(lang)) { openMore() }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var controls: some View {
        VStack(alignment: .trailing, spacing: 0) {
            topBar
            HStack {
                Spacer()
                VStack(spacing: 10) {
                    L03GlassButton(symbol: "checkmark.shield.fill", label: (sharing ? L03Text.manageA11y : L03Text.safetyA11y).text(lang), lit: sharing) { openSheet(.safety) }
                    L03GlassButton(symbol: "map", label: L03Text.layers.text(lang)) { openSheet(.layers) }
                    L03GlassButton(symbol: "safari", label: L03Text.locate.text(lang)) {
                        dimDot = true
                        chrome.say(L03Text.backHere, lang)
                        Task {
                            try? await Task.sleep(for: .milliseconds(220))
                            dimDot = false
                        }
                    }
                    if CheinCityStampGate.isOpen {
                        L03GlassButton(symbol: "camera", label: L03Text.shoot.text(lang)) { chrome.go(CheinLink.to("city-stamp"), state: "cam") }
                    }
                    Button {
                        speedTaps += 1
                        live.speed = live.speed >= 4 ? 1 : live.speed * 2
                    } label: {
                        Text("\(live.speed)×")
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .buttonStyle(L03PressStyle())
                    .accessibilityLabel(L03Text.speedUp.text(lang))
                    .cheinHaptic(.selection, trigger: speedTaps)
                }
            }
            // Prototype `.§side`: top 200 → 94 under the 44 pt top bar.
            .padding(.top, 94)
            .padding(.trailing, CheinSpace.side)
            Spacer(minLength: 0)
        }
    }

    private var recap: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L03ReplayBlock(
                    record: L03ReplayRecord(title: L03ReplayText.title.text(lang), when: L03ReplayText.today.text(lang), km: 3.2, mins: 58, stamps: 3, pct: 13.4, glyph: "游")
                ) { openSheet(.shareMenu) }
                .onGeometryChange(for: Bool.self) { proxy in
                    // proto.js bindHeroTitle uses the default threshold for this clear bar.
                    proxy.frame(in: .named("recapScroll")).minY < -200
                } action: { showRecapTitle = $0 }
                ZStack(alignment: .bottom) {
                    L03Map(lit: recapLit, showRoute: true, routeProgress: 1, pins: L03Data.livePOIs.map(L03Data.poi), done: recapDone, viewport: L03Viewport(x: 0.1, y: 0.275, w: 0.8, h: 0.59), onPin: { openSheet(.poi($0.id)) })
                        .frame(height: L03Measure.recapMap)
                    LinearGradient(colors: [.clear, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                        .frame(height: CheinSpace.rowHeight + CheinSpace.titleToContent)
                        .allowsHitTesting(false)
                }
                VStack(alignment: .leading, spacing: 0) {
                VStack(spacing: CheinSpace.cardGap) {
                    HStack(spacing: L03Measure.tight) {
                        Image(systemName: "checkmark")
                            .font(.chein(.caption, weight: .bold))
                        Text(L03Text.routeDone.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(CheinColor.success)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.success.opacity(0.16), in: Capsule())
                    (Text("3.2").font(.chein(.largeTitle, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                        + Text(" km").font(.chein(.body)).foregroundStyle(CheinColor.textTertiary))
                        .italic()
                    Text(L03Text.depart.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, -CheinSpace.titleToContent)
                HStack(spacing: 0) {
                    recapStat(L03Data.recapClock(live.elapsed), L03Text.duration.text(lang))
                    recapStat("\(recapLit.count)", L03Text.litBlocks.text(lang))
                    recapStat("\(recapDone.count)", L03Text.stamps.text(lang))
                }
                .padding(.vertical, CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
                L03SectionTitle(text: L03Text.litSection.text(lang), prominent: true)
                chipWrap(L03Data.names(in: recapLit, lang: lang))
                L03SectionTitle(text: L03Text.collected.text(lang), prominent: true)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.cardGap) {
                        ForEach(Array(recapDone.sorted().enumerated()), id: \.element) { index, id in
                            let poi = L03Data.poi(id)
                            Button { chrome.go(CheinLink.to("poi-detail"), params: ["id": id]) } label: {
                                VStack(spacing: L03Measure.tight) {
                                    Text(String(poi.name.zh.prefix(2)))
                                        .font(.chein(.body, weight: .bold))
                                        .foregroundStyle(CheinColor.primaryText)
                                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                                        .background(CheinColor.primaryFill, in: Circle())
                                        .overlay(Circle().stroke(CheinColor.primaryText, lineWidth: L03Measure.tight / 2))
                                        .rotationEffect(.degrees(reduceMotion ? 0 : -12))
                                    Text(poi.name.text(lang))
                                        .font(.chein(.footnote))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .multilineTextAlignment(.center)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(minWidth: CheinSpace.rowHeight + CheinSpace.side)
                            }
                            .buttonStyle(L03PressStyle())
                            .l03Settle(stagger: 0.1 * Double(index))
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                L03SectionTitle(text: L03Text.reward.text(lang), prominent: true)
                Button { chrome.go(CheinLink.to("p3-badge-wall")) } label: {
                    HStack(spacing: CheinSpace.cardGap) {
                        L03HexBadge(symbol: "star.fill", gold: true)
                        VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                            Text(L03Text.stroller.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                            Text(L03Text.strollerSub.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: L03Measure.tight)
                    }
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(L03PressStyle())
                .padding(.horizontal, CheinSpace.side)
                if typeSize.isAccessibilitySize { recapActions }
                }
                .modifier(L03Rise())
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !typeSize.isAccessibilitySize {
                // The recap's `.cta` bar: the kit fade, over the bar's own 18 pt top padding.
                recapActions
                    .cheinBottomFade(overlapping: 18)
            }
        }
        .coordinateSpace(name: "recapScroll")
        .navigationTitle(showRecapTitle ? L03Text.thisRoam.text(lang) : "")
        #if os(iOS)
        .toolbarBackground(showRecapTitle ? .automatic : .hidden, for: .navigationBar)
        #endif
        .l03InlineNav()
        .l03HideSystemBack()
        .toolbar {
            ToolbarItem(placement: .l03Lead) {
                if !isRoot || chrome.canExit { CheinBackButton { chrome.pop() } }
            }
            ToolbarItem(placement: .l03Trail) {
                Button { openSheet(.shareCard) } label: {
                    Image(systemName: "square.and.arrow.up")
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .buttonStyle(L03PressStyle())
                .accessibilityLabel(L03Text.share.text(lang))
            }
        }
    }

    private var recapActions: some View {
        VStack(spacing: 10) {
            CheinButton(L03Text.shareCard.text(lang)) { openSheet(.shareCard) }
            HStack(spacing: 10) {
                CheinButton(L03Text.viewRecord.text(lang), kind: .secondary) { chrome.go(CheinLink.to("roam-record"), params: ["ts": "s1"]) }
                CheinButton(L03Text.done.text(lang), kind: .secondary) {
                    live.progress = 0
                    live.elapsed = 0
                    live.lit = []
                    live.arrived = []
                    live.done = []
                    live.finished = false
                    live.paused = false
                    live.waiting = nil
                    if let rootTab { rootTab("roam", nil, nil) }
                    else { chrome.go(CheinLink.to("roam")) }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 18)
    }

    private var recapLit: Set<String> { live.lit.isEmpty ? L03Data.litLive : live.lit }
    private var recapDone: Set<String> { live.done.isEmpty ? ["p1", "p2", "p3"] : live.done }

    private func recapStat(_ value: String, _ label: String) -> some View {
        VStack(spacing: L03Measure.tight / 2) {
            Text(value).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            Text(label).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    private func chipWrap(_ names: [String]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: CheinSpace.rowHeight * 2), spacing: L03Measure.tight)], alignment: .leading, spacing: L03Measure.tight) {
            ForEach(names, id: \.self) { name in
                Button {
                    chrome.say(name + L03Text.litSuffix.text(lang))
                } label: {
                    Text(name)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 14)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.surface, in: Capsule())
                }
                .buttonStyle(L03PressStyle())
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func card<Content: View>(title: String, detail: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(title)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(detail)
                    .font(.chein(.footnote))
                    .foregroundStyle(shown == "approx" ? CheinColor.textPrimary.opacity(0.7) : CheinColor.textSecondary)
                    .lineSpacing(shown == "approx" ? 2 : 0)
                    .padding(.vertical, shown == "approx" ? 2 : 0)
            }
            .fixedSize(horizontal: false, vertical: true)
            content()
        }
        .padding(CheinSpace.side + (shown == "approx" ? 1 : 0))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .overlay {
            if shown == "approx" {
                CheinRadius.continuous(CheinRadius.card)
                    .strokeBorder(CheinColor.primaryFill.opacity(0.14), lineWidth: 0.5)
                    .allowsHitTesting(false)
            }
        }
        .padding(.horizontal, CheinRadius.s)
        .modifier(L03Rise())
    }

    private func progressBar(_ amount: Double) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.secondaryFill)
                Capsule()
                    .fill(LinearGradient(colors: [CheinColor.accent, CheinColor.success], startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * CGFloat(max(0, min(1, amount))))
            }
        }
        .frame(height: L03Measure.tight)
    }

    private func stampView(_ poi: L03POI) -> some View {
        ZStack {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
            L03StampPop { VStack(spacing: L03Measure.tight) {
                Text(poi.name.text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("CHEIN · 12.11")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
            }
            .padding(CheinSpace.side)
            .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
            .background(CheinColor.primaryFill, in: Circle())
            .overlay(Circle().strokeBorder(CheinColor.primaryText, style: StrokeStyle(lineWidth: L03Measure.tight / 2, dash: [1, 0])))
            .overlay(Circle().stroke(CheinColor.primaryText, lineWidth: L03Measure.tight / 4).padding(L03Measure.tight / 2))
            }
        }
        .allowsHitTesting(false)
    }

    private func openSheet(_ next: SessionSheet) {
        if sheet == nil { sheet = next } else { cover = next }
    }

    private func closeSheet() {
        if cover != nil { cover = nil } else { sheet = nil }
    }

    private func closeAllSheets() {
        cover = nil
        sheet = nil
    }

    @ViewBuilder private func sheetBody(_ item: SessionSheet) -> some View {
        switch item {
        case .layers: layersSheet
        case .safety: safetySheet
        case .people: peopleSheet
        case .list: listSheet
        case .shareCard: shareSheet
        case .shareMenu:
            shareMenuSheet
        case .poi(let id):
            if shown == "recap" {
                L03SpotSheet(poi: L03Data.poi(id), onClose: { closeSheet() }, onLeave: { closeAllSheets() })
            } else {
                L03SpotSheet(poi: L03Data.poi(id), session: true, arrived: live.arrived.contains(id), checked: live.done.contains(id), approximate: shown == "approx", meters: L03Data.meters(progress: live.progress, along: L03Data.poi(id).along), onCheckIn: { beginSeal(id) }, onClose: { closeSheet() }, onLeave: { closeAllSheets() })
            }
        case .runner(let id):
            runnerSheet(L03Data.runners.first { $0.id == id } ?? L03Data.runners[0])
        }
    }

    private var shareMenuSheet: some View {
        let actions: [(CheinCopy, String, CheinCopy)] = [
            (L03Text.wechatFriend, "bubble.left", L03Text.sentWechat),
            (L03Text.moments, "sparkles", L03Text.sharedMoments),
            (L03Text.copyLink, "link", L03Text.copiedLink),
            (L03Text.makePoster, "camera", L03Text.posterReady),
            (L03Text.saveImage, "arrow.down", L03Text.savedAlbum)
        ]
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if !CheinData.samplesAllowed {
                // Release and live sessions: the system share sheet and a real copy; the toast-only targets stay in previews.
                CheinShareTargets(title: L03Text.brand.text(lang), text: L03Text.brand.text(lang), link: CheinShareLink.link()) {
                    closeAllSheets()
                    chrome.say(CheinShareTargets.copied, lang)
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                        ForEach(Array(actions.enumerated()), id: \.offset) { _, action in
                            Button {
                                closeAllSheets()
                                chrome.say(action.2, lang)
                            } label: {
                                VStack(spacing: L03Measure.tight) {
                                    Image(systemName: action.1)
                                        .font(.chein(.body, weight: .semibold))
                                        .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                                    Text(action.0.text(lang))
                                        .font(.chein(.caption))
                                        .foregroundStyle(CheinColor.textSecondary)
                                        .multilineTextAlignment(.center)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(width: CheinSpace.rowHeight)
                                }
                                .frame(minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(L03PressStyle())
                            .foregroundStyle(CheinColor.textPrimary)
                        }
                    }
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .l03SheetBody(L03Text.share.text(lang)) { closeSheet() }
    }

    private var layersSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            layerRow(L03Text.fog.text(lang), on: Binding(get: { live.layers.fog }, set: { live.layers.fog = $0; chrome.say($0 ? L03Text.showFog : L03Text.hideFog, lang) }))
            layerRow(L03Text.pins.text(lang), on: Binding(get: { live.layers.pins }, set: { live.layers.pins = $0; chrome.say($0 ? L03Text.showPins : L03Text.hidePins, lang) }))
            layerRow(L03Text.names.text(lang), on: Binding(get: { live.layers.labels }, set: { live.layers.labels = $0; chrome.say($0 ? L03Text.showNames : L03Text.hideNames, lang) }))
            layerRow(L03Text.route.text(lang), on: Binding(get: { live.layers.route }, set: { live.layers.route = $0; chrome.say($0 ? L03Text.showRouteLayer : L03Text.hideRouteLayer, lang) }))
            Text(L03Text.fogFoot.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .l03SheetBody(L03Text.layers.text(lang)) { closeSheet() }
    }

    private func layerRow(_ title: String, on: Binding<Bool>) -> some View {
        Toggle(isOn: on) {
            Text(title)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .toggleStyle(CheinToggleStyle())
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private var peopleSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                ForEach(L03Data.runners) { runner in
                    HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                        // Prototype ro-nearby sheet: 40 pt round avatar.
                        L03Face(path: runner.avatar, size: CheinSpace.side * 2 + CheinRadius.xs)
                        VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                            HStack(spacing: L03Measure.tight) {
                                Text(runner.name.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                                if runner.sameTeam {
                                    Text(L03Text.teammate.text(lang))
                                        .font(.chein(.caption, weight: .semibold))
                                        .foregroundStyle(CheinColor.success)
                                        .padding(.horizontal, CheinSpace.cardGap)
                                        .frame(minHeight: CheinSpace.titleToContent)
                                        .background(CheinColor.success.opacity(0.16), in: Capsule())
                                }
                            }
                            Text(lang == .en ? "\(runner.note.text(lang)) · lit up \(runner.pct)%" : "\(runner.note.text(lang)) · 点亮 \(runner.pct)%")
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: L03Measure.tight)
                        Button(live.greeted.contains(runner.id) ? L03Text.saidHi.text(lang) : L03Text.sayHi.text(lang)) { greet(runner.id) }
                            .font(.chein(.footnote, weight: .semibold))
                            .frame(minHeight: CheinHit.minimum)
                            .padding(.horizontal, CheinSpace.side)
                            .background(CheinColor.secondaryFill, in: Capsule())
                            .foregroundStyle(CheinColor.textPrimary)
                            .buttonStyle(L03PressStyle())
                            .disabled(live.greeted.contains(runner.id))
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                Toggle(isOn: $live.visible) {
                    VStack(alignment: .leading) {
                        Text(L03Text.visible.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                        Text(L03Text.visibleSub.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .toggleStyle(CheinToggleStyle())
                .onChange(of: live.visible) { _, on in
                    chrome.say(on ? L03Text.visibleOn : L03Text.visibleOff, lang)
                }
            }
            .padding(CheinSpace.side)
        }
        .l03SheetBar(L03Text.explorers.text(lang)) { closeSheet() }
    }

    private func runnerSheet(_ runner: L03Runner) -> some View {
        VStack(spacing: CheinSpace.cardGap) {
            // Prototype ro-runner sheet: 72 pt round avatar.
            L03Face(path: runner.avatar, size: L03Measure.thumb)
            Text(runner.note.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                stat("\(runner.pct)%", L03Text.cityLit.text(lang), onMap: false)
                stat(String(format: "%.1f", runner.km), L03Text.kmToday.text(lang), onMap: false)
            }
            HStack(spacing: CheinSpace.cardGap) {
                CheinButton(L03Text.profile.text(lang), kind: .secondary) {
                    closeAllSheets()
                    chrome.go(CheinLink.to("friend-profile"), params: ["name": runner.name.zh])
                }
                CheinButton(live.greeted.contains(runner.id) ? L03Text.saidHi.text(lang) : L03Text.sayHiWave.text(lang), enabled: !live.greeted.contains(runner.id), disabledReason: live.greeted.contains(runner.id) ? L03Text.saidHi.text(lang) : nil) {
                    greet(runner.id)
                }
            }
            Text(L03Text.hiNote.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .l03SheetBody(runner.name.text(lang)) { closeSheet() }
    }

    private var listSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L03MapList(pois: L03Data.livePOIs.map(L03Data.poi), status: { poi in
                    if live.done.contains(poi.id) { return L03Text.checked.text(lang) }
                    if live.arrived.contains(poi.id) {
                        return (shown == "approx" ? L03Text.arrivedHere : L03Text.canCheck).text(lang)
                    }
                    return L03Text.notArrived.text(lang)
                }, done: live.done, runners: L03Data.runners, lit: live.lit) { poi in
                    openSheet(.poi(poi.id))
                }
            }
            .padding(CheinSpace.side)
        }
        .l03SheetBar(L03Text.mapContent.text(lang)) { closeSheet() }
    }

    private var shareSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            // Prototype §ticket: one dark card — map on top, title / date / stats / brand under it.
            VStack(alignment: .leading, spacing: 0) {
                L03Map(lit: recapLit, showLabels: false, showRoute: true, routeProgress: 1, viewport: L03Viewport(x: 0.1, y: 0.275, w: 0.8, h: 0.59))
                    .frame(height: L03Measure.hero)
                    .clipped()
                    .allowsHitTesting(false)
                VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                    Text(L03Data.choices[0].name.text(lang)).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                    Text(L03Text.cardDone.text(lang)).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                    HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side + L03Measure.tight) {
                        shareStat("3.2", "km")
                        shareStat("18%", L03Text.explore.text(lang))
                        shareStat("4", L03Text.places.text(lang))
                    }
                    .padding(.top, L03Measure.tight)
                    Text(L03Text.brand.text(lang)).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                        .padding(.top, L03Measure.tight)
                }
                .padding(CheinSpace.cardGap + L03Measure.tight / 2)
            }
            .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.card))
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.textTertiary.opacity(0.5), lineWidth: 0.5))
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                // Nothing is written to Photos here, so the save stays in previews only.
                if CheinData.samplesAllowed {
                    L03IconButton(title: L03Text.saveAlbum.text(lang), symbol: "arrow.down", enabled: !savingCard) {
                        savingCard = true
                        Task {
                            try? await Task.sleep(for: .milliseconds(700))
                            savingCard = false
                            chrome.say(L03Text.savedAlbum, lang)
                        }
                    }
                }
                L03IconButton(title: L03Text.wechat.text(lang), symbol: "square.and.arrow.up", kind: .secondary) {
                    openSheet(.shareMenu)
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .l03SheetBody(L03Text.shareCard.text(lang)) { closeSheet() }
    }

    private func shareStat(_ value: String, _ label: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: L03Measure.tight / 2) {
            Text(value)
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Text(label)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }


    private var nightContacts: [(name: CheinCopy, sub: CheinCopy)] {
        [
            (CheinCopy(zh: "阿柚", en: "Ayou"), L03Text.clubNight),
            (CheinCopy(zh: "林野", en: "Lin Ye"), L03Text.walksOften),
            (L03Text.mum, L03Text.emergency),
            (CheinCopy(zh: "老周", en: "Lao Zhou"), L03Text.clubHost)
        ]
    }

    private var durationNote: String {
        switch duration {
        case 0: L03Text.durArrive.text(lang)
        case 1: L03Text.durHour.text(lang)
        default: L03Text.durUntil.text(lang)
        }
    }

    private var previewBody: String {
        var parts = [L03Text.previewLead.text(lang)]
        if seeETA { parts.append(L03Text.previewETA.text(lang)) }
        if seeBattery { parts.append(L03Text.previewBattery.text(lang)) }
        return lang == .en ? parts.joined(separator: " ") : parts.joined()
    }

    private var safetySheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                if sessionPage == nil {
                    if sharing { sharingManage } else { sharingForm }
                    sosBlock
                } else {
                    Text(lang == .en ? "This page can’t share your live route or call for help." : "此页面无法共享实时路线或发起求助。")
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .accessibilityIdentifier("roam.safety.unavailable")
                }
            }
            .padding(CheinSpace.side)
        }
        .l03SheetBar((sharing ? L03Text.sharingNow : L03Text.nightTitle).text(lang)) { closeSheet() }
    }

    private var sharingForm: some View {
        let spans = [L03Text.untilArrive, L03Text.oneHour, L03Text.untilStop]
        let who = nightContacts.isEmpty ? "" : nightContacts[min(contact, nightContacts.count - 1)].name.text(lang)
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            VStack(spacing: CheinSpace.cardGap) {
                Image(systemName: "shield")
                    .font(.chein(.title2, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                Text(L03Text.nightHead.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L03Text.nightBody.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(L03Text.shareWith.text(lang)).font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
            if nightContacts.isEmpty {
                Text(L03Text.noFriends.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                CheinButton(L03Text.addContact.text(lang), kind: .secondary) {
                    closeAllSheets()
                    chrome.go(CheinLink.to("im-new"))
                }
            } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                    ForEach(Array(nightContacts.enumerated()), id: \.offset) { index, person in
                        Button { contact = index } label: {
                            VStack(spacing: L03Measure.tight) {
                                Text(String(person.name.zh.prefix(1)))
                                    .font(.chein(.body, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                    .background(CheinColor.secondaryFill, in: Circle())
                                    .overlay(Circle().stroke(CheinColor.textPrimary, lineWidth: contact == index ? L03Measure.tight / 4 : 0))
                                    .overlay(alignment: .bottomTrailing) {
                                        if contact == index {
                                            Image(systemName: "checkmark")
                                                .font(.chein(.caption, weight: .bold))
                                                .foregroundStyle(CheinColor.primaryText)
                                                .frame(width: CheinSpace.titleToContent - L03Measure.tight / 4, height: CheinSpace.titleToContent - L03Measure.tight / 4)
                                                .background(CheinColor.primaryFill, in: Circle())
                                                .overlay(Circle().stroke(CheinColor.ground, lineWidth: L03Measure.tight / 4))
                                        }
                                    }
                                Text(person.name.text(lang))
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(person.sub.text(lang))
                                    .font(.chein(.caption))
                                    .foregroundStyle(CheinColor.textTertiary)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(minWidth: CheinHit.minimum)
                        }
                        .buttonStyle(L03PressStyle())
                    }
                    Button {
                        closeAllSheets()
                        chrome.go(CheinLink.to("im-new"))
                    } label: {
                        VStack(spacing: L03Measure.tight) {
                            Image(systemName: "plus")
                                .font(.chein(.body, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                .background(CheinColor.secondaryFill, in: Circle())
                            Text(L03Text.more.text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                            Text(L03Text.contactsBook.text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(minWidth: CheinHit.minimum)
                    }
                    .buttonStyle(L03PressStyle())
                }
            }
            }
            }
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(L03Text.howLong.text(lang)).font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
            HStack(spacing: L03Measure.tight / 2) {
                ForEach(Array(spans.enumerated()), id: \.offset) { index, span in
                    Button { duration = index } label: {
                        Text(span.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(duration == index ? CheinColor.primaryText : CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .padding(.horizontal, L03Measure.tight)
                            .background {
                                if duration == index { Capsule().fill(CheinColor.primaryFill) }
                            }
                    }
                    .buttonStyle(L03PressStyle())
                }
            }
            .padding(L03Measure.tight / 2)
            .background(CheinColor.secondaryFill, in: Capsule())
            Text(durationNote)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(L03Text.theySee.text(lang)).font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
            seeRow(L03Text.seeRoute.text(lang), symbol: "point.topleft.down.to.point.bottomright.curvepath", sub: L03Text.seeRouteSub.text(lang), locked: true, on: .constant(true))
            seeRow(L03Text.battery.text(lang), symbol: "battery.100", sub: L03Text.batterySub.text(lang), locked: false, on: $seeBattery)
            seeRow(L03Text.eta.text(lang), symbol: "clock", sub: L03Text.etaSub.text(lang), locked: false, on: $seeETA)
            }
            if !nightContacts.isEmpty {
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                Text(String(who.prefix(1)))
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.titleToContent + CheinRadius.xs, height: CheinSpace.titleToContent + CheinRadius.xs)
                    .background(CheinColor.secondaryFill, in: Circle())
                VStack(alignment: .leading, spacing: L03Measure.tight) {
                    Text(lang == .en ? "\(who) will receive" : "\(who) 会收到")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(previewBody)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            }
            L03IconButton(title: L03Text.startShare.text(lang), symbol: "arrow.up.right", enabled: !sharingBusy && !nightContacts.isEmpty, disabledReason: nightContacts.isEmpty ? L03Text.noFriends.text(lang) : nil, haptic: .light) {
                sharingBusy = true
                let name = who
                Task {
                    try? await Task.sleep(for: .milliseconds(700))
                    sharingBusy = false
                    guard !Task.isCancelled, sessionPage == nil else { return }
                    previewSharing = true
                    shareLeft = 60
                    let title = lang == .en ? "Sharing your live route with \(name)" : "正在与\(name)共享实时路线"
                    chrome.say(title + " " + L03Text.islandBody.text(lang))
                    closeAllSheets()
                }
            }
            Text(L03Text.privacyFoot.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        }
    }

    private var sharingManage: some View {
        let who = nightContacts[contact].name.text(lang)
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                    Text(String(who.prefix(1)))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.titleToContent * 2, height: CheinSpace.titleToContent * 2)
                        .background(CheinColor.secondaryFill, in: Circle())
                    VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                        HStack(spacing: L03Measure.tight) {
                            Circle().fill(CheinColor.success).frame(width: CheinRadius.xs, height: CheinRadius.xs)
                            Text(lang == .en ? "Sharing with \(who)" : "正在与\(who)共享")
                                .font(.chein(.body, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Text(lang == .en ? "\(who) viewed your route 2 min ago" : "\(who) 2 分钟前看过你的路线")
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if duration == 0 {
                    Text(L03Text.untilArriveBig.text(lang)).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                    Text(L03Text.afterArrive.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                } else if duration == 2 {
                    Text(L03Text.untilStopBig.text(lang)).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("\(shareLeft)").font(.chein(.largeTitle, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                    Text(L03Text.minLeft.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
                HStack(spacing: L03Measure.tight) {
                    Label(L03Text.seeRoute.text(lang), systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                    if seeBattery { Label(L03Text.battery.text(lang), systemImage: "battery.100") }
                    if seeETA { Label(L03Text.etaShort.text(lang), systemImage: "clock") }
                }
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.success.opacity(0.16), in: CheinRadius.continuous(CheinRadius.card))
            L03IconButton(title: L03Text.gotThere.text(lang), symbol: "checkmark", haptic: .light) {
                previewSharing = false
                closeAllSheets()
                chrome.say(lang == .en ? "Told \(who) you got there safely" : "已告诉\(who)：你安全到达了")
            }
            if duration == 1 {
                CheinButton(L03Text.addHalfHour.text(lang), kind: .secondary) {
                    shareLeft += 30
                    chrome.say(L03Text.extended, lang)
                }
            }
            L03DangerButton(L03Text.stopShare.text(lang)) {
                chrome.ask(L03Dialog(title: L03Text.stopShareTitle, message: L03Text.stopShareMsg, confirm: L03Text.stopShare, destructive: true) {
                    previewSharing = false
                    closeAllSheets()
                    chrome.say(lang == .en ? "Stopped sharing with \(who)" : "已停止与\(who)共享")
                })
            }
        }
    }

    private var sosBlock: some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(L03Text.danger.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.destructive).fixedSize(horizontal: false, vertical: true)
                Text(L03Text.dangerSub.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                chrome.ask(L03Dialog(title: L03Text.callTitle, message: L03Text.callMsg, confirm: L03Text.call, destructive: true) {
                    chrome.say(L03Text.calling, lang)
                })
            } label: {
                Text(L03Text.call.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    // The 110 button stays the strongest thing on the page: the solid red, a black label (8:1).
                    .foregroundStyle(CheinColor.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.destructive, in: Capsule())
            }
            .buttonStyle(L03PressStyle())
        }
        .padding(CheinSpace.side)
        .background(CheinColor.destructive.opacity(0.1), in: CheinRadius.continuous(CheinRadius.m))
    }

    private func seeRow(_ title: String, symbol: String, sub: String, locked: Bool, on: Binding<Bool>) -> some View {
        HStack(spacing: CheinSpace.cardGap) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.side * 2 + CheinRadius.xs, height: CheinSpace.side * 2 + CheinRadius.xs)
                .background(CheinColor.secondaryFill, in: Circle())
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(title).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                Text(sub).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: L03Measure.tight)
            if locked {
                HStack(spacing: L03Measure.tight / 2) {
                    Image(systemName: "lock.fill")
                    Text(L03Text.alwaysOn.text(lang))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
            } else {
                Toggle("", isOn: on)
                    .labelsHidden()
                    .toggleStyle(CheinToggleStyle())
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            }
        }
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func prepare() {
        guard !prepared else { return }
        prepared = true
        switch state {
        case "paused": live.paused = true
        case "arrived":
            live.progress = 0.37
            live.arrived = ["p1", "p2"]
            live.waiting = "p2"
        case "hidden": live.visible = false
        default: break
        }
        syncHold(shown)
    }

    private func syncHold(_ value: String) {
        live.approximate = value == "approx"
        live.held = Self.holds.contains(value)
        live.challengeLive = value == "challenge" || live.challengeAccepted
    }

    private func loop() async {
        var last = Date()
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
            let now = Date()
            let dt = min(0.1, now.timeIntervalSince(last))
            last = now
            let events = live.tick(dt: dt)
            if sharing, duration == 1 {
                shareAcc += dt
                while shareAcc >= 60, shareLeft > 0 {
                    shareAcc -= 60
                    shareLeft -= 1
                }
                if shareLeft <= 0 {
                    previewSharing = false
                    chrome.say(L03Text.shareHourEnd, lang)
                }
            }
            for event in events {
                if event == "done" {
                    chrome.say(L03Text.routeDone, lang)
                    try? await Task.sleep(for: .milliseconds(900))
                    mode = "recap"
                } else if let district = L03Data.districts.first(where: { $0.id == event }) {
                    chrome.say(L03Text.litUp.text(lang) + district.name.text(lang))
                }
            }
        }
    }

    private func checkIn(_ id: String) {
        guard live.checkIn(id) else { return }
        stamp = id
        stampTaps += 1
        Task {
            try? await Task.sleep(for: .milliseconds(1500))
            let name = L03Data.poi(id).name.text(lang)
            chrome.say(L03Text.stampPrefix.text(lang) + name + L03Text.stampSuffix.text(lang))
            stamp = nil
            try? await Task.sleep(for: .milliseconds(400))
            mode = "reward"
        }
    }

    /// The hold closed: play 落印, then the check-in lands (stamp, toast, reward chooser).
    private func beginSeal(_ id: String) {
        guard !live.approximate else {
            chrome.say(L03Text.approxMsg, lang)
            return
        }
        guard seal == nil else { return }
        closeAllSheets()
        sealing = id
        seal = L03SealRequest(
            glyph: "游",
            title: L03SealText.arriveTitle.text(lang),
            sub: L03Data.poi(id).name.text(lang),
            label: L03SealText.label.text(lang)
        )
    }

    private func greet(_ id: String) {
        guard !live.greeted.contains(id) else { return }
        live.greeted.insert(id)
        chrome.say(L03Text.saidHiToast, lang)
    }

    private func askEnd(_ message: CheinCopy) {
        chrome.ask(L03Dialog(title: L03Text.endTitle, message: message, confirm: L03Text.end, destructive: true) {
            live.finished = true
            mode = "recap"
        })
    }

    private func openMore() {
        chrome.showMenu(L03Menu(title: L03Text.more, items: [
            .init(title: L03Text.settings, destructive: false) { openSheet(.layers) },
            .init(title: L03Text.shareLive, destructive: false) {
                guard CheinAgeGate.enter(.publicLocationVisibility) else { return } // AgePolicy: no-op for adults
                openSheet(.safety)
            },
            .init(title: L03Text.endRoam, destructive: true) { askEnd(L03Text.endRecap) }
        ]))
    }
}
