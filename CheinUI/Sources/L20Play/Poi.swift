import CheinDesign
import CheinRoute
import SwiftUI

// poi-challenge: official place challenge — photo proof → quiz → medal, one screen at a time.
// The too-far pill and every error copy are kept (`proto/pages/gameplay/poi-challenge.js`).

struct PoiChallengePage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.openURL) private var openURL
    @EnvironmentObject private var session: L20Session
    @StateObject private var live = L20PoiLiveModel()
    @State private var retryTask: Task<Void, Never>?
    @State private var retried = 0
    @State private var finished = 0

    /// Live data when the app registered it; nil keeps the prototype sample (previews, CheinHost, tests).
    private var data: L20PlayData? { l20PoiData() }

    @ViewBuilder var body: some View {
        PlayScreen(navTitle: "") {
            Group {
                switch session.state {
                case "loading":
                    FidADetailSkeleton()
                        .padding(.top, CheinSpace.rowHeight + CheinSpace.titleToContent + CheinRadius.s)
                case "missing-param":
                    VStack(spacing: CheinSpace.cardGap / 2) {
                        Txt("挑战暂时打不开", style: .title3, weight: .bold, align: .center).frame(maxWidth: .infinity)
                        Txt("没有找到这个地点", role: .secondary, align: .center).frame(maxWidth: .infinity)
                        mapBack
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, PlayMeasure.tile + CheinRadius.xs)
                case "error":
                    failure(system: "exclamationmark.triangle", detail: live.loadMessage ?? "这个地点的挑战暂未开放",
                            retry: data == nil || live.loadRetryable)
                case "signed-out":
                    // State-gap lane (play): the medal goes to the player's badge wall, so a guest logs in first.
                    StateBox(
                        system: "person", title: "登录后开始挑战", detail: "完成挑战的勋章会放进你的徽章墙", action: "登录",
                        go: { session.open(CheinLink.to("login")) },
                        link: "返回地图",
                        linkGo: {
                            cancelRetry()
                            session.back()
                        }
                    )
                    .padding(.top, PlayMeasure.tile - CheinRadius.s - CheinSpace.sectionTop - CheinRadius.s + 2)
                    .onAppear {
                        // Back from 登录 with an account: load the place instead of staying on the guest box.
                        guard let data, data.l20SignedIn, session.pageID == "poi-challenge" else { return }
                        Task { @MainActor in await load(data) }
                    }
                case "offline":
                    failure(system: "exclamationmark.triangle", detail: "网络异常，请重试", retry: true)
                case "too-far-block", "offline-poi", "node-offline", "no-location", "pending",
                     "photo-missing", "photo-addr", "photo-account", "photo-check":
                    failure(system: "exclamationmark.triangle", detail: blockedDetail(session.state), retry: true)
                case "unconfigured":
                    // Review state only. Live `enter()` still maps notConfigured onto error.
                    StateBox(system: "exclamationmark.triangle", title: "这个地点还没有配置挑战", action: "返回地图") {
                        session.back()
                    }
                    .padding(.top, PlayMeasure.tile - CheinRadius.s)
                case "done", "repeat":
                    medal
                case "quiz":
                    quizStep
                case "wrong":
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Banner(zh: "答案不正确", role: .destructive)
                            .padding(.horizontal, CheinSpace.side)
                        quizStep
                    }
                default:
                    if let node = live.node, live.step == "quiz", node.hasQuiz {
                        quizStep
                        // A too-far answer on the quiz step shows the same 还差 N 米 · 开始导航 pill as the photo step.
                        if session.state == "too-far" {
                            tooFar
                                .padding(.top, CheinSpace.cardGap)
                                .fidARise()
                        }
                    } else {
                        photo
                        // parity-ref poi-challenge@too-far: the 还差 230 米 · 开始导航 pill sits right under the photo step.
                        if session.state == "too-far" {
                            tooFar
                                .padding(.top, CheinSpace.cardGap)
                                .fidARise()
                        }
                    }
                }
            }
            .id(session.state)
            .transition(.opacity)
        } bottom: {
            EmptyView()
        }
        .animation(CheinMotion.glass, value: session.state)
        .cheinHaptic(.success, trigger: finished)
        .task(id: session.params["poiId"] ?? "") {
            guard session.pageID == "poi-challenge", let data else { return }
            // Back from 徽章墙 or 城市签: the finished place stays as it is, no second read (offline it would turn into an error).
            guard !L20PoiLiveRule.keepsFinished(state: session.state, loaded: live.loadedID, wanted: poiID) else { return }
            await load(data)
        }
    }

    // MARK: - Live

    private var poiID: Int? {
        guard let raw = session.params["poiId"]?.trimmingCharacters(in: .whitespaces), let id = Int(raw), id > 0 else { return nil }
        return id
    }

    /// MP `_load`: no poiId → 没有找到这个地点; completed → 已收藏; status ≠ 1 → 暂未开放; photo step first, then quiz.
    private func load(_ data: L20PlayData) async {
        guard let id = poiID else {
            live.loadedID = nil
            session.setState("missing-param")
            return
        }
        live.loadedID = id
        live.note = nil
        // Guests: the place read and the complete both need a player account (the old screen was signed-in only),
        // so a guest sees the prototype `signed-out` state (登录后开始挑战 + 登录) instead of an error box.
        guard data.l20SignedIn else {
            live.loadMessage = nil
            live.loadRetryable = true
            session.setState("signed-out")
            return
        }
        session.setState("loading")
        let result: CheinLoad<L20PoiNode> = await data.l20PoiNode(id: id)
        guard !Task.isCancelled, session.pageID == "poi-challenge", live.loadedID == id else { return }
        switch result {
        case .loaded(let node):
            live.node = node
            live.medalName = node.name
            enter(node)
        case .empty:
            live.node = nil
            session.setState("missing-param")
        case .failed(let message):
            live.loadMessage = message
            live.loadRetryable = true
            session.setState("offline")
        case .loading:
            break
        }
    }

    private func enter(_ node: L20PoiNode) {
        if node.completed {
            session.setState("repeat")
            return
        }
        switch node.availability {
        case .notOpen:
            live.loadMessage = "这个地点的挑战暂未开放"
            live.loadRetryable = false
            session.setState("error")
        case .notConfigured:
            live.loadMessage = "还没有配置挑战"
            live.loadRetryable = false
            session.setState("error")
        case .open:
            let first: String = node.photoRequired || !node.hasQuiz ? "photo" : "quiz"
            live.step = first
            session.setState(first)
        }
    }

    private func upload(_ jpeg: Data, width: Int, height: Int) {
        guard let data, let node = live.node, !live.uploading else { return }
        live.photoJPEG = jpeg
        live.photoURL = nil
        live.note = nil
        live.uploading = true
        Task { @MainActor in
            let result: L20PoiPhotoResult = await data.l20PoiUploadPhoto(id: node.id, jpeg: jpeg, width: width, height: height)
            live.uploading = false
            guard live.photoJPEG == jpeg else { return }
            switch result {
            case .uploaded(let url):
                live.photoURL = url
            case .failed(let message):
                live.note = message
            case .unavailable:
                live.note = L20Copy.s("登录后才能完成挑战").text(lang)
            }
        }
    }

    /// 提交 on the photo step: with a quiz it opens the quiz (the answer and photo go up together, as MP `onPick`).
    private func photoSubmit() {
        guard let node = live.node, live.photoURL != nil else { return }
        if node.hasQuiz {
            live.note = nil
            live.step = "quiz"
            session.setState("quiz")
        } else {
            submit(optionIndex: nil)
        }
    }

    private func submit(optionIndex: Int?) {
        guard let data, let node = live.node, !live.submitting else { return }
        live.submitting = true
        live.note = nil
        let current: String = session.state == "too-far" ? live.step : session.state
        Task { @MainActor in
            // O6 `answer.submit`: the request out → its result applied.
            let interval = CheinPerf.begin(.submitAnswer)
            defer { interval.end() }
            let result: L20PoiSubmitResult = await data.l20PoiSubmit(node: node, photoURL: live.photoURL, optionIndex: optionIndex)
            live.submitting = false
            guard session.pageID == "poi-challenge", live.loadedID == node.id else { return }
            switch result {
            case .done(let medalName, let alreadyClaimed):
                live.medalName = medalName.isEmpty ? node.name : medalName
                live.gapMeters = nil
                finished += 1
                session.setState(alreadyClaimed ? "repeat" : "done")
            case .rejected(let message):
                if L20PoiLiveRule.isWrongAnswer(message) { live.wrongAnswers += 1 }
                live.note = message
                if session.state == "too-far" { session.setState(current) }
            case .retakePhoto(let message):
                live.photoURL = nil
                live.photoJPEG = nil
                live.step = "photo"
                live.note = message
                session.setState("photo")
            case .tooFar(.none, let message):
                // No location at all (refused, or no fix): nobody measured a distance, so no 还没到这里 pill.
                live.gapMeters = nil
                live.note = message
                if session.state == "too-far" { session.setState(current) }
            case .tooFar(.some(let gap), _):
                live.gapMeters = gap
                // The quiz step stays the quiz step (also after 答案不正确), so the distance pill is drawn under it.
                live.step = current == "wrong" ? "quiz" : current
                session.setState("too-far")
            case .failed(let message):
                live.note = message
            case .unavailable:
                live.note = L20Copy.s("登录后才能完成挑战").text(lang)
            }
        }
    }

    // MARK: - Steps

    @ViewBuilder private var quizStep: some View {
        if let node = live.node, data != nil {
            L20PoiLiveQuiz(live: live, node: node) { index in submit(optionIndex: index) }
                .padding(.horizontal, CheinSpace.side)
        } else if data != nil {
            FidADetailSkeleton()
        } else {
            QuizKit(
                lead: "官方地点挑战",
                title: "抬头看看步高里牌楼正上方，这座里弄建成于哪一年？",
                options: [
                    ("1925", false, "早了几年。"),
                    ("1930", true, "1930 年的红瓦牌楼至今稳稳立在梧桐树影里。"),
                    ("1937", false, "晚了几年。"),
                    ("1943", false, "这是永嘉路改名那年。")
                ],
                hints: ["牌楼正中上方刻着四位数字。"],
                onContinue: { session.setState("done") }
            )
            .padding(.horizontal, CheinSpace.side)
        }
    }

    /// Block reasons from `poi-challenge.js`. Unknown states keep the generic not-open line.
    private func blockedDetail(_ state: String) -> String {
        switch state {
        case "too-far-block":
            return "离据点太远，请到店后再完成"
        case "offline-poi":
            return "据点未开放或已下线"
        case "node-offline":
            return "节点未上线"
        case "no-location":
            return "缺少定位"
        case "pending":
            return "结果还没确认，请稍后重试"
        case "photo-missing":
            return "请上传拍照打卡照片"
        case "photo-addr":
            return "照片地址不合法，请重新上传"
        case "photo-account":
            return "照片未上传成功或不属于当前账号，请重新拍摄上传"
        case "photo-check":
            return "照片校验暂不可用，请稍后重试"
        default:
            return "这个地点的挑战暂未开放"
        }
    }

    /// `ui.error` box: 重试 runs busy for 0.9 s, plays success, then reopens the photo step.
    /// Live: 重试 reloads the place; a non-retryable reason offers only 返回地图.
    /// `ui.error` 160 pt down: the c7 state box (warn tile, 挑战暂时打不开, the reason, 重试) and 返回地图 under it.
    private func failure(system: String, detail: String, retry: Bool) -> some View {
        let retryAction: (() -> Void)? = retry ? { retryFailed() } : nil
        return StateBox(
            system: system,
            title: "挑战暂时打不开",
            detail: detail,
            action: retry ? "重试" : nil,
            busy: retryTask != nil,
            go: retryAction,
            link: "返回地图",
            linkGo: {
                cancelRetry()
                session.back()
            }
        )
        .padding(.top, PlayMeasure.tile - CheinRadius.s)
        .cheinHaptic(.success, trigger: retried)
        .onDisappear {
            // Live: the read itself replaces this box with the skeleton. Cancelling it here dropped its answer, and the
            // page stayed on the skeleton for good; 返回地图 cancels it, and `load` ignores an answer for another page.
            if data == nil { cancelRetry() }
        }
    }

    private func retryFailed() {
        guard retryTask == nil else { return }
        let failedState = session.state
        if let data {
            retryTask = Task { @MainActor in
                await load(data)
                retryTask = nil
                if session.state != "offline" { retried += 1 }
            }
            return
        }
        retryTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard !Task.isCancelled else { return }
            retryTask = nil
            guard session.pageID == "poi-challenge", session.state == failedState else { return }
            retried += 1
            session.setState("photo")
        }
    }

    private func cancelRetry() {
        retryTask?.cancel()
        retryTask = nil
    }

    /// `返回地图`: a plain secondary-ink text button, full width, 44 pt.
    private var mapBack: some View {
        Tap(action: {
            cancelRetry()
            session.back()
        }, haptic: .light) {
            Txt("返回地图", role: .secondary, align: .center)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
    }

    @ViewBuilder private var photo: some View {
        if let node = live.node, data != nil {
            L20PoiLivePhoto(live: live, node: node, onShot: { jpeg, width, height in
                upload(jpeg, width: width, height: height)
            }, onSubmit: { photoSubmit() })
            .padding(.horizontal, CheinSpace.side)
        } else if data != nil {
            FidADetailSkeleton()
        } else {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
                Txt("建国西路 170 弄", style: .footnote, weight: .semibold, role: .tertiary)
                PhotoKit(
                    title: "步高里牌楼",
                    note: "拍下你到达这里的样子",
                    requirement: "画面包含牌楼或「步高里」三个字",
                    onContinue: { session.setState("quiz") }
                )
                .environment(\.photoKitInlineActions, true)
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    /// The 还差 230 米 + 开始导航 pill under the photo step.
    private var tooFar: some View {
        HStack(spacing: CheinSpace.cardGap / 2) {
            if data != nil {
                if let gap = live.gapMeters {
                    Txt("还差 \(gap) 米", en: "\(gap) m to go", style: .subhead, weight: .semibold)
                } else {
                    Txt("还没到这里", en: "Not there yet", style: .subhead, weight: .semibold)
                }
            } else {
                Txt("还差 230 米", style: .subhead, weight: .semibold)
            }
            Tap(action: { navigate() }, haptic: .light) {
                Text(L20Copy.s("开始导航").text(lang))
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .underline()
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
        }
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
        .frame(minHeight: CheinHit.minimum)
        .background(CheinColor.surface, in: Capsule())
        .shadow(color: CheinColor.ground.opacity(0.5), radius: CheinSpace.cardGap, y: CheinRadius.xs)
        .frame(maxWidth: .infinity)
    }

    /// Prototype `tn-open` with tn=poi. play-nav belongs to L19; previews that cannot open it keep Maps.
    private func navigate() {
        // Live: play-nav is the prototype's scripted turn card (fixed street and distance), so a live stop opens
        // walking directions in Maps to its own coordinates instead.
        if data == nil, CheinRoute.canOpen("play-nav") {
            session.open("play-nav", state: "navigating", params: ["tn": "poi"])
            return
        }
        guard data != nil, let node = live.node, let lat = node.latitude, let lng = node.longitude else {
            if data == nil {
                session.report("已在地图打开步行导航")
            } else {
                session.report(L20Copy.both("这一站还没有位置，暂时不能导航", "This stop has no location yet, so navigation isn't available"), haptic: .warning)
            }
            return
        }
        var parts = URLComponents(string: "https://maps.apple.com/")
        parts?.queryItems = [
            URLQueryItem(name: "daddr", value: "\(lat),\(lng)"),
            URLQueryItem(name: "dirflg", value: "w"),
            URLQueryItem(name: "q", value: node.name)
        ]
        if let url = parts?.url {
            openURL(url)
            session.report("已在地图打开步行导航")
        }
    }

    private var medal: some View {
        let again = session.state == "repeat"
        let amber = CheinColor.d20Gold
        let liveNode: L20PoiNode? = data == nil ? nil : live.node
        return VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(RadialGradient(
                        colors: [CheinColor.d20Light, amber],
                        center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 191
                    ))
                    .shadow(color: amber.opacity(0.4), radius: 30, y: 20)
                Canvas { context, size in
                    // proto.js medal glyph, 24 × 24 viewBox.
                    context.scaleBy(x: size.width / 24, y: size.height / 24)
                    context.fill(Path(ellipseIn: CGRect(x: 6.5, y: 9.5, width: 11, height: 11)), with: .color(CheinColor.primaryText))
                    context.opacity = 0.6
                    var ribbon = Path()
                    ribbon.addLines([CGPoint(x: 7, y: 2), CGPoint(x: 11, y: 2), CGPoint(x: 13, y: 8), CGPoint(x: 9, y: 8)])
                    ribbon.closeSubpath()
                    ribbon.addLines([CGPoint(x: 17, y: 2), CGPoint(x: 13, y: 2), CGPoint(x: 11, y: 8), CGPoint(x: 15, y: 8)])
                    ribbon.closeSubpath()
                    context.fill(ribbon, with: .color(CheinColor.primaryText))
                }
                .frame(width: 90, height: 90)
            }
            .frame(width: 200, height: 200)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .fidARise()
            .accessibilityHidden(true)
            if let liveNode {
                let caption: String = live.medalName.isEmpty || live.medalName == liveNode.name ? liveNode.name : "\(liveNode.name) · \(live.medalName)"
                Txt(caption, en: caption, style: .caption, weight: .semibold, role: .tertiary, align: .center)
                    .frame(maxWidth: .infinity)
            } else if data == nil {
                Txt("步高里 · 1930", style: .caption, weight: .semibold, role: .tertiary, align: .center)
                    .frame(maxWidth: .infinity)
            }
            Txt(again ? "这枚勋章已经收藏过" : "地点挑战完成", style: .title1, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
                .tracking(0.56)
                .padding(.top, 6)
                .accessibilityAddTraits(.isHeader)
            Txt(again ? "再完成一次不会重复发放" : "勋章已放进徽章墙", style: .footnote, role: .tertiary, align: .center)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinRadius.xs)
            Color.clear.frame(height: 58)
            if CheinCityStampGate.isOpen {
                PButton("写一张城市签") {
                    if let liveNode {
                        session.open(CheinLink.to("city-stamp"), params: ["kind": "sign", "place": liveNode.name])
                    } else {
                        session.open(CheinLink.to("city-stamp"))
                    }
                }
            }
            PButton("查看徽章墙", kind: .secondary) {
                if let code = liveNode?.badgeCode, !code.isEmpty {
                    session.open(CheinLink.to("badges"), params: ["badgeCode": code])
                } else {
                    session.open(CheinLink.to("badges"))
                }
            }
            .padding(.top, 10)
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

/// `ui.skeleton('detail')`: 260 pt hero, title + subtitle bars, two 120 pt blocks; pulses unless Reduce Motion.
struct FidADetailSkeleton: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var dim = false

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap * 0.75) {
            Rectangle().fill(CheinColor.surface)
                .frame(height: PlayMeasure.tile + CheinSpace.rowHeight + CheinRadius.xs * 2)
            VStack(alignment: .leading, spacing: CheinSpace.cardGap * 0.75) {
                GeometryReader { proxy in
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap * 0.75) {
                        bar.frame(width: proxy.size.width * 0.7, height: CheinSpace.titleToContent + CheinRadius.xs / 2)
                        bar.frame(width: proxy.size.width * 0.5, height: CheinSpace.side)
                    }
                }
                .frame(height: CheinSpace.titleToContent + CheinSpace.side + CheinSpace.cardGap)
                bar.frame(height: CheinSpace.rowHeight * 2 - CheinRadius.xs / 2)
                bar.frame(height: CheinSpace.rowHeight * 2 - CheinRadius.xs / 2)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.cardGap / 4)
        }
        .opacity(dim ? 0.55 : 1)
        .onAppear {
            guard !reduce else { return }
            withAnimation(CheinMotion.sheet.speed(0.3).repeatForever(autoreverses: true)) { dim = true }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(L20Copy.s("正在加载").text(lang)))
    }

    private var bar: some View {
        CheinRadius.continuous(CheinRadius.s).fill(CheinColor.surface)
    }
}
