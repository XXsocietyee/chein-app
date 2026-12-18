import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

/// journey-settle (结算四步): normal → rank → rate (→ rated pop-up) → share. Prototype: roam-journey/journey.js.
struct JourneySettlePage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var stars = 0
    @State private var stepHeight: CGFloat?
    @ScaledMetric(relativeTo: .title) private var starSize: CGFloat = 32
    @State private var dimensions = [4, 4, 4]
    @State private var tags: Set<Int> = []
    @State private var spoiler = false
    @State private var review = ""
    @State private var shareTab = 0
    @State private var shownScore = 0.0
    @State private var covers: [L05Cover] = []
    @State private var toast: CheinCopy?
    @State private var submitting = false
    @State private var starTaps = 0
    @State private var pickTaps = 0
    @State private var toggleTaps = 0
    @FocusState private var reviewFocused: Bool

    private let steps = ["normal", "rank", "rate", "share"]
    private let tagCopies: [CheinCopy] = [
        CheinCopy(zh: "故事好", en: "Good story"),
        CheinCopy(zh: "地点选得好", en: "Good places"),
        CheinCopy(zh: "谜题有意思", en: "Clever puzzle"),
        CheinCopy(zh: "路太远", en: "Too far to walk"),
        CheinCopy(zh: "提示不够", en: "Not enough hints"),
        CheinCopy(zh: "太难了", en: "Too hard")
    ]
    private let dimensionCopies: [CheinCopy] = [
        CheinCopy(zh: "故事氛围", en: "Story mood"),
        CheinCopy(zh: "互动玩法", en: "Interactive games"),
        CheinCopy(zh: "路线实景", en: "Route view")
    ]
    private let reviewLimit = 200

    private var blocked: Bool {
        ["loading", "missing-param", "signed-out", "not-ended", "error"].contains(state)
    }
    private var stepKey: String {
        switch state {
        case "rated", "rate-failed", "rate-blocked", "rate-denied":
            return "rate"
        case "poster-fail", "poster-wait":
            return "share"
        default:
            return state
        }
    }
    private var stepIndex: Int {
        steps.firstIndex(of: stepKey) ?? 0
    }
    private var rateNote: CheinCopy? {
        switch state {
        case "rate-failed":
            return CheinCopy(zh: "网络异常，星级和文字已保留，请重试", en: "Network error. Your stars and text are kept. Try again.")
        case "rate-blocked":
            return CheinCopy(zh: "这一局暂时不能评价", en: "This run can't be reviewed right now")
        case "rate-denied":
            return CheinCopy(zh: "评价暂时无法提交", en: "The review can't be submitted right now")
        default:
            return nil
        }
    }
    private var keptLine: String {
        CheinCopy(zh: "钟楼亮灯那一站最好", en: "The clock tower lighting up was the best stop").text(lang)
    }
    /// Centre column padding (`§center{padding:0 24px}`).
    private var column: CGFloat { CheinSpace.titleToContent }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "结算", en: "Checkout")) {
            if blocked {
                ScrollView { blockedBody }
            } else {
                VStack(spacing: 0) {
                    ScrollView {
                        live
                            .padding(.top, 10)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { stepHeight = $0 }
                    }
                    .frame(maxHeight: stepHeight)
                    .scrollDismissesKeyboard(.interactively)
                    cta.padding(.bottom, -CheinRadius.s)
                }
            }
        }
        .overlay {
            if state == "rated" {
                L05RptThanks { state = "share" }
                    .transition(.opacity)
            }
        }
        .animation(reduce ? nil : CheinMotion.glass, value: state == "rated")
        .overlay {
            L05SheetStack(covers: $covers) { cover in
                if cover.kind == "share" {
                    L05ShareSheet { toast = $0 }
                }
            }
        }
        .l05Toast($toast)
        .cheinHaptic(.selection, trigger: starTaps)
        .cheinHaptic(.selection, trigger: pickTaps)
        .cheinHaptic(.selection, trigger: toggleTaps)
        .onAppear { enter(state) }
        .onChange(of: state) { _, value in enter(value) }
        .task(id: state) { await countScore() }
    }

    // MARK: states

    @ViewBuilder
    private var blockedBody: some View {
        switch state {
        case "loading":
            L05RptDetailSkeleton()
        case "missing-param":
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back"), boxed: true) { l05.back() }
        case "signed-out":
            L05Status(symbol: "person", title: CheinCopy(zh: "登录后查看结算", en: "Log in to view settlements"), actionTitle: CheinCopy(zh: "登录", en: "Log in"), boxed: true) { l05.open(CheinLink.to("login")) }
        case "not-ended":
            L05Status(symbol: "clock", title: CheinCopy(zh: "这一局还没结束", en: "This game isn't over yet"), boxed: true)
        default:
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "结算暂未加载", en: "Settlement hasn’t loaded yet"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), boxed: true, busy: true) { state = "normal" }
        }
    }

    @ViewBuilder
    private var live: some View {
        VStack(spacing: 0) {
            dots
                .padding(.bottom, CheinRadius.s - 2)
            switch stepKey {
            case "rank": rankBody
            case "rate": rateBody
            case "share": shareBody
            default: summaryBody
            }
        }
        .padding(.bottom, stepKey == "rate" || stepKey == "share" ? 0 : CheinSpace.side)
    }

    /// `§dots`: four 22 × 4 bars, lit up to the current step (background .3 s).
    private var dots: some View {
        HStack(spacing: CheinRadius.xs - 2) {
            ForEach(0..<steps.count, id: \.self) { index in
                Capsule()
                    .fill(index <= stepIndex ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.2))
                    .frame(width: CheinSpace.titleToContent - 2, height: CheinRadius.xs / 2)
            }
        }
        .animation(reduce ? nil : CheinMotion.glass, value: stepIndex)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(lang == .en ? "Step \(stepIndex + 1) of \(steps.count)" : "第 \(stepIndex + 1) 步，共 \(steps.count) 步"))
    }

    // MARK: normal

    private var summaryBody: some View {
        VStack(spacing: 0) {
            L05RptTrophy()
            L05Text(copy: CheinCopy(zh: "已通关", en: "Cleared"), style: .subhead, color: CheinColor.textSecondary, align: .center)
                .l05RptRise(1)
            L05Text(copy: L05ReportData.theme, style: .title1, weight: .heavy, align: .center)
                .padding(.top, CheinRadius.xs / 2)
                .l05RptRise(2)
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs / 2) {
                L05Text(copy: CheinCopy(zh: "本关", en: "This level"), style: .body)
                Text(CheinCopy(zh: "第 3 名", en: "3rd place").text(lang))
                    .font(.chein(.title1, weight: .black))
                    .italic()
                    .tracking(1)
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, CheinRadius.xs / 2)
            .accessibilityElement(children: .combine)
            .l05RptRise(3)
            summaryGrid
                .padding(.vertical, CheinSpace.side)
                .l05RptRise(4)
            L05HitButton(action: { state = "share" }) { stubTicket }
                .accessibilityLabel(Text(CheinCopy(zh: "点击放大 / 保存纪念票根", en: "Tap to enlarge / save the souvenir ticket stub").text(lang)))
                .padding(.vertical, CheinSpace.side)
                .l05RptRise(5)
            if !CheinData.liveFlag, CheinPlatformPass.enabled {
                L05HitButton(action: { l05.open(CheinLink.to("market")) }) { passRow }
                    .l05RptRise(6)
            }
        }
        .padding(.horizontal, column)
    }

    private var summaryGrid: some View {
        HStack(spacing: 0) {
            VStack(spacing: CheinRadius.xs / 2) {
                Text("\(Int(shownScore.rounded()))")
                    .font(.chein(.title2, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                    .contentTransition(.identity)
                L05Text(copy: CheinCopy(zh: "分数", en: "Score"), style: .caption, color: CheinColor.textTertiary, align: .center)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(lang == .en ? "Score 905" : "分数 905"))
            statDivider
            statBlock("6/6", CheinCopy(zh: "节点", en: "Stop"))
            statDivider
            statBlock(CheinCopy(zh: "海报", en: "Poster").text(lang), CheinCopy(zh: "开局", en: "Round start"))
        }
        .padding(.vertical, CheinSpace.side + 2)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private var statDivider: some View {
        Rectangle()
            .fill(CheinColor.textPrimary.opacity(0.1))
            .frame(width: 0.5, height: CheinSpace.titleToContent * 2)
    }

    private func statBlock(_ value: String, _ label: CheinCopy) -> some View {
        VStack(spacing: CheinRadius.xs / 2) {
            Text(value)
                .font(.chein(.title2, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            L05Text(copy: label, style: .caption, color: CheinColor.textTertiary, align: .center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// `§ticket` 200 wide: 90 pt photo + "点击放大 / 保存纪念票根".
    private var stubTicket: some View {
        VStack(alignment: .leading, spacing: 0) {
            photo(L05Pic.cover(0))
                .frame(height: CheinSpace.rowHeight + CheinSpace.titleToContent + CheinRadius.xs / 2)
            L05Text(copy: CheinCopy(zh: "点击放大 / 保存纪念票根", en: "Tap to enlarge / save the souvenir ticket stub"), style: .caption, color: CheinColor.primaryText)
                .padding(CheinRadius.xs)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: CheinSpace.rowHeight * 3 + CheinSpace.side - 2)
        .background(L05RptPaper(warmth: 0.07))
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .shadow(color: CheinColor.settingsGround.opacity(0.5), radius: CheinSpace.side + CheinRadius.xs / 2, y: CheinSpace.side + CheinRadius.xs / 2)
    }

    private var passRow: some View {
        HStack(spacing: CheinRadius.s) {
            Image(systemName: "ticket")
                .font(.chein(.title3))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityHidden(true)
            L05Text(copy: CheinCopy(zh: "城市通行证 · 30 天", en: "City Pass · 30 days"), style: .body, weight: .bold)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("¥ 68")
                .font(.chein(.body))
                .monospacedDigit()
                .foregroundStyle(CheinColor.warning)
            Image(systemName: "chevron.right")
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textTertiary)
                .accessibilityHidden(true)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .accessibilityElement(children: .combine)
    }

    // MARK: rank

    private var rankBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            L05Text(copy: L05ReportData.theme, style: .title3, weight: .bold)
                .padding(.bottom, CheinRadius.s)
            L05RankBoard()
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 9 + CheinRadius.xs / 4, alignment: .top)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinRadius.s)
        .l05RptStagger(0)
    }

    // MARK: rate

    private var rateBody: some View {
        VStack(spacing: 0) {
            if let rateNote {
                L05NoteBanner(copy: rateNote)
                    .padding(.bottom, CheinRadius.s)
            }
            L05Text(copy: CheinCopy(zh: "这一局怎么样？", en: "How was this game?"), style: .title2, weight: .heavy, align: .center)
                .padding(.top, CheinRadius.s - 2)
            starRow
                .padding(.vertical, CheinSpace.side)
            if stars > 0 {
                VStack(spacing: 0) {
                    ForEach(Array(dimensionCopies.enumerated()), id: \.offset) { index, copy in
                        dimensionRow(index, copy)
                    }
                    L05RptFlow(spacing: CheinRadius.xs) {
                        ForEach(Array(tagCopies.enumerated()), id: \.offset) { index, copy in
                            tagButton(index, copy)
                        }
                    }
                    .padding(.vertical, CheinRadius.s - 2)
                }
                .transition(.opacity)
            }
            spoilerRow
                .padding(.vertical, CheinRadius.xs - 2)
            reviewField
                .padding(.vertical, CheinRadius.xs)
        }
        .padding(.horizontal, column)
        .animation(reduce ? nil : CheinMotion.glass, value: stars > 0)
    }

    private var starRow: some View {
        HStack(spacing: CheinRadius.s - 2) {
            ForEach(1...5, id: \.self) { mark in
                Button {
                    stars = mark
                    starTaps += 1
                } label: {
                    Image(systemName: "star.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: min(starSize, CheinHit.minimum), height: min(starSize, CheinHit.minimum))
                        .foregroundStyle(mark <= stars ? CheinColor.warning : CheinColor.textPrimary.opacity(0.25))
                        .scaleEffect(mark <= stars ? 1.1 : 1)
                        .animation(reduce ? nil : CheinMotion.pop, value: stars)
                        .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L05PressStyle())
                .accessibilityLabel(Text(lang == .en ? (mark == 1 ? "1 star" : "\(mark) stars") : "\(mark)星"))
                .accessibilityAddTraits(mark <= stars ? [.isSelected, .isButton] : [.isButton])
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func dimensionRow(_ index: Int, _ copy: CheinCopy) -> some View {
        let dot = CheinSpace.titleToContent + CheinRadius.xs * 0.75
        let scores = HStack(spacing: 0) {
            ForEach(1...5, id: \.self) { mark in
                let on = dimensions[index] == mark
                Button {
                    dimensions[index] = mark
                    pickTaps += 1
                } label: {
                    Text("\(mark)")
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textSecondary)
                        .frame(width: dot, height: dot)
                        .background(on ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.1), in: Circle())
                        .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L05PressStyle())
                .accessibilityLabel(Text(lang == .en ? "\(copy.en) \(mark)" : "\(copy.zh) \(mark)"))
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : [.isButton])
            }
        }
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                L05Text(copy: copy, style: .footnote)
                    .frame(maxWidth: .infinity, alignment: .leading)
                scores
            }
            VStack(alignment: .leading, spacing: 0) {
                L05Text(copy: copy, style: .footnote)
                scores
            }
        }
    }

    private func tagButton(_ index: Int, _ copy: CheinCopy) -> some View {
        let on = tags.contains(index)
        return Button {
            if on { tags.remove(index) } else { tags.insert(index) }
            toggleTaps += 1
        } label: {
            Text(copy.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                .lineLimit(1)
                .padding(.horizontal, CheinRadius.s + 1)
                .frame(minHeight: CheinSpace.titleToContent + CheinRadius.xs)
                .background {
                    Capsule().fill(on ? CheinColor.primaryFill : Color.clear)
                }
                .overlay {
                    Capsule().stroke(on ? Color.clear : CheinColor.textPrimary.opacity(0.2), lineWidth: 0.5)
                }
                .frame(minHeight: CheinSpace.hit)
                .contentShape(Rectangle())
        }
        .buttonStyle(L05PressStyle())
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : [.isButton])
    }

    private var spoilerRow: some View {
        Button {
            spoiler.toggle()
            toggleTaps += 1
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.xs) {
                ZStack {
                    RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                        .fill(spoiler ? CheinColor.primaryFill : Color.clear)
                    RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                        .stroke(spoiler ? CheinColor.primaryFill : CheinColor.textTertiary, lineWidth: 1.5)
                    Image(systemName: "checkmark")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .opacity(spoiler ? 1 : 0)
                }
                .frame(width: CheinSpace.titleToContent - CheinRadius.xs / 2, height: CheinSpace.titleToContent - CheinRadius.xs / 2)
                .animation(CheinMotion.press, value: spoiler)
                L05Text(copy: CheinCopy(zh: "含剧透内容（标记 [剧透] 折叠防误看）", en: "Contains spoilers (mark with [Spoiler] to fold and avoid accidents)"), style: .footnote, color: CheinColor.textSecondary)
            }
            .frame(minHeight: CheinSpace.hit)
            .contentShape(Rectangle())
        }
        .buttonStyle(L05PressStyle())
        .accessibilityAddTraits(spoiler ? [.isSelected, .isButton] : [.isButton])
    }

    private var reviewField: some View {
        VStack(spacing: CheinRadius.xs) {
            TextField(
                "",
                text: $review,
                prompt: Text(CheinCopy(zh: "喜欢哪一站？", en: "Which stop did you like?").text(lang))
                    .foregroundStyle(CheinColor.textTertiary),
                axis: .vertical
            )
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .focused($reviewFocused)
            .lineLimit(2...8)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .topLeading)
            .padding(CheinSpace.side + 2)
            .background {
                CheinRadius.continuous(CheinRadius.card)
                    .fill(CheinColor.surface)
                    .overlay {
                        CheinRadius.continuous(CheinRadius.card)
                            .fill(CheinColor.textPrimary.opacity(reviewFocused ? 0.12 : 0))
                    }
                    .animation(CheinMotion.glass, value: reviewFocused)
            }
            .contentShape(Rectangle())
            .onTapGesture { reviewFocused = true }
            .onChange(of: review) { _, value in
                if value.count > reviewLimit { review = String(value.prefix(reviewLimit)) }
            }
            HStack {
                Spacer(minLength: 0)
                Text("\(min(review.count, reviewLimit)) / \(reviewLimit)")
                    .font(.chein(.caption))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinRadius.xs - 2)
        }
    }

    // MARK: share

    private var shareBody: some View {
        VStack(spacing: 0) {
            L05RptTabs(
                titles: [CheinCopy(zh: "帖文", en: "Posts"), CheinCopy(zh: "故事", en: "Story")],
                index: $shareTab
            )
            .padding(.horizontal, CheinSpace.side)
            Group {
                if shareTab == 1 {
                    storyTicket
                } else {
                    postTicket
                }
            }
            .padding(.vertical, CheinSpace.side)
            .frame(maxWidth: .infinity)
            posterSave
            L05HitButton(action: { l05.open(CheinLink.to("template-detail?id=t2")) }) {
                HStack(spacing: CheinRadius.s) {
                    L05Text(copy: CheinCopy(zh: "推荐下一程", en: "Suggest the next leg"), style: .footnote, color: CheinColor.textSecondary)
                    L05Text(copy: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), style: .body, weight: .bold, align: .trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .accessibilityElement(children: .combine)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s + 2)
            .l05RptStagger(0)
        }
    }

    /// `§ticket` 280 wide: 220 pt photo, ADMIT ONE, title, rank · score · date.
    private var postTicket: some View {
        VStack(alignment: .leading, spacing: 0) {
            photo(L05Pic.cover(0))
                .frame(height: CheinSpace.rowHeight * 3 + CheinSpace.sectionTop + CheinRadius.xs / 2)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L05Text(copy: CheinCopy(zh: "ADMIT ONE · 城瘾", en: "ADMIT ONE · Chein"), style: .caption, color: CheinColor.primaryText.opacity(0.5))
                L05Text(copy: L05ReportData.theme, style: .title3, weight: .heavy, color: CheinColor.primaryText)
                HStack {
                    L05Text(copy: CheinCopy(zh: "第 3 名", en: "3rd place"), style: .caption, color: CheinColor.primaryText)
                    Spacer(minLength: CheinRadius.xs)
                    L05Text(copy: CheinCopy(zh: "905 分", en: "905 pts"), style: .caption, color: CheinColor.primaryText)
                    Spacer(minLength: CheinRadius.xs)
                    Text("12.10")
                        .font(.chein(.caption))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.primaryText)
                }
                .padding(.top, CheinRadius.xs - 2)
            }
            .padding(CheinRadius.s + 2)
        }
        .frame(width: CheinSpace.rowHeight * 4 + CheinSpace.titleToContent + CheinRadius.xs)
        .background(L05RptPaper(warmth: 0.07))
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .shadow(color: CheinColor.settingsGround.opacity(0.5), radius: CheinSpace.side + CheinRadius.xs / 2, y: CheinSpace.side + CheinRadius.xs / 2)
        .accessibilityElement(children: .combine)
    }

    /// Story pane: 220 × 390 photo with "我在外滩夜行拿了第 3 名" bottom-left.
    private var storyTicket: some View {
        ZStack(alignment: .bottomLeading) {
            photo(L05Pic.cover(5))
            L05Text(copy: CheinCopy(zh: "我在外滩夜行拿了第 3 名", en: "I got 3rd place in Bund Night Walk"), style: .title3, weight: .heavy)
                .shadow(color: CheinColor.settingsGround, radius: CheinRadius.xs, y: 2)
                .padding(CheinSpace.side)
        }
        .frame(
            width: CheinSpace.rowHeight * 3 + CheinSpace.sectionTop + CheinRadius.xs / 2,
            height: CheinSpace.rowHeight * 6 + CheinSpace.side + 2
        )
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .shadow(color: CheinColor.settingsGround.opacity(0.5), radius: CheinSpace.side + CheinRadius.xs / 2, y: CheinSpace.side + CheinRadius.xs / 2)
        .accessibilityElement(children: .combine)
    }

    /// `background:url(RJ.covers[n]) center/cover`.
    private func photo(_ path: String) -> some View {
        CheinPicture(path)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }

    // MARK: CTA

    @ViewBuilder
    private var posterSave: some View {
        if let message = posterMessage {
            L05HitButton { toast = message } label: {
                L05Text(
                    copy: CheinCopy(zh: "保存纪念海报", en: "Save commemorative poster"),
                    style: .body,
                    weight: .semibold,
                    align: .center
                )
                .frame(minHeight: CheinSpace.hit)
                .padding(.horizontal, CheinRadius.xs)
            }
        } else {
            L05RptBusyLink(title: CheinCopy(zh: "保存纪念海报", en: "Save commemorative poster")) {
                toast = CheinCopy(zh: "纪念海报已保存", en: "Souvenir poster saved")
            }
        }
    }

    private var posterMessage: CheinCopy? {
        switch state {
        case "poster-fail":
            return CheinCopy(zh: "保存失败，请重试", en: "Save failed. Please try again")
        case "poster-wait":
            return CheinCopy(zh: "海报生成中，请稍候", en: "The poster is still being made. Wait a moment.")
        default:
            return nil
        }
    }

    @ViewBuilder
    private var cta: some View {
        switch stepKey {
        case "rank":
            L05RptCTA {
                CheinButton(CheinCopy(zh: "评价与分享", en: "Reviews and sharing").text(lang)) { state = "rate" }
                L05LinkButton(title: CheinCopy(zh: "完成", en: "Done")) { l05.back() }
            }
        case "rate":
            L05RptCTA {
                L05RptPrimary(
                    title: CheinCopy(zh: "提交", en: "Submit"),
                    busyTitle: CheinCopy(zh: "正在提交", en: "Submitting"),
                    busy: submitting
                ) { submit() }
                L05LinkButton(title: CheinCopy(zh: "跳过", en: "Skip")) { state = "share" }
            }
        case "share":
            L05RptCTA(vertical: false) {
                CheinButton(CheinCopy(zh: "分享", en: "Share").text(lang)) {
                    covers.append(L05Cover(kind: "share", full: false, title: CheinCopy(zh: "分享", en: "Share")))
                }
                CheinButton(CheinCopy(zh: "完成", en: "Done").text(lang), kind: .secondary) { l05.back() }
            }
        default:
            L05RptCTA {
                CheinButton(CheinCopy(zh: "5 秒评价与分享", en: "5s Reviews and sharing").text(lang)) { state = "rate" }
                HStack(spacing: CheinSpace.sectionTop) {
                    L05LinkButton(title: CheinCopy(zh: "看排行榜", en: "View leaderboard")) { state = "rank" }
                    L05LinkButton(title: CheinCopy(zh: "完成", en: "Done")) { l05.back() }
                }
            }
        }
    }

    // MARK: behaviour

    /// Rate steps start empty, except `rated` (five stars) and `rate-failed` / `rate-denied` (four stars and the kept line).
    private func enter(_ value: String) {
        switch value {
        case "rate", "rated", "rate-failed", "rate-blocked", "rate-denied":
            fillRate(value)
        case "share", "poster-fail", "poster-wait":
            submitting = false
            shareTab = 0
            if value == "poster-fail" {
                toast = CheinCopy(zh: "保存失败，请重试", en: "Save failed. Please try again")
            } else if value == "poster-wait" {
                toast = CheinCopy(zh: "海报生成中，请稍候", en: "The poster is still being made. Wait a moment.")
            }
        case "normal":
            submitting = false
            shownScore = 0
        default:
            submitting = false
        }
    }

    private func fillRate(_ value: String) {
        switch value {
        case "rated":
            stars = 5
            review = ""
        case "rate-failed", "rate-denied":
            stars = 4
            review = keptLine
        default:
            stars = 0
            review = ""
        }
        dimensions = [4, 4, 4]
        tags = []
        spoiler = false
        submitting = false
        reviewFocused = false
    }

    /// `data-count="905"`: 0 → 905 over 1.2 s, ease-out cubic.
    private func countScore() async {
        guard state == "normal" else { return }
        await L05RptTween.run(seconds: 1.2, reduce: reduce) { k in
            shownScore = 905 * L05RptTween.easeOutCubic(k)
        }
    }

    /// `rateSubmit`: a blocked run does nothing; no stars → 先选星级; an empty line → 写一句再提交; otherwise busy, then `rated`.
    private func submit() {
        if state == "rate-blocked" { return }
        guard stars > 0 else {
            toast = CheinCopy(zh: "先选星级", en: "Pick a star rating first")
            return
        }
        guard !review.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            toast = CheinCopy(zh: "写一句再提交", en: "Write a line before submitting")
            return
        }
        guard !submitting else { return }
        reviewFocused = false
        submitting = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard state == "rate" || state == "rate-failed" || state == "rate-denied" else { return }
            state = "rated"
        }
    }
}

