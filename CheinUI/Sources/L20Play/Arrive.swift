import CheinAssets
import CheinDesign
import CheinRoute
import PhotosUI
import SwiftUI

private struct VerificationCard<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0, content: content)
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface.opacity(0.7), in: CheinRadius.continuous(CheinRadius.m))
            .overlay { CheinRadius.continuous(CheinRadius.m).strokeBorder(CheinColor.textPrimary.opacity(0.08), lineWidth: 0.5) }
    }
}

struct PlayArrivePage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @State private var reverifyAsk = false

    @ViewBuilder var body: some View {
        if session.state.hasPrefix("f-") {
            ArriveAppealForm()
        } else {
            map
        }
    }

    @ViewBuilder private var map: some View {
        PlayScreen(navTitle: "到达核验", trailing: .scan, clear: true) {
            if session.state == "offline" {
                offline
            } else if let fix = Arrivals.all[session.state] ?? ArriveAppeal.fixes[session.state] {
                FidBArrivalMap(fix: fix)
                    .padding(.top, PlayMeasure.visitTop)
                if let step = ArriveAppeal.step[session.state] {
                    ArriveAppealSteps(current: step, tone: ArriveAppeal.tone[session.state] ?? .warning)
                        .padding(.horizontal, CheinSpace.side)
                        .id(session.state)
                }
                if let step = stepIndex {
                    HStack(spacing: 6) {
                        ForEach(0..<3, id: \.self) { index in
                            Capsule()
                                .fill(index <= step ? CheinColor.success : CheinColor.secondaryFill)
                                .frame(height: CheinRadius.xs / 2)
                                .animation(CheinMotion.pop.delay(Double(index) * 0.06), value: step)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityLabel(Text(L20Copy.s("到达进度").text(lang)))
                }
                FidBTag(zh: fix.tag, tone: fix.tone)
                    .padding(.horizontal, CheinSpace.side)
                    .id(fix.tag)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                if session.state == "pending" {
                    PlayCard {
                        VStack(spacing: CheinSpace.cardGap) {
                            SpinMark()
                            Txt(fix.title, style: .title3, weight: .bold, align: .center)
                                .frame(maxWidth: .infinity)
                            Txt("网络不稳，服务器还没回复。我们不会把它当成失败，\(session.pendingLeft) 秒后自动重试。", en: "The network is shaky and the server hasn't answered. This is not a failure. Retrying in \(session.pendingLeft) s.", role: .secondary, align: .center)
                                .frame(maxWidth: .infinity)
                                .contentTransition(.numericText(countsDown: true))
                                .animation(CheinMotion.push, value: session.pendingLeft)
                            FidBBusyButton("现在重试", kind: .secondary, small: true) { session.setState("passed") }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityElement(children: .contain)
                    .accessibilityAddTraits(.updatesFrequently)
                } else {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Txt(fix.title, style: .title3, weight: .bold)
                        Txt(fix.body, style: .subhead, role: .secondary)
                            .lineSpacing(4)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .id(session.state)
                    .transition(.opacity.combined(with: .offset(y: CheinRadius.xs)))
                }
                // .op-card / .op-row: 8 pt row padding, 15 pt, hairline between rows.
                PlayCard {
                    VStack(spacing: 0) {
                        ArriveRow(key: "站点", value: Arrivals.station)
                        Divider().overlay(CheinColor.separator)
                        ArriveRow(key: "地址", value: Arrivals.address)
                        Divider().overlay(CheinColor.separator)
                        ArriveRow(key: "章节", value: Arrivals.chapter)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        } bottom: {
            if session.state != "offline" {
                bar
                    .padding(.bottom, -CheinSpace.side)
                    .animation(CheinMotion.push, value: session.state)
            }
        }
        .animation(CheinMotion.push, value: session.state)
        .task(id: session.state) { await countdown() }
        // reverify `data-dialog`: 重新现场核验 → passed + toast 已到达.
        .alert(L20Copy.both("重新现场核验", "Re-check on site").text(lang), isPresented: $reverifyAsk) {
            Button(L20Copy.both("取消", "Cancel").text(lang), role: .cancel) {}
            Button(L20Copy.both("确定", "OK").text(lang)) {
                session.setState("passed")
                session.report(L20Copy.both("已到达", "Arrived"), haptic: .success)
            }
        } message: {
            Text(L20Copy.both("仅本次获取当前位置；仍执行原现场条件和速度距离守卫，不补发奖励。", "Your location is read once; the same on-site, speed and distance checks apply, and no rewards are re-issued.").text(lang))
        }
    }

    /// 查看我的申诉 (`data-push="appeal"`).
    private func myAppeals() {
        if CheinRoute.canOpen("appeal") {
            session.open("appeal")
        } else {
            session.report(L20Copy.both("申诉结果会出现在通知里", "Appeal results arrive in Notifications"))
        }
    }

    /// Prototype `tn-open` with tn=station: play-nav belongs to L19; a build that cannot open it reports instead.
    private func navigate() {
        if CheinRoute.canOpen("play-nav") {
            session.open("play-nav", state: "navigating", params: ["tn": "station"])
        } else {
            session.report("已在地图打开步行导航")
        }
    }

    private var stepIndex: Int? {
        ["approaching", "in-range", "passed"].firstIndex(of: session.state)
    }

    @ViewBuilder private var bar: some View {
        VStack(spacing: PlayMeasure.visitActionGap) {
            switch session.state {
            case "approaching":
                PButton("我已到达 · 走近后点亮", enabled: false) {}
                    .opacity(0.45)
                PButton("开始导航", kind: .secondary) { navigate() }
                PButton("为什么还不能到达", kind: .secondary) { session.sheet = .whyArrive }
            case "in-range":
                SealHold(title: "按住盖印 · 我已到达", glyph: "码", seal: "老码头", detail: "第 3 站 · 已到达") {
                    session.setState(Double.random(in: 0...1) < 0.35 ? "pending" : "passed")
                }
                PButton("扫现场的码", kind: .secondary) { session.open("play-scan") }
            case "too-far":
                PButton("换一条近的路线") { session.open("play-hub") }
                PButton("开始导航", kind: .secondary) { navigate() }
                PButton("判定规则", kind: .secondary) { session.sheet = .whyArrive }
            case "weak-gps":
                PButton("扫码到达") { session.open("play-scan") }
                FidBBusyButton("重新定位", kind: .secondary) {
                    session.setState("in-range")
                }
            case "guard":
                PButton("现场扫码") { session.open("play-scan") }
                PButton("申诉", kind: .secondary) { session.setState("appeal") }
            case "appeal":
                PButton("填写申诉") { session.setState("f-empty") }
                PButton("先不申诉", kind: .secondary) { session.back() }
            case "appeal-sent":
                PButton("继续下一站") { session.open("play-session", state: "leg", outcome: "已继续下一站") }
                PButton("查看我的申诉", en: "My appeals", kind: .secondary) { myAppeals() }
            case "blocked":
                PButton("申诉", en: "Appeal") { session.setState("f-empty") }
                PButton("扫码到达", en: "Scan to arrive", kind: .secondary) { session.open("play-scan") }
                PButton("先去下一站", en: "Go to the next stop", kind: .secondary) { session.open("play-session", state: "leg", outcome: "已继续下一站") }
            case "reverify":
                PButton("我已到达此站", en: "I am at this stop") { reverifyAsk = true }
                PButton("查看我的申诉", en: "My appeals", kind: .secondary) { myAppeals() }
            case "rejected":
                PButton("扫码到达", en: "Scan to arrive") { session.open("play-scan") }
                PButton("查看我的申诉", en: "My appeals", kind: .secondary) { myAppeals() }
            case "pending":
                PButton("稍后再看", kind: .secondary) { session.back() }
            case "passed":
                PButton("看故事") { session.open("play-session", state: "story", outcome: "已打开故事") }
            default:
                EmptyView()
            }
        }
    }

    private var offline: some View {
        VStack(alignment: .leading, spacing: PlayMeasure.visitGap) {
            VisitNotice(zh: "网络未连接，显示的是上次缓存的内容", en: "No connection; showing content cached last time", role: .destructive, system: "wifi.slash")
                .padding(.horizontal, CheinSpace.side)
            VerificationCard {
                Txt("网络没连上", style: .title3, weight: .bold)
                Txt("离线 · 位置已暂存，联网后提交", style: .subhead, role: .secondary)
                    .lineSpacing(4)
                    .padding(.top, PlayMeasure.visitSmallGap)
            }
            .padding(.top, PlayMeasure.visitInset)
            FidBBusyButton("重试") { session.setState("in-range") }
                .padding(.top, PlayMeasure.visitActionsTop)
        }
        .padding(.top, PlayMeasure.visitTop + 110)
        .padding(.horizontal, CheinSpace.side)
    }

    private func countdown() async {
        guard session.state == "pending" else { return }
        session.pendingLeft = 5
        while session.pendingLeft > 0 {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            if Task.isCancelled { return }
            guard session.pageID == "play-arrive", session.state == "pending" else { return }
            session.pendingLeft -= 1
        }
        if session.pageID == "play-arrive", session.state == "pending" {
            session.setState("passed")
        }
    }
}

struct ArrivalMap: View {
    @Environment(\.cheinLang) private var lang
    let fix: ArrivalFix

    @ViewBuilder var body: some View {
        ZStack {
            CheinColor.surface
            Circle()
                .stroke(fix.highlight ? CheinColor.success : CheinColor.textSecondary, style: StrokeStyle(lineWidth: CheinRadius.xs, dash: fix.highlight ? [] : [CheinRadius.xs, CheinRadius.xs]))
                .frame(width: PlayMeasure.tile, height: PlayMeasure.tile)
                .background(Circle().fill(fix.highlight ? CheinColor.secondaryFill : .clear))
            VStack(spacing: CheinSpace.cardGap) {
                Text("3")
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                    .background(CheinColor.sealInk, in: Circle())
                Txt(Arrivals.station, style: .caption, weight: .semibold)
            }
            GeometryReader { geo in
                let halo = fix.accuracy > 200 ? PlayMeasure.medal : CheinSpace.rowHeight
                Circle()
                    .fill(CheinColor.secondaryFill)
                    .frame(width: halo, height: halo)
                    .position(x: geo.size.width * fix.x, y: geo.size.height * fix.y)
                Circle()
                    .fill(CheinColor.accent)
                    .frame(width: CheinSpace.side, height: CheinSpace.side)
                    .position(x: geo.size.width * fix.x, y: geo.size.height * fix.y)
            }
        }
        .frame(height: PlayMeasure.map)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .bottom) {
            HStack(spacing: CheinSpace.cardGap) {
                Circle().fill(fix.tone.color).frame(width: CheinRadius.xs, height: CheinRadius.xs)
                Txt("距离 \(fix.meters) m · 精度 ±\(fix.accuracy) m · \(fix.tag)", en: "\(fix.meters) m away · accuracy ±\(fix.accuracy) m · \(L20Copy.s(fix.tag).en)", style: .footnote, weight: .semibold)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(.ultraThinMaterial, in: Capsule())
            .padding(.bottom, CheinSpace.side)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L20Copy.both("站点地图：\(Arrivals.station)，你距离 \(fix.meters) 米", "Map of \(L20Copy.s(Arrivals.station).en), \(fix.meters) m away").text(lang)))
    }
}

struct WhyArriveSheet: View {
    @EnvironmentObject private var session: L20Session
    @ViewBuilder var body: some View {
        SheetScaffold(title: "为什么还不能到达") {
            PlayCard {
                KV(key: "开局判定", value: "300 米内，精度放宽最多 200 米")
                KV(key: "站点提示", value: "50 米内点亮「我已到达」")
                KV(key: "定位精度", value: "超过 200 米视为定位不准")
            }
            Txt("端上只做预检，最终以服务器为准。走近一点，或在开阔处重新定位；实在不行就扫现场的码。")
            PButton("知道了", kind: .secondary) { session.sheet = nil }
        }
    }
}

struct AppealSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @ViewBuilder var body: some View {
        SheetScaffold(title: "申诉这次到达", complete: !session.appealText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, missing: "先写清当时发生了什么", onConfirm: {
            session.sheet = nil
            session.setState("appeal-sent")
            session.report("申诉已提交", haptic: .success)
        }) {
            Txt("说明你当时就在现场。附一张能看出站点的照片会快很多。人工复核一般在 24 小时内完成，结果会通知你。")
            // proto play-arrive appeal (forms-1219g): multi-line kit field 说明, min 6 / max 200, inline error after blur.
            CheinTextField(
                CheinCopy(zh: "说明", en: "Details").text(lang),
                text: $session.appealText,
                helper: CheinCopy(zh: "例如：我站在老码头 3 号门口，定位一直漂到江对岸", en: "e.g. I was at gate 3 of the old pier and the location kept jumping across the river").text(lang),
                limit: 200,
                rule: CheinFieldRule(minLength: 6, message: CheinCopy(zh: "至少 6 个字，说清楚当时的情况", en: "At least 6 characters — say what happened")),
                multiline: true
            )
            ZStack(alignment: .bottomTrailing) {
                CheinPicture("fe-night.jpg").frame(height: 220)
                FidBTag(zh: "已附现场照片", tone: .success)
                    .padding(CheinRadius.s)
            }
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .accessibilityLabel(Text(L20Copy.s("已附现场照片").text(lang)))
            PButton("提交申诉", enabled: !session.appealText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, reason: "先写清当时发生了什么", haptic: .light) {
                session.sheet = nil
                session.setState("appeal-sent")
                session.report("申诉已提交", haptic: .success)
            }
        }
    }
}

struct PlayScanPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var code = "380512"
    @State private var shuttering = false
    @State private var done = 0
    @State private var scanning = false
    @State private var refusal: String?
    @State private var revealing = false

    /// Signed in: the real scanner and the server's checkin. Previews keep the prototype's simulated read.
    private var data: L20PlayData? { CheinData.resolve(L20PlayData.self) }
    private var nodeID: Int? { session.params["nodeId"].flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil } }

    @ViewBuilder var body: some View {
        ZStack(alignment: .top) {
            if session.state == "denied" || session.state == "manual" {
                CheinColor.ground.ignoresSafeArea()
            } else {
                FidBCameraBackdrop(torch: session.state == "torch")
            }
            VStack(spacing: 0) {
                PlayNav(title: nil, glass: true)
                GeometryReader { geo in
                    let compact = typeSize.isAccessibilitySize || geo.size.height < 560
                    ScrollView {
                        if session.state == "denied" {
                            denied.padding(.top, compact ? CheinSpace.side : 144)
                        } else if session.state == "manual" {
                            manual.padding(.top, compact ? CheinSpace.side : 110)
                        } else {
                            camera(compact: compact).frame(minHeight: geo.size.height)
                        }
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .scrollBounceBehavior(.basedOnSize)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinColor.ground.ignoresSafeArea())
        .animation(CheinMotion.push, value: session.state)
        .cheinHaptic(.success, trigger: done)
        .task { if data != nil, code == "380512" { code = "" } }
        .sheet(isPresented: $scanning) { scanner }
        // 扫码 · 显形 station: once the arrival is confirmed, the reveal opens full screen (ar-3d.js ar-reveal).
        .cheinCover(isPresented: $revealing) {
            ARRevealView(
                start: "plane-find",
                config: CheinData.showsSample("ar-reveal") && L20RevealSource.data == nil ? L20RevealSample.config(for: "normal") : nil,
                previewOnly: false,
                stationName: session.params["name"]
            )
            .environment(\.cheinLang, lang)
        }
    }

    /// The stop is a 显形 station: the live station card passes `reveal=1`; previews always show it.
    private var hasReveal: Bool { session.params["reveal"] == "1" || CheinData.showsSample("ar-reveal") }

    @ViewBuilder private var scanner: some View {
        if let camera = data?.l20Scanner(onCode: { raw in
            scanning = false
            send(raw)
        }) {
            camera
        } else {
            VStack(spacing: CheinSpace.side) {
                Txt("相机暂时用不了，可以手动输入现场编号", en: "The camera isn't available. You can enter the on-site number", align: .center)
                PButton("手动输入", en: "Enter manually", kind: .secondary) {
                    scanning = false
                    session.setState("manual")
                }
            }
            .padding(CheinSpace.side)
        }
    }

    /// One journaled checkin for the station this page was opened for; the result comes from the receipt.
    private func send(_ raw: String) {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data, !value.isEmpty, !shuttering else { return }
        guard let nodeID else {
            session.report(L20Copy.both("从站点卡片进入，再扫这一站的码", "Open this from a stop card, then scan its code"), haptic: .warning)
            return
        }
        shuttering = true
        Task {
            let result = await data.l20PlayScan(activityID: session.params["activityId"].flatMap(Int.init),
                                                topicID: session.params["topicId"].flatMap(Int.init), nodeID: nodeID, code: value)
            shuttering = false
            guard session.pageID == "play-scan" else { return }
            switch result {
            case .confirmed:
                refusal = nil
                session.setState("success")
                done += 1
            case .refused(let message):
                refusal = message.isEmpty ? nil : message
                session.setState("invalid")
            case .pending:
                session.report(L20Copy.both("已提交，等服务器确认。不会算失败，也不会重复提交", "Sent. Waiting for the server. It isn't a failure and won't be sent twice"), haptic: .warning)
            case .unavailable:
                session.report(L20Copy.both("这一站现在不能扫码到达", "This stop can't take a code right now"), haptic: .warning)
            }
        }
    }

    private var denied: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: "lock.fill")
                .font(.chein(.title3))
                .frame(width: 56, height: 56)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
            Txt("需要相机权限", en: "Camera permission needed", style: .title3, weight: .bold, align: .center)
            Txt("扫码到达要用相机。你也可以手动输入码下方的 6 位数字。", en: "Scanning to arrive needs the camera. You can also enter the 6 digits below the code manually.", style: .subhead, role: .secondary, align: .center)
                .lineSpacing(4)
                .padding(.bottom, 10)
            Tap(action: { session.setState("manual") }, haptic: .medium) {
                Text(L20Copy.both("手动输入", "Enter manually").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinSpace.titleToContent)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
        }
        .padding(CheinSpace.sectionTop)
        .frame(maxWidth: .infinity)
        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.textPrimary.opacity(0.1), lineWidth: 1))
        .padding(.horizontal, CheinSpace.side * 2)
        .padding(.bottom, CheinSpace.sectionTop)
    }

    private var manual: some View {
        VStack(alignment: .leading, spacing: 14) {
            Txt("输入现场编号", style: .title3, weight: .bold)
            Txt("码牌下方有 6 位数字，比如 380 512。", style: .subhead, role: .secondary)
                .lineSpacing(4)
            VStack(alignment: .leading, spacing: 0) {
                Txt("现场编号", en: "On-site number", style: .caption, weight: .semibold, role: .secondary)
                    .accessibilityHidden(true)
                TextField(lang == .zh ? "例如：380512" : "e.g. 380512", text: $code)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minHeight: CheinHit.minimum)
                    .modifier(FidBNumberPad())
                    .onChange(of: code) { _, next in
                        let digits = String(next.filter(\.isNumber).prefix(7))
                        if digits != next { code = digits }
                    }
                    .accessibilityLabel(Text(L20Copy.both("现场编号", "On-site number").text(lang)))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            VStack(spacing: 10) {
                if data != nil, !code.isEmpty {
                    PButton("确认到达", en: "Confirm arrival", enabled: !shuttering) { send(code) }
                } else if code.count >= 6, CheinData.samplesAllowed {
                    FidBBusyButton("确认到达") { session.setState("success") }
                } else {
                    GateButton(title: "确认到达", ready: false, missing: "先输入 6 位现场编号") {}
                }
                PButton("改用扫码", kind: .secondary) { session.setState("normal") }
            }
            .padding(.top, 48)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.sectionTop)
    }

    private func camera(compact: Bool) -> some View {
        let ok = session.state == "success"
        let bad = session.state == "invalid"
        return VStack(spacing: 0) {
            Color.clear.frame(height: compact ? CheinSpace.side : 110)
            Txt(ok ? "已确认到达" : bad ? "这个码不属于这一站" : "对准站点的城瘾码", style: .title3, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
                .id("t-\(session.state)")
                .transition(.opacity)
            Group {
                if data != nil, ok {
                    Txt(session.params["name"] ?? "服务器已确认这一站", en: session.params["name"] ?? "The server confirmed this stop", style: .footnote, role: .secondary, align: .center)
                } else if data != nil, bad {
                    Txt(refusal ?? "这个码不属于这一站。走到站点再扫一次。", en: refusal ?? "This code isn't for this stop. Scan again at the stop.", style: .footnote, role: .secondary, align: .center)
                } else {
                    Txt(ok ? "老码头 · 第 3 站" : bad ? "这是「外白渡桥」的码。走到老码头再扫一次。" : "码牌一般贴在门口或柜台上", style: .footnote, role: .secondary, align: .center)
                }
            }
                .frame(maxWidth: .infinity)
                .padding(.top, CheinRadius.xs)
            ZStack {
                if !ok && !bad { ScanSweep() }
                CornerFrame()
            }
            .frame(width: L20PlayScanFrame.side, height: L20PlayScanFrame.side)
            .overlay {
                if ok {
                    CheinRadius.continuous(L20PlayScanFrame.radius)
                        .strokeBorder(CheinColor.success, lineWidth: 3)
                        .transition(.opacity)
                }
            }
            .scaleEffect(ok ? 1.02 : 1)
            .animation(CheinMotion.pop, value: ok)
            .anchorPreference(key: L20PlayScanHoleKey.self, value: .bounds) { $0 }
            .padding(.vertical, CheinSpace.titleToContent)
            .accessibilityLabel(Text(L20Copy.s("扫码框").text(lang)))
            if ok, hasReveal {
                PButton("显形", en: "Reveal") { revealing = true }
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
                    .padding(.bottom, 10)
            }
            if ok, data != nil {
                PButton("回到这一站", en: "Back to this stop", kind: hasReveal ? .secondary : .primary) { session.back() }
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
            } else if ok {
                SealHold(title: "按住盖印", glyph: "码", seal: "老码头", detail: "扫码到达") {
                    session.open("play-arrive", state: "passed")
                }
                .transition(.scale(scale: 0.96).combined(with: .opacity))
            } else if bad {
                PButton("再扫一次") { session.setState("normal") }
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
            }
            Spacer(minLength: CheinSpace.side)
            HStack(spacing: CheinSpace.sectionTop - 2) {
                round("flashlight.on.fill", "手电筒", on: session.state == "torch") {
                    session.setState(session.state == "torch" ? "normal" : "torch")
                }
                Tap(action: { recognize() }, haptic: .rigid) {
                    Circle()
                        .fill(CheinColor.primaryFill)
                        .frame(width: 76, height: 76)
                        .overlay { Circle().stroke(CheinColor.textPrimary.opacity(0.35), lineWidth: 5).padding(-2.5) }
                        .overlay {
                            if shuttering { FidBSpinner(tint: CheinColor.primaryText) }
                        }
                }
                .disabled(shuttering)
                .accessibilityLabel(Text(L20Copy.s("识别").text(lang)))
                round("pencil", "手动输入编号", on: false) { session.setState("manual") }
            }
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.bottom, CheinSpace.sectionTop + CheinRadius.s)
        }
        .padding(.horizontal, CheinSpace.titleToContent)
        .backgroundPreferenceValue(L20PlayScanHoleKey.self) { anchor in
            GeometryReader { geo in
                if let anchor {
                    let hole = geo[anchor]
                    Path { path in
                        path.addRect(CGRect(x: -2000, y: -2000, width: geo.size.width + 4000, height: geo.size.height + 4000))
                        path.addRoundedRect(in: hole, cornerSize: CGSize(width: L20PlayScanFrame.radius, height: L20PlayScanFrame.radius), style: .continuous)
                    }
                    .fill(Color.black.opacity(0.55), style: FillStyle(eoFill: true))
                    .allowsHitTesting(false)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private func round(_ system: String, _ label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Tap(action: action, haptic: .selection) {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(on ? CheinColor.warning : CheinColor.secondaryFill, in: Circle())
        }
        .accessibilityLabel(Text(L20Copy.s(label).text(lang)))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func recognize() {
        guard !shuttering, session.state != "success", session.state != "invalid" else { return }
        // Only previews simulate a read; otherwise the real scanner (or its camera-unavailable fallback) opens.
        if data != nil || !CheinData.samplesAllowed {
            scanning = true
            return
        }
        shuttering = true
        Task {
            try? await Task.sleep(nanoseconds: 900_000_000)
            shuttering = false
            guard session.pageID == "play-scan" else { return }
            session.setState("success")
            done += 1
        }
    }
}

struct SpinMark: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var spinning = false

    @ViewBuilder var body: some View {
        Circle()
            .trim(from: 0.18, to: 0.82)
            .stroke(CheinColor.warning, style: StrokeStyle(lineWidth: CheinRadius.xs, lineCap: .round))
            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            .rotationEffect(.degrees(spinning && !reduce ? 360 : 0))
            .animation(reduce ? nil : CheinMotion.push.repeatForever(autoreverses: false), value: spinning)
            .onAppear { spinning = true }
            .accessibilityHidden(true)
    }
}

struct PlayProofPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        Group {
            if session.state == "capture" {
                captureScreen
            } else {
                proved
            }
        }
        .animation(CheinMotion.push, value: session.state)
        .task(id: session.state) { await score() }
    }

    private var proved: some View {
        PlayScreen(navTitle: "拍照证明") {
            VStack(alignment: .leading, spacing: PlayMeasure.visitGap) {
                switch session.state {
                case "consent":
                    consent
                case "scoring":
                    scoring(title: "正在看照片…", body: "一般 3 秒内出结果", retry: false)
                case "pending":
                    scoring(title: "结果待确认", body: "照片已上传，判定结果还没回来。不会算失败，回到故事里也会继续等。", retry: true)
                default:
                    result
                }
                bar
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, PlayMeasure.visitActionsTop)
            }
            .padding(.top, -CheinSpace.cardGap)
        }
    }

    private var task: some View {
        VerificationCard {
            FidBTag(zh: "任务", tone: .primary)
            Txt("拍下门牌上的年份", weight: .bold)
                .padding(.top, PlayMeasure.visitSmallGap)
            Txt("门牌在老码头 3 号门左侧，铜色，数字要清楚。", style: .subhead, role: .secondary)
                .lineSpacing(4)
                .padding(.vertical, 2)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var consent: some View {
        VStack(alignment: .leading, spacing: PlayMeasure.visitGap) {
            task
            VerificationCard {
                Txt("照片怎么用", weight: .bold)
                    .padding(.top, 4)
                Txt("只用于判定本站 · 不公开 · 30 天后删除", style: .subhead, role: .secondary)
                    .lineSpacing(4)
                    .padding(.vertical, 2)
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var captureScreen: some View {
        ZStack(alignment: .top) {
            FidBCameraBackdrop()
            VStack(spacing: 0) {
                Color.clear.frame(height: CheinSpace.rowHeight + CheinSpace.side)
                Txt("把门牌放进框里", style: .title3, weight: .bold, align: .center).frame(maxWidth: .infinity)
                Txt("数字清楚、不要反光", style: .footnote, role: .secondary, align: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinRadius.xs)
                CornerFrame()
                    .frame(width: L20PlayScanFrame.side, height: 180)
                    .anchorPreference(key: L20PlayScanHoleKey.self, value: .bounds) { $0 }
                    .padding(.vertical, CheinSpace.titleToContent)
                Spacer(minLength: CheinSpace.side)
                HStack(spacing: CheinSpace.sectionTop - 2) {
                    proofIcon("photo", "从相册选") { session.report("已打开相册") }
                    Tap(action: { session.setState("scoring") }, haptic: .rigid) {
                        Circle().fill(CheinColor.primaryFill)
                            .frame(width: 76, height: 76)
                            .overlay { Circle().stroke(CheinColor.textPrimary.opacity(0.35), lineWidth: 5).padding(-2.5) }
                    }
                    .accessibilityLabel(Text(L20Copy.s("拍照").text(lang)))
                    proofIcon("camera.rotate", "切换镜头") { session.report("已切换镜头") }
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.bottom, CheinSpace.sectionTop + CheinRadius.s)
            }
            .padding(.horizontal, CheinSpace.titleToContent)
            .backgroundPreferenceValue(L20PlayScanHoleKey.self) { anchor in
                GeometryReader { geo in
                    if let anchor {
                        let hole = geo[anchor]
                        Path { path in
                            path.addRect(CGRect(x: -2000, y: -2000, width: geo.size.width + 4000, height: geo.size.height + 4000))
                            path.addRoundedRect(in: hole, cornerSize: CGSize(width: L20PlayScanFrame.radius, height: L20PlayScanFrame.radius), style: .continuous)
                        }
                        .fill(Color.black.opacity(0.55), style: FillStyle(eoFill: true))
                        .allowsHitTesting(false)
                    }
                }
                .accessibilityHidden(true)
            }
            PlayNav(title: "拍照证明")
        }
    }

    private func scoring(title: String, body: String, retry: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            CheinPicture("fe-night.jpg").frame(height: 220)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .accessibilityElement()
                .accessibilityLabel(Text(L20Copy.s("你拍的照片").text(lang)))
            PlayCard {
                SpinMark()
                    .frame(maxWidth: .infinity)
                Txt(title, weight: .bold, align: .center).frame(maxWidth: .infinity)
                Txt(body, role: .secondary, align: .center).frame(maxWidth: .infinity)
                if retry {
                    FidBBusyButton("现在重试", kind: .secondary, small: true) { session.setState("pass") }
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var result: some View {
        let pass = session.state == "pass"
        let score = pass ? 86 : 42
        let checks: [(Bool, String)] = pass
            ? [(true, "能看出是门牌"), (true, "年份数字清楚：1927"), (true, "拍摄位置在站点 50 米内")]
            : [(true, "能看出是门牌"), (false, "数字反光，看不清年份"), (false, "画面太暗")]
        return VStack(alignment: .leading, spacing: PlayMeasure.visitGap) {
            ZStack(alignment: .bottomTrailing) {
                CheinPicture("fe-night.jpg")
                if pass {
                    FidBTag(zh: "已通过", tone: .success)
                        .padding(CheinRadius.s)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .frame(height: 220)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(L20Copy.s("你拍的照片").text(lang)))
            VerificationCard {
                HStack(spacing: CheinSpace.cardGap) {
                    FidBScoreRing(score: score, pass: pass)
                        .id(score)
                    VStack(alignment: .leading, spacing: 0) {
                        Txt(pass ? "参考分 86 · 通过" : "参考分 42 · 再拍一张", weight: .bold)
                        Txt(pass ? "70 分以上就算完成这一站" : "70 分以上算完成。换个角度避开反光试试。", style: .subhead, role: .secondary)
                            .lineSpacing(4)
                    }
                }
                .padding(.bottom, 10)
                ForEach(Array(checks.enumerated()), id: \.offset) { _, check in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: check.0 ? "checkmark" : "exclamationmark")
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(check.0 ? CheinColor.success : CheinColor.destructive)
                            .frame(width: 22, height: 22)
                            .background((check.0 ? CheinColor.success : CheinColor.destructive).opacity(0.2), in: Circle())
                        Txt(check.1, style: .subhead)
                    }
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text((check.0 ? L20Copy.s(check.1) : L20Copy.both("未通过：\(check.1)", "Not passed: \(L20Copy.s(check.1).en)")).text(lang)))
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder private var bar: some View {
        switch session.state {
        case "consent":
            VStack(spacing: PlayMeasure.visitActionGap) {
                PButton("同意并拍照") { session.setState("capture") }
                PButton("改用扫码", kind: .secondary) { session.open("play-scan") }
            }
        case "pass":
            SealHold(title: "按住盖印", glyph: "证", seal: "门牌上的年份", detail: "照片证明 · 参考分 86") {
                session.open("play-session", state: "story")
            }
        case "fail":
            VStack(spacing: PlayMeasure.visitActionGap) {
                PButton("重拍") { session.setState("capture") }
                PButton("认为判错了？申诉", kind: .secondary) { session.sheet = .appealPhoto }
            }
        default:
            EmptyView()
        }
    }

    private func proofIcon(_ system: String, _ label: String, action: @escaping () -> Void) -> some View {
        Tap(action: action, haptic: .light) {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(CheinColor.secondaryFill, in: Circle())
        }
        .accessibilityLabel(Text(L20Copy.s(label).text(lang)))
    }

    private func score() async {
        guard session.state == "scoring" else { return }
        try? await Task.sleep(nanoseconds: 2_200_000_000)
        guard session.pageID == "play-proof", session.state == "scoring" else { return }
        session.setState(Double.random(in: 0...1) < 0.7 ? "pass" : "fail")
    }
}

struct ScanSweep: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var low = true

    @ViewBuilder var body: some View {
        GeometryReader { geo in
            Capsule()
                .fill(CheinColor.success)
                .frame(height: CheinRadius.xs / 4)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinSpace.side)
                .offset(y: low ? geo.size.height * 0.2 : geo.size.height * 0.8)
                .animation(reduce ? nil : CheinMotion.push.repeatForever(autoreverses: true), value: low)
                .onAppear { low = false }
        }
        .accessibilityHidden(true)
    }
}

/// `.op-frame` corners: four 40pt arms, 4pt white stroke, 24pt rounded outer corner.
struct CornerFrame: View {
    @ViewBuilder var body: some View {
        GeometryReader { geo in
            let arm: CGFloat = 40
            let r: CGFloat = 24
            let w = geo.size.width
            let h = geo.size.height
            Path { path in
                path.move(to: CGPoint(x: 0, y: arm))
                path.addArc(tangent1End: CGPoint(x: 0, y: 0), tangent2End: CGPoint(x: arm, y: 0), radius: r)
                path.addLine(to: CGPoint(x: arm, y: 0))
                path.move(to: CGPoint(x: w - arm, y: 0))
                path.addArc(tangent1End: CGPoint(x: w, y: 0), tangent2End: CGPoint(x: w, y: arm), radius: r)
                path.addLine(to: CGPoint(x: w, y: arm))
                path.move(to: CGPoint(x: 0, y: h - arm))
                path.addArc(tangent1End: CGPoint(x: 0, y: h), tangent2End: CGPoint(x: arm, y: h), radius: r)
                path.addLine(to: CGPoint(x: arm, y: h))
                path.move(to: CGPoint(x: w - arm, y: h))
                path.addArc(tangent1End: CGPoint(x: w, y: h), tangent2End: CGPoint(x: w, y: h - arm), radius: r)
                path.addLine(to: CGPoint(x: w, y: h - arm))
            }
            .stroke(CheinColor.textPrimary, style: StrokeStyle(lineWidth: 4, lineCap: .butt))
        }
        .accessibilityHidden(true)
    }
}

enum L20PlayScanFrame {
    static let side: CGFloat = 250
    static let radius: CGFloat = 28
}

struct L20PlayScanHoleKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

struct AppealPhotoSheet: View {
    @EnvironmentObject private var session: L20Session
    @State private var note = ""

    @ViewBuilder var body: some View {
        SheetScaffold(title: "申诉这次判定", complete: true, missing: "", onConfirm: {
            session.sheet = nil
            session.report("已提交申诉 · 结果会通知你", haptic: .success)
        }) {
            Txt("我们会请人工再看一次照片，24 小时内给结果。")
            Txt("补充说明（选填）", style: .footnote, weight: .semibold, role: .secondary)
            NoteField(prompt: "例如：年份在门牌最下面一行", text: $note)
            PButton("提交", haptic: .light) {
                session.sheet = nil
                session.report("已提交申诉 · 结果会通知你", haptic: .success)
            }
        }
    }
}

/// `.op-row`: label in ink2, value semibold, 8 pt vertical padding (compact, unlike the 44 pt KV row).
private struct ArriveRow: View {
    let key: String
    let value: String

    @ViewBuilder var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
            Txt(key, style: .subhead, role: .secondary)
            Spacer(minLength: CheinSpace.side)
            Txt(value, style: .subhead, weight: .semibold, align: .trailing)
        }
        .padding(.vertical, CheinRadius.xs)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Appeal flow (12-19 v4: 被拦下 → 申诉 → 复核 → 原局重验; forms-1219g `W('play-arrive')`)

enum ArriveAppeal {
    static let fixes: [String: ArrivalFix] = [
        "blocked": ArrivalFix(meters: 36, accuracy: 10, x: 0.49, y: 0.52, tone: .destructive, tag: "本次到达未记录", highlight: false, title: "移动速度异常，本次到达未记录", body: "如有误判可申诉。此结果不是作弊判定；已到过的站和本局进度都还在。"),
        "reverify": ArrivalFix(meters: 22, accuracy: 8, x: 0.50, y: 0.50, tone: .success, tag: "申诉已通过", highlight: true, title: "申诉已通过，请在本节点重新确认到达", body: "原局重验 · 只取一次当前位置"),
        "rejected": ArrivalFix(meters: 36, accuracy: 10, x: 0.49, y: 0.52, tone: .destructive, tag: "申诉未通过", highlight: false, title: "申诉未通过", body: "40 秒移动 1.2 公里，不像步行 · 可扫码到达")
    ]
    /// `{ blocked: 0, 'appeal-sent': 2, reverify: 3, rejected: 2 }`.
    static let step: [String: Int] = ["blocked": 0, "appeal-sent": 2, "reverify": 3, "rejected": 2]
    static let tone: [String: Ink] = ["blocked": .destructive, "appeal-sent": .warning, "reverify": .success, "rejected": .destructive]
    static let labels = ["被拦下", "申诉", "复核", "原局重验"]
}

/// `P.c7.steps` (bencho progress tracker): done steps are green checks joined by green lines, the current step a
/// larger dot in the state's tone with a soft ring, the rest small grey dots; labels under each, current in bold.
struct ArriveAppealSteps: View {
    @Environment(\.cheinLang) private var lang
    let current: Int
    let tone: Ink

    @ViewBuilder var body: some View {
        let labels = ArriveAppeal.labels
        VStack(spacing: CheinRadius.xs) {
            HStack(spacing: 0) {
                ForEach(labels.indices, id: \.self) { index in
                    if index > 0 {
                        Rectangle()
                            .fill(index <= current ? CheinColor.success : CheinColor.secondaryFill)
                            .frame(height: 2)
                    }
                    node(index)
                }
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs)
            HStack(spacing: 0) {
                ForEach(labels.indices, id: \.self) { index in
                    Txt(labels[index], style: .caption, weight: index == current ? .bold : .regular, role: index == current ? .primary : .tertiary, align: .center)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L20Copy.both("申诉进度：\(labels[current])", "Appeal progress: \(L20Copy.s(labels[current]).en)").text(lang)))
    }

    @ViewBuilder private func node(_ index: Int) -> some View {
        let dot = CheinSpace.side + CheinRadius.xs / 2
        ZStack {
            if index < current {
                Circle().fill(CheinColor.success)
                Image(systemName: "checkmark")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
            } else if index == current {
                Circle().fill(tone.color.opacity(0.25)).frame(width: dot * 1.5, height: dot * 1.5)
                Circle().fill(tone.color).frame(width: dot * 1.1, height: dot * 1.1)
            } else {
                Circle().fill(CheinColor.secondaryFill).frame(width: dot * 0.9, height: dot * 0.9)
            }
        }
        .frame(width: dot, height: dot)
        .frame(width: CheinSpace.side * 2)
    }
}

/// The 填写申诉 form (play-arrive f-empty / f-focused / f-filled / f-error / f-loading): reason picker, 说明 (6–200),
/// two optional photo tiles, 提交申诉 docked above the keyboard, 先不申诉 back to the map.
struct ArriveAppealForm: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @State private var reason: String?
    @State private var note = ""
    @State private var sitePhoto: Image?
    @State private var siteFixture = false
    @State private var mapShot: Image?
    @State private var siteItem: PhotosPickerItem?
    @State private var mapItem: PhotosPickerItem?
    @State private var picking = false
    @State private var help = false
    @State private var sending = false
    /// The f-error fixture's inline error; any edit clears it (the kit rule then validates as you type).
    @State private var errorShown = false
    @FocusState private var noteFocus: Bool

    private var state: String { session.state }
    private func t(_ zh: String, _ en: String) -> String { L20Copy.both(zh, en).text(lang) }
    private static let reasons: [(String, String)] = [("定位漂移", "GPS drift"), ("站点位置不准", "The stop is in the wrong place"), ("现场施工，需要绕行", "Construction, had to detour"), ("其他", "Other")]
    private var valid: Bool { reason != nil && note.trimmingCharacters(in: .whitespacesAndNewlines).count >= 6 && !errorShown }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                CheinBackButton { session.back() }
                Spacer(minLength: 0)
                CheinHelpButton { help = true }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            CheinFormPage(t("填写申诉", "Appeal"), subtitle: t("老码头 · 第 3 站 · 距离 41 m · 精度 ±11 m", "Old Pier · stop 3 · 41 m away · accuracy ±11 m")) {
                CheinPickerField(t("申诉理由", "Reason"), value: reason.map { r in t(r, Self.reasons.first { $0.0 == r }?.1 ?? r) }) { picking = true }
                CheinTextField(
                    t("说明", "Details"),
                    text: $note,
                    limit: 200,
                    rule: CheinFieldRule(minLength: 6, message: CheinCopy(zh: "至少 6 个字，说清楚当时的情况", en: "At least 6 characters — say what happened")),
                    error: errorShown ? t("至少 6 个字，说清楚当时的情况", "At least 6 characters — say what happened") : nil,
                    multiline: true,
                    focus: $noteFocus
                )
                CheinFormGroupTitle(t("照片（选填）", "Photos (optional)"))
                CheinSplitFields {
                    PhotosPicker(selection: $siteItem, matching: .images) {
                        ArriveMediaTile(title: t("现场照片", "Photo on site"), image: sitePhoto, fixture: siteFixture ? "fe-night.jpg" : nil)
                    }
                    .buttonStyle(PlayPressStyle())
                    PhotosPicker(selection: $mapItem, matching: .images) {
                        ArriveMediaTile(title: t("定位截图", "Location screenshot"), image: mapShot, fixture: nil)
                    }
                    .buttonStyle(PlayPressStyle())
                }
            } dock: {
                VStack(spacing: CheinFormMetrics.buttonGap) {
                    CheinCapsuleButton(t("提交申诉", "Submit appeal"), isLoading: sending || state == "f-loading") { submit() }
                        .disabled(!valid && !(sending || state == "f-loading"))
                    CheinCapsuleButton(t("先不申诉", "Not now"), kind: .secondary, haptic: .light) { session.setState("too-far") }
                }
            }
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .task(id: state) { seed() }
        .onChange(of: note) { _, next in
            if errorShown, next != "到了" { errorShown = false }
        }
        .onChange(of: siteItem) { _, item in load(item) { sitePhoto = $0; siteFixture = false } }
        .onChange(of: mapItem) { _, item in load(item) { mapShot = $0 } }
        .sheet(isPresented: $picking) {
            CheinSearchSheet(
                title: t("申诉理由", "Reason"),
                options: Self.reasons.map { CheinPickerOption(id: $0.0, title: t($0.0, $0.1)) },
                selectedID: reason,
                searchable: false
            ) { option in
                reason = option.id
                picking = false
            }
        }
        .alert(t("申诉怎么处理", "How appeals work"), isPresented: $help) {
            Button(t("知道了", "OK"), role: .cancel) {}
        } message: {
            Text(t("主办方会对照你的定位轨迹和照片，24 小时内给出结果；通过后这一站记为已到达。", "The organiser checks your location trail and photos and decides within 24 hours; if accepted, this stop counts as arrived."))
        }
    }

    /// Fixture values per state (forms-1219g `st.v(filled, focused)`).
    private func seed() {
        guard CheinData.samplesAllowed else { return }
        errorShown = state == "f-error"
        switch state {
        case "f-empty":
            reason = nil; note = ""; siteFixture = false
        case "f-focused":
            reason = nil; note = "我就站在"; siteFixture = false
            Task { try? await Task.sleep(nanoseconds: 350_000_000); noteFocus = true }
        case "f-error":
            reason = "定位漂移"; note = "到了"; siteFixture = true
        case "f-filled", "f-loading":
            reason = "定位漂移"; note = "我就站在老码头门口，定位一直跳到江对面。"; siteFixture = true
        default:
            break
        }
    }

    private func submit() {
        guard valid, !sending else { return }
        noteFocus = false
        sending = true
        Task {
            try? await Task.sleep(nanoseconds: 700_000_000)
            sending = false
            session.setState("appeal-sent")
            session.report(L20Copy.both("申诉已提交，等待处理", "Appeal submitted"), haptic: .success)
        }
    }

    private func load(_ item: PhotosPickerItem?, into apply: @escaping (Image) -> Void) {
        guard let item else { return }
        Task {
            guard let data = try? await item.loadTransferable(type: Data.self), let image = PhotoKit.image(data) else { return }
            withAnimation(CheinMotion.pop) { apply(image) }
        }
    }
}

/// `P.fk.media` tile at 1.12 : 1 on the card fill: ＋ and the caption, or the picture with the caption pill.
private struct ArriveMediaTile: View {
    let title: String
    let image: Image?
    let fixture: String?

    var body: some View {
        Color.clear
            .aspectRatio(1.12, contentMode: .fit)
            .overlay {
                ZStack(alignment: .bottomLeading) {
                    CheinColor.surface
                    if let image {
                        image.resizable().scaledToFill()
                    } else if let fixture {
                        CheinPicture(fixture)
                    }
                    if image == nil && fixture == nil {
                        VStack(spacing: 6) {
                            Image(systemName: "plus").font(.chein(.title3))
                            Text(title).font(.chein(.caption))
                        }
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        Text(title)
                            .font(.chein(.caption, weight: .medium))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, CheinRadius.xs)
                            .padding(.vertical, 3)
                            .background(CheinColor.ground.opacity(0.6), in: Capsule())
                            .padding(10)
                    }
                }
            }
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .contentShape(CheinRadius.continuous(CheinRadius.card))
            .accessibilityLabel(Text(title))
    }
}
