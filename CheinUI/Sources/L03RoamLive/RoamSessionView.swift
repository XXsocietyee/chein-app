import SwiftUI
import CheinDesign

enum SessionSheet: Identifiable {
    case layers, safety, people, list, shareCard
    case poi(String), runner(String)
    var id: String {
        switch self {
        case .layers: "layers"
        case .safety: "safety"
        case .people: "people"
        case .list: "list"
        case .shareCard: "share"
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
    var state: String
    var isRoot: Bool
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var live = L03Live()
    @State private var mode: String?
    @State private var sheet: SessionSheet?
    @State private var prepared = false
    @State private var stamp: String?
    @State private var stampTaps = 0
    @State private var speedTaps = 0
    @State private var contact = 0
    @State private var duration = 0

    private var shown: String { mode ?? state }
    private static let holds: Set<String> = ["recover", "bg-denied", "approx", "signed-out", "recap"]

    var body: some View {
        Group {
            if shown == "signed-out" {
                L03StateBox(symbol: "person", title: L03Text.signInTitle.text(lang), detail: L03Text.signInDetail.text(lang), actionTitle: L03Text.signIn.text(lang)) {
                    chrome.go("login")
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(CheinColor.ground.ignoresSafeArea())
            } else if shown == "recap" {
                recap
            } else {
                liveMap
            }
        }
        .l03HideBar()
        .l03HideSystemBack()
        .sheet(item: $sheet) { item in
            sheetBody(item).l03DetentLarge(item.tall)
        }
        .onAppear(perform: prepare)
        .onChange(of: shown) { _, value in syncHold(value) }
        .onChange(of: live.challengeAccepted) { _, _ in syncHold(shown) }
        .task { await loop() }
        .cheinHaptic(.rigid, trigger: stampTaps)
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
                done: live.done,
                dot: shown == "no-permission" ? nil : dotPoint,
                runners: (live.visible && shown != "no-permission") ? L03Data.runners : [],
                onPin: { sheet = .poi($0.id) },
                onRunner: { sheet = .runner($0.id) }
            )
            .ignoresSafeArea()
            VStack(spacing: CheinSpace.cardGap) {
                hud
                chips
                if shown == "offline" {
                    L03Banner(text: L03Text.offlineTrack.text(lang))
                }
                if shown == "no-permission" {
                    permissionBox
                }
                overlayCard
                Spacer(minLength: 0)
                dock
            }
            .padding(.top, L03Measure.hudDrop)
            .padding(.bottom, CheinSpace.side)
            controls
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
            stat(L03Data.clock(live.elapsed), L03Text.time.text(lang))
            stat(String(format: "%.2f", live.km), L03Text.km.text(lang))
            stat("\(live.lit.count)", L03Text.litBlocks.text(lang))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: L03Measure.tight / 2) {
            Text(value)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Text(label)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: L03Measure.tight) {
                Button { sheet = .people } label: {
                    Text(peopleChip)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)
                Button { mode = "challenge" } label: {
                    Text(challengeChip)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(live.challengeAccepted || shown == "challenge" ? CheinColor.primaryText : CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(live.challengeAccepted || shown == "challenge" ? CheinColor.warning : CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(.plain)
                Button { mode = "event" } label: {
                    Text(L03Text.festival.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)
                Button { sheet = .list } label: {
                    Label(L03Text.list.text(lang), systemImage: "list.bullet")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L03Text.list.text(lang))
                if !live.visible {
                    Text(L03Text.hiddenChip.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.warning, in: Capsule())
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var peopleChip: String {
        lang == .en ? "Nearby \(L03Data.runners.count)" : "附近 \(L03Data.runners.count) 人"
    }

    private var challengeChip: String {
        if shown == "challenge" || live.challengeAccepted {
            return L03Data.countdown(live.challengeLeft)
        }
        return L03Text.challenge.text(lang)
    }

    private var permissionBox: some View {
        VStack(spacing: CheinSpace.cardGap) {
            L03StateBox(symbol: "location.slash", title: L03Text.locationOff.text(lang), detail: L03Text.locationFollow.text(lang), actionTitle: L03Text.goTurnOn.text(lang)) {
                chrome.ask(L03Dialog(title: L03Text.allowTitle, message: L03Text.allowRoam, confirm: L03Text.allow, destructive: false) {
                    mode = "normal"
                    chrome.say(L03Text.locationOn, lang)
                })
            }
        }
        .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder private var overlayCard: some View {
        switch shown {
        case "recover": recoverCard
        case "bg-denied": backgroundCard
        case "approx": approxCard
        case "challenge": challengeCard
        case "event": eventCard
        case "reward": rewardCard
        case "nearby": nearbyCard
        default: EmptyView()
        }
    }

    private var recoverCard: some View {
        card {
            Text(L03Text.recoverTitle.text(lang)).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
            Text(L03Text.recoverMsg.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: CheinSpace.cardGap) {
                CheinButton(L03Text.endSave.text(lang), kind: .secondary) {
                    chrome.ask(L03Dialog(title: L03Text.recoverEndTitle, message: L03Text.recoverEndMsg, confirm: L03Text.endSave, destructive: true) {
                        live.progress = 0
                        live.elapsed = 0
                        live.lit = []
                        live.arrived = []
                        mode = "normal"
                        chrome.say(L03Text.continueZero, lang)
                    })
                }
                CheinButton(L03Text.resume.text(lang)) { mode = "normal" }
            }
        }
    }

    private var backgroundCard: some View {
        card {
            Text(L03Text.bgTitle.text(lang)).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
            Text(L03Text.bgMsg.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: CheinSpace.cardGap) {
                CheinButton(L03Text.fine.text(lang), kind: .secondary) { mode = "normal" }
                CheinButton(L03Text.goSettings.text(lang)) {
                    chrome.ask(L03Dialog(title: L03Text.settingsTitle, message: L03Text.settingsMsg, confirm: L03Text.goSettings, destructive: false) {
                        mode = "normal"
                        chrome.say(L03Text.locationOn, lang)
                    })
                }
            }
        }
    }

    private var approxCard: some View {
        card {
            Text(L03Text.approxTitle.text(lang)).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
            Text(L03Text.approxMsg.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            CheinButton(L03Text.precise.text(lang)) {
                chrome.ask(L03Dialog(title: L03Text.preciseTitle, message: L03Text.allowRoam, confirm: L03Text.allow, destructive: false) {
                    mode = "normal"
                    chrome.say(L03Text.locationOn, lang)
                })
            }
        }
    }

    private var challengeCard: some View {
        card {
            Text(L03Text.challengeTitle.text(lang)).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
            Text(L03Text.challengeMsg.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            progressBar(live.challengeAccepted ? Double(900 - live.challengeLeft) / 900 : 0)
            HStack(spacing: CheinSpace.cardGap) {
                CheinButton(live.challengeAccepted ? L03Text.collapse.text(lang) : L03Text.notNow.text(lang), kind: .secondary) { mode = "normal" }
                CheinButton(live.challengeAccepted ? L03Text.getDirections.text(lang) : L03Text.acceptChallenge.text(lang), haptic: .success) {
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
        card {
            Text(L03Text.eventTitle.text(lang)).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
            Text(L03Text.eventMsg.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            progressBar(0.68)
            ForEach(Array(L03Data.eventTasks.enumerated()), id: \.offset) { index, task in
                HStack(spacing: CheinSpace.cardGap) {
                    Image(systemName: live.eventDone[index] ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(live.eventDone[index] ? CheinColor.success : CheinColor.textSecondary)
                    Text(task.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: L03Measure.tight)
                    if !live.eventDone[index] {
                        Button(L03Text.goFinish.text(lang)) {
                            live.eventDone[index] = true
                            chrome.say(L03Text.taskDone, lang)
                        }
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                        .buttonStyle(.plain)
                    }
                }
            }
            HStack(spacing: CheinSpace.cardGap) {
                CheinButton(L03Text.collapse.text(lang), kind: .secondary) { mode = "normal" }
                CheinButton(L03Text.eventPage.text(lang)) { chrome.go("official-detail") }
            }
        }
    }

    private var rewardCard: some View {
        card {
            Text(rewardTitle).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
            Text(L03Text.pickOne.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: L03Measure.tight) {
                ForEach(L03Data.rewards) { reward in
                    Button {
                        live.rewardID = reward.id
                    } label: {
                        VStack(spacing: L03Measure.tight) {
                            Image(systemName: reward.symbol)
                                .font(.chein(.title2))
                            Text(reward.title.text(lang))
                                .font(.chein(.caption, weight: .semibold))
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                        .padding(L03Measure.tight)
                        .background(live.rewardID == reward.id ? CheinColor.secondaryFill : CheinColor.ground, in: CheinRadius.continuous(CheinRadius.m))
                        .overlay {
                            if live.rewardID == reward.id {
                                CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.primaryFill, lineWidth: L03Measure.tight / 4)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(reward.title.text(lang))
                }
            }
            CheinButton(L03Text.acceptReward.text(lang), haptic: .success) {
                let title = L03Data.rewards.first { $0.id == live.rewardID }?.title.text(lang) ?? ""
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
        card {
            Text(lang == .en ? "\(L03Data.runners.count) explorers nearby" : "附近 \(L03Data.runners.count) 位探索者")
                .font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            Text(L03Text.fuzz.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            ForEach(L03Data.runners) { runner in
                runnerRow(runner)
            }
        }
    }

    private func runnerRow(_ runner: L03Runner) -> some View {
        HStack(spacing: CheinSpace.cardGap) {
            Text(runner.mark)
                .font(.chein(.footnote, weight: .bold))
                .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                .background(runner.sameTeam ? CheinColor.success : CheinColor.secondaryFill, in: Circle())
                .foregroundStyle(CheinColor.textPrimary)
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(runner.name.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                Text("\(runner.note.text(lang)) · \(runner.pct)%")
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
            .buttonStyle(.plain)
            .disabled(live.greeted.contains(runner.id))
        }
    }

    private var dock: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if let waiting = live.waiting {
                arrive(waiting)
            }
            HStack(spacing: CheinSpace.cardGap) {
                VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                    HStack(spacing: L03Measure.tight) {
                        Circle()
                            .fill(live.paused ? CheinColor.textTertiary : CheinColor.destructive)
                            .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                        Text(live.paused ? L03Text.paused.text(lang) : L03Text.liveChip.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(live.paused ? CheinColor.textSecondary : CheinColor.textPrimary)
                    }
                    Text(nextLine)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                L03RoundButton(symbol: "xmark", label: L03Text.end.text(lang), danger: true) { askEnd() }
                L03RoundButton(symbol: live.paused ? "play.fill" : "pause.fill", label: live.paused ? L03Text.play.text(lang) : L03Text.pause.text(lang), primary: true) {
                    live.paused.toggle()
                    chrome.say(live.paused ? L03Text.pausedRec : L03Text.resume, lang)
                }
            }
        }
        .padding(CheinSpace.side)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
        .padding(.horizontal, CheinSpace.side)
    }

    private var nextLine: String {
        if let id = live.nextID() {
            return L03Text.next.text(lang) + " · " + L03Data.poi(id).name.text(lang)
        }
        return L03Text.almost.text(lang)
    }

    private func arrive(_ id: String) -> some View {
        let poi = L03Data.poi(id)
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(lang == .en ? "Arrived at \(poi.name.text(lang))" : "到达 \(poi.name.text(lang))")
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(poi.sub.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: CheinSpace.cardGap) {
                CheinButton(L03Text.later.text(lang), kind: .secondary) {
                    live.waiting = nil
                    chrome.say(L03Text.laterToast, lang)
                }
                CheinButton(L03Text.checkShort.text(lang), haptic: .rigid) { checkIn(id) }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private var controls: some View {
        VStack {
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
            Spacer()
            HStack {
                Spacer()
                VStack(spacing: CheinSpace.cardGap) {
                    L03GlassButton(symbol: "shield", label: L03Text.safetyA11y.text(lang)) { sheet = .safety }
                    L03GlassButton(symbol: "map", label: L03Text.layers.text(lang)) { sheet = .layers }
                    L03GlassButton(symbol: "location", label: L03Text.locate.text(lang)) {
                        chrome.say(L03Text.backHere, lang)
                    }
                    L03GlassButton(symbol: "camera", label: L03Text.shoot.text(lang)) { chrome.go("city-stamp") }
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
                    .buttonStyle(.plain)
                    .accessibilityLabel(L03Text.speedUp.text(lang))
                    .cheinHaptic(.selection, trigger: speedTaps)
                }
                .padding(.trailing, CheinSpace.side)
                .padding(.bottom, CheinSpace.rowHeight + CheinSpace.cta)
            }
        }
        .padding(.top, CheinSpace.side)
    }

    private var recap: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L03Map(lit: recapLit, showRoute: true, routeProgress: 1, pins: L03Data.livePOIs.map(L03Data.poi), done: recapDone, viewport: L03Viewport(x: 0.1, y: 0.275, w: 0.8, h: 0.59))
                    .frame(height: L03Measure.mapBand)
                    .clipShape(CheinRadius.continuous(CheinRadius.card))
                Text(L03Text.routeDone.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.success, in: Capsule())
                Text("3.2")
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                + Text(" km").font(.chein(.body)).foregroundStyle(CheinColor.textSecondary)
                Text(L03Text.depart.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    recapStat(L03Data.recapClock(live.elapsed), L03Text.duration.text(lang))
                    recapStat("\(recapLit.count)", L03Text.litBlocks.text(lang))
                    recapStat("\(recapDone.count)", L03Text.stamps.text(lang))
                }
                L03SectionTitle(text: L03Text.litSection.text(lang))
                chipWrap(L03Data.names(in: recapLit, lang: lang))
                L03SectionTitle(text: L03Text.collected.text(lang))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.cardGap) {
                        ForEach(Array(recapDone), id: \.self) { id in
                            let poi = L03Data.poi(id)
                            Button { chrome.go("poi-detail") } label: {
                                VStack(spacing: L03Measure.tight) {
                                    Text(String(poi.name.zh.prefix(2)))
                                        .font(.chein(.body, weight: .bold))
                                        .foregroundStyle(CheinColor.sealInk)
                                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                                        .background(CheinColor.primaryFill, in: Circle())
                                    Text(poi.name.text(lang))
                                        .font(.chein(.footnote))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(minWidth: CheinSpace.rowHeight + CheinSpace.side)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L03SectionTitle(text: L03Text.reward.text(lang))
                Button { chrome.go("p3-badge-wall") } label: {
                    HStack(spacing: CheinSpace.cardGap) {
                        Image(systemName: "star.fill")
                            .foregroundStyle(CheinColor.warning)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        VStack(alignment: .leading) {
                            Text(L03Text.stroller.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                            Text(L03Text.strollerSub.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                    }
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, CheinSpace.side)
                CheinButton(L03Text.shareCard.text(lang)) { sheet = .shareCard }
                    .padding(.horizontal, CheinSpace.side)
                HStack(spacing: CheinSpace.cardGap) {
                    CheinButton(L03Text.viewRecord.text(lang), kind: .secondary) { chrome.go("roam-record") }
                    CheinButton(L03Text.done.text(lang), kind: .secondary) {
                        live.finished = true
                        chrome.go("roam")
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .navigationTitle(L03Text.thisRoam.text(lang))
        .l03LargeNav()
        .l03HideSystemBack()
        .toolbar {
            ToolbarItem(placement: .l03Lead) {
                if !isRoot { CheinBackButton { chrome.pop() } }
            }
            ToolbarItem(placement: .l03Trail) {
                ShareLink(item: shareItem) {
                    Image(systemName: "square.and.arrow.up")
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .accessibilityLabel(L03Text.share.text(lang))
            }
        }
    }

    private var recapLit: Set<String> { live.lit.isEmpty ? L03Data.litLive : live.lit }
    private var recapDone: Set<String> { live.done.isEmpty ? ["p1", "p2", "p3"] : live.done }

    private func recapStat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
            Text(value).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            Text(label).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.surface, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) { content() }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }

    private func progressBar(_ amount: Double) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.secondaryFill)
                Capsule().fill(CheinColor.success).frame(width: geo.size.width * CGFloat(max(0, min(1, amount))))
            }
        }
        .frame(height: L03Measure.tight)
    }

    private func stampView(_ poi: L03POI) -> some View {
        ZStack {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
            VStack {
                Text(poi.name.text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.sealInk)
                    .multilineTextAlignment(.center)
                Text("CHEIN · 12.11")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.sealInk)
            }
            .padding(CheinSpace.side)
            .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
            .background(CheinColor.primaryFill, in: Circle())
            .overlay(Circle().stroke(CheinColor.sealInk, lineWidth: L03Measure.tight / 2))
            .rotationEffect(.degrees(reduceMotion ? 0 : -12))
            .scaleEffect(reduceMotion ? 1 : 1)
            .animation(reduceMotion ? nil : CheinMotion.pop, value: stamp)
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder private func sheetBody(_ item: SessionSheet) -> some View {
        switch item {
        case .layers: layersSheet
        case .safety: safetySheet
        case .people: peopleSheet
        case .list: listSheet
        case .shareCard: shareSheet
        case .poi(let id):
            L03SpotSheet(poi: L03Data.poi(id), session: true, arrived: live.arrived.contains(id), checked: live.done.contains(id), meters: L03Data.meters(progress: live.progress, along: L03Data.poi(id).along)) {
                checkIn(id)
            }
        case .runner(let id):
            runnerSheet(L03Data.runners.first { $0.id == id } ?? L03Data.runners[0])
        }
    }

    private var layersSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L03SheetHeader(title: L03Text.layers.text(lang)) { sheet = nil }
            layerRow(L03Text.fog.text(lang), on: live.layers.fog) { live.layers.fog.toggle(); layerToast(L03Text.fog.text(lang), live.layers.fog) }
            layerRow(L03Text.pins.text(lang), on: live.layers.pins) { live.layers.pins.toggle(); layerToast(L03Text.pins.text(lang), live.layers.pins) }
            layerRow(L03Text.names.text(lang), on: live.layers.labels) { live.layers.labels.toggle(); layerToast(L03Text.names.text(lang), live.layers.labels) }
            layerRow(L03Text.route.text(lang), on: live.layers.route) { live.layers.route.toggle(); layerToast(L03Text.route.text(lang), live.layers.route) }
            Text(L03Text.fogFoot.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private func layerRow(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                Spacer()
                Text(on ? L03Text.on.text(lang) : L03Text.off.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            }
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(.plain)
    }

    private func layerToast(_ name: String, _ on: Bool) {
        let verb = (on ? L03Text.show : L03Text.hide).text(lang)
        chrome.say(lang == .en ? "\(verb) \(name)" : verb + name)
    }

    private var peopleSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L03SheetHeader(title: L03Text.explorers.text(lang)) { sheet = nil }
                ForEach(L03Data.runners) { runner in
                    HStack {
                        VStack(alignment: .leading) {
                            HStack {
                                Text(runner.name.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                                if runner.sameTeam { L03Tag(text: L03Text.teammate.text(lang)) }
                            }
                            Text("\(runner.note.text(lang)) · \(runner.pct)%").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Button(live.greeted.contains(runner.id) ? L03Text.saidHi.text(lang) : L03Text.sayHi.text(lang)) { greet(runner.id) }
                            .font(.chein(.footnote, weight: .semibold))
                            .frame(minHeight: CheinHit.minimum)
                            .padding(.horizontal, CheinSpace.side)
                            .background(CheinColor.secondaryFill, in: Capsule())
                            .foregroundStyle(CheinColor.textPrimary)
                            .buttonStyle(.plain)
                            .disabled(live.greeted.contains(runner.id))
                    }
                }
                Toggle(isOn: $live.visible) {
                    VStack(alignment: .leading) {
                        Text(L03Text.visible.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                        Text(L03Text.visibleSub.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(CheinColor.accent)
                .onChange(of: live.visible) { _, on in
                    chrome.say(on ? L03Text.visibleOn : L03Text.visibleOff, lang)
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private func runnerSheet(_ runner: L03Runner) -> some View {
        VStack(spacing: CheinSpace.cardGap) {
            L03SheetHeader(title: runner.name.text(lang)) { sheet = nil }
            Text(runner.mark)
                .font(.chein(.title2, weight: .bold))
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(CheinColor.secondaryFill, in: Circle())
                .foregroundStyle(CheinColor.textPrimary)
            Text(runner.note.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                stat("\(runner.pct)%", L03Text.cityLit.text(lang))
                stat(String(format: "%.1f", runner.km), L03Text.kmToday.text(lang))
            }
            HStack(spacing: CheinSpace.cardGap) {
                CheinButton(L03Text.profile.text(lang), kind: .secondary) {
                    sheet = nil
                    chrome.go("friend-profile")
                }
                CheinButton(L03Text.sayHi.text(lang), enabled: !live.greeted.contains(runner.id), disabledReason: live.greeted.contains(runner.id) ? L03Text.saidHi.text(lang) : nil) {
                    greet(runner.id)
                }
            }
            Text(L03Text.hiNote.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private var listSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L03SheetHeader(title: L03Text.mapContent.text(lang)) { sheet = nil }
                L03MapList(pois: L03Data.livePOIs.map(L03Data.poi), status: { poi in
                    if live.done.contains(poi.id) { return L03Text.checked.text(lang) }
                    if live.arrived.contains(poi.id) { return L03Text.canCheck.text(lang) }
                    return L03Text.notArrived.text(lang)
                }, done: live.done, runners: L03Data.runners, lit: live.lit) { poi in
                    sheet = .poi(poi.id)
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private var shareSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L03SheetHeader(title: L03Text.shareCard.text(lang)) { sheet = nil }
            L03Map(lit: recapLit, showLabels: false, showRoute: true, routeProgress: 1)
                .frame(height: L03Measure.mapBand)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
            Text(L03Data.choices[0].name.text(lang)).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            Text(L03Text.cardDone.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            HStack {
                Text("3.2 km")
                Text("18%")
                Text(lang == .en ? "4 places" : "4 处到达")
            }
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            Text(L03Text.brand.text(lang)).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
            CheinButton(L03Text.saveAlbum.text(lang)) {
                chrome.say(L03Text.savedAlbum, lang)
            }
            L03ShareButton(title: L03Text.wechat.text(lang), item: shareItem)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private var shareItem: String {
        lang == .en ? "Chein · Rockbund mini loop · 3.2 km" : "城瘾 · 外滩源一小圈 · 3.2 km"
    }

    private var safetySheet: some View {
        let people = [
            CheinCopy(zh: "阿柚", en: "Ayou"),
            CheinCopy(zh: "林野", en: "Lin Ye"),
            CheinCopy(zh: "妈妈", en: "Mum"),
            CheinCopy(zh: "老周", en: "Lao Zhou")
        ]
        let spans = [L03Text.untilArrive, L03Text.oneHour, L03Text.untilStop]
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L03SheetHeader(title: L03Text.nightTitle.text(lang)) { sheet = nil }
                Text(L03Text.nightHead.text(lang)).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                Text(L03Text.nightBody.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                Text(L03Text.shareWith.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textTertiary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(Array(people.enumerated()), id: \.offset) { index, person in
                            CheinChip(person.text(lang), isOn: contact == index) { contact = index }
                        }
                    }
                }
                Text(L03Text.howLong.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textTertiary)
                HStack {
                    ForEach(Array(spans.enumerated()), id: \.offset) { index, span in
                        CheinChip(span.text(lang), isOn: duration == index) { duration = index }
                    }
                }
                CheinButton(L03Text.startShare.text(lang), haptic: .success) {
                    let who = people[contact].text(lang)
                    chrome.say(lang == .en ? "Sharing your live route with \(who)" : "正在与\(who)共享实时路线")
                    sheet = nil
                }
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Text(L03Text.danger.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                Text(L03Text.dangerSub.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                L03DangerButton(L03Text.call.text(lang)) {
                    chrome.ask(L03Dialog(title: L03Text.callTitle, message: L03Text.callMsg, confirm: L03Text.call, destructive: true) {
                        chrome.say(L03Text.calling, lang)
                    })
                }
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground.ignoresSafeArea())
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
            for event in events {
                if event == "done" {
                    chrome.say(L03Text.routeDone, lang)
                    try? await Task.sleep(for: .milliseconds(900))
                    mode = "recap"
                } else if let district = L03Data.districts.first(where: { $0.id == event }) {
                    chrome.say(L03Text.litUp.text(lang) + " " + district.name.text(lang))
                }
            }
        }
    }

    private func checkIn(_ id: String) {
        live.checkIn(id)
        stamp = id
        stampTaps += 1
        Task {
            try? await Task.sleep(for: .seconds(1))
            let name = L03Data.poi(id).name.text(lang)
            chrome.say(L03Text.stampPrefix.text(lang) + name + L03Text.stampSuffix.text(lang))
            try? await Task.sleep(for: .milliseconds(600))
            stamp = nil
            mode = "reward"
        }
    }

    private func greet(_ id: String) {
        guard !live.greeted.contains(id) else { return }
        live.greeted.insert(id)
        chrome.say(L03Text.saidHiToast, lang)
    }

    private func askEnd() {
        chrome.ask(L03Dialog(title: L03Text.endTitle, message: L03Text.endSaved, confirm: L03Text.end, destructive: true) {
            live.finished = true
            mode = "recap"
        })
    }

    private func openMore() {
        chrome.showMenu(L03Menu(title: L03Text.more, items: [
            .init(title: L03Text.settings, destructive: false) { sheet = .layers },
            .init(title: L03Text.shareLive, destructive: false) { sheet = .safety },
            .init(title: L03Text.endRoam, destructive: true) { askEnd() }
        ]))
    }
}