/// `§trophy`: 150 pt radial gold glow breathing to ×1.06 every 2.4 s (rjglow ease-in-out), medal 90 pt.
struct L05RptTrophy: View {
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var size: CGFloat { 150 }
    private let gold = Color(red: 1, green: 214 / 255, blue: 10 / 255)

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduce)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let wave = reduce ? 0 : (1 - cos(t / 2.4 * 2 * Double.pi)) / 2
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [gold.opacity(0.35), gold.opacity(0)],
                            center: .center,
                            startRadius: 0,
                            endRadius: size * 0.495
                        )
                    )
                Canvas { context, size in
                    // proto.js medal glyph, 24 × 24 viewBox.
                    context.scaleBy(x: size.width / 24, y: size.height / 24)
                    context.fill(Path(ellipseIn: CGRect(x: 6.5, y: 9.5, width: 11, height: 11)), with: .color(gold))
                    context.opacity = 0.6
                    var ribbon = Path()
                    ribbon.addLines([CGPoint(x: 7, y: 2), CGPoint(x: 11, y: 2), CGPoint(x: 13, y: 8), CGPoint(x: 9, y: 8)])
                    ribbon.closeSubpath()
                    ribbon.addLines([CGPoint(x: 17, y: 2), CGPoint(x: 13, y: 2), CGPoint(x: 11, y: 8), CGPoint(x: 15, y: 8)])
                    ribbon.closeSubpath()
                    context.fill(ribbon, with: .color(gold))
                }
                .frame(width: 90, height: 90)
            }
            .frame(width: size, height: size)
            .scaleEffect(1 + 0.06 * wave)
        }
        .accessibilityHidden(true)
    }
}

