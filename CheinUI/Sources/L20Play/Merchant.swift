import CheinAssets
import CheinDesign
import SwiftUI

struct PlayMerchantPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @State private var scrolled = false
    @State private var arrivedTick = 0

    @ViewBuilder var body: some View {
        ZStack(alignment: .top) {
            CheinColor.ground.ignoresSafeArea()
            switch session.state {
            case "loading":
                SkeletonBlock(rows: 6).padding(.top, CheinSpace.rowHeight)
            case "empty":
                StateBox(system: "exclamationmark.triangle", title: "链接已失效", action: "返回") { session.back() }
                    .padding(.top, CheinSpace.rowHeight)
            case "signed-out":
                StateBox(system: "person", title: "登录后查看", detail: "登录后才能到店打卡和出示核销码", action: "登录") {
                    session.open(CheinLink.to("login"))
                }
                .padding(.top, CheinSpace.rowHeight)
            case "normal", "arrived", "photo", "done", "receipt-unknown", "supply-exited":
                content
            default:
                content
            }
            PlayNav(title: session.shop.name, showTitle: scrolled && isContent)
                .background {
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .ignoresSafeArea(edges: .top)
                        .opacity(scrolled && isContent ? 1 : 0)
                }
                .animation(CheinMotion.glass, value: scrolled)
        }
        .onChange(of: session.state) { _, next in
            if next == "done" { arrivedTick += 1 }
        }
        .cheinHaptic(.success, trigger: arrivedTick)
        .overlay {
            LaneLayer(owned: [.merchantGame, .merchantTask, .merchantMore, .merchantCode, .merchantRate])
        }
    }

    private var isContent: Bool {
        !["loading", "empty", "signed-out"].contains(session.state)
    }

    private var step: Int {
        switch session.state {
        case "arrived", "receipt-unknown": return 1
        case "photo": return 2
        case "done": return 3
        default: return 0
        }
    }

    private var content: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    GeometryReader { proxy in
                        Color.clear.preference(key: PlayScrollKey.self, value: proxy.frame(in: .named("merchant-scroll")).minY)
                    }
                    .frame(height: 0)
                    hero
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Text(L20Copy.s(tag).text(lang))
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(session.state == "done" ? CheinColor.success : CheinColor.textPrimary)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinSpace.side + CheinRadius.xs)
                            .background(session.state == "done" ? CheinColor.success.opacity(0.18) : CheinColor.secondaryFill, in: Capsule())
                        Text(L20Copy.s(session.shop.name).text(lang))
                            .font(.chein(.title1, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, -CheinSpace.sectionTop)
                    .animation(CheinMotion.pop, value: session.state)
                    HStack(alignment: .top, spacing: CheinSpace.sectionTop) {
                        fact("营业", "10:00–21:00", en: "10:00–21:00")
                        fact("现场", session.shop.crowd, en: L20Copy.s(session.shop.crowd).en)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    banner
                    Txt("现场记录", style: .footnote, weight: .semibold, role: .secondary)
                        .padding(.horizontal, CheinSpace.side)
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, item in
                        stepRow(index: index, title: item.0, detail: item.1)
                    }
                    Txt("到店、拍照、核销三步都在现场完成；本店权益每人一次。", role: .secondary)
                        .padding(.horizontal, CheinSpace.side)
                    shopFacts
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .coordinateSpace(name: "merchant-scroll")
            .ignoresSafeArea(edges: .top)
            .onPreferenceChange(PlayScrollKey.self) { y in
                // proto.js: the clear nav takes the hero title once it passes offsetTop - 70.
                let next = y < -(352 - CheinSpace.rowHeight - CheinSpace.side)
                if next != scrolled { scrolled = next }
            }
            bar
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinSpace.side)
                .background(
                    LinearGradient(
                        stops: [.init(color: CheinColor.ground.opacity(0), location: 0), .init(color: CheinColor.ground, location: 0.35)],
                        startPoint: .top, endPoint: .bottom
                    )
                    .padding(.top, -CheinSpace.side)
                    .ignoresSafeArea(edges: .bottom)
                )
        }
    }

    private var hero: some View {
        ZStack(alignment: .bottom) {
            CheinColor.surface
            CheinPicture("gameplay/\(session.shop.photo).jpg")
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0.35), location: 0),
                    .init(color: CheinColor.ground.opacity(0), location: 0.3),
                    .init(color: CheinColor.ground, location: 1)
                ],
                startPoint: .top, endPoint: .bottom
            )
        }
        .frame(height: 352)
        .frame(maxWidth: .infinity)
        .clipped()
        .accessibilityHidden(true)
    }

    private func fact(_ kicker: String, _ value: String, en: String) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 4) {
            Txt(kicker, style: .caption, weight: .semibold, role: .secondary)
            Txt(value, en: en, weight: .bold)
        }
    }

    private var shopFacts: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Txt("现场参考", style: .footnote, weight: .semibold, role: .secondary)
                .padding(.horizontal, CheinSpace.side)
            HStack(alignment: .top) {
                stat(session.shop.waiting, "已到店待核销")
                stat("18", "每小时接待")
                stat(session.shop.minutes, "预计等待（分）")
            }
            .padding(.horizontal, CheinSpace.side)
            Txt("本店权益", style: .footnote, weight: .semibold, role: .secondary)
                .padding(.horizontal, CheinSpace.side)
            VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
                Txt("到店有礼 · 小鱼干签一张", weight: .bold)
                Txt("凭核销码领取，每人限一次", role: .secondary)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .overlay {
                CheinRadius.continuous(CheinRadius.card)
                    .stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
            }
            .padding(.horizontal, CheinSpace.side)
            if session.state == "photo" || session.state == "done" {
                Txt("当前门店授权", style: .footnote, weight: .semibold, role: .secondary)
                    .padding(.horizontal, CheinSpace.side)
                VStack(alignment: .leading, spacing: 0) {
                    Txt(
                        "仅 \(session.shop.name) 可按现场事实查看必要信息",
                        en: "Only \(L20Copy.s(session.shop.name).en) can see what the visit needs",
                        style: .footnote,
                        role: .secondary
                    )
                    Tap(action: { session.dialog = .withdrawAuth }, haptic: .warning) {
                        Text(L20Copy.s("撤回授权").text(lang))
                            .font(.chein(.footnote))
                            .underline()
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            Txt("商家信息", style: .footnote, weight: .semibold, role: .secondary)
                .padding(.horizontal, CheinSpace.side)
            PlayCard {
                HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                    Image(systemName: "mappin").foregroundStyle(CheinColor.textPrimary)
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap / 4) {
                        Txt("上海市徐汇区永嘉路 291 弄")
                        Txt("今日 10:00–21:00", role: .secondary)
                    }
                    Spacer(minLength: 0)
                    compact("导航", width: CheinSpace.rowHeight + CheinSpace.side) {
                        session.report("已在地图打开步行导航")
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var tag: String {
        switch session.state {
        case "arrived": return "已到店"
        case "photo": return "照片已记录"
        case "done": return "已核销"
        case "receipt-unknown": return "已到店"
        default: return "待到店"
        }
    }

    @ViewBuilder private var banner: some View {
        switch session.state {
        case "arrived":
            Banner(zh: "已记录到店", role: .success, system: "checkmark")
                .padding(.horizontal, CheinSpace.side)
        case "photo":
            Banner(zh: "到店照片已记录，可以向店员出示核销码", role: .success, system: "checkmark")
                .padding(.horizontal, CheinSpace.side)
        case "done":
            Banner(zh: "商家已核销", role: .success, system: "checkmark")
                .padding(.horizontal, CheinSpace.side)
        case "receipt-unknown":
            Banner(zh: "原到店命令结果待确认，请稍后查询", role: .warning, system: "exclamationmark.triangle")
                .padding(.horizontal, CheinSpace.side)
        case "supply-exited":
            Banner(zh: "门店调整中，暂不能出示核销码", role: .warning, system: "exclamationmark.triangle")
                .padding(.horizontal, CheinSpace.side)
        default:
            EmptyView()
        }
    }

    private var steps: [(String, String)] {
        [
            ("我已到店", "到门口后点下方按钮，用一次定位确认"),
            ("拍摄现场凭证", "拍一张能证明已到店的照片"),
            ("商家核销", "向店员出示核销码")
        ]
    }

    private func stepRow(index: Int, title: String, detail: String) -> some View {
        let finished = index < step
        let current = index == step
        let actionable = current && session.state != "supply-exited"
        return Group {
            if actionable {
                Tap(action: { act(index) }, haptic: .selection) { row(index: index, title: title, detail: detail, finished: finished, current: current) }
            } else {
                row(index: index, title: title, detail: detail, finished: finished, current: current)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func row(index: Int, title: String, detail: String, finished: Bool, current: Bool) -> some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            Text(finished ? "✓" : "\(index + 1)")
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(finished ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(width: 26, height: 26)
                .background(finished ? CheinColor.success : CheinColor.secondaryFill, in: Circle())
                .contentTransition(.opacity)
            VStack(alignment: .leading, spacing: CheinSpace.cardGap / 4) {
                Txt(title, weight: .semibold)
                Txt(detail, style: .footnote, role: .secondary)
            }
            Spacer(minLength: 0)
            if current {
                Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .overlay {
            CheinRadius.continuous(CheinRadius.card)
                .stroke(finished ? CheinColor.textPrimary.opacity(0.3) : .clear, lineWidth: 1)
        }
        .animation(CheinMotion.pop, value: finished)
    }

    private func act(_ index: Int) {
        if index == 0 { session.dialog = .merchantArrive }
        else if index == 1 { session.sheet = .merchantTask }
        else { session.dialog = .merchantConsent }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: CheinSpace.cardGap / 2) {
            Txt(value, en: value, style: .title3, weight: .bold, align: .center)
            Txt(label, style: .caption, role: .secondary, align: .center)
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
    }

    private var bar: some View {
        HStack(alignment: .top, spacing: CheinSpace.cardGap) {
            Tap(action: { session.report("上海市徐汇区永嘉路 291 弄 · 已复制") }, haptic: .light) {
                Image(systemName: "mappin")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minWidth: CheinSpace.rowHeight + CheinSpace.side, minHeight: CheinSpace.cta)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .accessibilityLabel(Text(L20Copy.s("复制地址").text(lang)))
            if session.state != "done" && session.state != "supply-exited" {
                compact("更多", width: CheinSpace.rowHeight + CheinSpace.side) { session.sheet = .merchantMore }
            }
            main
        }
    }

    private func compact(_ title: String, width: CGFloat, action: @escaping () -> Void) -> some View {
        Tap(action: action, haptic: .medium) {
            Text(L20Copy.s(title).text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .frame(minWidth: width, minHeight: CheinSpace.cta)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
        .accessibilityLabel(Text(L20Copy.s(title).text(lang)))
    }

    @ViewBuilder private var main: some View {
        switch session.state {
        case "receipt-unknown":
            FidCBusyPill(zh: "结果待确认 · 点这里确认", kind: .warning, haptic: .light) {
                session.setState("arrived")
            }
        case "supply-exited":
            PButton("门店调整中", enabled: false, reason: "门店调整中，暂不能出示核销码") {}
        case "normal":
            PButton("我已到店") { session.dialog = .merchantArrive }
        case "done":
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                Tap(action: { session.sheet = .merchantRate }, haptic: .medium) {
                    HStack(spacing: CheinSpace.cardGap / 2) {
                        Image(systemName: "star")
                        Text(L20Copy.s("评价").text(lang))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minWidth: CheinSpace.rowHeight + CheinSpace.sectionTop + CheinSpace.side, minHeight: CheinSpace.cta)
                    .background(CheinColor.secondaryFill, in: Capsule())
                }
                .accessibilityLabel(Text(L20Copy.s("评价").text(lang)))
                PButton("已核销", enabled: false, reason: "商家已核销") {}
            }
        case "arrived":
            PButton("去拍照") { session.sheet = .merchantTask }
        default:
            PButton("出示核销码") { session.dialog = .merchantConsent }
        }
    }
}

struct MerchantTaskSheet: View {
    @Environment(\.laneNav) private var laneNav
    @EnvironmentObject private var session: L20Session
    @ViewBuilder var body: some View {
        LaneSheetCard(title: "到店任务") {
            Txt("拍一张能证明已到店的照片", align: .center).frame(maxWidth: .infinity)
            Txt("照片只给门店核对，不公开。", role: .secondary, align: .center).frame(maxWidth: .infinity)
            FidCBusyPill(zh: "去拍照", haptic: .light) {
                laneClose(session, laneNav)
                session.setState("photo")
                session.report("到店照片已记录，可以向店员出示核销码")
            }
            PButton("稍后再拍", kind: .secondary) { laneClose(session, laneNav) }
        }
    }
}

struct MerchantMoreSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.laneNav) private var laneNav
    @EnvironmentObject private var session: L20Session
    @ViewBuilder var body: some View {
        LaneSheetCard(title: "更多") {
            if session.state == "normal" {
                FidCBusyRow(zh: "扫描门店码", system: "qrcode") {
                    laneClose(session, laneNav)
                    session.report("已记录到店")
                    session.setState("arrived")
                }
            } else {
                FidCBusyRow(zh: "拍摄到店凭证", system: "camera", busy: false) { laneOpen(session, laneNav, .merchantTask) }
                FidCBusyRow(zh: "本站任务", system: "dice", busy: false) { laneOpen(session, laneNav, .merchantGame) }
            }
            PButton("取消", kind: .secondary) { laneClose(session, laneNav) }
        }
    }
}

struct MerchantGameSheet: View {
    @Environment(\.laneNav) private var laneNav
    @EnvironmentObject private var session: L20Session
    @ViewBuilder var body: some View {
        LaneSheetCard(title: "本站任务") {
            QuizKit(
                lead: nil,
                title: "店里墙上那张老照片拍的是哪一年？",
                options: [
                    ("1930 年", true, "对，步高里牌楼落成那年。"),
                    ("1943 年", false, "这是永嘉路改名那年。"),
                    ("1966 年", false, "再想想，答案就在店里。")
                ],
                hints: ["照片右下角有一行小字。"],
                onContinue: {
                    laneClose(session, laneNav)
                    session.report("已记在你的收藏里")
                }
            )
        }
    }
}

struct MerchantCodeSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.laneNav) private var laneNav
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        LaneSheetCard(title: "核销码") {
            VStack(spacing: CheinSpace.cardGap) {
                FixtureCode()
                    .accessibilityLabel(Text(L20Copy.s("核销码").text(lang)))
                Txt("\(session.shop.name) · 到店有礼", en: "\(L20Copy.s(session.shop.name).en) · a gift for coming in", weight: .bold, align: .center)
                Txt("出示给店员扫码 · 5 分钟内有效", role: .secondary, align: .center)
                Txt("等待店员扫码…", role: .secondary, align: .center)
                Tap(action: { session.dialog = .withdrawAuth }, haptic: .warning) {
                    Txt("撤回授权", role: .secondary)
                        .frame(minHeight: CheinHit.minimum)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .task {
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            if Task.isCancelled { return }
            guard LaneBoard.shared.lane.contains(.merchantCode) || session.sheet == .merchantCode else { return }
            if LaneBoard.shared.lane.last == .merchantCode {
                LaneBoard.shared.lane.removeLast()
            }
            session.sheet = nil
            session.setState("done")
            session.report("商家已核销")
        }
    }
}

struct MerchantRateSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.laneNav) private var laneNav
    @EnvironmentObject private var session: L20Session

    private var ready: Bool {
        let count = session.reviewText.trimmingCharacters(in: .whitespacesAndNewlines).count
        return session.reviewStars > 0 && count >= 2 && count <= 1000
    }

    private var missing: String {
        if session.reviewStars == 0 { return "先选一个评分" }
        return "体验说明至少 2 个字"
    }

    @ViewBuilder var body: some View {
        LaneSheetCard(title: "评价这家店", complete: ready, missing: missing, onConfirm: {
            laneClose(session, laneNav)
            session.report("评价已提交，审核通过后公开")
        }) {
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(1...5, id: \.self) { star in
                    Tap(action: { session.reviewStars = star }, haptic: .selection) {
                        Image(systemName: star <= session.reviewStars ? "star.fill" : "star")
                            .font(.chein(.title2))
                            .foregroundStyle(CheinColor.warning)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .accessibilityLabel(Text(L20Copy.both("\(star) 星", "\(star) stars").text(lang)))
                }
            }
            .frame(maxWidth: .infinity)
            NoteField(prompt: "填写本次体验（2～1000字）", text: $session.reviewText, minHeight: CheinSpace.fieldHeight * 2)
            if ready {
                FidCBusyPill(zh: "提交评价", haptic: .success) {
                    laneClose(session, laneNav)
                    session.report("评价已提交，审核通过后公开")
                }
            } else {
                PButton("提交评价", enabled: false, reason: missing) {}
            }
        }
        .accessibilityAction(named: Text(L20Copy.both("提交评价", "Submit the review").text(lang))) {
            guard ready else { session.report(missing); return }
            laneClose(session, laneNav)
            session.report("评价已提交，审核通过后公开")
        }
    }
}

struct PlayCirclePage: View {
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        PlayScreen(navTitle: "自由探索") {
            switch session.state {
            case "missing-param":
                StateBox(system: "exclamationmark.triangle", title: "探索链接不完整", action: "返回首页") {
                    session.open(CheinLink.to("home"))
                }
            case "loading":
                VStack(spacing: CheinSpace.cardGap) {
                    ProgressView().tint(CheinColor.textPrimary).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    Txt("正在准备自由探索", weight: .bold, align: .center).frame(maxWidth: .infinity)
                }
                .padding(.top, CheinSpace.sectionTop)
            case "normal":
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Banner(zh: "旧版商圈探索已合并到「自由探索」，正在跳转…", role: .secondary, system: "info.circle")
                    PButton("打开自由探索") { session.open(CheinLink.to("play-session"), state: "free", outcome: "已打开自由探索") }
                }
                .padding(.horizontal, CheinSpace.side)
            default:
                EmptyView()
            }
        }
        .task(id: session.state) {
            guard session.pageID == "play-circle", session.state == "normal" else { return }
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            if Task.isCancelled { return }
            guard session.pageID == "play-circle", session.state == "normal" else { return }
            session.open(CheinLink.to("play-session"), state: "free")
        }
    }
}

/// `ui.group` row with the prototype's icon; `busy` rows spin for 0.9 s like `data-busy` before running.
fileprivate struct FidCBusyRow: View {
    @Environment(\.cheinLang) private var lang
    let zh: String
    let system: String
    var busy = true
    let action: () -> Void
    @State private var working = false
    @State private var taps = 0
    @State private var finished = 0

    @ViewBuilder var body: some View {
        Button {
            guard !working else { return }
            taps += 1
            guard busy else { action(); return }
            working = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: FidCTiming.busy)
                working = false
                finished += 1
                action()
            }
        } label: {
            HStack(spacing: CheinSpace.cardGap) {
                Image(systemName: system)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                Text(L20Copy.s(zh).text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                if working {
                    ProgressView().tint(CheinColor.textSecondary)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .contentShape(Rectangle())
        }
        .buttonStyle(FidCPressStyle(scale: 0.98))
        .cheinHaptic(.selection, trigger: taps)
        .cheinHaptic(.success, trigger: finished)
        .accessibilityLabel(Text(L20Copy.s(zh).text(lang)))
    }
}