/// The `rated` pop-up: black .6 scrim, a 280 pt card that rises in (rjup .5 s spring) with a 90 pt star, 谢谢, 去分享.
struct L05RptThanks: View {
    var go: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false
    @State private var arrived = 0

    var body: some View {
        ZStack {
            CheinColor.settingsGround.opacity(0.6)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {}
            VStack(spacing: 0) {
                Image(systemName: "star.fill")
                    .font(.chein(.largeTitle))
                    .scaleEffect(CheinSpace.rowHeight / CheinSpace.titleToContent)
                    .foregroundStyle(CheinColor.warning)
                    .frame(height: CheinSpace.rowHeight + CheinRadius.l)
                    .accessibilityHidden(true)
                L05Text(copy: CheinCopy(zh: "谢谢", en: "Thank you"), style: .title2, weight: .heavy, align: .center)
                    .padding(.top, CheinRadius.xs - 2)
                    .padding(.bottom, CheinSpace.side)
                CheinButton(CheinCopy(zh: "去分享", en: "Share").text(lang), action: go)
            }
            .padding(.vertical, CheinRadius.l)
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
            .frame(maxWidth: CheinSpace.rowHeight * 4 + CheinSpace.titleToContent + CheinRadius.xs)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(CheinSpace.side)
            .offset(y: shown || reduce ? 0 : CheinSpace.sectionTop)
            .opacity(shown || reduce ? 1 : 0)
        }
        .accessibilityAddTraits(.isModal)
        .cheinHaptic(.success, trigger: arrived)
        .onAppear {
            arrived += 1
            guard !reduce else { return }
            withAnimation(CheinMotion.pop) { shown = true }
        }
    }
}

/// Centred wrapping row (`§tagw{display:flex;flex-wrap:wrap;justify-content:center}`).
struct L05RptFlow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let lines = lines(subviews, maxWidth: width)
        var height: CGFloat = 0
        var widest: CGFloat = 0
        for line in lines {
            height += line.map(\.height).max() ?? 0
            let used = line.reduce(CGFloat.zero) { $0 + $1.width } + spacing * CGFloat(max(line.count - 1, 0))
            widest = max(widest, used)
        }
        height += spacing * CGFloat(max(lines.count - 1, 0))
        return CGSize(width: proposal.width ?? widest, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for line in lines(subviews, maxWidth: bounds.width) {
            let lineWidth = line.reduce(CGFloat.zero) { $0 + $1.width } + spacing * CGFloat(max(line.count - 1, 0))
            var x = bounds.midX - lineWidth / 2
            let lineHeight = line.map(\.height).max() ?? 0
            for item in line {
                item.view.place(at: CGPoint(x: x, y: y + (lineHeight - item.height) / 2), proposal: ProposedViewSize(width: item.width, height: item.height))
                x += item.width + spacing
            }
            y += lineHeight + spacing
        }
    }

    private func lines(_ subviews: Subviews, maxWidth: CGFloat) -> [[(view: LayoutSubview, width: CGFloat, height: CGFloat)]] {
        var lines: [[(view: LayoutSubview, width: CGFloat, height: CGFloat)]] = [[]]
        var used: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            let width = min(size.width, maxWidth)
            if used + width > maxWidth, !lines[lines.count - 1].isEmpty {
                lines.append([])
                used = 0
            }
            lines[lines.count - 1].append((view, width, size.height))
            used += width + spacing
        }
        return lines
    }
}
